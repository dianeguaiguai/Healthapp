import Foundation

// MARK: - Energy Scoring Protocol

/// Protocol for calculating energy scores and activity matches
/// Enables testing and alternative scoring algorithms
protocol EnergyScoringProtocol {
    /// Calculate energy score for an activity at a specific time
    func calculateEnergyScore(
        for activity: FocusBlockType,
        at time: Date
    ) -> Double

    /// Calculate raw energy level at a specific time (before activity matching)
    func calculateRawEnergyLevel(at time: Date) -> Double

    /// Check if a score represents a good match
    func isGoodMatch(score: Double) -> Bool

    /// Check if a score represents an excellent match
    func isExcellentMatch(score: Double) -> Bool
}

// MARK: - Energy Scoring Service

/// Centralized energy scoring service - single source of truth
/// Consolidates 3 previous implementations:
/// - UnifiedSuggestionEngine.calculateEnergyScore
/// - SmartSuggestionEngine.calculateActivityMatchPercentage
/// - OptimalScheduleEngine inline scoring
///
/// **Features:**
/// - Supports both energy display modes (user activity vs TCM)
/// - Integrates with SmartRecommendationEngine for activity matching
/// - Uses ActivityTypeMapper for type conversions
/// - References FocusBlockConstants for thresholds
class EnergyScoringService: EnergyScoringProtocol {

    private let energyProfileManager: EnergyDataManager
    private let energyDisplayMode: Bool

    /// Initialize energy scoring service
    /// - Parameters:
    ///   - energyProfileManager: Manager with energy profiles
    ///   - energyDisplayMode: true for user activity mode, false for TCM mode
    init(energyProfileManager: EnergyDataManager, energyDisplayMode: Bool) {
        self.energyProfileManager = energyProfileManager
        self.energyDisplayMode = energyDisplayMode
    }

    // MARK: - Public Interface

    /// Calculate activity-matched energy score
    /// Returns 0-100 score representing how well the activity matches the time's energy level
    func calculateEnergyScore(
        for activity: FocusBlockType,
        at time: Date
    ) -> Double {

        // 1. Get raw energy score based on display mode
        let rawEnergyScore = calculateRawEnergyLevel(at: time)

        // 2. Convert activity type for matching algorithm
        let activityType = ActivityTypeMapper.activityType(for: activity)

        // 3. Calculate activity match using SmartRecommendationEngine
        let matchScore = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: rawEnergyScore,
            activityType: activityType
        )

        return matchScore
    }

    /// Calculate raw energy level (0-100) at a specific time
    /// Before activity type matching is applied
    func calculateRawEnergyLevel(at time: Date) -> Double {
        if energyDisplayMode {
            // User activity mode: Use personalized energy profile
            // This mode learns from user's actual focus block performance
            // Get average across all activity types for raw energy level
            let _ = Calendar.current.component(.hour, from: time)
            var totalScore = 0.0
            var count = 0

            for activity in FocusBlockType.allCases {
                let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil)
                let score = energyScoringEngine.getUserActivityEnergyScore(for: activity, at: time)
                if score > 0 {
                    totalScore += score
                    count += 1
                }
            }

            return count > 0 ? totalScore / Double(count) : 50.0
        } else {
            // TCM mode: Use Traditional Chinese Medicine energy patterns
            // This mode uses circadian rhythm theory (organ clock)
            let hour = Calendar.current.component(.hour, from: time)
            let tcmLevel = SmartRecommendationEngine.getTCMEnergyLevel(
                for: hour,
                energyProfileManager: energyProfileManager
            )
            return SmartRecommendationEngine.convertEnergyLevelToScore(tcmLevel)
        }
    }

    /// Check if a score represents a good match (≥60%)
    func isGoodMatch(score: Double) -> Bool {
        return score >= FocusBlockConstants.Scoring.goodMatchThreshold
    }

    /// Check if a score represents an excellent match (≥80%)
    func isExcellentMatch(score: Double) -> Bool {
        return score >= FocusBlockConstants.Scoring.excellentMatchThreshold
    }

    // MARK: - Batch Operations

    /// Calculate energy scores for all activity types at a given time
    /// Useful for generating suggestions across all activities
    func calculateScoresForAllActivities(at time: Date) -> [FocusBlockType: Double] {
        var scores: [FocusBlockType: Double] = [:]

        for activity in FocusBlockType.allCases {
            scores[activity] = calculateEnergyScore(for: activity, at: time)
        }

        return scores
    }

    /// Find best matching activity for a given time
    /// Returns the activity with the highest energy score
    func findBestActivity(at time: Date) -> (activity: FocusBlockType, score: Double) {
        let scores = calculateScoresForAllActivities(at: time)

        let best = scores.max { $0.value < $1.value }
        return (activity: best?.key ?? .recovery, score: best?.value ?? 0)
    }

    /// Get confidence level for a score
    /// Returns recommended confidence percentage based on match quality
    func getConfidence(for score: Double, immediate: Bool = false) -> Double {
        return FocusBlockConstants.confidence(for: score, immediate: immediate)
    }

    // MARK: - Energy Level Descriptions

    /// Get human-readable description of energy level
    func getEnergyLevelDescription(for score: Double) -> String {
        switch score {
        case 80...100:
            return "Peak Energy"
        case 60..<80:
            return "High Energy"
        case 40..<60:
            return "Moderate Energy"
        case 20..<40:
            return "Low Energy"
        default:
            return "Very Low Energy"
        }
    }

    /// Get recommended activities for an energy level
    func getRecommendedActivities(for score: Double) -> [FocusBlockType] {
        switch score {
        case 80...100:
            // Peak energy: Best for cognitively demanding work
            return [.deepWork, .creative, .learning]
        case 60..<80:
            // High energy: Good for most activities
            return [.deepWork, .creative, .meeting, .learning]
        case 40..<60:
            // Moderate energy: Best for lighter tasks
            return [.admin, .meeting, .learning, .recovery]
        case 20..<40:
            // Low energy: Best for light activities
            return [.admin, .recovery, .exercise]
        default:
            // Very low energy: Recovery only
            return [.recovery]
        }
    }

    // MARK: - Peak Time Analysis

    /// Find peak energy hours within a date range
    /// Returns hours sorted by energy level (highest first)
    func findPeakEnergyHours(
        startDate: Date,
        endDate: Date,
        minimumScore: Double = 60.0
    ) -> [(hour: Date, score: Double)] {

        var hourlyScores: [(hour: Date, score: Double)] = []
        let calendar = Calendar.current

        var currentHour = calendar.date(bySetting: .minute, value: 0, of: startDate) ?? startDate

        while currentHour < endDate {
            let rawScore = calculateRawEnergyLevel(at: currentHour)

            if rawScore >= minimumScore {
                hourlyScores.append((hour: currentHour, score: rawScore))
            }

            currentHour = calendar.date(byAdding: .hour, value: 1, to: currentHour) ?? currentHour
        }

        // Sort by score (highest first)
        return hourlyScores.sorted { $0.score > $1.score }
    }

    /// Get optimal time range for a specific activity type
    /// Returns recommended start times based on energy patterns
    func getOptimalTimesForActivity(
        _ activity: FocusBlockType,
        on date: Date,
        topN: Int = 3
    ) -> [Date] {

        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)

        var candidates: [(time: Date, score: Double)] = []

        // Scan through wake hours
        let endHour = sleepHour > wakeHour ? sleepHour : sleepHour + 24

        for hour in wakeHour..<endHour {
            let normalizedHour = hour % 24
            guard let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: date) else {
                continue
            }

            let score = calculateEnergyScore(for: activity, at: timeAt)
            candidates.append((time: timeAt, score: score))
        }

        // Sort by score and return top N
        return candidates
            .sorted { $0.score > $1.score }
            .prefix(topN)
            .map { $0.time }
    }
}

// MARK: - Energy Scoring Factory

/// Factory for creating energy scoring services with different configurations
struct EnergyScoringFactory {

    /// Create service with user activity mode
    static func createUserActivityService(
        energyProfileManager: EnergyDataManager
    ) -> EnergyScoringService {
        return EnergyScoringService(
            energyProfileManager: energyProfileManager,
            energyDisplayMode: true
        )
    }

    /// Create service with TCM mode
    static func createTCMService(
        energyProfileManager: EnergyDataManager
    ) -> EnergyScoringService {
        return EnergyScoringService(
            energyProfileManager: energyProfileManager,
            energyDisplayMode: false
        )
    }

    /// Create service based on user preference from AppStorage
    /// Note: energyDisplayMode is stored in @AppStorage("energyDisplayMode")
    static func createFromPreferences(
        energyProfileManager: EnergyDataManager,
        energyDisplayMode: Bool = true // Default to user activity mode
    ) -> EnergyScoringService {
        return EnergyScoringService(
            energyProfileManager: energyProfileManager,
            energyDisplayMode: energyDisplayMode
        )
    }
}
