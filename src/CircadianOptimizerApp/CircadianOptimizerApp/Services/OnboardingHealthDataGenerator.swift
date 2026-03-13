import Foundation

// MARK: - Onboarding Health Data Generator
/// Generates health data structures from onboarding patterns for baseline energy calculation

class OnboardingHealthDataGenerator {
    static let shared = OnboardingHealthDataGenerator()
    
    private init() {}
    
    // MARK: - Generate Health Data for Hour
    
    /// Generate meals up to a specific hour based on onboarding patterns
    /// ✅ UPDATED: Uses separate meal times for better post-meal movement analysis
    func generateMealsUpToHour(
        _ hour: Int,
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [EnhancedMealEntry] {
        let calendar = Calendar.current
        var meals: [EnhancedMealEntry] = []
        
        // ✅ UPDATED: Use separate meal times instead of array
        let mealTimes: [(String, Date)] = [
            ("breakfast", onboardingData.breakfastTime),
            ("lunch", onboardingData.lunchTime),
            ("dinner", onboardingData.dinnerTime)
        ]
        
        for (mealType, mealTime) in mealTimes {
            let mealHour = calendar.component(.hour, from: mealTime)
            
            // Only include meals that occurred before or at this hour
            if mealHour <= hour {
                guard let mealDate = calendar.date(bySettingHour: mealHour, minute: 0, second: 0, of: date) else {
                    continue
                }
                
                // Determine meal size based on meal type
                let mealSize: MealSize = {
                    switch mealType {
                    case "breakfast": return .medium
                    case "lunch": return .large
                    case "dinner": return .medium
                    default: return .medium
                    }
                }()
                
                // Create meal entry — pass 3-input model fields from onboarding
                let meal = EnhancedMealEntry(
                    id: UUID(),
                    timestamp: mealDate,
                    mealQuality: onboardingData.mealQuality,
                    estimatedSize: mealSize,
                    postMealMovement: onboardingData.postMealMovement,
                    movementMinutes: onboardingData.postMealMovement ? 10 : 0,
                    qualityInputMethod: .defaultAssumption,
                    photoURL: nil,
                    macroFocus: onboardingData.mealMacroFocus,
                    isProcessed: onboardingData.mealIsProcessed
                )
                meals.append(meal)
            }
        }
        
        return meals
    }
    
    /// Generate coffee logs up to a specific hour
    /// ✅ UPDATED: Uses numberOfCups and firstCoffeeTime/lastCoffeeTime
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
        
        let firstCoffeeHour = calendar.component(.hour, from: firstCoffeeTime)
        
        // First coffee
        if firstCoffeeHour <= hour {
            guard let coffeeDate = calendar.date(bySettingHour: firstCoffeeHour, minute: 0, second: 0, of: date) else {
                return []
            }
            coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
        }
        
        // ✅ FIXED: Generate exactly numberOfCups total (not numberOfCups + extras)
        if onboardingData.numberOfCups > 1, let lastCoffeeTime = onboardingData.lastCoffeeTime {
            let lastCoffeeHour = calendar.component(.hour, from: lastCoffeeTime)

            // If we have multiple cups, distribute them between first and last
            if lastCoffeeHour > firstCoffeeHour && onboardingData.numberOfCups > 2 {
                let hoursBetween = lastCoffeeHour - firstCoffeeHour
                let middleCups = onboardingData.numberOfCups - 2 // Exclude first and last

                // Distribute middle cups evenly between first and last
                for i in 1...middleCups {
                    let spacing = Double(hoursBetween) / Double(middleCups + 1)
                    let coffeeHour = firstCoffeeHour + Int(spacing * Double(i))

                    if coffeeHour <= hour && coffeeHour > firstCoffeeHour && coffeeHour < lastCoffeeHour {
                        guard let coffeeDate = calendar.date(bySettingHour: coffeeHour, minute: 0, second: 0, of: date) else {
                            continue
                        }
                        coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
                    }
                }
            }

            // Add last coffee only if it's different from first and within the hour range
            if lastCoffeeHour <= hour && lastCoffeeHour != firstCoffeeHour {
                guard let coffeeDate = calendar.date(bySettingHour: lastCoffeeHour, minute: 0, second: 0, of: date) else {
                    return coffeeLogs
                }
                coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
            }
        }

        // ✅ VALIDATION: Ensure we don't exceed numberOfCups
        if coffeeLogs.count > onboardingData.numberOfCups {
            AppLogger.warning("🐛 [COFFEE_DEBUG] Generated \(coffeeLogs.count) coffees but user specified \(onboardingData.numberOfCups) - truncating", category: .energy)
            coffeeLogs = Array(coffeeLogs.prefix(onboardingData.numberOfCups))
        }
        
        return coffeeLogs
    }
    
    /// Generate hydration logs up to a specific hour
    /// ✅ UPDATED: Uses hasGoodHydrationHabits instead of hydrationRegular
    func generateHydrationLogsUpToHour(
        _ hour: Int,
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [HydrationLog] {
        let calendar = Calendar.current
        // ✅ UPDATED: Use hasGoodHydrationHabits to determine total intake:
        // - Good hydration habits: 8 glasses = 2000ml per day
        // - Poor hydration habits: 4 glasses = 1000ml per day
        let totalML = onboardingData.hasGoodHydrationHabits ? 2000 : 1000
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
    
    /// Generate exercise sessions based on user's actual patterns and consistency analysis
    func generateExerciseSessions(
        date: Date,
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData? = nil
    ) -> [ExerciseSession] {
        // ✅ Use manual exercise frequency from onboarding if available, else use report analysis
        let weeklyFrequency = onboardingData?.weeklyExerciseFrequency ?? report.exerciseAnalysis.weeklyFrequency

        // ✅ SMART PATTERN ANALYSIS: Apply consistency thresholds
        guard weeklyFrequency >= 2 else {
            AppLogger.info("🐛 [EXERCISE_DEBUG] Exercise frequency \(weeklyFrequency)x/week below 2x/week threshold - no baseline sessions generated", category: .energy)
            return []
        }

        // ✅ FUTURE ENHANCEMENT: Analyze actual HealthKit patterns
        // For now, create consistent patterns based on frequency
        let exercisePatterns = generateConsistentExercisePatterns(
            weeklyFrequency: weeklyFrequency,
            date: date
        )

        AppLogger.info("🐛 [EXERCISE_DEBUG] Generated \(exercisePatterns.count) exercise sessions based on \(weeklyFrequency)x/week frequency", category: .energy)
        for (index, session) in exercisePatterns.enumerated() {
            let hour = Calendar.current.component(.hour, from: session.startDate)
            let durationMin = Int(session.duration / 60)
            AppLogger.info("🐛 [EXERCISE_DEBUG]   - Session \(index+1): \(hour):00, \(durationMin)min, \(session.intensity), \(session.activityType ?? "Exercise")", category: .energy)
        }

        return exercisePatterns
    }

    /// Generate consistent exercise patterns based on frequency analysis
    private func generateConsistentExercisePatterns(
        weeklyFrequency: Int,
        date: Date
    ) -> [ExerciseSession] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var sessions: [ExerciseSession] = []

        // Determine if this day should have exercise based on weekly frequency
        let dayOfWeek = calendar.component(.weekday, from: date)
        let shouldHaveExercise = shouldExerciseOnDay(dayOfWeek: dayOfWeek, weeklyFrequency: weeklyFrequency)

        guard shouldHaveExercise else {
            return []
        }

        // Generate session based on user's likely pattern
        let exerciseTime = determineOptimalExerciseTime(
            weeklyFrequency: weeklyFrequency,
            wakeHour: wakeHour,
            dayOfWeek: dayOfWeek
        )

        let duration = determineTypicalDuration(weeklyFrequency: weeklyFrequency)
        let intensity = determineTypicalIntensity(weeklyFrequency: weeklyFrequency)
        let activityType = determineTypicalActivity(weeklyFrequency: weeklyFrequency)

        guard let exerciseDate = calendar.date(bySettingHour: exerciseTime, minute: 0, second: 0, of: date) else {
            return []
        }

        sessions.append(ExerciseSession(
            startDate: exerciseDate,
            duration: duration,
            intensity: intensity,
            source: .manual
        ))

        return sessions
    }

    /// Determine if exercise should occur on this day based on weekly pattern
    private func shouldExerciseOnDay(dayOfWeek: Int, weeklyFrequency: Int) -> Bool {
        // Distribute exercise days evenly across the week
        switch weeklyFrequency {
        case 2: return [2, 5].contains(dayOfWeek) // Mon, Thu
        case 3: return [2, 4, 6].contains(dayOfWeek) // Mon, Wed, Fri
        case 4: return [2, 3, 5, 6].contains(dayOfWeek) // Mon, Tue, Thu, Fri
        case 5: return [2, 3, 4, 5, 6].contains(dayOfWeek) // Mon-Fri
        case 6: return dayOfWeek != 1 // All except Sunday
        case 7: return true // Every day
        default: return false
        }
    }

    /// Determine optimal exercise time based on frequency (more frequent = earlier)
    private func determineOptimalExerciseTime(weeklyFrequency: Int, wakeHour: Int, dayOfWeek: Int) -> Int {
        // More frequent exercisers tend to have morning routines
        let hoursAfterWake = weeklyFrequency >= 5 ? 1 : // Very frequent: 1 hour after wake
                           weeklyFrequency >= 3 ? 2 : // Moderate: 2 hours after wake
                           3 // Less frequent: 3 hours after wake

        return (wakeHour + hoursAfterWake) % 24
    }

    /// Determine typical duration based on frequency
    private func determineTypicalDuration(weeklyFrequency: Int) -> TimeInterval {
        // More frequent = shorter sessions, less frequent = longer sessions
        switch weeklyFrequency {
        case 5...7: return 30 * 60 // 30 minutes for daily exercisers
        case 3...4: return 45 * 60 // 45 minutes for regular exercisers
        default: return 60 * 60 // 60 minutes for occasional exercisers
        }
    }

    /// Determine typical intensity based on frequency
    private func determineTypicalIntensity(weeklyFrequency: Int) -> ExerciseIntensity {
        // More frequent = moderate intensity to avoid burnout
        return weeklyFrequency >= 5 ? .moderate : .moderate
    }

    /// Determine typical activity based on frequency
    private func determineTypicalActivity(weeklyFrequency: Int) -> String {
        // More frequent exercisers often do varied activities
        switch weeklyFrequency {
        case 5...7: return "Mixed Training"
        case 3...4: return "Strength Training"
        default: return "Cardio"
        }
    }
    
    /// Generate optimal focus blocks for dopamine enhancement
    func generateOptimalFocusBlocks(
        date: Date,
        from onboardingData: OnboardingHealthData
    ) -> [FocusBlock] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var focusBlocks: [FocusBlock] = []

        // ✅ FOCUS BLOCK STRATEGY: Generate 2-3 focus blocks during high-energy periods
        // Focus blocks consume energy but provide dopamine boost for sustained attention

        // Morning focus block (2-3 hours after wake, when cortisol is naturally high)
        let morningFocusHour = (wakeHour + 2) % 24
        if let morningStart = calendar.date(bySettingHour: morningFocusHour, minute: 0, second: 0, of: date) {
            let morningDuration: TimeInterval = 90 * 60 // 90 minutes
            let tcmPhase = SmartRecommendationEngine.getTCMPhaseForHour(morningFocusHour)
            focusBlocks.append(FocusBlock(
                title: "Deep Work",
                startTime: morningStart,
                duration: morningDuration,
                tcmPhase: tcmPhase,
                type: .deepWork
            ))
        }

        // Afternoon focus block (if sufficient exercise/energy habits)
        if onboardingData.weeklyExerciseFrequency >= 3 {
            let afternoonFocusHour = (wakeHour + 8) % 24
            if let afternoonStart = calendar.date(bySettingHour: afternoonFocusHour, minute: 30, second: 0, of: date) {
                let afternoonDuration: TimeInterval = 60 * 60 // 60 minutes
                let tcmPhase = SmartRecommendationEngine.getTCMPhaseForHour(afternoonFocusHour)
                focusBlocks.append(FocusBlock(
                    title: "Creative Work",
                    startTime: afternoonStart,
                    duration: afternoonDuration,
                    tcmPhase: tcmPhase,
                    type: .creative
                ))
            }
        }

        AppLogger.info("🐛 [FOCUS_DEBUG] Generated \(focusBlocks.count) focus blocks for baseline", category: .energy)
        for (index, block) in focusBlocks.enumerated() {
            let startHour = calendar.component(.hour, from: block.startTime)
            let endHour = calendar.component(.hour, from: block.endTime)
            let duration = Int(block.duration / 60)
            AppLogger.info("🐛 [FOCUS_DEBUG]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
        }

        return focusBlocks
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

