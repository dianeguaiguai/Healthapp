import SwiftUI
import Foundation
import HealthKit

// NOTE: This file is archived and should be excluded from the Xcode build target.
// Analysis components are now in Components/OnboardingAnalysisComponents.swift

// MARK: - Onboarding Health Report View
/// Displays personalized health action suggestions based on onboarding data analysis

struct OnboardingHealthReportView: View {
    @State private var report: OnboardingHealthReport?
    @State private var isLoading = true
    @State private var isGeneratingBaseline = false
    @State private var baselineProgress: Double = 0.0
    @State private var baselineStep: String = ""
    @ObservedObject private var baselineGenerator = OnboardingBaselineEnergyGenerator.shared
    @State private var baselineScores: [Double] = [] // 24-hour baseline scores
    @State private var optimalScores: [Double] = [] // 24-hour optimal scores
    @State private var hasHealthKitData: Bool = false // Track if baseline uses HealthKit data
    
    // Permission status for auto logging tags
    @State private var hasSleepPermission: Bool = false
    @State private var hasExercisePermission: Bool = false
    @State private var hasLightExposurePermission: Bool = false
    
    let onContinue: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 12) {
                    Image(systemName: "chart.bar.doc.horizontal.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Your Health Insights")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text("Based on your recent health patterns")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 40)
                
                if isLoading {
                    ProgressView()
                        .padding(.vertical, 40)
                } else if let report = report {
                    // Show baseline generation progress if in progress
                    if isGeneratingBaseline {
                        BaselineGenerationProgressView(
                            progress: baselineProgress,
                            currentStep: baselineStep
                        )
                        .padding(.vertical, 20)
                    }
                    
                    // Priority Actions
                    if !report.priorityActions.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Top Recommendations")
                                .font(.headline)
                                .foregroundColor(.primary)
                                .padding(.horizontal, 24)
                            
                            ForEach(report.priorityActions) { suggestion in
                                SuggestionCard(suggestion: suggestion)
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    
                    // Detailed Analysis Sections
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Detailed Analysis")
                            .font(.headline)
                            .foregroundColor(.primary)
                            .padding(.horizontal, 24)
                        
                        // Sleep Analysis
                        AnalysisCard(
                            title: "Sleep",
                            icon: "bed.double.fill",
                            iconColor: .blue,
                            analysis: report.sleepAnalysis,
                            showAutoLogging: hasSleepPermission
                        )
                        
                        // Light Exposure Analysis
                        AnalysisCard(
                            title: "Light Exposure",
                            icon: "sun.max.fill",
                            iconColor: .yellow,
                            analysis: report.lightExposureAnalysis,
                            showAutoLogging: hasLightExposurePermission
                        )
                        
                        // Post-Meal Activity Analysis
                        AnalysisCard(
                            title: "Post-Meal Activity",
                            icon: "figure.walk",
                            iconColor: .green,
                            analysis: report.postMealAnalysis
                        )
                        
                        // Exercise Analysis
                        AnalysisCard(
                            title: "Exercise",
                            icon: "figure.run",
                            iconColor: .purple,
                            analysis: report.exerciseAnalysis,
                            showAutoLogging: hasExercisePermission
                        )
                    }
                    .padding(.horizontal, 24)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 40))
                            .foregroundColor(.orange)
                        
                        Text("Unable to generate report")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text("Not enough data available yet")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 40)
                }
                
                // Continue Button (disabled during baseline generation)
                Button(action: onContinue) {
                    HStack(spacing: 8) {
                        Text(isGeneratingBaseline ? "Generating Profile..." : "Continue")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        if !isGeneratingBaseline {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.title3)
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(isGeneratingBaseline ? Color.gray : Color.primaryRed)
                    .cornerRadius(12)
                }
                .disabled(isGeneratingBaseline)
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .background(Color(UIColor.systemBackground))
        .task {
            await loadReport()
        }
    }
    
    private func loadReport() async {
        isLoading = true
        
        // Check permissions for auto logging tags
        await checkPermissions()
        
        let generatedReport = await OnboardingHealthReportGenerator.shared.generateReport()
        report = generatedReport
        
        // Generate baseline energy profile from onboarding analysis
        if let report = generatedReport {
            isGeneratingBaseline = true
            baselineProgress = 0.0
            baselineStep = "Starting..."
            
            // ✅ Check if HealthKit data exists
            let healthKitDataAvailable = await HealthKitManager.shared.hasSleepData()
            
            Task { @MainActor in
                hasHealthKitData = healthKitDataAvailable
            }
            
            if healthKitDataAvailable {
                // ✅ Use actual HealthKit data for baseline
                let onboardingData = OnboardingHealthData.loadFromUserDefaults(report: report)
                
                // Generate baseline profile with actual HealthKit data (pass nil to use real data instead of synthetic)
                await OnboardingBaselineEnergyGenerator.shared.generateBaselineEnergyProfile(
                    from: report,
                    onboardingData: nil, // Pass nil to use actual HealthKit data instead of synthetic
                    progressCallback: { progress, step in
                        Task { @MainActor in
                            baselineProgress = progress
                            baselineStep = step
                        }
                    }
                )
                
                // Extract 24-hour scores
                Task { @MainActor in
                    baselineScores = await extract24HourScores(isOptimal: false)
                }
            } else {
                // No HealthKit data - don't show baseline chart
                AppLogger.info("[ONBOARDING] ⚠️ No HealthKit data found - skipping baseline chart", category: .health)
                Task { @MainActor in
                    baselineScores = [] // Empty array = chart won't show baseline line
                }
            }
            
            // Generate optimal profile (always show this)
            baselineStep = "Generating optimal profile..."
            let onboardingData = OnboardingHealthData.loadFromUserDefaults(report: report)
            let optimalProfile = await OnboardingBaselineEnergyGenerator.shared.generateOptimalEnergyProfile(
                from: report,
                onboardingData: onboardingData
            )
            
            // Extract optimal scores
            Task { @MainActor in
                optimalScores = optimalProfile.map { $0.energyScore }
            }
            
            isGeneratingBaseline = false
        }
        
        isLoading = false
    }
    
    // MARK: - Helper Methods
    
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
    
    private func extract24HourScores(isOptimal: Bool) async -> [Double] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Get scores from HistoricalEnergyScoreManager
        let storedScores = HistoricalEnergyScoreManager.shared.getScores(for: today)
        
        // Sort by hour and extract scores
        let sortedScores = storedScores.sorted { $0.hour < $1.hour }
        var scores: [Double] = Array(repeating: 3.5, count: 24) // Default fallback
        
        for score in sortedScores {
            if score.hour >= 0 && score.hour < 24 {
                scores[score.hour] = score.energyScore
            }
        }
        
        return scores
    }
}

// MARK: - Suggestion Card

struct SuggestionCard: View {
    let suggestion: HealthActionSuggestion
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Icon
            ZStack {
                Circle()
                    .fill(colorForString(suggestion.color).opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: suggestion.icon)
                    .font(.system(size: 20))
                    .foregroundColor(colorForString(suggestion.color))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(suggestion.title)
                    .font(.headline)
                    .foregroundColor(.black)
                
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
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal, 24)
    }
    
    private func colorForString(_ colorString: String) -> Color {
        switch colorString.lowercased() {
        case "blue": return .blue
        case "yellow": return .yellow
        case "green": return .green
        case "purple": return .purple
        case "red": return .red
        case "orange": return .orange
        default: return .blue
        }
    }
}

// NOTE: Analysis components (AnalysisCard, SleepAnalysisContent, LightExposureAnalysisContent, 
// PostMealAnalysisContent, ExerciseAnalysisContent) have been moved to 
// Components/OnboardingAnalysisComponents.swift to avoid duplication.

// MARK: - Baseline Generation Progress View

struct BaselineGenerationProgressView: View {
    let progress: Double
    let currentStep: String
    
    var body: some View {
        VStack(spacing: 16) {
            Text("Generating Energy Profile")
                .font(.headline)
                .foregroundColor(.primary)
            
            // Circular Progress
            ZStack {
                Circle()
                    .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                    .frame(width: 100, height: 100)
                
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        Color.primaryRed,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.3), value: progress)
                
                VStack(spacing: 4) {
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.primary)
                }
            }
            
            // Current step text
            Text(currentStep)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .padding(.vertical, 20)
        .background(Color(.systemGray6))
        .cornerRadius(16)
        .padding(.horizontal, 24)
    }
}

// MARK: - Preview

#Preview {
    OnboardingHealthReportView(onContinue: {})
}

