import Foundation

// MARK: - Energy Modifier Calculators

/// Calculates energy modifiers at a specific time
/// Used for current and historical calculations (not future with time decay)
class EnergyModifierCalculators {
    
    // MARK: - Metabolic Modifiers
    
    /// Calculate metabolic modifiers at a specific time
    /// - Parameter context: Calculation context with target time and data
    /// - Returns: Metabolic modifiers (meals, hydration, post-meal movement)
    static func calculateMetabolicModifiers(
        context: EnergyCalculationContext
    ) -> EnergyMetabolicModifiers {
        let mealModifier = calculateMealModifier(context: context)
        let postMealMovementModifier = calculatePostMealMovementModifier(context: context)
        let hydrationModifier = calculateHydrationModifier(context: context)
        
        return EnergyMetabolicModifiers(
            meal: mealModifier,
            postMealMovement: postMealMovementModifier,
            hydration: hydrationModifier
        )
    }
    
    /// Calculate meal modifier at target time
    /// Post-meal dip: peaks at 1 hour, recovers by 2 hours
    private static func calculateMealModifier(context: EnergyCalculationContext) -> Double {
        let meals = getMealsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        
        // Find most recent meal within effect window (2 hours)
        // ✅ FIX: Add small buffer (1 second) to account for timing issues
        let twoHoursAgo = context.targetTime.addingTimeInterval(-2.0 * 3600)
        let targetTimeWithBuffer = context.targetTime.addingTimeInterval(1.0)
        let relevantMeals = meals.filter { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: today) &&
            meal.timestamp >= twoHoursAgo &&
            meal.timestamp <= targetTimeWithBuffer
        }
        
        guard let mostRecentMeal = relevantMeals.max(by: { $0.timestamp < $1.timestamp }) else {
            return 0.0 // No recent meal
        }
        
        let hoursSince = context.targetTime.timeIntervalSince(mostRecentMeal.timestamp) / 3600.0
        let peakDipTime: Double = 1.0
        let recoveryHours: Double = 2.0
        let postMealPenalty: Double = -0.4
        
        // Calculate modifier based on time since meal
        if hoursSince <= peakDipTime {
            // Building to peak dip
            let intensity = hoursSince / peakDipTime
            return postMealPenalty * intensity * 0.40 // 40% weight
        } else if hoursSince <= recoveryHours {
            // Recovering from dip
            let recovery = (hoursSince - peakDipTime) / (recoveryHours - peakDipTime)
            return postMealPenalty * (1.0 - recovery) * 0.40
        } else {
            // Fully recovered
            return 0.0
        }
    }
    
    /// Calculate post-meal movement modifier at target time
    /// Boost: +0.1 to +0.3 depending on time since movement
    private static func calculatePostMealMovementModifier(context: EnergyCalculationContext) -> Double {
        let meals = getMealsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        
        // Find meals with post-meal movement within effect window (3 hours)
        // ✅ FIX: Add small buffer (1 second) to account for timing issues
        let threeHoursAgo = context.targetTime.addingTimeInterval(-3.0 * 3600)
        let targetTimeWithBuffer = context.targetTime.addingTimeInterval(1.0)
        let relevantMeals = meals.filter { meal in
            meal.postMealMovement &&
            calendar.isDate(meal.timestamp, inSameDayAs: today) &&
            meal.timestamp >= threeHoursAgo &&
            meal.timestamp <= targetTimeWithBuffer
        }
        
        guard let mostRecentMeal = relevantMeals.max(by: { $0.timestamp < $1.timestamp }) else {
            return 0.0 // No recent post-meal movement
        }
        
        // Assume movement happens 15 minutes after meal
        let movementTime = mostRecentMeal.timestamp.addingTimeInterval(15 * 60)
        let hoursSince = context.targetTime.timeIntervalSince(movementTime) / 3600.0
        
        // Calculate boost based on time since movement
        if hoursSince <= 0.5 {
            return 0.1
        } else if hoursSince <= 1.5 {
            // Peak boost: +0.3
            let transition = (hoursSince - 0.5) / 1.0
            return 0.1 + (0.3 - 0.1) * transition
        } else if hoursSince <= 3.0 {
            // Sustained boost: +0.2
            let decay = (hoursSince - 1.5) / 1.5
            return 0.3 - (0.3 - 0.2) * decay
        } else {
            return 0.0
        }
    }
    
    /// Calculate hydration modifier at target time
    /// Metabolic boost: peaks at 30-40 min, lasts ~1 hour
    private static func calculateHydrationModifier(context: EnergyCalculationContext) -> Double {
        let hydrationLogs = getHydrationLogsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        
        // Find hydration logs within effect window (1 hour)
        // ✅ FIX: Add small buffer (1 second) to account for timing issues
        let oneHourAgo = context.targetTime.addingTimeInterval(-60 * 60)
        let targetTimeWithBuffer = context.targetTime.addingTimeInterval(1.0)
        let relevantLogs = hydrationLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today) &&
            log.timestamp >= oneHourAgo &&
            log.timestamp <= targetTimeWithBuffer
        }
        
        var totalBoost: Double = 0.0
        
        for log in relevantLogs {
            let minutesSince = context.targetTime.timeIntervalSince(log.timestamp) / 60.0
            
            // Peak at 35 minutes, total duration 60 minutes
            let peakTime: Double = 35.0
            let totalDuration: Double = 60.0
            
            // Base boost based on volume (500ml = 0.4 boost)
            let baseBoost = min(0.5, (Double(log.amount) / 500.0) * 0.4)
            
            if minutesSince <= peakTime {
                // Rising phase
                let intensity = minutesSince / peakTime
                totalBoost += baseBoost * intensity
            } else if minutesSince <= totalDuration {
                // Decay phase
                let decayPhase = minutesSince - peakTime
                let decayDuration = totalDuration - peakTime
                let decayFactor = 1.0 - (decayPhase / decayDuration)
                totalBoost += baseBoost * decayFactor
            }
        }
        
        return totalBoost
    }
    
    // MARK: - Neural Modifiers
    
    /// Calculate neural modifiers at a specific time
    /// - Parameter context: Calculation context with target time and data
    /// - Returns: Neural modifiers (coffee, exercise)
    static func calculateNeuralModifiers(
        context: EnergyCalculationContext
    ) -> NeuralModifiers {
        let coffeeModifier = calculateCoffeeModifier(context: context)
        let exerciseModifier = calculateExerciseModifier(context: context)
        
        return NeuralModifiers(
            coffee: coffeeModifier,
            exercise: exerciseModifier
        )
    }
    
    /// Calculate coffee modifier at target time
    /// Peak effect: 30-60 min, 5-hour half-life decay
    private static func calculateCoffeeModifier(context: EnergyCalculationContext) -> Double {
        let coffeeLogs = getCoffeeLogsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        
        // Find coffee logs up to target time
        // ✅ FIX: Add small buffer (1 second) to account for timing issues
        // This ensures recently logged coffee (within 1 second) is included
        let targetTimeWithBuffer = context.targetTime.addingTimeInterval(1.0)
        let relevantLogs = coffeeLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today) &&
            log.timestamp <= targetTimeWithBuffer
        }
        
        var totalEffect: Double = 0.0
        
        for coffee in relevantLogs {
            let hoursSince = context.targetTime.timeIntervalSince(coffee.timestamp) / 3600.0
            
            // Peak effect: 45 minutes (0.75 hours)
            let peakTime: Double = 0.75
            let halfLife: Double = 5.0
            let peakBoost: Double = 0.5
            
            if hoursSince <= peakTime {
                // Rising phase
                let intensity = hoursSince / peakTime
                totalEffect += peakBoost * intensity
            } else {
                // Decay phase: exponential decay with 5-hour half-life
                let hoursSincePeak = hoursSince - peakTime
                let decayFactor = exp(-hoursSincePeak / halfLife)
                totalEffect += peakBoost * decayFactor
            }
        }
        
        // Weight: 12% of neural pillar
        return totalEffect * 0.12
    }
    
    /// Calculate exercise modifier at target time
    /// Biphasic: fatigue then boost
    private static func calculateExerciseModifier(context: EnergyCalculationContext) -> Double {
        let exerciseSessions = getExerciseSessionsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        
        // Find exercise sessions up to target time
        // ✅ FIX: Add small buffer (1 second) to account for timing issues
        let targetTimeWithBuffer = context.targetTime.addingTimeInterval(1.0)
        let relevantSessions = exerciseSessions.filter { session in
            calendar.isDate(session.startDate, inSameDayAs: today) &&
            session.startDate <= targetTimeWithBuffer
        }
        
        var totalEffect: Double = 0.0
        
        for session in relevantSessions {
            let hoursSince = context.targetTime.timeIntervalSince(session.startDate) / 3600.0
            let normalizedDuration = min(Double(session.durationMinutes) / 30.0, 2.0)
            
            if hoursSince <= 1.0 {
                // Fatigue phase: -0.3 * intensity
                let fatigue = -0.3 * normalizedDuration
                totalEffect += fatigue * (1.0 - hoursSince)
            } else if hoursSince <= 3.0 {
                // Transition: moving from fatigue to boost
                let transition = (hoursSince - 1.0) / 2.0
                let fatigue = -0.3 * normalizedDuration
                let boost = 0.4 * normalizedDuration
                totalEffect += fatigue * (1.0 - transition) + boost * transition
            } else if hoursSince <= 5.0 {
                // Boost phase: +0.4 * intensity
                let boost = 0.4 * normalizedDuration
                let boostDecay = (hoursSince - 3.0) / 2.0
                totalEffect += boost * (1.0 - boostDecay * 0.5)
            }
            // Beyond 5 hours: no effect
        }
        
        // Weight: 15% of neural pillar
        return totalEffect * 0.15
    }
    
    // MARK: - Data Access Helpers (same as TimeDecayCalculators)
    
    private static func getCoffeeLogsForContext(context: EnergyCalculationContext) -> [CoffeeLog] {
        if let temporaryData = context.temporaryData, let logs = temporaryData.coffeeLogs {
            return logs
        }
        return CoffeeManager.shared.coffeeLogs
    }
    
    private static func getMealsForContext(context: EnergyCalculationContext) -> [EnhancedMealEntry] {
        if let temporaryData = context.temporaryData, let meals = temporaryData.meals {
            return meals
        }
        return MealTrackingManager.shared.todaysMeals
    }
    
    private static func getHydrationLogsForContext(context: EnergyCalculationContext) -> [HydrationLog] {
        if let temporaryData = context.temporaryData, let logs = temporaryData.hydrationLogs {
            return logs
        }
        let hydrationManager = HydrationManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        return hydrationManager.getHydrationLogs(for: today)
    }
    
    private static func getExerciseSessionsForContext(context: EnergyCalculationContext) -> [ExerciseSession] {
        if let temporaryData = context.temporaryData, let sessions = temporaryData.exerciseSessions {
            return sessions
        }
        return ExerciseTrackingManager.shared.getAllSessions()
    }
}

