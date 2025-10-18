import SwiftUI

// MARK: - Focus Block Momentum Card
struct FocusBlockMomentumCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let selectedPeriod: WeekPeriod

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "bolt.circle.fill")
                        .foregroundColor(.orange)
                        .font(.title2)
                    Text("Focus Momentum")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Streak & Weekly Completion
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Current Streak")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Image(systemName: getCurrentStreakIcon())
                                .foregroundColor(getCurrentStreakColor())
                                .font(.subheadline)
                            Text("\(getCurrentStreak()) days")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("This Week")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("\(getWeeklyCompletionRate())%")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getWeeklyCompletionColor())
                    }
                }

                // Weekly Momentum Chart
                MomentumChart(
                    focusBlockManager: focusBlockManager,
                    selectedPeriod: selectedPeriod
                )

                // Momentum Metrics
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Performance")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack {
                        MomentumMetric(
                            title: "Total Blocks",
                            value: "\(getWeeklyBlocks())",
                            color: Color.skyBlue
                        )

                        MomentumMetric(
                            title: "High-Focus Work",
                            value: "\(getHighFocusWorkPercentage())%",
                            color: Color.emeraldGreen
                        )

                        MomentumMetric(
                            title: "Best Day",
                            value: getBestDay(),
                            color: .orange
                        )
                    }

                    // Metrics explanations
                    VStack(alignment: .leading, spacing: 4) {
                        Text("High-Focus Work: Deep Work, Creative Work, and Learning activities")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text("Best Day: Day with most completed focus blocks this week")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 8)
                }

                // Activity Performance Breakdown
                ActivityPerformanceChart(
                    focusBlockManager: focusBlockManager,
                    selectedPeriod: selectedPeriod
                )

                // Research-Based Insight
                Text(getMomentumInsight())
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getCurrentStreak() -> Int {
        let calendar = Calendar.current
        let now = Date()
        var streak = 0
        var currentDate = calendar.startOfDay(for: now)

        while true {
            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: currentDate) && !block.wasStoppedEarly
            }

            if dayBlocks.isEmpty {
                break
            }

            streak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate

            // Limit to reasonable streak calculation
            if streak > 30 { break }
        }

        return streak
    }

    private func getCurrentStreakIcon() -> String {
        let streak = getCurrentStreak()
        switch streak {
        case 0: return "flame"
        case 1...2: return "flame.fill"
        case 3...6: return "bolt.fill"
        case 7...13: return "star.fill"
        default: return "crown.fill"
        }
    }

    private func getCurrentStreakColor() -> Color {
        let streak = getCurrentStreak()
        switch streak {
        case 0: return .secondary
        case 1...2: return .orange
        case 3...6: return Color.emeraldGreen
        case 7...13: return .purple
        default: return .yellow
        }
    }

    private func getWeeklyCompletionRate() -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return 0 }

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end
        }

        guard !weeklyBlocks.isEmpty else { return 0 }

        let completedCount = weeklyBlocks.filter { !$0.wasStoppedEarly }.count
        return Int((Double(completedCount) / Double(weeklyBlocks.count)) * 100)
    }

    private func getWeeklyCompletionColor() -> Color {
        let rate = getWeeklyCompletionRate()
        switch rate {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }

    private func getWeeklyBlocks() -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return 0 }

        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end
        }.count
    }

    private func getHighFocusWorkPercentage() -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return 0 }

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end
        }

        guard !weeklyBlocks.isEmpty else { return 0 }

        let highFocusTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .learning, .creative]
        let highFocusCount = weeklyBlocks.filter { highFocusTypes.contains($0.type) }.count

        return Int((Double(highFocusCount) / Double(weeklyBlocks.count)) * 100)
    }

    private func getBestDay() -> String {
        let days = WeekPeriodHelper.getDaysInWeek(for: selectedPeriod)
        let calendar = Calendar.current

        var dayCompletions: [String: Int] = [:]

        for day in days {
            let dayName = DateFormatterCache.dayOfWeekShort.string(from: day)

            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: day) && !block.wasStoppedEarly
            }

            dayCompletions[dayName] = dayBlocks.count
        }

        let bestDay = dayCompletions.max(by: { $0.value < $1.value })
        return bestDay?.key ?? "None"
    }

    private func getMomentumInsight() -> String {
        let weeklyRate = getWeeklyCompletionRate()
        let weeklyBlocks = getWeeklyBlocks()

        if weeklyBlocks >= 3 && weeklyRate >= 80 {
            return "🚀 Excellent momentum! You're maintaining 3+ weekly focus blocks with high completion - research shows this sustains meaningful progress."
        } else if weeklyBlocks >= 3 {
            return "📈 Good volume! Focus on completion quality to maximize the impact of your \(weeklyBlocks) weekly blocks."
        } else if weeklyBlocks > 0 {
            return "🎯 Build momentum: Research shows 3+ focus blocks per week is the minimum threshold for meaningful project progress."
        } else {
            return "⚡ Start your momentum: Schedule your first focus block to begin building productive habits."
        }
    }
}

// MARK: - Momentum Chart
struct MomentumChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let selectedPeriod: WeekPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Completed Blocks (7 Days)")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<7, id: \.self) { index in
                    let dayOffset = 6 - index // Reverse order: 6, 5, 4, 3, 2, 1, 0
                    VStack(spacing: 4) {
                        ZStack {
                            Rectangle()
                                .fill(getCompletionColor(for: dayOffset))
                                .frame(width: 24, height: max(8, getCompletionHeight(for: dayOffset)))
                                .cornerRadius(4)
                                .overlay(
                                    // Highlight today with a border
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(dayOffset == 0 ? Color.primaryRed : Color.clear, lineWidth: 2)
                                )

                            // Show block count on bar if > 0
                            if getCompletedBlocksCount(for: dayOffset) > 0 {
                                Text("\(getCompletedBlocksCount(for: dayOffset))")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            }
                        }

                        Text(dayOffset == 0 ? "Today" : getDayLabel(for: dayOffset))
                            .font(.caption2)
                            .fontWeight(dayOffset == 0 ? .bold : .regular)
                            .foregroundColor(dayOffset == 0 ? .primaryRed : .secondary)
                    }
                }
            }
            .frame(height: 70)

            // Add legend to clarify bar height meaning
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.emeraldGreen)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("2+ blocks")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.orange.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("1 block")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("0 blocks")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func getCompletionColor(for dayOffset: Int) -> Color {
        let completedBlocks = getCompletedBlocksCount(for: dayOffset)
        switch completedBlocks {
        case 0: return .secondary.opacity(0.3)
        case 1: return .orange.opacity(0.7)
        case 2: return Color.emeraldGreen.opacity(0.7)
        default: return Color.emeraldGreen
        }
    }

    private func getCompletionHeight(for dayOffset: Int) -> CGFloat {
        let completedBlocks = getCompletedBlocksCount(for: dayOffset)
        return CGFloat(min(completedBlocks * 15 + 8, 52)) // Scale height based on completed blocks
    }

    private func getDayLabel(for dayOffset: Int) -> String {
        let days = WeekPeriodHelper.getDaysInWeek(for: selectedPeriod)
        guard dayOffset < days.count else { return "" }
        
        return DateFormatterCache.dayOfWeekLetter.string(from: days[dayOffset])
    }

    private func getCompletedBlocksCount(for dayOffset: Int) -> Int {
        let days = WeekPeriodHelper.getDaysInWeek(for: selectedPeriod)
        guard dayOffset < days.count else { return 0 }
        
        let day = days[dayOffset]
        let calendar = Calendar.current

        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: day) && !block.wasStoppedEarly
        }.count
    }
}

// MARK: - Momentum Metric
struct MomentumMetric: View {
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
