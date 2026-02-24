import SwiftUI
import Charts

// MARK: - Recovery Analytics View
/// Displays recovery insights, trends, and effectiveness analytics
struct RecoveryAnalyticsView: View {
    @ObservedObject var recoveryAnalyticsService: RecoveryAnalyticsService
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService

    @State private var selectedTimeframe: AnalyticsTimeframe = .week
    @State private var selectedTriggerType: RecoveryTriggerType? = nil
    @State private var showingInsightDetails = false
    @State private var selectedInsight: RecoveryInsight?

    enum AnalyticsTimeframe: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case quarter = "3 Months"

        var days: Int {
            switch self {
            case .week: return 7
            case .month: return 30
            case .quarter: return 90
            }
        }
    }

    var body: some View {
        NavigationView {
            ScrollView(showsIndicators: true) {
                VStack(spacing: 24) {
                    // Header with timeframe selection
                    analyticsHeader

                    // Weekly summary card
                    weeklySummaryCard

                    // Recovery effectiveness chart
                    effectivenessChart

                    // Recovery frequency by type
                    recoveryTypeBreakdown

                    // Personalized insights
                    insightsSection

                    // Recent recovery sessions
                    recentSessionsSection
                }
                .padding()
            }
            .navigationTitle("Recovery Analytics")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                refreshAnalytics()
            }
        }
        .sheet(item: $selectedInsight) { insight in
            InsightDetailView(insight: insight)
        }
        .onAppear {
            refreshAnalytics()
        }
    }

    // MARK: - Analytics Header
    private var analyticsHeader: some View {
        VStack(spacing: 16) {
            // Timeframe picker
            Picker("Timeframe", selection: $selectedTimeframe) {
                ForEach(AnalyticsTimeframe.allCases, id: \.self) { timeframe in
                    Text(timeframe.rawValue).tag(timeframe)
                }
            }
            .pickerStyle(SegmentedPickerStyle())

            // Recovery type filter
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    RecoveryTypeFilterChip(
                        type: nil,
                        isSelected: selectedTriggerType == nil,
                        onTap: { selectedTriggerType = nil }
                    )

                    ForEach(RecoveryTriggerType.allCases, id: \.self) { type in
                        RecoveryTypeFilterChip(
                            type: type,
                            isSelected: selectedTriggerType == type,
                            onTap: { selectedTriggerType = type }
                        )
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Weekly Summary Card
    private var weeklySummaryCard: some View {
        let report = recoveryAnalyticsService.generateWeeklyReport()

        return GlassContainer(depth: .deep, cornerRadius: 16) {
            VStack(spacing: 16) {
                HStack {
                    Text("This Week's Recovery")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "leaf.fill")
                        .foregroundColor(.green)
                }

                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 16) {
                    RecoveryStatCard(
                        title: "Suggestions",
                        value: "\(report.totalSuggestions)",
                        subtitle: "Received",
                        icon: "lightbulb.fill",
                        color: .blue
                    )

                    RecoveryStatCard(
                        title: "Average",
                        value: String(format: "%.1f", report.averageEffectiveness),
                        subtitle: "Effectiveness",
                        icon: "star.fill",
                        color: .yellow
                    )

                    RecoveryStatCard(
                        title: "Time",
                        value: formatDuration(report.totalRecoveryTime),
                        subtitle: "Recovered",
                        icon: "clock.fill",
                        color: .blue
                    )
                }

                if !report.achievements.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Week Highlights")
                            .font(.subheadline)
                            .fontWeight(.medium)

                        ForEach(Array(report.achievements.prefix(3)), id: \.self) { achievement in
                            HStack {
                                Image(systemName: "star.fill")
                                    .foregroundColor(.yellow)
                                Text(achievement)
                                    .font(.caption)
                                Spacer()
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            }
            .padding()
        }
    }

    // MARK: - Effectiveness Chart
    private var effectivenessChart: some View {
        GlassContainer(depth: .medium, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Recovery Effectiveness Trends")
                    .font(.headline)
                    .fontWeight(.semibold)

                let chartData = getEffectivenessChartData()

                if !chartData.isEmpty {
                    Chart(chartData, id: \.date) { dataPoint in
                        LineMark(
                            x: .value("Date", dataPoint.date),
                            y: .value("Effectiveness", dataPoint.effectiveness)
                        )
                        .foregroundStyle(.blue)
                        .lineStyle(StrokeStyle(lineWidth: 3))

                        PointMark(
                            x: .value("Date", dataPoint.date),
                            y: .value("Effectiveness", dataPoint.effectiveness)
                        )
                        .foregroundStyle(.blue)
                        .symbolSize(50)
                    }
                    .frame(height: 150)
                    .chartYScale(domain: 1...5)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading, values: [1, 3, 5]) { value in
                            AxisValueLabel {
                                if let rating = value.as(Int.self) {
                                    Text(getEffectivenessLabel(rating))
                                        .font(.caption2)
                                }
                            }
                        }
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.title)
                            .foregroundColor(.secondary)

                        Text("No recovery data yet")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Text("Complete a few recovery sessions to see your effectiveness trends")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(height: 150)
                }
            }
            .padding()
        }
    }

    // MARK: - Recovery Type Breakdown
    private var recoveryTypeBreakdown: some View {
        GlassContainer(depth: .medium, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Recovery by Trigger Type")
                    .font(.headline)
                    .fontWeight(.semibold)

                let typeStats = getRecoveryTypeStats()

                if !typeStats.isEmpty {
                    ForEach(typeStats, id: \.type) { stat in
                        RecoveryTypeStatRow(stat: stat)
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.pie")
                            .font(.title)
                            .foregroundColor(.secondary)

                        Text("No recovery patterns yet")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }
            }
            .padding()
        }
    }

    // MARK: - Insights Section
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Personal Insights")
                .font(.headline)
                .fontWeight(.semibold)

            let insights = recoveryAnalyticsService.insights

            if !insights.isEmpty {
                ForEach(insights.prefix(3), id: \.id) { insight in
                    RecoveryInsightCard(insight: insight) {
                        selectedInsight = insight
                        showingInsightDetails = true
                    }
                }

                if insights.count > 3 {
                    Button("View All Insights (\(insights.count - 3) more)") {
                        // Navigate to full insights view
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
            } else {
                GlassContainer(depth: .subtle, cornerRadius: 12) {
                    VStack(spacing: 12) {
                        Image(systemName: "lightbulb")
                            .font(.title)
                            .foregroundColor(.secondary)

                        Text("Insights coming soon")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Text("Complete more recovery sessions to unlock personalized insights")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                }
            }
        }
    }

    // MARK: - Recent Sessions
    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Sessions")
                    .font(.headline)
                    .fontWeight(.semibold)
                Spacer()
                Button("View All") {
                    // Navigate to full history
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }

            let recentSessions = recoveryTrackingService.recoveryHistory
                .filter { $0.userResponse == .completed }
                .sorted { $0.suggestedAt > $1.suggestedAt }
                .prefix(5)

            if !recentSessions.isEmpty {
                ForEach(Array(recentSessions), id: \.id) { session in
                    RecoverySessionRow(session: session)
                }
            } else {
                GlassContainer(depth: .subtle, cornerRadius: 12) {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.title)
                            .foregroundColor(.secondary)

                        Text("No completed sessions yet")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Text("Start your first recovery session to see your history here")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                }
            }
        }
    }

    // MARK: - Data Processing
    private func refreshAnalytics() {
        // Trigger analytics refresh
        // The services should automatically update their Published properties
    }

    private func getEffectivenessChartData() -> [EffectivenessDataPoint] {
        let calendar = Calendar.current
        let now = Date()
        let startDate = calendar.date(byAdding: .day, value: -selectedTimeframe.days, to: now) ?? now

        let sessions = recoveryTrackingService.recoveryHistory
            .filter { session in
                session.suggestedAt >= startDate &&
                session.userResponse == .completed &&
                session.effectivenessRating != nil
            }

        let groupedByDate = Dictionary(grouping: sessions) { session in
            calendar.startOfDay(for: session.suggestedAt)
        }

        return groupedByDate.map { date, sessions in
            let avgEffectiveness = sessions.compactMap { $0.effectivenessRating }
                .reduce(0, +) / sessions.count
            return EffectivenessDataPoint(date: date, effectiveness: Double(avgEffectiveness))
        }.sorted { $0.date < $1.date }
    }

    private func getRecoveryTypeStats() -> [RecoveryTypeStat] {
        let sessions = recoveryTrackingService.recoveryHistory
            .filter { $0.userResponse == .completed }

        let groupedByType = Dictionary(grouping: sessions) { $0.triggerType }

        return groupedByType.map { type, sessions in
            let avgEffectiveness = sessions.compactMap { $0.effectivenessRating }
                .reduce(0, +) / max(1, sessions.count)

            return RecoveryTypeStat(
                type: type,
                count: sessions.count,
                averageEffectiveness: Double(avgEffectiveness),
                totalDuration: sessions.compactMap { $0.actualDuration }.reduce(0, +)
            )
        }.sorted { $0.count > $1.count }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getEffectivenessLabel(_ rating: Int) -> String {
        switch rating {
        case 1: return "Poor"
        case 3: return "Good"
        case 5: return "Great"
        default: return ""
        }
    }
}

// MARK: - Supporting Views

struct RecoveryTypeFilterChip: View {
    let type: RecoveryTriggerType?
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                if let type = type {
                    Image(systemName: type.icon)
                        .font(.caption)
                } else {
                    Image(systemName: "circle.grid.2x2")
                        .font(.caption)
                }

                Text(type?.rawValue ?? "All")
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? (type?.color ?? .blue) : Color(.systemBackground))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(20)
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(isSelected ? Color.clear : Color.gray.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct RecoveryStatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)

            VStack(spacing: 2) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground).opacity(0.8))
        .cornerRadius(12)
    }
}

struct RecoveryTypeStatRow: View {
    let stat: RecoveryTypeStat

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Image(systemName: stat.type.icon)
                        .foregroundColor(stat.type.color)
                    Text(stat.type.rawValue)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }

                HStack {
                    Text("\(stat.count) sessions")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach(1...5, id: \.self) { rating in
                            Image(systemName: rating <= Int(stat.averageEffectiveness) ? "star.fill" : "star")
                                .font(.caption2)
                                .foregroundColor(rating <= Int(stat.averageEffectiveness) ? .yellow : .gray)
                        }
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(String(format: "%.1f", stat.averageEffectiveness))
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(stat.type.color)

                Text("avg rating")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}

struct RecoveryInsightCard: View {
    let insight: RecoveryInsight
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            GlassContainer(depth: .subtle, cornerRadius: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: getInsightIcon(insight.type))
                                .foregroundColor(.blue)
                            Text(insight.title)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .multilineTextAlignment(.leading)
                        }

                        Text(insight.message)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)

                        if insight.actionable {
                            Text("Tap for details")
                                .font(.caption2)
                                .foregroundColor(.blue)
                        }
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
            }
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func getInsightIcon(_ type: RecoveryInsight.InsightType) -> String {
        switch type {
        case .lowAcceptance: return "exclamationmark.triangle"
        case .highEffectiveness: return "checkmark.circle"
        case .lowCompletion: return "clock.arrow.circlepath"
        case .optimalTiming: return "clock"
        case .effectiveActivity: return "star.circle"
        case .insufficientRecovery: return "battery.25"
        case .balancedRecovery: return "scale.3d"
        }
    }
}

struct RecoverySessionRow: View {
    let session: RecoverySession

    var body: some View {
        HStack {
            Image(systemName: session.triggerType.icon)
                .foregroundColor(session.triggerType.color)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(session.triggerType.rawValue)
                    .font(.subheadline)
                    .fontWeight(.medium)

                HStack {
                    Text(formatRelativeDate(session.suggestedAt))
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if let duration = session.actualDuration {
                        Text("• \(formatDuration(duration))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            if let rating = session.effectivenessRating {
                HStack(spacing: 2) {
                    ForEach(1...5, id: \.self) { star in
                        Image(systemName: star <= rating ? "star.fill" : "star")
                            .font(.caption2)
                            .foregroundColor(star <= rating ? .yellow : .gray)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func formatRelativeDate(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"
            return formatter.string(from: date)
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        return "\(minutes)m"
    }
}

// MARK: - Insight Detail View
struct InsightDetailView: View {
    let insight: RecoveryInsight
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 20) {
                Text(insight.title)
                    .font(.title2)
                    .fontWeight(.semibold)

                Text(insight.message)
                    .font(.body)

                if insight.actionable {
                    Text("Recommendations")
                        .font(.headline)
                        .padding(.top)

                    Text("Based on your patterns, consider adjusting your recovery preferences or timing.")
                        .font(.body)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Insight Details")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: Button("Done") { dismiss() })
        }
    }
}

// MARK: - Data Models
struct EffectivenessDataPoint {
    let date: Date
    let effectiveness: Double
}

struct RecoveryTypeStat {
    let type: RecoveryTriggerType
    let count: Int
    let averageEffectiveness: Double
    let totalDuration: TimeInterval
}

// MARK: - Preview
#Preview {
    RecoveryAnalyticsView(
        recoveryAnalyticsService: RecoveryAnalyticsService(
            recoveryTrackingService: RecoveryTrackingService(),
            focusBlockManager: FocusBlockManager()
        ),
        recoveryTrackingService: RecoveryTrackingService()
    )
}