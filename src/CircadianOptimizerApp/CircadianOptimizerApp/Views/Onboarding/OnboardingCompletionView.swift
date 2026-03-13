import SwiftUI
import Foundation
import HealthKit

/// Completion screen with confetti animation and personalized insights
struct OnboardingCompletionView: View {
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var phase: CompletionPhase = .confetti
    @State private var confettiPieces: [ConfettiPiece] = []
    
    let onComplete: () -> Void

    var body: some View {
        ZStack {
            if phase == .confetti {
                ConfettiView(confettiPieces: confettiPieces)
            } else {
                ResultsView(
                    userName: userPreferences.userName,
                    onComplete: onComplete
                )
            }
        }
        .onAppear {
            confettiPieces = (0..<50).map { _ in ConfettiPiece() }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                withAnimation(.easeInOut(duration: 0.5)) {
                    phase = .results
                }
            }
        }
    }
}

// MARK: - Completion Phase
enum CompletionPhase {
    case confetti
    case results
}

// MARK: - Confetti View
struct ConfettiView: View {
    let confettiPieces: [ConfettiPiece]
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.purple, Color.blue, Color.cyan],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            ForEach(confettiPieces) { piece in
                OnboardingConfettiParticle(piece: piece)
            }
            
            VStack(spacing: 24) {
                Text("🎉")
                    .font(.system(size: 100))
                    .scaleEffect(1.0)
                    .animation(
                        .spring(response: 0.6, dampingFraction: 0.6)
                        .repeatForever(autoreverses: true),
                        value: true
                    )
                
                Text("Profile Complete!")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Preparing your personalized insights...")
                    .font(.title2)
                    .foregroundColor(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
    }
}

// MARK: - Results View
struct ResultsView: View {
    let userName: String
    let onComplete: () -> Void
    
    // 30-day analysis data
    @State private var sleepAnalysis: Sleep30DayAnalysis?
    @State private var exerciseAnalysis: Exercise30DayAnalysis?
    @State private var lightExposureAnalysis: LightExposure30DayAnalysis?
    @State private var postMealAnalysis: PostMealExerciseAnalysis?
    @State private var isAnalyzing: Bool = true
    
    // ✅ NEW: Progress tracking for calculations
    @State private var calculationProgress: Double = 0.0
    @State private var calculationStep: String = "Loading data..."
    @State private var isCalculating: Bool = true
    
    // Onboarding report and data (for energy profile generation)
    @State private var healthReport: OnboardingHealthReport?
    @State private var onboardingHealthData: OnboardingHealthData?
    
    // Energy profiles (from OnboardingBaselineEnergyGenerator)
    @State private var baselineEnergyProfile: [Int: Double] = [:] // hour -> energy score
    @State private var optimalEnergyProfile: [Int: Double] = [:] // hour -> energy score
    @State private var optimizedScheduleEnergyProfile: [Int: Double] = [:] // ✅ NEW: Baseline health + optimized schedule (for comparison like scenarios)
    
    // Permission status for auto logging tags
    @State private var hasSleepPermission: Bool = false
    @State private var hasExercisePermission: Bool = false
    @State private var hasLightExposurePermission: Bool = false
    
    // Activity optimization results
    @State private var activityOptimizationResult: ActivityOptimizationResult?
    @State private var isOptimizingWorkSchedule: Bool = false
    
    // Chart refresh ID to force UI update when optimal profile is regenerated
    @State private var chartRefreshId: UUID = UUID()
    
    // Convert energy profiles to arrays for OnboardingEnergyComparisonChart
    private var baselineScoresArray: [Double] {
        let scores = (0..<24).map { baselineEnergyProfile[$0] ?? 0.0 }
        
        // ✅ DEBUG: Log array conversion
        let nonZeroCount = scores.filter { $0 > 0.0 }.count
        let avg = scores.reduce(0, +) / Double(scores.count)
        AppLogger.debug("📊 [ARRAY_CONVERSION] Baseline: \(scores.count) hours, \(nonZeroCount) non-zero, avg: \(String(format: "%.2f", avg))", category: .energy)
        
        return scores
    }
    
    private var optimalScoresArray: [Double] {
        let scores = (0..<24).map { optimalEnergyProfile[$0] ?? 0.0 }
        
        // ✅ DEBUG: Log array conversion
        let nonZeroCount = scores.filter { $0 > 0.0 }.count
        let avg = scores.reduce(0, +) / Double(scores.count)
        AppLogger.debug("📊 [ARRAY_CONVERSION] Optimal: \(scores.count) hours, \(nonZeroCount) non-zero, avg: \(String(format: "%.2f", avg))", category: .energy)
        
        return scores
    }
    
    // ✅ NEW: Optimized schedule scores (baseline health + optimized schedule activities)
    // This shows the boost from JUST the optimized schedule (like scenarios do)
    private var optimizedScheduleScoresArray: [Double] {
        if !optimizedScheduleEnergyProfile.isEmpty {
            return (0..<24).map { optimizedScheduleEnergyProfile[$0] ?? 0.0 }
        }
        // Fallback to optimal if optimized schedule profile not yet calculated
        return optimalScoresArray
    }
    
    private var wakeHour: Int {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        let minute = cal.component(.minute, from: UserPreferencesManager.shared.wakeTime)
        return minute >= 30 ? (hour + 1) % 24 : hour
    }
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    
    // Prioritize recommendations based on selected energy problem
    private var prioritizedRecommendations: [HealthActionSuggestion] {
        guard let report = healthReport else {
            return []
        }
        
        guard let problem = userPreferences.primaryEnergyProblem else {
            // No problem selected - return original order
            return report.priorityActions
        }
        
        // Sort by relevance to the selected problem
        return report.priorityActions.sorted { suggestion1, suggestion2 in
            let relevance1 = getRelevanceScore(suggestion1, for: problem)
            let relevance2 = getRelevanceScore(suggestion2, for: problem)
            return relevance1 > relevance2
        }
    }
    
    // Calculate relevance score for a suggestion based on energy problem
    private func getRelevanceScore(_ suggestion: HealthActionSuggestion, for problem: OnboardingEnergyProblem) -> Int {
        switch (suggestion.category, problem) {
        // Afternoon Dip - prioritize exercise, light exposure, meal timing
        case (.exercise, .afternoonDip): return 10
        case (.lightExposure, .afternoonDip): return 9
        case (.postMealActivity, .afternoonDip): return 8
        case (.sleep, .afternoonDip): return 7
        
        // Morning Sluggish - prioritize sleep, light exposure
        case (.sleep, .morningSluggish): return 10
        case (.lightExposure, .morningSluggish): return 9
        case (.exercise, .morningSluggish): return 7
        
        // Inconsistent Energy - prioritize sleep, exercise, light exposure
        case (.sleep, .inconsistentEnergy): return 10
        case (.exercise, .inconsistentEnergy): return 9
        case (.lightExposure, .inconsistentEnergy): return 8
        
        // Low Overall Energy - prioritize sleep, exercise
        case (.sleep, .lowOverallEnergy): return 10
        case (.exercise, .lowOverallEnergy): return 9
        case (.lightExposure, .lowOverallEnergy): return 7
        
        // Evening Crash - prioritize sleep, meal timing
        case (.sleep, .eveningCrash): return 10
        case (.postMealActivity, .eveningCrash): return 8
        case (.mealTiming, .eveningCrash): return 7
        
        // Post-Meal Slump - prioritize post-meal activity, meal timing
        case (.postMealActivity, .postMealSlump): return 10
        case (.mealTiming, .postMealSlump): return 9
        case (.exercise, .postMealSlump): return 7
        
        // No Major Problem - all equally relevant
        case (_, .noMajorProblem): return 5
        
        // Default relevance
        default: return 5
        }
    }
    
    // Get personalized message based on energy problem
    private func problemPersonalizedMessage(for problem: OnboardingEnergyProblem) -> String {
        switch problem {
        case .afternoonDip:
            return "These recommendations will help you maintain energy through the afternoon"
        case .morningSluggish:
            return "These recommendations will help you start your day with more energy"
        case .inconsistentEnergy:
            return "These recommendations will help stabilize your energy throughout the day"
        case .lowOverallEnergy:
            return "These recommendations will help boost your overall energy levels"
        case .eveningCrash:
            return "These recommendations will help you maintain energy into the evening"
        case .postMealSlump:
            return "These recommendations will help prevent energy dips after meals"
        case .noMajorProblem:
            return "These recommendations will help optimize your energy for peak performance"
        }
    }
    
    // Get category display name
    private func getCategoryDisplayName(_ category: SuggestionCategory) -> String {
        switch category {
        case .sleep: return "Sleep"
        case .lightExposure: return "Light Exposure"
        case .exercise: return "Exercise"
        case .postMealActivity: return "Post-Meal Activity"
        case .mealTiming: return "Meal Timing"
        }
    }
    
    // Check if auto logging tag should be shown for a category
    private func shouldShowAutoLogging(for category: SuggestionCategory) -> Bool {
        switch category {
        case .sleep: return hasSleepPermission
        case .lightExposure: return hasLightExposurePermission
        case .exercise: return hasExercisePermission
        case .postMealActivity, .mealTiming: return false // No auto logging for post-meal activity
        }
    }
    
    // MARK: - Optimization Summary Data
    
    /// Build health habit comparisons for the optimization summary view
    private var healthHabitComparisons: [HealthHabitComparison] {
        guard let report = healthReport else { return [] }
        var comparisons: [HealthHabitComparison] = []
        
        // Sleep comparison — shown as sub-rows: Duration, % Deep, % REM, Efficiency
        let currentSleep = report.sleepAnalysis.averageHours
        // Read real HealthKit percentages if available, fall back to lookup table
        let hkData = UserDefaults.standard.dictionary(forKey: "onboardingHealthKitAnalysis")
        let currentDeepPct: Double
        let currentRemPct: Double
        let currentEfficiencyPct: Double?

        let normalizeStoredPercentToFraction: (Double) -> Double = { value in
            if value > 1.0 { return min(1.0, max(0.0, value / 100.0)) }
            return min(1.0, max(0.0, value))
        }

        if let deepRaw = hkData?["sleepDeepPercent"] as? Double, deepRaw > 0,
           let remRaw  = hkData?["sleepREMPercent"]  as? Double, remRaw  > 0 {
            // Health habit comparisons use 0...1 fractions (handle both 0...1 and 0...100 storage formats).
            currentDeepPct = normalizeStoredPercentToFraction(deepRaw)
            currentRemPct  = normalizeStoredPercentToFraction(remRaw)
        } else {
            currentDeepPct = OnboardingBaselineEnergyGenerator.deepSleepPercent(forQuality: report.sleepAnalysis.quality)
            currentRemPct  = OnboardingBaselineEnergyGenerator.remSleepPercent(forQuality: report.sleepAnalysis.quality)
        }
        
        if let continuityRaw = hkData?["sleepContinuityPercent"] as? Double, continuityRaw > 0 {
            currentEfficiencyPct = normalizeStoredPercentToFraction(continuityRaw)
        } else if let reportContinuity = report.sleepAnalysis.sleepContinuityPercent, reportContinuity > 0 {
            currentEfficiencyPct = normalizeStoredPercentToFraction(reportContinuity)
        } else {
            currentEfficiencyPct = nil
        }

        let currentDeepPctInt = Int(round(currentDeepPct * 100))
        let currentRemPctInt = Int(round(currentRemPct * 100))
        let currentEfficiencyPctInt = currentEfficiencyPct.map { Int(round($0 * 100)) }
        comparisons.append(HealthHabitComparison(
            icon: "bed.double.fill",
            label: "Sleep",
            currentValue: "",
            optimalValue: "",
            color: .purple,
            hasImprovement: currentSleep < 7.5 || currentDeepPct < 0.15 || currentRemPct < 0.20 || (currentEfficiencyPct.map { $0 < 0.85 } ?? false),
            subRows: [
                HabitSubRow(
                    label: "Duration",
                    currentValue: String(format: "%.1fh", currentSleep),
                    optimalValue: "8h",
                    hasImprovement: currentSleep < 7.5
                ),
                HabitSubRow(
                    label: "% Deep",
                    currentValue: "\(currentDeepPctInt)%",
                    optimalValue: "15%",
                    hasImprovement: currentDeepPct < 0.15
                ),
                HabitSubRow(
                    label: "% REM",
                    currentValue: "\(currentRemPctInt)%",
                    optimalValue: "20%",
                    hasImprovement: currentRemPct < 0.20
                ),
                HabitSubRow(
                    label: "Efficiency",
                    currentValue: currentEfficiencyPctInt.map { "\($0)%" } ?? "—",
                    optimalValue: "90%",
                    hasImprovement: (currentEfficiencyPct ?? 0.90) < 0.90
                )
            ]
        ))
        
        // Coffee timing comparison
        if let onboarding = onboardingHealthData,
           let firstCoffee = onboarding.firstCoffeeTime {
            let calendar = Calendar.current
            let coffeeHour = calendar.component(.hour, from: firstCoffee)
            let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
            let optimalCoffeeHour = wakeHour + 2
            
            let currentCoffeeStr = formatTimeForDisplay(coffeeHour)
            let optimalCoffeeStr = formatTimeForDisplay(optimalCoffeeHour)
            
            comparisons.append(HealthHabitComparison(
                icon: "cup.and.saucer.fill",
                label: "Coffee",
                currentValue: currentCoffeeStr,
                optimalValue: optimalCoffeeStr,
                color: .brown,
                hasImprovement: coffeeHour < optimalCoffeeHour
            ))
        }
        
        // Meal quality comparison — Focus + Source sub-rows
        if let onboarding = onboardingHealthData {
            let currentFocus = onboarding.mealMacroFocus ?? .balanced
            let currentProcessed = onboarding.mealIsProcessed
            let optimalFocus = recommendedMealFocus(for: onboarding)
            let focusNeedsImprovement = currentFocus != optimalFocus

            comparisons.append(HealthHabitComparison(
                icon: "fork.knife",
                label: "Meals",
                currentValue: "",
                optimalValue: "",
                color: .orange,
                hasImprovement: focusNeedsImprovement || currentProcessed,
                subRows: [
                    HabitSubRow(
                        label: "Focus",
                        currentValue: "\(currentFocus.emoji) \(currentFocus.shortName)",
                        optimalValue: "\(optimalFocus.emoji) \(optimalFocus.shortName)",
                        hasImprovement: focusNeedsImprovement
                    ),
                    HabitSubRow(
                        label: "Source",
                        currentValue: currentProcessed ? "Processed" : "Whole Foods",
                        optimalValue: "Whole Foods",
                        hasImprovement: currentProcessed
                    )
                ]
            ))
            
            // Post-meal movement
            let currentMovement = onboarding.postMealMovement ? "Yes" : "No"
            comparisons.append(HealthHabitComparison(
                icon: "figure.walk",
                label: "Post-Meal Walk",
                currentValue: currentMovement,
                optimalValue: "Yes",
                color: .green,
                hasImprovement: !onboarding.postMealMovement
            ))
            
            // Hydration comparison
            let currentHydration = onboarding.hasGoodHydrationHabits ? "2000ml" : "1000ml"
            comparisons.append(HealthHabitComparison(
                icon: "drop.fill",
                label: "Hydration",
                currentValue: currentHydration,
                optimalValue: "2000ml",
                color: .blue,
                hasImprovement: !onboarding.hasGoodHydrationHabits
            ))
        }
        
        // Morning light comparison
        let currentLight = Int(report.lightExposureAnalysis.averageMorningMinutes)
        comparisons.append(HealthHabitComparison(
            icon: "sun.max.fill",
            label: "Light",
            currentValue: "\(currentLight) min",
            optimalValue: "30 min",
            color: .yellow,
            hasImprovement: currentLight < 20
        ))
        
        return comparisons
    }
    
    /// Build schedule comparison for the optimization summary view
    private var scheduleComparisonData: ScheduleComparison? {
        guard let result = activityOptimizationResult,
              let typicalDay = UserDefaults.standard.userTypicalDay else {
            return nil
        }
        
        return ScheduleComparison(
            activities: result.optimizedActivities,
            workStartHour: typicalDay.workStartHour,
            workEndHour: typicalDay.workEndHour,
            wakeHour: typicalDay.wakeHour,
            bedHour: typicalDay.bedHour
        )
    }
    
    /// Calculate overall energy improvement percentage
    private var overallImprovementPercent: Double {
        let baselineAvg = baselineScoresArray.reduce(0, +) / Double(max(baselineScoresArray.count, 1))
        let optimalAvg = optimalScoresArray.reduce(0, +) / Double(max(optimalScoresArray.count, 1))

        guard baselineAvg > 0.01 else { return 0.0 }
        return ((optimalAvg - baselineAvg) / baselineAvg) * 100.0
    }

    /// Hour with the highest optimal energy score (awake hours only)
    private var peakEnergyHour: Int? {
        guard !optimalEnergyProfile.isEmpty else { return nil }
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        return optimalEnergyProfile
            .filter { $0.key >= wakeHour }
            .max(by: { $0.value < $1.value })?.key
    }

    /// Hour with the lowest optimal energy score in the 10 AM–7 PM daytime window
    private var lowEnergyHour: Int? {
        guard !optimalEnergyProfile.isEmpty else { return nil }
        return optimalEnergyProfile
            .filter { 10...19 ~= $0.key }
            .min(by: { $0.value < $1.value })?.key
    }
    
    /// Format hour for display (e.g., "9 AM")
    private func formatTimeForDisplay(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }

    /// Derive the optimal macro focus from exercise frequency and energy problem
    private func recommendedMealFocus(for onboarding: OnboardingHealthData) -> MacroFocus {
        let exercisesRegularly = onboarding.weeklyExerciseFrequency >= 3
        let energyProblem = UserPreferencesManager.shared.primaryEnergyProblem
        let hasGlucoseIssue = [
            OnboardingEnergyProblem.afternoonDip,
            OnboardingEnergyProblem.postMealSlump,
            OnboardingEnergyProblem.inconsistentEnergy
        ].contains(energyProblem)
        if exercisesRegularly || hasGlucoseIssue {
            return .protein
        }
        return .balanced
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Header
                VStack(spacing: 16) {
                    Text("✨")
                        .font(.system(size: 60))
                    
                    Text("You're all set\(userName.isEmpty ? "" : ", \(userName)")!")
                        .font(.system(size: 36, weight: .bold))
                        .multilineTextAlignment(.center)
                    
                    Text("Here's what we discovered about you")
                        .font(.title3)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 32)
                
                // ✅ NEW: Show progress bar during calculations
                if isCalculating {
                    VStack(spacing: 24) {
                        VStack(spacing: 16) {
                            ProgressView(value: calculationProgress, total: 1.0)
                                .tint(.purple)
                                .frame(height: 8)
                            
                            Text(calculationStep)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                            
                            Text("\(Int(calculationProgress * 100))%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.white)
                        .cornerRadius(16)
                        .shadow(radius: 8)
                    }
                    .padding(.horizontal, 24)
                } else if let report = healthReport {
                    // Energy Comparison Chart - Show FIRST (Baseline vs Optimal + Improvement Potential)
                    if !baselineScoresArray.isEmpty && !optimalScoresArray.isEmpty {
                        VStack(spacing: 0) {
                            OnboardingEnergyComparisonChart(
                                baselineScores: baselineScoresArray,
                                optimalScores: optimalScoresArray,
                                wakeHour: wakeHour,
                                onboardingData: onboardingHealthData,
                                report: report, // Pass 30-day report for scenario analysis
                                baselineUsesHealthKitData: true, // Using 30-day HealthKit data
                                metricsScores: optimizedScheduleScoresArray  // ✅ Use optimized schedule for metrics (shows boost from schedule, like scenarios)
                            )
                            .id(chartRefreshId)  // ✅ Force refresh when optimal profile is regenerated
                            .padding()
                        }
                        .background(
                            LinearGradient(
                                colors: [Color.purple, Color.blue],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(24)
                        .shadow(color: .purple.opacity(0.3), radius: 16, y: 8)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                    }
                    
                    // ✅ NEW: Comprehensive Optimization Summary with Comparison Table & Timeline
                    OptimizationSummaryView(
                        healthComparisons: healthHabitComparisons,
                        scheduleComparison: scheduleComparisonData,
                        overallImprovement: overallImprovementPercent,
                        peakHour: peakEnergyHour,
                        lowEnergyHour: lowEnergyHour
                    )
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                
                // Start button
                Button(action: {
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.success)
                    
                    // Save the optimized schedule for use in Schedule tab
                    saveOptimizedScheduleTemplate()
                    
                    onComplete()
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("Start Your Journey")
                            .fontWeight(.semibold)
                        Image(systemName: "sparkles")
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: .purple.opacity(0.5), radius: 16, y: 8)
                }
                .padding(.horizontal)
                .padding(.bottom, 32)
            }
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .onAppear {
            Task {
                await loadAnalysisData()
                await calculateEnergyProfiles()
            }
        }
    }
    
    // MARK: - Data Loading and Calculation
    
    private func loadAnalysisData() async {
        await MainActor.run {
            calculationProgress = 0.1
            calculationStep = "Loading health data..."
        }
        
        let analyzer = PermissionDataAnalyzer.shared
        
        // Check permissions for auto logging tags
        await checkPermissions()
        
        await MainActor.run {
            calculationProgress = 0.2
            calculationStep = "Analyzing sleep patterns..."
        }
        
        async let sleep = analyzer.analyzeSleep30Days()

        await MainActor.run {
            calculationProgress = 0.4
            calculationStep = "Analyzing exercise data..."
        }

        async let exercise = analyzer.analyzeExercise30Days()

        await MainActor.run {
            calculationProgress = 0.6
            calculationStep = "Analyzing light exposure..."
        }

        async let light = analyzer.analyzeLightExposure30Days()

        await MainActor.run {
            calculationProgress = 0.7
            calculationStep = "Analyzing meal patterns..."
        }

        async let postMeal = analyzer.analyzePostMealExercise()

        let (sleepResult, exerciseResult, lightResult, postMealResult) = await (sleep, exercise, light, postMeal)

        await MainActor.run {
            calculationProgress = 0.8
            calculationStep = "Generating health report..."
        }

        // Pass lightResult so generate30DayHealthReport reuses it instead of querying again
        let reportResult = await analyzer.generate30DayHealthReport(lightExposure: lightResult)
        
        await MainActor.run {
            self.sleepAnalysis = sleepResult
            self.exerciseAnalysis = exerciseResult
            self.lightExposureAnalysis = lightResult
            self.postMealAnalysis = postMealResult
            self.healthReport = reportResult
            
            // Create OnboardingHealthData from 30-day analysis + user inputs
            if let report = reportResult {
                self.onboardingHealthData = createOnboardingHealthDataFrom30DayAnalysis(
                    report: report,
                    sleepAnalysis: sleepResult,
                    exerciseAnalysis: exerciseResult,
                    lightAnalysis: lightResult
                )
            }
            
            calculationProgress = 0.9
            calculationStep = "Preparing energy profiles..."
        }
    }
    
    private func checkPermissions() async {
        let healthKitManager = HealthKitManager.shared
        
        // Check sleep permission
        if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            let status = healthKitManager.authorizationStatus(for: sleepType)
            await MainActor.run {
                hasSleepPermission = status == .sharingAuthorized
            }
        }
        
        // Check exercise permission (workouts)
        let workoutType = HKObjectType.workoutType()
        let workoutStatus = healthKitManager.authorizationStatus(for: workoutType)
        await MainActor.run {
            hasExercisePermission = workoutStatus == .sharingAuthorized
        }
        
        // Check light exposure permission (time in daylight or step count)
        var hasTimeInDaylight = false
        var hasStepCount = false
        
        if #available(iOS 17.0, *), let timeInDaylightType = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) {
            let status = healthKitManager.authorizationStatus(for: timeInDaylightType)
            hasTimeInDaylight = status == .sharingAuthorized
        }
        
        if let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) {
            let status = healthKitManager.authorizationStatus(for: stepCountType)
            hasStepCount = status == .sharingAuthorized
        }
        
        await MainActor.run {
            hasLightExposurePermission = hasTimeInDaylight || hasStepCount
        }
    }
    
    /// Create OnboardingHealthData from 30-day analysis and user inputs
    private func createOnboardingHealthDataFrom30DayAnalysis(
        report: OnboardingHealthReport,
        sleepAnalysis: Sleep30DayAnalysis,
        exerciseAnalysis: Exercise30DayAnalysis,
        lightAnalysis: LightExposure30DayAnalysis
    ) -> OnboardingHealthData {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Load user inputs from UserDefaults
        let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") ?? [:]
        let prefs = UserPreferencesManager.shared
        let wakeHour = calendar.component(.hour, from: prefs.wakeTime)
        
        // Meal times from user inputs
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
        
        // Other user inputs
        let mealQuality = healthHabitsData["mealQuality"] as? Int ?? 3
        let mealMacroFocus = (healthHabitsData["mealMacroFocus"] as? String).flatMap { MacroFocus(rawValue: $0) }
        let mealIsProcessed = healthHabitsData["mealIsProcessed"] as? Bool ?? false
        let practicesIF = healthHabitsData["practicesIntermittentFasting"] as? Bool ?? false
        let postMealMovement = healthHabitsData["postMealMovement"] as? Bool ?? false
        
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
        
        let hasGoodHydrationHabits = healthHabitsData["hasGoodHydrationHabits"] as? Bool ?? true
        
        // Exercise frequency: use user input if available, else from 30-day analysis
        let exerciseFrequency = (healthHabitsData["weeklyExerciseFrequency"] as? Int) ?? Int(exerciseAnalysis.averageWorkoutsPerWeek)
        
        // Sleep: use 30-day median hours (from Sleep30DayAnalysis)
        let sleepHours = sleepAnalysis.medianHours
        // Convert quality score to report format
        let sleepQuality: String
        if let quality = sleepAnalysis.qualityScore {
            // Map from "Excellent", "Good", "Fair", "Poor", "Very Poor" to "good", "moderate", "needs improvement"
            switch quality {
            case "Excellent", "Good":
                sleepQuality = "good"
            case "Fair":
                sleepQuality = "moderate"
            case "Poor", "Very Poor":
                sleepQuality = "needs improvement"
            default:
                sleepQuality = "moderate"
            }
        } else {
            sleepQuality = "moderate"
        }
        
        // Light exposure: use 30-day average
        let morningLightMinutes = lightAnalysis.averageMorningMinutes
        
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
            averageMorningLightMinutes: morningLightMinutes
        )
    }
    
    private func calculateEnergyProfiles() async {
        guard let report = healthReport, let onboardingData = onboardingHealthData else {
            // Fallback to simplified calculation if data not available
            await MainActor.run {
                self.isAnalyzing = false
                self.isCalculating = false
            }
            return
        }
        
        await MainActor.run {
            calculationProgress = 0.95
            calculationStep = "Calculating baseline energy profile..."
        }
        
        // Use OnboardingBaselineEnergyGenerator (same approach as onboarding analysis)
        let baselineGenerator = OnboardingBaselineEnergyGenerator.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // ✅ FIX: Generate baseline WITH user's activities included
        // First, get user's typical day and create focus blocks
        guard let typicalDay = UserDefaults.standard.userTypicalDay else {
            AppLogger.warning("⚠️ [BASELINE_ENERGY] Cannot calculate energy profiles - missing typical day data", category: .energy)
            await MainActor.run {
                self.isAnalyzing = false
                self.isCalculating = false
            }
            return
        }
        
        // Create focus blocks from user's activities (skip fixed activities)
        let originalActivities = typicalDay.getActivities()
        var baselineFocusBlocks: [FocusBlock] = []
        
        for activity in originalActivities {
            // Skip fixed activities - they don't contribute to energy calculation
            guard let focusBlockType = activity.type.toFocusBlockType() else {
                AppLogger.info("[BASELINE_ENERGY] ⏭️ Skipping fixed activity: \(activity.type.displayName) at \(activity.startHour):00", category: .energy)
                continue
            }
            
            let startTime = calendar.date(bySettingHour: activity.startHour, minute: 0, second: 0, of: today) ?? today
            let duration = TimeInterval(activity.durationHours * 3600)
            
            var block = FocusBlock(
                title: "\(activity.type.displayName) Block",
                startTime: startTime,
                duration: duration,
                tcmPhase: "baseline",
                type: focusBlockType,
                eventIdentifier: nil,
                reminderOffsetMinutes: nil
            )
            block.isCompleted = true
            block.completedAt = startTime.addingTimeInterval(duration)
            baselineFocusBlocks.append(block)
        }
        
        let fixedCount = originalActivities.filter { $0.isFixed }.count
        AppLogger.info("[BASELINE_ENERGY] 🎯 Created \(baselineFocusBlocks.count) focus blocks for baseline (skipped \(fixedCount) fixed activities)", category: .energy)
        for block in baselineFocusBlocks {
            let hour = calendar.component(.hour, from: block.startTime)
            AppLogger.info("[BASELINE_ENERGY]   - \(block.type.displayName) at \(hour):00", category: .energy)
        }
        
        // Generate baseline health data
        let dataGenerator = OnboardingHealthDataGenerator.shared
        let baselineMeals = dataGenerator.generateMealsUpToHour(23, date: today, from: onboardingData)
        let baselineCoffee = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: onboardingData)
        let baselineHydration = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: onboardingData)
        let baselineLight = dataGenerator.generateLightExposure(date: today, from: report)
        
        // Set baseline sleep (from report's average hours)
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        let originalDeepSleepDuration = healthKitManager.deepSleepDuration
        let originalLastNightActualSleep = healthKitManager.lastNightActualSleep

        let averageSleepSeconds = report.sleepAnalysis.averageHours * 3600
        let averageSleepDebt = max(0, (8.0 * 3600) - averageSleepSeconds)
        healthKitManager.lastNightSleep = averageSleepSeconds
        healthKitManager.sleepDebt = averageSleepDebt
        // Set deep sleep so dissipation model reflects user's actual sleep quality
        let baselineDeepPercent = OnboardingBaselineEnergyGenerator.deepSleepPercent(forQuality: report.sleepAnalysis.quality)
        healthKitManager.lastNightActualSleep = averageSleepSeconds
        healthKitManager.deepSleepDuration = averageSleepSeconds * baselineDeepPercent

        // Create temporary data WITH focus blocks
        let baselineTemporaryData = TemporaryHealthData(
            meals: baselineMeals,
            coffeeLogs: baselineCoffee,
            hydrationLogs: baselineHydration,
            exerciseSessions: nil,
            lightExposure: baselineLight,
            focusBlocks: baselineFocusBlocks.isEmpty ? nil : baselineFocusBlocks  // ✅ NOW INCLUDES ACTIVITIES
        )
        
        AppLogger.info("[BASELINE_ENERGY] 📊 Generating baseline WITH user's activities (\(baselineFocusBlocks.count) blocks)", category: .energy)
        
        // ✅ VALIDATION: Log initial baseline health habits in detail
        AppLogger.info("📊 [INITIAL_VALIDATION] Initial Baseline Health Habits:", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Sleep: \(String(format: "%.1f", averageSleepSeconds / 3600))h, Debt: \(String(format: "%.1f", averageSleepDebt / 3600))h", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Meals: \(baselineMeals.count)", category: .energy)
        for (index, meal) in baselineMeals.enumerated() {
            let mealHour = calendar.component(.hour, from: meal.timestamp)
            AppLogger.info("📊 [INITIAL_VALIDATION]     → Meal \(index + 1): \(mealHour):00, Quality: \(meal.mealQuality), Movement: \(meal.postMealMovement)", category: .energy)
        }
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Coffee: \(baselineCoffee.count)", category: .energy)
        for (index, coffee) in baselineCoffee.enumerated() {
            let coffeeHour = calendar.component(.hour, from: coffee.timestamp)
            AppLogger.info("📊 [INITIAL_VALIDATION]     → Coffee \(index + 1): \(coffeeHour):00", category: .energy)
        }
        let initialBaselineHydrationTotal = baselineHydration.reduce(0) { $0 + $1.amount }
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Hydration: \(baselineHydration.count) logs, Total: \(initialBaselineHydrationTotal)ml", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Light: \(baselineLight.morningLightMinutes)min morning", category: .energy)
        
        // Generate baseline energy profile WITH activities
        // ✅ FIX: Use user's actual sleep, not optimal sleep
        let baselineScores = await baselineGenerator.generateOptimalEnergyProfileWithTemporaryData(
            from: report,
            onboardingData: onboardingData,
            temporaryData: baselineTemporaryData,
            useOptimalSleep: false  // ✅ Use user's actual sleep for baseline
        )
        
        // Restore original sleep values
        healthKitManager.sleepDebt = originalSleepDebt
        healthKitManager.lastNightSleep = originalLastNightSleep
        healthKitManager.deepSleepDuration = originalDeepSleepDuration
        healthKitManager.lastNightActualSleep = originalLastNightActualSleep

        await MainActor.run {
            calculationProgress = 0.97
            calculationStep = "Calculating optimal energy profile..."
        }

        // ✅ Generate initial optimal with user's current activities (not yet optimized)
        // This gives a realistic baseline vs optimal comparison before optimization
        let optimalFallbackInitial = OptimalDataFallbackService.shared
        let initialOptimalHealthData = optimalFallbackInitial.generateOptimalTemporaryData(for: today)
        
        let initialOptimalTemporaryData = TemporaryHealthData(
            meals: initialOptimalHealthData.meals,
            coffeeLogs: initialOptimalHealthData.coffeeLogs,
            hydrationLogs: initialOptimalHealthData.hydrationLogs,
            exerciseSessions: nil,
            lightExposure: initialOptimalHealthData.lightExposure,
            focusBlocks: baselineFocusBlocks.isEmpty ? nil : baselineFocusBlocks  // ✅ Use user's original activities
        )
        
        AppLogger.info("[BASELINE_ENERGY] 📊 Generating initial optimal WITH user's activities (original timing)", category: .energy)
        
        // ✅ VALIDATION: Log initial optimal health habits in detail
        AppLogger.info("📊 [INITIAL_VALIDATION] Initial Optimal Health Habits:", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Sleep: 8.0h, Debt: 0.0h (optimal)", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Meals: \(initialOptimalHealthData.meals?.count ?? 0)", category: .energy)
        if let optimalMeals = initialOptimalHealthData.meals {
            for (index, meal) in optimalMeals.enumerated() {
                let mealHour = calendar.component(.hour, from: meal.timestamp)
                AppLogger.info("📊 [INITIAL_VALIDATION]     → Meal \(index + 1): \(mealHour):00, Quality: \(meal.mealQuality), Movement: \(meal.postMealMovement)", category: .energy)
            }
        }
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Coffee: \(initialOptimalHealthData.coffeeLogs?.count ?? 0)", category: .energy)
        if let optimalCoffee = initialOptimalHealthData.coffeeLogs {
            for (index, coffee) in optimalCoffee.enumerated() {
                let coffeeHour = calendar.component(.hour, from: coffee.timestamp)
                AppLogger.info("📊 [INITIAL_VALIDATION]     → Coffee \(index + 1): \(coffeeHour):00", category: .energy)
            }
        }
        let initialOptimalHydrationTotal = initialOptimalHealthData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Hydration: \(initialOptimalHealthData.hydrationLogs?.count ?? 0) logs, Total: \(initialOptimalHydrationTotal)ml", category: .energy)
        AppLogger.info("📊 [INITIAL_VALIDATION]   - Light: \(initialOptimalHealthData.lightExposure?.morningLightMinutes ?? 0)min morning", category: .energy)
        
        // ✅ FIX: Let the generator handle optimal sleep (useOptimalSleep: true is default)
        let optimalScores = await baselineGenerator.generateOptimalEnergyProfileWithTemporaryData(
            from: report,
            onboardingData: onboardingData,
            temporaryData: initialOptimalTemporaryData,
            useOptimalSleep: true  // ✅ Use optimal 8h sleep for optimal profile
        )
        
        // Convert HistoricalEnergyScore arrays to [Int: Double] format
        var baseline: [Int: Double] = [:]
        var optimal: [Int: Double] = [:]
        
        for score in baselineScores {
            baseline[score.hour] = score.energyScore
        }
        
        for score in optimalScores {
            optimal[score.hour] = score.energyScore
        }
        
        // Fill in any missing hours with 0 (shouldn't happen, but safety check)
        for hour in 0..<24 {
            if baseline[hour] == nil {
                baseline[hour] = 0.0
            }
            if optimal[hour] == nil {
                optimal[hour] = 0.0
            }
        }
        
        // Compute S_gold: weighted work-hour average of the optimal energy profile
        let workStartHour = calendar.component(.hour, from: UserPreferencesManager.shared.workStartTime)
        let workEndHour   = calendar.component(.hour, from: UserPreferencesManager.shared.workEndTime)
        let analyticsManager = EnergyAnalyticsManager.shared
        var sGoldWeights: [(score: Double, weight: Double)] = []
        for hour in 0..<24 {
            guard let score = optimal[hour], score > 0 else { continue }
            if analyticsManager.isWorkHour(hour: hour, workStartHour: workStartHour, workEndHour: workEndHour) {
                sGoldWeights.append((score: score, weight: analyticsManager.workHourWeight(hour: hour)))
            }
        }
        if !sGoldWeights.isEmpty {
            let totalWeight = sGoldWeights.reduce(0) { $0 + $1.weight }
            let sGold = sGoldWeights.reduce(0) { $0 + $1.score * $1.weight } / totalWeight
            UserPreferencesManager.shared.idealWorkEnergy = sGold
            AppLogger.info("📊 [S_GOLD] Computed idealWorkEnergy: \(String(format: "%.3f", sGold))", category: .energy)
        }

        // ✅ DEBUG: Log baseline and optimal averages
        let baselineAvg = baseline.values.reduce(0.0, +) / Double(baseline.count)
        let optimalAvg = optimal.values.reduce(0.0, +) / Double(optimal.count)
        let improvementPercent = ((optimalAvg - baselineAvg) / baselineAvg) * 100.0
        
        AppLogger.info("📊 [INITIAL_PROFILES]", category: .energy)
        AppLogger.info("📊   Initial Baseline avg: \(String(format: "%.2f", baselineAvg)) (user habits + user's activities)", category: .energy)
        AppLogger.info("📊   Initial Optimal avg:  \(String(format: "%.2f", optimalAvg)) (optimal habits + user's activities)", category: .energy)
        AppLogger.info("📊   Initial Improvement: \(String(format: "%.1f", improvementPercent))%", category: .energy)
        
        // ✅ INITIAL HEALTH HABIT COMPARISON SUMMARY
        AppLogger.info("📊 [INITIAL_HEALTH_COMPARISON] Key Differences:", category: .energy)
        AppLogger.info("📊   Sleep: \(String(format: "%.1f", averageSleepSeconds / 3600))h → 8.0h optimal", category: .energy)
        let initialBaselineMealQualityAvg = baselineMeals.isEmpty ? 0 : baselineMeals.map { $0.mealQuality }.reduce(0, +) / baselineMeals.count
        let initialOptimalMealQualityAvg = initialOptimalHealthData.meals?.isEmpty == false ? (initialOptimalHealthData.meals?.map { $0.mealQuality }.reduce(0, +) ?? 0) / (initialOptimalHealthData.meals?.count ?? 1) : 5
        AppLogger.info("📊   Meal Quality: \(initialBaselineMealQualityAvg)/5 → \(initialOptimalMealQualityAvg)/5 optimal", category: .energy)
        let initialBaselineHasPostMealMovement = baselineMeals.filter { $0.postMealMovement }.count
        let initialOptimalHasPostMealMovement = initialOptimalHealthData.meals?.filter { $0.postMealMovement }.count ?? 0
        AppLogger.info("📊   Post-Meal Movement: \(initialBaselineHasPostMealMovement)/\(baselineMeals.count) meals → \(initialOptimalHasPostMealMovement)/\(initialOptimalHealthData.meals?.count ?? 0) optimal", category: .energy)
        if let firstBaselineCoffee = baselineCoffee.first, let firstOptimalCoffee = initialOptimalHealthData.coffeeLogs?.first {
            let initialBaselineCoffeeHour = calendar.component(.hour, from: firstBaselineCoffee.timestamp)
            let initialOptimalCoffeeHour = calendar.component(.hour, from: firstOptimalCoffee.timestamp)
            AppLogger.info("📊   First Coffee: \(initialBaselineCoffeeHour):00 → \(initialOptimalCoffeeHour):00 optimal", category: .energy)
        }
        AppLogger.info("📊   Hydration: \(initialBaselineHydrationTotal)ml → \(initialOptimalHydrationTotal)ml optimal", category: .energy)
        AppLogger.info("📊   Morning Light: \(baselineLight.morningLightMinutes)min → \(initialOptimalHealthData.lightExposure?.morningLightMinutes ?? 0)min optimal", category: .energy)
        
        await MainActor.run {
            self.baselineEnergyProfile = baseline
            self.optimalEnergyProfile = optimal
            self.isAnalyzing = false
            calculationProgress = 0.98
            calculationStep = "Optimizing work schedule..."
            
            // ✅ ADD: Log to confirm state is set
            AppLogger.info("📊 [CHART_UPDATE] Initial baseline scores set: \(baseline.count) hours", category: .energy)
            AppLogger.info("📊 [CHART_UPDATE] Initial optimal scores set: \(optimal.count) hours", category: .energy)
        }
        
        // Optimize work schedule after energy profiles are calculated
        await optimizeWorkSchedule()
    }
    
    /// Optimize user's typical day activities to maximize energy
    private func optimizeWorkSchedule() async {
        guard let report = healthReport,
              let onboardingData = onboardingHealthData,
              !baselineScoresArray.isEmpty,
              let typicalDay = UserDefaults.standard.userTypicalDay else {
            AppLogger.warning("🎯 [ACTIVITY_OPTIMIZER] ⚠️ Cannot optimize activities - missing typical day data", category: .energy)
            return
        }
        
        await MainActor.run {
            isOptimizingWorkSchedule = true
        }
        
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)
        
        // Convert baseline scores to [Int: Double] format
        var baselineProfile: [Int: Double] = [:]
        for (index, score) in baselineScoresArray.enumerated() {
            baselineProfile[index] = score
        }
        
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Optimizing user's typical day activities", category: .energy)
        
        // ✅ Use ActivityOptimizer to find better times for user's activities
        let optimizationResult = ActivityOptimizer.shared.optimizeActivities(
            typicalDay: typicalDay,
            baselineEnergyProfile: baselineProfile,
            wakeHour: wakeHour
        )
        
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Found \(optimizationResult.getTopSuggestions().count) optimization suggestions", category: .energy)
        
        await MainActor.run {
            self.activityOptimizationResult = optimizationResult
            self.isOptimizingWorkSchedule = false
        }
        
        // ✅ Regenerate energy profiles with optimized activities
        await regenerateOptimalProfileWithOptimizedActivities(
            typicalDay: typicalDay,
            optimizationResult: optimizationResult
        )
        
        // ✅ Mark calculations as complete
        await MainActor.run {
            calculationProgress = 1.0
            calculationStep = "Complete!"
            
            // ✅ Force final UI refresh to ensure chart displays both curves
            self.chartRefreshId = UUID()
            
            AppLogger.info("📊 [CHART_UPDATE] Final refresh - Baseline: \(self.baselineEnergyProfile.count) hours, Optimal: \(self.optimalEnergyProfile.count) hours", category: .energy)
            
            // Small delay to show 100% before hiding progress
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                isCalculating = false
            }
        }
    }
    
    /// Regenerate energy profiles using user's typical day with optimized activity timing
    /// Calculates BOTH:
    /// 1. Baseline: User's activities at current times + poor health habits
    /// 2. Optimal: User's activities at optimized times + optimal health habits
    private func regenerateOptimalProfileWithOptimizedActivities(
        typicalDay: UserTypicalDay,
        optimizationResult: ActivityOptimizationResult
    ) async {
        guard let report = healthReport,
              let onboardingData = onboardingHealthData else {
            AppLogger.warning("🎯 [ACTIVITY_OPTIMIZER] ⚠️ Cannot regenerate energy profiles - missing data", category: .energy)
            return
        }
        
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Regenerating energy profiles with optimized activities", category: .energy)
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let wakeMinute = calendar.component(.minute, from: userPreferences.wakeTime)
        let wakeHour = wakeMinute >= 30 ? (calendar.component(.hour, from: userPreferences.wakeTime) + 1) % 24 : calendar.component(.hour, from: userPreferences.wakeTime)
        
        // ✅ STEP 1: Generate baseline profile (user's activities at CURRENT times + poor health habits)
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Calculating baseline profile (current timing + poor habits)", category: .energy)
        
        let originalActivities = typicalDay.getActivities()
        var baselineFocusBlocks: [FocusBlock] = []
        
        // Create focus blocks from user's ORIGINAL activity timing (skip fixed activities)
        for activity in originalActivities {
            // Skip fixed activities - they don't contribute to energy calculation
            guard let focusBlockType = activity.type.toFocusBlockType() else {
                AppLogger.info("🔒 [ACTIVITY_OPTIMIZER]   Skipping fixed: \(activity.type.displayName) at \(activity.startHour):00", category: .energy)
                continue
            }

            // Skip activities before wake time — energy model returns 0.5 (floor) for sleep hours,
            // creating fake "+100% improvement" when the optimizer moves them to daytime.
            guard activity.startHour >= wakeHour else {
                AppLogger.info("⏰ [ACTIVITY_OPTIMIZER]   Skipping pre-wake activity: \(activity.type.displayName) at \(activity.startHour):00 (wake: \(wakeHour):00)", category: .energy)
                continue
            }

            let startTime = calendar.date(bySettingHour: activity.startHour, minute: 0, second: 0, of: today) ?? today
            let duration = TimeInterval(activity.durationHours * 3600)
            
            var block = FocusBlock(
                title: "\(activity.type.displayName) Block",
                startTime: startTime,
                duration: duration,
                tcmPhase: "baseline",
                type: focusBlockType,
                eventIdentifier: nil,
                reminderOffsetMinutes: nil
            )
            block.isCompleted = true
            block.completedAt = startTime.addingTimeInterval(duration)
            baselineFocusBlocks.append(block)
            
            AppLogger.info("🎯 [ACTIVITY_OPTIMIZER]   Baseline: \(activity.type.displayName) at \(activity.startHour):00", category: .energy)
        }
        
        // ✅ STEP 2: Create focus blocks from OPTIMIZED activity timing (skip fixed activities)
        var optimizedFocusBlocks: [FocusBlock] = []
        for optimizedActivity in optimizationResult.optimizedActivities {
            // Skip fixed activities - they stay at their original time
            guard let focusBlockType = optimizedActivity.type.toFocusBlockType() else {
                AppLogger.info("🔒 [ACTIVITY_OPTIMIZER]   Fixed stays: \(optimizedActivity.type.displayName) at \(optimizedActivity.originalStartHour):00", category: .energy)
                continue
            }

            // Skip if the original slot was pre-wake — optimizer shouldn't move sleep-window activities
            guard optimizedActivity.originalStartHour >= wakeHour else {
                AppLogger.info("⏰ [ACTIVITY_OPTIMIZER]   Skipping pre-wake optimized: \(optimizedActivity.type.displayName) (was \(optimizedActivity.originalStartHour):00)", category: .energy)
                continue
            }

            let startTime = calendar.date(bySettingHour: optimizedActivity.optimizedStartHour, minute: 0, second: 0, of: today) ?? today
            let duration = TimeInterval(optimizedActivity.durationHours * 3600)
            
            var block = FocusBlock(
                title: "\(optimizedActivity.type.displayName) Block",
                startTime: startTime,
                duration: duration,
                tcmPhase: "optimized",
                type: focusBlockType,
                eventIdentifier: nil,
                reminderOffsetMinutes: nil
            )
            block.isCompleted = true
            block.completedAt = startTime.addingTimeInterval(duration)
            optimizedFocusBlocks.append(block)
            
            AppLogger.info("🎯 [ACTIVITY_OPTIMIZER]   Optimized: \(optimizedActivity.type.displayName) at \(optimizedActivity.optimizedStartHour):00 (was \(optimizedActivity.originalStartHour):00)", category: .energy)
        }
        
        // ✅ VALIDATION: Log focus block counts before passing to energy generator
        AppLogger.info("📊 [VALIDATION] Focus blocks created:", category: .energy)
        AppLogger.info("📊 [VALIDATION]   Baseline blocks: \(baselineFocusBlocks.count) at original times", category: .energy)
        AppLogger.info("📊 [VALIDATION]   Optimized blocks: \(optimizedFocusBlocks.count) at optimized times", category: .energy)
        
        let baselineGenerator = OnboardingBaselineEnergyGenerator.shared
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        let originalDeepSleepDuration = healthKitManager.deepSleepDuration
        let originalLastNightActualSleep = healthKitManager.lastNightActualSleep
        let dataGenerator = OnboardingHealthDataGenerator.shared

        // Generate poor health habits (baseline)
        let baselineMeals = dataGenerator.generateMealsUpToHour(23, date: today, from: onboardingData)
        let baselineCoffee = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: onboardingData)
        let baselineHydration = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: onboardingData)
        let baselineLight = dataGenerator.generateLightExposure(date: today, from: report)

        // Set baseline sleep (from report's average hours)
        let averageSleepSeconds = report.sleepAnalysis.averageHours * 3600
        let averageSleepDebt = max(0, (8.0 * 3600) - averageSleepSeconds)
        healthKitManager.lastNightSleep = averageSleepSeconds
        healthKitManager.sleepDebt = averageSleepDebt
        // Set deep sleep so dissipation model reflects user's actual sleep quality
        let baselineDeepPercent = OnboardingBaselineEnergyGenerator.deepSleepPercent(forQuality: report.sleepAnalysis.quality)
        healthKitManager.lastNightActualSleep = averageSleepSeconds
        healthKitManager.deepSleepDuration = averageSleepSeconds * baselineDeepPercent
        
        // ✅ STEP 3: Calculate baseline profile (poor health + original activities)
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Generating baseline profile (poor habits + original timing)", category: .energy)
        let baselineTemporaryData = TemporaryHealthData(
            meals: baselineMeals,
            coffeeLogs: baselineCoffee,
            hydrationLogs: baselineHydration,
            exerciseSessions: nil,
            lightExposure: baselineLight,
            focusBlocks: baselineFocusBlocks.isEmpty ? nil : baselineFocusBlocks
        )
        
        // ✅ VALIDATION: Log baseline input data with detailed health habit info
        AppLogger.info("📊 [VALIDATION] Baseline Energy Calculation Input:", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Sleep: \(String(format: "%.1f", healthKitManager.lastNightSleep / 3600))h, Debt: \(String(format: "%.1f", healthKitManager.sleepDebt / 3600))h", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Meals: \(baselineMeals.count)", category: .energy)
        for (index, meal) in baselineMeals.enumerated() {
            let mealHour = calendar.component(.hour, from: meal.timestamp)
            AppLogger.info("📊 [VALIDATION]     → Meal \(index + 1): \(mealHour):00, Quality: \(meal.mealQuality), Movement: \(meal.postMealMovement)", category: .energy)
        }
        AppLogger.info("📊 [VALIDATION]   - Coffee: \(baselineCoffee.count)", category: .energy)
        for (index, coffee) in baselineCoffee.enumerated() {
            let coffeeHour = calendar.component(.hour, from: coffee.timestamp)
            AppLogger.info("📊 [VALIDATION]     → Coffee \(index + 1): \(coffeeHour):00", category: .energy)
        }
        let baselineHydrationTotal = baselineHydration.reduce(0) { $0 + $1.amount }
        AppLogger.info("📊 [VALIDATION]   - Hydration: \(baselineHydration.count) logs, Total: \(baselineHydrationTotal)ml", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Light: \(baselineLight.morningLightMinutes)min morning", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Focus Blocks: \(baselineFocusBlocks.count) (original timing)", category: .energy)
        
        // ✅ FIX: Pass useOptimalSleep: false to keep the caller's baseline sleep values
        let newBaselineScores = await baselineGenerator.generateOptimalEnergyProfileWithTemporaryData(
            from: report,
            onboardingData: onboardingData,
            temporaryData: baselineTemporaryData,
            useOptimalSleep: false  // ✅ Use user's actual sleep data, NOT perfect sleep
        )
        
        var baseline: [Int: Double] = [:]
        for score in newBaselineScores {
            baseline[score.hour] = score.energyScore
        }
        
        // ✅ STEP 4: Calculate optimal profile (optimal health + optimized activities)
        AppLogger.info("🎯 [ACTIVITY_OPTIMIZER] Generating optimal profile (optimal habits + optimized timing)", category: .energy)
        
        // Set perfect sleep for optimal profile
        healthKitManager.lastNightSleep = AppConstants.Sleep.targetHours
        healthKitManager.sleepDebt = 0
        
        // Generate optimal health habits
        let optimalFallback = OptimalDataFallbackService.shared
        let optimalHealthData = optimalFallback.generateOptimalTemporaryData(for: today)
        
        let optimalTemporaryData = TemporaryHealthData(
            meals: optimalHealthData.meals,
            coffeeLogs: optimalHealthData.coffeeLogs,
            hydrationLogs: optimalHealthData.hydrationLogs,
            exerciseSessions: nil,
            lightExposure: optimalHealthData.lightExposure,
            focusBlocks: optimizedFocusBlocks.isEmpty ? nil : optimizedFocusBlocks,
            circadianAnchoringShift: 0.25  // 15 min earlier peak — circadian anchoring from optimal habits
        )
        
        // ✅ VALIDATION: Log optimal input data with detailed health habit info
        AppLogger.info("📊 [VALIDATION] Optimal Energy Calculation Input:", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Sleep: \(String(format: "%.1f", healthKitManager.lastNightSleep / 3600))h, Debt: 0.0h (optimal)", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Meals: \(optimalHealthData.meals?.count ?? 0)", category: .energy)
        if let optimalMeals = optimalHealthData.meals {
            for (index, meal) in optimalMeals.enumerated() {
                let mealHour = calendar.component(.hour, from: meal.timestamp)
                AppLogger.info("📊 [VALIDATION]     → Meal \(index + 1): \(mealHour):00, Quality: \(meal.mealQuality), Movement: \(meal.postMealMovement)", category: .energy)
            }
        }
        AppLogger.info("📊 [VALIDATION]   - Coffee: \(optimalHealthData.coffeeLogs?.count ?? 0)", category: .energy)
        if let optimalCoffee = optimalHealthData.coffeeLogs {
            for (index, coffee) in optimalCoffee.enumerated() {
                let coffeeHour = calendar.component(.hour, from: coffee.timestamp)
                AppLogger.info("📊 [VALIDATION]     → Coffee \(index + 1): \(coffeeHour):00", category: .energy)
            }
        }
        let optimalHydrationTotal = optimalHealthData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
        AppLogger.info("📊 [VALIDATION]   - Hydration: \(optimalHealthData.hydrationLogs?.count ?? 0) logs, Total: \(optimalHydrationTotal)ml", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Light: \(optimalHealthData.lightExposure?.morningLightMinutes ?? 0)min morning", category: .energy)
        AppLogger.info("📊 [VALIDATION]   - Focus Blocks: \(optimizedFocusBlocks.count) (OPTIMIZED timing)", category: .energy)
        for block in optimizedFocusBlocks {
            let hour = calendar.component(.hour, from: block.startTime)
            AppLogger.info("📊 [VALIDATION]     → \(block.type.displayName) at \(hour):00", category: .energy)
        }
        
        // ✅ Optimal profile uses perfect sleep (useOptimalSleep: true is the default)
        let optimalScores = await baselineGenerator.generateOptimalEnergyProfileWithTemporaryData(
            from: report,
            onboardingData: onboardingData,
            temporaryData: optimalTemporaryData,
            useOptimalSleep: true  // ✅ Use optimal 8h sleep for optimal profile
        )
        
        // ✅ VALIDATION: Log returned optimal scores
        let optimalAvgReturned = optimalScores.map { $0.energyScore }.reduce(0, +) / Double(optimalScores.count)
        AppLogger.info("📊 [VALIDATION] Optimal Generator Returned: \(optimalScores.count) scores, avg: \(String(format: "%.2f", optimalAvgReturned))", category: .energy)
        
        var optimal: [Int: Double] = [:]
        for score in optimalScores {
            optimal[score.hour] = score.energyScore
        }
        
        // Restore original sleep values
        healthKitManager.sleepDebt = originalSleepDebt
        healthKitManager.lastNightSleep = originalLastNightSleep
        healthKitManager.deepSleepDuration = originalDeepSleepDuration
        healthKitManager.lastNightActualSleep = originalLastNightActualSleep

        // ✅ DEBUG: Log profile comparison
        let baselineAvg = baseline.values.reduce(0.0, +) / Double(baseline.count)
        let optimalAvg = optimal.values.reduce(0.0, +) / Double(optimal.count)
        let improvementPercent = ((optimalAvg - baselineAvg) / baselineAvg) * 100.0
        
        AppLogger.info("📊 [PROFILE_COMPARISON]", category: .energy)
        AppLogger.info("📊   Baseline avg: \(String(format: "%.2f", baselineAvg)) (user habits + original timing)", category: .energy)
        AppLogger.info("📊   Optimal avg:  \(String(format: "%.2f", optimalAvg)) (optimal habits + optimized timing)", category: .energy)
        AppLogger.info("📊   Improvement: \(String(format: "%.1f", improvementPercent))%", category: .energy)
        AppLogger.info("📊   Baseline range: \(String(format: "%.2f", baseline.values.min() ?? 0)) - \(String(format: "%.2f", baseline.values.max() ?? 0))", category: .energy)
        AppLogger.info("📊   Optimal range:  \(String(format: "%.2f", optimal.values.min() ?? 0)) - \(String(format: "%.2f", optimal.values.max() ?? 0))", category: .energy)
        
        // ✅ HEALTH HABIT COMPARISON SUMMARY
        AppLogger.info("📊 [HEALTH_HABIT_COMPARISON] Key Differences:", category: .energy)
        AppLogger.info("📊   Sleep: \(String(format: "%.1f", originalLastNightSleep / 3600))h → 8.0h optimal", category: .energy)
        let baselineMealQualityAvg = baselineMeals.isEmpty ? 0 : baselineMeals.map { $0.mealQuality }.reduce(0, +) / baselineMeals.count
        let optimalMealQualityAvg = optimalHealthData.meals?.isEmpty == false ? (optimalHealthData.meals?.map { $0.mealQuality }.reduce(0, +) ?? 0) / (optimalHealthData.meals?.count ?? 1) : 5
        AppLogger.info("📊   Meal Quality: \(baselineMealQualityAvg)/5 → \(optimalMealQualityAvg)/5 optimal", category: .energy)
        let baselineHasPostMealMovement = baselineMeals.filter { $0.postMealMovement }.count
        let optimalHasPostMealMovement = optimalHealthData.meals?.filter { $0.postMealMovement }.count ?? 0
        AppLogger.info("📊   Post-Meal Movement: \(baselineHasPostMealMovement)/\(baselineMeals.count) meals → \(optimalHasPostMealMovement)/\(optimalHealthData.meals?.count ?? 0) optimal", category: .energy)
        if let firstBaselineCoffee = baselineCoffee.first, let firstOptimalCoffee = optimalHealthData.coffeeLogs?.first {
            let baselineCoffeeHour = calendar.component(.hour, from: firstBaselineCoffee.timestamp)
            let optimalCoffeeHour = calendar.component(.hour, from: firstOptimalCoffee.timestamp)
            AppLogger.info("📊   First Coffee: \(baselineCoffeeHour):00 → \(optimalCoffeeHour):00 optimal", category: .energy)
        }
        AppLogger.info("📊   Hydration: \(baselineHydrationTotal)ml → \(optimalHydrationTotal)ml optimal", category: .energy)
        AppLogger.info("📊   Morning Light: \(baselineLight.morningLightMinutes)min → \(optimalHealthData.lightExposure?.morningLightMinutes ?? 0)min optimal", category: .energy)
        
        await MainActor.run {
            self.baselineEnergyProfile = baseline  // ✅ UPDATE: Use new baseline with user's activities
            self.optimalEnergyProfile = optimal     // ✅ UPDATE: Use optimal with optimized activities
            self.optimizedScheduleEnergyProfile = [:] // Clear this as we're not using it anymore
            self.chartRefreshId = UUID()
            
            // ✅ DEBUG: Log state update for chart rendering
            AppLogger.info("📊 [CHART_UPDATE] Profiles updated after optimization:", category: .energy)
            AppLogger.info("📊 [CHART_UPDATE]   Baseline: \(baseline.count) hours (avg: \(String(format: "%.2f", baselineAvg)))", category: .energy)
            AppLogger.info("📊 [CHART_UPDATE]   Optimal: \(optimal.count) hours (avg: \(String(format: "%.2f", optimalAvg)))", category: .energy)
            AppLogger.info("📊 [CHART_UPDATE]   Chart refresh ID: \(self.chartRefreshId)", category: .energy)
            
            AppLogger.success("🎯 [ACTIVITY_OPTIMIZER] ✅ Energy profiles regenerated with user's typical day", category: .energy)
        }
    }
    
    // MARK: - Save Optimized Schedule Template
    
    /// Save the optimized schedule for use in Schedule tab
    private func saveOptimizedScheduleTemplate() {
        guard let result = activityOptimizationResult,
              let typicalDay = UserDefaults.standard.userTypicalDay else {
            AppLogger.warning("⚠️ [SCHEDULE] No optimized schedule to save", category: .energy)
            return
        }
        
        OptimizedScheduleManager.shared.saveOptimizedSchedule(
            activities: result.optimizedActivities,
            workStartHour: typicalDay.workStartHour,
            workEndHour: typicalDay.workEndHour
        )
        
        AppLogger.success("✅ [SCHEDULE] Saved optimized schedule template for Schedule tab", category: .energy)
    }
    
    // MARK: - Helper: Match Recommendation to Scenario
    
    /// Get the matching scenario for a recommendation
    private func getScenarioForSuggestion(_ suggestion: HealthActionSuggestion, report: OnboardingHealthReport) -> EnergyScenario? {
        // Match by category - map suggestion category to scenario ID
        let scenarioId: String
        switch suggestion.category {
        case .sleep:
            scenarioId = "sleep"
        case .lightExposure:
            scenarioId = "lightExposure"
        case .exercise:
            scenarioId = "exercise"
        case .postMealActivity:
            scenarioId = "mealQualityAndMovement"
        case .mealTiming:
            scenarioId = "coffeeTiming"
        }
        
        return createScenarioForSuggestion(suggestion, scenarioId: scenarioId, report: report)
    }
    
    /// Create a scenario for a suggestion using proper scenario calculation
    /// ✅ FIX: Use baseline parameters with only the optimized factor changed
    private func createScenarioForSuggestion(_ suggestion: HealthActionSuggestion, scenarioId: String, report: OnboardingHealthReport) -> EnergyScenario? {
        guard let report = healthReport,
              let onboardingData = onboardingHealthData,
              !baselineScoresArray.isEmpty else {
            return nil
        }
        
        // ✅ FIX: Calculate scenario scores using baseline parameters + optimized factor
        // Use the same approach as OnboardingEnergyComparisonChart.calculateScenarioScores()
        let scenarioScores = calculateScenarioScoresForSuggestion(
            factor: scenarioId,
            userHabits: onboardingData,
            report: report
        )
        
        // ✅ FIX: Use area under curve (Option 2) for consistency
        // Calculate percentage improvement in total energy available
        let baselineTotal = baselineScoresArray.reduce(0, +)
        let scenarioTotal = scenarioScores.reduce(0, +)
        
        let improvement: Int
        if baselineTotal > 0.1 {
            // Calculate as percentage improvement from baseline (area under curve method)
            let percentageBoost = ((scenarioTotal - baselineTotal) / baselineTotal) * 100.0
            improvement = Int(round(percentageBoost))
        } else {
            // Fallback: use absolute improvement
            let absoluteImprovement = ((scenarioTotal - baselineTotal) / (6.0 * 24.0)) * 100.0
            improvement = Int(round(absoluteImprovement))
        }
        
        // Create scenario based on suggestion category
        let icon: String
        let iconColor: Color
        let description: String
        
        switch suggestion.category {
        case .sleep:
            icon = "bed.double.fill"
            iconColor = .blue
            description = "Getting 7-9 hours of quality sleep"
        case .lightExposure:
            icon = "sun.max.fill"
            iconColor = .yellow
            description = "Getting 30 minutes of morning light"
        case .exercise:
            icon = "figure.run"
            iconColor = .green
            description = "Regular exercise throughout the week"
        case .postMealActivity:
            icon = "figure.walk"
            iconColor = .green
            description = "Taking a walk after meals"
        case .mealTiming:
            icon = "cup.and.saucer.fill"
            iconColor = .brown
            description = "Optimizing meal and coffee timing"
        }
        
        return EnergyScenario(
            id: scenarioId,
            title: suggestion.title,
            icon: icon,
            iconColor: iconColor,
            description: description,
            scenarioScores: scenarioScores,
            estimatedImprovement: improvement,
            personifiedTip: suggestion.expectedImpact.isEmpty ? suggestion.description : suggestion.expectedImpact
        )
    }
    
    /// Calculate scenario energy scores using baseline parameters with only the optimized factor changed
    /// ✅ This ensures scenarios use the same baseline as the main chart, except for the specific factor being optimized
    private func calculateScenarioScoresForSuggestion(
        factor: String,
        userHabits: OnboardingHealthData,
        report: OnboardingHealthReport
    ) -> [Double] {
        // Use the same calculation approach as OnboardingEnergyComparisonChart
        // Create a temporary chart instance to reuse its scenario calculation logic
        let tempChart = OnboardingEnergyComparisonChart(
            baselineScores: baselineScoresArray,
            optimalScores: optimalScoresArray,
            wakeHour: wakeHour,
            onboardingData: userHabits,
            report: report,
            baselineUsesHealthKitData: true
        )
        
        // ✅ Use the chart's calculateScenarioScores method (now internal)
        return tempChart.calculateScenarioScores(factor: factor, userHabits: userHabits)
    }
    
}

// MARK: - Supporting Views
struct ConfettiPiece: Identifiable {
    let id = UUID()
    let x: CGFloat
    let delay: Double
    let duration: Double
    let rotation: Double
    let color: Color
    
    init() {
        self.x = CGFloat.random(in: 0...UIScreen.main.bounds.width)
        self.delay = Double.random(in: 0...0.5)
        self.duration = Double.random(in: 2...3)
        self.rotation = Double.random(in: 0...360)
        
        let colors: [Color] = [.orange, .purple, .blue, .green, .yellow]
        self.color = colors.randomElement() ?? .blue
    }
}

struct OnboardingConfettiParticle: View {
    let piece: ConfettiPiece
    @State private var isAnimating = false
    
    var body: some View {
        Rectangle()
            .fill(piece.color)
            .frame(width: 12, height: 12)
            .cornerRadius(2)
            .rotationEffect(.degrees(isAnimating ? piece.rotation + 720 : piece.rotation))
            .position(
                x: piece.x,
                y: isAnimating ? UIScreen.main.bounds.height + 100 : -100
            )
            .opacity(isAnimating ? 0 : 1)
            .onAppear {
                withAnimation(
                    .linear(duration: piece.duration)
                    .delay(piece.delay)
                    .repeatForever(autoreverses: false)
                ) {
                    isAnimating = true
                }
            }
    }
}

// MARK: - Simplified Recommendation Card
/// Simplified card showing only the recommendation message (no charts or metrics)
struct SimplifiedRecommendationCard: View {
    let suggestion: HealthActionSuggestion
    var showAutoLogging: Bool = false
    
    // Get color from suggestion
    private var suggestionColor: Color {
        colorForString(suggestion.color)
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Icon
            ZStack {
                Circle()
                    .fill(suggestionColor.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: suggestion.icon)
                    .font(.system(size: 20))
                    .foregroundColor(suggestionColor)
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(suggestion.title)
                        .font(.headline)
                        .foregroundColor(.black)
                    
                    if showAutoLogging {
                        // Auto Logging Tag
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.caption2)
                            Text("Auto Logging")
                                .font(.caption2)
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.blue)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(6)
                    }
                }
                
                Text(suggestion.description)
                    .font(.subheadline)
                    .foregroundColor(.black.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
                
                if !suggestion.expectedImpact.isEmpty {
                    Text("Expected: \(suggestion.expectedImpact)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.6))
                        .padding(.top, 2)
                }
            }
            
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
    
    // Get analysis content based on suggestion category
    @ViewBuilder
    private func analysisContent(for category: SuggestionCategory, report: OnboardingHealthReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
                .padding(.vertical, 8)
            
            switch category {
            case .sleep:
                SleepAnalysisContent(analysis: report.sleepAnalysis)
            case .lightExposure:
                LightExposureAnalysisContent(analysis: report.lightExposureAnalysis)
            case .postMealActivity:
                PostMealAnalysisContent(analysis: report.postMealAnalysis)
            case .exercise:
                ExerciseAnalysisContent(analysis: report.exerciseAnalysis)
            case .mealTiming:
                // Meal timing doesn't have a separate analysis, show post-meal instead
                PostMealAnalysisContent(analysis: report.postMealAnalysis)
            }
        }
    }
    
    // Helper function to get color from string (matching SuggestionCard)
    private func colorForString(_ colorString: String) -> Color {
        switch colorString.lowercased() {
        case "blue": return .blue
        case "green": return .green
        case "yellow": return .yellow
        case "orange": return .orange
        case "purple": return .purple
        case "red": return .red
        case "pink": return .pink
        case "cyan": return .cyan
        case "brown": return .brown
        default: return .blue
        }
    }
    
    // Mini chart drawing functions (extracted from EnergyScenarioCard)
    private func miniEnergyZoneGrids(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Horizontal grid lines at 0%, 50%, 100%
            ForEach([0, 50, 100], id: \.self) { percentage in
                Path { path in
                    let y = height - (height * CGFloat(percentage) / 100.0)
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: width, y: y))
                }
                .stroke(Color.gray.opacity(0.2), lineWidth: 0.5)
            }
        }
    }
    
    private func miniEnergyLine(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard percentages.count >= 2 else { return }
            
            let points = percentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / CGFloat(percentages.count - 1)
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                return CGPoint(x: x, y: max(0, min(height, y)))
            }
            
            // Draw smooth curve using Catmull-Rom spline
            drawCatmullRomSplineMini(path: &path, points: points, segments: 20, chartHeight: height)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
    
    private func drawCatmullRomSplineMini(path: inout Path, points: [CGPoint], segments: Int, chartHeight: CGFloat) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                var point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                // Clamp interpolated y-coordinate to chart bounds
                point.y = max(0, min(chartHeight, point.y))
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Formatted AI Message View
struct FormattedAIMessageView: View {
    let message: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let components = parseMessage()
            if components.isEmpty {
                // Fallback: show message as-is if parsing fails
                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(components, id: \.id) { component in
                    component.view
                }
            }
        }
    }
    
    private func parseMessage() -> [MessageComponent] {
        var components: [MessageComponent] = []
        
        // If message doesn't have paragraph breaks, treat entire message as one paragraph
        let paragraphs: [String]
        if message.contains("\n\n") {
            paragraphs = message.components(separatedBy: "\n\n")
        } else {
            // Single paragraph or no formatting
            paragraphs = [message]
        }
        
        for paragraph in paragraphs {
            let trimmed = paragraph.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                continue
            }
            
            // Check if it's a bullet point list
            if trimmed.contains("\n-") || trimmed.hasPrefix("-") {
                let lines = trimmed.components(separatedBy: "\n")
                for line in lines {
                    let lineTrimmed = line.trimmingCharacters(in: .whitespaces)
                    if lineTrimmed.hasPrefix("-") {
                        let bulletText = String(lineTrimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                        if !bulletText.isEmpty {
                            components.append(MessageComponent(
                                id: UUID(),
                                view: AnyView(
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.secondary)
                                            .font(.subheadline)
                                        parseBoldText(bulletText)
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                )
                            ))
                        }
                    } else if !lineTrimmed.isEmpty {
                        components.append(MessageComponent(
                            id: UUID(),
                            view: AnyView(
                                parseBoldText(lineTrimmed)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            )
                        ))
                    }
                }
            } else {
                // Regular paragraph
                components.append(MessageComponent(
                    id: UUID(),
                    view: AnyView(
                        parseBoldText(trimmed)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    )
                ))
            }
        }
        
        return components
    }
    
    private func parseBoldText(_ text: String) -> Text {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return Text("") }
        
        let parts = trimmed.components(separatedBy: "**")
        guard !parts.isEmpty else { return Text(trimmed) }
        
        // If no bold markers, return plain text
        if parts.count == 1 {
            return Text(trimmed)
        }
        
        var result = Text(parts[0])
        
        for index in stride(from: 1, to: parts.count, by: 2) {
            if index < parts.count {
                // Bold text
                result = result + Text(parts[index])
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            if index + 1 < parts.count {
                // Regular text after bold
                result = result + Text(parts[index + 1])
            }
        }
        
        return result
    }
}

struct MessageComponent: Identifiable {
    let id: UUID
    let view: AnyView
}

// MARK: - Preview
struct OnboardingCompletionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingCompletionView(onComplete: {})
    }
}

