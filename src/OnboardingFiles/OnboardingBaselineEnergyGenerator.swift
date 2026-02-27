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
            // ✅ UPDATED: Use data generator which now handles new structure
            // Generate meals using separate meal times
            let meals = dataGenerator.generateMealsUpToHour(23, date: today, from: onboardingData)

            // Generate coffee logs using numberOfCups and first/last times
            let coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: onboardingData)

            // Generate hydration logs using hasGoodHydrationHabits
            let hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: onboardingData)

            // Generate exercise sessions
            let exerciseSessions = dataGenerator.generateExerciseSessions(date: today, from: report)

            // Generate focus blocks for dopamine enhancement (optional optimization)
            let focusBlocks = dataGenerator.generateOptimalFocusBlocks(date: today, from: onboardingData)

            temporaryData = TemporaryHealthData(
                meals: meals,
                coffeeLogs: coffeeLogs,
                hydrationLogs: hydrationLogs,
                exerciseSessions: exerciseSessions,
                lightExposure: nil, // Light exposure is handled by TCM base
                focusBlocks: focusBlocks
            )

            // 🐛 DEBUG: Log detailed health actions input data
            AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] BASELINE CURVE - Health Actions Input Data:", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] Onboarding Data Structure:", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Breakfast Time: \(Calendar.current.component(.hour, from: onboardingData.breakfastTime)):00", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Lunch Time: \(Calendar.current.component(.hour, from: onboardingData.lunchTime)):00", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Dinner Time: \(Calendar.current.component(.hour, from: onboardingData.dinnerTime)):00", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Meal Quality: \(onboardingData.mealQuality)/5", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Post-Meal Movement: \(onboardingData.postMealMovement)", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Coffee Cups: \(onboardingData.numberOfCups)", category: .energy)
            if let firstCoffee = onboardingData.firstCoffeeTime {
                AppLogger.info("🐛 [BASELINE_DEBUG] • First Coffee: \(Calendar.current.component(.hour, from: firstCoffee)):00", category: .energy)
            }
            if let lastCoffee = onboardingData.lastCoffeeTime {
                AppLogger.info("🐛 [BASELINE_DEBUG] • Last Coffee: \(Calendar.current.component(.hour, from: lastCoffee)):00", category: .energy)
            }
            AppLogger.info("🐛 [BASELINE_DEBUG] • Good Hydration Habits: \(onboardingData.hasGoodHydrationHabits)", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Exercise Frequency: \(onboardingData.weeklyExerciseFrequency)x/week", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Sleep Hours: \(onboardingData.averageSleepHours)h", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Sleep Quality: \(onboardingData.sleepQuality)", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Morning Light: \(onboardingData.averageMorningLightMinutes)min", category: .energy)

            // 🐛 DEBUG: Log current sleep state vs onboarding sleep data
            let healthKitManager = HealthKitManager.shared
            AppLogger.info("🐛 [BASELINE_DEBUG] ═════ SLEEP DATA COMPARISON ═════", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • HealthKit lastNightSleep: \(healthKitManager.lastNightSleep/3600)h", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • HealthKit sleepDebt: \(healthKitManager.sleepDebt/3600)h", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Onboarding averageSleepHours: \(onboardingData.averageSleepHours)h", category: .energy)
            let onboardingSleepSeconds = onboardingData.averageSleepHours * 3600
            let targetSleepSeconds = AppConstants.Sleep.targetHours
            let calculatedSleepDebt = max(0, targetSleepSeconds - onboardingSleepSeconds)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Onboarding-based sleep debt calculation: target(\(targetSleepSeconds/3600)h) - actual(\(onboardingData.averageSleepHours)h) = \(calculatedSleepDebt/3600)h", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] ═════════════════════════════════════", category: .energy)

            AppLogger.info("🐛 [BASELINE_DEBUG] Generated Health Data:", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Total Meals: \(meals.count)", category: .energy)
            for (index, meal) in meals.enumerated() {
                let hour = Calendar.current.component(.hour, from: meal.timestamp)
                AppLogger.info("🐛 [BASELINE_DEBUG]   - Meal \(index+1): \(hour):00, Quality: \(meal.mealQuality), Size: \(meal.estimatedSize), Movement: \(meal.postMealMovement)", category: .energy)
            }
            AppLogger.info("🐛 [BASELINE_DEBUG] • Total Coffee: \(coffeeLogs.count)", category: .energy)
            for (index, coffee) in coffeeLogs.enumerated() {
                let hour = Calendar.current.component(.hour, from: coffee.timestamp)
                AppLogger.info("🐛 [BASELINE_DEBUG]   - Coffee \(index+1): \(hour):00", category: .energy)
            }
            AppLogger.info("🐛 [BASELINE_DEBUG] • Total Hydration: \(hydrationLogs.count) logs, Total: \(hydrationLogs.reduce(0) { $0 + $1.amount })ml", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Total Exercise: \(exerciseSessions.count) sessions", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Total Focus Blocks: \(focusBlocks.count) blocks", category: .energy)
            if !focusBlocks.isEmpty {
                for (index, block) in focusBlocks.enumerated() {
                    let startHour = calendar.component(.hour, from: block.startTime)
                    let endHour = calendar.component(.hour, from: block.endTime)
                    let duration = Int(block.duration / 60)
                    AppLogger.info("🐛 [BASELINE_DEBUG]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
                }
            }

            // ✅ ENHANCED VALIDATION: Check for data consistency issues
            var validationWarnings: [String] = []

            // Validate coffee count vs user input
            let expectedCoffees = onboardingData.numberOfCups
            let actualCoffees = coffeeLogs.count
            if actualCoffees != expectedCoffees {
                validationWarnings.append("Coffee count mismatch: Generated \(actualCoffees), User reported \(expectedCoffees)")
            }

            // Validate meal count
            let expectedMeals = 3
            let actualMeals = meals.count
            if actualMeals != expectedMeals {
                validationWarnings.append("Meal count unexpected: Generated \(actualMeals), Expected \(expectedMeals)")
            }

            // Validate exercise frequency vs sessions
            let weeklyFreq = onboardingData.weeklyExerciseFrequency
            let actualSessions = exerciseSessions.count
            if weeklyFreq < 2 && actualSessions > 0 {
                validationWarnings.append("Exercise sessions generated despite low frequency (\(weeklyFreq)x/week < 2x/week threshold)")
            } else if weeklyFreq >= 2 && actualSessions == 0 {
                validationWarnings.append("No exercise sessions generated despite regular frequency (\(weeklyFreq)x/week ≥ 2x/week)")
            }

            // Validate hydration alignment with habits
            let expectedHydrationTotal = onboardingData.hasGoodHydrationHabits ? 2000 : 1000
            let actualHydrationTotal = hydrationLogs.reduce(0) { $0 + $1.amount }
            if abs(actualHydrationTotal - expectedHydrationTotal) > 100 {
                validationWarnings.append("Hydration mismatch: Generated \(actualHydrationTotal)ml, Expected \(expectedHydrationTotal)ml for \(onboardingData.hasGoodHydrationHabits ? "good" : "poor") habits")
            }

            // Validate sleep data consistency
            let sleepHours = onboardingData.averageSleepHours
            if sleepHours <= 0.1 && onboardingData.sleepQuality != "unknown" {
                validationWarnings.append("Sleep hours (\(sleepHours)h) near zero but quality is '\(onboardingData.sleepQuality)' - data inconsistency")
            }

            // Log validation results
            if validationWarnings.isEmpty {
                AppLogger.info("🐛 [VALIDATION] ✅ All health data validation checks passed", category: .energy)
            } else {
                AppLogger.warning("🐛 [VALIDATION] ⚠️ Found \(validationWarnings.count) data consistency issue(s):", category: .energy)
                for (index, warning) in validationWarnings.enumerated() {
                    AppLogger.warning("🐛 [VALIDATION]   \(index + 1). \(warning)", category: .energy)
                }
            }

            AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)

            AppLogger.info("[BASELINE_ENERGY] 📊 Generated temporary health data: \(meals.count) meals, \(coffeeLogs.count) coffee, \(hydrationLogs.count) hydration, \(exerciseSessions.count) exercise", category: .energy)
        } else {
            // ✅ No onboarding data = use actual HealthKit data
            // The EnergyCalculationContext will automatically use real data from managers
            temporaryData = nil
            AppLogger.info("[BASELINE_ENERGY] 📊 Using actual HealthKit data (no synthetic data)", category: .energy)
        }

        // ✅ CRITICAL FIX: Ensure baseline uses correct sleep data
        // Priority: 1) Report's sleep analysis (7-day median), 2) Onboarding data, 3) Current HealthKit data
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep

        // Always use report's sleep analysis for baseline (most accurate 7-day median)
        let medianSleepHours = report.sleepAnalysis.averageHours
        let targetSleepSeconds = AppConstants.Sleep.targetHours // 8h
        let medianSleepSeconds = medianSleepHours * 3600
        let medianSleepDebt = max(0, targetSleepSeconds - medianSleepSeconds)

        // Temporarily set HealthKit to use report's sleep analysis
        healthKitManager.lastNightSleep = medianSleepSeconds
        healthKitManager.sleepDebt = medianSleepDebt

        AppLogger.info("🐛 [BASELINE_FIX] ═════ APPLIED MEDIAN SLEEP DATA ═════", category: .energy)
        AppLogger.info("🐛 [BASELINE_FIX] • Using report.sleepAnalysis.averageHours (MEDIAN): \(medianSleepHours)h", category: .energy)
        AppLogger.info("🐛 [BASELINE_FIX] • This is the 7-day median from onboarding analysis", category: .energy)
        AppLogger.info("🐛 [BASELINE_FIX] • NOT using HealthKit lastNightSleep (single night data)", category: .energy)
        AppLogger.info("🐛 [BASELINE_FIX] • Calculated sleep debt: \(medianSleepDebt/3600)h (target: \(targetSleepSeconds/3600)h)", category: .energy)
        if let onboardingData = onboardingData {
            AppLogger.info("🐛 [BASELINE_FIX] • Onboarding data available: \(onboardingData.averageSleepHours)h", category: .energy)
        } else {
            AppLogger.info("🐛 [BASELINE_FIX] • No onboarding data - using report sleep analysis", category: .energy)
        }
        AppLogger.info("🐛 [BASELINE_FIX] ═══════════════════════════════════════", category: .energy)

        defer {
            // Restore original values after calculation
            healthKitManager.sleepDebt = originalSleepDebt
            healthKitManager.lastNightSleep = originalLastNightSleep
            AppLogger.info("🐛 [BASELINE_FIX] Restored original HealthKit sleep values", category: .energy)
        }

        var baselineScores: [HistoricalEnergyScore] = []
        
        // 🐛 DEBUG: Log energy scores per hour
        AppLogger.info("🐛 [BASELINE_DEBUG] Starting 24-hour baseline calculation...", category: .energy)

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

            // 🐛 DEBUG: Log energy score for this hour
            AppLogger.info("🐛 [BASELINE_DEBUG] Hour \(String(format: "%02d", hour)):00 → Energy Score: \(String(format: "%.2f", result.score))", category: .energy)

            // ✅ ALWAYS use Scientific approach for historical data
            let method = "Scientific"

            // Create historical score entry
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: result.score,
                timestamp: now,
                calculationMethod: method
            )

            baselineScores.append(historicalScore)
        }

        // 🐛 DEBUG: Log complete baseline curve
        AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [BASELINE_DEBUG] BASELINE CURVE - Complete 24-Hour Profile:", category: .energy)
        let baselineScoreString = baselineScores.map { String(format: "%.1f", $0.energyScore) }.joined(separator: ", ")
        AppLogger.info("🐛 [BASELINE_DEBUG] [Hours 00-23]: [\(baselineScoreString)]", category: .energy)
        AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
        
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
        
        // ✅ NEW: Temporarily set perfect 8-hour sleep (0 debt) for optimal calculation
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        
        // Set perfect 8-hour sleep
        let targetSleep = AppConstants.Sleep.targetHours // 8 hours = 28800 seconds
        healthKitManager.lastNightSleep = targetSleep
        healthKitManager.sleepDebt = 0
        
        AppLogger.info("🐛 [OPTIMAL_DEBUG] Set perfect sleep for optimal profile: \(targetSleep/3600)h, sleep debt: 0h", category: .energy)
        
        defer {
            // Restore original values after calculation
            healthKitManager.sleepDebt = originalSleepDebt
            healthKitManager.lastNightSleep = originalLastNightSleep
            AppLogger.info("🐛 [OPTIMAL_DEBUG] Restored original sleep: \(originalLastNightSleep/3600)h, sleep debt: \(originalSleepDebt/3600)h", category: .energy)
        }
        
        // Get energy scoring engine (will use the temporarily set perfect sleep)
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: healthKitManager
        )
        
        // ✅ Reuse OptimalDataFallbackService to generate optimal temporary data
        let optimalFallback = OptimalDataFallbackService.shared
        let optimalTemporaryData = optimalFallback.generateOptimalTemporaryData(for: today)

        // 🐛 DEBUG: Log optimal health actions input data
        AppLogger.info("🐛 [OPTIMAL_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] OPTIMAL CURVE - Health Actions Input Data:", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] • Total Meals: \(optimalTemporaryData.meals?.count ?? 0)", category: .energy)
        if let meals = optimalTemporaryData.meals {
            for (index, meal) in meals.enumerated() {
                let hour = Calendar.current.component(.hour, from: meal.timestamp)
                AppLogger.info("🐛 [OPTIMAL_DEBUG]   - Meal \(index+1): \(hour):00, Quality: \(meal.mealQuality), Size: \(meal.estimatedSize), Movement: \(meal.postMealMovement)", category: .energy)
            }
        }
        AppLogger.info("🐛 [OPTIMAL_DEBUG] • Total Coffee: \(optimalTemporaryData.coffeeLogs?.count ?? 0)", category: .energy)
        if let coffees = optimalTemporaryData.coffeeLogs {
            for (index, coffee) in coffees.enumerated() {
                let hour = Calendar.current.component(.hour, from: coffee.timestamp)
                AppLogger.info("🐛 [OPTIMAL_DEBUG]   - Coffee \(index+1): \(hour):00", category: .energy)
            }
        }
        let hydrationTotal = optimalTemporaryData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
        AppLogger.info("🐛 [OPTIMAL_DEBUG] • Total Hydration: \(optimalTemporaryData.hydrationLogs?.count ?? 0) logs, Total: \(hydrationTotal)ml", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] • Total Exercise: \(optimalTemporaryData.exerciseSessions?.count ?? 0) sessions", category: .energy)
        if let lightExposure = optimalTemporaryData.lightExposure {
            AppLogger.info("🐛 [OPTIMAL_DEBUG] • Light Exposure: \(lightExposure.morningLightMinutes)min morning, \(lightExposure.naturalLightHours)h natural light", category: .energy)
        }
        AppLogger.info("🐛 [OPTIMAL_DEBUG] • Total Focus Blocks: \(optimalTemporaryData.focusBlocks?.count ?? 0) blocks", category: .energy)
        if let focusBlocks = optimalTemporaryData.focusBlocks {
            for (index, block) in focusBlocks.enumerated() {
                let startHour = calendar.component(.hour, from: block.startTime)
                let endHour = calendar.component(.hour, from: block.endTime)
                let duration = Int(block.duration / 60)
                AppLogger.info("🐛 [OPTIMAL_DEBUG]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
            }
        }
        AppLogger.info("🐛 [OPTIMAL_DEBUG] ═══════════════════════════════════════", category: .energy)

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

            // 🐛 DEBUG: Log energy score for this hour
            AppLogger.info("🐛 [OPTIMAL_DEBUG] Hour \(String(format: "%02d", hour)):00 → Energy Score: \(String(format: "%.2f", result.score))", category: .energy)

            // ✅ ALWAYS use Scientific approach for historical data
            let method = "Scientific"

            // Create historical score entry
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: result.score,
                timestamp: now,
                calculationMethod: method
            )

            optimalScores.append(historicalScore)
        }

        // 🐛 DEBUG: Log complete optimal curve
        AppLogger.info("🐛 [OPTIMAL_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] OPTIMAL CURVE - Complete 24-Hour Profile:", category: .energy)
        let optimalScoreString = optimalScores.map { String(format: "%.1f", $0.energyScore) }.joined(separator: ", ")
        AppLogger.info("🐛 [OPTIMAL_DEBUG] [Hours 00-23]: [\(optimalScoreString)]", category: .energy)
        AppLogger.info("🐛 [OPTIMAL_DEBUG] ═══════════════════════════════════════", category: .energy)
        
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
                timestamp: now,
                calculationMethod: "TCM" // Fallback method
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
                        timestamp: now,
                        calculationMethod: "Mitochondrial"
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
                        timestamp: now,
                        calculationMethod: "TCM"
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

