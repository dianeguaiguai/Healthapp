//
//  FocusBlock.swift
//  CircadianOptimizerApp
//
//  Extracted from FocusBlockManager.swift
//  Data models for focus blocks and energy tracking
//

import SwiftUI
import Foundation

// MARK: - FocusBlock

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

    // Progress nudges tracking
    var progressNudgesEnabled: Bool // Whether progress nudges are enabled for this block
    var progressNudgesSent: [Int] // Array of progress percentages that have been sent (e.g., [25, 50])

    // Workout sync properties
    var creationSource: CreationSource? // How this focus block was created
    var healthKitWorkoutId: String? // HealthKit workout UUID if synced
    var notes: String? // Additional notes

    // Completion tracking
    var isCompleted: Bool = false
    var completedAt: Date?
    var actualStartTime: Date?

    // Enhanced novelty tracking (Phase 2.5)
    var taskName: String? // User-provided task name (e.g., "Review quarterly report")
    var projectName: String? // User-provided project name (e.g., "Q4 Planning")
    var userNoveltyRating: Double? // 0.0-1.0 user novelty rating (0=routine, 1=completely new)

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

    init(title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, taskName: String? = nil, projectName: String? = nil, userNoveltyRating: Double? = nil) {
        self.id = UUID()
        self.title = title
        self.startTime = startTime
        self.duration = duration
        self.tcmPhase = tcmPhase
        self.type = type
        self.eventIdentifier = eventIdentifier
        self.reminderOffsetMinutes = reminderOffsetMinutes
        self.createdAt = Date()
        self.progressNudgesEnabled = true // Default to enabled
        self.progressNudgesSent = []
        self.taskName = taskName
        self.projectName = projectName
        self.userNoveltyRating = userNoveltyRating
    }

    // Initializer for updating existing blocks with actual duration
    init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, taskName: String? = nil, projectName: String? = nil, userNoveltyRating: Double? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil, actualDuration: TimeInterval? = nil, stoppedAt: Date? = nil, progressNudgesEnabled: Bool = true, progressNudgesSent: [Int] = []) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.duration = duration
        self.tcmPhase = tcmPhase
        self.type = type
        self.eventIdentifier = eventIdentifier
        self.reminderOffsetMinutes = reminderOffsetMinutes
        self.taskName = taskName
        self.projectName = projectName
        self.userNoveltyRating = userNoveltyRating
        self.createdAt = createdAt
        self.reportedEnergyLevel = reportedEnergyLevel
        self.contextTags = contextTags
        self.feedbackSubmittedAt = feedbackSubmittedAt
        self.actualDuration = actualDuration
        self.stoppedAt = stoppedAt
        self.progressNudgesEnabled = progressNudgesEnabled
        self.progressNudgesSent = progressNudgesSent

        // Set default values for new properties if not migrated
        if self.taskName == nil && taskName == nil {
            self.taskName = nil
        }
        if self.projectName == nil && projectName == nil {
            self.projectName = nil
        }
        if self.userNoveltyRating == nil && userNoveltyRating == nil {
            self.userNoveltyRating = nil
        }
    }

    // Full initializer for updates (preserving all properties)
    init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, taskName: String? = nil, projectName: String? = nil, userNoveltyRating: Double? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.duration = duration
        self.tcmPhase = tcmPhase
        self.type = type
        self.eventIdentifier = eventIdentifier
        self.reminderOffsetMinutes = reminderOffsetMinutes
        self.taskName = taskName
        self.projectName = projectName
        self.userNoveltyRating = userNoveltyRating
        self.createdAt = createdAt
        self.reportedEnergyLevel = reportedEnergyLevel
        self.contextTags = contextTags
        self.feedbackSubmittedAt = feedbackSubmittedAt
        self.actualDuration = nil
        self.stoppedAt = nil
        self.progressNudgesEnabled = true
        self.progressNudgesSent = []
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
        self.taskName = existing.taskName
        self.projectName = existing.projectName
        self.userNoveltyRating = existing.userNoveltyRating
        self.createdAt = existing.createdAt
        self.progressNudgesEnabled = existing.progressNudgesEnabled
        self.progressNudgesSent = []
        // Initialize other properties with defaults
        self.creationSource = nil
        self.healthKitWorkoutId = nil
        self.notes = nil
        self.isCompleted = false
        self.completedAt = nil
        self.actualStartTime = nil
    }

    // Initializer for HealthKit workout sync
    init(
        id: UUID,
        title: String,
        type: FocusBlockType,
        startTime: Date,
        duration: TimeInterval,
        status: FocusBlockStatus,
        isCompleted: Bool = false,
        actualStartTime: Date? = nil,
        actualEndTime: Date? = nil,
        actualDuration: TimeInterval? = nil,
        completedAt: Date? = nil,
        creationSource: CreationSource,
        healthKitWorkoutId: String? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.title = title
        self.startTime = startTime
        self.duration = duration
        self.tcmPhase = EnergyHelpers.getTCMPhase(for: Calendar.current.component(.hour, from: startTime)).character
        self.type = type
        self.eventIdentifier = nil
        self.reminderOffsetMinutes = nil
        self.createdAt = Date()
        self.reportedEnergyLevel = nil
        self.contextTags = []
        self.feedbackSubmittedAt = nil
        self.actualDuration = actualDuration
        self.stoppedAt = actualEndTime
        self.progressNudgesEnabled = false // Disable for completed workouts
        self.progressNudgesSent = []
        self.creationSource = creationSource
        self.healthKitWorkoutId = healthKitWorkoutId
        self.notes = notes
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.actualStartTime = actualStartTime
        // Initialize new enhanced novelty fields with defaults (HealthKit workouts don't have specific task info)
        self.taskName = nil
        self.projectName = nil
        self.userNoveltyRating = nil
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

// MARK: - FocusBlockType

enum FocusBlockType: String, CaseIterable, Codable {
    case deepWork = "Deep Work"
    case creative = "Creative"
    case admin = "Admin"
    case learning = "Learning"
    case meeting = "Meeting"
    case exercise = "Exercise"
    case recovery = "Recovery"

    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .admin: return "doc.text.fill"
        case .learning: return "book.fill"
        case .meeting: return "person.2.fill"
        case .exercise: return "figure.run"
        case .recovery: return "leaf.fill"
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
        }
    }
    
    var displayName: String {
        return rawValue
    }
    
    /// Types that users can select for activity baselines
    static let userSelectableTypes: [FocusBlockType] = [
        .deepWork, .creative, .admin, .learning, .meeting, .exercise, .recovery
    ]
}

// MARK: - ContextTag

enum ContextTagCategory {
    case energyBooster    // +0.5 to +1.5 energy impact
    case energyDrainer    // -0.5 to -1.5 energy impact  
    case mixed            // Variable impact based on context
}

enum ContextTag: String, CaseIterable, Codable, Hashable {
    // AUTO-DETECTED (Objective factors)
    case goodSleep = "Good Sleep"              // HealthKit: sleep efficiency ≥ 85%
    case poorSleep = "Poor Sleep"              // HealthKit: sleep efficiency < 75%
    case wellHydrated = "Well Hydrated"        // HydrationManager: progress ≥ 50%
    case underHydrated = "Under Hydrated"      // HydrationManager: progress < 50%
    case postMeal = "Post Meal"                // Meal logs: meal within 2 hours
    case hadCoffee = "Had Coffee"              // Coffee logs: coffee within 3 hours
    case exercisedToday = "Exercised Today"    // HealthKit: workout within 24 hours
    
    // MANUAL (Subjective factors)
    case motivated = "Motivated"                // Positive
    case distracted = "Distracted"              // Negative
    case stressed = "Stressed"                 // Negative

    var icon: String {
        switch self {
        case .goodSleep: return "bed.double.fill"
        case .poorSleep: return "bed.double"
        case .wellHydrated: return "drop.fill"
        case .underHydrated: return "drop"
        case .postMeal: return "fork.knife"
        case .hadCoffee: return "cup.and.saucer.fill"
        case .exercisedToday: return "figure.run"
        case .motivated: return "flame.fill"
        case .distracted: return "brain.head.profile"
        case .stressed: return "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        // Energy Boosters (Green)
        case .goodSleep, .wellHydrated, .motivated, .hadCoffee, .exercisedToday: return .green
        
        // Energy Drainers (Red)
        case .poorSleep, .underHydrated, .stressed, .distracted: return .red
        
        // Mixed/Neutral (Orange)
        case .postMeal: return .orange
        }
    }
    
    /// Category of the context tag based on energy impact
    var category: ContextTagCategory {
        switch self {
        case .goodSleep, .wellHydrated, .motivated, .hadCoffee, .exercisedToday:
            return .energyBooster
        case .poorSleep, .underHydrated, .stressed, .distracted:
            return .energyDrainer
        case .postMeal:
            return .mixed
        }
    }
    
    /// Energy impact value (-1.5 to +1.5 scale)
    var energyImpact: Double {
        switch self {
        // Boosters
        case .goodSleep: return 1.2
        case .wellHydrated: return 0.5
        case .motivated: return 0.8
        case .hadCoffee: return 0.7
        case .exercisedToday: return 0.5
        
        // Drainers  
        case .poorSleep: return -1.2
        case .underHydrated: return -0.5
        case .stressed: return -1.0
        case .distracted: return -0.8
        
        // Mixed
        case .postMeal: return -0.2
        }
    }
}

// MARK: - EnergyProfile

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
            duration: nil as TimeInterval?,  // Unknown duration for legacy calls
            contextTags: [],
            performanceScore: nil as Int?,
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

// MARK: - EnergyInsight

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

// MARK: - InsightType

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

// MARK: - FocusBlockStatus

enum FocusBlockStatus {
    case scheduled
    case active
    case completed
}

// MARK: - Creation Source

enum CreationSource: String, Codable, CaseIterable {
    case manual = "manual"
    case healthKitSync = "healthkit_sync"
    case suggestion = "suggestion"
    case calendar = "calendar"

    var displayName: String {
        switch self {
        case .manual: return "Manual"
        case .healthKitSync: return "HealthKit Sync"
        case .suggestion: return "Suggestion"
        case .calendar: return "Calendar"
        }
    }
}

// MARK: - IntelligentSuggestion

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
