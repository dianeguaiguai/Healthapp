import Foundation

/// Service that automatically logs activities based on onboarding settings
/// when user first uses the app after onboarding completion
class OnboardingAutoLoggingService {
    static let shared = OnboardingAutoLoggingService()
    
    private let autoLoggedKey = "onboardingAutoLogged.v1"
    private let autoLoggedDateKey = "onboardingAutoLoggedDate.v1"
    private let cloudKitSyncKey = "historicalHealthActionsCloudKitSynced.v1"
    
    private init() {}
    
    /// Check if this is a reinstall (has existing CloudKit data)
    /// Returns true if CloudKit has been synced before and has historical data
    /// ✅ Checks both today's data (same-day reinstall) and previous days (different-day reinstall)
    private func isReinstall() -> Bool {
        // Check if CloudKit has been synced before
        let hasSynced = UserDefaults.standard.bool(forKey: cloudKitSyncKey)
        guard hasSynced else {
            // Never synced = fresh install
            return false
        }
        
        // If CloudKit was synced, check if there are any historical actions
        // This indicates data was restored from CloudKit (reinstall scenario)
        let historicalManager = HistoricalHealthDataManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // ✅ Check today's data first (catches same-day reinstall)
        let todayActions = historicalManager.getHealthActions(for: today)
        if !todayActions.isEmpty {
            AppLogger.info("[AUTO_LOG] Detected reinstall - found \(todayActions.count) actions for today", category: .health)
            return true
        }
        
        // Check last 7 days for any stored actions (excluding today)
        for dayOffset in 1..<8 {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let dayStart = calendar.startOfDay(for: date)
            let actions = historicalManager.getHealthActions(for: dayStart)
            
            // If we find any actions from previous days, this is a reinstall
            if !actions.isEmpty {
                AppLogger.info("[AUTO_LOG] Detected reinstall - found \(actions.count) historical actions from \(dayOffset) days ago", category: .health)
                return true
            }
        }
        
        // CloudKit synced but no historical data = fresh install (first time syncing)
        return false
    }
    
    /// Check if we should auto-log activities today based on onboarding settings
    /// Returns true if activities should be auto-logged (first day after onboarding)
    func shouldAutoLogToday() -> Bool {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Check if we've already auto-logged today
        if let lastAutoLoggedDate = UserDefaults.standard.object(forKey: autoLoggedDateKey) as? Date {
            let lastDate = calendar.startOfDay(for: lastAutoLoggedDate)
            if calendar.isDate(lastDate, inSameDayAs: today) {
                // Already auto-logged today
                return false
            }
        }
        
        // Check if onboarding was completed
        guard UserPreferencesManager.shared.hasCompletedOnboarding else {
            return false
        }
        
        // Check if onboarding was completed today or yesterday
        if let completionDate = UserPreferencesManager.shared.onboardingCompletionDate {
            let completionDay = calendar.startOfDay(for: completionDate)
            let daysSinceCompletion = calendar.dateComponents([.day], from: completionDay, to: today).day ?? 0
            
            // Auto-log on the day of completion or the day after
            return daysSinceCompletion <= 1
        }
        
        return false
    }
    
    /// Auto-log activities based on onboarding settings
    /// Returns a set of activity types that were auto-logged
    /// ✅ FIX: Only auto-logs on first install, not reinstall. Waits for CloudKit sync first.
    @MainActor
    func autoLogActivitiesIfNeeded() async -> Set<AutoLoggedActivityType> {
        guard shouldAutoLogToday() else {
            return []
        }
        
        // ✅ FIX: Wait for CloudKit sync to complete before checking
        // CloudKit sync happens 2 seconds after app launch, so we need to wait
        AppLogger.info("[AUTO_LOG] Waiting for CloudKit sync before checking for existing data...", category: .health)
        await HistoricalHealthDataManager.shared.manualSyncWithCloudKit()
        
        // ✅ FIX: Check if this is a reinstall (has historical CloudKit data)
        // Only auto-log on first install, not reinstall
        if isReinstall() {
            AppLogger.info("[AUTO_LOG] ⚠️ Detected app reinstall with existing CloudKit data - skipping auto-logging", category: .health)
            return []
        }
        
        // ✅ First install detected - proceed with auto-logging
        AppLogger.info("[AUTO_LOG] ✅ First install detected - proceeding with auto-logging", category: .health)
        
        var autoLoggedTypes: Set<AutoLoggedActivityType> = []
        
        // Load onboarding data
        let report = await OnboardingHealthReportGenerator.shared.generateReport()
        
        // Create minimal report if none exists (for auto-logging, we only need basic structure)
        let reportForLoading: OnboardingHealthReport
        if let existingReport = report {
            reportForLoading = existingReport
        } else {
            // Create minimal report with default values
            reportForLoading = OnboardingHealthReport(
                sleepAnalysis: SleepAnalysis(
                    averageHours: 7.0,
                    consistency: 0.5,
                    quality: "moderate",
                    sleepContinuityPercent: nil,
                    recommendations: []
                ),
                lightExposureAnalysis: LightExposureAnalysis(
                    averageMorningMinutes: 15.0,
                    quality: "moderate",
                    consistency: 0.5,
                    recommendations: []
                ),
                postMealAnalysis: PostMealActivityAnalysis(
                    averageStepRatio: 0.5,
                    dominantBehavior: .neutral,
                    activeMealCount: 0,
                    recommendations: []
                ),
                exerciseAnalysis: ExerciseAnalysis(
                    weeklyFrequency: 0,
                    averageIntensity: "light",
                    recommendations: []
                ),
                suggestions: []
            )
        }
        
        guard let onboardingData = OnboardingHealthData.loadFromUserDefaults(report: reportForLoading) else {
            AppLogger.info("[AUTO_LOG] No onboarding data found, skipping auto-logging", category: .health)
            return []
        }
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let currentHour = calendar.component(.hour, from: Date())
        
        // 1. Auto-log coffee if user drinks coffee and hasn't logged any today
        if onboardingData.hasCoffee && CoffeeManager.shared.getTodayCoffeeCount() == 0 {
            if let firstCoffeeTime = onboardingData.firstCoffeeTime {
                let coffeeHour = calendar.component(.hour, from: firstCoffeeTime)
                let coffeeMinute = calendar.component(.minute, from: firstCoffeeTime)
                
                // Only auto-log if coffee time has passed today
                if let coffeeDate = calendar.date(bySettingHour: coffeeHour, minute: coffeeMinute, second: 0, of: today),
                   coffeeDate <= Date() {
                    CoffeeManager.shared.logCoffee(timestamp: coffeeDate)
                    autoLoggedTypes.insert(.coffee)
                    AppLogger.info("[AUTO_LOG] ✅ Auto-logged coffee at \(DateFormatterCache.shortTime.string(from: coffeeDate))", category: .health)
                    
                    // Log additional coffees if user has multiple cups
                    if onboardingData.numberOfCups > 1, let lastCoffeeTime = onboardingData.lastCoffeeTime {
                        let lastCoffeeHour = calendar.component(.hour, from: lastCoffeeTime)
                        let lastCoffeeMinute = calendar.component(.minute, from: lastCoffeeTime)
                        
                        if let lastCoffeeDate = calendar.date(bySettingHour: lastCoffeeHour, minute: lastCoffeeMinute, second: 0, of: today),
                           lastCoffeeDate <= Date() && lastCoffeeDate > coffeeDate {
                            CoffeeManager.shared.logCoffee(timestamp: lastCoffeeDate)
                            AppLogger.info("[AUTO_LOG] ✅ Auto-logged afternoon coffee at \(DateFormatterCache.shortTime.string(from: lastCoffeeDate))", category: .health)
                        }
                    }
                }
            }
        }
        
        // 2. Auto-log meals if user hasn't logged any today
        if MealTrackingManager.shared.todaysMeals.isEmpty {
            // Breakfast
            let breakfastHour = calendar.component(.hour, from: onboardingData.breakfastTime)
            let breakfastMinute = calendar.component(.minute, from: onboardingData.breakfastTime)
            if let breakfastDate = calendar.date(bySettingHour: breakfastHour, minute: breakfastMinute, second: 0, of: today),
               breakfastDate <= Date() {
                do {
                    try await MealTrackingManager.shared.recordMeal(
                        quality: onboardingData.mealQuality,
                        size: .medium,
                        method: .defaultAssumption,
                        timestamp: breakfastDate
                    )
                    autoLoggedTypes.insert(.meal)
                    AppLogger.info("[AUTO_LOG] ✅ Auto-logged breakfast at \(DateFormatterCache.shortTime.string(from: breakfastDate))", category: .health)
                } catch {
                    AppLogger.error("[AUTO_LOG] ❌ Failed to auto-log breakfast: \(error)", category: .health)
                }
            }
            
            // Lunch
            let lunchHour = calendar.component(.hour, from: onboardingData.lunchTime)
            let lunchMinute = calendar.component(.minute, from: onboardingData.lunchTime)
            if let lunchDate = calendar.date(bySettingHour: lunchHour, minute: lunchMinute, second: 0, of: today),
               lunchDate <= Date() {
                do {
                    try await MealTrackingManager.shared.recordMeal(
                        quality: onboardingData.mealQuality,
                        size: .large,
                        method: .defaultAssumption,
                        timestamp: lunchDate
                    )
                    autoLoggedTypes.insert(.meal)
                    AppLogger.info("[AUTO_LOG] ✅ Auto-logged lunch at \(DateFormatterCache.shortTime.string(from: lunchDate))", category: .health)
                } catch {
                    AppLogger.error("[AUTO_LOG] ❌ Failed to auto-log lunch: \(error)", category: .health)
                }
            }
            
            // Dinner (only if it's past dinner time or close to it)
            let dinnerHour = calendar.component(.hour, from: onboardingData.dinnerTime)
            let dinnerMinute = calendar.component(.minute, from: onboardingData.dinnerTime)
            if let dinnerDate = calendar.date(bySettingHour: dinnerHour, minute: dinnerMinute, second: 0, of: today),
               dinnerDate <= Date() {
                do {
                    try await MealTrackingManager.shared.recordMeal(
                        quality: onboardingData.mealQuality,
                        size: .medium,
                        method: .defaultAssumption,
                        timestamp: dinnerDate
                    )
                    autoLoggedTypes.insert(.meal)
                    AppLogger.info("[AUTO_LOG] ✅ Auto-logged dinner at \(DateFormatterCache.shortTime.string(from: dinnerDate))", category: .health)
                } catch {
                    AppLogger.error("[AUTO_LOG] ❌ Failed to auto-log dinner: \(error)", category: .health)
                }
            }
        }
        
        // 3. Auto-log hydration if user has good hydration habits and hasn't logged much today
        if onboardingData.hasGoodHydrationHabits {
            let targetHydration = 2000 // ml per day
            let currentHydration = HydrationManager.shared.dailyTotal
            
            // If user has logged less than 50% of target, auto-log some hydration
            if currentHydration < targetHydration / 2 {
                // Distribute hydration throughout the day (8 logs of 250ml each)
                let hydrationInterval = 2.0 // hours between hydration logs
                let hydrationAmount = 250 // ml per log
                
                // Calculate how many hydration logs we should have by now
                let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
                let hoursSinceWake = max(0, currentHour - wakeHour)
                let expectedLogs = min(8, max(1, Int(Double(hoursSinceWake) / hydrationInterval)))
                
                // Check how many hydration logs exist today
                let todayLogs = HydrationManager.shared.hydrationLogs.filter { log in
                    calendar.isDate(log.timestamp, inSameDayAs: today)
                }
                
                // Auto-log missing hydration entries
                for i in 0..<expectedLogs {
                    let logHour = wakeHour + (i * Int(hydrationInterval))
                    if logHour <= currentHour {
                        if let logDate = calendar.date(bySettingHour: logHour, minute: 0, second: 0, of: today) {
                            // Check if we already have a log close to this time (within 1 hour)
                            let hasNearbyLog = todayLogs.contains { log in
                                abs(calendar.component(.hour, from: log.timestamp) - logHour) < 1
                            }
                            
                            if !hasNearbyLog {
                                HydrationManager.shared.logHydration(amount: hydrationAmount, timestamp: logDate)
                                autoLoggedTypes.insert(.hydration)
                                AppLogger.info("[AUTO_LOG] ✅ Auto-logged hydration at \(DateFormatterCache.shortTime.string(from: logDate))", category: .health)
                            }
                        }
                    }
                }
            }
        }
        
        // Mark that we've auto-logged today
        if !autoLoggedTypes.isEmpty {
            UserDefaults.standard.set(true, forKey: autoLoggedKey)
            UserDefaults.standard.set(today, forKey: autoLoggedDateKey)
            AppLogger.info("[AUTO_LOG] ✅ Auto-logged activities: \(autoLoggedTypes)", category: .health)
        }
        
        return autoLoggedTypes
    }
    
    /// Check if a specific activity type was auto-logged today
    func wasAutoLoggedToday(_ type: AutoLoggedActivityType) -> Bool {
        guard shouldAutoLogToday() else { return false }
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        guard let lastAutoLoggedDate = UserDefaults.standard.object(forKey: autoLoggedDateKey) as? Date else {
            return false
        }
        
        return calendar.isDate(lastAutoLoggedDate, inSameDayAs: today)
    }
}

/// Types of activities that can be auto-logged
enum AutoLoggedActivityType: String, CaseIterable {
    case coffee = "coffee"
    case meal = "meal"
    case hydration = "hydration"
}

