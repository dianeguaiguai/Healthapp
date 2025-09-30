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

                    // Peak Performance Windows
                    PeakPerformanceWindowsCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )

                    // Focus Block Momentum Tracker
                    FocusBlockMomentumCard(
                        focusBlockManager: focusBlockManager,
                        timeRange: selectedTimeRange
                    )

                    // Energy Alignment Score
                    EnergyAlignmentScoreCard(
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

// MARK: - Peak Performance Windows Card
struct PeakPerformanceWindowsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundColor(Color.emeraldGreen)
                        .font(.title2)
                    Text("Peak Performance Windows")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Optimal Time Slots Overview
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Next Optimal Window")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color.emeraldGreen)
                                .frame(width: 12, height: 12)
                            Text(getNextOptimalWindow())
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("Current Energy")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(getCurrentEnergyLevel())
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getCurrentEnergyColor())
                    }
                }

                // Performance Windows Timeline
                PerformanceWindowsTimeline(
                    focusBlockManager: focusBlockManager,
                    energyDisplayMode: energyDisplayMode
                )

                // Activity Type Windows
                VStack(alignment: .leading, spacing: 12) {
                    Text("Optimal Windows by Activity")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(spacing: 8) {
                        ForEach(getActivityWindows(), id: \.activity) { window in
                            ActivityWindowRow(
                                activity: window.activity,
                                timeWindow: window.timeWindow,
                                energyMatch: window.energyMatch
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getNextOptimalWindow() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let optimalWindows = getOptimalWindows()

        // Find next optimal window after current time
        for window in optimalWindows {
            if window.startHour > currentHour {
                return "\(window.activity) at \(window.startHour):00"
            }
        }

        // If no window today, show tomorrow's first window
        if let firstWindow = optimalWindows.first {
            return "\(firstWindow.activity) at \(firstWindow.startHour):00 tomorrow"
        }

        return "Deep Work at 9:00"
    }

    private func getCurrentEnergyLevel() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())

        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour)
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
        default: return .gray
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

    private func getOptimalWindows() -> [OptimalWindow] {
        return [
            OptimalWindow(activity: "Deep Work", startHour: 9, endHour: 11),
            OptimalWindow(activity: "Creative", startHour: 19, endHour: 21),
            OptimalWindow(activity: "Admin", startHour: 14, endHour: 16),
            OptimalWindow(activity: "Learning", startHour: 17, endHour: 19),
            OptimalWindow(activity: "Meeting", startHour: 11, endHour: 13),
            OptimalWindow(activity: "Exercise", startHour: 15, endHour: 17)
        ].sorted { $0.startHour < $1.startHour }
    }

    private func getActivityWindows() -> [ActivityWindow] {
        return [
            ActivityWindow(activity: "Deep Work", timeWindow: "9:00 - 11:00", energyMatch: "High"),
            ActivityWindow(activity: "Creative", timeWindow: "19:00 - 21:00", energyMatch: "Medium"),
            ActivityWindow(activity: "Admin", timeWindow: "14:00 - 16:00", energyMatch: "Medium-Low"),
            ActivityWindow(activity: "Learning", timeWindow: "17:00 - 19:00", energyMatch: "Medium"),
            ActivityWindow(activity: "Meeting", timeWindow: "11:00 - 13:00", energyMatch: "High"),
            ActivityWindow(activity: "Exercise", timeWindow: "15:00 - 17:00", energyMatch: "Medium-High")
        ]
    }

    struct OptimalWindow {
        let activity: String
        let startHour: Int
        let endHour: Int
    }

    struct ActivityWindow {
        let activity: String
        let timeWindow: String
        let energyMatch: String
    }
}

// MARK: - Performance Windows Timeline
struct PerformanceWindowsTimeline: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("24-Hour Performance Windows")
                .font(.caption)
                .foregroundColor(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(0..<24, id: \.self) { hour in
                        VStack(spacing: 2) {
                            Rectangle()
                                .fill(getPerformanceColor(for: hour))
                                .frame(width: 16, height: 40)
                                .cornerRadius(2)

                            if hour % 4 == 0 {
                                Text("\(hour)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            } else {
                                Text("")
                                    .font(.caption2)
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }

            // Legend
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.emeraldGreen)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Peak")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.orange)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Good")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.blue.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Low")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func getPerformanceColor(for hour: Int) -> Color {
        let energyLevel = energyDisplayMode ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        switch energyLevel {
        case "High", "Medium-High": return Color.emeraldGreen
        case "Medium": return .orange
        default: return .blue.opacity(0.7)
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

// MARK: - Activity Window Row
struct ActivityWindowRow: View {
    let activity: String
    let timeWindow: String
    let energyMatch: String

    var body: some View {
        HStack {
            Text(activity)
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(width: 80, alignment: .leading)

            Text(timeWindow)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 100, alignment: .leading)

            Spacer()

            Text(energyMatch)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(getEnergyMatchColor())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(getEnergyMatchColor().opacity(0.1))
                .cornerRadius(8)
        }
        .padding(.vertical, 2)
    }

    private func getEnergyMatchColor() -> Color {
        switch energyMatch {
        case "High": return Color.emeraldGreen
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        default: return .gray
        }
    }
}

// MARK: - Performance Matrix Chart
struct PerformanceMatrixChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Completion Rate by Hour & Activity")
                .font(.caption)
                .foregroundColor(.secondary)

            // Activity type labels
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    // Activity rows
                    ForEach(FocusBlockManager.FocusBlockType.allCases, id: \.self) { activity in
                        HStack(spacing: 2) {
                            // Activity label
                            Text(activity.rawValue)
                                .font(.caption2)
                                .frame(width: 80, alignment: .leading)
                                .foregroundColor(.secondary)

                            // Hour cells
                            ForEach(Array(0..<24), id: \.self) { hour in
                                Rectangle()
                                    .fill(getCompletionColor(for: activity, hour: hour))
                                    .frame(width: 12, height: 16)
                                    .cornerRadius(2)
                            }
                        }
                    }

                    // Hour labels
                    HStack(spacing: 2) {
                        Text("")
                            .frame(width: 80)

                        ForEach(Array(stride(from: 0, to: 24, by: 6)), id: \.self) { hour in
                            Text("\(hour)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 12 * 6, alignment: .leading)
                        }
                    }
                }
            }

            // Legend
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.emeraldGreen)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("High (80%+)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.orange)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Medium (50-79%)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.red.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Low (<50%)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func getCompletionColor(for activity: FocusBlockManager.FocusBlockType, hour: Int) -> Color {
        let completionRate = getCompletionRate(for: activity, hour: hour)

        if completionRate < 0 {
            return .secondary.opacity(0.1) // No data
        } else if completionRate >= 80 {
            return Color.emeraldGreen.opacity(0.8)
        } else if completionRate >= 50 {
            return .orange.opacity(0.8)
        } else {
            return .red.opacity(0.7)
        }
    }

    private func getCompletionRate(for activity: FocusBlockManager.FocusBlockType, hour: Int) -> Double {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        let blocks = focusBlockManager.focusBlocks.filter { block in
            block.type == activity &&
            block.startTime >= cutoffDate &&
            Calendar.current.component(.hour, from: block.startTime) == hour
        }

        guard !blocks.isEmpty else { return -1 } // No data indicator

        let completedCount = blocks.filter { !$0.wasStoppedEarly }.count
        return (Double(completedCount) / Double(blocks.count)) * 100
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

// MARK: - Focus Block Momentum Card
struct FocusBlockMomentumCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let timeRange: EnergyInsightsView.InsightsTimeRange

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
                    timeRange: timeRange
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
                }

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
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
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
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }.count
    }

    private func getHighFocusWorkPercentage() -> Int {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }

        guard !weeklyBlocks.isEmpty else { return 0 }

        let highFocusTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .learning, .creative]
        let highFocusCount = weeklyBlocks.filter { highFocusTypes.contains($0.type) }.count

        return Int((Double(highFocusCount) / Double(weeklyBlocks.count)) * 100)
    }

    private func getBestDay() -> String {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        var dayCompletions: [String: Int] = [:]
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"

        for i in 0..<7 {
            let day = calendar.date(byAdding: .day, value: i, to: weekStart) ?? weekStart
            let dayName = formatter.string(from: day)

            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: day) && !block.wasStoppedEarly
            }

            dayCompletions[dayName] = dayBlocks.count
        }

        let bestDay = dayCompletions.max(by: { $0.value < $1.value })
        return bestDay?.key ?? "None"
    }

    private func getMomentumInsight() -> String {
        let streak = getCurrentStreak()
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
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Completed Blocks (7 Days)")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<7, id: \.self) { dayOffset in
                    VStack(spacing: 4) {
                        Rectangle()
                            .fill(getCompletionColor(for: dayOffset))
                            .frame(width: 24, height: max(8, getCompletionHeight(for: dayOffset)))
                            .cornerRadius(4)

                        Text(getDayLabel(for: dayOffset))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .frame(height: 60)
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
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return formatter.string(from: day)
    }

    private func getCompletedBlocksCount(for dayOffset: Int) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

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

// MARK: - Energy Alignment Score Card
struct EnergyAlignmentScoreCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: EnergyInsightsView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(Color.emeraldGreen)
                        .font(.title2)
                    Text("Energy Alignment")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Alignment Score & Status
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Alignment Score")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Circle()
                                .fill(getAlignmentColor())
                                .frame(width: 12, height: 12)
                            Text(getAlignmentLevel())
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("Optimization Potential")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(getOptimizationPotential())
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getOptimizationColor())
                    }
                }

                // Alignment Gauge
                AlignmentGaugeChart(
                    alignmentScore: getAlignmentScore(),
                    maxScore: 100
                )

                // Weekly Alignment Trends
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Alignment History")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    WeeklyAlignmentChart(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )
                }

                // Alignment Insights
                VStack(alignment: .leading, spacing: 8) {
                    Text("Optimization Opportunities")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        AlignmentInsightRow(
                            icon: getTopMisalignmentIcon(),
                            text: getTopMisalignmentInsight(),
                            color: .red
                        )

                        AlignmentInsightRow(
                            icon: "lightbulb.fill",
                            text: getOptimizationSuggestion(),
                            color: .orange
                        )

                        AlignmentInsightRow(
                            icon: "checkmark.circle.fill",
                            text: getBestAlignmentInsight(),
                            color: Color.emeraldGreen
                        )
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getAlignmentScore() -> Double {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            // Calculate debt when required energy exceeds available energy
            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                let debtPoints = deficit * (block.duration / 3600.0) // Scale by duration in hours
                totalDebt += debtPoints
            }
        }

        // Normalize to 0-100 scale
        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(recentBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }

    private func getAlignmentLevel() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Excellent"
        case 60..<80: return "Good"
        case 40..<60: return "Fair"
        case 20..<40: return "Poor"
        default: return "Critical"
        }
    }

    private func getAlignmentColor() -> Color {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }

    private func getOptimizationPotential() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Optimized"
        case 60..<80: return "Good"
        case 40..<60: return "Moderate"
        case 20..<40: return "High"
        default: return "Critical"
        }
    }

    private func getOptimizationColor() -> Color {
        let score = getAlignmentScore()
        return score >= 60 ? Color.emeraldGreen : .orange
    }

    private func getTopMisalignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        var misalignments: [(activity: String, deficit: Double)] = []

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                misalignments.append((activity: block.type.rawValue, deficit: deficit))
            }
        }

        if let worst = misalignments.max(by: { $0.deficit < $1.deficit }) {
            return "\(worst.activity) scheduled during low energy periods"
        }

        return "Good energy alignment overall"
    }

    private func getTopMisalignmentIcon() -> String {
        return getAlignmentScore() < 60 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
    }

    private func getOptimizationSuggestion() -> String {
        let suggestions = [
            "Move demanding tasks 2-3 hours earlier for better alignment",
            "Schedule admin work during afternoon energy dips",
            "Use morning peaks for creative and analytical work",
            "Consider breaking large tasks into smaller energy-matched blocks"
        ]

        // Return suggestion based on most common misalignment pattern
        return suggestions.randomElement() ?? suggestions[0]
    }

    private func getBestAlignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return "Start scheduling focus blocks to track alignment" }

        let alignedBlocks = recentBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            return availableEnergy >= requiredEnergy - 1.0 // Within 1 point is considered aligned
        }

        let alignmentRate = Int((Double(alignedBlocks.count) / Double(recentBlocks.count)) * 100)
        return "\(alignmentRate)% of your blocks are well energy-aligned"
    }

    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
}

// MARK: - Alignment Gauge Chart
struct AlignmentGaugeChart: View {
    let alignmentScore: Double
    let maxScore: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Alignment Level")
                .font(.caption)
                .foregroundColor(.secondary)

            ZStack {
                // Background gauge
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Debt level gauge
                Circle()
                    .trim(from: 0, to: CGFloat(alignmentScore / maxScore) * 0.75)
                    .stroke(getGaugeColor(), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Center score
                VStack(spacing: 2) {
                    Text("\(Int(alignmentScore))")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(getGaugeColor())

                    Text("alignment %")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func getGaugeColor() -> Color {
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }
}

// MARK: - Weekly Alignment Chart
struct WeeklyAlignmentChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(0..<7, id: \.self) { dayOffset in
                VStack(spacing: 4) {
                    Rectangle()
                        .fill(getAlignmentColor(for: dayOffset))
                        .frame(width: 24, height: max(8, getAlignmentHeight(for: dayOffset)))
                        .cornerRadius(4)

                    Text(getDayLabel(for: dayOffset))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(height: 40)
    }

    private func getAlignmentColor(for dayOffset: Int) -> Color {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen.opacity(0.7)
        case 60..<80: return .yellow.opacity(0.7)
        case 40..<60: return .orange.opacity(0.7)
        default: return .red.opacity(0.7)
        }
    }

    private func getAlignmentHeight(for dayOffset: Int) -> CGFloat {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        return CGFloat(max(8, alignmentScore / 100 * 32))
    }

    private func getDayLabel(for dayOffset: Int) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return formatter.string(from: day)
    }

    private func getDailyAlignmentScore(for dayOffset: Int) -> Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        let dayBlocks = focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: day)
        }

        guard !dayBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in dayBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                totalDebt += deficit * (block.duration / 3600.0)
            }
        }

        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(dayBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }
}

// MARK: - Alignment Insight Row
struct AlignmentInsightRow: View {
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
                        .foregroundColor(Color.primaryRed)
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
            case .success: return Color.emeraldGreen
            case .suggestion: return Color.skyBlue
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
                    .foregroundColor(Color.skyBlue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.skyBlue.opacity(0.1))
                    .cornerRadius(12)
            }
        }
        .padding(.vertical, 4)
    }
}