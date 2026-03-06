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

    // MARK: - Sleep Quality Helpers

    /// Convert a sleep quality string (from onboarding analysis) to an estimated deep-sleep fraction.
    /// Used to set `deepSleepDuration` on HealthKitManager so the dissipation model can
    /// distinguish baseline (user quality) from optimal (15% target) during onboarding.
    static func deepSleepPercent(forQuality quality: String) -> Double {
        switch quality {
        case "good": return 0.20           // above-target SWA
        case "needs improvement": return 0.08  // poor SWA
        default: return 0.12               // "moderate" and unknown
        }
    }

    /// Convert a sleep quality string to an estimated REM-sleep fraction.
    /// Used alongside deepSleepPercent to keep the dual-stage SQI consistent during onboarding.
    static func remSleepPercent(forQuality quality: String) -> Double {
        switch quality {
        case "good": return 0.22           // above-target REM
        case "needs improvement": return 0.12  // poor REM
        default: return 0.17               // "moderate" and unknown
        }
    }

    // MARK: - Public Methods
    
    /// Generate and store baseline energy scores from onboarding analysis
    /// - Parameter report: The onboarding health report with analysis data
    /// - Parameter onboardingData: Optional onboarding health data (for Scientific method calculation)
    /// - Parameter progressCallback: Optional callback for progress updates (progress: Double, step: String)
    @MainActor
    func generateBaselineEnergyProfile(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData? = nil,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async {
        // ✅ PHASE 3: Always use Scientific method (via generateBaselineEnergyProfileTCM)
        // The method name "TCM" is legacy - it now uses Scientific calculation internally
        _ = await generateBaselineEnergyProfileTCM(from: report, onboardingData: onboardingData, progressCallback: progressCallback)
    }
    
    /// Generate baseline using Scientific method (3-pillar interference model)
    /// ✅ PHASE 3: Method name "TCM" is legacy - implementation uses Scientific calculation
    /// Uses calculateEnergyScoreWithModifiers() which now always calls Scientific method
    @MainActor
    private func generateBaselineEnergyProfileTCM(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData? = nil,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async -> [HistoricalEnergyScore] {
        AppLogger.info("[BASELINE_ENERGY] 🔬 Generating baseline energy profile using Scientific method (3-pillar interference model)", category: .energy)
        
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
        
        // 🐛 DEBUG: Surface whether onboarding data is present and its key fields
        AppLogger.info("[BASELINE_DEBUG] onboardingData present: \(onboardingData != nil)", category: .energy)
        if let od = onboardingData {
            let cal = Calendar.current
            AppLogger.info("[BASELINE_DEBUG] onboardingData summary — mealQuality: \(od.mealQuality), cups: \(od.numberOfCups), hydrationGood: \(od.hasGoodHydrationHabits), weeklyExercise: \(od.weeklyExerciseFrequency), avgSleep: \(od.averageSleepHours), sleepQuality: \(od.sleepQuality), morningLight: \(od.averageMorningLightMinutes)min", category: .energy)
            AppLogger.info("[BASELINE_DEBUG] meal times — breakfast: \(cal.component(.hour, from: od.breakfastTime)):00, lunch: \(cal.component(.hour, from: od.lunchTime)):00, dinner: \(cal.component(.hour, from: od.dinnerTime)):00", category: .energy)
            if let first = od.firstCoffeeTime {
                AppLogger.info("[BASELINE_DEBUG] firstCoffee: \(cal.component(.hour, from: first)):00", category: .energy)
            }
            if let last = od.lastCoffeeTime {
                AppLogger.info("[BASELINE_DEBUG] lastCoffee: \(cal.component(.hour, from: last)):00", category: .energy)
            }
        } else {
            AppLogger.info("[BASELINE_DEBUG] onboardingData is nil — will use manager/HealthKit data (temporaryData = nil)", category: .energy)
        }
        
        if let onboardingData = onboardingData {
            // ✅ UPDATED: Use data generator which now handles new structure
            // Generate meals using separate meal times
            let meals = dataGenerator.generateMealsUpToHour(23, date: today, from: onboardingData)

            // Generate coffee logs using numberOfCups and first/last times
            let coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: onboardingData)

            // Generate hydration logs using hasGoodHydrationHabits
            let hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: onboardingData)

            // ✅ REMOVE: Don't generate exercise sessions for baseline (optimized schedule will provide it)
            // let exerciseSessions = dataGenerator.generateExerciseSessions(date: today, from: report, onboardingData: onboardingData)

            // ✅ REMOVE: Don't generate focus blocks for baseline (baseline = current state, no optimizations)
            // let focusBlocks = dataGenerator.generateOptimalFocusBlocks(date: today, from: onboardingData)

            temporaryData = TemporaryHealthData(
                meals: meals,
                coffeeLogs: coffeeLogs,
                hydrationLogs: hydrationLogs,
                exerciseSessions: nil,  // ✅ FIX: Baseline should NOT include exercise (optimized schedule will provide it)
                lightExposure: nil, // Light exposure is handled by Scientific calculation (circadian drive)
                focusBlocks: nil  // ✅ FIX: Baseline should NOT include focus blocks (optimized schedule will provide it)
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
            // ✅ REMOVED: Exercise and focus blocks are not included in baseline (optimized schedule will provide them)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Exercise: 0 sessions (removed - optimized schedule will provide)", category: .energy)
            AppLogger.info("🐛 [BASELINE_DEBUG] • Focus Blocks: 0 blocks (removed - optimized schedule will provide)", category: .energy)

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

            // ✅ REMOVED: Exercise validation (exercise sessions are not included in baseline)
            // Exercise will be provided by the optimized schedule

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

            AppLogger.info("[BASELINE_ENERGY] 📊 Generated temporary health data: \(meals.count) meals, \(coffeeLogs.count) coffee, \(hydrationLogs.count) hydration (no exercise/focus blocks - optimized schedule will provide)", category: .energy)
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
        let originalDeepSleepDuration = healthKitManager.deepSleepDuration
        let originalREMSleepDuration  = healthKitManager.remSleepDuration
        let originalLastNightActualSleep = healthKitManager.lastNightActualSleep

        // Always use report's sleep analysis for baseline (most accurate 7-day median)
        let medianSleepHours = report.sleepAnalysis.averageHours
        let targetSleepSeconds = AppConstants.Sleep.targetHours // 8h
        let medianSleepSeconds = medianSleepHours * 3600
        let medianSleepDebt = max(0, targetSleepSeconds - medianSleepSeconds)

        // Temporarily set HealthKit to use report's sleep analysis
        healthKitManager.lastNightSleep = medianSleepSeconds
        healthKitManager.sleepDebt = medianSleepDebt

        // Set deep + REM sleep duration so SQI reflects user's actual quality (not neutral defaults).
        // Uses onboardingData.sleepQuality if available, else report quality.
        let baselineSleepQuality = onboardingData?.sleepQuality ?? report.sleepAnalysis.quality
        let baselineDeepPercent = Self.deepSleepPercent(forQuality: baselineSleepQuality)
        let baselineREMPercent  = Self.remSleepPercent(forQuality: baselineSleepQuality)
        healthKitManager.lastNightActualSleep = medianSleepSeconds
        healthKitManager.deepSleepDuration = medianSleepSeconds * baselineDeepPercent
        healthKitManager.remSleepDuration  = medianSleepSeconds * baselineREMPercent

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
            healthKitManager.deepSleepDuration = originalDeepSleepDuration
            healthKitManager.remSleepDuration  = originalREMSleepDuration
            healthKitManager.lastNightActualSleep = originalLastNightActualSleep
            AppLogger.info("🐛 [BASELINE_FIX] Restored original HealthKit sleep values", category: .energy)
        }

        var baselineScores: [HistoricalEnergyScore] = []
        
        // 🐛 DEBUG: Log energy scores per hour
        AppLogger.info("🐛 [BASELINE_DEBUG] Starting 24-hour baseline calculation...", category: .energy)

        // ✅ FIX: Already on MainActor, no need for MainActor.run
        currentStep = "Calculating baseline energy profile..."
        calculationProgress = 0.0
        progressCallback?(0.0, "Calculating baseline energy profile...")

        // ✅ For baseline generation, generate all 24 hours to show full daily pattern
        let totalHours = 24.0
        for (index, hour) in (0..<24).enumerated() {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                continue
            }

            // Update progress
            let progress = Double(index) / totalHours
            let stepText = "Calculating hour \(hour):00..."
            // ✅ FIX: Already on MainActor, no need for MainActor.run
            currentStep = stepText
            calculationProgress = progress
            progressCallback?(progress, stepText)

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
        
        // ✅ FIX: Already on MainActor, no need for MainActor.run
        currentStep = "Storing results..."
        calculationProgress = 0.95
        progressCallback?(0.95, "Storing results...")

        // 🐛 DEBUG: Log complete baseline curve
        AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [BASELINE_DEBUG] BASELINE CURVE - Complete 24-Hour Profile:", category: .energy)
        let baselineScoreString = baselineScores.map { String(format: "%.1f", $0.energyScore) }.joined(separator: ", ")
        AppLogger.info("🐛 [BASELINE_DEBUG] [Hours 00-23]: [\(baselineScoreString)]", category: .energy)
        AppLogger.info("🐛 [BASELINE_DEBUG] ═══════════════════════════════════════", category: .energy)
        
        // Store all baseline scores
        // ✅ FIX: Already on MainActor, but ensure storeScore doesn't trigger background updates
        for score in baselineScores {
            HistoricalEnergyScoreManager.shared.storeScore(score)
        }
        
        currentStep = "Complete!"
        calculationProgress = 1.0
        progressCallback?(1.0, "Complete!")
        
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated \(baselineScores.count) Scientific baseline scores using 3-pillar interference model", category: .energy)
        
        // Verify scores were stored
        let storedScores = HistoricalEnergyScoreManager.shared.getScores(for: today)
        AppLogger.info("[BASELINE_ENERGY] 🔍 Verification: \(storedScores.count) scores stored for today (expected: \(baselineScores.count))", category: .energy)
        
        if storedScores.count != baselineScores.count {
            AppLogger.warning("[BASELINE_ENERGY] ⚠️ Score count mismatch - expected \(baselineScores.count), found \(storedScores.count)", category: .energy)
        }
        
        return baselineScores
    }
    
    /// Generate optimal energy profile with all health actions optimized
    /// ✅ PHASE 3: Uses Scientific method (3-pillar interference model) with optimal inputs
    @MainActor
    func generateOptimalEnergyProfile(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData?
    ) async -> [HistoricalEnergyScore] {
        AppLogger.info("[BASELINE_ENERGY] 🔬 Generating optimal energy profile using Scientific method (3-pillar interference model)", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // ✅ NEW: Temporarily set perfect 8-hour sleep (0 debt) for optimal calculation
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        let originalDeepSleepDuration = healthKitManager.deepSleepDuration
        let originalREMSleepDuration  = healthKitManager.remSleepDuration
        let originalLastNightActualSleep = healthKitManager.lastNightActualSleep

        // Set perfect 8-hour sleep with optimal 15% deep + 20% REM
        // ✅ FIX: Already on MainActor, so direct assignment is safe
        let targetSleep = AppConstants.Sleep.targetHours // 8 hours = 28800 seconds
        healthKitManager.lastNightSleep = targetSleep
        healthKitManager.sleepDebt = 0
        healthKitManager.lastNightActualSleep = targetSleep
        healthKitManager.deepSleepDuration = targetSleep * 0.15  // 15% deep = optimal target
        healthKitManager.remSleepDuration  = targetSleep * 0.20  // 20% REM  = optimal target

        AppLogger.info("🐛 [OPTIMAL_DEBUG] Set perfect sleep for optimal profile: \(targetSleep/3600)h, sleep debt: 0h, deep: 15%, rem: 20%", category: .energy)

        defer {
            // Restore original values after calculation
            // ✅ FIX: Already on MainActor, so direct assignment is safe
            healthKitManager.sleepDebt = originalSleepDebt
            healthKitManager.lastNightSleep = originalLastNightSleep
            healthKitManager.deepSleepDuration = originalDeepSleepDuration
            healthKitManager.remSleepDuration  = originalREMSleepDuration
            healthKitManager.lastNightActualSleep = originalLastNightActualSleep
            AppLogger.info("🐛 [OPTIMAL_DEBUG] Restored original sleep: \(originalLastNightSleep/3600)h, sleep debt: \(originalSleepDebt/3600)h", category: .energy)
        }
        
        // Get energy scoring engine (will use the temporarily set perfect sleep)
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: healthKitManager
        )
        
        // ✅ Reuse OptimalDataFallbackService to generate optimal temporary data
        let optimalFallback = OptimalDataFallbackService.shared
        var optimalTemporaryData = optimalFallback.generateOptimalTemporaryData(for: today)
        
        // ✅ FIX: Remove exercise and focus blocks from optimal (optimized schedule will provide them)
        optimalTemporaryData = TemporaryHealthData(
            meals: optimalTemporaryData.meals,
            coffeeLogs: optimalTemporaryData.coffeeLogs,
            hydrationLogs: optimalTemporaryData.hydrationLogs,
            exerciseSessions: nil,  // ✅ Remove: Optimized schedule will provide exercise
            lightExposure: optimalTemporaryData.lightExposure,
            focusBlocks: nil,  // ✅ Remove: Optimized schedule will provide focus blocks
            circadianAnchoringShift: 0.25  // 15 min earlier peak — circadian anchoring from optimal habits
        )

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
    
    /// Generate optimal energy profile with custom temporary data (for optimized schedule)
    /// ✅ NEW: Allows regenerating optimal profile with optimized schedule's activities
    @MainActor
    /// Generate energy profile with custom temporary data
    /// - Parameters:
    ///   - report: The onboarding health report
    ///   - onboardingData: Optional onboarding health data
    ///   - temporaryData: The health data to use for calculations
    ///   - useOptimalSleep: If true, overrides sleep to perfect 8h/0 debt. If false, uses caller's sleep settings.
    func generateOptimalEnergyProfileWithTemporaryData(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData?,
        temporaryData: TemporaryHealthData,
        useOptimalSleep: Bool = true  // ✅ NEW: Control whether to override sleep
    ) async -> [HistoricalEnergyScore] {
        let profileType = useOptimalSleep ? "optimal" : "baseline"
        AppLogger.info("[BASELINE_ENERGY] 🔬 Regenerating \(profileType) energy profile with custom data", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        let healthKitManager = HealthKitManager.shared
        
        // ✅ VALIDATION: Log input data before calculation
        AppLogger.info("📊 [VALIDATION] Energy Generator Received (\(profileType)):", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Meals: \(temporaryData.meals?.count ?? 0)", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Coffee: \(temporaryData.coffeeLogs?.count ?? 0)", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Focus Blocks: \(temporaryData.focusBlocks?.count ?? 0)", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Sleep: \(String(format: "%.1f", healthKitManager.lastNightSleep / 3600))h, Debt: \(String(format: "%.1f", healthKitManager.sleepDebt / 3600))h", category: .energy)
        if let blocks = temporaryData.focusBlocks {
            for block in blocks {
                let hour = calendar.component(.hour, from: block.startTime)
                AppLogger.info("📊 [VALIDATION]     → \(block.type.displayName) at \(hour):00", category: .energy)
            }
        }
        
        // ✅ FIX: Only override sleep if useOptimalSleep is true
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        let originalDeepSleepDuration = healthKitManager.deepSleepDuration
        let originalREMSleepDuration  = healthKitManager.remSleepDuration
        let originalLastNightActualSleep = healthKitManager.lastNightActualSleep

        if useOptimalSleep {
            let targetSleep = AppConstants.Sleep.targetHours
            healthKitManager.lastNightSleep = targetSleep
            healthKitManager.sleepDebt = 0
            healthKitManager.lastNightActualSleep = targetSleep
            healthKitManager.deepSleepDuration = targetSleep * 0.15  // optimal = 15% deep
            healthKitManager.remSleepDuration  = targetSleep * 0.20  // optimal = 20% REM
            AppLogger.info("📊 [VALIDATION]   - Sleep OVERRIDDEN to optimal: 8.0h, 0h debt, 15% deep, 20% rem", category: .energy)
        } else {
            AppLogger.info("📊 [VALIDATION]   - Sleep KEPT at caller's value: \(String(format: "%.1f", healthKitManager.lastNightSleep / 3600))h, deep: \(String(format: "%.0f", healthKitManager.deepSleepPercent * 100))%, rem: \(String(format: "%.0f", healthKitManager.remSleepPercent * 100))%", category: .energy)
        }

        defer {
            // Only restore if we modified
            if useOptimalSleep {
                healthKitManager.sleepDebt = originalSleepDebt
                healthKitManager.lastNightSleep = originalLastNightSleep
                healthKitManager.deepSleepDuration = originalDeepSleepDuration
                healthKitManager.remSleepDuration  = originalREMSleepDuration
                healthKitManager.lastNightActualSleep = originalLastNightActualSleep
            }
        }
        
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: healthKitManager
        )
        
        var optimalScores: [HistoricalEnergyScore] = []
        
        // Generate all 24 hours with provided temporary data
        for hour in 0..<24 {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                continue
            }
            
            let context = EnergyCalculationContext.historical(
                at: hourDate,
                temporaryData: temporaryData
            )
            
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            
            optimalScores.append(HistoricalEnergyScore(
                date: today,
                hour: hour,
                energyScore: result.score,
                timestamp: now,
                calculationMethod: "Scientific"
            ))
        }
        
        AppLogger.info("📊 [VALIDATION] Generated \(optimalScores.count) scores, avg: \(String(format: "%.2f", optimalScores.map { $0.energyScore }.reduce(0, +) / Double(optimalScores.count)))", category: .energy)
        
        return optimalScores
    }
    
    /// Generate baseline energy profile from available data (fallback when report is unavailable)
    func generateBaselineEnergyProfileFromAvailableData() async {
        AppLogger.info("[BASELINE_ENERGY] 🎯 Generating baseline energy profile from available data (fallback)", category: .energy)
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // Get energy scoring engine for base calculations
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        let prefs = UserPreferencesManager.shared
        let wakeHour = calendar.component(.hour, from: prefs.wakeTime)
        
        // ✅ For baseline generation, generate all 24 hours to show full daily pattern
        // This allows comparison of complete energy profiles (baseline vs optimal)
        var baselineScores: [HistoricalEnergyScore] = []
        
        for hour in 0..<24 {
            // Start with base circadian energy score (TCM organ clock provides the circadian drive)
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
                calculationMethod: "Scientific" // ✅ PHASE 2.2: Always use Scientific approach
            )
            
            baselineScores.append(historicalScore)
        }
        
        // Store all baseline scores
        // ✅ FIX: Ensure we're on MainActor when storing scores
        // Capture scores before MainActor.run to avoid concurrent access
        let scoresToStore = baselineScores
        await MainActor.run {
            for score in scoresToStore {
                HistoricalEnergyScoreManager.shared.storeScore(score)
            }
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
    /// ✅ PHASE 3: DEPRECATED - Mitochondrial method is no longer used
    /// All energy calculations now use Scientific method (3-pillar interference model)
    /// This method is kept for backward compatibility and testing only
    @available(*, deprecated, message: "Use generateBaselineEnergyProfileTCM instead - it uses Scientific method")
    private func generateBaselineEnergyProfileMitochondrial(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async -> [HistoricalEnergyScore] {
        AppLogger.warning("[BASELINE_ENERGY] ⚠️ DEPRECATED: generateBaselineEnergyProfileMitochondrial called - using Scientific method instead", category: .energy)
        AppLogger.info("[BASELINE_ENERGY] 🔬 Generating baseline using Scientific method (replacing deprecated mitochondrial method)", category: .energy)
        
        await MainActor.run {
            isCalculating = true
            calculationProgress = 0.0
            currentStep = "Initializing..."
        }
        progressCallback?(0.0, "Initializing...")
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        let dataGenerator = OnboardingHealthDataGenerator.shared
        // ✅ PHASE 3: Use Scientific calculation instead of deprecated mitochondrial engine
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        var baselineScores: [HistoricalEnergyScore] = []
        
        // Generate light exposure for the day
        await MainActor.run {
            currentStep = "Preparing data..."
        }
        progressCallback?(0.05, "Preparing data...")
        
        let lightExposure = dataGenerator.generateLightExposure(date: today, from: report)
        _ = dataGenerator.calculateSleepDebt(from: report)  // Sleep debt is handled via HealthKitManager
        // ✅ REMOVED: Exercise sessions not included in baseline (optimized schedule will provide)
        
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
                
                // ✅ PHASE 3: Calculate using Scientific method via EnergyCalculationContext
                // Create context with temporary data for this hour
                // ✅ FIX: Baseline should NOT include exercise (optimized schedule will provide it)
                let temporaryData = TemporaryHealthData(
                    meals: meals,
                    coffeeLogs: coffeeLogs,
                    hydrationLogs: hydrationLogs,
                    exerciseSessions: nil,  // ✅ REMOVED: Exercise not included in baseline
                    lightExposure: lightExposure,
                    focusBlocks: nil  // ✅ REMOVED: Focus blocks not included in baseline
                )

                let context = EnergyCalculationContext.historical(
                    at: hourDate,
                    temporaryData: temporaryData
                )

                let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)

                let historicalScore = HistoricalEnergyScore(
                    date: today,
                    hour: hour,
                    energyScore: result.score,
                    timestamp: now,
                    calculationMethod: "Scientific" // ✅ PHASE 3: Always use Scientific approach
                )
                baselineScores.append(historicalScore)
                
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
    /// ✅ PHASE 3: DEPRECATED - This method is no longer used
    /// Previously compared TCM vs Mitochondrial, now we only use Scientific method
    /// Kept for backward compatibility but simplified to just call Scientific method
    @available(*, deprecated, message: "Use generateBaselineEnergyProfileTCM directly - it now uses Scientific method")
    private func generateBaselineEnergyProfileWithComparison(
        from report: OnboardingHealthReport,
        onboardingData: OnboardingHealthData,
        progressCallback: ((Double, String) -> Void)? = nil
    ) async {
        AppLogger.info("[BASELINE_ENERGY] 🔬 Generating baseline profile using Scientific method (3-pillar interference model)", category: .energy)
        
        // ✅ PHASE 3: Simplified - just use Scientific method (via generateBaselineEnergyProfileTCM)
        // The method name "TCM" is legacy - implementation uses Scientific calculation
        _ = await generateBaselineEnergyProfileTCM(
            from: report,
            onboardingData: onboardingData,
            progressCallback: progressCallback
        )
        
        // Scores are already stored by generateBaselineEnergyProfileTCM
        AppLogger.success("[BASELINE_ENERGY] ✅ Generated and stored Scientific baseline profile", category: .energy)
    }
    
    /// ✅ PHASE 3: DEPRECATED - No longer comparing methods, only using Scientific
    /// Kept for backward compatibility but should not be called
    @available(*, deprecated, message: "Method comparison no longer needed - only Scientific method is used")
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
    
    /// ✅ PHASE 3: DEPRECATED - No longer exporting comparison data
    /// Kept for backward compatibility but should not be called
    @available(*, deprecated, message: "Comparison export no longer needed - only Scientific method is used")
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

