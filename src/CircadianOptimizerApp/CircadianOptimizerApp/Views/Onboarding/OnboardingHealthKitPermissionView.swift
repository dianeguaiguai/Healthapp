import SwiftUI
import HealthKit

/// HealthKit permission screen for onboarding flow
struct OnboardingHealthKitPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared

    @State private var isRequesting = false
    @State private var isVerifyingData = false
    @State private var permissionStep: PermissionStep = .initial
    @State private var healthData: HealthDataSummary?
    @State private var isAnalyzing = false
    @State private var sleepAnalysis: Sleep30DayAnalysis?
    @State private var exerciseAnalysis: Exercise30DayAnalysis?
    @State private var postMealAnalysis: PostMealExerciseAnalysis?

    let onNext: () -> Void
    let onBack: () -> Void

    enum PermissionStep {
        case initial        // Show permission request
        case granted        // Permission granted, checking for data
        case hasData        // Data found, show automatic mode
        case noData         // No data found, will navigate to separate manual setup page
    }

    var body: some View {
        ScrollView {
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

                if permissionStep == .initial || permissionStep == .granted {
                    BeforeState(
                        isLoading: isRequesting || isVerifyingData,
                        permissionStep: permissionStep,
                        onEnable: requestPermission,
                        onSkip: skip
                    )
                } else if permissionStep == .hasData {
                    AfterState(
                        healthData: healthData ?? HealthDataSummary.mock,
                        sleepAnalysis: sleepAnalysis,
                        exerciseAnalysis: exerciseAnalysis,
                        postMealAnalysis: postMealAnalysis,
                        isAnalyzing: isAnalyzing,
                        onNext: onNext
                    )
                } else {
                    // No data state - show before state with skip option
                    BeforeState(
                        isLoading: false,
                        permissionStep: .noData,
                        onEnable: requestPermission,
                        onSkip: skip
                    )
                }
            }
            .padding()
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
            // Check if permission was already granted
            if permissionManager.healthKitEnabled {
                permissionStep = .granted
                checkForSleepData()
            }
        }
    }

    private func requestPermission() {
        guard !isRequesting else { return }

        isRequesting = true
        AppLogger.info("🏥 User initiated HealthKit permission request during onboarding", category: .permissions)

        Task {
            let granted = await permissionManager.requestHealthKitPermission()

            await MainActor.run {
                isRequesting = false

                if granted {
                    permissionManager.healthKitEnabled = true
                    permissionStep = .granted
                    AppLogger.info("🏥 HealthKit permission granted during onboarding - checking for data", category: .permissions)

                    // Now check for actual sleep data
                    checkForSleepData()
                } else {
                    permissionManager.healthKitEnabled = false
                    permissionStep = .noData
                    AppLogger.info("🏥 HealthKit permission denied during onboarding - showing manual setup", category: .permissions)
                }
            }
        }
    }

    private func checkForSleepData() {
        isVerifyingData = true

        Task {
            // Use the new data-based detection method
            let hasData = await healthKitManager.hasSleepData()

            await MainActor.run {
                isVerifyingData = false

                if hasData {
                    permissionStep = .hasData
                    // Fetch health data summary for display
                    fetchHealthDataSummary()
                    // Analyze 30 days of data
                    Task {
                        await analyze30DayData()
                    }
                    AppLogger.info("🏥 Sleep data found in HealthKit - enabling automatic mode", category: .permissions)
                } else {
                    permissionStep = .noData
                    AppLogger.info("🏥 No sleep data found in HealthKit - will show manual setup page", category: .permissions)
                }
            }
        }
    }

    private func fetchHealthDataSummary() {
        Task {
            let summary = await healthKitManager.getHealthDataSummary()
            await MainActor.run {
                healthData = summary
            }
        }
    }
    
    private func analyze30DayData() async {
        await MainActor.run {
            isAnalyzing = true
        }
        
        let analyzer = PermissionDataAnalyzer.shared
        
        // Analyze all data in parallel
        async let sleep = analyzer.analyzeSleep30Days()
        async let exercise = analyzer.analyzeExercise30Days()
        async let postMeal = analyzer.analyzePostMealExercise()
        
        let (sleepResult, exerciseResult, postMealResult) = await (sleep, exercise, postMeal)
        
        // Persist analysis results so DailyRhythmView can pre-populate fields
        persistAnalysisResults(sleep: sleepResult, exercise: exerciseResult)
        
        await MainActor.run {
            sleepAnalysis = sleepResult
            exerciseAnalysis = exerciseResult
            postMealAnalysis = postMealResult
            isAnalyzing = false
        }
    }
    
    /// Store HealthKit analysis results for consumption by downstream onboarding steps
    private func persistAnalysisResults(sleep: Sleep30DayAnalysis, exercise: Exercise30DayAnalysis) {
        var data: [String: Any] = [:]
        
        if sleep.hasData {
            data["sleepHasData"] = true
            data["sleepMedianHours"] = sleep.medianHours
            if let wakeTime = sleep.averageWakeTime {
                data["sleepAvgWakeTime"] = wakeTime.timeIntervalSince1970
            }
            if let bedtime = sleep.averageBedtime {
                data["sleepAvgBedtime"] = bedtime.timeIntervalSince1970
            }
            data["sleepQualityScore"] = sleep.qualityScore
        }
        
        if exercise.hasData {
            data["exerciseHasData"] = true
            data["exerciseAvgWorkoutsPerWeek"] = exercise.averageWorkoutsPerWeek
            data["exerciseAvgModerateMin"] = exercise.averageModerateMinutesPerWeek
            data["exerciseAvgVigorousMin"] = exercise.averageVigorousMinutesPerWeek
            if let avgHour = exercise.averageWorkoutHour {
                data["exerciseAvgWorkoutHour"] = avgHour
            }
        }
        
        UserDefaults.standard.set(data, forKey: "onboardingHealthKitAnalysis")
        AppLogger.info("[ONBOARDING] Persisted HealthKit analysis: sleep=\(sleep.hasData), exercise=\(exercise.hasData)", category: .general)
    }

    private func skip() {
        permissionManager.healthKitEnabled = false
        onNext()
    }
}

// MARK: - Before State
struct BeforeState: View {
    let isLoading: Bool
    let permissionStep: OnboardingHealthKitPermissionView.PermissionStep
    let onEnable: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Connect Health Data")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Get personalized insights from your health metrics")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Icon
            ZStack {
                LinearGradient(
                    colors: [Color.red, Color.pink],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: 128, height: 128)
                .cornerRadius(32)
                .shadow(color: .red.opacity(0.3), radius: 16, y: 8)

                Image(systemName: "heart.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)

            // Benefits
            VStack(spacing: 16) {
                Text("What we'll track:")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)

                BenefitRow(
                    icon: "😴",
                    title: "Sleep Analysis",
                    description: "Automatically sync your sleep schedule and duration to optimize your circadian rhythm"
                )
                BenefitRow(
                    icon: "💪",
                    title: "Activity Metrics",
                    description: "Track workouts, step count, and exercise data to understand how physical activity affects your energy levels"
                )
                BenefitRow(
                    icon: "❤️",
                    title: "Heart Rate",
                    description: "Monitor resting and active heart rate patterns for better energy predictions"
                )
                BenefitRow(
                    icon: "🌅",
                    title: "Morning Light Exposure",
                    description: "Location data helps track when you're outdoors for natural light optimization"
                )
            }
            .padding()
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.1), radius: 16, y: 8)

            // Privacy note
            HStack(spacing: 8) {
                Text("🔒")
                Text("**Your privacy matters.** All data stays on your device and is encrypted. We never share your health information.")
                    .font(.subheadline)
                    .foregroundColor(Color.blue.opacity(0.9))
            }
            .padding()
            .background(Color.blue.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.blue.opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Buttons
            VStack(spacing: 12) {
                if isLoading {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text(permissionStep == .granted ? "Checking for data..." : "Connecting...")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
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
                } else {
                    Button(action: onEnable) {
                        Text("Enable Health Data")
                            .fontWeight(.semibold)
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
                            .shadow(radius: 8)
                    }
                }

                if permissionStep == .noData {
                    // Show info message for no data case
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        Text("No health data found. You'll set up your sleep schedule on the next page.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                }

                Button(action: onSkip) {
                    Text("Skip for now")
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }
}

// MARK: - After State
struct AfterState: View {
    let healthData: HealthDataSummary
    let sleepAnalysis: Sleep30DayAnalysis?
    let exerciseAnalysis: Exercise30DayAnalysis?
    let postMealAnalysis: PostMealExerciseAnalysis?
    let isAnalyzing: Bool
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Success icon
            ZStack {
                Circle()
                    .fill(Color.green)
                    .frame(width: 128, height: 128)
                    .shadow(color: .green.opacity(0.3), radius: 16, y: 8)

                Image(systemName: "checkmark")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(.white)
            }
            .scaleEffect(1.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.6), value: true)

            // Title
            VStack(spacing: 8) {
                Text("Connected!")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Here's what we found from your recent data")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Data cards
            if isAnalyzing {
                VStack(spacing: 16) {
                    ProgressView()
                        .tint(.purple)
                    Text("Analyzing your data...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
            } else {
                VStack(spacing: 12) {
                    // Sleep Analysis (30 days)
                    if let sleep = sleepAnalysis, sleep.hasData {
                        DataCard(
                            icon: "😴",
                            label: "Median Sleep",
                            value: formatSleepHours(sleep.medianHours),
                            sublabel: "Past 30 days",
                            target: nil,
                            color: .purple
                        )
                        
                        if let qualityScore = sleep.qualityScore {
                            DataCard(
                                icon: "⭐",
                                label: "Sleep Quality",
                                value: qualityScore,
                                sublabel: "Based on median hours",
                                target: nil,
                                color: .blue
                            )
                        }
                        
                        if let continuity = sleep.sleepContinuityPercent {
                            DataCard(
                                icon: "🛌",
                                label: "Sleep Continuity",
                                value: "\(Int(round(continuity * 100)))%",
                                sublabel: "Past 30 days median",
                                target: nil,
                                color: continuity >= 0.90 ? .green : .orange
                            )
                        }
                        
                        if let wakeTime = sleep.averageWakeTime {
                            DataCard(
                                icon: "🌅",
                                label: "Average Wake Time",
                                value: formatTime(wakeTime),
                                sublabel: "Past 30 days",
                                target: nil,
                                color: .orange
                            )
                        }
                        
                        if let bedtime = sleep.averageBedtime {
                            DataCard(
                                icon: "🌙",
                                label: "Average Bedtime",
                                value: formatTime(bedtime),
                                sublabel: "Past 30 days",
                                target: nil,
                                color: .indigo
                            )
                        }
                    }
                    
                    // Exercise Analysis (30 days)
                    if let exercise = exerciseAnalysis, exercise.hasData {
                        DataCard(
                            icon: "💪",
                            label: "Workouts per Week",
                            value: String(format: "%.1f", exercise.averageWorkoutsPerWeek),
                            sublabel: "Past 30 days average",
                            target: nil,
                            color: .red
                        )
                        
                        if exercise.averageModerateMinutesPerWeek > 0 {
                            DataCard(
                                icon: "🏃",
                                label: "Moderate Exercise",
                                value: formatMinutes(exercise.averageModerateMinutesPerWeek),
                                sublabel: "Per week (past 30 days)",
                                target: nil,
                                color: .orange
                            )
                        }
                        
                        if exercise.averageVigorousMinutesPerWeek > 0 {
                            DataCard(
                                icon: "⚡",
                                label: "Vigorous Exercise",
                                value: formatMinutes(exercise.averageVigorousMinutesPerWeek),
                                sublabel: "Per week (past 30 days)",
                                target: nil,
                                color: .red
                            )
                        }
                    }
                    
                    // Post-Meal Exercise
                    if let postMeal = postMealAnalysis, postMeal.totalMealCount > 0 {
                        let movementStatus = postMeal.hasPostMealExercise ? "Yes" : "No"
                        DataCard(
                            icon: "🚶",
                            label: "Post-Meal Movement",
                            value: movementStatus,
                            sublabel: "\(postMeal.activeMealCount) of \(postMeal.totalMealCount) meals",
                            target: nil,
                            color: .green
                        )
                    }
                    
                    // Exercise intensity footnotes
                    if let exercise = exerciseAnalysis, exercise.hasData,
                       (exercise.averageModerateMinutesPerWeek > 0 || exercise.averageVigorousMinutesPerWeek > 0) {
                        VStack(alignment: .leading, spacing: 8) {
                            Divider()
                                .padding(.vertical, 4)
                            
                            Text("Exercise Intensity Definitions")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.secondary)
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("• **Moderate exercise:** Activities that raise your heart rate and make you breathe harder, such as brisk walking, cycling, or swimming. You can talk but not sing during moderate exercise.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                Text("• **Vigorous exercise:** Activities that significantly increase your heart rate and breathing, such as running, high-intensity interval training, or competitive sports. You can only say a few words at a time during vigorous exercise.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Text("Source: Harvard Medical School")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .italic()
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                }
            }

            // Continue button
            Button(action: onNext) {
                Text("Continue")
                    .fontWeight(.semibold)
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
                    .shadow(radius: 8)
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func formatSleepHours(_ hours: Double) -> String {
        let wholeHours = Int(hours)
        let minutes = Int((hours - Double(wholeHours)) * 60)
        return "\(wholeHours)h \(minutes)m"
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private func formatMinutes(_ minutes: Double) -> String {
        let wholeMinutes = Int(minutes)
        if wholeMinutes >= 60 {
            let hours = wholeMinutes / 60
            let mins = wholeMinutes % 60
            return "\(hours)h \(mins)m"
        } else {
            return "\(wholeMinutes) min"
        }
    }
}

// MARK: - Supporting Views
struct BenefitRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(icon)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct DataCard: View {
    let icon: String
    let label: String
    let value: String
    let sublabel: String
    let target: String?
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(color)
                    .frame(width: 56, height: 56)

                Text(icon)
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(value)
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    // ✅ REMOVED: Target display (confusing for users)
                    // Targets are no longer shown to avoid confusion
                }
                
                Text(sublabel)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}

// MARK: - Health Data Summary Model
struct HealthDataSummary {
    let averageSleep: String
    let dailyActivity: String
    let steps: String
    let heartRate: String

    static let mock = HealthDataSummary(
        averageSleep: "7h 32m",
        dailyActivity: "45 min",
        steps: "8,234",
        heartRate: "62 bpm"
    )
}

// MARK: - HealthKitManager Extension
extension HealthKitManager {
    func getHealthDataSummary() async -> HealthDataSummary {
        // Use existing published properties and fetch additional data if needed
        // For now, use the weekAverageSleep and format it
        let weekAverageSleepHours = weekAverageSleep / 3600.0
        let weekAverageSleepMinutes = (weekAverageSleep.truncatingRemainder(dividingBy: 3600.0)) / 60.0
        
        // Format sleep
        let sleepString = String(format: "%.0fh %.0fm", weekAverageSleepHours, weekAverageSleepMinutes)
        
        // For activity, use today's exercise duration (convert to minutes)
        let activityMinutes = todayExerciseDuration / 60.0
        let activityString = String(format: "%.0f min", activityMinutes)
        
        // For steps and heart rate, we'll use mock data for now
        // In a full implementation, these would be fetched from HealthKit
        // For now, return formatted data based on available properties
        let stepsString = "8,234" // Would be fetched from HealthKit in production
        let heartRateString = "62 bpm" // Would be fetched from HealthKit in production
        
        return HealthDataSummary(
            averageSleep: sleepString.isEmpty ? "7h 32m" : sleepString,
            dailyActivity: activityString.isEmpty ? "45 min" : activityString,
            steps: stepsString,
            heartRate: heartRateString
        )
    }
}

// MARK: - Preview
struct OnboardingHealthKitPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingHealthKitPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}
