import SwiftUI

// MARK: - Weekly Progress Card
/// Displays weekly summary with trends and insights
/// Shown in Coach tab, also used for Sunday evening notification
struct WeeklyProgressCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared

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
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Week in Review")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text(getWeekDateRange())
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

    private func getWeekDateRange() -> String {
        let calendar = Calendar.current
        let now = Date()

        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)),
              let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else {
            return "This Week"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"

        return "\(formatter.string(from: weekStart)) - \(formatter.string(from: weekEnd))"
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

        // Get this week's date range
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)),
              let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) else {
            return
        }

        // Get this week's blocks
        let thisWeekBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart &&
            block.startTime < weekEnd &&
            block.status == .completed
        }

        // Get last week's blocks for comparison
        guard let lastWeekStart = calendar.date(byAdding: .day, value: -7, to: weekStart) else { return }

        let lastWeekBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= lastWeekStart &&
            block.startTime < weekStart &&
            block.status == .completed
        }

        // Calculate streak status
        let streakStatus = streakManager.currentStreak > 0 ?
            "\(streakManager.currentStreak) days maintained" :
            "Start a new streak!"

        // Count blocks
        let blocksCompleted = thisWeekBlocks.count
        let goalBlocks = 20 // Weekly goal

        // Calculate energy optimization trend
        let thisWeekEnergy = calculateAverageEnergy(blocks: thisWeekBlocks)
        let lastWeekEnergy = calculateAverageEnergy(blocks: lastWeekBlocks)

        let energyOptimization = thisWeekEnergy
        let trendPercentage = lastWeekEnergy > 0 ? ((thisWeekEnergy - lastWeekEnergy) / lastWeekEnergy) * 100 : 0
        let energyTrend = abs(trendPercentage) < 5 ? "stable" : trendPercentage > 0 ? "up" : "down"

        // Find best day and time
        let (bestDay, bestTime) = findBestPerformance(blocks: thisWeekBlocks)

        // Predict next week's peak hours
        let nextWeekPeakHours = predictPeakHours()

        weeklyData = WeeklyData(
            streakStatus: streakStatus,
            blocksCompleted: blocksCompleted,
            goalBlocks: goalBlocks,
            energyOptimization: energyOptimization,
            energyTrend: energyTrend,
            trendPercentage: trendPercentage,
            bestDay: bestDay,
            bestTime: bestTime,
            nextWeekPeakHours: nextWeekPeakHours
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
            WeeklyProgressCard()
                .environmentObject(FocusBlockManager())
        }
        .background(Color(.systemGroupedBackground))
    }
}
