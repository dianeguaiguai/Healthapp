import SwiftUI
import Foundation
import Combine

/// Optimized service for managing suggestions with caching and performance monitoring
/// Moves expensive computation out of SwiftUI body to prevent infinite recomputation loops
class SuggestionService: ObservableObject {
    @Published private(set) var currentSuggestion: Suggestion?
    @Published private(set) var lastUpdateTime = Date()
    @Published private(set) var isProcessing = false
    @Published private(set) var computationCount = 0

    // Dependencies
    private weak var focusBlockManager: FocusBlockManager?
    private weak var energyProfileManager: EnergyDataManager?
    private weak var recoveryTrackingService: RecoveryTrackingService?
    private weak var suggestionCoordinator: SuggestionCoordinator?

    // Caching
    private var cachedSuggestion: Suggestion?
    private var cacheTimestamp = Date.distantPast
    private let cacheValidDuration: TimeInterval = 60 // 1 minute cache
    private let minimumComputationInterval: TimeInterval = 5 // 5 seconds minimum between computations

    // Performance monitoring
    private var lastComputationTime = Date.distantPast
    private var computationTimes: [TimeInterval] = []
    private let maxComputationHistory = 10

    // Circuit breaker for runaway computations
    private var consecutiveFailures = 0
    private let maxConsecutiveFailures = 3
    private var circuitBreakerOpenUntil = Date.distantPast
    private let circuitBreakerTimeout: TimeInterval = 60 // 1 minute

    // Cancellables for Combine publishers
    private var cancellables = Set<AnyCancellable>()

    init() {
        // Performance monitoring removed
    }

    deinit {
        cancellables.removeAll()
    }

    // MARK: - Public API

    func setDependencies(
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        recoveryTrackingService: RecoveryTrackingService,
        suggestionCoordinator: SuggestionCoordinator = SuggestionCoordinator.shared
    ) {
        self.focusBlockManager = focusBlockManager
        self.energyProfileManager = energyProfileManager
        self.recoveryTrackingService = recoveryTrackingService
        self.suggestionCoordinator = suggestionCoordinator

        setupObservation()
    }

    func updateSuggestion(force: Bool = false) {
        // Circuit breaker check
        if Date() < circuitBreakerOpenUntil {
            AppLogger.warning("[PERFORMANCE] Circuit breaker is open, skipping computation", category: .general)
            return
        }

        // Rate limiting check
        let timeSinceLastComputation = Date().timeIntervalSince(lastComputationTime)
        if !force && timeSinceLastComputation < minimumComputationInterval {
            AppLogger.debug("[PERFORMANCE] Computation throttled (last: \(Int(timeSinceLastComputation))s ago)", category: .general)
            return
        }

        // Check cache validity
        if !force && isCacheValid() {
            AppLogger.debug("[PERFORMANCE] Using cached suggestion", category: .general)
            currentSuggestion = cachedSuggestion
            return
        }

        computeSuggestion()
    }

    var averageComputationTime: TimeInterval {
        guard !computationTimes.isEmpty else { return 0 }
        return computationTimes.reduce(0, +) / Double(computationTimes.count)
    }

    var isCircuitBreakerOpen: Bool {
        return Date() < circuitBreakerOpenUntil
    }

    // MARK: - Private Implementation

    private func setupObservation() {
        guard let focusBlockManager = focusBlockManager else { return }

        // Observe focus block changes with debouncing
        focusBlockManager.$focusBlocks
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.handleFocusBlockChange()
            }
            .store(in: &cancellables)
    }


    private func handleFocusBlockChange() {
        AppLogger.info("[PERFORMANCE] Focus blocks changed, updating suggestion", category: .general)
        updateSuggestion(force: true)
    }

    private func isCacheValid() -> Bool {
        let cacheAge = Date().timeIntervalSince(cacheTimestamp)
        return cachedSuggestion != nil && cacheAge < cacheValidDuration
    }

    private func computeSuggestion() {
        guard !isProcessing else {
            AppLogger.debug("[PERFORMANCE] Computation already in progress", category: .general)
            return
        }

        guard let focusBlockManager = focusBlockManager,
              let energyProfileManager = energyProfileManager,
              let recoveryTrackingService = recoveryTrackingService else {
            AppLogger.error("[PERFORMANCE] Missing dependencies for suggestion computation", category: .general)
            return
        }

        isProcessing = true
        lastComputationTime = Date()
        computationCount += 1

        let startTime = Date()

        Task { @MainActor in
            do {
                AppLogger.info("[PERFORMANCE] Computing suggestion #\(computationCount)", category: .general)

                let suggestion = try await performSuggestionComputation(
                    focusBlockManager: focusBlockManager,
                    energyProfileManager: energyProfileManager,
                    recoveryTrackingService: recoveryTrackingService
                )

                // Cache the result
                self.cachedSuggestion = suggestion
                self.cacheTimestamp = Date()
                self.currentSuggestion = suggestion
                self.lastUpdateTime = Date()

                // Record successful computation
                let computationTime = Date().timeIntervalSince(startTime)
                self.recordComputationTime(computationTime)
                self.consecutiveFailures = 0

                AppLogger.info("[PERFORMANCE] Suggestion computed successfully in \(Int(computationTime * 1000))ms", category: .general)

            } catch {
                AppLogger.error("[PERFORMANCE] Suggestion computation failed: \(error)", category: .general)
                self.handleComputationError(error)
            }

            self.isProcessing = false
        }
    }

    private func performSuggestionComputation(
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        recoveryTrackingService: RecoveryTrackingService
    ) async throws -> Suggestion? {

        let currentTime = Date()
        let calendar = Calendar.current

        // Priority 1: Optimize Peak Energy Hours
        if let peakContext = getPeakEnergyContext(
            currentTime: currentTime,
            focusBlockManager: focusBlockManager
        ) {
            return createPeakEnergyOptimization(context: peakContext)
        }

        // Priority 2: Multiple blocks scheduled during low energy today
        if let lowEnergyBlocks = getLowEnergyBlocksToday(
            focusBlockManager: focusBlockManager
        ), lowEnergyBlocks.count >= 3 {

            if let suggestionCoordinator = suggestionCoordinator,
               suggestionCoordinator.shouldShowLowEnergyBlockSuggestion(
                context: .home,
                blockCount: lowEnergyBlocks.count
               ) {
                return Suggestion(
                    id: "low-energy-blocks-\(lowEnergyBlocks.count)",
                    icon: "exclamationmark.triangle.fill",
                    color: .orange,
                    title: "Energy Misalignment Detected",
                    message: "\(lowEnergyBlocks.count) blocks scheduled during low energy periods today. Consider rescheduling for better performance.",
                    actionLabel: "Optimize Schedule",
                    action: .optimizeSchedule(blocksToOptimize: lowEnergyBlocks.map { $0.id }),
                    recoveryTrigger: nil
                )
            }
        }

        // Priority 3: Recovery after energy drain
        if let recoveryContext = getRecoveryContext(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager,
            currentTime: currentTime
        ) {
            return createRecoverySuggestion(context: recoveryContext)
        }

        // No suggestion
        return nil
    }

    private func recordComputationTime(_ time: TimeInterval) {
        computationTimes.append(time)
        if computationTimes.count > maxComputationHistory {
            computationTimes.removeFirst()
        }
    }

    private func handleComputationError(_ error: Error) {
        consecutiveFailures += 1

        if consecutiveFailures >= maxConsecutiveFailures {
            circuitBreakerOpenUntil = Date().addingTimeInterval(circuitBreakerTimeout)
            AppLogger.warning("[PERFORMANCE] Circuit breaker opened due to consecutive failures", category: .general)
        }
    }


    // MARK: - Suggestion Logic (Extracted from AIEnhancedSuggestionCard)

    private struct PeakEnergyContext {
        let hour: Int
        let isCurrentHour: Bool
        let optimalActivities: [(activity: FocusBlockType, score: Double)]
    }

    private struct RecoveryContext {
        let recentDrainingBlock: FocusBlock?
        let hoursSinceCompletion: Double
        let reportedEnergyLevel: Double?
        let recoveryTrigger: RecoveryTrigger?
    }

    private func getPeakEnergyContext(
        currentTime: Date,
        focusBlockManager: FocusBlockManager
    ) -> PeakEnergyContext? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)

        // Check current hour first (higher priority)
        if isPeakHourWithNoBlock(currentHour, focusBlockManager: focusBlockManager) {
            if let suggestionCoordinator = suggestionCoordinator,
               suggestionCoordinator.shouldShowPeakHourSuggestion(context: .home, hour: currentHour) {
                let rankedActivities = getRankedActivitiesForHour(currentHour)
                return PeakEnergyContext(
                    hour: currentHour,
                    isCurrentHour: true,
                    optimalActivities: rankedActivities
                )
            }
        }

        // Check next available peak hour
        if let nextPeakHour = getNextAvailablePeakHour(
            focusBlockManager: focusBlockManager,
            currentTime: currentTime
        ) {
            let rankedActivities = getRankedActivitiesForHour(nextPeakHour)
            return PeakEnergyContext(
                hour: nextPeakHour,
                isCurrentHour: false,
                optimalActivities: rankedActivities
            )
        }

        return nil
    }

    private func isPeakHourWithNoBlock(
        _ hour: Int,
        focusBlockManager: FocusBlockManager
    ) -> Bool {
        let peakHours = UserPreferencesManager.shared.peakEnergyHours
        guard peakHours.contains(hour) else { return false }

        let calendar = Calendar.current
        let now = Date()

        guard let hourStart = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now),
              let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourStart) else {
            return false
        }

        let hasBlockDuringHour = focusBlockManager.focusBlocks.contains { block in
            let isToday = calendar.isDate(block.startTime, inSameDayAs: now)
            let isFutureOrActive = block.actualEndTime > now.addingTimeInterval(-3600)
            let blockOverlapsHour = block.startTime < hourEnd && block.actualEndTime > hourStart
            return isToday && isFutureOrActive && blockOverlapsHour
        }

        return !hasBlockDuringHour
    }

    private func getRankedActivitiesForHour(_ hour: Int) -> [(activity: FocusBlockType, score: Double)] {
        let activities: [FocusBlockType] = [.deepWork, .creative, .learning, .meeting, .admin]

        return activities.map { activity in
            let energyScore = getEnergyMatchScore(for: activity, at: hour)
            return (activity: activity, score: energyScore)
        }.sorted { $0.score > $1.score }
    }

    private func getEnergyMatchScore(for activity: FocusBlockType, at hour: Int) -> Double {
        let activityEnergyRequired = getActivityEnergyRequirement(activity)
        let hourEnergyLevel = getHourEnergyLevel(hour)
        return min(hourEnergyLevel / activityEnergyRequired, 1.0)
    }

    private func getActivityEnergyRequirement(_ activity: FocusBlockType) -> Double {
        switch activity {
        case .deepWork: return 8.0
        case .creative: return 7.0
        case .learning: return 6.0
        case .meeting: return 5.0
        case .admin: return 3.0
        case .exercise: return 7.0
        case .recovery: return 2.0
        }
    }

    private func getHourEnergyLevel(_ hour: Int) -> Double {
        let peakHours = UserPreferencesManager.shared.peakEnergyHours
        if peakHours.contains(hour) {
            return 9.0
        } else if hour >= 13 && hour <= 15 {
            return 4.0
        } else if hour >= 6 && hour <= 11 {
            return 7.0
        } else {
            return 5.0
        }
    }

    private func getNextAvailablePeakHour(
        focusBlockManager: FocusBlockManager,
        currentTime: Date
    ) -> Int? {
        let peakHours = UserPreferencesManager.shared.peakEnergyHours
        guard !peakHours.isEmpty else { return nil }

        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)

        let availablePeakHours = peakHours
            .filter { hour in
                guard hour >= currentHour else { return false }
                return isPeakHourWithNoBlock(hour, focusBlockManager: focusBlockManager)
            }
            .sorted()

        return availablePeakHours.first
    }

    private func getLowEnergyBlocksToday(
        focusBlockManager: FocusBlockManager
    ) -> [FocusBlock]? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!

        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < tomorrow
        }

        let lowEnergyBlocks = todayBlocks.filter { block in
            let hour = calendar.component(.hour, from: block.startTime)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(
                SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            )
            return energyScore < 3.5
        }

        return lowEnergyBlocks.count >= 3 ? lowEnergyBlocks : nil
    }

    private func getRecoveryContext(
        recoveryTrackingService: RecoveryTrackingService,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        currentTime: Date
    ) -> RecoveryContext? {
        if recoveryTrackingService.hasRecentRecoverySession(within: 30 * 60) {
            return nil
        }

        let recoveryService = RecoveryIntelligenceService(
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager,
            recoveryTrackingService: recoveryTrackingService,
            currentTime: currentTime
        )

        let recoveryTriggers = recoveryService.getRecoverySuggestions()
        guard let topTrigger = recoveryTriggers.first else { return nil }

        if recoveryTrackingService.hasRecentRecoverySession(for: topTrigger.type, within: 45 * 60) {
            return nil
        }

        return RecoveryContext(
            recentDrainingBlock: nil,
            hoursSinceCompletion: 0,
            reportedEnergyLevel: nil,
            recoveryTrigger: topTrigger
        )
    }

    private func createPeakEnergyOptimization(context: PeakEnergyContext) -> Suggestion {
        let topActivity = context.optimalActivities.first?.activity ?? .deepWork
        let timeString = formatHour(context.hour)

        if context.isCurrentHour {
            return Suggestion(
                id: "peak-optimize-now-\(context.hour)",
                icon: "bolt.circle.fill",
                color: .orange,
                title: "Peak Energy Hour Now!",
                message: "It's \(timeString) - perfect for \(topActivity.rawValue.lowercased()) work. Your energy is optimized for demanding tasks.",
                actionLabel: "Start \(topActivity.rawValue) Now",
                action: .createBlock(suggestedTime: Date(), suggestedActivity: topActivity),
                recoveryTrigger: nil
            )
        } else {
            return Suggestion(
                id: "peak-optimize-future-\(context.hour)",
                icon: "bolt.circle.fill",
                color: .orange,
                title: "Peak Energy Hour Available",
                message: "Your next peak energy window is at \(timeString) - ideal for \(topActivity.rawValue.lowercased()) work.",
                actionLabel: "Schedule \(topActivity.rawValue) at \(timeString)",
                action: .createBlock(suggestedTime: createDateFromHour(context.hour), suggestedActivity: topActivity),
                recoveryTrigger: nil
            )
        }
    }

    private func createRecoverySuggestion(context: RecoveryContext) -> Suggestion {
        if let trigger = context.recoveryTrigger {
            return Suggestion(
                id: "recovery-\(trigger.type.rawValue.lowercased().replacingOccurrences(of: " ", with: "-"))",
                icon: trigger.type.icon,
                color: trigger.type.color,
                title: trigger.title,
                message: trigger.message,
                actionLabel: "Start Recovery Session",
                action: .startRecoverySession(trigger: trigger),
                recoveryTrigger: trigger
            )
        }

        // Fallback
        return Suggestion(
            id: "gentle-transition",
            icon: "arrow.up.circle.fill",
            color: .blue,
            title: "Ready for Light Work?",
            message: "Consider easing back with administrative or light tasks.",
            actionLabel: "Start Light Activity",
            action: .createBlock(suggestedTime: Date(), suggestedActivity: .admin),
            recoveryTrigger: nil
        )
    }

    private func formatHour(_ hour: Int) -> String {
        if hour == 0 {
            return "12 AM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else if hour == 12 {
            return "12 PM"
        } else {
            return "\(hour - 12) PM"
        }
    }

    private func createDateFromHour(_ hour: Int) -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? Date()
    }
}

// MARK: - Suggestion Model (Reused)
struct Suggestion: Identifiable {
    let id: String
    let icon: String
    let color: Color
    let title: String
    let message: String
    let actionLabel: String
    let action: CoachAction?
    let recoveryTrigger: RecoveryTrigger?

    init(id: String, icon: String, color: Color, title: String, message: String, actionLabel: String, action: CoachAction? = nil, recoveryTrigger: RecoveryTrigger? = nil) {
        self.id = id
        self.icon = icon
        self.color = color
        self.title = title
        self.message = message
        self.actionLabel = actionLabel
        self.action = action
        self.recoveryTrigger = recoveryTrigger
    }
}