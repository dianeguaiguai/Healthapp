import SwiftUI

// MARK: - Protocol Optimization Card
/// Displays detected energy problems and actionable protocol optimizations
/// Core purpose: Help users discover and refine their personal energy protocol
struct ProtocolOptimizationCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    @StateObject private var problemDetector = EnergyProblemDetector()
    @StateObject private var optimizationEngine = ProtocolOptimizationEngine()
    @StateObject private var analyticsEngine = RealTimeAnalyticsEngine()
    @ObservedObject var healthKitManager: HealthKitManager = HealthKitManager.shared

    @State private var selectedTab: OptimizationTab = .problems
    @State private var selectedPattern: PatternType = .energy
    @State private var isAnalyzing = false

    private let minimumDataForAnalysis = 15

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 24, waterTheme: true) {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "gear.badge.checkmark")
                            .foregroundColor(.red)
                            .font(.title2)

                        Text("Protocol Optimization")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Spacer()

                        if isAnalyzing {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                    }

                    Text("Discover what's working and what needs adjustment in your energy protocol")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Tab Picker
                    if hasEnoughData {
                        Picker("Optimization Tab", selection: $selectedTab) {
                            ForEach(OptimizationTab.allCases, id: \.self) { tab in
                                Text(tab.displayName).tag(tab)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                // Content
                if !hasEnoughData {
                    insufficientDataView
                } else {
                    switch selectedTab {
                    case .problems:
                        problemDetectionView
                    case .optimizations:
                        optimizationRecommendationsView
                    case .aiInsights:
                        aiInsightsView
                    }
                }
            }
            .padding(20)
        }
        .fluidGlassAppearance(delay: 0.1)
        .onAppear {
            setupEngines()
            performAnalysis()
        }
        .onChange(of: selectedTab) { _ in
            performAnalysis()
        }
    }

    // MARK: - Content Views

    @ViewBuilder
    private var insufficientDataView: some View {
        VStack(spacing: 16) {
            Image(systemName: "gear")
                .font(.system(size: 40))
                .foregroundColor(.red.opacity(0.6))

            Text("Building Your Protocol Analysis")
                .font(.headline)
                .fontWeight(.semibold)

            Text("Complete \(minimumDataForAnalysis - currentDataPoints) more focus blocks to unlock protocol optimization insights and problem detection.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // Progress bar
            ProgressView(value: Double(currentDataPoints), total: Double(minimumDataForAnalysis))
                .tint(.red)

            Text("\(currentDataPoints) / \(minimumDataForAnalysis) data points")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var problemDetectionView: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Detected Issues")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()

                if !problemDetector.detectedProblems.isEmpty {
                    Text("\(problemDetector.detectedProblems.count) found")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if problemDetector.detectedProblems.isEmpty {
                noProblemsDetectedView
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(problemDetector.detectedProblems.prefix(3)) { problem in
                        ProblemCard(problem: problem)
                    }

                    if problemDetector.detectedProblems.count > 3 {
                        Button("View All \(problemDetector.detectedProblems.count) Issues") {
                            // Handle view all problems
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                }
            }

            // Analysis Info
            if problemDetector.lastAnalysisDate > Date.distantPast {
                Text("Last analyzed: \(formatAnalysisDate(problemDetector.lastAnalysisDate))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder
    private var optimizationRecommendationsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Protocol Recommendations")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()

                if !optimizationEngine.optimizations.isEmpty {
                    Text("\(optimizationEngine.optimizations.count) suggestions")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if optimizationEngine.optimizations.isEmpty {
                noOptimizationsView
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(optimizationEngine.optimizations.prefix(3)) { optimization in
                        OptimizationCard(optimization: optimization)
                    }

                    if optimizationEngine.optimizations.count > 3 {
                        Button("View All \(optimizationEngine.optimizations.count) Recommendations") {
                            // Handle view all optimizations
                        }
                        .font(.caption)
                        .foregroundColor(.blue)
                    }
                }
            }

            // Analysis Info
            if optimizationEngine.lastAnalysisDate > Date.distantPast {
                Text("Last analyzed: \(formatAnalysisDate(optimizationEngine.lastAnalysisDate))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder
    private var noProblemsDetectedView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.title2)
                .foregroundColor(.green)

            Text("No Major Issues Detected")
                .font(.subheadline)
                .fontWeight(.semibold)

            Text("Your energy protocol appears to be working well. Continue monitoring for optimization opportunities.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var noOptimizationsView: some View {
        VStack(spacing: 12) {
            Image(systemName: "gear.badge.checkmark")
                .font(.title2)
                .foregroundColor(.blue)

            Text("Protocol Analysis Complete")
                .font(.subheadline)
                .fontWeight(.semibold)

            Text("Continue tracking your energy patterns. More optimization suggestions will appear as you gather data.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var aiInsightsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            // AI Pattern Selector
            HStack {
                Text("AI Pattern Analysis")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                Picker("Pattern Type", selection: $selectedPattern) {
                    ForEach(PatternType.allCases, id: \.self) { pattern in
                        Text(pattern.rawValue).tag(pattern)
                    }
                }
                .pickerStyle(MenuPickerStyle())
                .font(.caption)
            }

            // AI Insights Content
            if hasAIData {
                VStack(alignment: .leading, spacing: 12) {
                    // Main Insight
                    VStack(alignment: .leading, spacing: 8) {
                        Text(getInsightForSelectedPattern())
                            .font(.subheadline)
                            .foregroundColor(.primary)

                        if let correlation = getCorrelationForSelectedPattern() {
                            HStack {
                                Text("Key Factor:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(correlation)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.purple)
                            }
                        }
                    }

                    // Actionable Recommendation
                    HStack {
                        Image(systemName: "lightbulb")
                            .foregroundColor(.orange)
                            .font(.caption)

                        Text(getRecommendationForSelectedPattern())
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "brain")
                        .font(.system(size: 30))
                        .foregroundColor(.purple.opacity(0.6))

                    Text("Building AI Analysis")
                        .font(.headline)
                        .fontWeight(.semibold)

                    Text("AI insights will appear here once enough data is collected")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
    }

    // MARK: - Computed Properties

    private var hasEnoughData: Bool {
        return currentDataPoints >= minimumDataForAnalysis
    }

    private var currentDataPoints: Int {
        return focusBlockManager.focusBlocks.filter { $0.reportedEnergyLevel != nil }.count
    }

    private var hasAIData: Bool {
        return currentDataPoints >= 5
    }

    // MARK: - Helper Methods

    private func setupEngines() {
        problemDetector.setDependencies(
            energyDataManager: energyDataManager,
            focusBlockManager: focusBlockManager,
            healthKitManager: HealthKitManager.shared
        )

        optimizationEngine.setDependencies(
            energyDataManager: energyDataManager,
            focusBlockManager: focusBlockManager,
            problemDetector: problemDetector
        )

        analyticsEngine.setDependencies(
            focusBlockManager: focusBlockManager,
            energyDataManager: energyDataManager,
            healthKitManager: healthKitManager
        )

        // Setup sleep data update listeners
        NotificationCenter.default.addObserver(
            forName: Notification.Name("SleepDataUpdated"),
            object: nil,
            queue: .main
        ) { _ in
            self.performAnalysis()
        }
    }

    private func performAnalysis() {
        guard hasEnoughData else { return }

        isAnalyzing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            switch selectedTab {
            case .problems:
                problemDetector.analyzeEnergyProblems()
            case .optimizations:
                optimizationEngine.generateOptimizations()
            case .aiInsights:
                analyticsEngine.performAnalysis()
            }
            isAnalyzing = false
        }
    }

    private func formatAnalysisDate(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - AI Helper Methods

    private func getInsightForSelectedPattern() -> String {
        switch selectedPattern {
        case .energy:
            return analyticsEngine.energyPatterns?.insight ?? "Analyzing energy patterns..."
        case .timing:
            return analyticsEngine.timingPatterns?.insight ?? "Analyzing timing patterns..."
        case .context:
            return analyticsEngine.contextPatterns?.insight ?? "Analyzing context patterns..."
        }
    }

    private func getCorrelationForSelectedPattern() -> String? {
        switch selectedPattern {
        case .energy:
            guard let patterns = analyticsEngine.energyPatterns else { return nil }
            let correlation = patterns.sleepCorrelation.correlationStrength
            return "Sleep correlation (\(String(format: "%.0f", correlation * 100))%)"
        case .timing:
            guard let patterns = analyticsEngine.timingPatterns else { return nil }
            return "Morning routine (\(patterns.dataPoints) sessions)"
        case .context:
            guard let patterns = analyticsEngine.contextPatterns else { return nil }
            if let bestType = patterns.mostEffectiveType {
                let effectiveness = patterns.typeEffectiveness[bestType] ?? 0
                return "\(bestType.rawValue) type (\(String(format: "%.1f", effectiveness))/5 avg)"
            }
            return "Context analysis (\(patterns.dataPoints) sessions)"
        }
    }

    private func getRecommendationForSelectedPattern() -> String {
        switch selectedPattern {
        case .energy:
            return analyticsEngine.energyPatterns?.recommendation ?? "Schedule demanding tasks during high energy periods."
        case .timing:
            return analyticsEngine.timingPatterns?.recommendation ?? "Optimize your schedule based on productive hours."
        case .context:
            return analyticsEngine.contextPatterns?.recommendation ?? "Focus on activities that boost your energy levels."
        }
    }
}

// MARK: - Supporting Types

enum OptimizationTab: String, CaseIterable {
    case problems = "problems"
    case optimizations = "optimizations"
    case aiInsights = "ai_insights"

    var displayName: String {
        switch self {
        case .problems:
            return "Problems"
        case .optimizations:
            return "Optimize"
        case .aiInsights:
            return "AI Insights"
        }
    }
}


// MARK: - Problem Card View

struct ProblemCard: View {
    let problem: EnergyProblem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: problem.type.icon)
                    .foregroundColor(problem.severity.color)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text(problem.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    HStack {
                        Text(problem.severity.displayName)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundColor(problem.severity.color)

                        Text("•")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text("\(Int(problem.confidence * 100))% confidence")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()
            }

            // Description
            Text(problem.description)
                .font(.caption)
                .foregroundColor(.secondary)

            // Actionable Insight
            VStack(alignment: .leading, spacing: 4) {
                Text("Recommended Action:")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(problem.actionableInsight)
                    .font(.caption)
                    .foregroundColor(.primary)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(problem.severity.color.opacity(0.1))
            )
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Optimization Card View

struct OptimizationCard: View {
    let optimization: ProtocolOptimization

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: optimization.category.icon)
                    .foregroundColor(optimization.category.color)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text(optimization.title)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    HStack {
                        Text(optimization.category.displayName)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundColor(optimization.category.color)

                        Text("•")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text("Impact: \(Int(optimization.impactPotential * 100))%")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()
            }

            // Description
            Text(optimization.description)
                .font(.caption)
                .foregroundColor(.secondary)

            // Recommendation
            VStack(alignment: .leading, spacing: 4) {
                Text("Protocol Adjustment:")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(optimization.recommendation)
                    .font(.caption)
                    .foregroundColor(.primary)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(optimization.category.color.opacity(0.1))
            )

            // Expected Impact
            if !optimization.expectedImpact.isEmpty {
                Text("Expected Impact: \(optimization.expectedImpact)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .italic()
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Pattern Analysis Types

enum PatternType: String, CaseIterable {
    case energy = "Energy"
    case timing = "Timing"
    case context = "Context"
}

// MARK: - Preview
struct ProtocolOptimizationCard_Previews: PreviewProvider {
    static var previews: some View {
        ProtocolOptimizationCard()
            .environmentObject(FocusBlockManager())
            .environmentObject(EnergyDataManager.shared)
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}