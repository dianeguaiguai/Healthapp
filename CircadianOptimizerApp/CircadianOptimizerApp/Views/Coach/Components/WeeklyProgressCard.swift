import SwiftUI

// MARK: - Weekly Progress Card
/// Displays weekly summary with trends and insights
/// Shown in Coach tab, also used for Sunday evening notification
struct WeeklyProgressCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    let timeRange: CoachView.InsightsTimeRange

    @State private var weeklyData: WeeklyData?

    struct WeeklyData {
        var streakStatus: String
        var blocksCompleted: Int
        var goalBlocks: Int
        var energyOptimization: Double
        var energyTrend: String // "up", "down", "stable"
        var trendPercentage: Double
        var bestDay: String
        var bestTime: String
        var nextWeekPeakHours: String
        var feedbackSubmissions: Int
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(getPeriodTitle())
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text(getPeriodDateRange())
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "calendar.badge.checkmark")
                        .font(.title2)
                        .foregroundColor(.purple)
                }

                if let data = weeklyData {
                    VStack(spacing: 16) {
                        // Streak Status
                        StatRow(
                            icon: "flame.fill",
                            iconColor: .orange,
                            title: "Streak",
                            value: data.streakStatus
                        )

                        // Focus Blocks
                        StatRow(
                            icon: "checkmark.circle.fill",
                            iconColor: .emeraldGreen,
                            title: "Focus Blocks",
                            value: "\(data.blocksCompleted) completed",
                            subtitle: getBlocksSubtitle(data: data)
                        )

                        // Energy Optimization
                        StatRow(
                            icon: getTrendIcon(data.energyTrend),
                            iconColor: getTrendColor(data.energyTrend),
                            title: "Energy Optimization",
                            value: getTrendMessage(data: data),
                            subtitle: "Based on block feedback ratings"
                        )
                        
                        // Data Contribution
                        StatRow(
                            icon: "person.crop.circle.badge.checkmark",
                            iconColor: .blue,
                            title: "Data Contribution",
                            value: "\(data.feedbackSubmissions) submissions",
                            subtitle: "Helping improve recommendations for all users"
                        )

                        Divider()

                        // Best Performance
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                Image(systemName: "star.fill")
                                    .font(.caption)
                                    .foregroundColor(.yellow)

                                Text("Best Performance")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            HStack(spacing: 16) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Day")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .textCase(.uppercase)

                                    Text(data.bestDay)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Time")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .textCase(.uppercase)

                                    Text(data.bestTime)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                            }
                        }

                        Divider()

                        // Next Week Preview
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar")
                                    .font(.caption)
                                    .foregroundColor(.blue)

                                Text("Next Week Preview")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            Text("Peak hours: \(data.nextWeekPeakHours)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                } else {
                    // Loading or empty state
                    VStack(spacing: 12) {
                        ProgressView()

                        Text("Analyzing your week...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            generateWeeklyData()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) { _, _ in
            generateWeeklyData()
        }
    }

    // MARK: - Helper Methods

    private func getPeriodTitle() -> String {
        switch timeRange {
        case .week: return "Week in Review"
        case .month: return "Month in Review"
        case .threeMonths: return "Quarter in Review"
        }
    }

    private func getPeriodDateRange() -> String {
        let calendar = Calendar.current
        let now = Date()
        let endDate = now
        let startDate = calendar.date(byAdding: .day, value: -timeRange.days, to: endDate) ?? endDate

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"

        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }

    private func getGoalBlocksForPeriod() -> Int {
        switch timeRange {
        case .week: return 20 // Weekly goal
        case .month: return 80 // Monthly goal (4 weeks * 20)
        case .threeMonths: return 240 // Quarterly goal (3 months * 80)
        }
    }

    private func getBlocksSubtitle(data: WeeklyData) -> String {
        let percentage = Double(data.blocksCompleted) / Double(data.goalBlocks) * 100
        return "\(Int(percentage))% of goal (\(data.goalBlocks) blocks)"
    }

    private func getTrendMessage(data: WeeklyData) -> String {
        let arrow = data.energyTrend == "up" ? "↑" : data.energyTrend == "down" ? "↓" : "→"
        return "\(arrow)\(Int(abs(data.trendPercentage)))% from last week"
    }

    private func getTrendIcon(_ trend: String) -> String {
        switch trend {
        case "up": return "arrow.up.right.circle.fill"
        case "down": return "arrow.down.right.circle.fill"
        default: return "arrow.right.circle.fill"
        }
    }

    private func getTrendColor(_ trend: String) -> Color {
        switch trend {
        case "up": return .emeraldGreen
        case "down": return .orange
        default: return .blue
        }
    }

    private func generateWeeklyData() {
        let calendar = Calendar.current
        let now = Date()
        let endDate = now
        let startDate = calendar.date(byAdding: .day, value: -timeRange.days, to: endDate) ?? endDate

        // Get current period's blocks
        let currentPeriodBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= startDate &&
            block.startTime <= endDate &&
            block.status == .completed
        }

        // Get previous period's blocks for comparison
        let previousPeriodStart = calendar.date(byAdding: .day, value: -timeRange.days, to: startDate) ?? startDate

        let previousPeriodBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= previousPeriodStart &&
            block.startTime < startDate &&
            block.status == .completed
        }

        // Calculate streak status
        let streakStatus = streakManager.currentStreak > 0 ?
            "\(streakManager.currentStreak) days maintained" :
            "Start a new streak!"

        // Count blocks
        let blocksCompleted = currentPeriodBlocks.count
        let goalBlocks = getGoalBlocksForPeriod()

        // Calculate energy optimization trend
        let currentPeriodEnergy = calculateAverageEnergy(blocks: currentPeriodBlocks)
        let previousPeriodEnergy = calculateAverageEnergy(blocks: previousPeriodBlocks)

        let energyOptimization = currentPeriodEnergy
        let trendPercentage = previousPeriodEnergy > 0 ? ((currentPeriodEnergy - previousPeriodEnergy) / previousPeriodEnergy) * 100 : 0
        let energyTrend = abs(trendPercentage) < 5 ? "stable" : trendPercentage > 0 ? "up" : "down"

        // Find best day and time
        let (bestDay, bestTime) = findBestPerformance(blocks: currentPeriodBlocks)

        // Predict next week's peak hours
        let nextWeekPeakHours = predictPeakHours()

        // Count feedback submissions
        let feedbackSubmissions = currentPeriodBlocks.filter { $0.reportedEnergyLevel != nil }.count
        
        weeklyData = WeeklyData(
            streakStatus: streakStatus,
            blocksCompleted: blocksCompleted,
            goalBlocks: goalBlocks,
            energyOptimization: energyOptimization,
            energyTrend: energyTrend,
            trendPercentage: trendPercentage,
            bestDay: bestDay,
            bestTime: bestTime,
            nextWeekPeakHours: nextWeekPeakHours,
            feedbackSubmissions: feedbackSubmissions
        )
    }

    private func calculateAverageEnergy(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        let blocksWithEnergy = blocks.filter { $0.reportedEnergyLevel != nil }
        guard !blocksWithEnergy.isEmpty else { return 0 }

        let totalEnergy = blocksWithEnergy.reduce(0.0) { sum, block in
            sum + Double(block.reportedEnergyLevel ?? 0)
        }

        return totalEnergy / Double(blocksWithEnergy.count)
    }

    private func findBestPerformance(blocks: [FocusBlockManager.FocusBlock]) -> (String, String) {
        guard !blocks.isEmpty else { return ("N/A", "N/A") }

        let calendar = Calendar.current

        // Group by day and calculate average energy
        var dayScores: [Int: (count: Int, totalEnergy: Double)] = [:]

        for block in blocks where block.reportedEnergyLevel != nil {
            let weekday = calendar.component(.weekday, from: block.startTime)
            let energy = Double(block.reportedEnergyLevel ?? 0)

            if let existing = dayScores[weekday] {
                dayScores[weekday] = (existing.count + 1, existing.totalEnergy + energy)
            } else {
                dayScores[weekday] = (1, energy)
            }
        }

        // Find best day
        let bestDayEntry = dayScores.max { a, b in
            (a.value.totalEnergy / Double(a.value.count)) < (b.value.totalEnergy / Double(b.value.count))
        }

        let dayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let bestDay = bestDayEntry.map { dayNames[$0.key - 1] } ?? "N/A"

        // Find best time (hour with highest average energy)
        var hourScores: [Int: (count: Int, totalEnergy: Double)] = [:]

        for block in blocks where block.reportedEnergyLevel != nil {
            let hour = calendar.component(.hour, from: block.startTime)
            let energy = Double(block.reportedEnergyLevel ?? 0)

            if let existing = hourScores[hour] {
                hourScores[hour] = (existing.count + 1, existing.totalEnergy + energy)
            } else {
                hourScores[hour] = (1, energy)
            }
        }

        let bestHourEntry = hourScores.max { a, b in
            (a.value.totalEnergy / Double(a.value.count)) < (b.value.totalEnergy / Double(b.value.count))
        }

        let bestTime = bestHourEntry.map { String(format: "%d:00", $0.key) } ?? "N/A"

        return (bestDay, bestTime)
    }

    private func predictPeakHours() -> String {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)

        // Peak hours: 2-6 hours after waking
        let peakStart = (wakeHour + 2) % 24
        let peakEnd = (wakeHour + 6) % 24

        return String(format: "%d:00 - %d:00", peakStart, peakEnd)
    }
}

// MARK: - Stat Row Component
struct StatRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let value: String
    var subtitle: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(value)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()
        }
    }
}

// MARK: - Preview
struct WeeklyProgressCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            WeeklyProgressCard(timeRange: .week)
                .environmentObject(FocusBlockManager())
        }
        .background(Color(.systemGroupedBackground))
    }
}
