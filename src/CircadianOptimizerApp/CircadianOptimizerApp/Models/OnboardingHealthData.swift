import Foundation

// MARK: - Onboarding Health Data
/// Health habits data collected during onboarding for baseline energy profile generation

struct OnboardingHealthData: Codable {
    // Meal data - ✅ UPDATED: Separate times
    let mealQuality: Int // 1-5 scale from onboarding question (1=processed, 5=whole foods)
    let mealMacroFocus: MacroFocus?  // nil if loaded from legacy storage
    let mealIsProcessed: Bool        // default false
    let breakfastTime: Date  // ✅ NEW: Separate breakfast time
    let lunchTime: Date      // ✅ NEW: Separate lunch time
    let dinnerTime: Date     // ✅ NEW: Separate dinner time
    let practicesIntermittentFasting: Bool // ✅ NEW: IF status
    let postMealMovement: Bool // Whether user typically walks after meals (deprecated, kept for backward compatibility)
    
    // Coffee data - ✅ UPDATED: Number of cups and last time
    let numberOfCups: Int        // ✅ NEW: 1-10 cups per day
    let firstCoffeeTime: Date?    // Time of first coffee
    let lastCoffeeTime: Date?     // ✅ NEW: Time of last coffee (remove hasAfternoonCoffee)
    
    // Hydration data - ✅ UPDATED: Good habits only
    let hasGoodHydrationHabits: Bool // ✅ NEW: Replaces hydrationRegular
    
    // Exercise data (from HealthKit analysis)
    let weeklyExerciseFrequency: Int
    
    // Sleep data (from analysis)
    let averageSleepHours: Double
    let sleepQuality: String // "good", "moderate", "needs improvement"
    
    // Light exposure (from analysis)
    let averageMorningLightMinutes: Double
    
    // MARK: - Computed Properties
    
    var hasCoffee: Bool {
        return firstCoffeeTime != nil
    }
    
    // ✅ NEW: Helper to get meal times as array (for backward compatibility)
    var typicalMealTimes: [Date] {
        return [breakfastTime, lunchTime, dinnerTime]
    }
    
    // ✅ NEW: Calculate eating window start from meal times
    var eatingWindowStart: Date {
        return breakfastTime
    }
}

// MARK: - Default Values

extension OnboardingHealthData {
    /// Load onboarding health data from UserDefaults
    static func loadFromUserDefaults(report: OnboardingHealthReport) -> OnboardingHealthData? {
        // Try v2 first, then v1 for backward compatibility
        if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") {
            return loadFromUserDefaultsV2(healthHabitsData: healthHabitsData, report: report)
        } else if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v1") {
            return loadFromUserDefaultsV1(healthHabitsData: healthHabitsData, report: report)
        } else {
            AppLogger.info("[ONBOARDING] No health habits data found in UserDefaults", category: .general)
            return nil
        }
    }
    
    /// Load from v2 format
    private static func loadFromUserDefaultsV2(healthHabitsData: [String: Any], report: OnboardingHealthReport) -> OnboardingHealthData? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        // Load meal quality + new 3-input fields
        let mealQuality = healthHabitsData["mealQuality"] as? Int ?? 3
        let mealMacroFocusRaw = healthHabitsData["mealMacroFocus"] as? String
        let mealMacroFocus = mealMacroFocusRaw.flatMap { MacroFocus(rawValue: $0) }
        let mealIsProcessed = healthHabitsData["mealIsProcessed"] as? Bool ?? false

        // ✅ NEW: Load separate meal times
        let breakfastTime: Date
        if let breakfastTimestamp = healthHabitsData["breakfastTime"] as? TimeInterval {
            breakfastTime = Date(timeIntervalSince1970: breakfastTimestamp)
        } else {
            breakfastTime = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today
        }
        
        let lunchTime: Date
        if let lunchTimestamp = healthHabitsData["lunchTime"] as? TimeInterval {
            lunchTime = Date(timeIntervalSince1970: lunchTimestamp)
        } else {
            lunchTime = calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: today) ?? today
        }
        
        let dinnerTime: Date
        if let dinnerTimestamp = healthHabitsData["dinnerTime"] as? TimeInterval {
            dinnerTime = Date(timeIntervalSince1970: dinnerTimestamp)
        } else {
            dinnerTime = calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: today) ?? today
        }
        
        let practicesIF = healthHabitsData["practicesIntermittentFasting"] as? Bool ?? false
        let postMealMovement = healthHabitsData["postMealMovement"] as? Bool ?? false
        
        // ✅ NEW: Load coffee data (number of cups, first/last time)
        let numberOfCups = healthHabitsData["numberOfCups"] as? Int ?? 0
        let firstCoffeeTime: Date?
        if let firstTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
            firstCoffeeTime = Date(timeIntervalSince1970: firstTimestamp)
        } else {
            firstCoffeeTime = nil
        }
        let lastCoffeeTime: Date?
        if let lastTimestamp = healthHabitsData["lastCoffeeTime"] as? TimeInterval {
            lastCoffeeTime = Date(timeIntervalSince1970: lastTimestamp)
        } else {
            lastCoffeeTime = firstCoffeeTime
        }
        
        // ✅ NEW: Load hydration (good habits)
        let hasGoodHydrationHabits = healthHabitsData["hasGoodHydrationHabits"] as? Bool ?? true
        
        // ✅ NEW: Load manual exercise frequency (from DailyRhythmView), fallback to report analysis
        let manualExerciseFrequency = healthHabitsData["weeklyExerciseFrequency"] as? Int
        let exerciseFrequency = manualExerciseFrequency ?? report.exerciseAnalysis.weeklyFrequency
        
        // ✅ NEW: Calculate sleep hours from manual input if report has no data (no HealthKit)
        let sleepHours: Double
        let sleepQuality: String
        if report.sleepAnalysis.averageHours > 0 {
            // Use report data (from HealthKit analysis)
            sleepHours = report.sleepAnalysis.averageHours
            sleepQuality = report.sleepAnalysis.quality
        } else {
            // No HealthKit data - calculate from manual sleep schedule
            let prefs = UserPreferencesManager.shared
            sleepHours = prefs.hoursOfSleep
            // Determine quality based on hours
            if sleepHours >= 7.0 && sleepHours <= 9.0 {
                sleepQuality = "good"
            } else if sleepHours >= 6.0 && sleepHours <= 10.0 {
                sleepQuality = "moderate"
            } else {
                sleepQuality = "needs improvement"
            }
        }
        
        return OnboardingHealthData(
            mealQuality: mealQuality,
            mealMacroFocus: mealMacroFocus,
            mealIsProcessed: mealIsProcessed,
            breakfastTime: breakfastTime,
            lunchTime: lunchTime,
            dinnerTime: dinnerTime,
            practicesIntermittentFasting: practicesIF,
            postMealMovement: postMealMovement,
            numberOfCups: numberOfCups,
            firstCoffeeTime: firstCoffeeTime,
            lastCoffeeTime: lastCoffeeTime,
            hasGoodHydrationHabits: hasGoodHydrationHabits,
            weeklyExerciseFrequency: exerciseFrequency,
            averageSleepHours: sleepHours,
            sleepQuality: sleepQuality,
            averageMorningLightMinutes: report.lightExposureAnalysis.averageMorningMinutes
        )
    }

    /// Load from v1 format (backward compatibility)
    private static func loadFromUserDefaultsV1(healthHabitsData: [String: Any], report: OnboardingHealthReport) -> OnboardingHealthData? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        let mealQuality = healthHabitsData["mealQuality"] as? Int ?? 3
        let breakfastTime = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today
        let lunchTime = calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: today) ?? today
        let dinnerTime = calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: today) ?? today
        
        let postMealMovement = healthHabitsData["postMealMovement"] as? Bool ?? false
        
        let hasCoffee = healthHabitsData["hasCoffee"] as? Bool ?? false
        let firstCoffeeTime: Date?
        if hasCoffee, let coffeeTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
            firstCoffeeTime = Date(timeIntervalSince1970: coffeeTimestamp)
        } else {
            firstCoffeeTime = nil
        }
        
        // Infer number of cups from hasAfternoonCoffee
        let hasAfternoonCoffee = healthHabitsData["hasAfternoonCoffee"] as? Bool ?? false
        let numberOfCups = hasCoffee ? (hasAfternoonCoffee ? 2 : 1) : 0
        let lastCoffeeTime = hasAfternoonCoffee ? calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) : firstCoffeeTime
        
        let hydrationRegular = healthHabitsData["hydrationRegular"] as? Bool ?? true
        
        // ✅ NEW: Load manual exercise frequency if available (v1 didn't have this, so use report)
        let exerciseFrequency = report.exerciseAnalysis.weeklyFrequency
        
        return OnboardingHealthData(
            mealQuality: mealQuality,
            mealMacroFocus: nil,  // v1 didn't have MacroFocus
            mealIsProcessed: false,
            breakfastTime: breakfastTime,
            lunchTime: lunchTime,
            dinnerTime: dinnerTime,
            practicesIntermittentFasting: false, // v1 didn't have IF
            postMealMovement: postMealMovement,
            numberOfCups: numberOfCups,
            firstCoffeeTime: firstCoffeeTime,
            lastCoffeeTime: lastCoffeeTime,
            hasGoodHydrationHabits: hydrationRegular,
            weeklyExerciseFrequency: exerciseFrequency,
            averageSleepHours: report.sleepAnalysis.averageHours,
            sleepQuality: report.sleepAnalysis.quality,
            averageMorningLightMinutes: report.lightExposureAnalysis.averageMorningMinutes
        )
    }
    
    /// Create default onboarding health data (used if questions not answered)
    static func `default`(
        report: OnboardingHealthReport
    ) -> OnboardingHealthData {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        // Default meal times: breakfast 1h after wake, lunch 6h after wake, dinner 12h after wake
        let breakfastTime = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) ?? today
        let lunchTime = calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: today) ?? today
        let dinnerTime = calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: today) ?? today
        
        // Default coffee: 2 hours after wake
        let coffeeTime = calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: 0, second: 0, of: today)
        
        return OnboardingHealthData(
            mealQuality: 3, // Default to moderate
            mealMacroFocus: .balanced,
            mealIsProcessed: false,
            breakfastTime: breakfastTime,
            lunchTime: lunchTime,
            dinnerTime: dinnerTime,
            practicesIntermittentFasting: false,
            postMealMovement: false,
            numberOfCups: 1,
            firstCoffeeTime: coffeeTime,
            lastCoffeeTime: coffeeTime,
            hasGoodHydrationHabits: true,
            weeklyExerciseFrequency: report.exerciseAnalysis.weeklyFrequency,
            averageSleepHours: report.sleepAnalysis.averageHours,
            sleepQuality: report.sleepAnalysis.quality,
            averageMorningLightMinutes: report.lightExposureAnalysis.averageMorningMinutes
        )
    }
}

