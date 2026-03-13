//
//  DailyRhythmView.swift
//  CircadianOptimizerApp
//
//  Combined daily rhythm setup with swipeable cards for hydration, coffee, meals, sleep, and exercise
//

import SwiftUI
import HealthKit

// MARK: - Daily Rhythm View
struct DailyRhythmView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var currentCard: Int = 0
    @State private var showingConfirmation: Bool = false
    
    // Card data states
    @State private var hasGoodHydrationHabits: Bool = true
    @State private var hasCoffee: Bool = true
    @State private var numberOfCups: Int = 2
    @State private var firstCoffeeTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var lastCoffeeTime: Date = {
        let calendar = Calendar.current
        return calendar.date(bySettingHour: 14, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var showingFirstTimePicker = false
    @State private var showingLastTimePicker = false
    
    @State private var mealMacroFocus: MacroFocus = .balanced
    @State private var mealIsProcessed: Bool = false
    @State private var breakfastTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var lunchTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var dinnerTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var showingBreakfastPicker = false
    @State private var showingLunchPicker = false
    @State private var showingDinnerPicker = false
    @State private var skipBreakfast = false
    @State private var skipLunch = false
    @State private var skipDinner = false
    @State private var doesPostMealWalk = false
    
    @State private var wakeTime: Date
    @State private var sleepTime: Date
    
    @State private var workStartTime: Date
    @State private var workEndTime: Date
    
    @State private var weeklyExerciseFrequency: Int = 0
    @State private var preferredWorkoutHour: Int = 8
    
    // HealthKit pre-population tracking
    @State private var sleepPrePopulated: Bool = false
    @State private var exercisePrePopulated: Bool = false

    // Cycle tracking
    @State private var cycleTrackingEnabled: Bool = false
    @State private var lastPeriodStartDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var showingCycleDatePicker = false

    private let calendar = Calendar.current
    private var totalCards: Int {
        userPreferences.biologicalSex == "female" ? 8 : 7
    }
    
    init(onNext: @escaping () -> Void, onBack: @escaping () -> Void) {
        self.onNext = onNext
        self.onBack = onBack
        
        let manager = UserPreferencesManager.shared
        _wakeTime = State(initialValue: manager.wakeTime)
        _sleepTime = State(initialValue: manager.sleepTime)
        _workStartTime = State(initialValue: manager.workStartTime)
        _workEndTime = State(initialValue: manager.workEndTime)
    }
    
    var body: some View {
        ZStack {
        VStack(spacing: 24) {
            // Header
            HStack {
                Button(action: onBack) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 40, height: 40)
                        .shadow(radius: 4)
                        .overlay(
                            Image(systemName: "chevron.left")
                                .foregroundColor(.primary)
                        )
                }
                Spacer()
            }
            .padding(.horizontal)
            
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Your daily rhythm")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Swipe through to set your preferences")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            
            // Page indicators
            HStack(spacing: 8) {
                ForEach(0..<totalCards) { index in
                    Capsule()
                        .fill(currentCard == index ? Color.purple : Color.gray.opacity(0.3))
                        .frame(width: currentCard == index ? 32 : 8, height: 8)
                        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: currentCard)
                }
            }
            .padding(.vertical)
            
            // Cards
            TabView(selection: $currentCard) {
                HydrationCard(hasGoodHydrationHabits: $hasGoodHydrationHabits)
                    .tag(0)
                
                CoffeeCard(
                    hasCoffee: $hasCoffee,
                    numberOfCups: $numberOfCups,
                    firstCoffeeTime: $firstCoffeeTime,
                    lastCoffeeTime: $lastCoffeeTime,
                    showingFirstTimePicker: $showingFirstTimePicker,
                    showingLastTimePicker: $showingLastTimePicker
                )
                .tag(1)
                
                MealsCard(
                    mealMacroFocus: $mealMacroFocus,
                    mealIsProcessed: $mealIsProcessed,
                    breakfastTime: $breakfastTime,
                    lunchTime: $lunchTime,
                    dinnerTime: $dinnerTime,
                    showingBreakfastPicker: $showingBreakfastPicker,
                    showingLunchPicker: $showingLunchPicker,
                    showingDinnerPicker: $showingDinnerPicker,
                    skipBreakfast: $skipBreakfast,
                    skipLunch: $skipLunch,
                    skipDinner: $skipDinner,
                    doesPostMealWalk: $doesPostMealWalk
                )
                .tag(2)
                
                SleepCard(
                    wakeTime: $wakeTime,
                    sleepTime: $sleepTime,
                    prePopulated: $sleepPrePopulated
                )
                .tag(3)
                
                WorkHoursCard(workStartTime: $workStartTime, workEndTime: $workEndTime)
                    .tag(4)
                
                ExerciseCard(
                    weeklyExerciseFrequency: $weeklyExerciseFrequency,
                    preferredWorkoutHour: $preferredWorkoutHour,
                    prePopulated: $exercisePrePopulated
                )
                .tag(5)
                
                DaylightEducationCard()
                    .tag(6)

                if userPreferences.biologicalSex == "female" {
                    CycleCard(
                        cycleTrackingEnabled: $cycleTrackingEnabled,
                        lastPeriodStartDate: $lastPeriodStartDate,
                        showingCycleDatePicker: $showingCycleDatePicker
                    )
                    .tag(7)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentCard)
            
            // Navigation buttons
            HStack(spacing: 12) {
                if currentCard > 0 {
                    Button(action: {
                        withAnimation {
                            currentCard -= 1
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        Text("Previous")
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(16)
                    }
                }
                
                Button(action: {
                    if currentCard < totalCards - 1 {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                            showingConfirmation = true
                        }
                        HapticManager.shared.notification(type: .success)
                        // overlay stays until user taps Edit or All set →
                    } else {
                        saveAllData()
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }
                }) {
                    Text(currentCard < totalCards - 1 ? "Next Card" : "Continue")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            LinearGradient(
                                colors: [Color.primaryRed, Color.blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(16)
                        .shadow(radius: 8)
                }
            }
            .padding(.horizontal)
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .sheet(isPresented: $showingFirstTimePicker) {
            CoffeeTimePickerSheet(
                selectedTime: $firstCoffeeTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingLastTimePicker) {
            CoffeeTimePickerSheet(
                selectedTime: $lastCoffeeTime,
                title: "Last Coffee Time",
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingBreakfastPicker) {
            MealTimePickerSheet(
                title: "Breakfast Time",
                selectedTime: $breakfastTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingLunchPicker) {
            MealTimePickerSheet(
                title: "Lunch Time",
                selectedTime: $lunchTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingDinnerPicker) {
            MealTimePickerSheet(
                title: "Dinner Time",
                selectedTime: $dinnerTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .onAppear {
            loadExistingData()
        }

        // Confirmation overlay
        if showingConfirmation {
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .transition(.opacity)

            CardConfirmationOverlay(
                card: currentCard,
                biologicalSex: userPreferences.biologicalSex,
                hasGoodHydrationHabits: hasGoodHydrationHabits,
                hasCoffee: hasCoffee,
                numberOfCups: numberOfCups,
                firstCoffeeTime: firstCoffeeTime,
                lastCoffeeTime: lastCoffeeTime,
                mealMacroFocus: mealMacroFocus,
                mealIsProcessed: mealIsProcessed,
                breakfastTime: breakfastTime,
                lunchTime: lunchTime,
                dinnerTime: dinnerTime,
                wakeTime: wakeTime,
                sleepTime: sleepTime,
                workStartTime: workStartTime,
                workEndTime: workEndTime,
                weeklyExerciseFrequency: weeklyExerciseFrequency,
                preferredWorkoutHour: preferredWorkoutHour,
                cycleTrackingEnabled: cycleTrackingEnabled,
                skipBreakfast: skipBreakfast,
                skipLunch: skipLunch,
                skipDinner: skipDinner,
                doesPostMealWalk: doesPostMealWalk,
                onConfirm: { advanceNow() },
                onEdit:    { dismissOverlay() }
            )
            .transition(.scale(scale: 0.85).combined(with: .opacity))
        }
        } // end ZStack
    }

    private func advanceNow() {
        guard showingConfirmation else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            showingConfirmation = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation { currentCard += 1 }
            HapticManager.shared.impact(style: .light)
        }
    }

    private func dismissOverlay() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            showingConfirmation = false
        }
    }

    // MARK: - Data Management
    
    private func saveAllData() {
        var healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") ?? [:]
        healthHabitsData["hasGoodHydrationHabits"] = hasGoodHydrationHabits
        
        healthHabitsData["hasCoffee"] = hasCoffee
        if hasCoffee {
            healthHabitsData["numberOfCups"] = numberOfCups
            healthHabitsData["firstCoffeeTime"] = firstCoffeeTime.timeIntervalSince1970
            if numberOfCups > 1 {
                healthHabitsData["lastCoffeeTime"] = lastCoffeeTime.timeIntervalSince1970
            } else {
                healthHabitsData["lastCoffeeTime"] = firstCoffeeTime.timeIntervalSince1970
            }
        } else {
            healthHabitsData["numberOfCups"] = 0
            healthHabitsData["firstCoffeeTime"] = nil
            healthHabitsData["lastCoffeeTime"] = nil
        }
        
        healthHabitsData["mealMacroFocus"] = mealMacroFocus.rawValue
        healthHabitsData["mealIsProcessed"] = mealIsProcessed
        healthHabitsData["mealQuality"] = derivedMealQuality(mealMacroFocus, mealIsProcessed)
        healthHabitsData["skipBreakfast"] = skipBreakfast
        healthHabitsData["skipLunch"] = skipLunch
        healthHabitsData["skipDinner"] = skipDinner
        healthHabitsData["postMealMovement"] = doesPostMealWalk
        healthHabitsData["breakfastTime"] = skipBreakfast ? nil : breakfastTime.timeIntervalSince1970
        healthHabitsData["lunchTime"] = skipLunch ? nil : lunchTime.timeIntervalSince1970
        healthHabitsData["dinnerTime"] = skipDinner ? nil : dinnerTime.timeIntervalSince1970
        
        healthHabitsData["weeklyExerciseFrequency"] = weeklyExerciseFrequency
        healthHabitsData["preferredWorkoutHour"] = preferredWorkoutHour
        
        healthHabitsData["workStartTime"] = workStartTime.timeIntervalSince1970
        healthHabitsData["workEndTime"] = workEndTime.timeIntervalSince1970
        
        UserDefaults.standard.set(healthHabitsData, forKey: "onboardingHealthHabits.v2")
        
        userPreferences.wakeTime = wakeTime
        userPreferences.sleepTime = sleepTime
        userPreferences.workStartTime = workStartTime
        userPreferences.workEndTime = workEndTime
        userPreferences.cycleTrackingEnabled = cycleTrackingEnabled
        if cycleTrackingEnabled {
            userPreferences.lastPeriodStartDate = lastPeriodStartDate
        }
        userPreferences.saveEssentialData()

        AppLogger.info("[ONBOARDING] Saved all daily rhythm data", category: .general)
    }
    
    private func loadExistingData() {
        // First, try to pre-populate from HealthKit analysis (from previous HealthKit permission step)
        loadHealthKitPrePopulation()
        
        if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") {
            hasGoodHydrationHabits = healthHabitsData["hasGoodHydrationHabits"] as? Bool ?? true
            hasCoffee = healthHabitsData["hasCoffee"] as? Bool ?? true
            numberOfCups = healthHabitsData["numberOfCups"] as? Int ?? 2
            if let firstTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
                firstCoffeeTime = Date(timeIntervalSince1970: firstTimestamp)
            }
            if let lastTimestamp = healthHabitsData["lastCoffeeTime"] as? TimeInterval {
                lastCoffeeTime = Date(timeIntervalSince1970: lastTimestamp)
            }
            if let macroFocusRaw = healthHabitsData["mealMacroFocus"] as? String,
               let focus = MacroFocus(rawValue: macroFocusRaw) {
                mealMacroFocus = focus
            } else if let qualityValue = healthHabitsData["mealQuality"] as? Int {
                mealMacroFocus = legacyMacroFocus(from: qualityValue)
            }
            mealIsProcessed = healthHabitsData["mealIsProcessed"] as? Bool ?? false
            skipBreakfast = healthHabitsData["skipBreakfast"] as? Bool ?? false
            skipLunch = healthHabitsData["skipLunch"] as? Bool ?? false
            skipDinner = healthHabitsData["skipDinner"] as? Bool ?? false
            doesPostMealWalk = healthHabitsData["postMealMovement"] as? Bool ?? false
            if let breakfastTimestamp = healthHabitsData["breakfastTime"] as? TimeInterval {
                breakfastTime = Date(timeIntervalSince1970: breakfastTimestamp)
            }
            if let lunchTimestamp = healthHabitsData["lunchTime"] as? TimeInterval {
                lunchTime = Date(timeIntervalSince1970: lunchTimestamp)
            }
            if let dinnerTimestamp = healthHabitsData["dinnerTime"] as? TimeInterval {
                dinnerTime = Date(timeIntervalSince1970: dinnerTimestamp)
            }
            weeklyExerciseFrequency = healthHabitsData["weeklyExerciseFrequency"] as? Int ?? weeklyExerciseFrequency
            preferredWorkoutHour = healthHabitsData["preferredWorkoutHour"] as? Int ?? preferredWorkoutHour
            if let startTimeTimestamp = healthHabitsData["workStartTime"] as? TimeInterval {
                workStartTime = Date(timeIntervalSince1970: startTimeTimestamp)
            }
            if let endTimeTimestamp = healthHabitsData["workEndTime"] as? TimeInterval {
                workEndTime = Date(timeIntervalSince1970: endTimeTimestamp)
            }
        } else if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v1") {
            hasGoodHydrationHabits = healthHabitsData["hydrationRegular"] as? Bool ?? true
            hasCoffee = healthHabitsData["hasCoffee"] as? Bool ?? true
            let hasAfternoonCoffee = healthHabitsData["hasAfternoonCoffee"] as? Bool ?? false
            numberOfCups = hasCoffee ? (hasAfternoonCoffee ? 2 : 1) : 0
            if hasCoffee, let firstTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
                firstCoffeeTime = Date(timeIntervalSince1970: firstTimestamp)
                if hasAfternoonCoffee {
                    lastCoffeeTime = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: Date()) ?? firstCoffeeTime
                } else {
                    lastCoffeeTime = firstCoffeeTime
                }
            }
            if let qualityValue = healthHabitsData["mealQuality"] as? Int {
                mealMacroFocus = legacyMacroFocus(from: qualityValue)
            }
        }

        // Load cycle tracking state from UserPreferences
        cycleTrackingEnabled = userPreferences.cycleTrackingEnabled
        if let d = userPreferences.lastPeriodStartDate {
            lastPeriodStartDate = d
        }
    }

    // MARK: - Meal Quality Helpers

    /// Derive legacy 1-5 quality score from new 3-input model (for backward-compat storage)
    private func derivedMealQuality(_ focus: MacroFocus, _ processed: Bool) -> Int {
        switch (focus, processed) {
        case (.protein, false):  return 5
        case (.balanced, false): return 4
        case (.carb, false):     return 3
        case (.protein, true):   return 3
        case (.balanced, true):  return 2
        case (.carb, true):      return 1
        }
    }

    /// Map legacy quality score to nearest MacroFocus (for loading old data)
    private func legacyMacroFocus(from quality: Int) -> MacroFocus {
        switch quality {
        case 4...5: return .protein
        case 3:     return .balanced
        default:    return .carb
        }
    }

    /// Load HealthKit 30-day analysis results to pre-populate sleep and exercise fields
    private func loadHealthKitPrePopulation() {
        guard let analysis = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") else { return }
        
        // Pre-populate sleep times
        if analysis["sleepHasData"] as? Bool == true {
            if let wakeTimestamp = analysis["sleepAvgWakeTime"] as? TimeInterval {
                let avgWake = Date(timeIntervalSince1970: wakeTimestamp)
                let hour = calendar.component(.hour, from: avgWake)
                let minute = calendar.component(.minute, from: avgWake)
                if let newWake = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) {
                    wakeTime = newWake
                    sleepPrePopulated = true
                }
            }
            if let bedTimestamp = analysis["sleepAvgBedtime"] as? TimeInterval {
                let avgBed = Date(timeIntervalSince1970: bedTimestamp)
                let hour = calendar.component(.hour, from: avgBed)
                let minute = calendar.component(.minute, from: avgBed)
                if let newSleep = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) {
                    sleepTime = newSleep
                    sleepPrePopulated = true
                }
            }
            AppLogger.info("[ONBOARDING] Pre-populated sleep from HealthKit", category: .general)
        }
        
        // Pre-populate exercise frequency and timing
        if analysis["exerciseHasData"] as? Bool == true {
            if let avgPerWeek = analysis["exerciseAvgWorkoutsPerWeek"] as? Double {
                weeklyExerciseFrequency = Self.mapWorkoutsToFrequency(avgPerWeek)
                exercisePrePopulated = true
            }
            if let avgHour = analysis["exerciseAvgWorkoutHour"] as? Int {
                preferredWorkoutHour = avgHour
            }
            AppLogger.info("[ONBOARDING] Pre-populated exercise from HealthKit: freq=\(weeklyExerciseFrequency), hour=\(preferredWorkoutHour)", category: .general)
        }
    }
    
    /// Map a floating-point workouts-per-week value to the nearest picker option
    static func mapWorkoutsToFrequency(_ avg: Double) -> Int {
        if avg < 0.5 { return 0 }
        if avg < 2.0 { return 1 }
        if avg < 4.0 { return 3 }
        if avg < 6.0 { return 5 }
        return 7
    }
}

// MARK: - Card Confirmation Overlay
private struct CardConfirmationOverlay: View {
    let card: Int
    let biologicalSex: String
    let hasGoodHydrationHabits: Bool
    let hasCoffee: Bool
    let numberOfCups: Int
    let firstCoffeeTime: Date
    let lastCoffeeTime: Date
    let mealMacroFocus: MacroFocus
    let mealIsProcessed: Bool
    let breakfastTime: Date
    let lunchTime: Date
    let dinnerTime: Date
    let wakeTime: Date
    let sleepTime: Date
    let workStartTime: Date
    let workEndTime: Date
    let weeklyExerciseFrequency: Int
    let preferredWorkoutHour: Int
    let cycleTrackingEnabled: Bool
    let skipBreakfast: Bool
    let skipLunch: Bool
    let skipDinner: Bool
    let doesPostMealWalk: Bool
    let onConfirm: () -> Void
    let onEdit: () -> Void
    @State private var showSleepQualityInfo = false

    private var healthKitExtras: (deepSleepPct: Double?, remSleepPct: Double?, continuityPct: Double?, moderateMins: Double, vigorousMins: Double) {
        let d = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
        return (
            deepSleepPct: d["sleepDeepPercent"] as? Double,
            remSleepPct:  d["sleepREMPercent"]  as? Double,
            continuityPct: d["sleepContinuityPercent"] as? Double,
            moderateMins: d["exerciseModerateMinutes"] as? Double ?? 0,
            vigorousMins: d["exerciseVigorousMinutes"] as? Double ?? 0
        )
    }

    private func fmt(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private func sleepDuration() -> String {
        let cal = Calendar.current
        let s = cal.dateComponents([.hour, .minute], from: sleepTime)
        let w = cal.dateComponents([.hour, .minute], from: wakeTime)
        var mins = (w.hour ?? 0) * 60 + (w.minute ?? 0) - (s.hour ?? 0) * 60 - (s.minute ?? 0)
        if mins <= 0 { mins += 24 * 60 }
        let h = mins / 60; let m = mins % 60
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    private func workDuration() -> String {
        let secs = abs(workEndTime.timeIntervalSince(workStartTime))
        let h = Int(secs / 3600); let m = Int(secs.truncatingRemainder(dividingBy: 3600) / 60)
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    private var workoutTimeLabel: String {
        let options = [(6, "Early Morning"), (9, "Morning"), (12, "Midday"),
                       (15, "Afternoon"), (18, "Evening"), (21, "Night")]
        return options.min(by: { abs($0.0 - preferredWorkoutHour) < abs($1.0 - preferredWorkoutHour) })?.1 ?? "Morning"
    }

    private var frequencyLabel: String {
        switch weeklyExerciseFrequency {
        case 0: return "No exercise"
        case 1: return "1–2×/week"
        case 3: return "3–4×/week"
        case 5: return "5–6×/week"
        case 7: return "Daily"
        default: return "\(weeklyExerciseFrequency)×/week"
        }
    }

    private var confirmationData: (emoji: String, title: String, tagline: String, lines: [String], statusComment: String) {
        switch card {
        case 0:
            let hydrationGoal: String
            let statusMsg: String
            if biologicalSex == "female" {
                hydrationGoal = "Women need around 2 L per day"
                statusMsg = hasGoodHydrationHabits
                    ? "Women need around 2 L per day — you're on the right track."
                    : "Women need around 2 L per day — small improvements here make a big difference."
            } else if biologicalSex == "male" {
                hydrationGoal = "Men need around 3 L per day"
                statusMsg = hasGoodHydrationHabits
                    ? "Men need around 3 L per day — you're on the right track."
                    : "Men need around 3 L per day — small improvements here make a big difference."
            } else {
                hydrationGoal = "Around 2.5 L per day"
                statusMsg = hasGoodHydrationHabits
                    ? "You're already ahead — hydration is one of the highest-leverage habits."
                    : "Small improvements in hydration make a surprisingly big difference in energy."
            }
            return ("💧", "Hydration",
                    "Hydration is the foundation of steady energy.",
                    [hasGoodHydrationHabits ? "Good habits" : "Needs work", hydrationGoal],
                    statusMsg)

        case 1:
            if !hasCoffee {
                return ("☕", "Coffee",
                        "Timed well, caffeine becomes a superpower.",
                        ["No coffee"],
                        "Caffeine-free is a powerful choice for stable, crash-free energy.")
            }
            let wakeHour = Calendar.current.component(.hour, from: wakeTime)
            let firstHour = Calendar.current.component(.hour, from: firstCoffeeTime)
            let lastHour  = Calendar.current.component(.hour, from: lastCoffeeTime)
            let minutesAfterWake = (firstHour - wakeHour) * 60 + Calendar.current.component(.minute, from: firstCoffeeTime) - Calendar.current.component(.minute, from: wakeTime)
            let statusMsg: String
            if numberOfCups == 1 {
                statusMsg = minutesAfterWake >= 90
                    ? "Perfect timing — you're working with your cortisol, not against it."
                    : "Try waiting 90 min after waking for an even better caffeine effect."
            } else {
                statusMsg = lastHour < 14
                    ? "Good cutoff time — this protects your sleep quality."
                    : "Moving your last cup a bit earlier could noticeably improve your sleep."
            }
            let lines: [String]
            if numberOfCups == 1 {
                lines = ["1 cup · first at \(fmt(firstCoffeeTime))"]
            } else {
                lines = ["\(numberOfCups) cups · first at \(fmt(firstCoffeeTime)) · last at \(fmt(lastCoffeeTime))"]
            }
            return ("☕", "Coffee",
                    "Timed well, caffeine becomes a superpower.",
                    lines, statusMsg)

        case 2:
            let firstMealTime = skipBreakfast ? lunchTime : breakfastTime
            let lastMealTime  = skipDinner    ? lunchTime : dinnerTime
            let breakfastHour = Double(Calendar.current.component(.hour, from: firstMealTime)) + Double(Calendar.current.component(.minute, from: firstMealTime)) / 60
            let dinnerHour    = Double(Calendar.current.component(.hour, from: lastMealTime))  + Double(Calendar.current.component(.minute, from: lastMealTime))  / 60
            var window = dinnerHour - breakfastHour
            if window < 0 { window += 24 }
            let qualityGood = !mealIsProcessed && (mealMacroFocus == .balanced || mealMacroFocus == .protein)
            let windowTight = window <= 10
            let statusMsg: String
            switch (qualityGood, windowTight) {
            case (true, true):
                statusMsg = "Excellent habits — tight eating window and quality food choices are a powerful combination."
            case (true, false):
                statusMsg = "Great food choices. Moving dinner a bit earlier could improve your sleep further."
            case (false, true):
                statusMsg = "Tight eating window is a strong start. Whole foods would amplify the benefit."
            case (false, false):
                if window > 12 {
                    statusMsg = "Two easy wins here: earlier dinner and more whole foods would both lift your energy noticeably."
                } else {
                    statusMsg = "An earlier dinner and more whole foods could both lift your energy noticeably."
                }
            }
            let bfLine = skipBreakfast ? "Breakfast  —" : "Breakfast  \(fmt(breakfastTime))"
            let lnLine = skipLunch    ? "Lunch         —" : "Lunch         \(fmt(lunchTime))"
            let dnLine = skipDinner   ? "Dinner          —" : "Dinner          \(fmt(dinnerTime))"
            let walkLine = "Post-meal walk  \(doesPostMealWalk ? "✓ Yes" : "✗ No")"
            return ("🍽️", "Meals",
                    "Meal timing shapes your energy all day long.",
                    [
                        bfLine,
                        lnLine,
                        dnLine,
                        "\(mealMacroFocus.shortName)  ·  \(mealIsProcessed ? "Processed" : "Whole Foods")",
                        walkLine
                    ],
                    statusMsg)

        case 3:
            let cal = Calendar.current
            let sleepMins = { () -> Int in
                let s = cal.dateComponents([.hour, .minute], from: sleepTime)
                let w = cal.dateComponents([.hour, .minute], from: wakeTime)
                var m = (w.hour ?? 0) * 60 + (w.minute ?? 0) - (s.hour ?? 0) * 60 - (s.minute ?? 0)
                if m <= 0 { m += 24 * 60 }
                return m
            }()
            let sleepHours = Double(sleepMins) / 60
            let extras = healthKitExtras
            let deepPctInt = extras.deepSleepPct.map { Int($0.rounded()) }
            let statusMsg: String
            if sleepHours >= 7 && sleepHours <= 9 {
                if let q = deepPctInt, q >= 20 {
                    statusMsg = "You're already in the top tier — optimal sleep duration and excellent deep sleep quality."
                } else if let q = deepPctInt, q >= 15 {
                    statusMsg = "Solid sleep window and good quality. You're well set for peak daytime energy."
                } else {
                    statusMsg = "That's an excellent sleep window — right in the sweet spot."
                }
            } else if sleepHours < 6 {
                statusMsg = "More sleep would be the single biggest upgrade to your energy and focus."
            } else if sleepHours < 7 {
                statusMsg = "A bit more sleep here could noticeably sharpen your cognitive performance."
            } else {
                statusMsg = "Plenty of recovery time — your body appreciates the investment."
            }
            var sleepLines = ["Sleep \(fmt(sleepTime))  →  Wake \(fmt(wakeTime))  (\(sleepDuration()))"]
            if let pct = extras.deepSleepPct {
                let deepPct = Int(pct.rounded())
                let quality = deepPct >= 20 ? "Excellent" : deepPct >= 15 ? "Good" : deepPct >= 10 ? "Fair" : "Poor"
                if let remPct = extras.remSleepPct {
                    if let continuityPct = extras.continuityPct {
                        sleepLines.append("Sleep Quality: \(quality)  ·  Deep: \(deepPct)%  ·  REM: \(Int(remPct.rounded()))%  ·  Efficiency: \(Int((continuityPct * 100).rounded()))%")
                    } else {
                        sleepLines.append("Sleep Quality: \(quality)  ·  Deep: \(deepPct)%  ·  REM: \(Int(remPct.rounded()))%")
                    }
                } else {
                    if let continuityPct = extras.continuityPct {
                        sleepLines.append("Sleep Quality: \(quality)  ·  Deep Sleep: \(deepPct)%  ·  Efficiency: \(Int((continuityPct * 100).rounded()))%")
                    } else {
                        sleepLines.append("Sleep Quality: \(quality)  ·  Deep Sleep: \(deepPct)%")
                    }
                }
            } else if let continuityPct = extras.continuityPct {
                sleepLines.append("Sleep Efficiency: \(Int((continuityPct * 100).rounded()))%")
            }
            return ("🌙", "Sleep",
                    "Sleep is where real recovery happens.",
                    sleepLines,
                    statusMsg)

        case 4:
            let workSecs = abs(workEndTime.timeIntervalSince(workStartTime))
            let workHours = workSecs / 3600
            let statusMsg: String
            if workHours <= 6 {
                statusMsg = "A focused, efficient day — quality beats quantity every time."
            } else if workHours <= 9 {
                statusMsg = "A well-balanced schedule — there's room for recovery in your day."
            } else {
                statusMsg = "Long days add up — protecting your recovery time will pay off."
            }
            return ("💼", "Work Hours",
                    "Protecting your best hours starts with awareness.",
                    ["\(fmt(workStartTime)) – \(fmt(workEndTime))  (\(workDuration()))"],
                    statusMsg)

        case 5:
            let extras = healthKitExtras
            let whoEquivalent = extras.moderateMins + extras.vigorousMins * 2
            let hasHKData = extras.moderateMins > 0 || extras.vigorousMins > 0
            let statusMsg: String
            switch weeklyExerciseFrequency {
            case 0:
                statusMsg = "No worries — we'll meet you where you are and build from here."
            case 1:
                statusMsg = "Any regular movement is a strong start. You're building a real foundation."
            default:
                if hasHKData {
                    if whoEquivalent >= 300 {
                        statusMsg = "You're well above the recommended 150 min/week — impressive consistency. Protect your recovery days too."
                    } else if whoEquivalent >= 150 {
                        statusMsg = "You're already meeting the WHO's recommended 150 min/week. Solid foundation for circadian health."
                    } else if weeklyExerciseFrequency >= 5 {
                        statusMsg = "Impressive consistency. Just make sure recovery days are part of the plan."
                    } else {
                        statusMsg = "That's a solid routine — right in the sweet spot for circadian health."
                    }
                } else {
                    switch weeklyExerciseFrequency {
                    case 3:  statusMsg = "That's a solid routine — right in the sweet spot for circadian health."
                    case 5:  statusMsg = "Impressive consistency. Just make sure recovery days are part of the plan."
                    default: statusMsg = "Daily movement is powerful — listen to your body and protect rest days."
                    }
                }
            }
            var exerciseLines = ["\(frequencyLabel)  ·  \(workoutTimeLabel)"]
            if hasHKData {
                let modInt = Int(extras.moderateMins.rounded())
                let vigInt = Int(extras.vigorousMins.rounded())
                if vigInt > 0 {
                    exerciseLines.append("~\(modInt) min moderate  +  \(vigInt) min vigorous/week")
                } else {
                    exerciseLines.append("~\(modInt) min active/week")
                }
            }
            return ("🏋️", "Exercise",
                    "Movement is one of the best circadian anchors.",
                    exerciseLines,
                    statusMsg)

        case 6:
            let d = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
            let morningMins = d["daylightAvgMorningMinutes"] as? Double ?? 0
            var daylightLines: [String] = []
            var daylightStatus: String
            if morningMins > 0 {
                let minsInt = Int(morningMins.rounded())
                daylightLines.append("~\(minsInt) min morning light (last 30 days)")
                if morningMins >= 20 {
                    daylightStatus = "Great — you're already hitting the 20-min morning target. Consistency amplifies the benefit further."
                } else if morningMins >= 10 {
                    daylightStatus = "You're partway there. Nudging that morning light to 20–30 min will sharpen your energy peaks."
                } else {
                    daylightStatus = "Even a short walk outside right after waking is one of the highest-leverage habits you can build."
                }
            } else {
                daylightLines.append("Morning light is key!")
                daylightStatus = "Getting outside within an hour of waking is one of the highest-leverage habits you can build."
            }
            return ("☀️", "Daylight",
                    "Morning light sets your internal clock for the day.",
                    daylightLines,
                    daylightStatus)

        default:
            let statusMsg = cycleTrackingEnabled
                ? "Cycle data gives us a powerful lens into your natural energy rhythms."
                : "No problem at all — you can always enable cycle tracking later in settings."
            return ("🔄", "Cycle",
                    "Cycle patterns reveal powerful rhythms in your energy.",
                    [cycleTrackingEnabled ? "Tracking on" : "Tracking off"],
                    statusMsg)
        }
    }

    var body: some View {
        let data = confirmationData
        VStack(spacing: 16) {
            Text(data.emoji)
                .font(.system(size: 48))

            HStack(spacing: 6) {
                Text(data.title)
                    .font(.title2)
                    .fontWeight(.bold)
                Text("✓")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.green)
            }

            Text(data.tagline)
                .font(.subheadline)
                .italic()
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(data.lines.enumerated()), id: \.offset) { _, line in
                    if card == 3 && (line.contains("Sleep Quality:") || line.contains("Sleep Efficiency:")) {
                        HStack(alignment: .top, spacing: 6) {
                            Text(line)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Button(action: { showSleepQualityInfo = true }) {
                                Image(systemName: "info.circle")
                                    .foregroundColor(.indigo)
                                    .font(.subheadline)
                            }
                            .buttonStyle(.plain)
                            Spacer(minLength: 0)
                        }
                    } else {
                        Text(line)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                    }
                }
            }

            Divider()

            Text(data.statusComment)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(Color.purple)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                Button(action: onEdit) {
                    Text("Edit")
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.gray.opacity(0.15))
                        .cornerRadius(12)
                }
                Button(action: onConfirm) {
                    Text("All set →")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(LinearGradient(
                            colors: [Color.primaryRed, Color.blue],
                            startPoint: .leading, endPoint: .trailing
                        ))
                        .cornerRadius(12)
                }
            }
            .padding(.top, 4)
        }
        .padding(28)
        .background(.ultraThinMaterial)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 10)
        .padding(40)
        .sheet(isPresented: $showSleepQualityInfo) {
            SleepQualityInfoSheet()
        }
    }
}

// MARK: - Hydration Card
struct HydrationCard: View {
    @Binding var hasGoodHydrationHabits: Bool
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title
                VStack(spacing: 16) {
                    Text("💧")
                        .font(.system(size: 60))
                    
                    Text("Hydration")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Do you have good drinking habits?")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Options
                VStack(spacing: 12) {
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            hasGoodHydrationHabits = true
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Image(systemName: hasGoodHydrationHabits ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(hasGoodHydrationHabits ? .cyan : .gray)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Yes, I drink water regularly")
                                    .fontWeight(hasGoodHydrationHabits ? .semibold : .regular)
                                Text("Throughout the day")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .background(hasGoodHydrationHabits ? Color.cyan.opacity(0.1) : Color.clear)
                        .cornerRadius(12)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            hasGoodHydrationHabits = false
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Image(systemName: !hasGoodHydrationHabits ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(!hasGoodHydrationHabits ? .cyan : .gray)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("No, I struggle with hydration")
                                    .fontWeight(!hasGoodHydrationHabits ? .semibold : .regular)
                                Text("I often forget to drink water")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .background(!hasGoodHydrationHabits ? Color.cyan.opacity(0.1) : Color.clear)
                        .cornerRadius(12)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
    }
}

// MARK: - Coffee Card
struct CoffeeCard: View {
    @Binding var hasCoffee: Bool
    @Binding var numberOfCups: Int
    @Binding var firstCoffeeTime: Date
    @Binding var lastCoffeeTime: Date
    @Binding var showingFirstTimePicker: Bool
    @Binding var showingLastTimePicker: Bool
    
    private let calendar = Calendar.current
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title
                VStack(spacing: 16) {
                    Text("☕")
                        .font(.system(size: 60))
                    
                    Text("Coffee")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Do you drink coffee?")
                        .foregroundColor(.secondary)
                }
                
                // Yes/No toggle
                HStack {
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            hasCoffee = true
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Image(systemName: hasCoffee ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(hasCoffee ? .brown : .gray)
                            Text("Yes")
                                .fontWeight(hasCoffee ? .semibold : .regular)
                        }
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(hasCoffee ? Color.brown.opacity(0.1) : Color.clear)
                        .cornerRadius(10)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            hasCoffee = false
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Image(systemName: !hasCoffee ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(!hasCoffee ? .brown : .gray)
                            Text("No")
                                .fontWeight(!hasCoffee ? .semibold : .regular)
                        }
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(!hasCoffee ? Color.brown.opacity(0.1) : Color.clear)
                        .cornerRadius(10)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                
                if hasCoffee {
                    // Number of cups
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How many cups per day?")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Picker("Number of cups", selection: $numberOfCups) {
                            ForEach(1...10, id: \.self) { cups in
                                Text("\(cups) \(cups == 1 ? "cup" : "cups")").tag(cups)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 120)
                    }
                    
                    // First coffee time
                    VStack(alignment: .leading, spacing: 8) {
                        Text("When do you have your first coffee?")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        HStack {
                            let previewDate = calendar.date(bySettingHour: calendar.component(.hour, from: firstCoffeeTime), minute: 0, second: 0, of: Date()) ?? Date()
                            Text(previewDate, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(.brown)
                            Spacer()
                            Button("Change") {
                                showingFirstTimePicker = true
                                HapticManager.shared.impact(style: .light)
                            }
                            .font(.subheadline)
                            .foregroundColor(.brown)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                        )
                    }
                    
                    // Last coffee time (if more than 1 cup)
                    if numberOfCups > 1 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("When do you have your last coffee?")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            HStack {
                                let previewDate = calendar.date(bySettingHour: calendar.component(.hour, from: lastCoffeeTime), minute: 0, second: 0, of: Date()) ?? Date()
                                Text(previewDate, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.brown)
                                Spacer()
                                Button("Change") {
                                    showingLastTimePicker = true
                                    HapticManager.shared.impact(style: .light)
                                }
                                .font(.subheadline)
                                .foregroundColor(.brown)
                            }
                            .padding()
                            .background(Color.white)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                            )
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
    }
}

// MARK: - Meals Card
struct MealsCard: View {
    @Binding var mealMacroFocus: MacroFocus
    @Binding var mealIsProcessed: Bool
    @Binding var breakfastTime: Date
    @Binding var lunchTime: Date
    @Binding var dinnerTime: Date
    @Binding var showingBreakfastPicker: Bool
    @Binding var showingLunchPicker: Bool
    @Binding var showingDinnerPicker: Bool
    @Binding var skipBreakfast: Bool
    @Binding var skipLunch: Bool
    @Binding var skipDinner: Bool
    @Binding var doesPostMealWalk: Bool

    @State private var postMealWalkPrePopulated: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title
                VStack(spacing: 16) {
                    Text("🍽️")
                        .font(.system(size: 60))

                    Text("Meals")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("When do you typically eat?")
                        .foregroundColor(.secondary)
                }

                // Apple Health pill (shown when walk habit was auto-populated)
                if postMealWalkPrePopulated {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill").foregroundColor(.red)
                        Text("Walk habit imported from Apple Health. Adjust if needed.")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.pink.opacity(0.06))
                    .cornerRadius(10)
                }

                // Meal times
                VStack(spacing: 12) {
                    mealRow(title: "Breakfast", time: breakfastTime, isSkipped: $skipBreakfast) {
                        showingBreakfastPicker = true
                    }
                    mealRow(title: "Lunch", time: lunchTime, isSkipped: $skipLunch) {
                        showingLunchPicker = true
                    }
                    mealRow(title: "Dinner", time: dinnerTime, isSkipped: $skipDinner) {
                        showingDinnerPicker = true
                    }
                }

                // Macro Focus (replaces 5-level quality picker)
                VStack(alignment: .leading, spacing: 16) {
                    Text("What do your meals typically focus on?")
                        .font(.headline)

                    HStack(spacing: 12) {
                        ForEach(MacroFocus.allCases, id: \.rawValue) { focus in
                            macroFocusButton(focus)
                        }
                    }
                }

                // Source toggle
                VStack(alignment: .leading, spacing: 12) {
                    Text("Typical food source")
                        .font(.headline)

                    HStack(spacing: 12) {
                        sourceToggleButton(label: "Whole Foods", emoji: "🥦", selected: !mealIsProcessed) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                HapticManager.shared.impact(style: .light)
                                mealIsProcessed = false
                            }
                        }
                        sourceToggleButton(label: "Packaged / Fast Food", emoji: "🏭", selected: mealIsProcessed) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                HapticManager.shared.impact(style: .light)
                                mealIsProcessed = true
                            }
                        }
                    }
                }

                // Post-meal walk toggle
                VStack(alignment: .leading, spacing: 12) {
                    Text("Do you walk after meals?")
                        .font(.headline)

                    HStack(spacing: 12) {
                        sourceToggleButton(label: "Yes", emoji: "🚶", selected: doesPostMealWalk) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                HapticManager.shared.impact(style: .light)
                                doesPostMealWalk = true
                            }
                        }
                        sourceToggleButton(label: "No", emoji: "🛋️", selected: !doesPostMealWalk) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                HapticManager.shared.impact(style: .light)
                                doesPostMealWalk = false
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onAppear {
            if let cached = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis"),
               let walkRate = cached["postMealWalkRate"] as? Double {
                doesPostMealWalk = walkRate >= 0.4
                postMealWalkPrePopulated = walkRate >= 0.4
            }
            guard PermissionManagerV2.shared.healthKitEnabled else { return }
            loadPostMealWalkData()
        }
    }

    private func loadPostMealWalkData() {
        let cal = Calendar.current
        let bfHour = cal.component(.hour, from: skipBreakfast ? lunchTime : breakfastTime)
        let lnHour = cal.component(.hour, from: lunchTime)
        let dnHour = cal.component(.hour, from: skipDinner ? lunchTime : dinnerTime)
        Task {
            let analysis = await PermissionDataAnalyzer.shared
                .analyzePostMealWalks30Days(breakfastHour: bfHour, lunchHour: lnHour, dinnerHour: dnHour)
            guard analysis.hasData else { return }
            await MainActor.run {
                doesPostMealWalk = analysis.doesWalk
                postMealWalkPrePopulated = analysis.doesWalk
                var saved = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
                saved["postMealWalkRate"] = analysis.walkRate
                UserDefaults.standard.set(saved, forKey: "onboardingHealthKitAnalysis")
            }
        }
    }

    private func mealRow(title: String, time: Date, isSkipped: Binding<Bool>, onChangeTap: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                if isSkipped.wrappedValue {
                    Text("Skipped")
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                } else {
                    Text(time, style: .time)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.orange)
                }
            }
            Spacer()
            if !isSkipped.wrappedValue {
                Button("Change") {
                    onChangeTap()
                    HapticManager.shared.impact(style: .light)
                }
                .font(.subheadline)
                .foregroundColor(.orange)
                .padding(.trailing, 8)
            }
            Toggle("", isOn: isSkipped)
                .labelsHidden()
                .tint(.gray)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemBackground))
                .opacity(isSkipped.wrappedValue ? 0.6 : 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.2), value: isSkipped.wrappedValue)
    }

    private func macroFocusButton(_ focus: MacroFocus) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                HapticManager.shared.impact(style: .light)
                mealMacroFocus = focus
            }
        }) {
            VStack(spacing: 8) {
                Text(focus.emoji)
                    .font(.system(size: 32))
                Text(focus.shortName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 90)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(mealMacroFocus == focus ? Color.orange.opacity(0.15) : Color.gray.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(mealMacroFocus == focus ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func sourceToggleButton(label: String, emoji: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(emoji).font(.title3)
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? Color.green.opacity(0.15) : Color.gray.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Color.green : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Sleep Card
struct SleepCard: View {
    @Binding var wakeTime: Date
    @Binding var sleepTime: Date
    @Binding var prePopulated: Bool
    
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @State private var isRequestingHealthKit = false
    @State private var healthKitDenied = false
    @State private var deepSleepPercent: Double? = nil
    @State private var remSleepPercent: Double? = nil
    @State private var sleepContinuityPercent: Double? = nil
    @State private var showSleepQualityInfo = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 16) {
                    Text("🌙")
                        .font(.system(size: 60))
                    
                    Text("Sleep Schedule")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("When do you typically sleep?")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // HealthKit import section
                if prePopulated {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.pink)
                        Text("Imported from Apple Health. Adjust if needed.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.pink.opacity(0.08))
                    .cornerRadius(10)
                } else if !permissionManager.healthKitEnabled && !healthKitDenied {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "heart.fill")
                                .foregroundColor(.pink)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-fill from Apple Health")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text("We'll use your recent sleep data to set times automatically.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        if isRequestingHealthKit {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .tint(.white)
                                Text("Connecting...")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(10)
                        } else {
                            Button(action: requestHealthKit) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.down.heart.fill")
                                    Text("Import from Apple Health")
                                        .fontWeight(.medium)
                                }
                                .font(.subheadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(10)
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.pink.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.pink.opacity(0.2), lineWidth: 1)
                    )
                    .cornerRadius(14)
                } else if healthKitDenied {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.orange)
                        Text("No worries — set your times manually below.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.06))
                    .cornerRadius(10)
                }
                
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Wake Time")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        DatePicker(
                            "",
                            selection: $wakeTime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(prePopulated ? Color.pink.opacity(0.4) : Color.gray.opacity(0.3), lineWidth: 2)
                        )
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bed Time")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        DatePicker(
                            "",
                            selection: $sleepTime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(prePopulated ? Color.pink.opacity(0.4) : Color.gray.opacity(0.3), lineWidth: 2)
                        )
                    }
                }
                
                HStack {
                    Image(systemName: "bed.double.fill")
                        .foregroundColor(.purple)

                    Text("Sleep Duration: \(calculateSleepDuration())")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Spacer()
                }
                .padding()
                .background(Color.purple.opacity(0.1))
                .cornerRadius(12)

                if deepSleepPercent != nil || remSleepPercent != nil || sleepContinuityPercent != nil {
                    let deepPct = Int((deepSleepPercent ?? 0).rounded())
                    let sleepQuality: String = {
                        switch deepPct {
                        case 20...: return "Excellent"
                        case 15...: return "Good"
                        case 10...: return "Fair"
                        default:    return "Needs work"
                        }
                    }()
                    HStack(alignment: .top) {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundColor(.indigo)
                        VStack(alignment: .leading, spacing: 4) {
                            if let remPct = remSleepPercent, let deepPctValue = deepSleepPercent {
                                Text("Sleep Quality: \(sleepQuality)  ·  Deep: \(Int(deepPctValue.rounded()))%  ·  REM: \(Int(remPct.rounded()))%")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            } else if let deepPctValue = deepSleepPercent {
                                Text("Sleep Quality: \(sleepQuality)  ·  Deep Sleep: \(Int(deepPctValue.rounded()))%")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            
                            if let continuity = sleepContinuityPercent {
                                Text("Sleep Efficiency: \(Int((continuity * 100).rounded()))%")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        Button(action: { showSleepQualityInfo = true }) {
                            Image(systemName: "info.circle")
                                .foregroundColor(.indigo)
                                .font(.subheadline)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding()
                    .background(Color.indigo.opacity(0.08))
                    .cornerRadius(12)
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .sheet(isPresented: $showSleepQualityInfo) {
            SleepQualityInfoSheet()
        }
        .onAppear {
            if permissionManager.healthKitEnabled {
                loadHealthKitSleepData()
            } else if let cached = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") {
                deepSleepPercent = cached["sleepDeepPercent"] as? Double
                remSleepPercent  = cached["sleepREMPercent"]  as? Double
                sleepContinuityPercent = cached["sleepContinuityPercent"] as? Double
            }
        }
    }
    
    private func requestHealthKit() {
        guard !isRequestingHealthKit else { return }
        isRequestingHealthKit = true
        
        Task {
            let granted = await permissionManager.requestHealthKitSleepPermission()
            
            await MainActor.run {
                isRequestingHealthKit = false
                
                if granted {
                    permissionManager.healthKitEnabled = true
                    loadHealthKitSleepData()
                    AppLogger.info("[SleepCard] HealthKit sleep permission granted inline", category: .permissions)
                } else {
                    healthKitDenied = true
                    AppLogger.info("[SleepCard] HealthKit sleep permission denied inline", category: .permissions)
                }
            }
        }
    }
    
    private func loadHealthKitSleepData() {
        Task {
            let analyzer = PermissionDataAnalyzer.shared
            
            // Fetch sleep and exercise analyses in parallel
            async let sleepResult = analyzer.analyzeSleep30Days()
            async let exerciseResult = analyzer.analyzeExercise30Days()
            
            let sleepAnalysis = await sleepResult
            let exerciseAnalysis = await exerciseResult
            
            var saved: [String: Any] = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
            
            if sleepAnalysis.hasData {
                saved["sleepHasData"] = true
                saved["sleepMedianHours"] = sleepAnalysis.medianHours
                if let wake = sleepAnalysis.averageWakeTime { saved["sleepAvgWakeTime"] = wake.timeIntervalSince1970 }
                if let bed = sleepAnalysis.averageBedtime { saved["sleepAvgBedtime"] = bed.timeIntervalSince1970 }
                if let pct = sleepAnalysis.deepSleepPercent { saved["sleepDeepPercent"] = pct }
                if let pct = sleepAnalysis.remSleepPercent { saved["sleepREMPercent"] = pct }
                if let continuity = sleepAnalysis.sleepContinuityPercent { saved["sleepContinuityPercent"] = continuity }
            }
            
            if exerciseAnalysis.hasData {
                saved["exerciseHasData"] = true
                saved["exerciseAvgWorkoutsPerWeek"] = exerciseAnalysis.averageWorkoutsPerWeek
                saved["exerciseModerateMinutes"] = exerciseAnalysis.averageModerateMinutesPerWeek
                saved["exerciseVigorousMinutes"] = exerciseAnalysis.averageVigorousMinutesPerWeek
                if let avgHour = exerciseAnalysis.averageWorkoutHour {
                    saved["exerciseAvgWorkoutHour"] = avgHour
                }
            }
            
            UserDefaults.standard.set(saved, forKey: "onboardingHealthKitAnalysis")
            
            guard sleepAnalysis.hasData else { return }
            
            await MainActor.run {
                let cal = Calendar.current
                if let avgWake = sleepAnalysis.averageWakeTime,
                   let newWake = cal.date(bySettingHour: cal.component(.hour, from: avgWake), minute: cal.component(.minute, from: avgWake), second: 0, of: Date()) {
                    wakeTime = newWake
                }
                if let avgBed = sleepAnalysis.averageBedtime,
                   let newSleep = cal.date(bySettingHour: cal.component(.hour, from: avgBed), minute: cal.component(.minute, from: avgBed), second: 0, of: Date()) {
                    sleepTime = newSleep
                }
                deepSleepPercent = sleepAnalysis.deepSleepPercent
                remSleepPercent  = sleepAnalysis.remSleepPercent
                sleepContinuityPercent = sleepAnalysis.sleepContinuityPercent
                prePopulated = true
            }
        }
    }

    private func calculateSleepDuration() -> String {
        let calendar = Calendar.current
        let wakeComponents = calendar.dateComponents([.hour, .minute], from: wakeTime)
        let sleepComponents = calendar.dateComponents([.hour, .minute], from: sleepTime)
        
        guard let wakeHour = wakeComponents.hour,
              let wakeMinute = wakeComponents.minute,
              let sleepHour = sleepComponents.hour,
              let sleepMinute = sleepComponents.minute else {
            return "Calculating..."
        }
        
        var hours = wakeHour - sleepHour
        var minutes = wakeMinute - sleepMinute
        
        if minutes < 0 {
            minutes += 60
            hours -= 1
        }
        
        if hours < 0 {
            hours += 24
        }
        
        return String(format: "%d hours %d minutes", hours, minutes)
    }
}

private struct SleepQualityInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("What this means")
                        .font(.headline)
                    
                    Text("• Deep sleep: physical recovery and body repair.")
                        .foregroundColor(.secondary)
                    Text("• REM sleep: memory, learning, and emotional reset.")
                        .foregroundColor(.secondary)
                    Text("• Sleep efficiency: how much of your time in bed you were actually asleep.")
                        .foregroundColor(.secondary)
                    
                    Divider()
                    
                    Text("Quick targets")
                        .font(.headline)
                    Text("• Deep sleep: around 15-25%")
                        .foregroundColor(.secondary)
                    Text("• REM sleep: around 20-25%")
                        .foregroundColor(.secondary)
                    Text("• Sleep efficiency: 90%+")
                        .foregroundColor(.secondary)
                }
                .padding()
            }
            .navigationTitle("Sleep Quality Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Work Hours Card
struct WorkHoursCard: View {
    @Binding var workStartTime: Date
    @Binding var workEndTime: Date
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title
                VStack(spacing: 16) {
                    Text("💼")
                        .font(.system(size: 60))
                    
                    Text("Work Hours")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("When do you typically work?")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Time pickers
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Work Start")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        DatePicker(
                            "",
                            selection: $workStartTime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                        )
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Work End")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        DatePicker(
                            "",
                            selection: $workEndTime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                        )
                    }
                }
                
                // Work duration display
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.blue)
                    
                    Text("Work Duration: \(calculateWorkDuration())")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
    }
    
    private func calculateWorkDuration() -> String {
        let calendar = Calendar.current
        let startComponents = calendar.dateComponents([.hour, .minute], from: workStartTime)
        let endComponents = calendar.dateComponents([.hour, .minute], from: workEndTime)
        
        guard let startHour = startComponents.hour,
              let startMinute = startComponents.minute,
              let endHour = endComponents.hour,
              let endMinute = endComponents.minute else {
            return "Calculating..."
        }
        
        var hours = endHour - startHour
        var minutes = endMinute - startMinute
        
        if minutes < 0 {
            minutes += 60
            hours -= 1
        }
        
        if hours < 0 {
            hours += 24
        }
        
        return String(format: "%d hours %d minutes", hours, minutes)
    }
}

// MARK: - Exercise Card
struct ExerciseCard: View {
    @Binding var weeklyExerciseFrequency: Int
    @Binding var preferredWorkoutHour: Int
    @Binding var prePopulated: Bool
    
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequestingHealthKit = false
    @State private var healthKitDenied = false
    @State private var healthKitChecked = false
    @State private var exercisePermissionRequested = false
    @State private var moderateMinutes: Double = 0
    @State private var vigorousMinutes: Double = 0

    let exerciseOptions = [
        (value: 0, label: "0 times", description: "No regular exercise"),
        (value: 1, label: "1-2 times", description: "Occasional exercise"),
        (value: 3, label: "3-4 times", description: "Regular exercise"),
        (value: 5, label: "5-6 times", description: "Frequent exercise"),
        (value: 7, label: "7+ times", description: "Daily exercise")
    ]
    
    let timingOptions = [
        (hour: 6, label: "Early Morning", description: "5 AM – 8 AM", icon: "sunrise"),
        (hour: 9, label: "Morning", description: "8 AM – 11 AM", icon: "sun.and.horizon"),
        (hour: 12, label: "Midday", description: "11 AM – 2 PM", icon: "sun.max"),
        (hour: 15, label: "Afternoon", description: "2 PM – 5 PM", icon: "sun.haze"),
        (hour: 18, label: "Evening", description: "5 PM – 8 PM", icon: "sunset"),
        (hour: 21, label: "Night", description: "After 8 PM", icon: "moon")
    ]
    
    private var matchedTimingHour: Int {
        let sorted = timingOptions.sorted { abs($0.hour - preferredWorkoutHour) < abs($1.hour - preferredWorkoutHour) }
        return sorted.first?.hour ?? 9
    }

    private func formatMinutes(_ minutes: Int) -> String {
        guard minutes >= 60 else { return "\(minutes) min" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h) hr" : "\(h) hr \(m) min"
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 16) {
                    Text("🏃")
                        .font(.system(size: 60))
                    
                    Text("Exercise")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("Your workout habits")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // HealthKit import section
                if prePopulated {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.pink)
                        Text("Imported from Apple Health. Adjust if needed.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.pink.opacity(0.08))
                    .cornerRadius(10)

                    let totalMinutes = moderateMinutes + vigorousMinutes
                    if totalMinutes > 0 {
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "timer")
                                    .foregroundColor(.purple)
                                Text("~\(formatMinutes(Int(totalMinutes.rounded()))) active/week")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                            HStack(spacing: 12) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 8, height: 8)
                                    Text("Moderate: \(formatMinutes(Int(moderateMinutes.rounded())))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(Color.red)
                                        .frame(width: 8, height: 8)
                                    Text("Vigorous: \(formatMinutes(Int(vigorousMinutes.rounded())))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                        }
                        .padding()
                        .background(Color.purple.opacity(0.07))
                        .cornerRadius(12)
                    }
                } else if !exercisePermissionRequested && !healthKitDenied {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "heart.fill")
                                .foregroundColor(.pink)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto-fill from Apple Health")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text("We'll use your recent workout data to fill this in.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        if isRequestingHealthKit {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .tint(.white)
                                Text("Connecting...")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(10)
                        } else {
                            Button(action: requestHealthKit) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.down.heart.fill")
                                    Text("Import from Apple Health")
                                        .fontWeight(.medium)
                                }
                                .font(.subheadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(10)
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.pink.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.pink.opacity(0.2), lineWidth: 1)
                    )
                    .cornerRadius(14)
                } else if healthKitDenied || (healthKitChecked && !prePopulated) {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.orange)
                        Text(healthKitDenied ? "No worries — set your exercise habits manually below." : "No workout data found — set your exercise habits below.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.06))
                    .cornerRadius(10)
                }
                
                // Frequency section
                VStack(alignment: .leading, spacing: 8) {
                    Text("How often do you exercise per week?")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    VStack(spacing: 8) {
                        ForEach(exerciseOptions, id: \.value) { option in
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    weeklyExerciseFrequency = option.value
                                }
                                HapticManager.shared.impact(style: .light)
                            }) {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(option.label)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)
                                        Text(option.description)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    if weeklyExerciseFrequency == option.value {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.purple)
                                    }
                                }
                                .contentShape(Rectangle())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(weeklyExerciseFrequency == option.value ? Color.purple.opacity(0.1) : Color.clear)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(weeklyExerciseFrequency == option.value ? Color.purple : Color.gray.opacity(0.3), lineWidth: 1.5)
                                )
                                .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                
                // Timing section (only if exercising)
                if weeklyExerciseFrequency > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("When do you usually work out?")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(timingOptions, id: \.hour) { option in
                                Button(action: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                        preferredWorkoutHour = option.hour
                                    }
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    VStack(spacing: 4) {
                                        Image(systemName: option.icon)
                                            .font(.title3)
                                            .foregroundColor(matchedTimingHour == option.hour ? .purple : .secondary)
                                        Text(option.label)
                                            .font(.caption)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.primary)
                                        Text(option.description)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(matchedTimingHour == option.hour ? Color.purple.opacity(0.1) : Color.clear)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(matchedTimingHour == option.hour ? Color.purple : Color.gray.opacity(0.3), lineWidth: 1.5)
                                    )
                                    .cornerRadius(10)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onAppear {
            if prePopulated { return }
            
            // Check if exercise data was already cached by SleepCard's HealthKit fetch
            if let saved = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis"),
               saved["exerciseHasData"] as? Bool == true,
               let avgWorkouts = saved["exerciseAvgWorkoutsPerWeek"] as? Double {
                weeklyExerciseFrequency = DailyRhythmView.mapWorkoutsToFrequency(avgWorkouts)
                if let avgHour = saved["exerciseAvgWorkoutHour"] as? Int {
                    preferredWorkoutHour = avgHour
                }
                if let mod = saved["exerciseModerateMinutes"] as? Double { moderateMinutes = mod }
                if let vig = saved["exerciseVigorousMinutes"] as? Double { vigorousMinutes = vig }
                prePopulated = true
                exercisePermissionRequested = true
                return
            }
        }
    }
    
    private func requestHealthKit() {
        guard !isRequestingHealthKit else { return }
        isRequestingHealthKit = true
        exercisePermissionRequested = true
        
        Task {
            let granted = await permissionManager.requestHealthKitExercisePermission()
            
            await MainActor.run {
                isRequestingHealthKit = false
                
                if granted {
                    permissionManager.healthKitEnabled = true
                    loadHealthKitExerciseData()
                    AppLogger.info("[ExerciseCard] HealthKit exercise permission granted inline", category: .permissions)
                } else {
                    healthKitDenied = true
                    AppLogger.info("[ExerciseCard] HealthKit permission denied inline", category: .permissions)
                }
            }
        }
    }
    
    private func loadHealthKitExerciseData() {
        Task {
            let analysis = await PermissionDataAnalyzer.shared.analyzeExercise30Days()
            
            guard analysis.hasData else {
                await MainActor.run {
                    healthKitChecked = true
                }
                return
            }
            
            var saved: [String: Any] = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
            saved["exerciseHasData"] = true
            saved["exerciseAvgWorkoutsPerWeek"] = analysis.averageWorkoutsPerWeek
            saved["exerciseModerateMinutes"] = analysis.averageModerateMinutesPerWeek
            saved["exerciseVigorousMinutes"] = analysis.averageVigorousMinutesPerWeek
            if let avgHour = analysis.averageWorkoutHour {
                saved["exerciseAvgWorkoutHour"] = avgHour
            }
            UserDefaults.standard.set(saved, forKey: "onboardingHealthKitAnalysis")

            await MainActor.run {
                weeklyExerciseFrequency = DailyRhythmView.mapWorkoutsToFrequency(analysis.averageWorkoutsPerWeek)
                if let avgHour = analysis.averageWorkoutHour {
                    preferredWorkoutHour = avgHour
                }
                moderateMinutes = analysis.averageModerateMinutesPerWeek
                vigorousMinutes = analysis.averageVigorousMinutesPerWeek
                prePopulated = true
                healthKitChecked = true
                AppLogger.info("[ExerciseCard] Pre-populated exercise from HealthKit: freq=\(weeklyExerciseFrequency), hour=\(preferredWorkoutHour), moderate=\(Int(moderateMinutes))min, vigorous=\(Int(vigorousMinutes))min", category: .general)
            }
        }
    }
}

// MARK: - Daylight Education Card
struct DaylightEducationCard: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequestingLocation = false
    @State private var locationGranted = false
    @State private var locationDenied = false
    @State private var avgDailyDaylightMins: Double? = nil
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 16) {
                    Text("☀️")
                        .font(.system(size: 60))
                    
                    Text("Daylight Exposure")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text("A key habit for your circadian rhythm")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Location permission — enables sunrise/sunset & light exposure tracking
                if locationGranted || permissionManager.locationEnabled {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Daylight tracking enabled — sunrise & sunset times set for your location.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.06))
                    .cornerRadius(10)
                } else if !locationDenied {
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "sun.horizon.fill")
                                .foregroundColor(.orange)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Enable Daylight Tracking")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                Text("Used to calculate sunrise & sunset times for your area so we can personalize your light exposure recommendations.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        if isRequestingLocation {
                            HStack(spacing: 8) {
                                ProgressView()
                                    .tint(.white)
                                Text("Connecting...")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(10)
                        } else {
                            Button(action: requestLocation) {
                                HStack(spacing: 6) {
                                    Image(systemName: "sun.horizon.fill")
                                    Text("Enable Daylight Tracking")
                                        .fontWeight(.medium)
                                }
                                .font(.subheadline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing)
                                )
                                .cornerRadius(10)
                            }
                        }
                    }
                    .padding(14)
                    .background(Color.orange.opacity(0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.orange.opacity(0.2), lineWidth: 1)
                    )
                    .cornerRadius(14)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle")
                            .foregroundColor(.orange)
                        Text("No worries — daylight insights will use default sunrise & sunset times.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.06))
                    .cornerRadius(10)
                }

                // Why it matters
                VStack(alignment: .leading, spacing: 12) {
                    InfoBullet(
                        icon: "sun.max.fill",
                        color: .orange,
                        title: "Resets your internal clock",
                        description: "Morning sunlight within 1 hour of waking signals your brain to start the day, improving alertness and mood."
                    )

                    InfoBullet(
                        icon: "moon.zzz.fill",
                        color: .indigo,
                        title: "Improves sleep quality",
                        description: "Early light exposure triggers melatonin release 14–16 hours later, helping you fall asleep naturally."
                    )

                    InfoBullet(
                        icon: "bolt.heart.fill",
                        color: .red,
                        title: "Boosts energy & focus",
                        description: "Consistent daylight exposure correlates with higher daytime energy and better cognitive performance."
                    )
                }
                
                // What the app tracks
                VStack(alignment: .leading, spacing: 12) {
                    Text("What we'll track")
                        .font(.headline)
                    
                    HStack(spacing: 12) {
                        Image(systemName: "applewatch")
                            .font(.title2)
                            .foregroundColor(.blue)
                            .frame(width: 32)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Time in Daylight")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Text("Measured automatically by Apple Watch (iOS 17+), or estimated from your outdoor activity.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    HStack(spacing: 12) {
                        Image(systemName: "figure.walk")
                            .font(.title2)
                            .foregroundColor(.green)
                            .frame(width: 32)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Post-Meal Walks")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Text("Short walks after meals help blood sugar regulation and add to your daily light exposure.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Goal suggestion
                HStack(spacing: 12) {
                    Image(systemName: "target")
                        .font(.title2)
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Recommended: 20–30 min morning sunlight")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("We'll help you build this habit with gentle reminders.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.orange.opacity(0.08))
                .cornerRadius(12)

                if let mins = avgDailyDaylightMins {
                    HStack {
                        Image(systemName: "sun.max.fill")
                            .foregroundColor(.orange)
                        Text("Your average: ~\(Int(mins.rounded())) min morning light (last 30 days)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding()
                    .background(Color.orange.opacity(0.08))
                    .cornerRadius(12)
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onAppear {
            if permissionManager.locationEnabled || permissionManager.locationState == .granted {
                locationGranted = true
            }
            // Load cached morning light minutes (set by loadDaylightData after 30-day analysis)
            if let cached = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis"),
               let mins = cached["daylightAvgMorningMinutes"] as? Double, mins > 0 {
                avgDailyDaylightMins = mins
            }
            // Also kick off deeper 30-day analysis in background
            if permissionManager.healthKitEnabled {
                loadDaylightData()
            }
        }
    }

    private func loadDaylightData() {
        Task {
            let analysis = await PermissionDataAnalyzer.shared.analyzeLightExposure30Days()
            await MainActor.run {
                let morningMins = analysis.averageMorningMinutes
                if morningMins > 0 {
                    avgDailyDaylightMins = morningMins
                    var saved = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis") ?? [:]
                    saved["daylightAvgMorningMinutes"] = morningMins
                    UserDefaults.standard.set(saved, forKey: "onboardingHealthKitAnalysis")
                }
            }
        }
    }

    private func requestLocation() {
        guard !isRequestingLocation else { return }
        isRequestingLocation = true
        
        Task {
            let granted = await permissionManager.requestLocationPermission()
            
            // Also request light exposure HealthKit type (Time in Daylight)
            let _ = await permissionManager.requestHealthKitLightPermission()
            
            await MainActor.run {
                isRequestingLocation = false
                
                if granted {
                    locationGranted = true
                    permissionManager.locationEnabled = true
                    LocationManager.shared.forceLocationUpdate()
                    loadDaylightData()
                    AppLogger.info("[DaylightCard] Location permission granted inline", category: .permissions)
                } else {
                    locationDenied = true
                    permissionManager.locationEnabled = false
                    AppLogger.info("[DaylightCard] Location permission denied inline", category: .permissions)
                }
            }
        }
    }
}

// MARK: - Cycle Card
struct CycleCard: View {
    @Binding var cycleTrackingEnabled: Bool
    @Binding var lastPeriodStartDate: Date
    @Binding var showingCycleDatePicker: Bool

    private var cycleDay: Int? {
        guard cycleTrackingEnabled else { return nil }
        let cal = Calendar.current
        let days = cal.dateComponents([.day],
                                      from: cal.startOfDay(for: lastPeriodStartDate),
                                      to: cal.startOfDay(for: Date())).day ?? 0
        guard days >= 0 else { return nil }
        return (days % 28) + 1
    }

    private var phaseLabel: String {
        guard let day = cycleDay else { return "" }
        switch day {
        case 1...5:   return "Menstrual"
        case 6...13:  return "Follicular"
        case 14...19: return "Ovulatory"
        default:      return "Luteal"
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title
                VStack(spacing: 16) {
                    Text("🌙")
                        .font(.system(size: 60))

                    Text("Cycle Tracking")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("Optional — helps personalise energy during hormonal shifts")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                // Toggle
                VStack(spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Track menstrual cycle")
                                .fontWeight(.semibold)
                            Text("Applies a mild energy adjustment during the Luteal phase (days 20–28)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $cycleTrackingEnabled)
                            .labelsHidden()
                            .tint(.purple)
                    }
                    .padding()
                    .background(Color.purple.opacity(0.06))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.purple.opacity(0.2), lineWidth: 1)
                    )

                    if cycleTrackingEnabled {
                        // Date picker row
                        Button(action: { showingCycleDatePicker = true }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Last period started")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    Text(lastPeriodStartDate, style: .date)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "calendar")
                                    .foregroundColor(.purple)
                            }
                            .padding()
                            .background(Color.white)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1.5)
                            )
                        }

                        // Current phase display
                        if let day = cycleDay {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundColor(.purple)
                                Text("Day \(day) of cycle — \(phaseLabel) phase")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.purple.opacity(0.06))
                            .cornerRadius(10)
                        }
                    }
                }

                // Privacy note
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.gray)
                    Text("Cycle data stays on your device and is never shared.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .sheet(isPresented: $showingCycleDatePicker) {
            NavigationView {
                DatePicker(
                    "Last period started",
                    selection: $lastPeriodStartDate,
                    in: ...Date(),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle("Last Period Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingCycleDatePicker = false }
                    }
                }
            }
        }
    }
}

// MARK: - Info Bullet
private struct InfoBullet: View {
    let icon: String
    let color: Color
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(color)
                .frame(width: 28, height: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}


