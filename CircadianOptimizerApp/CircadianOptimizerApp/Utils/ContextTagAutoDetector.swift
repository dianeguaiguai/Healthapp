import Foundation

// MARK: - Context Tag Auto-Detector

/// Detects context tags based on current data from various managers
///
/// This utility class examines data from HydrationManager, CoffeeManager,
/// HealthKit, and other sources to automatically detect which context tags
/// should be pre-selected in the feedback UI.
class ContextTagAutoDetector {

    // MARK: - Dependencies

    private let hydrationManager: HydrationManager
    private let coffeeManager: CoffeeManager
    private let healthKitManager: HealthKitManager
    private let fastingManager: IntermittentFastingManager

    // MARK: - Detection Thresholds

    private let wellHydratedThreshold: Double = 0.5  // 50% of daily goal
    private let underHydratedThreshold: Double = 0.5 // Below 50% of daily goal
    private let postMealWindow: TimeInterval = 2 * 3600 // 2 hours
    private let coffeeImpactWindow: TimeInterval = 3 * 3600 // 3 hours
    private let goodSleepThreshold: Double = 0.85 // 85% sleep efficiency
    private let poorSleepThreshold: Double = 0.75 // 75% sleep efficiency

    // MARK: - Initialization

    init(
        hydrationManager: HydrationManager = HydrationManager.shared,
        coffeeManager: CoffeeManager = CoffeeManager.shared,
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        fastingManager: IntermittentFastingManager = IntermittentFastingManager.shared
    ) {
        self.hydrationManager = hydrationManager
        self.coffeeManager = coffeeManager
        self.healthKitManager = healthKitManager
        self.fastingManager = fastingManager
    }

    // MARK: - Auto-Detection

    /// Detect context tags that should be auto-selected based on current data
    /// - Parameter referenceTime: Time to check context for (defaults to now)
    /// - Returns: Set of ContextTags that should be pre-selected
    func detectContextTags(at referenceTime: Date = Date()) -> Set<ContextTag> {
        var detectedTags = Set<ContextTag>()

        // 1. Sleep Quality Detection
        detectSleepQuality(&detectedTags)

        // 2. Hydration Status Detection
        detectHydrationStatus(&detectedTags)

        // 3. Post-Meal Detection
        detectPostMealStatus(&detectedTags, referenceTime: referenceTime)

        // 4. Coffee Detection
        detectCoffeeStatus(&detectedTags, referenceTime: referenceTime)

        // 5. Exercise Detection
        detectExerciseStatus(&detectedTags)


        return detectedTags
    }

    // MARK: - Individual Detection Methods

    /// Detect sleep quality tags based on HealthKit data
    private func detectSleepQuality(_ detectedTags: inout Set<ContextTag>) {
        guard healthKitManager.sleepEfficiency > 0 else { return }

        if healthKitManager.sleepEfficiency >= goodSleepThreshold {
            detectedTags.insert(.goodSleep)
        } else if healthKitManager.sleepEfficiency < poorSleepThreshold {
            detectedTags.insert(.poorSleep)
            #if DEBUG
            AppLogger.debug("Auto-detected: Poor Sleep (\(Int(healthKitManager.sleepEfficiency * 100))% efficiency)", category: .feedback)
            #endif
        }
        // Middle range (75-85%) = no auto-detection, let user decide
    }

    /// Detect hydration status based on HydrationManager data
    private func detectHydrationStatus(_ detectedTags: inout Set<ContextTag>) {
        let progress = hydrationManager.getHydrationProgress()

        if progress >= wellHydratedThreshold {
            detectedTags.insert(.wellHydrated)
            #if DEBUG
            AppLogger.debug("Auto-detected: Well Hydrated (\(Int(progress * 100))% of goal)", category: .feedback)
            #endif
        } else if progress > 0 && progress < underHydratedThreshold {
            detectedTags.insert(.underHydrated)
            #if DEBUG
            AppLogger.debug("Auto-detected: Under Hydrated (\(Int(progress * 100))% of goal)", category: .feedback)
            #endif
        }
        // If progress is exactly 0, no hydration data available, so don't auto-detect
    }

    /// Detect post-meal status based on meal logs
    private func detectPostMealStatus(_ detectedTags: inout Set<ContextTag>, referenceTime: Date) {
        let meals = fastingManager.getMealsForToday()
        let cutoffTime = referenceTime.addingTimeInterval(-postMealWindow)

        let hasRecentMeal = meals.contains { meal in
            meal.timestamp >= cutoffTime && meal.timestamp <= referenceTime
        }

        if hasRecentMeal {
            detectedTags.insert(.postMeal)

            // Find the most recent meal for logging
            if let mostRecentMeal = meals.filter({ $0.timestamp >= cutoffTime }).max(by: { $0.timestamp < $1.timestamp }) {
                let timeAgo = referenceTime.timeIntervalSince(mostRecentMeal.timestamp)
                let minutes = Int(timeAgo / 60)
                #if DEBUG
                AppLogger.debug("Auto-detected: Post Meal (\(minutes) minutes ago)", category: .feedback)
                #endif
            }
        }
    }

    /// Detect coffee status based on coffee logs
    private func detectCoffeeStatus(_ detectedTags: inout Set<ContextTag>, referenceTime: Date) {
        let coffeeHasImpact = coffeeManager.hasCoffeeInImpactWindow(at: referenceTime)

        if coffeeHasImpact {
            detectedTags.insert(.hadCoffee)

            // Find the most recent coffee for logging
            let coffeeLogs = coffeeManager.getCoffeeLogs(for: referenceTime)
            let cutoffTime = referenceTime.addingTimeInterval(-coffeeImpactWindow)

            if let mostRecentCoffee = coffeeLogs.filter({ $0.timestamp >= cutoffTime }).max(by: { $0.timestamp < $1.timestamp }) {
                let timeAgo = referenceTime.timeIntervalSince(mostRecentCoffee.timestamp)
                let hours = timeAgo / 3600
                #if DEBUG
                AppLogger.debug("Auto-detected: Had Coffee (\(String(format: "%.1f", hours)) hours ago)", category: .feedback)
                #endif
            }
        }
    }

    /// Detect exercise status based on HealthKit data
    private func detectExerciseStatus(_ detectedTags: inout Set<ContextTag>) {
        if healthKitManager.hasWorkoutInLast24Hours() {
            detectedTags.insert(.exercisedToday)
            #if DEBUG
            AppLogger.debug("Auto-detected: Exercised Today", category: .feedback)
            #endif
        }
    }

    // MARK: - Detection Result Model

    /// Result of auto-detection with metadata
    struct DetectionResult {
        let tags: Set<ContextTag>
        let detectionTime: Date
        let metadata: [ContextTag: DetectionMetadata]

        init(tags: Set<ContextTag>, detectionTime: Date = Date()) {
            self.tags = tags
            self.detectionTime = detectionTime
            self.metadata = [:]
        }
    }

    /// Metadata about how a tag was detected
    struct DetectionMetadata {
        let confidence: Double // 0.0 to 1.0
        let source: String // e.g., "HydrationManager", "HealthKit"
        let value: String // e.g., "75% of goal", "2.5 hours ago"
    }

    /// Get detailed detection result with metadata
    func detectContextTagsWithMetadata(at referenceTime: Date = Date()) -> DetectionResult {
        let tags = detectContextTags(at: referenceTime)
        return DetectionResult(tags: tags, detectionTime: referenceTime)
    }
}