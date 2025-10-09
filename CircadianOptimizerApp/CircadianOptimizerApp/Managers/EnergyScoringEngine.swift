import Foundation
import SwiftUI

// MARK: - Energy Scoring Engine

/// Calculates energy scores using TCM, onboarding data, sleep debt, and adaptive learning
///
/// Responsibilities:
/// - Calculate user energy scores (general and activity-specific)
/// - Apply TCM baseline calculations
/// - Integrate onboarding adjustments
/// - Apply sleep debt penalties
/// - Use adaptive learning algorithms
/// - Manage score caching for performance
class EnergyScoringEngine: ObservableObject {

    // MARK: - Dependencies

    private var energyProfileManager: EnergyProfileManager
    private var healthKitManager: HealthKitManager?

    // Energy score caching to prevent redundant calculations
    private var energyScoreCache: [Int: (score: Double, timestamp: Date)] = [:]
    private var activityEnergyScoreCache: [String: (score: Double, timestamp: Date)] = [:]
    private let cacheValidityDuration: TimeInterval = 60 // Cache valid for 1 minute

    // Adaptive learning system
    @Published var currentLearningStage: LearningStage = .unified
    private var cachedSystemMetrics: SystemMetrics?
    private var lastMetricsCalculation: Date?

    // MARK: - Initialization

    init(energyProfileManager: EnergyProfileManager, healthKitManager: HealthKitManager? = nil) {
        self.energyProfileManager = energyProfileManager
        self.healthKitManager = healthKitManager
    }

    // MARK: - Public Score Calculation

    /// Get user energy score for a specific hour (with adaptive learning)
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

        // 3. Sleep debt adjustment (from HealthKit)
        if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
            let sleepDebtHours = healthKit.sleepDebtHours
            let sleepPenalty = sleepDebtHours * AppConstants.SleepDebt.energyPenaltyPerHour
            onboardingAdjustedScore = max(AppConstants.SleepDebt.minimumEnergyScore, onboardingAdjustedScore - sleepPenalty)
        }

        // 4. Apply adaptive learning (stage-aware user feedback)
        let finalScore: Double
        if let userProfile = energyProfileManager.energyProfiles[hour], userProfile.samples > 0 {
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

    /// Get user energy score at a specific time (minute-level precision via interpolation)
    ///
    /// This method provides more granular energy predictions by interpolating between hourly values.
    /// Energy patterns in circadian rhythms change gradually, so linear interpolation provides
    /// accurate minute-level estimates without requiring 1440 data points per day.
    ///
    /// Example: At 14:30, returns the midpoint between 14:00 and 15:00 energy scores
    ///
    /// - Parameter time: The exact date/time for energy calculation
    /// - Returns: Interpolated energy score (0-6 scale)
    func getUserEnergyScore(at time: Date) -> Double {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)

        // Get energy scores for current and next hour
        let currentHourScore = getUserEnergyScore(for: hour)
        let nextHour = (hour + 1) % 24
        let nextHourScore = getUserEnergyScore(for: nextHour)

        // Linear interpolation based on minutes
        // At minute 0: 100% current hour, 0% next hour
        // At minute 30: 50% current hour, 50% next hour
        // At minute 59: ~2% current hour, ~98% next hour
        let minuteFraction = Double(minute) / 60.0
        let interpolatedScore = currentHourScore + (nextHourScore - currentHourScore) * minuteFraction

        return interpolatedScore
    }

    /// Get user activity energy score for a specific activity type and hour
    func getUserActivityEnergyScore(for activityType: FocusBlockManager.FocusBlockType, hour: Int) -> Double {
        // Check cache first
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        if let cached = activityEnergyScoreCache[cacheKey],
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration {
            return cached.score
        }

        // Calculate score
        // 1. Base TCM energy score
        let systemScore = getTCMEnergyScore(for: hour)

        // 2. Activity-specific onboarding adjustment
        let onboardingAdjustment = getOnboardingEnergyAdjustment(for: hour, activityType: activityType)

        // Try user feedback (activity-specific)
        let finalScore: Double
        if let userProfile = energyProfileManager.activityEnergyProfiles[activityType]?[hour], userProfile.samples > 0 {
            // For activity-specific, use simple blend for now (can enhance later)
            let blendRatio = min(0.35, Double(userProfile.samples) / 20.0 * 0.35)
            let baseWithOnboarding = systemScore + (onboardingAdjustment * 0.50)
            finalScore = (1.0 - blendRatio) * baseWithOnboarding + blendRatio * userProfile.avgReportedScore
        } else {
            // Fall back to general user energy score + onboarding adjustment
            finalScore = getUserEnergyScore(for: hour) + (onboardingAdjustment * 0.50)
        }

        // Cache the result
        activityEnergyScoreCache[cacheKey] = (finalScore, Date())

        return finalScore
    }

    /// Get user activity energy score at a specific time (minute-level precision via interpolation)
    ///
    /// Provides minute-granular activity-specific energy predictions by interpolating between hourly values.
    ///
    /// - Parameters:
    ///   - activityType: The type of activity (e.g., deep work, exercise)
    ///   - time: The exact date/time for energy calculation
    /// - Returns: Interpolated activity energy score (0-6 scale)
    func getUserActivityEnergyScore(for activityType: FocusBlockManager.FocusBlockType, at time: Date) -> Double {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)

        // Get energy scores for current and next hour
        let currentHourScore = getUserActivityEnergyScore(for: activityType, hour: hour)
        let nextHour = (hour + 1) % 24
        let nextHourScore = getUserActivityEnergyScore(for: activityType, hour: nextHour)

        // Linear interpolation based on minutes
        let minuteFraction = Double(minute) / 60.0
        let interpolatedScore = currentHourScore + (nextHourScore - currentHourScore) * minuteFraction

        return interpolatedScore
    }

    /// Invalidate cache for a specific hour
    func invalidateCache(for hour: Int) {
        energyScoreCache.removeValue(forKey: hour)
    }

    /// Invalidate cache for a specific activity and hour
    func invalidateActivityCache(for activityType: FocusBlockManager.FocusBlockType, hour: Int) {
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        activityEnergyScoreCache.removeValue(forKey: cacheKey)
        energyScoreCache.removeValue(forKey: hour)
    }

    // MARK: - TCM Energy Calculation

    func getTCMEnergyScore(for hour: Int) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 {
            hoursAfterWake += 24
        }

        switch hoursAfterWake {
        case 0...1:
            return 2.0
        case 2...4:
            return 4.5
        case 5...8:
            return 5.5
        case 9...12:
            return 4.0
        case 13...15:
            return 3.0
        case 16...18:
            return 2.5
        default:
            return 1.5
        }
    }

    // MARK: - Onboarding Integration

    private func getOnboardingEnergyAdjustment(for hour: Int, activityType: FocusBlockManager.FocusBlockType) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.75
        }

        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.75
        }

        let activityMapping: [FocusBlockManager.FocusBlockType: String] = [
            .deepWork: "deepWork",
            .creative: "creative",
            .learning: "learning",
            .meeting: "meeting",
            .admin: "admin",
            .exercise: "exercise"
        ]

        if let activityId = activityMapping[activityType],
           prefs.highEnergyActivities.contains(activityId) {
            adjustment += 0.3
        }

        return max(-1.0, min(1.0, adjustment))
    }

    private func getOnboardingEnergyAdjustmentGeneral(for hour: Int) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.5
        }

        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.5
        }

        return max(-1.0, min(1.0, adjustment))
    }

    // MARK: - Adaptive Learning System

    func getCurrentLearningStage() -> LearningStage {
        let shouldRecalculate: Bool
        if let lastCalculation = lastMetricsCalculation {
            shouldRecalculate = Date().timeIntervalSince(lastCalculation) > 300
        } else {
            shouldRecalculate = true
        }

        if shouldRecalculate {
            cachedSystemMetrics = LearningStageEngine.calculateMetrics(from: energyProfileManager.energyProfiles)
            lastMetricsCalculation = Date()

            let newStage = cachedSystemMetrics?.determineLearningStage() ?? .unified
            if newStage != currentLearningStage {
                currentLearningStage = newStage
                AppLogger.info("Learning stage upgraded to: \(newStage.displayName)", category: .energy)
            }
        }

        return currentLearningStage
    }

    func getSystemMetrics() -> SystemMetrics {
        if cachedSystemMetrics == nil {
            _ = getCurrentLearningStage()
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

    func invalidateLearningStage() {
        lastMetricsCalculation = nil
    }

    private func getUserFeedbackScore(profile: FocusBlockManager.EnergyProfile, stage: LearningStage, hour: Int) -> Double {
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

    // MARK: - Context Insights (Phase 3)

    /// Get significant context tag correlations from all feedback data
    func getContextInsights(minimumImpact: Double = 0.3) -> [TagCorrelation] {
        // Aggregate all feedback history from all hours
        var allFeedback: [FeedbackDataPoint] = []
        for (_, profile) in energyProfileManager.energyProfiles {
            allFeedback.append(contentsOf: profile.feedbackHistory)
        }

        guard !allFeedback.isEmpty else { return [] }

        return AdaptiveLearningAlgorithms.getSignificantTagCorrelations(
            feedbackHistory: allFeedback,
            minimumImpact: minimumImpact
        )
    }

    // MARK: - Dependency Updates

    func setHealthKitManager(_ manager: HealthKitManager) {
        self.healthKitManager = manager
    }
}
