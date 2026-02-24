import Foundation
import SwiftUI
import Combine

// MARK: - Smart Context Service
class SmartContextService: ObservableObject {
    @Published var currentContext: SmartContext? = nil

    private let focusBlockManager: FocusBlockManager
    private let recoveryTrackingService: RecoveryTrackingService
    private let userPrefs = UserPreferencesManager.shared
    private let suggestionCoordinator = SuggestionCoordinator.shared

    // Performance optimization: Caching and rate limiting
    private var lastUpdateTime = Date.distantPast
    private let minimumUpdateInterval: TimeInterval = 30 // 30 seconds between updates
    private var cachedContext: SmartContext?
    private var cacheTimestamp = Date.distantPast
    private let cacheValidDuration: TimeInterval = 60 // 1 minute cache

    // Cache recovery service creation - but recreate periodically to avoid stale time
    private var recoveryService: RecoveryIntelligenceService?
    private var recoveryServiceTimestamp = Date.distantPast
    private let recoveryServiceValidDuration: TimeInterval = 300 // 5 minutes

    // Debouncing
    private var updateWorkItem: DispatchWorkItem?
    private let debounceQueue = DispatchQueue(label: "SmartContextService.debounce", qos: .utility)

    init(focusBlockManager: FocusBlockManager, recoveryTrackingService: RecoveryTrackingService) {
        self.focusBlockManager = focusBlockManager
        self.recoveryTrackingService = recoveryTrackingService
    }

    func updateContext() {
        // Rate limiting check
        let timeSinceLastUpdate = Date().timeIntervalSince(lastUpdateTime)
        if timeSinceLastUpdate < minimumUpdateInterval {
            #if DEBUG
            AppLogger.debug("[PERFORMANCE] Context update throttled (last update: \(Int(timeSinceLastUpdate))s ago)", category: .general)
            #endif
            return
        }

        // Check cache validity
        if isCacheValid() {
            #if DEBUG
            AppLogger.debug("[PERFORMANCE] Using cached context", category: .general)
            #endif
            currentContext = cachedContext
            return
        }

        // Debounce rapid updates
        updateWorkItem?.cancel()
        updateWorkItem = DispatchWorkItem { [weak self] in
            self?.performContextUpdate()
        }

        debounceQueue.asyncAfter(deadline: .now() + 0.5, execute: updateWorkItem!)
    }

    private func performContextUpdate() {
        DispatchQueue.main.async { [weak self] in
            self?.doContextUpdate()
        }
    }

    private func doContextUpdate() {
        let startTime = Date()
        lastUpdateTime = Date()

        #if DEBUG
        AppLogger.info("[PERFORMANCE] Computing smart context", category: .general)
        #endif

        // Priority 1: Peak Energy Hours
        if let peakContext = getPeakEnergyContext() {
            setCachedContext(peakContext)
            #if DEBUG
            AppLogger.info("[PERFORMANCE] Peak energy context found", category: .general)
            #endif
            return
        }

        // Priority 2: Recovery after energy drain
        if let recoveryContext = getRecoveryContext() {
            setCachedContext(recoveryContext)
            #if DEBUG
            AppLogger.info("[PERFORMANCE] Recovery context found", category: .general)
            #endif
            return
        }

        // No context available
        setCachedContext(nil)
        let processingTime = Date().timeIntervalSince(startTime)
        #if DEBUG
        AppLogger.info("[PERFORMANCE] No context found in \(Int(processingTime * 1000))ms", category: .general)
        #endif
    }

    // MARK: - Peak Energy Context
    private func getPeakEnergyContext() -> SmartContext? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: Date())

        // Only show "Focus Now" when currently in a peak hour (removed "Schedule Focus" for future peak hours)
        if isPeakHourWithNoBlock(currentHour) {
            AppLogger.debug("🏠 SmartContextService: Current peak hour available: \(currentHour)", category: .general)
            if suggestionCoordinator.shouldShowPeakHourSuggestion(context: .home, hour: currentHour) {
                return createPeakEnergyNowContext()
            }
        }

        // Removed: "Schedule Focus" for next available peak hour - no longer showing future peak time suggestions
        return nil
    }

    private func createPeakEnergyNowContext() -> SmartContext {
        return SmartContext(
            id: "peak-energy-now",
            title: "Focus Now",
            subtitle: "High energy time",
            icon: "bolt.circle.fill",
            color: .orange,
            type: .peakEnergyNow
        )
    }

    private func createPeakEnergyAvailableContext(nextHour: Int) -> SmartContext {
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h a"

        let calendar = Calendar.current
        let now = Date()
        guard let nextHourDate = calendar.date(bySettingHour: nextHour, minute: 0, second: 0, of: now) else {
            return .peakEnergyAvailable
        }

        let timeString = timeFormatter.string(from: nextHourDate)

        return SmartContext(
            id: "peak-energy-available",
            title: "Schedule Focus",
            subtitle: "Next peak at \(timeString)",
            icon: "calendar.circle",
            color: .orange,
            type: .peakEnergyAvailable
        )
    }

    private func isPeakHourWithNoBlock(_ hour: Int) -> Bool {
        let peakHours = userPrefs.peakEnergyHours
        guard peakHours.contains(hour) else { return false }

        // Check if there's a block that OVERLAPS with this hour (not just starts at this hour)
        let calendar = Calendar.current
        let now = Date()

        guard let hourStart = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now),
              let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourStart) else {
            return false
        }

        let hasBlockDuringHour = focusBlockManager.focusBlocks.contains { block in
            let isToday = calendar.isDate(block.startTime, inSameDayAs: now)
            let isFutureOrActive = block.actualEndTime > now.addingTimeInterval(-3600) // Within last hour or future

            // Check if block overlaps with this hour
            let blockOverlapsHour = block.startTime < hourEnd && block.actualEndTime > hourStart

            return isToday && isFutureOrActive && blockOverlapsHour
        }

        return !hasBlockDuringHour
    }

    private func getNextAvailablePeakHour() -> Int? {
        let peakHours = userPrefs.peakEnergyHours
        guard !peakHours.isEmpty else { return nil }

        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)

        // Find the next available peak hour using proper overlap detection
        let availablePeakHours = peakHours
            .filter { hour in
                // Only consider current or future hours
                guard hour >= currentHour else { return false }

                // Check if this peak hour has any overlapping blocks
                guard let hourStart = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now),
                      let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourStart) else {
                    return false
                }

                let hasBlockDuringHour = focusBlockManager.focusBlocks.contains { block in
                    let isToday = calendar.isDate(block.startTime, inSameDayAs: now)
                    let isFutureOrActive = block.actualEndTime > now.addingTimeInterval(-3600) // Within last hour or future

                    // Check if block overlaps with this hour
                    let blockOverlapsHour = block.startTime < hourEnd && block.actualEndTime > hourStart

                    return isToday && isFutureOrActive && blockOverlapsHour
                }

                return !hasBlockDuringHour
            }
            .sorted()

        return availablePeakHours.first
    }

    // MARK: - Recovery Context
    // MARK: - Caching Helper Methods

    private func isCacheValid() -> Bool {
        let cacheAge = Date().timeIntervalSince(cacheTimestamp)
        return cacheAge < cacheValidDuration
    }

    private func setCachedContext(_ context: SmartContext?) {
        cachedContext = context
        cacheTimestamp = Date()
        currentContext = context
    }

    private func getCurrentRecoveryService() -> RecoveryIntelligenceService {
        let now = Date()
        let timeSinceCreation = now.timeIntervalSince(recoveryServiceTimestamp)

        // Recreate service if it's too old or doesn't exist
        if recoveryService == nil || timeSinceCreation > recoveryServiceValidDuration {
            #if DEBUG
            AppLogger.debug("[PERFORMANCE] Creating fresh RecoveryIntelligenceService", category: .recovery)
            #endif
            recoveryService = RecoveryIntelligenceService(
                focusBlockManager: focusBlockManager,
                energyProfileManager: EnergyDataManager.shared,
                recoveryTrackingService: recoveryTrackingService,
                currentTime: now
            )
            recoveryServiceTimestamp = now
        }

        return recoveryService!
    }

    private func getRecoveryContext() -> SmartContext? {
        #if DEBUG
        AppLogger.debug("[PERFORMANCE] Checking recovery context", category: .recovery)
        #endif
        let startTime = Date()

        // Check if user has recently started a recovery session (cooldown period)
        if recoveryTrackingService.hasRecentRecoverySession(within: 30 * 60) { // 30 minutes cooldown
            #if DEBUG
            AppLogger.debug("[RECOVERY] Skipping recovery suggestion - user has recent session within 30 minutes", category: .recovery)
            #endif
            return nil
        }

        // Get or create recovery service with current time
        let currentRecoveryService = getCurrentRecoveryService()
        let recoveryTriggers = currentRecoveryService.getRecoverySuggestions()
        let processingTime = Date().timeIntervalSince(startTime)
        AppLogger.debug("[PERFORMANCE] Recovery context check completed in \(Int(processingTime * 1000))ms", category: .recovery)

        // If we have recovery suggestions, check if specific trigger type was recently used
        guard let topTrigger = recoveryTriggers.first else { return nil }

        // Check trigger-specific cooldown (45 minutes for same trigger type)
        if recoveryTrackingService.hasRecentRecoverySession(for: topTrigger.type, within: 45 * 60) {
            AppLogger.debug("[RECOVERY] Skipping \(topTrigger.type.rawValue) suggestion - same trigger type used recently", category: .recovery)
            return nil
        }

        return createRecoveryNeededContext()
    }

    private func createRecoveryNeededContext() -> SmartContext {
        return SmartContext(
            id: "recovery-needed",
            title: "Take Break",
            subtitle: "Recharge recommended",
            icon: "leaf.circle.fill",
            color: .blue,
            type: .recoveryNeeded
        )
    }
}