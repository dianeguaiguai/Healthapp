import Foundation

// MARK: - Focus Block Constants
/// Centralized constants for focus block creation, validation, and scheduling
/// Consolidates 30+ hardcoded values previously scattered across the codebase

struct FocusBlockConstants {

    // MARK: - Validation Limits
    /// Note: These reference FocusBlockValidator for validation rules
    struct Validation {
        /// Minimum focus block duration in minutes
        static let minimumDurationMinutes = 15

        /// Maximum focus block duration in minutes (4 hours)
        static let maximumDurationMinutes = 240

        /// Maximum number of focus blocks allowed per day
        static let maximumBlocksPerDay = 12

        /// Time buffer for past scheduling (allows up to 1 minute in the past)
        static let minimumTimeAdvanceMinutes = -1
    }

    // MARK: - Default Durations by Activity Type
    struct DefaultDuration {
        /// Recovery activities: 30 minutes
        static let recovery: TimeInterval = 30 * 60

        /// Deep work sessions: 60 minutes
        static let deepWork: TimeInterval = 60 * 60

        /// Creative sessions: 45 minutes
        static let creative: TimeInterval = 45 * 60

        /// Learning sessions: 45 minutes
        static let learning: TimeInterval = 45 * 60

        /// Meeting/social: 60 minutes
        static let meeting: TimeInterval = 60 * 60

        /// Exercise: 30 minutes
        static let exercise: TimeInterval = 30 * 60

        /// Administrative tasks: 45 minutes
        static let admin: TimeInterval = 45 * 60

        /// Generic default duration: 45 minutes
        static let generic: TimeInterval = 45 * 60
    }

    // MARK: - Time Buffers & Tolerances
    struct Timing {
        /// Minimum conflict check duration: 15 minutes
        static let minimumConflictDuration: TimeInterval = 15 * 60

        /// Meal window tolerance (before/after meal times): 15 minutes
        static let mealWindowTolerance: TimeInterval = 15 * 60

        /// Meal active window offset (after start, before end): 15 minutes
        static let mealActiveWindowOffset: TimeInterval = 15 * 60

        /// Session buffer for scheduling gaps: 5 minutes
        static let sessionBuffer: TimeInterval = 5 * 60

        /// Meal approach notification buffer: 30 minutes before meal
        static let mealApproachBuffer: TimeInterval = 30 * 60

        /// Postponement interval: 30 minutes
        static let postponementInterval: TimeInterval = 30 * 60

        /// Minimum time before scheduling (30 minutes from now)
        static let minimumSchedulingAdvance: TimeInterval = 30 * 60

        /// Planning horizon (24 hours ahead)
        static let planningHorizon: TimeInterval = 24 * 60 * 60

        /// Energy check cooldown (2 hours between checks)
        static let energyCheckCooldown: TimeInterval = 2 * 60 * 60

        /// Session end proximity window: 14-16 minutes
        static let sessionEndProximityMin: TimeInterval = 14 * 60
        static let sessionEndProximityMax: TimeInterval = 16 * 60
    }

    // MARK: - Score Thresholds
    struct Scoring {
        /// Good match threshold (≥60%)
        static let goodMatchThreshold: Double = 60.0

        /// Excellent match threshold (≥80%)
        static let excellentMatchThreshold: Double = 80.0

        /// Confidence score for good matches
        static let goodMatchConfidence: Double = 90.0

        /// Confidence score for fair matches
        static let fairMatchConfidence: Double = 70.0

        /// Confidence score for excellent immediate suggestions
        static let excellentImmediateConfidence: Double = 95.0

        /// Confidence score for fair immediate suggestions
        static let fairImmediateConfidence: Double = 75.0
    }

    // MARK: - Cache Configuration
    struct Cache {
        /// Energy score cache validity duration: 60 seconds
        static let energyScoreCacheValidity: TimeInterval = 60

        /// Activity energy score cache validity duration: 60 seconds
        static let activityEnergyScoreCacheValidity: TimeInterval = 60
    }

    // MARK: - Feedback System
    struct Feedback {
        /// Minimum duration for quality block: 15 minutes
        static let qualityBlockMinimumDuration: TimeInterval = 15 * 60
    }

    // MARK: - Helper Methods

    /// Get default duration for a specific activity type
    static func defaultDuration(for activity: FocusBlockManager.FocusBlockType) -> TimeInterval {
        switch activity {
        case .recovery:
            return DefaultDuration.recovery
        case .deepWork:
            return DefaultDuration.deepWork
        case .creative:
            return DefaultDuration.creative
        case .learning:
            return DefaultDuration.learning
        case .meeting:
            return DefaultDuration.meeting
        case .exercise:
            return DefaultDuration.exercise
        case .admin:
            return DefaultDuration.admin
        }
    }

    /// Get default duration in minutes for a specific activity type
    static func defaultDurationMinutes(for activity: FocusBlockManager.FocusBlockType) -> Int {
        return Int(defaultDuration(for: activity) / 60)
    }

    /// Check if a score represents a good match
    static func isGoodMatch(score: Double) -> Bool {
        return score >= Scoring.goodMatchThreshold
    }

    /// Check if a score represents an excellent match
    static func isExcellentMatch(score: Double) -> Bool {
        return score >= Scoring.excellentMatchThreshold
    }

    /// Get confidence score based on energy match quality
    static func confidence(for score: Double, immediate: Bool = false) -> Double {
        if immediate {
            return isGoodMatch(score: score) ? Scoring.excellentImmediateConfidence : Scoring.fairImmediateConfidence
        } else {
            return isGoodMatch(score: score) ? Scoring.goodMatchConfidence : Scoring.fairMatchConfidence
        }
    }
}
