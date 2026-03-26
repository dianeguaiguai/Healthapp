import Foundation

// MARK: - Context Timing Optimizer

/// Optimizes activity scheduling based on predicted context factors
///
/// This class uses context awareness to provide intelligent timing recommendations,
/// such as avoiding deep work during post-meal periods or suggesting hydration breaks
/// before important focus blocks.
class ContextTimingOptimizer {

    // MARK: - Dependencies

    private let contextModifier = ContextEnergyModifier()
    private let autoDetector = ContextTagAutoDetector()
    private let hydrationManager = HydrationManager.shared
    private let coffeeManager = CoffeeManager.shared
    private let fastingManager = IntermittentFastingManager.shared

    // MARK: - Configuration

    struct OptimizationConfig {
        // Timing windows for different factors
        let postMealAvoidanceWindow: TimeInterval = 90 * 60 // 90 minutes
        let preHydrationReminderWindow: TimeInterval = 10 * 60 // 10 minutes before
        let coffeeCooldownWindow: TimeInterval = 4 * 3600 // 4 hours between coffee
        let optimalWorkWindow: TimeInterval = 2 * 3600 // 2 hour focused work sessions

        // Activity-specific constraints
        let deepWorkMinHydrationLevel: Double = 0.6 // 60% of daily goal
        let exerciseMinHydrationLevel: Double = 0.7 // 70% of daily goal
        let creativeWorkPostMealDelay: TimeInterval = 60 * 60 // 1 hour after meal
        let recoveryPreferPostMeal: Bool = true // Recovery sessions benefit from post-meal

        // Context conflict weights
        let hydrationConflictWeight: Double = 0.8
        let mealTimingConflictWeight: Double = 0.9
        let caffeineConflictWeight: Double = 0.7
        let sleepQualityWeight: Double = 1.0
    }

    private let config = OptimizationConfig()

    // MARK: - Public Methods

    /// Find optimal time slots for an activity within a given window
    /// - Parameters:
    ///   - activityType: Type of activity to schedule
    ///   - searchWindow: Time window to search within
    ///   - duration: Duration of the activity
    ///   - preferredTime: Optional preferred start time
    /// - Returns: Ranked list of optimal time slots
    func findOptimalTimeSlots(
        for activityType: FocusBlockType,
        within searchWindow: TimeInterval,
        duration: TimeInterval,
        from startTime: Date = Date(),
        preferredTime: Date? = nil
    ) -> [OptimalTimeSlot] {
        var candidates: [OptimalTimeSlot] = []

        // Generate time slot candidates every 15 minutes
        let intervalStep: TimeInterval = 15 * 60 // 15 minutes
        let endSearchTime = startTime.addingTimeInterval(searchWindow)

        var candidateTime = startTime
        while candidateTime < endSearchTime {
            let slot = evaluateTimeSlot(
                activityType: activityType,
                startTime: candidateTime,
                duration: duration
            )

            candidates.append(slot)
            candidateTime = candidateTime.addingTimeInterval(intervalStep)
        }

        // Sort by optimization score (highest first)
        candidates.sort { $0.optimizationScore > $1.optimizationScore }

        // Apply preferred time boost if specified
        if let preferredTime = preferredTime {
            candidates = boostPreferredTime(candidates, preferredTime: preferredTime)
        }

        AppLogger.debug("Found \(candidates.count) time slots for \(activityType.rawValue), top score: \(String(format: "%.1f", candidates.first?.optimizationScore ?? 0))", category: .insights)

        return Array(candidates.prefix(5)) // Return top 5 candidates
    }

    /// Get context-aware recommendations for immediate scheduling
    /// - Parameter activityType: Type of activity to schedule
    /// - Returns: Immediate scheduling recommendation
    func getImmediateSchedulingRecommendation(
        for activityType: FocusBlockType
    ) -> SchedulingRecommendation {
        let currentTime = Date()
        let currentContext = autoDetector.detectContextTags(at: currentTime)

        // Evaluate current time
        let currentSlot = evaluateTimeSlot(
            activityType: activityType,
            startTime: currentTime,
            duration: getDefaultDuration(for: activityType)
        )

        // Check for immediate conflicts
        let conflicts = identifyContextConflicts(
            activityType: activityType,
            startTime: currentTime,
            detectedTags: currentContext
        )

        if conflicts.isEmpty && currentSlot.optimizationScore >= 0.7 {
            // Good to go now
            return SchedulingRecommendation(
                recommendation: .scheduleNow,
                score: currentSlot.optimizationScore,
                reasoning: "Optimal conditions detected for \(activityType.rawValue)",
                contextFactors: currentSlot.contextFactors,
                suggestedTime: currentTime,
                alternatives: []
            )
        } else {
            // Find better time
            let optimalSlots = findOptimalTimeSlots(
                for: activityType,
                within: 4 * 3600, // Next 4 hours
                duration: getDefaultDuration(for: activityType),
                from: currentTime
            )

            let bestAlternative = optimalSlots.first

            return SchedulingRecommendation(
                recommendation: .scheduleOptimal,
                score: bestAlternative?.optimizationScore ?? 0.5,
                reasoning: generateRecommendationReasoning(conflicts: conflicts, activityType: activityType),
                contextFactors: currentSlot.contextFactors,
                suggestedTime: bestAlternative?.startTime ?? currentTime.addingTimeInterval(60 * 60),
                alternatives: Array(optimalSlots.prefix(3))
            )
        }
    }

    /// Suggest proactive context optimizations
    /// - Parameters:
    ///   - upcomingActivity: Activity scheduled in the near future
    ///   - scheduledTime: When the activity is scheduled
    /// - Returns: List of proactive suggestions
    func suggestProactiveOptimizations(
        for upcomingActivity: FocusBlockType,
        scheduledAt scheduledTime: Date
    ) -> [ProactiveOptimization] {
        let currentTime = Date()
        let timeUntilActivity = scheduledTime.timeIntervalSince(currentTime)
        var suggestions: [ProactiveOptimization] = []

        // Only suggest if activity is within next 2 hours
        guard timeUntilActivity > 0 && timeUntilActivity <= 2 * 3600 else {
            return suggestions
        }

        // Hydration suggestions
        let hydrationProgress = hydrationManager.getHydrationProgress()
        let requiredHydrationLevel = getRequiredHydrationLevel(for: upcomingActivity)

        if hydrationProgress < requiredHydrationLevel {
            let recommendedIntake = Int(Double(hydrationManager.getHydrationGoal()) * (requiredHydrationLevel - hydrationProgress))
            suggestions.append(ProactiveOptimization(
                type: .preHydration,
                priority: .high,
                suggestedTime: scheduledTime.addingTimeInterval(-config.preHydrationReminderWindow),
                message: "Hydrate before your \(upcomingActivity.rawValue.lowercased()) session",
                details: "Drink \(recommendedIntake)ml of water to reach optimal hydration level",
                contextFactor: .wellHydrated,
                estimatedImpact: 0.3
            ))
        }

        // Caffeine timing suggestions
        if shouldSuggestCaffeineBeforeActivity(activityType: upcomingActivity, scheduledTime: scheduledTime) {
            let optimalCoffeeTime = scheduledTime.addingTimeInterval(-45 * 60) // 45 min before
            suggestions.append(ProactiveOptimization(
                type: .caffeineOptimization,
                priority: .medium,
                suggestedTime: optimalCoffeeTime,
                message: "Coffee timing optimization",
                details: "Have coffee 45 minutes before your session for peak effect",
                contextFactor: .hadCoffee,
                estimatedImpact: 0.4
            ))
        }

        // Meal timing warnings
        if let mealConflict = checkMealTimingConflict(activityType: upcomingActivity, scheduledTime: scheduledTime) {
            suggestions.append(ProactiveOptimization(
                type: .mealTiming,
                priority: .high,
                suggestedTime: currentTime,
                message: "Meal timing adjustment needed",
                details: mealConflict.advice,
                contextFactor: .postMeal,
                estimatedImpact: 0.5
            ))
        }

        return suggestions.sorted { $0.priority.rawValue > $1.priority.rawValue }
    }

    // MARK: - Private Methods

    /// Evaluate a specific time slot for an activity
    private func evaluateTimeSlot(
        activityType: FocusBlockType,
        startTime: Date,
        duration: TimeInterval
    ) -> OptimalTimeSlot {
        let endTime = startTime.addingTimeInterval(duration)

        // Get predicted context for the time slot
        let predictedContext = predictContextAtTime(startTime)

        // Calculate base energy score
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )

        let contextResult = energyScoringEngine.getContextAwareEnergyScore(
            for: activityType,
            at: startTime,
            includeContext: true
        )

        // Calculate context compatibility
        let contextCompatibility = calculateContextCompatibility(
            activityType: activityType,
            predictedContext: predictedContext
        )

        // Identify conflicts
        let conflicts = identifyContextConflicts(
            activityType: activityType,
            startTime: startTime,
            detectedTags: predictedContext
        )

        // Calculate final optimization score
        let baseScore = EnergyScoringEngine.convertEnergyScoreToProgress(contextResult.adjustedScore)
        let compatibilityScore = contextCompatibility
        let conflictPenalty = conflicts.reduce(0.0) { $0 + $1.severityWeight }

        let finalScore = max(0.0, min(1.0, (baseScore + compatibilityScore) / 2.0 - conflictPenalty))

        return OptimalTimeSlot(
            startTime: startTime,
            endTime: endTime,
            activityType: activityType,
            optimizationScore: finalScore,
            contextFactors: Array(predictedContext),
            energyScore: contextResult.adjustedScore,
            conflicts: conflicts,
            reasoning: generateSlotReasoning(
                activityType: activityType,
                score: finalScore,
                contextFactors: predictedContext,
                conflicts: conflicts
            )
        )
    }

    /// Predict context tags at a future time
    private func predictContextAtTime(_ time: Date) -> Set<ContextTag> {
        var predictedTags = Set<ContextTag>()

        // For now, use current context as prediction
        // In future versions, this could include:
        // - Scheduled meals
        // - Hydration trends
        // - Planned coffee breaks
        // - Exercise schedules

        let currentTags = autoDetector.detectContextTags(at: time)

        // Predict hydration based on current trajectory
        let currentProgress = hydrationManager.getHydrationProgress()
        if currentProgress >= 0.5 {
            predictedTags.insert(.wellHydrated)
        } else if currentProgress > 0 {
            predictedTags.insert(.underHydrated)
        }

        // Predict coffee effects if recent intake
        if CoffeeManager.shared.hasCoffeeInImpactWindow(at: time) {
            predictedTags.insert(.hadCoffee)
        }

        // Copy over stable factors (sleep quality, exercise)
        if currentTags.contains(.goodSleep) { predictedTags.insert(.goodSleep) }
        if currentTags.contains(.poorSleep) { predictedTags.insert(.poorSleep) }
        if currentTags.contains(.exercisedToday) { predictedTags.insert(.exercisedToday) }

        return predictedTags
    }

    /// Calculate how compatible an activity is with predicted context
    private func calculateContextCompatibility(
        activityType: FocusBlockType,
        predictedContext: Set<ContextTag>
    ) -> Double {
        var compatibilityScore: Double = 0.0

        // Define activity preferences for context factors
        switch activityType {
        case .deepWork:
            if predictedContext.contains(.wellHydrated) { compatibilityScore += 0.3 }
            if predictedContext.contains(.hadCoffee) { compatibilityScore += 0.2 }
            if predictedContext.contains(.goodSleep) { compatibilityScore += 0.2 }
            if predictedContext.contains(.postMeal) { compatibilityScore -= 0.4 } // Avoid post-meal
            if predictedContext.contains(.underHydrated) { compatibilityScore -= 0.3 }

        case .creative:
            if predictedContext.contains(.goodSleep) { compatibilityScore += 0.3 }
            if predictedContext.contains(.motivated) { compatibilityScore += 0.2 }
            if predictedContext.contains(.stressed) { compatibilityScore -= 0.3 }
            if predictedContext.contains(.postMeal) { compatibilityScore -= 0.2 } // Mild avoidance

        case .exercise:
            if predictedContext.contains(.wellHydrated) { compatibilityScore += 0.4 } // Critical for exercise
            if predictedContext.contains(.hadCoffee) { compatibilityScore += 0.1 }
            if predictedContext.contains(.exercisedToday) { compatibilityScore -= 0.2 } // Avoid overexertion
            if predictedContext.contains(.underHydrated) { compatibilityScore -= 0.5 } // Dangerous

        case .recovery:
            if predictedContext.contains(.postMeal) { compatibilityScore += 0.2 } // Good for recovery
            if predictedContext.contains(.stressed) { compatibilityScore += 0.3 } // Recovery helps stress
            if predictedContext.contains(.hadCoffee) { compatibilityScore -= 0.1 } // Prefer calmer state

        default:
            break
        }

        return max(0.0, min(1.0, compatibilityScore))
    }

    /// Identify context conflicts for an activity at a specific time
    private func identifyContextConflicts(
        activityType: FocusBlockType,
        startTime: Date,
        detectedTags: Set<ContextTag>
    ) -> [ContextConflict] {
        var conflicts: [ContextConflict] = []

        // Check hydration requirements
        let hydrationProgress = hydrationManager.getHydrationProgress()
        let requiredLevel = getRequiredHydrationLevel(for: activityType)

        if hydrationProgress < requiredLevel {
            conflicts.append(ContextConflict(
                type: ContextConflict.ConflictType.hydrationDeficit,
                severity: ContextConflict.ConflictSeverity.medium,
                severityWeight: 0.3,
                message: "Suboptimal hydration level",
                suggestion: "Drink water before starting",
                affectedContext: .underHydrated
            ))
        }

        // Check post-meal conflicts for cognitive activities
        if detectedTags.contains(.postMeal) && (activityType == .deepWork || activityType == .creative) {
            conflicts.append(ContextConflict(
                type: ContextConflict.ConflictType.postMealDip,
                severity: ContextConflict.ConflictSeverity.high,
                severityWeight: 0.4,
                message: "Post-meal energy dip expected",
                suggestion: "Wait 60-90 minutes after eating",
                affectedContext: .postMeal
            ))
        }

        // Check caffeine timing for sleep-sensitive activities
        if detectedTags.contains(.hadCoffee) && activityType == .recovery {
            conflicts.append(ContextConflict(
                type: ContextConflict.ConflictType.caffeineInterference,
                severity: ContextConflict.ConflictSeverity.low,
                severityWeight: 0.2,
                message: "Caffeine may interfere with relaxation",
                suggestion: "Consider postponing or avoiding caffeine",
                affectedContext: .hadCoffee
            ))
        }

        return conflicts
    }

    // MARK: - Helper Methods

    private func getDefaultDuration(for activityType: FocusBlockType) -> TimeInterval {
        switch activityType {
        case .deepWork: return 90 * 60 // 90 minutes
        case .creative: return 60 * 60 // 60 minutes
        case .exercise: return 45 * 60 // 45 minutes
        case .recovery: return 30 * 60 // 30 minutes
        default: return 60 * 60 // 60 minutes default
        }
    }

    private func getRequiredHydrationLevel(for activityType: FocusBlockType) -> Double {
        switch activityType {
        case .exercise: return config.exerciseMinHydrationLevel
        case .deepWork: return config.deepWorkMinHydrationLevel
        default: return 0.4 // 40% minimum for other activities
        }
    }

    private func boostPreferredTime(
        _ candidates: [OptimalTimeSlot],
        preferredTime: Date
    ) -> [OptimalTimeSlot] {
        return candidates.map { slot in
            let timeDiff = abs(slot.startTime.timeIntervalSince(preferredTime))
            let proximityBonus = timeDiff < 30 * 60 ? 0.2 : 0.0 // 20% boost if within 30 minutes

            var boostedSlot = slot
            boostedSlot.optimizationScore = min(1.0, slot.optimizationScore + proximityBonus)
            return boostedSlot
        }.sorted { $0.optimizationScore > $1.optimizationScore }
    }

    private func shouldSuggestCaffeineBeforeActivity(activityType: FocusBlockType, scheduledTime: Date) -> Bool {
        // Only suggest for cognitive activities
        guard activityType == .deepWork || activityType == .creative else { return false }

        // Check if user hasn't had coffee recently
        let lastCoffee = CoffeeManager.shared.getCoffeeLogs(for: Date()).max { $0.timestamp < $1.timestamp }

        if let lastCoffeeTime = lastCoffee?.timestamp {
            let timeSinceLastCoffee = scheduledTime.timeIntervalSince(lastCoffeeTime)
            return timeSinceLastCoffee >= config.coffeeCooldownWindow
        }

        return true // No recent coffee
    }

    private func checkMealTimingConflict(activityType: FocusBlockType, scheduledTime: Date) -> (advice: String, severity: ContextConflict.ConflictSeverity)? {
        let meals = fastingManager.getMealsForToday()
        let postMealWindow = config.postMealAvoidanceWindow

        // Check if activity conflicts with post-meal period
        let conflictingMeal = meals.first { meal in
            let timeSinceMeal = scheduledTime.timeIntervalSince(meal.timestamp)
            return timeSinceMeal > 0 && timeSinceMeal < postMealWindow
        }

        if let meal = conflictingMeal, (activityType == .deepWork || activityType == .creative) {
            let timeSinceMeal = scheduledTime.timeIntervalSince(meal.timestamp)
            let minutesSinceMeal = Int(timeSinceMeal / 60)

            return (
                advice: "Consider waiting until \(Int(postMealWindow/60 - timeSinceMeal/60)) more minutes have passed since your meal",
                severity: ContextConflict.ConflictSeverity.high
            )
        }

        return nil
    }

    private func generateSlotReasoning(
        activityType: FocusBlockType,
        score: Double,
        contextFactors: Set<ContextTag>,
        conflicts: [ContextConflict]
    ) -> String {
        if conflicts.isEmpty && score >= 0.8 {
            return "Excellent conditions for \(activityType.rawValue.lowercased())"
        } else if conflicts.isEmpty && score >= 0.6 {
            return "Good conditions for \(activityType.rawValue.lowercased())"
        } else if conflicts.count == 1 {
            return "Minor conflict: \(conflicts.first!.message)"
        } else {
            return "Multiple conflicts detected"
        }
    }

    private func generateRecommendationReasoning(conflicts: [ContextConflict], activityType: FocusBlockType) -> String {
        if conflicts.isEmpty {
            return "Current conditions are suboptimal for \(activityType.rawValue.lowercased())"
        } else {
            let primaryConflict = conflicts.max { $0.severityWeight < $1.severityWeight }!
            return primaryConflict.message + ". " + primaryConflict.suggestion
        }
    }
}

// MARK: - Supporting Models

/// Represents an optimal time slot for an activity
struct OptimalTimeSlot {
    let startTime: Date
    let endTime: Date
    let activityType: FocusBlockType
    var optimizationScore: Double // 0.0 to 1.0
    let contextFactors: [ContextTag]
    let energyScore: Double
    let conflicts: [ContextConflict]
    let reasoning: String
}

/// Overall scheduling recommendation
struct SchedulingRecommendation {
    let recommendation: RecommendationType
    let score: Double
    let reasoning: String
    let contextFactors: [ContextTag]
    let suggestedTime: Date
    let alternatives: [OptimalTimeSlot]

    enum RecommendationType {
        case scheduleNow
        case scheduleOptimal
        case postpone
        case notRecommended
    }
}

/// Proactive optimization suggestion
struct ProactiveOptimization {
    let type: OptimizationType
    let priority: Priority
    let suggestedTime: Date
    let message: String
    let details: String
    let contextFactor: ContextTag
    let estimatedImpact: Double // 0.0 to 1.0

    enum OptimizationType {
        case preHydration
        case caffeineOptimization
        case mealTiming
        case recoveryBreak
        case environmentalAdjustment
    }

    enum Priority: Int, CaseIterable {
        case low = 1
        case medium = 2
        case high = 3
        case critical = 4
    }
}

/// Context conflict identification
struct ContextConflict {
    let type: ConflictType
    let severity: ConflictSeverity
    let severityWeight: Double // Impact on optimization score
    let message: String
    let suggestion: String
    let affectedContext: ContextTag

    enum ConflictType {
        case hydrationDeficit
        case postMealDip
        case caffeineInterference
        case sleepDeprivation
        case environmentalDistraction
    }

    enum ConflictSeverity: Int {
        case low = 1
        case medium = 2
        case high = 3
        case critical = 4
    }
}