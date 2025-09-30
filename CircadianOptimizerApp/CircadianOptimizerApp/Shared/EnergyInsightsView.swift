import SwiftUI

// MARK: - Energy Insights View
struct EnergyInsightsView: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @State private var selectedTimeRange: InsightsTimeRange = .week
    @State private var currentTime = Date()

    enum InsightsTimeRange: String, CaseIterable {
        case week = "7D"
        case month = "30D"
        case threeMonths = "90D"

        var displayName: String {
            switch self {
            case .week: return "Week"
            case .month: return "Month"
            case .threeMonths: return "3 Months"
            }
        }

        var days: Int {
            switch self {
            case .week: return 7
            case .month: return 30
            case .threeMonths: return 90
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Energy Insights")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                            Spacer()

                            // Time Range Picker
                            Picker("Time Range", selection: $selectedTimeRange) {
                                ForEach(InsightsTimeRange.allCases, id: \.self) { range in
                                    Text(range.rawValue)
                                        .tag(range)
                                }
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            .frame(width: 120)
                        }

                        Text("Track your energy patterns and optimization progress")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                    // Energy Pattern Overview
                    EnergyPatternCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode,
                        timeRange: selectedTimeRange
                    )

                    // Energy Efficiency Score
                    EnergyEfficiencyCard(
                        focusBlockManager: focusBlockManager,
                        timeRange: selectedTimeRange
                    )

                    // Weekly Energy Trends
                    WeeklyEnergyTrendCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode,
                        timeRange: selectedTimeRange
                    )

                    // Coaching Insights
                    CoachingInsightsCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )

                    // Energy Optimization Tips
                    EnergyOptimizationTipsCard(
                        focusBlockManager: focusBlockManager
                    )
                }
                .padding(.bottom, 100) // Account for tab bar
            }
        }
        .background(LinearGradient(
            gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        ))
        .onAppear {
            currentTime = Date()
        }
    }
}

// MARK: - Energy Pattern Card
struct EnergyPatternCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "waveform.path.ecg")
                        .foregroundColor(.skyBlue)
                        .font(.title2)
                    Text("Energy Pattern")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Energy Status
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Current Energy")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Circle()
                                .fill(getCurrentEnergyColor())
                                .frame(width: 12, height: 12)
                            Text(getCurrentEnergyLevel())
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("Peak Hours Today")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(getPeakHoursToday())
                            .font(.subheadline)
                            .fontWeight(.medium)
                    }
                }

                // Energy Pattern Visualization
                EnergyPatternChart(
                    focusBlockManager: focusBlockManager,
                    energyDisplayMode: energyDisplayMode
                )

                // Pattern Insights
                VStack(alignment: .leading, spacing: 8) {
                    Text("Pattern Insights")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text(getPatternInsight())
                        .font(.footnote)
                        .foregroundColor(.primary)
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        if energyDisplayMode {
            let score = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(score)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let energyLevel = getCurrentEnergyLevel()
        switch energyLevel {
        case "High": return .red
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        case "Very Low": return .blue.opacity(0.7)
        default: return .secondary
        }
    }

    private func getPeakHoursToday() -> String {
        let peakHours = (0..<24).compactMap { hour -> Int? in
            let energyLevel = energyDisplayMode ?
                convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
                SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return energyLevel == "High" ? hour : nil
        }

        if peakHours.isEmpty {
            return "None today"
        } else if peakHours.count == 1 {
            return "\(peakHours[0]):00"
        } else {
            let start = peakHours.min() ?? 0
            let end = peakHours.max() ?? 0
            return "\(start):00-\(end):00"
        }
    }

    private func getPatternInsight() -> String {
        let insights = [
            "Your energy peaks in the morning, ideal for deep work sessions.",
            "Consider scheduling demanding tasks during your high-energy periods.",
            "Your energy pattern shows good alignment with natural circadian rhythms.",
            "Focus blocks scheduled during peak energy show 23% better completion rates."
        ]
        return insights.randomElement() ?? insights[0]
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }
}

// MARK: - Energy Pattern Chart
struct EnergyPatternChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("24-Hour Energy Pattern")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 2) {
                ForEach(0..<24, id: \.self) { hour in
                    Rectangle()
                        .fill(getEnergyColorForHour(hour))
                        .frame(height: getEnergyHeightForHour(hour))
                        .frame(maxWidth: .infinity)
                        .cornerRadius(1)
                }
            }
            .frame(height: 60)

            // Hour labels
            HStack {
                Text("12AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("6AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("12PM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("6PM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("12AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func getEnergyColorForHour(_ hour: Int) -> Color {
        let energyLevel = energyDisplayMode ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        switch energyLevel {
        case "High": return .red.opacity(0.8)
        case "Medium-High": return .orange.opacity(0.8)
        case "Medium": return .yellow.opacity(0.8)
        case "Medium-Low": return .cyan.opacity(0.8)
        case "Low": return .blue.opacity(0.8)
        case "Very Low": return .blue.opacity(0.5)
        default: return .secondary.opacity(0.3)
        }
    }

    private func getEnergyHeightForHour(_ hour: Int) -> CGFloat {
        let energyLevel = energyDisplayMode ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        switch energyLevel {
        case "High": return 60
        case "Medium-High": return 48
        case "Medium": return 36
        case "Medium-Low": return 24
        case "Low": return 16
        case "Very Low": return 8
        default: return 20
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }
}

// MARK: - Energy Efficiency Card
struct EnergyEfficiencyCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "gauge.medium")
                        .foregroundColor(.emeraldGreen)
                        .font(.title2)
                    Text("Energy Efficiency")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Efficiency Score
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Efficiency Score")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(alignment: .bottom, spacing: 4) {
                            Text("\(getEfficiencyScore())%")
                                .font(.title)
                                .fontWeight(.bold)
                                .foregroundColor(.emeraldGreen)

                            if getEfficiencyTrend() > 0 {
                                Image(systemName: "arrow.up")
                                    .foregroundColor(.emeraldGreen)
                                    .font(.caption)
                            } else if getEfficiencyTrend() < 0 {
                                Image(systemName: "arrow.down")
                                    .foregroundColor(.red)
                                    .font(.caption)
                            }
                        }
                    }

                    Spacer()

                    // Efficiency Ring
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.2), lineWidth: 8)
                            .frame(width: 60, height: 60)

                        Circle()
                            .trim(from: 0, to: CGFloat(getEfficiencyScore()) / 100)
                            .stroke(Color.emeraldGreen, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .frame(width: 60, height: 60)
                            .rotationEffect(.degrees(-90))
                    }
                }

                // Efficiency Breakdown
                VStack(alignment: .leading, spacing: 8) {
                    Text("Focus Block Performance")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack {
                        EfficiencyMetric(
                            title: "Completed",
                            value: "\(getCompletedBlocks())",
                            color: .emeraldGreen
                        )

                        EfficiencyMetric(
                            title: "On Time",
                            value: "\(getOnTimeBlocks())",
                            color: .skyBlue
                        )

                        EfficiencyMetric(
                            title: "Peak Energy",
                            value: "\(getPeakEnergyBlocks())",
                            color: .orange
                        )
                    }
                }

                // Improvement Suggestion
                Text("💡 Try scheduling more demanding tasks during your 9-11 AM peak energy window for better results.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getEfficiencyScore() -> Int {
        // Calculate based on completion rate and energy alignment
        let recentBlocks = focusBlockManager.focusBlocks.filter { block in
            let daysSince = Calendar.current.dateComponents([.day], from: block.startTime, to: Date()).day ?? 0
            return daysSince <= timeRange.days
        }

        guard !recentBlocks.isEmpty else { return 75 }

        let completedCount = recentBlocks.filter { !$0.wasStoppedEarly }.count
        let completionRate = Double(completedCount) / Double(recentBlocks.count)

        return Int(completionRate * 100)
    }

    private func getEfficiencyTrend() -> Int {
        // Simulate trend calculation
        return [5, -2, 8, 0, 3].randomElement() ?? 0
    }

    private func getCompletedBlocks() -> Int {
        return focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count
    }

    private func getOnTimeBlocks() -> Int {
        return focusBlockManager.focusBlocks.filter { $0.startTime <= Date() }.count
    }

    private func getPeakEnergyBlocks() -> Int {
        return focusBlockManager.focusBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return energyLevel == "High"
        }.count
    }
}

// MARK: - Efficiency Metric
struct EfficiencyMetric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(color)

            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Weekly Energy Trend Card
struct WeeklyEnergyTrendCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .foregroundColor(.purple)
                        .font(.title2)
                    Text("Energy Trends")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Trend Chart Placeholder
                VStack(alignment: .leading, spacing: 8) {
                    Text("Average Energy by Hour")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    // Simple trend visualization
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<24, id: \.self) { hour in
                            Rectangle()
                                .fill(getTrendColorForHour(hour))
                                .frame(width: 8, height: getTrendHeightForHour(hour))
                                .cornerRadius(2)
                        }
                    }
                    .frame(height: 40)
                }

                // Trend Insights
                VStack(alignment: .leading, spacing: 8) {
                    Text("Key Insights")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        InsightRow(
                            icon: "arrow.up.circle.fill",
                            text: "Peak performance: 9-11 AM",
                            color: .emeraldGreen
                        )

                        InsightRow(
                            icon: "arrow.down.circle.fill",
                            text: "Energy dip: 2-4 PM",
                            color: .orange
                        )

                        InsightRow(
                            icon: "clock.fill",
                            text: "Best for deep work: Morning hours",
                            color: .skyBlue
                        )
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getTrendColorForHour(_ hour: Int) -> Color {
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        switch energyLevel {
        case "High": return .red.opacity(0.7)
        case "Medium-High": return .orange.opacity(0.7)
        case "Medium": return .yellow.opacity(0.7)
        case "Medium-Low": return .cyan.opacity(0.7)
        case "Low": return .blue.opacity(0.7)
        case "Very Low": return .blue.opacity(0.4)
        default: return .secondary.opacity(0.3)
        }
    }

    private func getTrendHeightForHour(_ hour: Int) -> CGFloat {
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        switch energyLevel {
        case "High": return 40
        case "Medium-High": return 32
        case "Medium": return 24
        case "Medium-Low": return 18
        case "Low": return 12
        case "Very Low": return 6
        default: return 15
        }
    }
}

// MARK: - Insight Row
struct InsightRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.caption)

            Text(text)
                .font(.footnote)
                .foregroundColor(.primary)

            Spacer()
        }
    }
}

// MARK: - Coaching Insights Card
struct CoachingInsightsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.primaryRed)
                        .font(.title2)
                    Text("Coaching Insights")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 12) {
                    CoachingTip(
                        type: .success,
                        title: "Great Energy Alignment!",
                        message: "You've scheduled 80% of your deep work during peak energy hours this week."
                    )

                    CoachingTip(
                        type: .suggestion,
                        title: "Optimize Afternoon Schedule",
                        message: "Consider light tasks during your 2-4 PM energy dip to maintain momentum."
                    )

                    CoachingTip(
                        type: .warning,
                        title: "Energy Debt Alert",
                        message: "3 high-demand tasks scheduled during low energy periods. Consider rescheduling."
                    )
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Coaching Tip
struct CoachingTip: View {
    enum TipType {
        case success, suggestion, warning

        var color: Color {
            switch self {
            case .success: return .emeraldGreen
            case .suggestion: return .skyBlue
            case .warning: return .orange
            }
        }

        var icon: String {
            switch self {
            case .success: return "checkmark.circle.fill"
            case .suggestion: return "lightbulb.fill"
            case .warning: return "exclamationmark.triangle.fill"
            }
        }
    }

    let type: TipType
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: type.icon)
                .foregroundColor(type.color)
                .font(.title3)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(message)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Energy Optimization Tips Card
struct EnergyOptimizationTipsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.title2)
                    Text("Optimization Tips")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 12) {
                    OptimizationTip(
                        title: "Morning Energy Boost",
                        description: "Natural light exposure within 30 minutes of waking can increase morning energy by 23%.",
                        action: "Get sunlight"
                    )

                    OptimizationTip(
                        title: "Afternoon Recovery",
                        description: "A 10-15 minute walk or light stretching during energy dips can restore focus.",
                        action: "Take a break"
                    )

                    OptimizationTip(
                        title: "Peak Performance Window",
                        description: "Schedule your most challenging tasks during your 9-11 AM peak energy window.",
                        action: "Reschedule tasks"
                    )
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Optimization Tip
struct OptimizationTip: View {
    let title: String
    let description: String
    let action: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)

            Text(description)
                .font(.footnote)
                .foregroundColor(.secondary)

            Button(action: {
                // Action implementation
                HapticManager.shared.impact(style: .light)
            }) {
                Text(action)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.skyBlue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.skyBlue.opacity(0.1))
                    .cornerRadius(12)
            }
        }
        .padding(.vertical, 4)
    }
}