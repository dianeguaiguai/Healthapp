import Foundation

// MARK: - Time Decay Calculators

/// Calculates time decay factors for various health interventions
/// All calculations are based on research-backed pharmacokinetic models
class TimeDecayCalculators {
    
    // MARK: - Coffee Decay (5-hour half-life)
    
    /// Calculate coffee/caffeine decay from current time to target time
    /// Model: 5-hour half-life exponential decay, peak effect at 30-60 minutes
    /// - Parameters:
    ///   - from: Current time
    ///   - to: Target time
    ///   - context: Calculation context with data access
    /// - Returns: Decay modifier (positive if recovering, negative if decaying further)
    static func calculateCoffeeDecay(
        from currentTime: Date,
        to targetTime: Date,
        context: EnergyCalculationContext
    ) -> Double {
        let coffeeLogs = getCoffeeLogsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        var totalDecay: Double = 0.0
        
        // Coffee effect window: ~10 hours (5-hour half-life means minimal effect after ~10h)
        let coffeeEffectWindow: Double = 10.0
        let windowStart = targetTime.addingTimeInterval(-coffeeEffectWindow * 3600)
        
        // Filter coffee logs that could affect target time
        let relevantLogs = coffeeLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today) &&
            log.timestamp <= currentTime &&  // Must have happened before/at current time
            log.timestamp >= windowStart      // Could still affect target time
        }
        
        for coffee in relevantLogs {
            let hoursSinceAtCurrent = currentTime.timeIntervalSince(coffee.timestamp) / 3600.0
            let hoursSinceAtTarget = targetTime.timeIntervalSince(coffee.timestamp) / 3600.0
            
            // Peak effect: 30-60 minutes after consumption (use 45 min = 0.75 hours)
            let peakTime: Double = 0.75
            let halfLife: Double = 5.0 // 5-hour half-life
            
            // Calculate effect at current time
            let effectAtCurrent = calculateCoffeeEffect(
                hoursSince: hoursSinceAtCurrent,
                peakTime: peakTime,
                halfLife: halfLife
            )
            
            // Calculate effect at target time
            let effectAtTarget = calculateCoffeeEffect(
                hoursSince: hoursSinceAtTarget,
                peakTime: peakTime,
                halfLife: halfLife
            )
            
            // Decay = difference (positive if recovering, negative if decaying further)
            // Weight: 12% of neural pillar ≈ 3% of total energy
            totalDecay += (effectAtTarget - effectAtCurrent) * 0.12
        }
        
        return totalDecay
    }
    
    /// Calculate coffee effect at a specific time after consumption
    private static func calculateCoffeeEffect(
        hoursSince: Double,
        peakTime: Double,
        halfLife: Double
    ) -> Double {
        guard hoursSince >= 0 else { return 0.0 }
        
        // Peak effect: 0.5 boost at peak time
        let peakBoost: Double = 0.5
        
        if hoursSince <= peakTime {
            // Rising phase: linear increase to peak
            let intensity = hoursSince / peakTime
            return peakBoost * intensity
        } else {
            // Decay phase: exponential decay with 5-hour half-life
            let hoursSincePeak = hoursSince - peakTime
            let decayFactor = exp(-hoursSincePeak / halfLife)
            return peakBoost * decayFactor
        }
    }
    
    // MARK: - Meal Decay (Post-meal dip recovery)
    
    /// Calculate meal decay from current time to target time
    /// Model: Post-meal dip peaks at 1 hour, recovers by 2 hours
    /// - Parameters:
    ///   - from: Current time
    ///   - to: Target time
    ///   - context: Calculation context with data access
    /// - Returns: Decay modifier (positive if recovering from dip)
    static func calculateMealDecay(
        from currentTime: Date,
        to targetTime: Date,
        context: EnergyCalculationContext
    ) -> Double {
        let meals = getMealsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        // Configuration matching ContextEnergyModifier
        let postMealPenalty: Double = -0.4  // Energy dip 30-120min after eating
        let postMealRecoveryHours: Double = 2.0  // When effect wears off
        let peakDipTime: Double = 1.0  // 1 hour post-meal
        
        // Find meals that could affect the target time (within 2 hours before target)
        let twoHoursBeforeTarget = targetTime.addingTimeInterval(-postMealRecoveryHours * 3600)
        let relevantMeals = meals.filter { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: today) &&
            meal.timestamp <= currentTime &&  // Must have happened before/at current time
            meal.timestamp >= twoHoursBeforeTarget  // Could still affect target time
        }
        
        guard let mostRecentMeal = relevantMeals.max(by: { $0.timestamp < $1.timestamp }) else {
            return 0.0 // No meal that could affect target time
        }
        
        // Calculate time since meal at current and target times
        let hoursSinceAtCurrent = currentTime.timeIntervalSince(mostRecentMeal.timestamp) / 3600.0
        let hoursSinceAtTarget = targetTime.timeIntervalSince(mostRecentMeal.timestamp) / 3600.0
        
        // Calculate modifier at current time
        let modifierAtCurrent = calculatePostMealModifier(
            hoursSince: hoursSinceAtCurrent,
            peakDipTime: peakDipTime,
            recoveryHours: postMealRecoveryHours,
            penalty: postMealPenalty
        )
        
        // Calculate modifier at target time
        let modifierAtTarget = calculatePostMealModifier(
            hoursSince: hoursSinceAtTarget,
            peakDipTime: peakDipTime,
            recoveryHours: postMealRecoveryHours,
            penalty: postMealPenalty
        )
        
        // Return difference (recovery from current to target)
        // Weight: 40% of metabolic pillar
        return (modifierAtTarget - modifierAtCurrent) * 0.40
    }
    
    /// Calculate post-meal modifier at a specific time
    private static func calculatePostMealModifier(
        hoursSince: Double,
        peakDipTime: Double,
        recoveryHours: Double,
        penalty: Double
    ) -> Double {
        if hoursSince <= peakDipTime {
            // Building to peak dip
            let intensity = hoursSince / peakDipTime
            return penalty * intensity
        } else if hoursSince <= recoveryHours {
            // Recovering from dip
            let recovery = (hoursSince - peakDipTime) / (recoveryHours - peakDipTime)
            return penalty * (1.0 - recovery)
        } else {
            // Fully recovered
            return 0.0
        }
    }
    
    // MARK: - Exercise Decay (Biphasic: fatigue then boost)
    
    /// Calculate exercise decay from current time to target time
    /// Model: Biphasic effect - fatigue 1-3 hours, then boost 3-5 hours
    /// - Parameters:
    ///   - from: Current time
    ///   - to: Target time
    ///   - context: Calculation context with data access
    /// - Returns: Decay modifier
    static func calculateExerciseDecay(
        from currentTime: Date,
        to targetTime: Date,
        context: EnergyCalculationContext
    ) -> Double {
        let exerciseSessions = getExerciseSessionsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        var totalDecay: Double = 0.0
        
        // Exercise effect window: 0-5 hours
        let exerciseEffectWindow: Double = 5.0
        let windowStart = targetTime.addingTimeInterval(-exerciseEffectWindow * 3600)
        
        // Filter sessions that could affect target time
        let relevantSessions = exerciseSessions.filter { session in
            calendar.isDate(session.startDate, inSameDayAs: today) &&
            session.startDate <= currentTime &&  // Must have happened before/at current time
            session.startDate >= windowStart     // Could still affect target time
        }
        
        for session in relevantSessions {
            let hoursSinceAtCurrent = currentTime.timeIntervalSince(session.startDate) / 3600.0
            let hoursSinceAtTarget = targetTime.timeIntervalSince(session.startDate) / 3600.0
            
            // Calculate effect at current time
            let effectAtCurrent = calculateExerciseEffect(
                hoursSince: hoursSinceAtCurrent,
                durationMinutes: session.durationMinutes
            )
            
            // Calculate effect at target time
            let effectAtTarget = calculateExerciseEffect(
                hoursSince: hoursSinceAtTarget,
                durationMinutes: session.durationMinutes
            )
            
            // Decay = difference
            // Weight: 15% of neural pillar ≈ 3.75% of total
            totalDecay += (effectAtTarget - effectAtCurrent) * 0.15
        }
        
        return totalDecay
    }
    
    /// Calculate exercise effect at a specific time after exercise
    private static func calculateExerciseEffect(
        hoursSince: Double,
        durationMinutes: Int
    ) -> Double {
        guard hoursSince >= 0 else { return 0.0 }
        
        // Biphasic model:
        // 0-1h: Fatigue phase (immediate)
        // 1-3h: Transition
        // 3-5h: Boost phase
        // 5h+: Decay
        
        let normalizedDuration = min(Double(durationMinutes) / 30.0, 2.0) // Normalize to 30 min = 1.0
        
        if hoursSince <= 1.0 {
            // Fatigue phase: -0.3 * intensity
            let fatigue = -0.3 * normalizedDuration
            return fatigue * (1.0 - hoursSince) // Linear recovery from fatigue
        } else if hoursSince <= 3.0 {
            // Transition: moving from fatigue to boost
            let transition = (hoursSince - 1.0) / 2.0
            let fatigue = -0.3 * normalizedDuration
            let boost = 0.4 * normalizedDuration
            return fatigue * (1.0 - transition) + boost * transition
        } else if hoursSince <= 5.0 {
            // Boost phase: +0.4 * intensity
            let boost = 0.4 * normalizedDuration
            let boostDecay = (hoursSince - 3.0) / 2.0
            return boost * (1.0 - boostDecay * 0.5) // Gradual decay
        } else {
            // Beyond 5 hours: minimal effect
            return 0.0
        }
    }
    
    // MARK: - Hydration Decay (1-hour duration, peak at 30-40 min)
    
    /// Calculate hydration decay from current time to target time
    /// Model: Metabolic boost peaks at 30-40 min, lasts ~1 hour
    /// - Parameters:
    ///   - from: Current time
    ///   - to: Target time
    ///   - context: Calculation context with data access
    /// - Returns: Decay modifier
    static func calculateHydrationDecay(
        from currentTime: Date,
        to targetTime: Date,
        context: EnergyCalculationContext
    ) -> Double {
        let hydrationLogs = getHydrationLogsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        var totalDecay: Double = 0.0
        
        // Hydration effect window: 0-60 minutes
        let hydrationEffectWindow: Double = 60.0
        let windowStart = targetTime.addingTimeInterval(-hydrationEffectWindow * 60)
        
        // Filter logs that could affect target time
        let relevantLogs = hydrationLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today) &&
            log.timestamp <= currentTime &&  // Must have happened before/at current time
            log.timestamp >= windowStart     // Could still affect target time
        }
        
        for log in relevantLogs {
            let minutesSinceAtCurrent = currentTime.timeIntervalSince(log.timestamp) / 60.0
            let minutesSinceAtTarget = targetTime.timeIntervalSince(log.timestamp) / 60.0
            
            // Peak at 35 minutes, total duration 60 minutes
            let peakTime: Double = 35.0
            let totalDuration: Double = 60.0
            
            // Base boost based on volume (500ml = 0.4 boost)
            let baseBoost = min(0.5, (Double(log.amount) / 500.0) * 0.4)
            
            // Calculate boost at current time
            let boostAtCurrent = calculateHydrationBoost(
                minutesSince: minutesSinceAtCurrent,
                peakTime: peakTime,
                totalDuration: totalDuration,
                baseBoost: baseBoost
            )
            
            // Calculate boost at target time
            let boostAtTarget = calculateHydrationBoost(
                minutesSince: minutesSinceAtTarget,
                peakTime: peakTime,
                totalDuration: totalDuration,
                baseBoost: baseBoost
            )
            
            totalDecay += (boostAtTarget - boostAtCurrent)
        }
        
        return totalDecay
    }
    
    /// Calculate hydration boost at a specific time
    private static func calculateHydrationBoost(
        minutesSince: Double,
        peakTime: Double,
        totalDuration: Double,
        baseBoost: Double
    ) -> Double {
        guard minutesSince >= 0 && minutesSince <= totalDuration else {
            return 0.0 // Outside effect window
        }
        
        if minutesSince <= peakTime {
            // Rising phase: linear increase to peak
            let intensity = minutesSince / peakTime
            return baseBoost * intensity
        } else {
            // Decay phase: linear decrease from peak
            let decayPhase = minutesSince - peakTime
            let decayDuration = totalDuration - peakTime
            let decayFactor = 1.0 - (decayPhase / decayDuration)
            return baseBoost * decayFactor
        }
    }
    
    // MARK: - Post-Meal Movement Decay (2-3 hour duration)
    
    /// Calculate post-meal movement decay from current time to target time
    /// Model: Boost lasts 2-3 hours after movement, with peak at 1 hour
    /// - Parameters:
    ///   - from: Current time
    ///   - to: Target time
    ///   - context: Calculation context with data access
    /// - Returns: Decay modifier
    static func calculatePostMealMovementDecay(
        from currentTime: Date,
        to targetTime: Date,
        context: EnergyCalculationContext
    ) -> Double {
        let meals = getMealsForContext(context: context)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        var totalDecay: Double = 0.0
        
        // Post-meal movement effect window: 0-3 hours
        let movementEffectWindow: Double = 3.0
        let windowStart = targetTime.addingTimeInterval(-movementEffectWindow * 3600)
        
        // Filter meals that could affect target time
        let relevantMeals = meals.filter { meal in
            meal.postMealMovement &&
            calendar.isDate(meal.timestamp, inSameDayAs: today) &&
            meal.timestamp <= currentTime &&  // Must have happened before/at current time
            meal.timestamp >= windowStart     // Could still affect target time
        }
        
        for meal in relevantMeals {
            // Assume movement happens 15 minutes after meal
            let movementTime = meal.timestamp.addingTimeInterval(15 * 60)
            
            let hoursSinceAtCurrent = currentTime.timeIntervalSince(movementTime) / 3600.0
            let hoursSinceAtTarget = targetTime.timeIntervalSince(movementTime) / 3600.0
            
            // Calculate boost at current time
            let boostAtCurrent = calculatePostMealMovementBoost(hoursSince: hoursSinceAtCurrent)
            
            // Calculate boost at target time
            let boostAtTarget = calculatePostMealMovementBoost(hoursSince: hoursSinceAtTarget)
            
            totalDecay += (boostAtTarget - boostAtCurrent)
        }
        
        return totalDecay
    }
    
    /// Calculate post-meal movement boost at a specific time
    /// Effect timeline: 0-0.5h: +0.1, 0.5-1.5h: +0.3, 1.5-3h: +0.2, 3h+: 0
    private static func calculatePostMealMovementBoost(hoursSince: Double) -> Double {
        guard hoursSince >= 0 else { return 0.0 }
        
        if hoursSince <= 0.5 {
            // Immediate boost: +0.1
            return 0.1
        } else if hoursSince <= 1.5 {
            // Peak boost: +0.3 (linear transition from 0.5 to 1.5)
            let transition = (hoursSince - 0.5) / 1.0
            return 0.1 + (0.3 - 0.1) * transition
        } else if hoursSince <= 3.0 {
            // Sustained boost: +0.2 (linear decay from 1.5 to 3.0)
            let decay = (hoursSince - 1.5) / 1.5
            return 0.3 - (0.3 - 0.2) * decay
        } else {
            // Beyond 3 hours: no effect
            return 0.0
        }
    }
    
    // MARK: - Data Access Helpers
    
    /// Get coffee logs for context (supports temporary data injection)
    private static func getCoffeeLogsForContext(context: EnergyCalculationContext) -> [CoffeeLog] {
        if let temporaryData = context.temporaryData, let logs = temporaryData.coffeeLogs {
            return logs
        }
        // Use real data from CoffeeManager
        return CoffeeManager.shared.coffeeLogs
    }
    
    /// Get meals for context (supports temporary data injection)
    private static func getMealsForContext(context: EnergyCalculationContext) -> [EnhancedMealEntry] {
        if let temporaryData = context.temporaryData, let meals = temporaryData.meals {
            return meals
        }
        // Use real data from MealTrackingManager
        return MealTrackingManager.shared.todaysMeals
    }
    
    /// Get hydration logs for context (supports temporary data injection)
    private static func getHydrationLogsForContext(context: EnergyCalculationContext) -> [HydrationLog] {
        if let temporaryData = context.temporaryData, let logs = temporaryData.hydrationLogs {
            return logs
        }
        // Use real data from HydrationManager
        let hydrationManager = HydrationManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: context.targetTime)
        return hydrationManager.getHydrationLogs(for: today)
    }
    
    /// Get exercise sessions for context (supports temporary data injection)
    private static func getExerciseSessionsForContext(context: EnergyCalculationContext) -> [ExerciseSession] {
        if let temporaryData = context.temporaryData, let sessions = temporaryData.exerciseSessions {
            return sessions
        }
        // Use real data from ExerciseTrackingManager
        return ExerciseTrackingManager.shared.getAllSessions()
    }
}

