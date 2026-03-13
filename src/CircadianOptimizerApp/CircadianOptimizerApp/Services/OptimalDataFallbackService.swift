import Foundation

/// Service to provide optimal health data fallback when user has no/some data
/// Ensures realistic energy scores for first-time users
/// 
/// Strategy:
/// - If user has NO data → use optimal health actions (assume user is doing everything optimally)
/// - If user has SOME data → merge actual data with optimal (use actual where available, optimal where missing)
class OptimalDataFallbackService {
    static let shared = OptimalDataFallbackService()
    
    private init() {}
    
    /// Check if user has any health data for today
    func hasUserDataForToday() -> Bool {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Check meals
        let hasMeals = MealTrackingManager.shared.todaysMeals.contains { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: today)
        }
        
        // Check coffee
        let hasCoffee = CoffeeManager.shared.coffeeLogs.contains { log in
            calendar.isDate(log.timestamp, inSameDayAs: today)
        }
        
        // Check hydration
        let hydrationManager = HydrationManager.shared
        let hasHydration = hydrationManager.getHydrationLogs(for: today).count > 0
        
        // Check exercise
        let hasExercise = ExerciseTrackingManager.shared.getAllSessions().contains { session in
            calendar.isDate(session.startDate, inSameDayAs: today)
        }
        
        // Check sleep (from HealthKit or manual entry)
        let healthKit = HealthKitManager.shared
        let hasSleep = healthKit.lastNightSleep > 0 || healthKit.sleepDebt != 0
        
        return hasMeals || hasCoffee || hasHydration || hasExercise || hasSleep
    }
    
    /// Generate optimal temporary health data (same as onboarding optimal profile)
    /// - Optimal meals: quality 5 (nutrient-dense), at optimal times, with post-meal movement
    /// - Optimal coffee: 2h after wake + afternoon
    /// - Optimal hydration: 8 glasses (2000ml) distributed throughout day
    /// - Optimal exercise: morning timing (30 min moderate) + afternoon session
    func generateOptimalTemporaryData(for date: Date = Date()) -> TemporaryHealthData {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Optimal meals: quality 5 (nutrient-dense), protein-focused real food, at optimal times, with post-meal movement
        let optimalMeals: [EnhancedMealEntry] = [
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5,
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil,
                macroFocus: .protein,
                isProcessed: false
            ),
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5,
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil,
                macroFocus: .protein,
                isProcessed: false
            ),
            EnhancedMealEntry(
                id: UUID(),
                timestamp: calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: today) ?? today,
                mealQuality: 5,
                estimatedSize: .medium,
                postMealMovement: true,
                movementMinutes: 15,
                qualityInputMethod: .emojiPicker,
                photoURL: nil,
                macroFocus: .protein,
                isProcessed: false
            )
        ]
        
        // Optimal coffee: 2h after wake + afternoon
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
        
        // Optimal exercise: morning timing (30 min moderate) + afternoon session to boost energy dip
        let optimalExerciseSessions: [ExerciseSession] = [
            // Morning exercise: 1 hour after wake (circadian boost)
            ExerciseSession(
                id: UUID(),
                startDate: calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today,
                duration: 30 * 60, // 30 minutes
                intensity: .moderate,
                averageHeartRate: nil,
                activityType: "Running",
                source: .manual,
                healthKitWorkoutId: nil
            ),
            // Afternoon exercise: 3 PM (combats afternoon dip, provides boost 3-5 PM)
            ExerciseSession(
                id: UUID(),
                startDate: calendar.date(bySettingHour: 15, minute: 0, second: 0, of: today) ?? today, // 3 PM
                duration: 30 * 60, // 30 minutes
                intensity: .moderate,
                averageHeartRate: nil,
                activityType: "Running",
                source: .manual,
                healthKitWorkoutId: nil
            )
        ]
        
        // ✅ NEW: Optimal morning light exposure (30 minutes, natural intensity)
        let optimalLightExposure = LightExposure(
            morningLightMinutes: 30, // Optimal: 30 minutes
            morningLightIntensity: .natural, // Natural sunlight
            morningLightTimestamp: calendar.date(bySettingHour: wakeHour, minute: 15, second: 0, of: today) ?? today,
            eveningLightCutoff: calendar.date(bySettingHour: (wakeHour + 14) % 24, minute: 0, second: 0, of: today), // 2 hours before bedtime
            eveningScreenTime: 0, // No evening screen time for optimal
            naturalLightHours: 2.0, // 2 hours of natural light
            artificialBrightLightMinutes: 0,
            dataSource: .inferred,
            confidence: 0.9, // High confidence for optimal scenario
            calculatedAt: Date()
        )
        
        // ✅ NEW: Generate 2 focus sessions at peak hours
        var optimalFocusBlocks: [FocusBlock] = []
        
        // Peak hour 1: Morning (2-3 hours after wake, when cortisol is high)
        let morningFocusHour = (wakeHour + 2) % 24
        if let morningFocusStart = calendar.date(bySettingHour: morningFocusHour, minute: 0, second: 0, of: today) {
            let morningTCMPhase = SmartRecommendationEngine.getTCMPhaseForHour(morningFocusHour)
            let morningFocusBlock = FocusBlock(
                title: "Deep Work",
                startTime: morningFocusStart,
                duration: 60 * 60, // 1 hour
                tcmPhase: morningTCMPhase,
                type: .deepWork
            )
            optimalFocusBlocks.append(morningFocusBlock)
        }
        
        // Peak hour 2: Afternoon (8-9 hours after wake, second peak)
        let afternoonFocusHour = (wakeHour + 8) % 24
        if let afternoonFocusStart = calendar.date(bySettingHour: afternoonFocusHour, minute: 0, second: 0, of: today) {
            let afternoonTCMPhase = SmartRecommendationEngine.getTCMPhaseForHour(afternoonFocusHour)
            let afternoonFocusBlock = FocusBlock(
                title: "Creative Work",
                startTime: afternoonFocusStart,
                duration: 60 * 60, // 1 hour
                tcmPhase: afternoonTCMPhase,
                type: .creative
            )
            optimalFocusBlocks.append(afternoonFocusBlock)
        }
        
        // ✅ NEW: Generate 2 optimal recovery sessions (scientific approach)
        // Recovery 1: Physiological Recovery (Meditation) - During afternoon dip
        // Timing: wake+6 hours (natural afternoon energy dip, optimal for reducing sleep pressure)
        let afternoonRecoveryHour = (wakeHour + 6) % 24
        if let afternoonRecoveryStart = calendar.date(bySettingHour: afternoonRecoveryHour, minute: 0, second: 0, of: today) {
            let afternoonRecoveryTCMPhase = SmartRecommendationEngine.getTCMPhaseForHour(afternoonRecoveryHour)
            let meditationRecoveryBlock = FocusBlock(
                title: "Meditation Recovery", // Meditation - reduces sleep pressure
                startTime: afternoonRecoveryStart,
                duration: 20 * 60, // 20 minutes (optimal for ~15% pressure relief)
                tcmPhase: afternoonRecoveryTCMPhase,
                type: .recovery
            )
            optimalFocusBlocks.append(meditationRecoveryBlock)
        }
        
        // Recovery 2: Psychological Recovery (Music/Reading) - Evening wind-down
        // Timing: wake+10 hours (evening, optimal for dopamine restoration)
        let eveningRecoveryHour = (wakeHour + 10) % 24
        if let eveningRecoveryStart = calendar.date(bySettingHour: eveningRecoveryHour, minute: 0, second: 0, of: today) {
            let eveningRecoveryTCMPhase = SmartRecommendationEngine.getTCMPhaseForHour(eveningRecoveryHour)
            let musicRecoveryBlock = FocusBlock(
                title: "Music Recovery", // Psychological recovery - boosts dopamine
                startTime: eveningRecoveryStart,
                duration: 25 * 60, // 25 minutes (optimal for psychological recovery)
                tcmPhase: eveningRecoveryTCMPhase,
                type: .recovery
            )
            optimalFocusBlocks.append(musicRecoveryBlock)
        }
        
        return TemporaryHealthData(
            meals: optimalMeals,
            coffeeLogs: optimalCoffeeLogs,
            hydrationLogs: optimalHydrationLogs,
            exerciseSessions: optimalExerciseSessions,
            lightExposure: optimalLightExposure, // ✅ NEW: Add light exposure
            focusBlocks: optimalFocusBlocks // ✅ NEW: Add focus blocks with recovery
        )
    }
    
    /// Merge actual user data with optimal data
    /// Uses actual data where available, optimal data where missing
    /// ✅ FIX: Uses merged/deduplicated coffee logs (same as HealthDataAdapter.extractCoffeeData)
    func mergeUserDataWithOptimal(for date: Date = Date()) -> TemporaryHealthData {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let optimal = generateOptimalTemporaryData(for: date)
        
        // Get actual user data for today
        let actualMeals = MealTrackingManager.shared.todaysMeals.filter { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: today)
        }
        
        // ✅ FIX: Use merged/deduplicated coffee logs (same as HealthDataAdapter.extractCoffeeData)
        // Get CloudKit coffee actions first
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let coffeeActions = cloudKitActions.filter { $0.type == .coffee }
        
        // Get manager coffee logs
        let managerCoffeeLogs = CoffeeManager.shared.coffeeLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today)
        }
        
        // Merge and deduplicate: use CloudKit as base, add manager logs that don't exist in CloudKit
        var actualCoffee: [CoffeeLog] = []
        
        // Add CloudKit coffees (convert to CoffeeLog)
        for action in coffeeActions {
            actualCoffee.append(CoffeeLog(timestamp: action.timestamp))
        }
        
        // Add manager coffees that don't exist in CloudKit (within 1 minute tolerance)
        for log in managerCoffeeLogs {
            let logExistsInCloudKit = coffeeActions.contains { cloudKitAction in
                abs(cloudKitAction.timestamp.timeIntervalSince(log.timestamp)) < 60.0
            }
            if !logExistsInCloudKit {
                actualCoffee.append(log)
            }
        }
        
        let hydrationManager = HydrationManager.shared
        let actualHydration = hydrationManager.getHydrationLogs(for: today)
        
        let actualExercise = ExerciseTrackingManager.shared.getAllSessions().filter { session in
            calendar.isDate(session.startDate, inSameDayAs: today)
        }
        
        // Merge: use actual if available, optimal if not
        return TemporaryHealthData(
            meals: actualMeals.isEmpty ? optimal.meals : actualMeals,
            coffeeLogs: actualCoffee.isEmpty ? optimal.coffeeLogs : actualCoffee,
            hydrationLogs: actualHydration.isEmpty ? optimal.hydrationLogs : actualHydration,
            exerciseSessions: actualExercise.isEmpty ? optimal.exerciseSessions : actualExercise,
            lightExposure: nil
        )
    }
    
    /// Get temporary data for energy calculation
    /// Returns optimal data if no user data, merged data if some user data exists
    func getTemporaryDataForCalculation(for date: Date = Date()) -> TemporaryHealthData? {
        if !hasUserDataForToday() {
            // No data at all → use optimal
            AppLogger.info("[OPTIMAL_FALLBACK] No user data detected → using optimal health actions", category: .energy)
            return generateOptimalTemporaryData(for: date)
        } else {
            // Some data exists → merge actual with optimal
            AppLogger.info("[OPTIMAL_FALLBACK] Some user data detected → merging actual with optimal", category: .energy)
            return mergeUserDataWithOptimal(for: date)
        }
    }
}


