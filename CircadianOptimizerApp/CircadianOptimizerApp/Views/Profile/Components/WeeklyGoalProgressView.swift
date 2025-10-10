import SwiftUI

// MARK: - Weekly Goal Progress View
/// Comprehensive view showing weekly progress for all selected goals
struct WeeklyGoalProgressView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var goalManager = GoalManager.shared
    @State private var selectedTimeRange: TimeRange = .sevenDays

    enum TimeRange: String, CaseIterable {
        case sevenDays = "7D"
        case thirtyDays = "30D"
        case ninetyDays = "90D"

        var days: Int {
            switch self {
            case .sevenDays: return 7
            case .thirtyDays: return 30
            case .ninetyDays: return 90
            }
        }

        var title: String {
            switch self {
            case .sevenDays: return "Last 7 Days"
            case .thirtyDays: return "Last 30 Days"
            case .ninetyDays: return "Last 90 Days"
            }
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    if goalManager.selectedGoals.isEmpty {
                        emptyStateView
                    } else {
                        // Time Range Picker
                        timeRangePicker

                        // Goals Progress
                        ForEach(Array(goalManager.selectedGoals).sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) { goal in
                            GoalProgressDetailCard(goal: goal, timeRange: selectedTimeRange)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Goal Progress")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "target")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))

            Text("No Goals Set")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Set your goals in the Profile tab to start tracking your progress")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    // MARK: - Time Range Picker

    private var timeRangePicker: some View {
        HStack(spacing: 12) {
            ForEach(TimeRange.allCases, id: \.self) { range in
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    selectedTimeRange = range
                }) {
                    Text(range.rawValue)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(selectedTimeRange == range ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedTimeRange == range ? Color.primaryRed : Color(.systemGray6))
                        )
                }
            }
        }
    }
}

// MARK: - Goal Progress Detail Card

struct GoalProgressDetailCard: View {
    let goal: UserGoal
    let timeRange: WeeklyGoalProgressView.TimeRange
    @ObservedObject private var goalManager = GoalManager.shared

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(goal.color.opacity(0.2))
                            .frame(width: 48, height: 48)

                        Image(systemName: goal.icon)
                            .font(.title3)
                            .foregroundColor(goal.color)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.rawValue)
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text(goal.whatItMeans)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }

                Divider()

                if let progress = goalManager.goalProgresses[goal] {
                    if progress.baselineEstablished {
                        establishedProgressView(progress: progress)
                    } else {
                        baselineProgressView(progress: progress)
                    }
                } else {
                    Text("No data available")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Established Progress View

    @ViewBuilder
    private func establishedProgressView(progress: GoalProgress) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            // Overall Progress
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Overall Progress")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Spacer()

                    Text("\(progress.calculateProgressPercentage())%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(goal.color)
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 8)
                            .cornerRadius(4)

                        Rectangle()
                            .fill(goal.color)
                            .frame(width: geometry.size.width * CGFloat(progress.calculateProgressPercentage()) / 100.0, height: 8)
                            .cornerRadius(4)
                        
                        // Achievement milestone markers
                        AchievementMilestoneMarkers(
                            progress: progress.calculateProgressPercentage(),
                            geometry: geometry,
                            goal: goal
                        )
                    }
                }
                .frame(height: 8)

                Text(progress.getProgressStatus())
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Key Metrics
            if let baseline = progress.baselineMetrics, let current = progress.currentMetrics {
                keyMetricsView(goal: goal, baseline: baseline, current: current)
            }

            // Weekly Snapshots
            if !progress.weeklyProgress.isEmpty {
                weeklySnapshotsView(snapshots: progress.weeklyProgress)
            }
        }
    }

    // MARK: - Baseline Progress View

    @ViewBuilder
    private func baselineProgressView(progress: GoalProgress) -> some View {
        let baselineProgress = goalManager.getBaselineProgress(for: goal)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "flag.fill")
                    .foregroundColor(.orange)

                Text("Establishing Baseline")
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            Text("Complete \(baselineProgress.required - baselineProgress.current) more focus block\(baselineProgress.required - baselineProgress.current == 1 ? "" : "s") with feedback to establish your baseline")
                .font(.caption)
                .foregroundColor(.secondary)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 6)
                        .cornerRadius(3)

                    Rectangle()
                        .fill(goal.color)
                        .frame(width: geometry.size.width * CGFloat(baselineProgress.current) / CGFloat(baselineProgress.required), height: 6)
                        .cornerRadius(3)
                }
            }
            .frame(height: 6)

            HStack {
                Text("\(baselineProgress.current) / \(baselineProgress.required)")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(goal.color)

                Spacer()

                Text("\(Int(Double(baselineProgress.current) / Double(baselineProgress.required) * 100))%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Key Metrics View

    @ViewBuilder
    private func keyMetricsView(goal: UserGoal, baseline: BaselineMetrics, current: CurrentMetrics) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Key Metrics")
                .font(.subheadline)
                .fontWeight(.semibold)

            VStack(spacing: 8) {
                switch goal {
                case .energyOptimization:
                    GoalMetricRow(
                        title: "Energy Alignment",
                        baseline: baseline.energyOptimizationScore,
                        current: current.energyOptimizationScore,
                        format: "%.1f%%",
                        color: goal.color
                    )
                    GoalMetricRow(
                        title: "Energy Crashes",
                        baseline: baseline.energyCrashFrequency,
                        current: current.energyCrashFrequency,
                        format: "%.1f%%",
                        color: goal.color,
                        inverse: true
                    )

                case .peakPerformance:
                    GoalMetricRow(
                        title: "Peak Hour Usage",
                        baseline: baseline.peakHourUtilization,
                        current: current.peakHourUtilization,
                        format: "%.1f%%",
                        color: goal.color
                    )
                    GoalMetricRow(
                        title: "Peak Quality",
                        baseline: baseline.peakHourPerformanceQuality,
                        current: current.peakHourPerformanceQuality,
                        format: "%.1f%%",
                        color: goal.color
                    )

                case .focusConsistency:
                    GoalMetricRow(
                        title: "Completion Rate",
                        baseline: baseline.completionRate,
                        current: current.completionRate,
                        format: "%.1f%%",
                        color: goal.color
                    )
                    GoalMetricRow(
                        title: "Current Streak",
                        baseline: Double(baseline.currentStreak),
                        current: Double(current.currentStreak),
                        format: "%.0f days",
                        color: goal.color
                    )

                case .workLifeBalance:
                    GoalMetricRow(
                        title: "Balance Score",
                        baseline: baseline.balanceScore,
                        current: current.balanceScore,
                        format: "%.1f%%",
                        color: goal.color
                    )
                    GoalMetricRow(
                        title: "Work/Energy Ratio",
                        baseline: baseline.workEnergyRatio * 100,
                        current: current.workEnergyRatio * 100,
                        format: "%.1f%%",
                        color: goal.color
                    )
                }
            }
        }
    }

    // MARK: - Weekly Snapshots View

    @ViewBuilder
    private func weeklySnapshotsView(snapshots: [WeeklyProgressSnapshot]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Weekly History")
                .font(.subheadline)
                .fontWeight(.semibold)

            ForEach(snapshots.suffix(4).reversed()) { snapshot in
                WeeklySnapshotRow(snapshot: snapshot, color: goal.color)
            }
        }
    }
}

// MARK: - Goal Metric Row

struct GoalMetricRow: View {
    let title: String
    let baseline: Double
    let current: Double
    let format: String
    let color: Color
    var inverse: Bool = false  // true if lower is better (e.g., crash frequency)

    private var change: Double {
        return current - baseline
    }

    private var isImprovement: Bool {
        return inverse ? change < 0 : change > 0
    }

    private var changePercent: Double {
        guard baseline > 0 else { return 0 }
        return (change / baseline) * 100
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(String(format: format, current))
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            Spacer()

            if abs(change) > 0.1 {
                HStack(spacing: 4) {
                    Image(systemName: isImprovement ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption)
                        .foregroundColor(isImprovement ? .emeraldGreen : .primaryRed)

                    Text(String(format: "%.1f%%", abs(changePercent)))
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(isImprovement ? .emeraldGreen : .primaryRed)
                }
            } else {
                Text("Stable")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Weekly Snapshot Row

struct WeeklySnapshotRow: View {
    let snapshot: WeeklyProgressSnapshot
    let color: Color

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(dateFormatter.string(from: snapshot.weekStartDate)) - \(dateFormatter.string(from: snapshot.weekEndDate))")
                    .font(.caption)
                    .fontWeight(.medium)

                Spacer()

                Text("\(snapshot.progressPercentage)%")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(color)
            }

            // Achievements
            if !snapshot.keyAchievements.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(snapshot.keyAchievements, id: \.self) { achievement in
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption2)
                                .foregroundColor(.emeraldGreen)

                            Text(achievement)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            // Improvement Areas
            if !snapshot.improvementAreas.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(snapshot.improvementAreas, id: \.self) { area in
                        HStack(spacing: 6) {
                            Image(systemName: "lightbulb.fill")
                                .font(.caption2)
                                .foregroundColor(.orange)

                            Text(area)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - Previews

struct WeeklyGoalProgressView_Previews: PreviewProvider {
    static var previews: some View {
        WeeklyGoalProgressView()
    }
}
