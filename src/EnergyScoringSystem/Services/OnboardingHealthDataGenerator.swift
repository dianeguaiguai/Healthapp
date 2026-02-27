import Foundation

// MARK: - Onboarding Health Data Generator
/// Generates health data structures from onboarding patterns for baseline energy calculation

class OnboardingHealthDataGenerator {
    static let shared = OnboardingHealthDataGenerator()
    
    private init() {}
    
    // MARK: - Generate Health Data for Hour
    
    /// Generate meals up to a specific hour based on onboarding patterns
    func generateMealsUpToHour(
        _ hour: Int,
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [EnhancedMealEntry] {
        let calendar = Calendar.current
        var meals: [EnhancedMealEntry] = []
        
        // Generate meals based on typical meal times
        for mealTime in onboardingData.typicalMealTimes {
            let mealHour = calendar.component(.hour, from: mealTime)
            
            // Only include meals that occurred before or at this hour
            if mealHour <= hour {
                guard let mealDate = calendar.date(bySettingHour: mealHour, minute: 0, second: 0, of: date) else {
                    continue
                }
                
                // Determine meal size based on meal time (breakfast, lunch, dinner)
                let mealSize: MealSize = {
                    let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
                    let hoursAfterWake = (mealHour - wakeHour + 24) % 24
                    
                    if hoursAfterWake <= 2 {
                        return .medium // Breakfast
                    } else if hoursAfterWake <= 8 {
                        return .large // Lunch
                    } else {
                        return .medium // Dinner
                    }
                }()
                
                // Create meal entry
                let meal = EnhancedMealEntry(
                    id: UUID(),
                    timestamp: mealDate,
                    mealQuality: onboardingData.mealQuality,
                    estimatedSize: mealSize,
                    postMealMovement: onboardingData.postMealMovement,
                    movementMinutes: onboardingData.postMealMovement ? 10 : 0,
                    qualityInputMethod: .defaultAssumption,
                    photoURL: nil
                )
                meals.append(meal)
            }
        }
        
        return meals
    }
    
    /// Generate coffee logs up to a specific hour
    func generateCoffeeLogsUpToHour(
        _ hour: Int,
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [CoffeeLog] {
        guard let firstCoffeeTime = onboardingData.firstCoffeeTime else {
            return []
        }
        
        let calendar = Calendar.current
        var coffeeLogs: [CoffeeLog] = []
        
        let coffeeHour = calendar.component(.hour, from: firstCoffeeTime)
        
        // First coffee
        if coffeeHour <= hour {
            guard let coffeeDate = calendar.date(bySettingHour: coffeeHour, minute: 0, second: 0, of: date) else {
                return []
            }
            coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
        }
        
        // Afternoon coffee (if applicable)
        if onboardingData.hasAfternoonCoffee {
            let afternoonCoffeeHour = 14 // 2 PM
            if afternoonCoffeeHour <= hour {
                guard let coffeeDate = calendar.date(bySettingHour: afternoonCoffeeHour, minute: 0, second: 0, of: date) else {
                    return coffeeLogs
                }
                coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
            }
        }
        
        return coffeeLogs
    }
    
    /// Generate hydration logs up to a specific hour
    func generateHydrationLogsUpToHour(
        _ hour: Int,
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [HydrationLog] {
        let calendar = Calendar.current
        // Use hydrationRegular to determine total intake:
        // - Regular hydration: 8 glasses = 2000ml per day
        // - Issues with hydration: 4 glasses = 1000ml per day
        let totalML = onboardingData.hydrationRegular ? 2000 : 1000
        let targetLogs = 8 // Distribute water intake across 8 times per day
        let mlPerLog = totalML / targetLogs
        
        var hydrationLogs: [HydrationLog] = []
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        // Distribute hydration throughout wake hours
        for i in 0..<targetLogs {
            let logHour = (wakeHour + (i * 2)) % 24 // Every 2 hours after wake
            
            if logHour <= hour {
                guard let logDate = calendar.date(bySettingHour: logHour, minute: 0, second: 0, of: date) else {
                    continue
                }
                hydrationLogs.append(HydrationLog(
                    timestamp: logDate,
                    amount: mlPerLog
                ))
            }
        }
        
        return hydrationLogs
    }
    
    /// Generate exercise sessions for the day (if any)
    func generateExerciseSessions(
        date: Date,
        from report: OnboardingHealthReport
    ) -> [ExerciseSession] {
        // For baseline, we'll use the exercise pattern from the report
        // If user exercises regularly, add a session in the optimal window (morning or afternoon)
        guard report.exerciseAnalysis.weeklyFrequency > 0 else {
            return []
        }
        
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        // Optimal exercise time: 2-4 hours after wake (morning) or 6-8 hours after wake (afternoon)
        let exerciseHour = wakeHour + 3 // 3 hours after wake (morning)
        guard let exerciseDate = calendar.date(bySettingHour: exerciseHour, minute: 0, second: 0, of: date) else {
            return []
        }
        
        // Create a moderate intensity exercise session (30 minutes)
        return [ExerciseSession(
            startDate: exerciseDate,
            duration: 30 * 60, // 30 minutes
            intensity: .moderate,
            source: .manual
        )]
    }
    
    /// Calculate sleep debt for a specific hour based on onboarding analysis
    func calculateSleepDebt(
        from report: OnboardingHealthReport
    ) -> TimeInterval {
        let targetSleep: TimeInterval = 8 * 3600 // 8 hours in seconds
        let averageSleep = report.sleepAnalysis.averageHours * 3600
        let sleepDebt = max(0, targetSleep - averageSleep)
        return sleepDebt
    }
    
    /// Generate light exposure for the day
    func generateLightExposure(
        date: Date,
        from report: OnboardingHealthReport
    ) -> LightExposure {
        let averageMinutes = report.lightExposureAnalysis.averageMorningMinutes
        
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let morningLightTimestamp = calendar.date(bySettingHour: wakeHour, minute: 30, second: 0, of: date) ?? date
        
        return LightExposure(
            morningLightMinutes: Int(averageMinutes),
            morningLightIntensity: .natural,
            morningLightTimestamp: morningLightTimestamp,
            eveningLightCutoff: nil,
            eveningScreenTime: 60, // Default assumption
            naturalLightHours: averageMinutes / 60.0,
            artificialBrightLightMinutes: 0,
            dataSource: .inferred,
            confidence: 0.7, // Medium confidence for baseline
            calculatedAt: Date()
        )
    }
}

