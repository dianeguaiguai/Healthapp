import Foundation
import Combine

// MARK: - Onboarding Baseline Energy Generator
/// Generates baseline energy profile from onboarding health analysis
/// Creates realistic energy scores for past hours based on actual health patterns

class OnboardingBaselineEnergyGenerator: ObservableObject {
    static let shared = OnboardingBaselineEnergyGenerator()
    
    // Progress tracking
    @Published var calculationProgress: Double = 0.0
    @Published var currentStep: String = ""
    @Published var isCalculating: Bool = false
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Generate and store baseline energy scores from onboarding analysis
    /// - Parameter report: The onboarding health report with analysis data
    /// - Parameter onboardingData: Optional onboarding health data (for mitochondrial method)
    /// - Parameter progressCallback: Optional callback for progress updates (progress: Double, step: String)
    func generateBaselineEnergyProfile(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData? = nil,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async {
        // Generate both TCM and mitochondrial profiles if onboardingData is provided
        if let onboardingData = onboardingData {
            await generateBaselineEnergyProfileWithComparison(
                from: report,
                onboardingData: onboardingData,
                progressCallback: progressCallback
            )
        } else {
            // Use TCM method only (existing behavior)
            await generateBaselineEnergyProfileTCM(from: report, onboardingData: onboardingData)
        }
    }
    
    /// Generate baseline using TCM method with universal modifier system
    /// ✅ FIX: Now accepts onboardingData and generates temporary health data
    /// Uses calculateEnergyScoreWithModifiers() with temporary data injection
    private func generateBaselineEnergyProfileTCM(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData? = nil
    ) async -> [HistoricalEnergyScore] {
        AppLogger.info("[BASELINE_ENERGY] 🎯 Generating baseline energy profile using universal TCM-based modifier system", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // Get energy scoring engine
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        // Get data generator for creating temporary health data
        let dataGenerator = OnboardingHealthDataGenerator.shared
        
        // ✅ FIX: Generate temporary health data from onboardingData if available
        // This ensures modifiers (meals, coffee, hydration, exercise) are included in baseline
        let temporaryData: TemporaryHealthData?
        if let onboardingData = onboardingData {
            // Generate all health data for the day (modifiers will filter per hour)
            var meals: [EnhancedMealEntry] = []
            for mealTime in onboardingData.typicalMealTimes {
                let mealHour = calendar.component(.hour, from: mealTime)
                guard let mealDate = calendar.date(bySettingHour: mealHour, minute: 0, second: 0, of: today) else {
                    continue
                }
                
                // Determine meal size based on meal time (breakfast, lunch, dinner)
                let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
                let hoursAfterWake = (mealHour - wakeHour + 24) % 24
                let mealSize: MealSize = {
                    if hoursAfterWake <= 2 {
                        return .medium // Breakfast
                    } else if hoursAfterWake <= 8 {
                        return .large // Lunch
                    } else {
                        return .medium // Dinner
                    }
                }()
                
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
            
            // Generate coffee logs
            var coffeeLogs: [CoffeeLog] = []
            if let firstCoffeeTime = onboardingData.firstCoffeeTime {
                let coffeeHour = calendar.component(.hour, from: firstCoffeeTime)
                if let coffeeDate = calendar.date(bySettingHour: coffeeHour, minute: 0, second: 0, of: today) {
                    coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
                }
            }
            if onboardingData.hasAfternoonCoffee {
                if let coffeeDate = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) {
                    coffeeLogs.append(CoffeeLog(timestamp: coffeeDate))
                }
            }
            
            // Generate hydration logs
            let totalML = onboardingData.hydrationRegular ? 2000 : 1000
            let targetLogs = 8
            let mlPerLog = totalML / targetLogs
            let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
            var hydrationLogs: [HydrationLog] = []
            for i in 0..<targetLogs {
                let logHour = (wakeHour + (i * 2)) % 24
                if let logDate = calendar.date(bySettingHour: logHour, minute: 0, second: 0, of: today) {
                    hydrationLogs.append(HydrationLog(
                        timestamp: logDate,
                        amount: mlPerLog
                    ))
                }
            }
            
            // Generate exercise sessions
            let exerciseSessions = dataGenerator.generateExerciseSessions(date: today, from: report)
            
            temporaryData = TemporaryHealthData(
                meals: meals,
                coffeeLogs: coffeeLogs,
                hydrationLogs: hydrationLogs,
                exerciseSessions: exerciseSessions,
                lightExposure: nil // Light exposure is handled by TCM base
            )
            
            AppLogger.info("[BASELINE_ENERGY] 📊 Generated temporary health data: \(meals.count) meals, \(coffeeLogs.count) coffee, \(hydrationLogs.count) hydration, \(exerciseSessions.count) exercise", category: .energy)
        } else {
            temporaryData = nil
            AppLogger.info("[BASELINE_ENERGY] ⚠️ No onboardingData provided - baseline will use TCM base only (no modifiers)", category: .energy)
        }
        
        var baselineScores: [HistoricalEnergyScore] = []
        
        // ✅ For baseline generation, generate all 24 hours to show full daily pattern
        for hour in 0..<24 {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                continue
            }
            
            // Create context for historical calculation with temporary data
            let context = EnergyCalculationContext.historical(
                at: hourDate,
                temporaryData: temporaryData
            )
            
            // Calculate energy score with modifiers (now includes health data if available!)
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            
            // Create historical score entry
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: result.score,
                timestamp: now
            )
            
            baselineScores.append(historicalScore)
        }
        
        // Store all baseline scores
        for score in baselineScores {
            HistoricalEnergyScoreManager.shared.storeScore(score)
        }
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated \(baselineScores.count) TCM baseline scores using universal modifier system with health data", category: .energy)
        
        // Verify scores were stored
        let storedScores = HistoricalEnergyScoreManager.shared.getScores(for: today)
        AppLogger.info("[BASELINE_ENERGY] 🔍 Verification: \(storedScores.count) scores stored for today (expected: \(baselineScores.count))", category: .energy)
        
        if storedScores.count != baselineScores.count {
            AppLogger.warning("[BASELINE_ENERGY] ⚠️ Score count mismatch - expected \(baselineScores.count), found \(storedScores.count)", category: .energy)
        }
        
        return baselineScores
    }
    
    /// Generate optimal energy profile with all health actions optimized
    /// Uses the new universal TCM-based modifier system with optimal inputs
    func generateOptimalEnergyProfile(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData?
    ) async -> [HistoricalEnergyScore] {
        AppLogger.info("[BASELINE_ENERGY] 🎯 Generating optimal energy profile using universal TCM-based modifier system", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // Get energy scoring engine
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Create optimal temporary health data
        // - Optimal meals: quality 5 (nutrient-dense), at optimal times, with post-meal movement
        // - Optimal coffee: 2h after wake + afternoon
        // - Optimal hydration: regular throughout day (2000ml = 8 glasses)
        // - Optimal exercise: morning timing (30 min moderate)
        // - Optimal light exposure: 25 min morning (handled by TCM base)
        
        let optimalMeals: [EnhancedMealEntry] = [
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5, // Nutrient-dense
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil
            ),
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5, // Nutrient-dense
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil
            ),
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5, // Nutrient-dense
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil
            )
        ]
        
        let optimalCoffeeLogs: [CoffeeLog] = [
            CoffeeLog(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: 0, second: 0, of: today) ?? today,
                duringFocusBlock: false,
                blockId: nil
            ),
            CoffeeLog(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) ?? today,
                duringFocusBlock: false,
                blockId: nil
            )
        ]
        
        // Optimal hydration: 8 glasses (2000ml) distributed throughout day
        let optimalHydrationLogs: [HydrationLog] = (0..<8).map { i in
            HydrationLog(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + i * 2) % 24, minute: 0, second: 0, of: today) ?? today,
                amount: 250, // 1 glass every 2 hours
                duringFocusBlock: false,
                blockId: nil
            )
        }
        
        // Optimal exercise: morning timing (30 min moderate)
        let optimalExerciseSessions: [ExerciseSession] = [
            ExerciseSession(
                id: UUID(),
                startDate: calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today,
                duration: 30 * 60, // 30 minutes
                intensity: .moderate,
                averageHeartRate: nil,
                activityType: "Running",
                source: .manual,
                healthKitWorkoutId: nil
            )
        ]
        
        let optimalTemporaryData = TemporaryHealthData(
            meals: optimalMeals,
            coffeeLogs: optimalCoffeeLogs,
            hydrationLogs: optimalHydrationLogs,
            exerciseSessions: optimalExerciseSessions,
            lightExposure: nil // Light exposure is handled by TCM base
        )
        
        var optimalScores: [HistoricalEnergyScore] = []
        
        // Generate all 24 hours with optimal inputs
        for hour in 0..<24 {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                continue
            }
            
            // Create context for historical calculation with optimal temporary data
            let context = EnergyCalculationContext.historical(
                at: hourDate,
                temporaryData: optimalTemporaryData
            )
            
            // Calculate energy score with modifiers (using optimal inputs)
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            
            // Create historical score entry
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: result.score,
                timestamp: now
            )
            
            optimalScores.append(historicalScore)
        }
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated \(optimalScores.count) optimal energy scores using universal modifier system", category: .energy)
        
        return optimalScores
    }
    
    /// Generate baseline energy profile from available data (fallback when report is unavailable)
    func generateBaselineEnergyProfileFromAvailableData() async {
        AppLogger.info("[BASELINE_ENERGY] 🎯 Generating baseline energy profile from available data (fallback)", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let currentHour = calendar.component(.hour, from: now)
        
        // Get energy scoring engine for base calculations
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        let prefs = UserPreferencesManager.shared
        let wakeHour = calendar.component(.hour, from: prefs.wakeTime)
        let sleepHour = calendar.component(.hour, from: prefs.sleepTime)
        
        // ✅ For baseline generation, generate all 24 hours to show full daily pattern
        // This allows comparison of complete energy profiles (baseline vs optimal)
        var baselineScores: [HistoricalEnergyScore] = []
        
        for hour in 0..<24 {
            // Start with base TCM energy score
            var baselineScore = energyScoringEngine.getTCMEnergyScore(for: hour)
            
            // 1. Apply onboarding preferences (user-reported peaks/slugs)
            if prefs.personalEnergyPeaks.contains(hour) {
                baselineScore += 0.5 // Boost for peak hours
            }
            if prefs.personalEnergySlugs.contains(hour) {
                baselineScore -= 0.5 // Reduce for sluggish hours
            }
            
            // 2. Apply time-of-day energy patterns from onboarding
            let timeOfDayAdjustment = getTimeOfDayAdjustment(
                hour: hour,
                energyPatterns: prefs.performanceProfile.energyPatterns
            )
            baselineScore += timeOfDayAdjustment
            
            // 3. Apply sleep debt penalty (if applicable)
            let healthKit = HealthKitManager.shared
            if healthKit.sleepDebt > 0 {
                let hoursAfterWake = getHoursAfterWake(hour: hour, wakeHour: wakeHour)
                let sleepDebtPenalty = calculateSleepDebtPenalty(
                    sleepDebtHours: healthKit.sleepDebtHours,
                    hoursAfterWake: hoursAfterWake
                )
                baselineScore -= sleepDebtPenalty
            }
            
            // Clamp to valid range (0-6)
            baselineScore = max(0.5, min(6.0, baselineScore))
            
            // Create historical score entry
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: baselineScore,
                timestamp: now
            )
            
            baselineScores.append(historicalScore)
        }
        
        // Store all baseline scores
        for score in baselineScores {
            HistoricalEnergyScoreManager.shared.storeScore(score)
        }
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated and stored \(baselineScores.count) baseline energy scores (fallback)", category: .energy)
        
        // Verify scores were stored
        let storedScores = HistoricalEnergyScoreManager.shared.getScores(for: today)
        AppLogger.info("[BASELINE_ENERGY] 🔍 Verification: \(storedScores.count) scores stored for today (expected: \(baselineScores.count))", category: .energy)
    }
    
    // MARK: - Private Helper Methods
    
    /// Get time-of-day adjustment based on onboarding energy patterns
    private func getTimeOfDayAdjustment(hour: Int, energyPatterns: EnergyPatterns) -> Double {
        let timeOfDay: Int
        
        switch hour {
        case 6...11:
            timeOfDay = energyPatterns.morningEnergy
        case 12...17:
            timeOfDay = energyPatterns.afternoonEnergy
        case 18...23, 0...5:
            timeOfDay = energyPatterns.eveningEnergy
        default:
            return 0.0
        }
        
        // Convert energy level (1-5 scale) to adjustment (-0.3 to +0.3)
        return (Double(timeOfDay) - 3.0) * 0.15
    }
    
    /// Get sleep analysis adjustment
    private func getSleepAdjustment(
        hour: Int,
        wakeHour: Int,
        sleepHour: Int,
        sleepAnalysis: SleepAnalysis
    ) -> Double {
        var adjustment: Double = 0.0
        
        // Hours after wake
        let hoursAfterWake = getHoursAfterWake(hour: hour, wakeHour: wakeHour)
        
        // If sleep quality is poor or needs improvement, reduce energy
        if sleepAnalysis.quality == "needs improvement" {
            // Progressive penalty throughout the day
            if hoursAfterWake >= 8 {
                adjustment -= 0.3 // Afternoon dip
            } else if hoursAfterWake >= 4 {
                adjustment -= 0.15 // Mid-morning
            }
        } else if sleepAnalysis.quality == "moderate" {
            // Mild penalty in afternoon
            if hoursAfterWake >= 8 {
                adjustment -= 0.15
            }
        }
        
        // If sleep duration is low, apply penalty
        if sleepAnalysis.averageHours < 7.0 {
            // More severe penalty for insufficient sleep
            if hoursAfterWake >= 6 {
                adjustment -= 0.2
            }
        }
        
        // If consistency is low, energy is more variable
        if sleepAnalysis.consistency < 0.5 {
            // Add slight randomness/variability (small negative adjustment)
            adjustment -= 0.1
        }
        
        return adjustment
    }
    
    /// Get light exposure adjustment
    private func getLightExposureAdjustment(
        hour: Int,
        wakeHour: Int,
        lightAnalysis: LightExposureAnalysis
    ) -> Double {
        var adjustment: Double = 0.0
        
        let hoursAfterWake = getHoursAfterWake(hour: hour, wakeHour: wakeHour)
        
        // Morning light exposure affects morning energy (0-4 hours after wake)
        if hoursAfterWake >= 0 && hoursAfterWake <= 4 {
            if lightAnalysis.quality == "excellent" && lightAnalysis.averageMorningMinutes >= 20 {
                // Strong morning light boost
                adjustment += 0.3
            } else if lightAnalysis.quality == "good" && lightAnalysis.averageMorningMinutes >= 10 {
                // Moderate morning light boost
                adjustment += 0.15
            } else if lightAnalysis.quality == "insufficient" || lightAnalysis.averageMorningMinutes < 5 {
                // Poor morning light - reduce morning energy
                adjustment -= 0.2
            }
        }
        
        return adjustment
    }
    
    /// Get post-meal activity adjustment
    private func getPostMealAdjustment(
        hour: Int,
        wakeHour: Int,
        postMealAnalysis: PostMealActivityAnalysis
    ) -> Double {
        var adjustment: Double = 0.0
        
        let hoursAfterWake = getHoursAfterWake(hour: hour, wakeHour: wakeHour)
        
        // Typical meal times: breakfast (1-2h after wake), lunch (5-6h), dinner (10-12h)
        let isBreakfastWindow = hoursAfterWake >= 1 && hoursAfterWake <= 3
        let isLunchWindow = hoursAfterWake >= 5 && hoursAfterWake <= 7
        let isDinnerWindow = hoursAfterWake >= 10 && hoursAfterWake <= 13
        
        if isBreakfastWindow || isLunchWindow || isDinnerWindow {
            // Post-meal dip typically occurs 1-2 hours after meal
            let hoursAfterMeal: Int
            if isBreakfastWindow {
                hoursAfterMeal = hoursAfterWake - 1
            } else if isLunchWindow {
                hoursAfterMeal = hoursAfterWake - 5
            } else {
                hoursAfterMeal = hoursAfterWake - 10
            }
            
            // Post-meal dip (1-2 hours after meal)
            if hoursAfterMeal >= 1 && hoursAfterMeal <= 2 {
                if postMealAnalysis.dominantBehavior == .sedentary {
                    // Strong post-meal dip for sedentary behavior
                    adjustment -= 0.4
                } else if postMealAnalysis.dominantBehavior == .neutral {
                    // Moderate dip
                    adjustment -= 0.2
                } else {
                    // Active post-meal - less dip or even boost
                    adjustment += 0.1
                }
            }
        }
        
        return adjustment
    }
    
    /// Get exercise pattern adjustment
    private func getExerciseAdjustment(
        hour: Int,
        exerciseAnalysis: ExerciseAnalysis
    ) -> Double {
        var adjustment: Double = 0.0
        
        // Exercise frequency affects overall energy baseline
        if exerciseAnalysis.weeklyFrequency >= 4 {
            // High exercise frequency - overall energy boost
            adjustment += 0.2
        } else if exerciseAnalysis.weeklyFrequency >= 2 {
            // Moderate exercise - slight boost
            adjustment += 0.1
        } else if exerciseAnalysis.weeklyFrequency == 0 {
            // No exercise - slight reduction
            adjustment -= 0.1
        }
        
        return adjustment
    }
    
    /// Calculate sleep debt penalty (similar to EnergyScoringEngine)
    private func calculateSleepDebtPenalty(sleepDebtHours: Double, hoursAfterWake: Int) -> Double {
        // Progressive penalty: minimal in morning, peak in afternoon
        let penaltyMultiplier: Double
        if hoursAfterWake < 4 {
            penaltyMultiplier = 0.2 // Morning (cortisol masking)
        } else if hoursAfterWake < 8 {
            penaltyMultiplier = 0.6 // Mid-day
        } else if hoursAfterWake < 12 {
            penaltyMultiplier = 1.0 // Afternoon peak
        } else {
            penaltyMultiplier = 0.8 // Evening
        }
        
        return sleepDebtHours * 0.625 * penaltyMultiplier // AppConstants.SleepDebt.energyPenaltyPerHour
    }
    
    /// Calculate hours after wake
    private func getHoursAfterWake(hour: Int, wakeHour: Int) -> Int {
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 {
            hoursAfterWake += 24
        }
        return hoursAfterWake
    }
    
    // MARK: - Mitochondrial Method
    
    /// Generate baseline using mitochondrial method with progress tracking
    private func generateBaselineEnergyProfileMitochondrial(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async -> [HistoricalEnergyScore] {
        AppLogger.info("[BASELINE_ENERGY] 🎯 Generating baseline using mitochondrial method", category: .energy)
        
        await MainActor.run {
            isCalculating = true
            calculationProgress = 0.0
            currentStep = "Initializing..."
        }
        progressCallback?(0.0, "Initializing...")
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let currentHour = calendar.component(.hour, from: now)
        
        let dataGenerator = OnboardingHealthDataGenerator.shared
        let engine = MitochondrialEnergyEngine()
        var baselineScores: [HistoricalEnergyScore] = []
        
        // Generate light exposure for the day
        await MainActor.run {
            currentStep = "Preparing data..."
        }
        progressCallback?(0.05, "Preparing data...")
        
        let lightExposure = dataGenerator.generateLightExposure(date: today, from: report)
        let sleepDebt = dataGenerator.calculateSleepDebt(from: report)
        let exerciseSessions = dataGenerator.generateExerciseSessions(date: today, from: report)
        
        // ✅ For baseline generation, generate all 24 hours to show full daily pattern
        // This allows comparison of complete energy profiles (baseline vs optimal)
        let hoursToProcess = Array(0..<24)
        let totalHours = Double(hoursToProcess.count)
        
        if totalHours == 0 {
            await MainActor.run {
                isCalculating = false
                currentStep = "Complete!"
            }
            return []
        }
        
        // Process in batches to keep UI responsive
        let batchSize = 3 // Process 3 hours at a time
        var processedCount = 0
        
        for batchStart in stride(from: 0, to: hoursToProcess.count, by: batchSize) {
            let batchEnd = min(batchStart + batchSize, hoursToProcess.count)
            let batch = hoursToProcess[batchStart..<batchEnd]
            
            // Process batch
            for hour in batch {
                guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                    continue
                }
                
                let stepText = "Calculating hour \(hour):00..."
                await MainActor.run {
                    currentStep = stepText
                }
                progressCallback?(0.1 + (Double(processedCount) / totalHours * 0.8), stepText)
                
                // Generate health data up to this hour
                let meals = dataGenerator.generateMealsUpToHour(hour, date: today, from: onboardingData)
                let coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(hour, date: today, from: onboardingData)
                let hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(hour, date: today, from: onboardingData)
                
                // Calculate with mitochondrial engine
                do {
                    let result = try await engine.calculateEnergyScoreForSimulatedTime(
                        simulatedTime: hourDate,
                        meals: meals,
                        coffeeLogs: coffeeLogs,
                        hydrationLogs: hydrationLogs,
                        exerciseSessions: exerciseSessions,
                        sleepDebt: sleepDebt,
                        lightExposure: lightExposure
                    )
                    
                    let historicalScore = HistoricalEnergyScore(
                        date: today,
                        hour: hour,
                        energyScore: result.totalScore,
                        timestamp: now
                    )
                    baselineScores.append(historicalScore)
                } catch {
                    AppLogger.error("[BASELINE_ENERGY] Failed to calculate mitochondrial score for hour \(hour): \(error)", category: .energy)
                    // Fallback to TCM for this hour
                    let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                        energyProfileManager: EnergyDataManager.shared,
                        healthKitManager: HealthKitManager.shared
                    )
                    let tcmScore = energyScoringEngine.getTCMEnergyScore(for: hour)
                    baselineScores.append(HistoricalEnergyScore(
                        date: today,
                        hour: hour,
                        energyScore: tcmScore,
                        timestamp: now
                    ))
                }
                
                processedCount += 1
                let progress = 0.1 + (Double(processedCount) / totalHours * 0.8)
                
                await MainActor.run {
                    calculationProgress = progress
                }
                progressCallback?(progress, "Calculated \(processedCount) of \(Int(totalHours)) hours")
                
                // Small delay to allow UI updates
                try? await Task.sleep(nanoseconds: 50_000_000) // 50ms
            }
        }
        
        await MainActor.run {
            isCalculating = false
            currentStep = "Complete!"
            calculationProgress = 1.0
        }
        progressCallback?(1.0, "Complete!")
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated \(baselineScores.count) mitochondrial baseline scores", category: .energy)
        return baselineScores
    }
    
    // MARK: - Comparison Method
    
    /// Generate both TCM and mitochondrial profiles and compare them with progress tracking
    private func generateBaselineEnergyProfileWithComparison(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async {
        AppLogger.info("[BASELINE_ENERGY] 🔬 Generating baseline profiles with comparison (TCM vs Mitochondrial)", category: .energy)
        
        // Generate TCM profile (fast)
        await MainActor.run {
            currentStep = "Generating TCM baseline..."
            calculationProgress = 0.0
        }
        progressCallback?(0.0, "Generating TCM baseline...")
        
        let tcmScores = await generateBaselineEnergyProfileTCM(from: report, onboardingData: onboardingData)
        
        await MainActor.run {
            calculationProgress = 0.3
            currentStep = "Generating mitochondrial baseline..."
        }
        progressCallback?(0.3, "Generating mitochondrial baseline...")
        
        // Generate mitochondrial profile (slower, with progress)
        let mitochondrialScores = await generateBaselineEnergyProfileMitochondrial(
            from: report,
            onboardingData: onboardingData,
            progressCallback: { progress, step in
                // Map mitochondrial progress to 0.3-0.9 range (TCM already took 0.3)
                let mappedProgress = 0.3 + (progress * 0.6)
                Task { @MainActor in
                    OnboardingBaselineEnergyGenerator.shared.calculationProgress = mappedProgress
                    OnboardingBaselineEnergyGenerator.shared.currentStep = step
                }
                progressCallback?(mappedProgress, step)
            }
        )
        
        await MainActor.run {
            currentStep = "Comparing profiles..."
            calculationProgress = 0.9
        }
        progressCallback?(0.9, "Comparing profiles...")
        
        // Compare and log
        compareProfiles(tcm: tcmScores, mitochondrial: mitochondrialScores)
        
        // Export for Python chart
        exportComparisonData(tcm: tcmScores, mitochondrial: mitochondrialScores)
        
        await MainActor.run {
            currentStep = "Storing results..."
            calculationProgress = 0.95
        }
        progressCallback?(0.95, "Storing results...")
        
        // Store mitochondrial as primary (user can review comparison and decide)
        for score in mitochondrialScores {
            HistoricalEnergyScoreManager.shared.storeScore(score)
        }
        
        await MainActor.run {
            calculationProgress = 1.0
            currentStep = "Complete!"
        }
        progressCallback?(1.0, "Complete!")
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Comparison complete - stored mitochondrial profile", category: .energy)
    }
    
    /// Compare TCM and mitochondrial profiles
    private func compareProfiles(
        tcm: [HistoricalEnergyScore],
        mitochondrial: [HistoricalEnergyScore]
    ) {
        var maxDifference: Double = 0.0
        var totalDifference: Double = 0.0
        var differencesByHour: [Int: (tcm: Double, mitochondrial: Double, diff: Double)] = [:]
        
        // Create hour-indexed maps
        let tcmByHour = Dictionary(uniqueKeysWithValues: tcm.map { ($0.hour, $0.energyScore) })
        let mitochondrialByHour = Dictionary(uniqueKeysWithValues: mitochondrial.map { ($0.hour, $0.energyScore) })
        
        for hour in 0..<24 {
            guard let tcmScore = tcmByHour[hour],
                  let mitoScore = mitochondrialByHour[hour] else {
                continue
            }
            
            let diff = abs(tcmScore - mitoScore)
            differencesByHour[hour] = (tcm: tcmScore, mitochondrial: mitoScore, diff: diff)
            maxDifference = max(maxDifference, diff)
            totalDifference += diff
        }
        
        let avgDifference = totalDifference / Double(differencesByHour.count)
        let largeDifferences = differencesByHour.filter { $0.value.diff > 0.5 }
        
        // Log summary
        AppLogger.info("""
            [BASELINE_COMPARISON] TCM vs Mitochondrial:
            - Max difference: \(String(format: "%.2f", maxDifference)) points
            - Average difference: \(String(format: "%.2f", avgDifference)) points
            - Hours with >0.5 difference: \(largeDifferences.count)
            - Hours with >0.3 difference: \(differencesByHour.filter { $0.value.diff > 0.3 }.count)
            """, category: .energy)
        
        // Warn if differences are too large
        if maxDifference > 1.0 {
            AppLogger.warning("⚠️ Large difference detected - methods may need alignment", category: .energy)
        } else if maxDifference < 0.5 && avgDifference < 0.3 {
            AppLogger.success("✅ Methods are well-aligned", category: .energy)
        }
        
        // Log hour-by-hour differences
        for (hour, values) in differencesByHour.sorted(by: { $0.key < $1.key }) {
            if values.diff > 0.3 {
                AppLogger.debug("Hour \(hour): TCM=\(String(format: "%.2f", values.tcm)), Mito=\(String(format: "%.2f", values.mitochondrial)), Diff=\(String(format: "%.2f", values.diff))", category: .energy)
            }
        }
    }
    
    /// Export comparison data to JSON for Python chart generation
    private func exportComparisonData(
        tcm: [HistoricalEnergyScore],
        mitochondrial: [HistoricalEnergyScore]
    ) {
        let comparisonData: [String: Any] = [
            "timestamp": Date().timeIntervalSince1970,
            "tcm": tcm.map { ["hour": $0.hour, "score": $0.energyScore] },
            "mitochondrial": mitochondrial.map { ["hour": $0.hour, "score": $0.energyScore] }
        ]
        
        // Save to Documents directory
        if let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let fileURL = documentsPath.appendingPathComponent("energy_profile_comparison.json")
            if let jsonData = try? JSONSerialization.data(withJSONObject: comparisonData, options: .prettyPrinted) {
                try? jsonData.write(to: fileURL)
                AppLogger.info("📊 Comparison data exported to: \(fileURL.path)", category: .energy)
            }
        }
    }
}

