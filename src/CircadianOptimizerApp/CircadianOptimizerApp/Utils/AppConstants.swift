import Foundation

/// Centralized constants for the CircadianOptimizer app
/// All time-based constants use RELATIVE time (hours after wake/before sleep) for wake-time adaptation
struct AppConstants {

    // MARK: - Relative Time Windows

    /// Time windows relative to user's wake time (for wake-time adaptation)
    struct RelativeTime {

        // MARK: Morning Window (hours after wake)

        /// Morning briefing starts immediately after wake
        static let morningBriefingStart: Double = 0

        /// Morning briefing ends 4 hours after wake
        static let morningBriefingEnd: Double = 4

        // MARK: Evening Window (hours before sleep)

        /// Evening reflection starts 4 hours before sleep
        static let eveningReflectionBeforeSleep: Double = 4

        /// Evening reflection latest time (1 hour before sleep)
        static let eveningReflectionLatest: Double = 1

        // MARK: Schedule Optimization

        /// Threshold for "late hour" suggestions (11 hours after wake)
        /// Used to suggest moving tasks to tomorrow instead of later today
        static let lateHourThreshold: Double = 11

        /// Streak risk warning time (23 hours after wake, close to sleep)
        static let streakRiskHoursAfterWake: Double = 16

        // MARK: Meal Timing
        // Note: All meal timing is now handled by MealTimingManager using relative timing
        // These constants have been removed to prevent confusion and ensure consistency

        // MARK: Energy Phases (hours after wake)

        /// Sleep inertia phase (first hour after wake)
        static let sleepInertia: Double = 1

        /// Peak energy start (2 hours after wake - cortisol peak)
        static let peakEnergyStart: Double = 2

        /// Peak energy end (4 hours after wake)
        static let peakEnergyEnd: Double = 4

        /// Afternoon energy dip (~6 hours after wake)
        static let afternoonDip: Double = 6

        /// Caffeine cutoff (8-10 hours after wake, depending on sleep time)
        static let caffeineCutoffHours: Double = 8
    }

    // MARK: - Energy Calculation Weights

    /// Weights used in energy score calculations
    struct EnergyWeights {

        /// Weight for onboarding preferences in general energy calculation (50%)
        static let onboardingGeneral = 0.50

        /// Weight for onboarding preferences in activity-specific calculation (100%)
        static let onboardingActivity = 1.00

        /// Maximum weight for user feedback (35%)
        static let maxUserFeedback = 0.35

        /// Time decay factor for older feedback (90% weight per week old)
        static let timeDecay = 0.9
    }

    // MARK: - Energy Scoring Display Constants
    struct EnergyScoring {
        /// Theoretical max score from the scientific model.
        static let theoreticalMaxScore: Double = 10.0

        /// Score that maps to 100% on charts.
        /// Test candidates: 7.5, 8.0, 9.0 (current default: 8.0).
        static let chartNormalizationAnchor: Double = 8.0

        /// Top of chart display scale for elite performance headroom.
        static let chartMaxPercentage: Double = 120.0

        /// Enable adaptive chart anchor so 100% tracks reachable user peaks.
        static let adaptiveChartAnchorEnabled: Bool = true
        /// Rolling historical window used to estimate reachable highs.
        static let adaptiveAnchorWindowDays: Int = 30
        /// Use high percentile (not absolute max) to avoid outlier-driven jumps.
        static let adaptiveAnchorPercentile: Double = 0.95
        /// Slow smoothing to prevent visible goalpost shifts day-to-day.
        static let adaptiveAnchorSmoothingAlpha: Double = 0.20
        /// Guardrails for adaptive anchor.
        static let adaptiveAnchorMin: Double = 5.5
        static let adaptiveAnchorMax: Double = 9.5
        /// Minimum samples before adaptive anchor is trusted.
        static let adaptiveAnchorMinSamples: Int = 24
    }

    // MARK: - Sleep Debt Constants

    /// Sleep debt impact on energy calculations
    struct SleepDebt {
        
        /// Energy penalty per hour of sleep debt (12.5% of 5-point energy scale)
        /// This means: 1 hour sleep debt = 0.625 point reduction in energy score
        static let energyPenaltyPerHour: Double = 0.625
        
        /// Minimum energy score after sleep debt penalty (prevents negative scores)
        static let minimumEnergyScore: Double = 0.5
    }

    // MARK: - Duration Constants

    /// Standard duration values in seconds
    struct Duration {

        /// One hour in seconds
        static let oneHour: TimeInterval = 3600

        /// Two hours in seconds
        static let twoHours: TimeInterval = 7200

        /// One day in seconds
        static let oneDay: TimeInterval = 86400

        /// Helper function to convert hours to TimeInterval
        static func hours(_ count: Double) -> TimeInterval {
            return count * oneHour
        }

        /// Helper function to convert minutes to TimeInterval
        static func minutes(_ count: Double) -> TimeInterval {
            return count * 60
        }
    }

    // MARK: - Thresholds

    /// Threshold values for various calculations
    struct Thresholds {

        /// Energy mismatch threshold - low severity (≤50% match)
        static let energyMismatchLow = 50

        /// Energy mismatch threshold - high severity (≤30% match)
        static let energyMismatchHigh = 30

        /// Minimum samples needed for confidence in patterns
        static let minSamplesForConfidence = 3

        /// Target samples for maximum user feedback weight
        static let targetSamplesForMax = 20

        /// Feedback window after completing block (1 hour)
        static let feedbackWindow: TimeInterval = Duration.oneHour
    }

    // MARK: - Sleep Constants

    /// Sleep-related constants
    struct Sleep {

        /// Target sleep duration (8 hours)
        static let targetHours: TimeInterval = Duration.hours(8)

        /// Minimum recommended sleep (6 hours)
        static let minimumHours: TimeInterval = Duration.hours(6)

        /// Optimal sleep duration (7.5 hours)
        static let optimalHours: TimeInterval = Duration.hours(7.5)
    }
}
