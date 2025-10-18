import SwiftUI

// MARK: - Week Summary Card
/// Quick weekly stats overview for Insights tab
/// All data calculated from real user data - NO hardcoded numbers
struct WeekSummaryCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    
    @State private var selectedPeriod: WeekPeriod = .thisWeek
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header with segmented control
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "chart.bar.fill")
                            .foregroundColor(.blue)
                            .font(.title2)
                        
                        Text("Weekly Overview")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                    }
                    
                    // Week selector + date range
                    VStack(spacing: 8) {
                        Picker("Week", selection: $selectedPeriod) {
                            ForEach(WeekPeriod.allCases, id: \.self) { period in
                                Text(period.rawValue).tag(period)
                            }
                        }
                        .pickerStyle(.segmented)
                        
                        Text(WeekPeriodHelper.getWeekLabel(for: selectedPeriod))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Weekly stats (all metrics with consistent spacing)
                VStack(alignment: .leading, spacing: 12) {
                    // Streak
                    if streakManager.currentStreak > 0 {
                        HStack(spacing: 8) {
                            Image(systemName: "flame.fill")
                                .foregroundColor(.orange)
                                .font(.title3)
                            
                            Text("\(streakManager.currentStreak)-day streak")
                                .font(.body)
                                .fontWeight(.medium)
                        }
                    }
                    
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.emeraldGreen)
                        Text("\(getWeeklyCompletedBlocks()) blocks completed")
                            .font(.subheadline)

                        // Trend indicator (This Week only)
                        if selectedPeriod == .thisWeek {
                            let comparison = getWeekComparison()
                            if comparison.hasData {
                                getTrendIndicator(for: comparison.blocksDiff, type: .blocks)
                            }
                        }
                    }

                    HStack {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .foregroundColor(.blue)
                        Text("\(getWeeklyCompletionRate())% completion rate")
                            .font(.subheadline)

                        // Trend indicator (This Week only)
                        if selectedPeriod == .thisWeek {
                            let comparison = getWeekComparison()
                            if comparison.hasData {
                                getTrendIndicator(for: comparison.completionRateDiff, type: .percentage)
                            }
                        }
                    }
                }
                
                // Comparison metrics (only show for This Week)
                if selectedPeriod == .thisWeek {
                    let comparison = getWeekComparison()
                    
                    if comparison.hasData {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("vs Last Week")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            HStack(spacing: 16) {
                                ComparisonMetric(
                                    value: comparison.blocksDiff,
                                    label: "blocks",
                                    isPositive: comparison.blocksDiff >= 0
                                )
                                
                                ComparisonMetric(
                                    value: comparison.completionRateDiff,
                                    label: "completion",
                                    isPositive: comparison.completionRateDiff >= 0
                                )
                            }
                        }
                        .padding(.top, 8)
                    }
                }
                
                Divider()
                
                // Mini momentum chart
                VStack(alignment: .leading, spacing: 8) {
                    Text("Daily Progress")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    MiniWeekChart(
                        completionsByDay: getCompletionsByDay(),
                        selectedPeriod: selectedPeriod
                    )
                }
                
                // Best day
                if let bestDay = getBestDay() {
                    HStack {
                        Image(systemName: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.caption)
                        Text("Best day: \(bestDay.day) (\(bestDay.count) blocks)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Most productive activity
                if let topActivity = getMostProductiveActivity() {
                    HStack {
                        Image(systemName: "trophy.fill")
                            .foregroundColor(.emeraldGreen)
                            .font(.caption)
                        Text("Most productive: \(topActivity.name) (\(topActivity.count) blocks)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Divider()
                
                // Activity Performance (integrated)
                ActivityPerformanceChart(
                    focusBlockManager: focusBlockManager,
                    selectedPeriod: selectedPeriod
                )
            }
            .padding(20)
        }
    }
    
    // MARK: - Data Calculation Methods (Real Data Only)
    
    private func getWeeklyCompletedBlocks() -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return 0 }
        
        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end && !block.wasStoppedEarly
        }.count
    }
    
    private func getWeeklyCompletionRate() -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return 0 }
        
        let weekBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end
        }
        
        guard !weekBlocks.isEmpty else { return 0 }
        
        let completed = weekBlocks.filter { !$0.wasStoppedEarly }.count
        return Int(Double(completed) / Double(weekBlocks.count) * 100)
    }
    
    private func getCompletionsByDay() -> [Int] {
        let days = WeekPeriodHelper.getDaysInWeek(for: selectedPeriod)
        let calendar = Calendar.current
        
        return days.map { day in
            let dayStart = calendar.startOfDay(for: day)
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= dayStart && block.startTime < dayEnd && !block.wasStoppedEarly
            }.count
        }
    }
    
    private func getBestDay() -> (day: String, count: Int)? {
        // Use the same data source as the chart for consistency
        let completions = getCompletionsByDay()
        let dayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

        guard let maxCount = completions.max(), maxCount > 0 else {
            return nil
        }

        // Find first day with max count
        guard let maxIndex = completions.firstIndex(of: maxCount) else {
            return nil
        }

        return (dayNames[maxIndex], maxCount)
    }
    
    // MARK: - Comparison Helper
    private struct WeekComparison {
        let blocksDiff: Int
        let completionRateDiff: Int
        let hasData: Bool
    }

    private func getWeekComparison() -> WeekComparison {
        let thisWeekBlocks = getWeeklyCompletedBlocks(for: .thisWeek)
        let lastWeekBlocks = getWeeklyCompletedBlocks(for: .lastWeek)
        
        let thisWeekRate = getWeeklyCompletionRate(for: .thisWeek)
        let lastWeekRate = getWeeklyCompletionRate(for: .lastWeek)
        
        let hasData = lastWeekBlocks > 0
        
        return WeekComparison(
            blocksDiff: thisWeekBlocks - lastWeekBlocks,
            completionRateDiff: thisWeekRate - lastWeekRate,
            hasData: hasData
        )
    }

    // Helper for specific period
    private func getWeeklyCompletedBlocks(for period: WeekPeriod) -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: period) else { return 0 }
        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end && !block.wasStoppedEarly
        }.count
    }

    private func getWeeklyCompletionRate(for period: WeekPeriod) -> Int {
        guard let range = WeekPeriodHelper.getWeekRange(for: period) else { return 0 }

        let weekBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end
        }

        guard !weekBlocks.isEmpty else { return 0 }

        let completed = weekBlocks.filter { !$0.wasStoppedEarly }.count
        return Int(Double(completed) / Double(weekBlocks.count) * 100)
    }

    private func getMostProductiveActivity() -> (name: String, count: Int)? {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return nil }

        let weekBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end && !block.wasStoppedEarly
        }

        guard !weekBlocks.isEmpty else { return nil }

        // Count blocks by activity type
        var activityCounts: [String: Int] = [:]
        for block in weekBlocks {
            activityCounts[block.type.rawValue, default: 0] += 1
        }

        // Find activity with most blocks
        guard let topActivity = activityCounts.max(by: { $0.value < $1.value }) else { return nil }

        return (topActivity.key, topActivity.value)
    }

    // MARK: - Trend Indicator Helper
    enum TrendType {
        case blocks
        case percentage
    }

    @ViewBuilder
    private func getTrendIndicator(for value: Int, type: TrendType) -> some View {
        if value > 0 {
            HStack(spacing: 2) {
                Image(systemName: "arrow.up")
                    .font(.caption2)
                    .foregroundColor(.green)
                Text("improving!")
                    .font(.caption2)
                    .foregroundColor(.green)
            }
        } else if value < 0 {
            HStack(spacing: 2) {
                Image(systemName: "arrow.down")
                    .font(.caption2)
                    .foregroundColor(.red)
                Text("declining")
                    .font(.caption2)
                    .foregroundColor(.red)
            }
        } else {
            HStack(spacing: 2) {
                Image(systemName: "arrow.forward")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Text("steady")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Mini Week Chart
struct MiniWeekChart: View {
    let completionsByDay: [Int]
    let selectedPeriod: WeekPeriod

    private let dayLabels = ["S", "M", "T", "W", "T", "F", "S"] // Sunday first
    
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(0..<7, id: \.self) { index in
                VStack(spacing: 4) {
                    // Block count number (above bar)
                    if completionsByDay[index] > 0 {
                        Text("\(completionsByDay[index])")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                    
                    // Bar
                    RoundedRectangle(cornerRadius: 3)
                        .fill(getBarColor(for: completionsByDay[index]))
                        .frame(width: 28, height: getBarHeight(for: completionsByDay[index]))
                    
                    // Day label with "Today" indicator (only for This Week)
                    VStack(spacing: 1) {
                        Text(dayLabels[index])
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        // Show "Today" ONLY if viewing This Week AND it's actually today
                        if selectedPeriod == .thisWeek && isToday(index) {
                            Text("Today")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.blue)
                        }
                    }
                }
            }
        }
        .frame(height: 90) // Increased height to accommodate numbers
    }
    
    private func getBarHeight(for count: Int) -> CGFloat {
        let maxCount = completionsByDay.max() ?? 1
        let minHeight: CGFloat = 8
        let maxHeight: CGFloat = 60
        
        guard maxCount > 0 else { return minHeight }
        
        let ratio = CGFloat(count) / CGFloat(maxCount)
        return max(minHeight, ratio * maxHeight)
    }
    
    private func getBarColor(for count: Int) -> Color {
        switch count {
        case 0: return Color.secondary.opacity(0.2)
        case 1: return Color.skyBlue.opacity(0.6)
        case 2: return Color.skyBlue
        case 3...: return Color.emeraldGreen
        default: return Color.secondary.opacity(0.2)
        }
    }
    
    private func isToday(_ index: Int) -> Bool {
        let calendar = Calendar.current
        let today = Date()
        let todayWeekday = calendar.component(.weekday, from: today)
        
        // Convert to Sunday = 0 format (Sunday = 1 in Calendar, so we adjust)
        let todayIndex = (todayWeekday + 6) % 7
        
        return index == todayIndex
    }
}


// MARK: - Comparison Metric Component
struct ComparisonMetric: View {
    let value: Int
    let label: String
    let isPositive: Bool
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: value == 0 ? "minus" : (isPositive ? "arrow.up" : "arrow.down"))
                .font(.caption2)
                .foregroundColor(value == 0 ? .secondary : (isPositive ? .green : .red))
            
            Text(value == 0 ? "No change" : "\(abs(value))")
                .font(.caption)
                .fontWeight(.medium)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Preview
struct WeekSummaryCard_Previews: PreviewProvider {
    static var previews: some View {
        WeekSummaryCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}

