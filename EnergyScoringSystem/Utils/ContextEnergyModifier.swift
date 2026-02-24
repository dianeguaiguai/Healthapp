import Foundation

// MARK: - Context Energy Modifier

/// Dynamically adjusts energy scores based on current context factors
///
/// This class takes detected context tags and applies scientifically-informed
/// modifiers to base energy scores, creating more accurate real-time predictions.
class ContextEnergyModifier {

    // MARK: - Configuration

    /// Configuration for context modifier weights and timing
    struct ModifierConfig {
        // Sleep-based modifiers
        let goodSleepBonus: Double = 0.4
        let poorSleepPenalty: Double = -0.6

        // Hydration modifiers
        let wellHydratedBonus: Double = 0.3
        let underHydratedPenalty: Double = -0.5

        // Meal timing modifiers (based on research on post-meal energy dips)
        let postMealPenalty: Double = -0.4  // Energy dip 30-120min after eating
        let postMealRecoveryHours: Double = 2.0  // When effect wears off

        // Caffeine modifiers (based on caffeine pharmacokinetics)
        let caffeineBonus: Double = 0.5  // Peak effect 30-60min after consumption
        let caffeinePeakWindow: TimeInterval = 3600  // 1 hour peak window
        let caffeineDecayRate: Double = 0.15  // 15% decay per hour after peak

        // Exercise modifiers
        let exerciseBonus: Double = 0.2  // General energy boost from recent exercise
        let exerciseRecencyWeight: Double = 0.8  // More recent = higher boost

        // Subjective state modifiers
        let motivatedBonus: Double = 0.3
        let stressedPenalty: Double = -0.4
        let distractedPenalty: Double = -0.3

        // Activity-specific sensitivity multipliers
        let deepWorkSensitivity: Double = 1.2  // More sensitive to all factors
        let creativeWorkSensitivity: Double = 1.0
        let exerciseSensitivity: Double = 0.8  // Less sensitive to mental factors
        let recoverySensitivity: Double = 0.6  // Recovery should be gentle
    }

    private let config = ModifierConfig()
    private let autoDetector = ContextTagAutoDetector()

    // MARK: - Public Methods

    /// Calculate context-adjusted energy score
    /// - Parameters:
    ///   - baseScore: Base energy score from historical patterns
    ///   - activityType: Type of activity being scored (affects sensitivity)
    ///   - currentTime: Time for which to calculate the score
    ///   - detectedTags: Pre-detected context tags (optional, will auto-detect if nil)
    /// - Returns: Context-adjusted energy score
    func calculateContextAdjustedScore(
        baseScore: Double,
        for activityType: FocusBlockType,
        at currentTime: Date,
        with detectedTags: Set<ContextTag>? = nil
    ) -> ContextAdjustedResult {

        // Get context tags (use provided or auto-detect)
        let contextTags = detectedTags ?? autoDetector.detectContextTags(at: currentTime)

        // Calculate base modifiers
        let modifiers = calculateIndividualModifiers(
            contextTags: contextTags,
            activityType: activityType,
            currentTime: currentTime
        )

        // Apply activity-specific sensitivity
        let sensitivityMultiplier = getSensitivityMultiplier(for: activityType)
        let adjustedModifiers = modifiers.map { modifier in
            ContextModifier(
                tag: modifier.tag,
                value: modifier.value * sensitivityMultiplier,
                reason: modifier.reason,
                confidence: modifier.confidence
            )
        }

        // Calculate final adjusted score
        let totalAdjustment = adjustedModifiers.reduce(0.0) { $0 + $1.value }
        let adjustedScore = max(0.5, min(6.0, baseScore + totalAdjustment))

        // Calculate overall confidence
        let confidence = calculateOverallConfidence(modifiers: adjustedModifiers)


        return ContextAdjustedResult(
            originalScore: baseScore,
            adjustedScore: adjustedScore,
            totalAdjustment: totalAdjustment,
            appliedModifiers: adjustedModifiers,
            detectedTags: contextTags,
            confidence: confidence,
            activityType: activityType,
            calculationTime: currentTime
        )
    }

    // MARK: - Private Methods

    /// Calculate individual modifiers for each detected context factor
    private func calculateIndividualModifiers(
        contextTags: Set<ContextTag>,
        activityType: FocusBlockType,
        currentTime: Date
    ) -> [ContextModifier] {
        var modifiers: [ContextModifier] = []

        // Sleep quality modifiers
        if contextTags.contains(.goodSleep) {
            modifiers.append(ContextModifier(
                tag: .goodSleep,
                value: config.goodSleepBonus,
                reason: "Well-rested from quality sleep",
                confidence: 0.9
            ))
        } else if contextTags.contains(.poorSleep) {
            modifiers.append(ContextModifier(
                tag: .poorSleep,
                value: config.poorSleepPenalty,
                reason: "Energy reduced due to poor sleep quality",
                confidence: 0.9
            ))
        }

        // Hydration modifiers
        if contextTags.contains(.wellHydrated) {
            modifiers.append(ContextModifier(
                tag: .wellHydrated,
                value: config.wellHydratedBonus,
                reason: "Optimal cognitive function from good hydration",
                confidence: 0.8
            ))
        } else if contextTags.contains(.underHydrated) {
            modifiers.append(ContextModifier(
                tag: .underHydrated,
                value: config.underHydratedPenalty,
                reason: "Reduced alertness due to dehydration",
                confidence: 0.8
            ))
        }

        // Post-meal energy dip
        if contextTags.contains(.postMeal) {
            let mealModifier = calculatePostMealModifier(currentTime: currentTime)
            modifiers.append(mealModifier)
        }

        // Caffeine effects
        if contextTags.contains(.hadCoffee) {
            let caffeineModifier = calculateCaffeineModifier(currentTime: currentTime)
            modifiers.append(caffeineModifier)
        }

        // Exercise boost
        if contextTags.contains(.exercisedToday) {
            let exerciseModifier = calculateExerciseModifier(currentTime: currentTime)
            modifiers.append(exerciseModifier)
        }

        // Subjective state modifiers
        if contextTags.contains(.motivated) {
            modifiers.append(ContextModifier(
                tag: .motivated,
                value: config.motivatedBonus,
                reason: "Enhanced focus from positive motivation",
                confidence: 0.7
            ))
        }

        if contextTags.contains(.stressed) {
            modifiers.append(ContextModifier(
                tag: .stressed,
                value: config.stressedPenalty,
                reason: "Reduced cognitive capacity due to stress",
                confidence: 0.8
            ))
        }

        if contextTags.contains(.distracted) {
            modifiers.append(ContextModifier(
                tag: .distracted,
                value: config.distractedPenalty,
                reason: "Impaired focus due to distractions",
                confidence: 0.7
            ))
        }

        return modifiers
    }

    /// Calculate time-sensitive post-meal modifier
    private func calculatePostMealModifier(currentTime: Date) -> ContextModifier {
        // Get most recent meal timing from IntermittentFastingManager
        let meals = IntermittentFastingManager.shared.getMealsForToday()
        let twoHoursAgo = currentTime.addingTimeInterval(-config.postMealRecoveryHours * 3600)

        // Find most recent meal within the effect window
        guard let mostRecentMeal = meals.filter({ $0.timestamp >= twoHoursAgo }).max(by: { $0.timestamp < $1.timestamp }) else {
            return ContextModifier(
                tag: .postMeal,
                value: config.postMealPenalty * 0.5, // Default mild penalty
                reason: "General post-meal energy adjustment",
                confidence: 0.6
            )
        }

        // Calculate time since meal
        let timeSinceMeal = currentTime.timeIntervalSince(mostRecentMeal.timestamp)
        let hoursSince = timeSinceMeal / 3600

        // Post-meal energy dip is strongest 30-90 minutes after eating
        let peakDipTime: Double = 1.0  // 1 hour post-meal
        let recoveryTime: Double = config.postMealRecoveryHours

        var modifier: Double
        var reason: String

        if hoursSince <= peakDipTime {
            // Building to peak dip
            let intensity = hoursSince / peakDipTime
            modifier = config.postMealPenalty * intensity
            reason = "Post-meal energy dip (\(Int(hoursSince * 60)) min after eating)"
        } else if hoursSince <= recoveryTime {
            // Recovering from dip
            let recovery = (hoursSince - peakDipTime) / (recoveryTime - peakDipTime)
            modifier = config.postMealPenalty * (1.0 - recovery)
            reason = "Recovering from post-meal dip (\(String(format: "%.1f", hoursSince))h after eating)"
        } else {
            // Fully recovered
            modifier = 0.0
            reason = "Post-meal recovery complete"
        }

        return ContextModifier(
            tag: .postMeal,
            value: modifier,
            reason: reason,
            confidence: 0.8
        )
    }

    /// Calculate time-sensitive caffeine modifier
    private func calculateCaffeineModifier(currentTime: Date) -> ContextModifier {
        // Get most recent coffee from CoffeeManager
        let coffeeLogs = CoffeeManager.shared.getCoffeeLogs(for: currentTime)
        let threeHoursAgo = currentTime.addingTimeInterval(-3 * 3600)

        guard let mostRecentCoffee = coffeeLogs.filter({ $0.timestamp >= threeHoursAgo }).max(by: { $0.timestamp < $1.timestamp }) else {
            return ContextModifier(
                tag: .hadCoffee,
                value: config.caffeineBonus * 0.3, // Default mild bonus
                reason: "General caffeine effect",
                confidence: 0.5
            )
        }

        // Calculate time since caffeine
        let timeSinceCoffee = currentTime.timeIntervalSince(mostRecentCoffee.timestamp)
        let hoursSince = timeSinceCoffee / 3600

        var modifier: Double
        var reason: String

        if hoursSince <= 0.5 {
            // Building to peak effect (30-60 min)
            let intensity = hoursSince / 0.5
            modifier = config.caffeineBonus * intensity
            reason = "Caffeine taking effect (\(Int(hoursSince * 60)) min ago)"
        } else if hoursSince <= 1.0 {
            // Peak effect window
            modifier = config.caffeineBonus
            reason = "Peak caffeine effect (\(Int(hoursSince * 60)) min ago)"
        } else {
            // Decaying effect
            let decay = pow((1.0 - config.caffeineDecayRate), hoursSince - 1.0)
            modifier = config.caffeineBonus * decay
            reason = "Declining caffeine effect (\(String(format: "%.1f", hoursSince))h ago)"
        }

        return ContextModifier(
            tag: .hadCoffee,
            value: max(0.0, modifier), // Never negative
            reason: reason,
            confidence: 0.8
        )
    }

    /// Calculate exercise modifier based on recency
    private func calculateExerciseModifier(currentTime: Date) -> ContextModifier {
        // Note: HealthKit integration would provide more precise timing
        // For now, we use a general boost with recency estimation

        // Assume exercise was earlier today for maximum benefit
        let hoursSinceAssumed: Double = 4.0 // Assume 4 hours ago for optimal benefit
        let recencyMultiplier = pow(config.exerciseRecencyWeight, hoursSinceAssumed / 24.0)
        let modifier = config.exerciseBonus * recencyMultiplier

        return ContextModifier(
            tag: .exercisedToday,
            value: modifier,
            reason: "Endorphin boost and improved circulation from exercise",
            confidence: 0.6
        )
    }

    /// Get activity-specific sensitivity multiplier
    private func getSensitivityMultiplier(for activityType: FocusBlockType) -> Double {
        switch activityType {
        case .deepWork:
            return config.deepWorkSensitivity
        case .creative:
            return config.creativeWorkSensitivity
        case .exercise:
            return config.exerciseSensitivity
        case .recovery:
            return config.recoverySensitivity
        default:
            return 1.0
        }
    }

    /// Calculate overall confidence score for the adjustment
    private func calculateOverallConfidence(modifiers: [ContextModifier]) -> Double {
        guard !modifiers.isEmpty else { return 0.5 }

        // Weight confidence by absolute impact
        let totalWeight = modifiers.reduce(0.0) { $0 + abs($1.value) }
        let weightedConfidence = modifiers.reduce(0.0) { result, modifier in
            result + (modifier.confidence * abs(modifier.value))
        }

        return totalWeight > 0 ? weightedConfidence / totalWeight : 0.5
    }
}

// MARK: - Supporting Models

/// Individual context modifier
struct ContextModifier {
    let tag: ContextTag
    let value: Double // Positive = energy boost, negative = energy penalty
    let reason: String
    let confidence: Double // 0.0 to 1.0
}

/// Result of context-aware energy adjustment
struct ContextAdjustedResult {
    let originalScore: Double
    let adjustedScore: Double
    let totalAdjustment: Double
    let appliedModifiers: [ContextModifier]
    let detectedTags: Set<ContextTag>
    let confidence: Double
    let activityType: FocusBlockType
    let calculationTime: Date

    /// Summary of adjustments for debugging
    var adjustmentSummary: String {
        let adjustmentString = totalAdjustment >= 0 ? "+\(String(format: "%.2f", totalAdjustment))" : "\(String(format: "%.2f", totalAdjustment))"
        return "\(String(format: "%.1f", originalScore)) → \(String(format: "%.1f", adjustedScore)) (\(adjustmentString))"
    }

    /// Most impactful modifier
    var primaryModifier: ContextModifier? {
        return appliedModifiers.max(by: { abs($0.value) < abs($1.value) })
    }
}