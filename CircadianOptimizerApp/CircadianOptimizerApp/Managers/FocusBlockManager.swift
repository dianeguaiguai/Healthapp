import Foundation
import SwiftUI
import EventKit

// MARK: - Focus Block Manager
// Handles focus block management, energy profiles, and analytics

class FocusBlockManager: ObservableObject {
    @Published var focusBlocks: [FocusBlock] = []
    private let saveKey = "focusBlocks.v1"
    private var saveTimer: Timer?
    var calendarManager: CalendarManager?
    var healthKitManager: HealthKitManager? // For sleep-adjusted energy predictions
    var feedbackManager: FeedbackManager? // For triggering feedback checks
    var energyScoringEngine: EnergyScoringEngine? // For minute-level energy precision

    // Energy profile management
    @Published var energyProfiles: [Int: EnergyProfile] = [:]
    private let energyProfilesKey = "energyProfiles.v1"

    // Activity-specific energy profiles
    @Published var activityEnergyProfiles: [FocusBlockType: [Int: EnergyProfile]] = [:]
    private let activityEnergyProfilesKey = "activityEnergyProfiles.v1"

    // Energy insights and analytics
    @Published var weeklyEnergyPatterns: [String: Double] = [:]
    @Published var energyInsights: [EnergyInsight] = []

    // Feedback trigger - increments when a block is stopped to trigger feedback check
    @Published var feedbackTrigger: Int = 0

    // Energy score caching to prevent redundant calculations
    private var energyScoreCache: [Int: (score: Double, timestamp: Date)] = [:]
    private var activityEnergyScoreCache: [String: (score: Double, timestamp: Date)] = [:]
    private let cacheValidityDuration: TimeInterval = 60 // Cache valid for 1 minute

    // Adaptive learning system
    @Published var currentLearningStage: LearningStage = .unified
    private var cachedSystemMetrics: SystemMetrics?
    private var lastMetricsCalculation: Date?

    init(calendarManager: CalendarManager? = nil, healthKitManager: HealthKitManager? = nil) {
        self.calendarManager = calendarManager
        self.healthKitManager = healthKitManager
        loadFocusBlocks()
        loadEnergyProfiles()
        loadActivityEnergyProfiles()
        generateEnergyInsights()
        initializeSmartModeBaseline()
    }

    func setCalendarManager(_ calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    func setHealthKitManager(_ healthKitManager: HealthKitManager) {
        self.healthKitManager = healthKitManager
    }

    // MARK: - Smart Mode Baseline Initialization
    func initializeSmartModeBaseline() {
        // Only initialize once after onboarding
        guard !UserDefaults.standard.bool(forKey: UserPreferencesManager.Keys.smartModeInitialized) else { return }

        let prefs = UserPreferencesManager.shared

        // Only initialize if user has completed onboarding with energy data
        guard !prefs.personalEnergyPeaks.isEmpty || !prefs.personalEnergySlugs.isEmpty else { return }

        // Map onboarding activity IDs to FocusBlockType
        let activityMapping: [String: FocusBlockType] = [
            "deepWork": .deepWork,
            "creative": .creative,
            "learning": .learning,
            "meeting": .meeting,
            "admin": .admin,
            "exercise": .exercise
        ]

        // Get user's high-energy activities
        let highEnergyFocusTypes = prefs.highEnergyActivities.compactMap { activityMapping[$0] }

        // Initialize activity-specific energy profiles
        for focusType in highEnergyFocusTypes {
            // Initialize profile dictionary if needed
            if activityEnergyProfiles[focusType] == nil {
                activityEnergyProfiles[focusType] = [:]
            }

            // Set high energy scores for peak hours
            for hour in prefs.personalEnergyPeaks {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                // Initialize with high score (5/6) for peak energy
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 5)
            }

            // Set low energy scores for sluggish hours
            for hour in prefs.personalEnergySlugs {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                // Initialize with low score (2/6) for sluggish energy
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 2)
            }
        }

        // Also initialize general energy profiles (not activity-specific)
        for hour in prefs.personalEnergyPeaks {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 5)
        }

        for hour in prefs.personalEnergySlugs {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 2)
        }

        // Save initialized profiles
        saveEnergyProfiles()
        saveActivityEnergyProfiles()

        // Mark as initialized
        UserDefaults.standard.set(true, forKey: UserPreferencesManager.Keys.smartModeInitialized)

        AppLogger.success("Smart Mode baseline initialized with user's energy patterns", category: .energy)
        AppLogger.debug("Peak hours: \(prefs.personalEnergyPeaks)", category: .energy)
        AppLogger.debug("Sluggish hours: \(prefs.personalEnergySlugs)", category: .energy)
        AppLogger.debug("High-energy activities: \(prefs.highEnergyActivities)", category: .energy)
    }

    // MARK: - Data Models
    
    struct FocusBlock: Codable, Identifiable {
        let id: UUID
        let title: String
        let startTime: Date
        let duration: TimeInterval
        let tcmPhase: String
        let type: FocusBlockType
        let eventIdentifier: String? // For calendar sync
        let reminderOffsetMinutes: Int? // For notifications
        let createdAt: Date

        // Energy feedback data
        var reportedEnergyLevel: Int? // 1-5 scale
        var contextTags: [ContextTag] = []
        var feedbackSubmittedAt: Date?
        
        // Actual duration tracking
        var actualDuration: TimeInterval? // Actual duration when stopped early
        var stoppedAt: Date? // When the block was stopped early

        // Computed properties
        var endTime: Date {
            return startTime.addingTimeInterval(duration)
        }
        
        var actualEndTime: Date {
            if let actualDuration = actualDuration {
                return startTime.addingTimeInterval(actualDuration)
            }
            return endTime
        }
        
        var wasStoppedEarly: Bool {
            return actualDuration != nil
        }

        init(title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil) {
            self.id = UUID()
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = Date()
        }
        
        // Initializer for updating existing blocks with actual duration
        init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil, actualDuration: TimeInterval? = nil, stoppedAt: Date? = nil) {
            self.id = id
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = createdAt
            self.reportedEnergyLevel = reportedEnergyLevel
            self.contextTags = contextTags
            self.feedbackSubmittedAt = feedbackSubmittedAt
            self.actualDuration = actualDuration
            self.stoppedAt = stoppedAt
        }
        
        // Full initializer for updates (preserving all properties)
        init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil) {
            self.id = id
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = createdAt
            self.reportedEnergyLevel = reportedEnergyLevel
            self.contextTags = contextTags
            self.feedbackSubmittedAt = feedbackSubmittedAt
            self.actualDuration = nil
            self.stoppedAt = nil
        }

        // Copy constructor with modified start time
        init(copying existing: FocusBlock, newStartTime: Date) {
            self.id = existing.id
            self.title = existing.title
            self.startTime = newStartTime
            self.duration = existing.duration
            self.tcmPhase = existing.tcmPhase
            self.type = existing.type
            self.eventIdentifier = existing.eventIdentifier
            self.reminderOffsetMinutes = existing.reminderOffsetMinutes
            self.createdAt = existing.createdAt
        }

        var status: FocusBlockStatus {
            let now = Date()
            // Use actualEndTime to properly handle blocks stopped early
            let effectiveEndTime = actualEndTime

            if now >= startTime && now <= effectiveEndTime {
                return .active
            } else if now > effectiveEndTime {
                return .completed
            } else {
                return .scheduled
            }
        }
    }

    enum FocusBlockType: String, CaseIterable, Codable {
        case deepWork = "Deep Work"
        case creative = "Creative"
        case admin = "Admin"
        case learning = "Learning"
        case meeting = "Meeting"
        case exercise = "Exercise"
        case recovery = "Recovery"
        case meal = "Meal"

        var icon: String {
            switch self {
            case .deepWork: return "brain.head.profile"
            case .creative: return "paintbrush.fill"
            case .admin: return "doc.text.fill"
            case .learning: return "book.fill"
            case .meeting: return "person.2.fill"
            case .exercise: return "figure.run"
            case .recovery: return "leaf.fill"
            case .meal: return "fork.knife"
            }
        }

        var color: Color {
            switch self {
            case .deepWork: return .blue
            case .creative: return .purple
            case .admin: return .orange
            case .learning: return .green
            case .meeting: return .red
            case .exercise: return .pink
            case .recovery: return .mint
            case .meal: return .brown
            }
        }
    }

    enum ContextTag: String, CaseIterable, Codable {
        // Sleep factors
        case goodSleep = "Good Sleep"
        case poorSleep = "Poor Sleep"
        case earlyWakeup = "Early Wakeup"

        // Physical factors
        case hadCoffee = "Had Coffee"
        case postMeal = "Post Meal"
        case dehydrated = "Dehydrated"
        case exercised = "Exercised Today"

        // Mental factors
        case stressed = "Stressed"
        case motivated = "Motivated"
        case distracted = "Distracted"
        case flowState = "In Flow"

        // Environmental
        case noisyEnvironment = "Noisy"
        case perfectSetup = "Perfect Setup"
        case interruptions = "Many Interruptions"

        var icon: String {
            switch self {
            case .goodSleep: return "bed.double.fill"
            case .poorSleep: return "bed.double"
            case .earlyWakeup: return "sun.min"
            case .hadCoffee: return "cup.and.saucer.fill"
            case .postMeal: return "fork.knife"
            case .dehydrated: return "drop"
            case .exercised: return "figure.run"
            case .stressed: return "exclamationmark.triangle.fill"
            case .motivated: return "flame.fill"
            case .distracted: return "brain.head.profile"
            case .flowState: return "bolt.fill"
            case .noisyEnvironment: return "speaker.wave.2.fill"
            case .perfectSetup: return "checkmark.circle.fill"
            case .interruptions: return "phone.fill"
            }
        }

        var color: Color {
            switch self {
            case .goodSleep, .perfectSetup, .motivated, .flowState: return .green
            case .poorSleep, .stressed, .noisyEnvironment, .interruptions, .distracted: return .red
            case .hadCoffee, .exercised: return .blue
            case .earlyWakeup, .postMeal: return .orange
            case .dehydrated: return .cyan
            }
        }
    }

    struct EnergyProfile: Codable {
        let hour: Int
        var avgReportedScore: Double
        var samples: Int
        var lastUpdated: Date
        var feedbackHistory: [FeedbackDataPoint]  // NEW: Full feedback history with metadata

        private let maxHistorySize = 200  // Cap history to prevent unbounded growth

        init(hour: Int) {
            self.hour = hour
            self.avgReportedScore = 3.0 // Default to middle energy
            self.samples = 0
            self.lastUpdated = Date()
            self.feedbackHistory = []
        }

        // MARK: - Custom Decoding (for backward compatibility)
        enum CodingKeys: String, CodingKey {
            case hour, avgReportedScore, samples, lastUpdated, feedbackHistory
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            hour = try container.decode(Int.self, forKey: .hour)
            avgReportedScore = try container.decode(Double.self, forKey: .avgReportedScore)
            samples = try container.decode(Int.self, forKey: .samples)
            lastUpdated = try container.decode(Date.self, forKey: .lastUpdated)

            // Backward compatibility: feedbackHistory is optional, default to empty array
            feedbackHistory = (try? container.decode([FeedbackDataPoint].self, forKey: .feedbackHistory)) ?? []
        }

        // MARK: - Legacy addFeedback (kept for backward compatibility)
        mutating func addFeedback(score: Int) {
            // Create a simple FeedbackDataPoint with minimal metadata
            let dataPoint = FeedbackDataPoint(
                timestamp: Date(),
                energyScore: score,
                duration: nil,  // Unknown duration for legacy calls
                contextTags: [],
                performanceScore: nil,
                source: .focusBlock  // Assume focus block for legacy
            )

            addFeedback(dataPoint)
        }

        // MARK: - New addFeedback with full metadata
        mutating func addFeedback(_ dataPoint: FeedbackDataPoint) {
            // Add to history
            feedbackHistory.append(dataPoint)

            // Cap history size to prevent unbounded growth
            if feedbackHistory.count > maxHistorySize {
                feedbackHistory.removeFirst()
            }

            // Update legacy fields for backward compatibility
            let weight = 1.0
            let timeDecayFactor = max(0.1, 1.0 - (Date().timeIntervalSince(lastUpdated) / AppConstants.Duration.hours(30 * 24)))

            avgReportedScore = (avgReportedScore * Double(samples) * timeDecayFactor + Double(dataPoint.energyScore) * weight) / (Double(samples) * timeDecayFactor + weight)
            samples += 1
            lastUpdated = Date()
        }
    }

    struct EnergyInsight: Identifiable, Codable {
        let id: UUID
        let type: InsightType
        let title: String
        let message: String
        let confidence: Double // 0.0-1.0
        let actionable: Bool
        let createdAt: Date
        let relevantHours: [Int]
        let relevantTags: [ContextTag]

        init(type: InsightType, title: String, message: String, confidence: Double, actionable: Bool = true, relevantHours: [Int] = [], relevantTags: [ContextTag] = []) {
            self.id = UUID()
            self.type = type
            self.title = title
            self.message = message
            self.confidence = confidence
            self.actionable = actionable
            self.createdAt = Date()
            self.relevantHours = relevantHours
            self.relevantTags = relevantTags
        }
    }

    enum InsightType: String, Codable, CaseIterable {
        case energyPeak = "Energy Peak"
        case energyDip = "Energy Dip"
        case contextualPattern = "Contextual Pattern"
        case activityMismatch = "Activity Mismatch"
        case weeklyPattern = "Weekly Pattern"
        case improvement = "Improvement"

        var icon: String {
            switch self {
            case .energyPeak: return "arrow.up.circle.fill"
            case .energyDip: return "arrow.down.circle.fill"
            case .contextualPattern: return "lightbulb.fill"
            case .activityMismatch: return "exclamationmark.triangle.fill"
            case .weeklyPattern: return "calendar.circle.fill"
            case .improvement: return "checkmark.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .energyPeak, .improvement: return .green
            case .energyDip, .activityMismatch: return .orange
            case .contextualPattern, .weeklyPattern: return .blue
            }
        }
    }

    enum FocusBlockStatus {
        case scheduled
        case active
        case completed
    }

    struct IntelligentSuggestion: Identifiable {
        let id = UUID()
        let type: SuggestionType
        let activityType: FocusBlockType
        let suggestedHour: Int
        let confidence: Double
        let reason: String
        let energyScore: Double

        enum SuggestionType {
            case optimalTiming
            case contextualNudge
            case energyBoost
        }
    }

    // MARK: - Persistence Methods

    private func loadFocusBlocks() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.debug("No saved focus blocks found", category: .focusBlock)
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            focusBlocks = try decoder.decode([FocusBlock].self, from: data)
            AppLogger.info("Loaded \(focusBlocks.count) focus blocks", category: .focusBlock)

            // Clean up old blocks (older than 7 days)
            self.cleanupOldBlocks()
        } catch {
            AppLogger.error("Error loading focus blocks: \(error)", category: .focusBlock)
            focusBlocks = []
        }
    }

    private func saveFocusBlocks() {
        // Debounce saves to avoid excessive writes
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            self.performSave()
        }
    }
    
    // Public method to trigger save from external managers
    func triggerSave() {
        saveFocusBlocks()
    }

    private func performSave() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(focusBlocks)
            UserDefaults.standard.set(data, forKey: saveKey)
            AppLogger.debug("Saved \(focusBlocks.count) focus blocks", category: .focusBlock)
        } catch {
            AppLogger.error("Error saving focus blocks: \(error)", category: .focusBlock)
        }
    }

    private func cleanupOldBlocks() {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let initialCount = focusBlocks.count
        focusBlocks.removeAll { block in
            block.endTime < sevenDaysAgo
        }

        if focusBlocks.count != initialCount {
            AppLogger.info("Cleaned up \(initialCount - focusBlocks.count) old focus blocks", category: .focusBlock)
            saveFocusBlocks()
        }
    }

    // MARK: - CRUD Operations

    func addFocusBlock(_ block: FocusBlock) throws {
        // Start loading state
        Task { @MainActor in
            LoadingStateManager.shared.startLoading(operation: .focusBlockCreation)
        }
        
        defer {
            Task { @MainActor in
                LoadingStateManager.shared.completeLoading(operation: .focusBlockCreation)
            }
        }
        
        // Validate the focus block before adding
        let validationResult = FocusBlockValidator.validateFocusBlock(
            block,
            existingBlocks: focusBlocks,
            calendarManager: calendarManager
        )
        
        switch validationResult {
        case .valid:
            break // Continue with adding the block
        case .invalid(let error):
            AppLogger.error("Focus block validation failed: \(error.localizedDescription)", category: .focusBlock)
            throw error
        }
        
        var newBlock = block

        // Add to calendar if calendar manager is available
        if let calendarManager = calendarManager {
            Task { @MainActor in
                LoadingStateManager.shared.startLoading(operation: .calendarSync)
            }
            
            let calendarValidation = FocusBlockValidator.validateCalendarSync(
                block: block,
                calendarManager: calendarManager
            )
            
            switch calendarValidation {
            case .valid:
                if let eventIdentifier = calendarManager.addFocusBlockToCalendar(block) {
                    // Refresh calendar events to update conflict detection
                    calendarManager.refreshTodayEvents()

                    // Create new block with calendar event identifier
                    newBlock = FocusBlock(
                        title: block.title,
                        startTime: block.startTime,
                        duration: block.duration,
                        tcmPhase: block.tcmPhase,
                        type: block.type,
                        eventIdentifier: eventIdentifier,
                        reminderOffsetMinutes: block.reminderOffsetMinutes
                    )
                }
            case .invalid(let error):
                // Log calendar sync failure but don't prevent block creation
                AppLogger.warning("Calendar sync failed: \(error.localizedDescription)", category: .focusBlock)
            }
            
            Task { @MainActor in
                LoadingStateManager.shared.completeLoading(operation: .calendarSync)
            }
        }

        // Check for duplicate IDs before adding (safeguard)
        if focusBlocks.contains(where: { $0.id == newBlock.id }) {
            AppLogger.warning("[DUPLICATE_PREVENTION] Block with ID \(newBlock.id) already exists, updating instead of adding", category: .focusBlock)
            updateFocusBlock(newBlock)
            return
        }

        focusBlocks.append(newBlock)
        focusBlocks.sort { $0.startTime < $1.startTime }
        saveFocusBlocks()

        // Notify observers that focus blocks changed
        NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)

        // Record activity for streak tracking
        StreakManager.shared.recordActivity()

        AppLogger.info("Added focus block: \(newBlock.title) at \(newBlock.startTime)", category: .focusBlock)
    }

    func updateFocusBlock(_ block: FocusBlock) {
        if let index = focusBlocks.firstIndex(where: { $0.id == block.id }) {
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(block)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }

            focusBlocks[index] = block
            focusBlocks.sort { $0.startTime < $1.startTime }
            saveFocusBlocks()

            // Notify observers that focus blocks changed
            NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)

            AppLogger.info("Updated focus block: \(block.title)", category: .focusBlock)
        }
    }

    func extendFocusBlock(_ blockId: UUID, byMinutes: Int) {
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]
            let extensionTime = TimeInterval(byMinutes * 60) // Convert minutes to seconds
            
            // Create updated block with extended duration
            let updatedBlock = FocusBlock(
                id: block.id,
                title: block.title,
                startTime: block.startTime,
                duration: block.duration + extensionTime,
                tcmPhase: block.tcmPhase,
                type: block.type,
                eventIdentifier: block.eventIdentifier,
                reminderOffsetMinutes: block.reminderOffsetMinutes,
                createdAt: block.createdAt,
                reportedEnergyLevel: block.reportedEnergyLevel,
                contextTags: block.contextTags,
                feedbackSubmittedAt: block.feedbackSubmittedAt,
                actualDuration: block.actualDuration,
                stoppedAt: block.stoppedAt
            )
            
            // Update the block in the array
            focusBlocks[index] = updatedBlock
            
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(updatedBlock)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }

            // Save the changes
            saveFocusBlocks()

            // Force UI update
            DispatchQueue.main.async {
                self.objectWillChange.send()
                // Notify observers that focus blocks changed
                NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)
            }

            AppLogger.info("Extended focus block '\(updatedBlock.title)' by \(byMinutes) minutes", category: .focusBlock)
            AppLogger.debug("New duration: \(Int(updatedBlock.duration/60)) minutes", category: .focusBlock)
        } else {
            AppLogger.warning("Focus block with ID \(blockId) not found for extension", category: .focusBlock)
        }
    }

    func deleteFocusBlock(_ block: FocusBlock) {
        // Remove from calendar if calendar manager is available
        if let calendarManager = calendarManager {
            _ = calendarManager.removeFocusBlockFromCalendar(block)
            // Refresh calendar events to update conflict detection
            calendarManager.refreshTodayEvents()
        }

        focusBlocks.removeAll { $0.id == block.id }
        saveFocusBlocks()

        // Notify observers that focus blocks changed
        NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)

        AppLogger.info("Deleted focus block: \(block.title)", category: .focusBlock)
    }

    func deleteFocusBlock(withId id: UUID) {
        // Find the block first to remove from calendar
        if let block = focusBlocks.first(where: { $0.id == id }) {
            if let calendarManager = calendarManager {
                _ = calendarManager.removeFocusBlockFromCalendar(block)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }
        }

        focusBlocks.removeAll { $0.id == id }
        saveFocusBlocks()

        // Notify observers that focus blocks changed
        NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)

        AppLogger.info("Deleted focus block with ID: \(id)", category: .focusBlock)
    }
    
    func stopFocusBlock(withId id: UUID) {
        guard let index = focusBlocks.firstIndex(where: { $0.id == id }) else {
            AppLogger.warning("Focus block with ID \(id) not found", category: .focusBlock)
            return
        }
        
        let block = focusBlocks[index]
        let now = Date()
        let actualDuration = now.timeIntervalSince(block.startTime)
        
        AppLogger.info("Stopping focus block '\(block.title)' - Duration: \(Int(actualDuration/60)) minutes", category: .focusBlock)
        
        // Create updated block with actual duration
        let updatedBlock = FocusBlock(
            id: block.id,
            title: block.title,
            startTime: block.startTime,
            duration: block.duration,
            tcmPhase: block.tcmPhase,
            type: block.type,
            eventIdentifier: block.eventIdentifier,
            reminderOffsetMinutes: block.reminderOffsetMinutes,
            createdAt: block.createdAt,
            reportedEnergyLevel: block.reportedEnergyLevel,
            contextTags: block.contextTags,
            feedbackSubmittedAt: block.feedbackSubmittedAt,
            actualDuration: actualDuration,
            stoppedAt: now
        )
        
        // Update the block in the array
        focusBlocks[index] = updatedBlock
        
        // Immediately save the changes (don't use debounced save for stop operations)
        performSave()
        
        // Update calendar event if needed
        if let calendarManager = calendarManager {
            let success = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            AppLogger.debug("Calendar update result: \(success)", category: .calendar)
            // Refresh calendar events to update conflict detection
            calendarManager.refreshTodayEvents()
        }

        // Force UI update by triggering objectWillChange after all updates are complete
        DispatchQueue.main.async {
            self.objectWillChange.send()
            // Trigger feedback check in MainAppView
            self.feedbackTrigger += 1

            // Also trigger feedback manager if available
            if let feedbackManager = self.feedbackManager {
                feedbackManager.triggerFeedbackCheck()
            }

            // Post notification for GoalManager to check baseline establishment
            AppLogger.debug("Posting FocusBlocksChanged notification after stopping focus block", category: .goals)
            NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)
        }

        AppLogger.info("Stopped focus block: \(block.title) - Actual duration: \(Int(actualDuration/60)) minutes", category: .focusBlock)
        AppLogger.debug("Original duration: \(Int(block.duration/60)) minutes", category: .focusBlock)
        AppLogger.debug("Actual end time: \(updatedBlock.actualEndTime)", category: .focusBlock)
        AppLogger.debug("Original end time: \(block.endTime)", category: .focusBlock)
        
        // Debug: Check if the updated block is actually in the array
        if let updatedBlockInArray = focusBlocks.first(where: { $0.id == updatedBlock.id }) {
            AppLogger.debug("Updated block in array - Was stopped early: \(updatedBlockInArray.wasStoppedEarly)", category: .focusBlock)
            AppLogger.debug("Updated block in array - Actual duration: \(updatedBlockInArray.actualDuration ?? 0)", category: .focusBlock)
        } else {
            AppLogger.error("Updated block not found in array!", category: .focusBlock)
        }
    }

    // MARK: - Conflict Detection

    func hasConflict(startTime: Date, duration: TimeInterval, excludingId: UUID? = nil) -> Bool {
        let endTime = startTime.addingTimeInterval(duration)

        // Debug logging
        if let excludingId = excludingId {
            AppLogger.debug("[CONFLICT_CHECK] Checking conflicts for \(startTime) - \(endTime), excluding \(excludingId)", category: .focusBlock)
            AppLogger.debug("[CONFLICT_CHECK] Total blocks in array: \(focusBlocks.count)", category: .focusBlock)
        }

        // Check conflicts with existing focus blocks
        let conflictingBlock = focusBlocks.first { block in
            // Skip the block we're editing
            if let excludingId = excludingId, block.id == excludingId {
                AppLogger.debug("[CONFLICT_CHECK] Skipping block with ID \(block.id) (matches excludingId)", category: .focusBlock)
                return false
            }

            // Check conflicts on the same day OR if they span across days
            let calendar = Calendar.current
            let isSameDay = calendar.isDate(startTime, inSameDayAs: block.startTime)
            let spansDays = !calendar.isDate(startTime, inSameDayAs: block.actualEndTime) || 
                           !calendar.isDate(block.startTime, inSameDayAs: endTime)
            
            // Only check conflicts if they're on the same day or span across days
            guard isSameDay || spansDays else {
                return false
            }

            // Check for time overlap: two intervals overlap if max(start1, start2) < min(end1, end2)
            let overlapStart = max(startTime, block.startTime)
            let overlapEnd = min(endTime, block.actualEndTime)
            let hasOverlap = overlapStart < overlapEnd

            if hasOverlap {
                let conflictType = spansDays ? "cross-day" : "same-day"
                AppLogger.warning("[CONFLICT_CHECK] Found \(conflictType) conflict with block ID \(block.id): \(block.title) at \(block.startTime) - \(block.actualEndTime)", category: .focusBlock)
            }

            return hasOverlap
        }

        let focusBlockConflict = conflictingBlock != nil

        // Only check calendar conflicts if we have a calendar manager and we're scheduling for today
        // AND we don't already have a focus block conflict (to avoid double-counting)
        let calendarConflict: Bool
        if !focusBlockConflict, // Only check calendar if no focus block conflict
           let calendarManager = calendarManager,
           Calendar.current.isDateInToday(startTime) {

            // Get list of focus block event IDs to exclude (avoid conflicts with our own events)
            let focusBlockEventIds = focusBlocks.compactMap { $0.eventIdentifier }
            
            // Enhanced logging for debugging
            AppLogger.debug("[CONFLICT_CHECK] Excluding \(focusBlockEventIds.count) focus block events from calendar conflict check", category: .focusBlock)
            if !focusBlockEventIds.isEmpty {
                AppLogger.debug("[CONFLICT_CHECK] Focus block event IDs: \(focusBlockEventIds.joined(separator: ", "))", category: .focusBlock)
            }

            // Use improved calendar conflict detection that excludes focus block events
            calendarConflict = calendarManager.hasCalendarConflictExcluding(
                startTime: startTime,
                duration: duration,
                excludingEventIds: Set(focusBlockEventIds)
            )
        } else {
            calendarConflict = false
        }

        let hasConflict = focusBlockConflict || calendarConflict

        // Enhanced debug logging with more detailed information
        if hasConflict {
            let conflictDetails = buildConflictDetails(
                startTime: startTime,
                endTime: endTime,
                focusBlockConflict: focusBlockConflict,
                calendarConflict: calendarConflict,
                conflictingBlock: conflictingBlock
            )
            AppLogger.warning("Conflict detected: \(conflictDetails)", category: .schedule)
            
            // Generate conflict resolution suggestions
            let conflictingEvents = calendarManager?.todayEvents.filter { event in
                guard let eventStart = event.startDate, let eventEnd = event.endDate else { return false }
                return max(startTime, eventStart) < min(endTime, eventEnd)
            } ?? []
            
            let resolution = ConflictResolutionEngine.analyzeConflicts(
                startTime: startTime,
                duration: duration,
                conflictingBlocks: conflictingBlock.map { [$0] } ?? [],
                conflictingEvents: conflictingEvents,
                focusBlockManager: self,
                calendarManager: calendarManager ?? CalendarManager.shared
            )
            
            AppLogger.info("Conflict resolution suggestions: \(resolution.suggestions.count) options available", category: .schedule)
            for (index, suggestion) in resolution.suggestions.prefix(3).enumerated() {
                AppLogger.debug("Suggestion \(index + 1): \(suggestion.title) (Impact: \(suggestion.impact)%)", category: .schedule)
            }
        }

        return hasConflict
    }
    
    /// Build detailed conflict information for logging
    private func buildConflictDetails(
        startTime: Date,
        endTime: Date,
        focusBlockConflict: Bool,
        calendarConflict: Bool,
        conflictingBlock: FocusBlock?
    ) -> String {
        let timeRange = "\(DateFormatterCache.shortTime.string(from: startTime))-\(DateFormatterCache.shortTime.string(from: endTime))"
        let conflictTypes = [focusBlockConflict ? "FB" : nil, calendarConflict ? "CAL" : nil].compactMap { $0 }.joined(separator: "+")
        
        var details = "\(timeRange) (\(conflictTypes))"
        
        if let block = conflictingBlock {
            let blockTimeRange = "\(DateFormatterCache.shortTime.string(from: block.startTime))-\(DateFormatterCache.shortTime.string(from: block.actualEndTime))"
            details += " | Conflicting block: '\(block.title)' \(blockTimeRange)"
        }
        
        // Add cross-day detection
        let calendar = Calendar.current
        let isCrossDay = !calendar.isDate(startTime, inSameDayAs: endTime)
        if isCrossDay {
            details += " | Cross-day conflict"
        }
        
        return details
    }

    func getUpcomingBlocks() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { $0.endTime > now }
    }

    func getActiveBlock() -> FocusBlock? {
        let now = Date()
        return focusBlocks.first { block in
            // If block was stopped early, it's no longer active
            if block.wasStoppedEarly {
                return false
            }
            // Otherwise, check if current time is within the planned duration
            return now >= block.startTime && now <= block.endTime
        }
    }
    
    func markFocusBlockCompleted(_ block: FocusBlock) {
        // Remove the completed block
        deleteFocusBlock(block)
        
        // Could add analytics or completion tracking here
        AppLogger.info("Focus block '\(block.title)' marked as completed", category: .focusBlock)
    }
    
    /// Extends an existing focus block by adding additional time to its duration
    ///
    /// This method allows users to extend their current focus session without losing progress.
    /// The block's duration is increased by the specified number of minutes, and the calendar
    /// event is automatically updated if calendar sync is enabled.
    ///
    /// Use Cases:
    /// - User is in a productive flow state and wants to continue working
    /// - Task is taking longer than initially estimated
    /// - User wants to adjust their schedule in real-time
    ///
    /// - Parameters:
    ///   - id: The unique identifier of the focus block to extend
    ///   - additionalMinutes: Number of minutes to add to the current duration (default: 30)
    ///
    /// - Note: The extension preserves all existing block data including energy feedback,
    ///         context tags, and actual duration tracking.
    ///
    /// - Warning: This does not check for conflicts with subsequent blocks or calendar events.
    ///            Consider implementing conflict detection in future versions.
    func extendFocusBlock(withId id: UUID, additionalMinutes: Int = 30) {
        guard let index = focusBlocks.firstIndex(where: { $0.id == id }) else {
            AppLogger.warning("Focus block with ID \(id) not found", category: .focusBlock)
            return
        }
        
        let block = focusBlocks[index]
        let newDuration = block.duration + TimeInterval(additionalMinutes * 60)
        
        AppLogger.info("Extending focus block '\(block.title)' by \(additionalMinutes) minutes", category: .focusBlock)
        
        // Create updated block with extended duration
        let updatedBlock = FocusBlock(
            id: block.id,
            title: block.title,
            startTime: block.startTime,
            duration: newDuration,
            tcmPhase: block.tcmPhase,
            type: block.type,
            eventIdentifier: block.eventIdentifier,
            reminderOffsetMinutes: block.reminderOffsetMinutes,
            createdAt: block.createdAt,
            reportedEnergyLevel: block.reportedEnergyLevel,
            contextTags: block.contextTags,
            feedbackSubmittedAt: block.feedbackSubmittedAt,
            actualDuration: block.actualDuration,
            stoppedAt: block.stoppedAt
        )
        
        // Update the block in the array
        focusBlocks[index] = updatedBlock
        
        // Immediately save the changes
        performSave()
        
        // Update calendar event if needed
        if let calendarManager = calendarManager {
            let success = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            AppLogger.debug("Calendar update result: \(success)", category: .calendar)
        }
        
        // Force UI update
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }

        AppLogger.success("Extended focus block: \(block.title) - New duration: \(Int(newDuration/60)) minutes", category: .focusBlock)
    }

    // MARK: - Smart Suggestions

    func getNextAvailableSlot(duration: TimeInterval = 90 * 60, preferredTimes: [Int] = [9, 15, 19]) -> Date {
        let now = Date()
        let calendar = Calendar.current

        // Try today first
        for hour in preferredTimes {
            if let slot = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) {
                if slot > now && !hasConflict(startTime: slot, duration: duration) {
                    return slot
                }
            }
        }

        // Try tomorrow at 9 AM
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           let slot = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
            return slot
        }

        // Fallback to now + 1 hour
        return now.addingTimeInterval(AppConstants.Duration.oneHour)
    }

    func getTCMRecommendation(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)
        switch hour {
        case 9..<11: return "Spleen Time - Peak mental clarity"
        case 11..<13: return "Heart Time - Social interactions"
        case 13..<15: return "Small Intestine Time - Processing work"
        case 15..<17: return "Bladder Time - Deep focus"
        case 17..<19: return "Kidney Time - Creative work"
        case 19..<21: return "Pericardium Time - Reflection"
        default: return "Energy transition period"
        }
    }

    // MARK: - Energy Profile Management

    private func loadEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: energyProfilesKey) else {
            AppLogger.debug("No stored energy profiles found", category: .energy)
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            energyProfiles = try decoder.decode([Int: EnergyProfile].self, from: data)
            AppLogger.info("Loaded \(energyProfiles.count) energy profiles", category: .energy)
        } catch {
            AppLogger.error("Error loading energy profiles: \(error)", category: .energy)
            energyProfiles = [:]
        }
    }

    private func saveEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(energyProfiles)
            UserDefaults.standard.set(data, forKey: energyProfilesKey)
            AppLogger.debug("Saved \(energyProfiles.count) energy profiles", category: .energy)
        } catch {
            AppLogger.error("Error saving energy profiles: \(error)", category: .energy)
        }
    }

    private func updateEnergyProfile(for hour: Int, with energyLevel: Int) {
        // Legacy method - create basic FeedbackDataPoint
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateEnergyProfile(for: hour, with: dataPoint)
    }

    // NEW: Update with full feedback metadata
    private func updateEnergyProfile(for hour: Int, with dataPoint: FeedbackDataPoint) {
        if energyProfiles[hour] == nil {
            energyProfiles[hour] = EnergyProfile(hour: hour)
        }
        energyProfiles[hour]?.addFeedback(dataPoint)
        saveEnergyProfiles()

        // Invalidate cache for this hour
        energyScoreCache.removeValue(forKey: hour)
    }

    func getUserEnergyScore(for hour: Int) -> Double {
        // Check cache first
        if let cached = energyScoreCache[hour],
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration {
            return cached.score
        }

        // Calculate score
        // 1. Base TCM energy score
        let systemScore = getTCMEnergyScore(for: hour)

        // 2. Onboarding preferences adjustment (50% weight - user explicitly told us their patterns)
        let onboardingAdjustment = getOnboardingEnergyAdjustmentGeneral(for: hour)
        var onboardingAdjustedScore = systemScore + (onboardingAdjustment * 0.50)

        // 3. Sleep debt adjustment (NEW - from HealthKit)
        if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
            let sleepDebtHours = healthKit.sleepDebtHours
            // 12.5% energy penalty per hour of sleep debt (compounding)
            let sleepPenalty = sleepDebtHours * AppConstants.SleepDebt.energyPenaltyPerHour
            onboardingAdjustedScore = max(AppConstants.SleepDebt.minimumEnergyScore, onboardingAdjustedScore - sleepPenalty)
        }

        // 4. Apply adaptive learning (stage-aware user feedback)
        let finalScore: Double
        if let userProfile = energyProfiles[hour], userProfile.samples > 0 {
            // Get current learning stage
            let stage = getCurrentLearningStage()

            // Calculate user feedback score using stage-specific algorithm
            let userFeedbackScore = getUserFeedbackScore(profile: userProfile, stage: stage, hour: hour)

            // Dynamic blending ratio: start with 10% user data, grow to 35% with more samples
            let maxUserWeight = 0.35
            let blendRatio = min(maxUserWeight, Double(userProfile.samples) / 20.0 * maxUserWeight)

            // Blend: Sleep-adjusted onboarding base + Stage-aware user feedback
            finalScore = (1.0 - blendRatio) * onboardingAdjustedScore + blendRatio * userFeedbackScore
        } else {
            // No user feedback yet, return sleep-adjusted onboarding score
            finalScore = onboardingAdjustedScore
        }

        // Cache the result
        energyScoreCache[hour] = (finalScore, Date())

        return finalScore
    }

    // MARK: - Adaptive Learning System

    /// Get current learning stage based on system metrics
    func getCurrentLearningStage() -> LearningStage {
        // Recalculate metrics every 5 minutes or on first call
        let shouldRecalculate: Bool
        if let lastCalculation = lastMetricsCalculation {
            shouldRecalculate = Date().timeIntervalSince(lastCalculation) > 300
        } else {
            shouldRecalculate = true
        }

        if shouldRecalculate {
            cachedSystemMetrics = LearningStageEngine.calculateMetrics(from: energyProfiles)
            lastMetricsCalculation = Date()

            let newStage = cachedSystemMetrics?.determineLearningStage() ?? .unified
            if newStage != currentLearningStage {
                currentLearningStage = newStage
                AppLogger.info("Learning stage upgraded to: \(newStage.displayName)", category: .energy)
            }
        }

        return currentLearningStage
    }

    /// Get system metrics (for UI display)
    func getSystemMetrics() -> SystemMetrics {
        if cachedSystemMetrics == nil {
            _ = getCurrentLearningStage()  // Trigger calculation
        }
        return cachedSystemMetrics ?? SystemMetrics(
            totalSamples: 0,
            hoursCovered: 0,
            contextTagUsage: 0,
            avgSamplesPerHour: 0,
            focusBlockRatio: 0,
            recentActivityDays: 0
        )
    }

    /// Calculate user feedback score using stage-specific algorithm
    private func getUserFeedbackScore(profile: EnergyProfile, stage: LearningStage, hour: Int) -> Double {
        let feedbackHistory = profile.feedbackHistory

        switch stage {
        case .unified:
            return AdaptiveLearningAlgorithms.calculateUnifiedScore(feedbackHistory: feedbackHistory)

        case .qualityWeighted:
            return AdaptiveLearningAlgorithms.calculateQualityWeightedScore(feedbackHistory: feedbackHistory)

        case .contextAware:
            let currentDayOfWeek = Calendar.current.component(.weekday, from: Date())
            return AdaptiveLearningAlgorithms.calculateContextAwareScore(
                feedbackHistory: feedbackHistory,
                currentDayOfWeek: currentDayOfWeek,
                hour: hour
            )
        }
    }

    func getTCMEnergyScore(for hour: Int) -> Double {
        // TCM + Neuroscience: Energy pattern relative to wake time
        // Based on Huberman Lab research + TCM circadian principles
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }

    func getCompletedBlocksAwaitingFeedback() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { block in
            let blockEndTime = block.actualEndTime
            return blockEndTime <= now && // Block has ended (includes blocks stopped at current second)
                   now.timeIntervalSince(blockEndTime) < AppConstants.Duration.oneHour && // Within 1 hour of completion
                   block.reportedEnergyLevel == nil // No feedback yet
        }
    }

    // MARK: - Activity-Specific Energy Management

    private func loadActivityEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: activityEnergyProfilesKey) else {
            AppLogger.debug("No stored activity energy profiles found", category: .energy)
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            activityEnergyProfiles = try decoder.decode([FocusBlockType: [Int: EnergyProfile]].self, from: data)
            AppLogger.info("Loaded activity profiles for \(activityEnergyProfiles.count) activity types", category: .energy)
        } catch {
            AppLogger.error("Error loading activity energy profiles: \(error)", category: .energy)
            activityEnergyProfiles = [:]
        }
    }

    private func saveActivityEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(activityEnergyProfiles)
            UserDefaults.standard.set(data, forKey: activityEnergyProfilesKey)
            AppLogger.debug("Saved activity profiles for \(activityEnergyProfiles.count) activity types", category: .energy)
        } catch {
            AppLogger.error("Error saving activity energy profiles: \(error)", category: .energy)
        }
    }

    func submitEnergyFeedback(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag]) {
        // Find and update the focus block
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmBaselineScore = getTCMEnergyScore(for: hour)

            // Log feedback submission
            let startTimeStr = DateFormatterCache.shortTime.string(from: block.startTime)
            let durationMin = Int((block.actualDuration ?? block.duration) / 60)
            let energyEmoji = EnergyHelpers.getEnergyEmoji(for: energyLevel)

            AppLogger.info("FEEDBACK SUBMITTED", category: .feedback)
            AppLogger.debug("Block: \(block.title) @ \(startTimeStr) (\(durationMin) min)", category: .feedback)
            AppLogger.debug("Type: \(block.type.rawValue)", category: .feedback)
            AppLogger.debug("User Energy: \(energyLevel)/5 \(energyEmoji)", category: .feedback)

            if !contextTags.isEmpty {
                let tagNames = contextTags.map { $0.rawValue }.joined(separator: ", ")
                AppLogger.debug("Context: [\(tagNames)]", category: .feedback)
            }

            // Capture BEFORE state for general energy profile
            let beforeGeneralProfile = energyProfiles[hour]
            let beforeGeneralScore = beforeGeneralProfile?.avgReportedScore ?? 3.0
            let beforeGeneralSamples = beforeGeneralProfile?.samples ?? 0

            // Capture BEFORE state for activity-specific profile
            let beforeActivityProfile = activityEnergyProfiles[block.type]?[hour]
            let beforeActivityScore = beforeActivityProfile?.avgReportedScore ?? 3.0
            let beforeActivitySamples = beforeActivityProfile?.samples ?? 0

            // Update focus block
            focusBlocks[index].reportedEnergyLevel = energyLevel
            focusBlocks[index].contextTags = contextTags
            focusBlocks[index].feedbackSubmittedAt = Date()
            saveFocusBlocks()
            
            // Post notification for GoalManager to check baseline establishment
            AppLogger.debug("Posting FocusBlocksChanged notification after submitting energy feedback", category: .goals)
            NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)

            // Create comprehensive FeedbackDataPoint with all metadata
            let dataPoint = FeedbackDataPoint(
                timestamp: Date(),
                energyScore: energyLevel,
                duration: block.actualDuration ?? block.duration,
                contextTags: contextTags,
                performanceScore: nil,  // TODO: Add performance when collected
                source: .focusBlock
            )

            // Update general energy profile with full metadata
            updateEnergyProfile(for: hour, with: dataPoint)

            // Update activity-specific energy profile
            updateActivityEnergyProfile(for: block.type, hour: hour, dataPoint: dataPoint)

            // Capture AFTER state for general energy profile
            guard let afterGeneralProfile = energyProfiles[hour] else {
                AppLogger.error("Energy profile missing for hour \(hour) after update", category: .energy)
                return
            }
            let afterGeneralScore = afterGeneralProfile.avgReportedScore
            let afterGeneralSamples = afterGeneralProfile.samples
            let generalScoreChange = afterGeneralScore - beforeGeneralScore

            // Capture AFTER state for activity-specific profile
            guard let activityProfiles = activityEnergyProfiles[block.type],
                  let afterActivityProfile = activityProfiles[hour] else {
                AppLogger.error("Activity energy profile missing for \(block.type) at hour \(hour)", category: .energy)
                return
            }
            let afterActivityScore = afterActivityProfile.avgReportedScore
            let afterActivitySamples = afterActivityProfile.samples
            let activityScoreChange = afterActivityScore - beforeActivityScore

            // ═══════════════════════════════════════════════════════════════
            // 📈 DEBUG LOG: ENERGY PROFILE UPDATES
            // ═══════════════════════════════════════════════════════════════
            AppLogger.debug("GENERAL ENERGY PROFILE UPDATED (Hour: \(hour):00)", category: .energy)
            AppLogger.debug("Before: \(String(format: "%.2f", beforeGeneralScore)) (\(beforeGeneralSamples) samples)", category: .energy)
            AppLogger.debug("After:  \(String(format: "%.2f", afterGeneralScore)) (\(afterGeneralSamples) samples)", category: .energy)

            if generalScoreChange > 0 {
                AppLogger.debug("Change: +\(String(format: "%.2f", generalScoreChange)) ↗️ (improving)", category: .energy)
            } else if generalScoreChange < 0 {
                AppLogger.debug("Change: \(String(format: "%.2f", generalScoreChange)) ↘️ (declining)", category: .energy)
            } else {
                AppLogger.debug("Change: 0.00 → (stable)", category: .energy)
            }

            AppLogger.debug("ACTIVITY PROFILE UPDATED (\(block.type.rawValue) @ \(hour):00)", category: .energy)
            AppLogger.debug("Before: \(String(format: "%.2f", beforeActivityScore)) (\(beforeActivitySamples) samples)", category: .energy)
            AppLogger.debug("After:  \(String(format: "%.2f", afterActivityScore)) (\(afterActivitySamples) samples)", category: .energy)

            if activityScoreChange > 0 {
                AppLogger.debug("Change: +\(String(format: "%.2f", activityScoreChange)) ↗️ (improving)", category: .energy)
            } else if activityScoreChange < 0 {
                AppLogger.debug("Change: \(String(format: "%.2f", activityScoreChange)) ↘️ (declining)", category: .energy)
            } else {
                AppLogger.debug("Change: 0.00 → (stable)", category: .energy)
            }

            // ═══════════════════════════════════════════════════════════════
            // 🧠 DEBUG LOG: LEARNING INSIGHTS
            // ═══════════════════════════════════════════════════════════════
            AppLogger.debug("LEARNING INSIGHTS", category: .energy)

            // TCM comparison
            let tcmLevelStr = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let userFeedbackScore = Double(energyLevel)
            let deviationFromTCM = userFeedbackScore - tcmBaselineScore
            let deviationPercent = (deviationFromTCM / tcmBaselineScore) * 100.0

            AppLogger.debug("TCM Baseline: \(String(format: "%.2f", tcmBaselineScore)) (\(tcmLevelStr))", category: .energy)
            AppLogger.debug("User Feedback: \(String(format: "%.2f", userFeedbackScore))", category: .energy)
            AppLogger.debug("User Average: \(String(format: "%.2f", afterActivityScore)) (\(afterActivitySamples) samples)", category: .energy)

            if abs(deviationPercent) >= 10 {
                if deviationPercent > 0 {
                    AppLogger.debug("Pattern: User performs \(String(format: "%.0f", abs(deviationPercent)))% BETTER than TCM at this hour ⬆️", category: .energy)
                } else {
                    AppLogger.debug("Pattern: User performs \(String(format: "%.0f", abs(deviationPercent)))% WORSE than TCM at this hour ⬇️", category: .energy)
                }
            } else {
                AppLogger.debug("Pattern: User matches TCM baseline ≈", category: .energy)
            }

            // Sample size assessment
            if afterActivitySamples < 3 {
                AppLogger.debug("Data Quality: 🟡 Need more samples (min 3 for reliable patterns)", category: .energy)
            } else if afterActivitySamples < 10 {
                AppLogger.debug("Data Quality: 🟢 Moderate confidence (\(afterActivitySamples) samples)", category: .energy)
            } else {
                AppLogger.debug("Data Quality: 🟢 High confidence (\(afterActivitySamples) samples)", category: .energy)
            }

            // Analyze context patterns
            analyzeContextPatterns(energyLevel: energyLevel, tags: contextTags, activityType: block.type, hour: hour)

            // Regenerate insights
            generateEnergyInsights()
        }
    }

    /// Submit quick energy check-in (from QuickEnergyCheckSection)
    ///
    /// This method allows users to log their current energy without a focus block.
    /// Check-ins feed into the adaptive learning system with lower confidence weight.
    func submitQuickCheckIn(energyLevel: Int) {
        let hour = Calendar.current.component(.hour, from: Date())

        // Create FeedbackDataPoint for check-in
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,  // No duration for check-ins
            contextTags: [],
            performanceScore: nil,
            source: .quickCheckIn  // Mark as check-in
        )

        // Update energy profile (only general, not activity-specific)
        updateEnergyProfile(for: hour, with: dataPoint)

        // Log check-in
        AppLogger.info("Quick check-in submitted: \(energyLevel)/5 at \(hour):00", category: .feedback)

        // Invalidate learning stage cache (new data may trigger stage upgrade)
        lastMetricsCalculation = nil
    }

    private func updateActivityEnergyProfile(for activityType: FocusBlockType, hour: Int, energyLevel: Int) {
        // Legacy method - create basic FeedbackDataPoint
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateActivityEnergyProfile(for: activityType, hour: hour, dataPoint: dataPoint)
    }

    // NEW: Update with full feedback metadata
    private func updateActivityEnergyProfile(for activityType: FocusBlockType, hour: Int, dataPoint: FeedbackDataPoint) {
        if activityEnergyProfiles[activityType] == nil {
            activityEnergyProfiles[activityType] = [:]
        }

        var profiles = activityEnergyProfiles[activityType] ?? [:]
        if profiles[hour] == nil {
            profiles[hour] = EnergyProfile(hour: hour)
        }
        profiles[hour]?.addFeedback(dataPoint)
        activityEnergyProfiles[activityType] = profiles
        saveActivityEnergyProfiles()

        // Invalidate cache for this activity and hour
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        activityEnergyScoreCache.removeValue(forKey: cacheKey)
        // Also invalidate general cache since activity scores may affect it
        energyScoreCache.removeValue(forKey: hour)
    }

    func getUserActivityEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double {
        // Check cache first
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        if let cached = activityEnergyScoreCache[cacheKey],
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration {
            return cached.score
        }

        // Calculate score
        // 1. Base TCM energy score
        let systemScore = getTCMEnergyScore(for: hour)

        // 2. Onboarding preferences adjustment (100% weight for activity-specific)
        let onboardingAdjustment = getOnboardingEnergyAdjustment(for: hour, activityType: activityType)
        var onboardingScore = systemScore + onboardingAdjustment

        // 3. Sleep debt adjustment (from HealthKit)
        if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
            let sleepDebtHours = healthKit.sleepDebtHours
            let sleepPenalty = sleepDebtHours * AppConstants.SleepDebt.energyPenaltyPerHour
            onboardingScore = max(AppConstants.SleepDebt.minimumEnergyScore, onboardingScore - sleepPenalty)
        }

        // 4. Try activity-specific user feedback (grows with more samples)
        let finalScore: Double
        if let activityProfile = activityEnergyProfiles[activityType]?[hour], activityProfile.samples > 0 {
            let maxFeedbackWeight = 0.35
            let feedbackWeight = min(maxFeedbackWeight, Double(activityProfile.samples) / 15.0 * maxFeedbackWeight)

            // Blend: Sleep-adjusted onboarding base + User feedback
            finalScore = (1.0 - feedbackWeight) * onboardingScore + feedbackWeight * activityProfile.avgReportedScore
        } else {
            // 5. Fall back to general personalized score if no activity-specific data
            finalScore = getUserEnergyScore(for: hour) + (onboardingAdjustment * 0.50)  // Apply 50% of onboarding adjustment
        }

        // Cache the result
        activityEnergyScoreCache[cacheKey] = (finalScore, Date())

        return finalScore
    }

    /// Get activity-specific energy score at exact time (minute-level precision)
    /// This provides smoother energy transitions throughout the hour
    func getUserActivityEnergyScore(for activityType: FocusBlockType, at time: Date) -> Double {
        if let engine = energyScoringEngine {
            // Use EnergyScoringEngine for minute-level interpolation
            return engine.getUserActivityEnergyScore(for: activityType, at: time)
        } else {
            // Fallback to hour-level if engine not available
            let hour = Calendar.current.component(.hour, from: time)
            return getUserActivityEnergyScore(for: activityType, hour: hour)
        }
    }

    // MARK: - Onboarding Data Integration

    /// Calculate energy adjustment based on user's onboarding preferences
    /// Returns: -1.0 to +1.0 adjustment to add to base energy score
    private func getOnboardingEnergyAdjustment(for hour: Int, activityType: FocusBlockType) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        // 1. Personal Energy Peaks adjustment (+0.5 to +1.0 boost)
        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.75  // Significant boost for user-declared peak hours
        }

        // 2. Personal Energy Slugs adjustment (-0.5 to -1.0 reduction)
        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.75  // Significant reduction for user-declared low hours
        }

        // 3. High Energy Activities adjustment (+0.3 boost for matching activities)
        // Map FocusBlockType to activity IDs used in onboarding
        let activityMapping: [FocusBlockType: String] = [
            .deepWork: "deepWork",
            .creative: "creative",
            .learning: "learning",
            .meeting: "meeting",
            .admin: "admin",
            .exercise: "exercise"
        ]

        if let activityId = activityMapping[activityType],
           prefs.highEnergyActivities.contains(activityId) {
            adjustment += 0.3  // Moderate boost for activities user excels at
        }

        // Cap adjustment to reasonable range
        return max(-1.0, min(1.0, adjustment))
    }

    /// Calculate general energy adjustment based on user's onboarding time preferences (for non-activity-specific queries)
    /// Returns: -1.0 to +1.0 adjustment (lighter than activity-specific)
    private func getOnboardingEnergyAdjustmentGeneral(for hour: Int) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        // Personal Energy Peaks adjustment (+0.5 boost for general queries)
        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.5  // Lighter boost than activity-specific queries
        }

        // Personal Energy Slugs adjustment (-0.5 reduction for general queries)
        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.5  // Lighter reduction than activity-specific queries
        }

        // Note: We don't check highEnergyActivities here since this is a general energy query without specific activity context
        return adjustment
    }

    private func analyzeContextPatterns(energyLevel: Int, tags: [ContextTag], activityType: FocusBlockType, hour: Int) {
        // Store context correlation data for future pattern analysis
        let _ = "\(activityType.rawValue)_\(hour)"

        // Simple pattern detection: if consistently low energy with specific tags
        let recentBlocks = focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, equalTo: Date(), toGranularity: .weekOfYear) &&
            block.type == activityType &&
            block.reportedEnergyLevel != nil
        }

        if recentBlocks.count >= 3 {
            let avgEnergyForActivity = recentBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / recentBlocks.count

            if avgEnergyForActivity < 3 && energyLevel >= 4 {
                // User is improving for this activity
                createImprovementInsight(for: activityType, hour: hour, improvement: Double(energyLevel - avgEnergyForActivity))
            }
        }
    }

    // MARK: - Analytics and Insights

    func generateEnergyInsights() {
        energyInsights.removeAll()

        // Generate various types of insights
        generateEnergyPeakInsights()
        generateContextualPatternInsights()
        generateActivityMismatchInsights()
        generateWeeklyPatternInsights()

        // Sort by confidence and recency
        energyInsights.sort { $0.confidence > $1.confidence }

        // Limit to top 10 insights to avoid overwhelming user
        if energyInsights.count > 10 {
            energyInsights = Array(energyInsights.prefix(10))
        }

        AppLogger.info("Generated \(energyInsights.count) energy insights", category: .insights)
    }

    private func generateEnergyPeakInsights() {
        guard !energyProfiles.isEmpty else { return }

        let sortedHours = energyProfiles.sorted { $0.value.avgReportedScore > $1.value.avgReportedScore }

        if let bestHour = sortedHours.first, bestHour.value.samples >= 3 {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Your Peak Energy Hour",
                message: "You consistently report highest energy at \(bestHour.key):00. Consider scheduling important tasks during this time.",
                confidence: min(0.9, Double(bestHour.value.samples) / 10.0),
                relevantHours: [bestHour.key]
            )
            energyInsights.append(insight)
        }

        if let worstHour = sortedHours.last, worstHour.value.samples >= 3 && worstHour.value.avgReportedScore < 2.5 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Consistent Energy Dip",
                message: "You often report low energy around \(worstHour.key):00. Consider lighter tasks or a break during this time.",
                confidence: min(0.8, Double(worstHour.value.samples) / 8.0),
                relevantHours: [worstHour.key]
            )
            energyInsights.append(insight)
        }
    }

    private func generateContextualPatternInsights() {
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(14 * 24) // Last 2 weeks
        }

        // Analyze coffee correlation
        let coffeeBlocks = recentBlocks.filter { $0.contextTags.contains(.hadCoffee) }
        let nonCoffeeBlocks = recentBlocks.filter { !$0.contextTags.contains(.hadCoffee) }

        if coffeeBlocks.count >= 3 && nonCoffeeBlocks.count >= 3 {
            let coffeeAvg = coffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / coffeeBlocks.count
            let nonCoffeeAvg = nonCoffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / nonCoffeeBlocks.count

            if coffeeAvg - nonCoffeeAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Coffee Boost Pattern",
                    message: "Your energy tends to be \(coffeeAvg - nonCoffeeAvg) points higher when you've had coffee. Consider timing your caffeine intake strategically.",
                    confidence: 0.7,
                    relevantTags: [.hadCoffee]
                )
                energyInsights.append(insight)
            }
        }

        // Analyze sleep correlation
        let goodSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.goodSleep) }
        let poorSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.poorSleep) }

        if goodSleepBlocks.count >= 2 && poorSleepBlocks.count >= 2 {
            let goodSleepAvg = goodSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / goodSleepBlocks.count
            let poorSleepAvg = poorSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / poorSleepBlocks.count

            if goodSleepAvg - poorSleepAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep Quality Impact",
                    message: "Good sleep significantly boosts your energy (+\(goodSleepAvg - poorSleepAvg) points). Prioritizing sleep quality will improve your focus sessions.",
                    confidence: 0.8,
                    relevantTags: [.goodSleep, .poorSleep]
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateActivityMismatchInsights() {
        for (activityType, hourProfiles) in activityEnergyProfiles {
            for (hour, profile) in hourProfiles where profile.samples >= 3 {
                let systemScore = getTCMEnergyScore(for: hour)
                let userScore = profile.avgReportedScore

                if abs(systemScore - userScore) > 1.5 {
                    let direction = userScore > systemScore ? "higher" : "lower"
                    let insight = EnergyInsight(
                        type: .activityMismatch,
                        title: "Personal \(activityType.rawValue) Pattern",
                        message: "You report \(direction) energy for \(activityType.rawValue.lowercased()) at \(hour):00 than expected. Your personal rhythm differs from the standard pattern.",
                        confidence: min(0.7, Double(profile.samples) / 5.0),
                        relevantHours: [hour]
                    )
                    energyInsights.append(insight)
                }
            }
        }
    }

    private func generateWeeklyPatternInsights() {
        let calendar = Calendar.current
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(28 * 24) // Last 4 weeks
        }

        var weekdayEnergyMap: [Int: [Int]] = [:] // weekday -> [energy levels]

        for block in recentBlocks {
            guard let energyLevel = block.reportedEnergyLevel else { continue }
            let weekday = calendar.component(.weekday, from: block.startTime)

            if weekdayEnergyMap[weekday] == nil {
                weekdayEnergyMap[weekday] = []
            }
            weekdayEnergyMap[weekday]?.append(energyLevel)
        }

        let weekdayAverages = weekdayEnergyMap.compactMapValues { levels in
            levels.count >= 2 ? Double(levels.reduce(0, +)) / Double(levels.count) : nil
        }

        if let bestWeekday = weekdayAverages.max(by: { $0.value < $1.value }),
           let worstWeekday = weekdayAverages.min(by: { $0.value < $1.value }),
           bestWeekday.value - worstWeekday.value > 1.0 {

            let bestDayName = calendar.weekdaySymbols[bestWeekday.key - 1]
            let worstDayName = calendar.weekdaySymbols[worstWeekday.key - 1]

            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Weekly Energy Rhythm",
                message: "Your energy peaks on \(bestDayName) and dips on \(worstDayName). Plan intensive tasks earlier in the week.",
                confidence: 0.6
            )
            energyInsights.append(insight)
        }
    }

    private func createImprovementInsight(for activityType: FocusBlockType, hour: Int, improvement: Double) {
        let insight = EnergyInsight(
            type: .improvement,
            title: "Energy Improvement Detected",
            message: "Your energy for \(activityType.rawValue.lowercased()) at \(hour):00 has improved by \(String(format: "%.1f", improvement)) points recently. Great progress!",
            confidence: 0.8,
            relevantHours: [hour]
        )
        energyInsights.append(insight)
    }

    // MARK: - Intelligent Suggestions

    func getIntelligentSuggestions(for date: Date = Date()) -> [IntelligentSuggestion] {
        var suggestions: [IntelligentSuggestion] = []

        // Suggest optimal times based on personal energy patterns
        for activityType in FocusBlockType.allCases {
            if let optimalHour = findOptimalTimeForActivity(activityType, around: date) {
                let energyScore = getUserActivityEnergyScore(for: activityType, hour: optimalHour)

                if energyScore > 3.5 {
                    let suggestion = IntelligentSuggestion(
                        type: .optimalTiming,
                        activityType: activityType,
                        suggestedHour: optimalHour,
                        confidence: min(0.9, energyScore / 5.0),
                        reason: "Based on your personal energy patterns, \(optimalHour):00 is optimal for \(activityType.rawValue.lowercased())",
                        energyScore: energyScore
                    )
                    suggestions.append(suggestion)
                }
            }
        }

        // Context-based suggestions
        suggestions.append(contentsOf: generateContextBasedSuggestions())

        return suggestions.sorted { $0.confidence > $1.confidence }
    }

    private func findOptimalTimeForActivity(_ activityType: FocusBlockType, around date: Date) -> Int? {
        // Check activity-specific profiles first
        if let activityProfiles = activityEnergyProfiles[activityType], !activityProfiles.isEmpty {
            return activityProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        // Fall back to general energy patterns
        if !energyProfiles.isEmpty {
            return energyProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        return nil
    }

    private func generateContextBasedSuggestions() -> [IntelligentSuggestion] {
        var suggestions: [IntelligentSuggestion] = []

        // Analyze recent patterns for context-based suggestions
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(7 * 24) // Last week
        }

        let lowEnergyBlocks = recentBlocks.filter { ($0.reportedEnergyLevel ?? 3) < 3 }

        if lowEnergyBlocks.count >= 2 {
            let commonTags = findMostCommonTags(in: lowEnergyBlocks)

            if commonTags.contains(.poorSleep) {
                let suggestion = IntelligentSuggestion(
                    type: .contextualNudge,
                    activityType: .admin, // Lighter tasks
                    suggestedHour: Calendar.current.component(.hour, from: Date()) + 1,
                    confidence: 0.7,
                    reason: "You've reported poor sleep recently. Consider lighter tasks and focus on sleep hygiene tonight.",
                    energyScore: 2.0
                )
                suggestions.append(suggestion)
            }
        }

        return suggestions
    }

    private func findMostCommonTags(in blocks: [FocusBlock]) -> [ContextTag] {
        var tagCounts: [ContextTag: Int] = [:]

        for block in blocks {
            for tag in block.contextTags {
                tagCounts[tag, default: 0] += 1
            }
        }

        return tagCounts.filter { $0.value >= 2 }.map { $0.key }
    }

    // MARK: - Debug / Reset

    /// Reset all energy data (for testing or simulator resets)
    /// WARNING: This will clear all energy profiles and learning data
    /// Note: Focus blocks (user's schedule) are NOT cleared
    func resetEnergyData() {
        energyProfiles = [:]
        activityEnergyProfiles = [:]
        weeklyEnergyPatterns = [:]
        energyInsights = []
        currentLearningStage = .unified
        energyScoreCache = [:]
        activityEnergyScoreCache = [:]
        cachedSystemMetrics = nil
        lastMetricsCalculation = nil

        UserDefaults.standard.removeObject(forKey: energyProfilesKey)
        UserDefaults.standard.removeObject(forKey: activityEnergyProfilesKey)

        AppLogger.info("FocusBlockManager energy data cleared", category: .energy)
    }
}

// MARK: - ActivityTypeButton (moved from ContentView.swift)
struct ActivityTypeButton: View {
    let activityType: ActivityType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: activityType.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : .primaryRed)

                Text(activityType.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.primaryRed : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.primaryRed, lineWidth: 1)
            )
            .cornerRadius(8)
        }
    }
}

// MARK: - ActivityType Extension (moved from ContentView.swift)
extension ActivityType {
    var displayName: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .administrative: return "Admin Tasks"
        case .physical: return "Exercise"
        case .social: return "Social"
        case .learning: return "Learning"
        case .recovery: return "Recovery"
        case .meal: return "Meals"
        case .creative: return "Creative"
        }
    }
}

// MARK: - Location and Sun Information Section (moved from ContentView.swift)
struct LocationSunInfoSection: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Location
                HStack {
                    Image(systemName: "location.fill")
                        .foregroundColor(.secondary)
                    Text(locationManager.locationString)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                
                // Sunrise and Sunset
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Sunrise", systemImage: "sunrise.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                            Text(sunrise, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4) {
                            Label("Sunset", systemImage: "sunset.fill")
                                .font(.caption)
                                .foregroundColor(.purple)
                            Text(sunset, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Energy Debug View (moved from ContentView.swift)
struct EnergyDebugView: View {
    let focusBlockManager: FocusBlockManager
    @State private var selectedMode: EnergyMode = .tcm

    enum EnergyMode: String, CaseIterable {
        case tcm = "TCM Mode"
        case smart = "Smart Mode"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Mode Picker
                Picker("Energy Mode", selection: $selectedMode) {
                    ForEach(EnergyMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal)

                // User's Energy Preferences
                VStack(alignment: .leading, spacing: 12) {
                    Text("Your Energy Preferences")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    CardView {
                        VStack(alignment: .leading, spacing: 12) {
                            let prefs = UserPreferencesManager.shared

                            Text("Peak Energy Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergyPeaks.isEmpty ? "Not set" : prefs.personalEnergyPeaks.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.emeraldGreen)

                            Divider()

                            Text("Sluggish Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergySlugs.isEmpty ? "Not set" : prefs.personalEnergySlugs.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.orange)

                            Divider()

                            Text("High Energy Activities:")
                                .font(.headline)
                            Text(prefs.highEnergyActivities.isEmpty ? "Not set" : prefs.highEnergyActivities.joined(separator: ", "))
                                .foregroundColor(.primaryRed)
                        }
                    }
                    .padding(.horizontal)
                }

                // Energy Scores by Hour
                VStack(alignment: .leading, spacing: 12) {
                    Text("Energy Scores (24 Hours)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    ForEach(0..<24, id: \.self) { hour in
                        HourEnergyDebugCard(
                            hour: hour,
                            focusBlockManager: focusBlockManager,
                            showSmartMode: selectedMode == .smart
                        )
                    }
                }

                // Activity-Specific Energy (Smart Mode Only)
                if selectedMode == .smart {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Activity-Specific Energy")
                            .font(.title2)
                            .fontWeight(.bold)
                            .padding(.horizontal)

                        let activityTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .creative, .learning, .meeting, .admin, .exercise]

                        ForEach(activityTypes, id: \.self) { activityType in
                            ActivityEnergyDebugCard(
                                activityType: activityType,
                                focusBlockManager: focusBlockManager
                            )
                        }
                    }
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Energy Debug")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Hour Energy Debug Card (moved from ContentView.swift)
struct HourEnergyDebugCard: View {
    let hour: Int
    let focusBlockManager: FocusBlockManager
    let showSmartMode: Bool

    var body: some View {
        CardView {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(hour):00")
                        .font(.headline)
                        .fontWeight(.bold)

                    if showSmartMode {
                        let smartScore = focusBlockManager.getUserEnergyScore(for: hour)
                        Text("Smart: \(String(format: "%.1f", smartScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(smartScore))
                    } else {
                        let tcmScore = focusBlockManager.getTCMEnergyScore(for: hour)
                        Text("TCM: \(String(format: "%.1f", tcmScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(tcmScore))
                    }
                }

                Spacer()

                // Energy bar
                let score = showSmartMode ?
                    focusBlockManager.getUserEnergyScore(for: hour) :
                    focusBlockManager.getTCMEnergyScore(for: hour)

                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(energyColor(score))
                        .frame(width: geometry.size.width * CGFloat(score / 6.0))
                }
                .frame(height: 20)
            }
        }
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
    }
}

// MARK: - Activity Energy Debug Card (moved from ContentView.swift)
struct ActivityEnergyDebugCard: View {
    let activityType: FocusBlockManager.FocusBlockType
    let focusBlockManager: FocusBlockManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: activityType.icon)
                    .foregroundColor(.primaryRed)
                Text(activityType.rawValue)
                    .font(.headline)
                    .fontWeight(.bold)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<24, id: \.self) { hour in
                        let score = focusBlockManager.getUserActivityEnergyScore(for: activityType, hour: hour)
                        VStack(spacing: 4) {
                            Text("\(hour)")
                                .font(.caption2)
                            Rectangle()
                                .fill(energyColor(score))
                                .frame(width: 30, height: CGFloat(score * 10))
                            Text(String(format: "%.1f", score))
                                .font(.caption2)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
    }
}
