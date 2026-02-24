import SwiftUI

// MARK: - AI Insights Card (Unified)
/// Displays AI-powered pattern detection, context insights, and personalized recommendations
/// NO action buttons - insights only (actions are in Home tab)
struct AIInsightsCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    @ObservedObject private var patternDetector = PatternDetector()

    @State private var showAllPatternsModal = false
    @State private var isAnalyzing = false
    @State private var selectedInsightType: AIInsightCategory = .patterns

    private let minimumBlocksForInsights = 10

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.purple)
                        .font(.title2)

                    Text("AI Insights")
                        .font(.headline)
                        .fontWeight(.semibold)

                    Spacer()

                    if isAnalyzing {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }

                // Insight Type Picker
                if hasEnoughData {
                    Picker("Insight Type", selection: $selectedInsightType) {
                        ForEach(AIInsightCategory.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }

                // Content
                if isAnalyzing && patternDetector.insights.isEmpty {
                    // Loading skeleton
                    loadingSkeletonView
                } else if hasEnoughData {
                    switch selectedInsightType {
                    case .patterns:
                        patternInsightsView
                    case .context:
                        contextInsightsView
                    }
                } else {
                    // Empty state - not enough data
                    emptyStateView
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showAllPatternsModal) {
            AllInsightsModal(
                insights: patternDetector.insights,
                contextCorrelations: getContextCorrelations(),
                selectedType: selectedInsightType
            )
        }
        .onAppear {
            analyzePatterns()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) {
            analyzePatterns()
        }
    }

    // MARK: - Computed Properties

    private var hasEnoughData: Bool {
        let completedBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }
        return completedBlocks.count >= minimumBlocksForInsights
    }

    // MARK: - Insight Views

    private var patternInsightsView: some View {
        Group {
            if let topInsight = patternDetector.getTopInsight() {
                // Top insight display
                VStack(alignment: .leading, spacing: 14) {
                    // Insight type badge
                    HStack(spacing: 6) {
                        Image(systemName: topInsight.type.icon)
                            .font(.caption)
                            .foregroundColor(topInsight.type.color)

                        Text(topInsight.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }

                    // Explanation
                    Text(topInsight.explanation)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    // Expected impact
                    if let impact = topInsight.expectedImpact {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up.circle.fill")
                                .foregroundColor(.emeraldGreen)
                                .font(.caption)

                            Text("Expected improvement: +\(impact)%")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.emeraldGreen)
                        }
                    }

                    // Confidence bar
                    ConfidenceBar(confidence: topInsight.confidence)

                    // Data points
                    Text("Based on \(topInsight.dataPoints) completed blocks")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(16)
                .background(topInsight.type.color.opacity(0.08))
                .cornerRadius(12)

                // Other patterns
                if patternDetector.hasMoreInsights() {
                    Divider()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Other Patterns Detected")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        ForEach(patternDetector.getOtherInsights().prefix(2)) { insight in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: insight.type.icon)
                                    .font(.caption)
                                    .foregroundColor(insight.type.color)
                                    .frame(width: 16)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(insight.title)
                                        .font(.caption)
                                        .foregroundColor(.primary)

                                    Text(insight.confidenceLevel + " confidence")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                Text("\(Int(insight.confidence * 100))%")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(insight.type.color)
                            }
                        }
                    }

                    // View all button (prominent CTA)
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        showAllPatternsModal = true
                    }) {
                        HStack {
                            Text("View All Patterns")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.subheadline)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [.purple, .purple.opacity(0.8)]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(12)
                    }
                    .padding(.top, 8)
                }
            } else {
                // No patterns detected
                noPatternDetectedView
            }
        }
    }

    private var contextInsightsView: some View {
        let correlations = getContextCorrelations()
        let dayPatterns = getDayPatterns()

        return Group {
            if correlations.isEmpty && dayPatterns.isEmpty {
                // Empty state for context
                VStack(spacing: 16) {
                    Image(systemName: "tag.circle")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary.opacity(0.5))

                    VStack(spacing: 8) {
                        Text("Building Context Insights")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)

                        Text("Add context tags to your focus block feedback to discover what affects your energy.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    // Context Correlations
                    if !correlations.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Context Factors")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            ForEach(correlations.prefix(3)) { correlation in
                                ContextCorrelationRow(correlation: correlation)
                            }

                            if correlations.count > 3 {
                                Button("View All Context Insights") {
                                    showAllPatternsModal = true
                                }
                                .font(.caption)
                                .foregroundColor(.purple)
                            }
                        }
                        .padding(16)
                        .background(Color.purple.opacity(0.05))
                        .cornerRadius(12)
                    }

                    // Day Patterns
                    if !dayPatterns.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Weekly Energy Patterns")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            ForEach(dayPatterns.prefix(3), id: \.dayOfWeek) { pattern in
                                DayPatternRow(pattern: pattern)
                            }
                        }
                        .padding(16)
                        .background(Color.blue.opacity(0.05))
                        .cornerRadius(12)
                    }
                }
            }
        }
    }

    // MARK: - Supporting Views

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))

            VStack(spacing: 8) {
                Text("AI Learning in Progress")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Text("Complete \(minimumBlocksForInsights - focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count) more blocks to unlock personalized AI insights")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var noPatternDetectedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40))
                .foregroundColor(.emeraldGreen)

            VStack(spacing: 8) {
                Text("Great Performance!")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Text("No significant patterns detected. Your focus blocks are well-optimized!")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var loadingSkeletonView: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Title skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.2))
                .frame(width: 150, height: 16)

            // Content skeleton lines
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 12)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 12)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(width: 200, height: 12)
            }

            // Confidence bar skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.2))
                .frame(height: 8)
                .padding(.top, 4)

            // Data points skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.15))
                .frame(width: 120, height: 10)
        }
        .padding(16)
        .background(Color.purple.opacity(0.05))
        .cornerRadius(12)
        .shimmer()
    }

    // MARK: - Methods

    private func analyzePatterns() {
        isAnalyzing = true

        // Simulate async analysis (in real app, this could be background processing)
        DispatchQueue.global(qos: .userInitiated).async {
            let completedBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }
            let insights = patternDetector.analyzePatterns(blocks: completedBlocks)

            DispatchQueue.main.async {
                patternDetector.insights = insights
                isAnalyzing = false
            }
        }
    }

    // MARK: - Context Analysis Methods

    private func getContextCorrelations() -> [TagCorrelation] {
        let allFeedback = energyDataManager.getAllFeedbackHistory()
        return AdaptiveLearningAlgorithms.getSignificantTagCorrelations(
            feedbackHistory: allFeedback,
            minimumImpact: 0.2
        )
    }

    private func getDayPatterns() -> [DayPattern] {
        let allFeedback = energyDataManager.getAllFeedbackHistory()
        guard allFeedback.count >= 12 else { return [] }

        var patterns: [DayPattern] = []

        for dayOfWeek in 1...7 {
            let dayFeedback = allFeedback.filter { $0.dayOfWeek == dayOfWeek }
            guard dayFeedback.count >= 2 else { continue }

            let dayAverage = dayFeedback.map { Double($0.energyScore) }.reduce(0, +) / Double(dayFeedback.count)
            let overallAverage = allFeedback.map { Double($0.energyScore) }.reduce(0, +) / Double(allFeedback.count)

            let deviation = dayAverage - overallAverage
            if abs(deviation) > 0.3 {
                patterns.append(DayPattern(dayOfWeek: dayOfWeek, adjustment: deviation))
            }
        }

        return patterns.sorted { abs($0.adjustment) > abs($1.adjustment) }
    }
}

// MARK: - Supporting Types

enum AIInsightCategory: String, CaseIterable {
    case patterns = "patterns"
    case context = "context"

    var displayName: String {
        switch self {
        case .patterns: return "Patterns"
        case .context: return "Context"
        }
    }
}

// MARK: - Context Correlation Row

struct ContextCorrelationRow: View {
    let correlation: TagCorrelation

    var body: some View {
        HStack(spacing: 12) {
            // Tag Icon
            Image(systemName: correlation.tag.icon)
                .foregroundColor(correlation.tag.color)
                .frame(width: 20)

            // Tag Name
            Text(correlation.tag.rawValue)
                .font(.subheadline)
                .foregroundColor(.primary)

            Spacer()

            // Impact Indicator
            HStack(spacing: 6) {
                // Impact Direction
                Image(systemName: correlation.isPositive ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                    .foregroundColor(correlation.isPositive ? .green : .red)
                    .font(.caption)

                // Impact Magnitude
                Text(String(format: "%.1f", abs(correlation.impact)))
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(correlation.isPositive ? .green : .red)

                // Confidence Indicator
                ConfidenceBar(confidence: correlation.confidence)
                    .frame(width: 30, height: 4)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Day Pattern Row

struct DayPatternRow: View {
    let pattern: DayPattern

    var body: some View {
        HStack {
            Text(pattern.dayName)
                .font(.caption)
                .foregroundColor(.primary)

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: pattern.adjustment > 0 ? "arrow.up" : "arrow.down")
                    .foregroundColor(pattern.adjustment > 0 ? .green : .red)
                    .font(.caption2)

                Text(String(format: "%.1f", abs(pattern.adjustment)))
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(pattern.adjustment > 0 ? .green : .red)
            }
        }
    }
}

// MARK: - All Insights Modal

struct AllInsightsModal: View {
    @Environment(\.presentationMode) var presentationMode
    let insights: [AIInsight]
    let contextCorrelations: [TagCorrelation]
    let selectedType: AIInsightCategory

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    if selectedType == .patterns {
                        // Pattern Insights
                        ForEach(insights) { insight in
                            VStack(alignment: .leading, spacing: 14) {
                                // Header
                                HStack(spacing: 8) {
                                    Image(systemName: insight.type.icon)
                                        .font(.title3)
                                        .foregroundColor(insight.type.color)

                                    Text(insight.title)
                                        .font(.headline)
                                        .fontWeight(.semibold)

                                    Spacer()
                                }

                                // Explanation
                                Text(insight.explanation)
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)

                                // Expected impact
                                if let impact = insight.expectedImpact {
                                    HStack(spacing: 6) {
                                        Image(systemName: "arrow.up.circle.fill")
                                            .foregroundColor(.emeraldGreen)

                                        Text("Expected improvement: +\(impact)%")
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.emeraldGreen)
                                    }
                                }

                                // Confidence
                                ConfidenceBar(confidence: insight.confidence)

                                // Data points
                                Text("Based on \(insight.dataPoints) completed blocks")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(20)
                            .background(insight.type.color.opacity(0.08))
                            .cornerRadius(16)
                        }
                    } else {
                        // Context Insights
                        ForEach(contextCorrelations) { correlation in
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: correlation.tag.icon)
                                        .foregroundColor(correlation.tag.color)

                                    Text(correlation.tag.rawValue)
                                        .font(.headline)
                                        .fontWeight(.medium)

                                    Spacer()

                                    Text(correlation.impactDescription)
                                        .font(.caption)
                                        .foregroundColor(correlation.isPositive ? .green : .red)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(correlation.isPositive ? Color.green.opacity(0.1) : Color.red.opacity(0.1))
                                        )
                                }

                                Text("Impact: \(String(format: "%.1f", correlation.impact)) energy points")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)

                                ConfidenceBar(confidence: correlation.confidence)

                                Text("Based on \(correlation.sampleCount) sessions")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(16)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                        }
                    }
                }
                .padding(24)
            }
            .navigationTitle("All \(selectedType.displayName) Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Shimmer Effect
struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    gradient: Gradient(colors: [
                        .clear,
                        .white.opacity(0.3),
                        .clear
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase)
                .mask(content)
            )
            .onAppear {
                withAnimation(Animation.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 400
                }
            }
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerModifier())
    }
}

// MARK: - Preview
struct AIInsightsCard_Previews: PreviewProvider {
    static var previews: some View {
        AIInsightsCard()
            .environmentObject(FocusBlockManager())
            .environmentObject(EnergyDataManager.shared)
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}