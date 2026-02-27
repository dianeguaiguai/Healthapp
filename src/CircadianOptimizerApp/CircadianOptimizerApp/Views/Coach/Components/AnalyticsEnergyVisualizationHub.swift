import SwiftUI

struct AnalyticsEnergyVisualizationHub: View {
    let energyDisplayMode: Bool
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    @StateObject private var analyticsEngine = RealTimeAnalyticsEngine()
    @State private var selectedTimeframe: EnergyTimeframe = .daily

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 24, waterTheme: true) {
            VStack(spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "chart.bar.fill")
                        .foregroundColor(.green)
                        .font(.title2)

                    Text("Energy Profile")
                        .font(.headline)
                        .fontWeight(.semibold)

                    Spacer()
                }

                // Timeframe Picker
                Picker("Timeframe", selection: $selectedTimeframe) {
                    ForEach(EnergyTimeframe.allCases, id: \.self) { timeframe in
                        Text(timeframe.rawValue).tag(timeframe)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())

                // Description
                Text(selectedTimeframe.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                // Visualization Content
                if hasEnoughData {
                    Group {
                        switch selectedTimeframe {
                        case .daily:
                            DailyEnergyWaveformView(analyticsEngine: analyticsEngine)
                                .frame(height: 200)
                        case .weekly:
                            WeeklyEnergyView(analyticsEngine: analyticsEngine)
                                .frame(height: 200)
                        case .monthly:
                            MonthlyEnergyView(analyticsEngine: analyticsEngine)
                                .frame(height: 200)
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                    .animation(.easeInOut(duration: 0.3), value: selectedTimeframe)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.bar")
                            .font(.system(size: 30))
                            .foregroundColor(.green.opacity(0.6))

                        Text("Building Energy Patterns")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Complete \(minimumDataPoints - blocksWithEnergy.count) more focus blocks with energy feedback")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            }
            .padding(20)
        }
        .fluidGlassAppearance(delay: 0.1)
        .onAppear {
            setupAnalytics()
            performAnalysisIfReady()
            setupSleepDataListener()
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            performAnalysisIfReady()
        }
    }

    // MARK: - Helper Properties and Methods

    private let minimumDataPoints = 5

    private var blocksWithEnergy: [FocusBlock] {
        focusBlockManager.focusBlocks.filter { $0.reportedEnergyLevel != nil }
    }

    private var hasEnoughData: Bool {
        blocksWithEnergy.count >= minimumDataPoints
    }

    private func setupAnalytics() {
        analyticsEngine.setDependencies(
            focusBlockManager: focusBlockManager,
            energyDataManager: energyDataManager,
            healthKitManager: HealthKitManager.shared
        )
    }

    private func performAnalysisIfReady() {
        guard hasEnoughData else { return }
        analyticsEngine.performAnalysis()
    }

    private func setupSleepDataListener() {
        NotificationCenter.default.addObserver(
            forName: Notification.Name("SleepDataUpdated"),
            object: nil,
            queue: .main
        ) { _ in
            self.performAnalysisIfReady()
        }
    }
}


// MARK: - Real Energy Visualization Components

// MARK: - Energy Timeframe Enum

enum EnergyTimeframe: String, CaseIterable {
    case daily = "Daily"
    case weekly = "Weekly"
    case monthly = "Monthly"

    var description: String {
        switch self {
        case .daily:
            return "Your daily energy curve showing natural peaks and dips by hour."
        case .weekly:
            return "Weekly energy patterns showing which days you perform best."
        case .monthly:
            return "Monthly trends showing energy patterns and performance over time."
        }
    }
}

// MARK: - Daily Energy Waveform View

struct DailyEnergyWaveformView: View {
    @ObservedObject var analyticsEngine: RealTimeAnalyticsEngine
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Daily Energy Curve")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
                if let patterns = analyticsEngine.energyPatterns {
                    Text("Based on \(patterns.dataPoints) sessions")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.05))
                    .frame(height: 140)

                VStack {
                    // Energy waveform
                    GeometryReader { geometry in
                        Path { path in
                            let points = getEnergyPoints()
                            guard !points.isEmpty else { return }

                            let width = geometry.size.width
                            let height = geometry.size.height - 20 // Leave space for labels

                            // Start path
                            let firstPoint = points[0]
                            let x = CGFloat(firstPoint.hour) * (width / 23)
                            let y = height - (CGFloat(firstPoint.energy) * height / 5.0)
                            path.move(to: CGPoint(x: x, y: y))

                            // Draw smooth curve through all points
                            for i in 1..<points.count {
                                let point = points[i]
                                let x = CGFloat(point.hour) * (width / 23)
                                let y = height - (CGFloat(point.energy) * height / 5.0)

                                if i == 1 {
                                    path.addLine(to: CGPoint(x: x, y: y))
                                } else {
                                    // Use smooth curves for better visual appeal
                                    let previousPoint = points[i - 1]
                                    let prevX = CGFloat(previousPoint.hour) * (width / 23)
                                    let controlX = (prevX + x) / 2
                                    path.addQuadCurve(
                                        to: CGPoint(x: x, y: y),
                                        control: CGPoint(x: controlX, y: y)
                                    )
                                }
                            }
                        }
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [.blue, .green, .orange, .red]),
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
                        )

                        // Add data points
                        ForEach(getEnergyPoints(), id: \.hour) { point in
                            Circle()
                                .fill(getEnergyColor(for: point.energy))
                                .frame(width: 8, height: 8)
                                .position(
                                    x: CGFloat(point.hour) * (geometry.size.width / 23),
                                    y: (geometry.size.height - 20) - (CGFloat(point.energy) * (geometry.size.height - 20) / 5.0)
                                )
                        }
                    }
                    .frame(height: 100)

                    // Hour labels
                    HStack {
                        ForEach([6, 9, 12, 15, 18, 21], id: \.self) { hour in
                            Text("\(hour):00")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            if hour != 21 {
                                Spacer()
                            }
                        }
                    }
                }
                .padding()
            }

            // Energy level legend
            HStack {
                Image(systemName: "circle.fill")
                    .foregroundColor(.red)
                    .font(.caption2)
                Text("High")
                    .font(.caption2)

                Image(systemName: "circle.fill")
                    .foregroundColor(.orange)
                    .font(.caption2)
                Text("Medium")
                    .font(.caption2)

                Image(systemName: "circle.fill")
                    .foregroundColor(.blue)
                    .font(.caption2)
                Text("Low")
                    .font(.caption2)

                Spacer()
            }
        }
    }

    private struct EnergyPoint {
        let hour: Int
        let energy: Double
    }

    private func getEnergyPoints() -> [EnergyPoint] {
        guard let patterns = analyticsEngine.energyPatterns else { return [] }

        var points: [EnergyPoint] = []
        for hour in 6...22 { // Show waveform from 6 AM to 10 PM
            let energy = patterns.averageEnergyByHour[hour] ?? 3.0
            points.append(EnergyPoint(hour: hour, energy: energy))
        }

        return points
    }

    private func getEnergyColor(for energy: Double) -> Color {
        if energy >= 4.0 {
            return .red
        } else if energy >= 3.5 {
            return .orange
        } else if energy >= 3.0 {
            return .yellow
        } else {
            return .blue
        }
    }
}

// MARK: - Weekly Energy View

struct WeeklyEnergyView: View {
    @ObservedObject var analyticsEngine: RealTimeAnalyticsEngine
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Weekly Energy Pattern")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
                if let patterns = analyticsEngine.energyPatterns {
                    Text("\(patterns.dataPoints) sessions")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            // Weekly bar chart
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(0..<7, id: \.self) { dayIndex in
                    VStack(spacing: 4) {
                        // Energy bar
                        RoundedRectangle(cornerRadius: 4)
                            .fill(LinearGradient(
                                gradient: Gradient(colors: [getEnergyColor(for: getDayAverage(for: dayIndex)), getEnergyColor(for: getDayAverage(for: dayIndex)).opacity(0.6)]),
                                startPoint: .bottom,
                                endPoint: .top
                            ))
                            .frame(width: 24, height: CGFloat(getDayAverage(for: dayIndex) * 30 + 20))
                            .overlay(
                                Text(String(format: "%.1f", getDayAverage(for: dayIndex)))
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .shadow(radius: 1)
                            )

                        // Day label
                        Text(dayLabel(for: dayIndex))
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                    .id("weekly-\(dayIndex)")
                }
            }
            .frame(height: 140)

            // Weekly insights
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Best Day: \(bestDay)")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)

                    Text("Lowest Day: \(worstDay)")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.orange)
                }
                Spacer()
            }
        }
    }

    private func getDayAverage(for dayIndex: Int) -> Double {
        let calendar = Calendar.current
        let blocksForDay = focusBlockManager.focusBlocks.filter { block in
            let weekday = calendar.component(.weekday, from: block.startTime) // 1=Sunday, 7=Saturday
            let adjustedWeekday = weekday == 1 ? 7 : weekday - 1 // Convert to 1=Monday, 7=Sunday
            return adjustedWeekday == dayIndex + 1
        }

        guard !blocksForDay.isEmpty else { return 2.5 }

        let energySum = blocksForDay.compactMap { $0.reportedEnergyLevel }.reduce(0, +)
        return Double(energySum) / Double(blocksForDay.count)
    }

    private func dayLabel(for dayIndex: Int) -> String {
        let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        return days[dayIndex]
    }

    private func getEnergyColor(for energy: Double) -> Color {
        if energy >= 4.0 {
            return .green
        } else if energy >= 3.5 {
            return .yellow
        } else if energy >= 3.0 {
            return .orange
        } else {
            return .red
        }
    }

    private var bestDay: String {
        var maxEnergy = 0.0
        var bestDayIndex = 0

        for i in 0..<7 {
            let energy = getDayAverage(for: i)
            if energy > maxEnergy {
                maxEnergy = energy
                bestDayIndex = i
            }
        }

        return dayLabel(for: bestDayIndex)
    }

    private var worstDay: String {
        var minEnergy = 5.0
        var worstDayIndex = 0

        for i in 0..<7 {
            let energy = getDayAverage(for: i)
            if energy < minEnergy {
                minEnergy = energy
                worstDayIndex = i
            }
        }

        return dayLabel(for: worstDayIndex)
    }
}

// MARK: - Monthly Energy View

struct MonthlyEnergyView: View {
    @ObservedObject var analyticsEngine: RealTimeAnalyticsEngine
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Monthly Energy Trends")
                    .font(.caption)
                    .fontWeight(.medium)
                Spacer()
                Text("Last 30 days")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            // Monthly trend line
            GeometryReader { geometry in
                let weeklyData = getWeeklyAverages()

                ZStack {
                    // Background grid
                    Path { path in
                        let width = geometry.size.width
                        let height = geometry.size.height

                        // Horizontal grid lines
                        for i in 1..<5 {
                            let y = height * CGFloat(i) / 5
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: width, y: y))
                        }
                    }
                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)

                    // Trend line
                    if weeklyData.count >= 2 {
                        Path { path in
                            let width = geometry.size.width
                            let height = geometry.size.height

                            for (index, energy) in weeklyData.enumerated() {
                                let x = width * CGFloat(index) / CGFloat(weeklyData.count - 1)
                                let y = height - (height * CGFloat(energy - 1) / 4) // Map 1-5 to height

                                if index == 0 {
                                    path.move(to: CGPoint(x: x, y: y))
                                } else {
                                    path.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        }
                        .stroke(LinearGradient(
                            gradient: Gradient(colors: [.blue, .green, .yellow, .orange, .red]),
                            startPoint: .leading,
                            endPoint: .trailing
                        ), style: StrokeStyle(lineWidth: 3, lineCap: .round))

                        // Data points
                        ForEach(0..<weeklyData.count, id: \.self) { index in
                            let energy = weeklyData[index]
                            let x = geometry.size.width * CGFloat(index) / CGFloat(weeklyData.count - 1)
                            let y = geometry.size.height - (geometry.size.height * CGFloat(energy - 1) / 4)

                            Circle()
                                .fill(getEnergyColor(for: energy))
                                .frame(width: 8, height: 8)
                                .position(x: x, y: y)
                        }
                    }
                }
            }
            .frame(height: 120)

            // Monthly insights
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trend: \(monthlyTrend)")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(monthlyTrend.contains("↗") ? .green : monthlyTrend.contains("↘") ? .red : .secondary)

                    Text("Average: \(String(format: "%.1f", monthlyAverage))/5")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
    }

    private func getWeeklyAverages() -> [Double] {
        let calendar = Calendar.current
        let now = Date()
        var weeklyData: [Double] = []

        // Get last 4 weeks
        for weekOffset in -3...0 {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: now) else { continue }
            guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else { continue }

            let weekBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= weekStart && block.startTime <= weekEnd
            }

            guard !weekBlocks.isEmpty else {
                weeklyData.append(3.0) // Default middle value
                continue
            }

            let energySum = weekBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +)
            let average = Double(energySum) / Double(weekBlocks.count)
            weeklyData.append(average)
        }

        return weeklyData
    }

    private func getEnergyColor(for energy: Double) -> Color {
        if energy >= 4.0 {
            return .green
        } else if energy >= 3.5 {
            return .yellow
        } else if energy >= 3.0 {
            return .orange
        } else {
            return .red
        }
    }

    private var monthlyTrend: String {
        let weeklyData = getWeeklyAverages()
        guard weeklyData.count >= 2 else { return "Insufficient data" }

        let firstWeek = weeklyData.first!
        let lastWeek = weeklyData.last!
        let change = lastWeek - firstWeek

        if change > 0.3 {
            return "Improving ↗"
        } else if change < -0.3 {
            return "Declining ↘"
        } else {
            return "Stable →"
        }
    }

    private var monthlyAverage: Double {
        let weeklyData = getWeeklyAverages()
        guard !weeklyData.isEmpty else { return 3.0 }
        return weeklyData.reduce(0, +) / Double(weeklyData.count)
    }
}

