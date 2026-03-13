import Foundation
import SwiftUI

struct SleepView: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let onManualEntry: (() -> Void)?

    // Initialize with optional callback
    init(healthKitManager: HealthKitManager, onManualEntry: (() -> Void)? = nil) {
        self.healthKitManager = healthKitManager
        self.onManualEntry = onManualEntry
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sleep Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Track your recovery and optimize your rest")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Last Night's Sleep
                VStack(alignment: .leading, spacing: 16) {
                    Text("Last Night")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Total Sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    if healthKitManager.lastNightSleep > 0 {
                                        Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                            .font(.title2)
                                            .fontWeight(.bold)
                                    } else {
                                        Text("No data")
                                            .font(.title2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("Quality")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Text(healthKitManager.sleepQuality)
                                        .font(.headline)
                                        .foregroundColor(sleepQualityColor)
                                }
                            }

                            if let bedtime = healthKitManager.lastNightBedtime,
                               let wakeTime = healthKitManager.todayWakeTime {
                                Divider()

                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Label("Bedtime", systemImage: "moon.fill")
                                            .font(.caption)
                                            .foregroundColor(.indigo)
                                        Text(bedtime, style: .time)
                                            .font(.title3)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 4) {
                                        Label("Wake Time", systemImage: "sunrise.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                        Text(wakeTime, style: .time)
                                            .font(.title3)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Sleep Debt Section
                if healthKitManager.sleepDebt > 0 {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sleep Debt")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        CardView {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.title2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sleep Debt")
                                        .font(.headline)
                                        .foregroundColor(.orange)

                                    Text("You need \(formatSleepDuration(healthKitManager.sleepDebt)) more sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Data Source & Manual Entry Section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Sleep Data Management")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 12) {
                        // Data Source Indicator
                        CardView {
                            HStack(spacing: 12) {
                                Image(systemName: getDataSourceIcon())
                                    .foregroundColor(getDataSourceColor())
                                    .font(.title2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Data Source")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Text(getDataSourceDescription())
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }

                                Spacer()

                                if getDataSourceDescription().contains("Manual") {
                                    Text("Manual")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.blue)
                                        .cornerRadius(8)
                                }
                            }
                        }
                        .padding(.horizontal, 24)

                        // Manual Entry Button
                        if let onManualEntry = onManualEntry {
                            Button(action: onManualEntry) {
                                HStack {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title2)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hasAnySleepData() ? "Override with Manual Entry" : "Enter Sleep Manually")
                                            .font(.headline)
                                            .fontWeight(.medium)

                                        Text(hasAnySleepData() ? "Replace current data with manual entry" : "No sleep data found - enter manually")
                                            .font(.caption)
                                            .opacity(0.7)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .opacity(0.6)
                                }
                                .foregroundColor(.white)
                                .padding()
                                .background(
                                    LinearGradient(
                                        colors: [Color.blue, Color.blue.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(12)
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Weekly Sleep Analysis
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                    Text("Weekly Analysis")
                        .font(.headline)
                        
                        Spacer()
                        
                        Button("Sync Now") {
                            Task {
                                // ✅ DEBUG: Log manual entries before sync
                                let manualEntries = ManualSleepManager.shared.allSleepEntries
                                AppLogger.info("[SLEEP_SYNC] 🔄 ========== SYNC START ==========", category: .health)
                                AppLogger.info("[SLEEP_SYNC] Manual entries before sync: \(manualEntries.count)", category: .health)
                                for entry in manualEntries {
                                    let dateStr = DateFormatterCache.shortDate.string(from: entry.date)
                                    AppLogger.info("[SLEEP_SYNC]   - \(dateStr): \(String(format: "%.1f", entry.sleepDurationHours))h (wake: \(DateFormatterCache.shortTime.string(from: entry.wakeTime)))", category: .health)
                                }
                                
                                healthKitManager.forceRecalculateSleepStatistics()
                            }
                        }
                        .font(.caption.bold())
                        .foregroundColor(.blue)
                    }
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            // Header with sleep icon
                            HStack(alignment: .top) {
                                ZStack {
                                    Circle()
                                        .fill(Color.indigo.opacity(0.2))
                                        .frame(width: 50, height: 50)

                                    Image(systemName: "moon.zzz.fill")
                                        .font(.title2)
                                        .foregroundColor(.indigo)
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("🌙 Sleep Patterns")
                                        .font(.title3.bold())
                                        .foregroundColor(.primary)

                                    Text("Your sleep trends and quality")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }

                            Divider()

                            // Enhanced visual sleep pattern with hours and labels
                            VStack(alignment: .leading, spacing: 16) {
                                Text("Last 7 Days")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)

                                // Chart with hour markers and bars
                                VStack(spacing: 12) {
                                    // Sleep-stage mini chart (separate % axis to avoid mixing units with hours)
                                    if hasSleepStageData || hasEfficiencyTrendData {
                                        VStack(alignment: .leading, spacing: 12) {
                                            if hasSleepStageData {
                                                HStack {
                                                    Text("Deep Sleep Percentage Trend")
                                                        .font(.caption)
                                                        .fontWeight(.medium)
                                                        .foregroundColor(.secondary)
                                                    Spacer()
                                                    SleepMetricValueBox(value: formatStagePercent(weeklyDeepSleepPercent))
                                                }

                                                SleepStageSingleTrendChart(records: healthKitManager.dailySleepData, stage: .deep)
                                                
                                                Divider()

                                                HStack {
                                                    Text("REM Sleep Percentage Trend")
                                                        .font(.caption)
                                                        .fontWeight(.medium)
                                                        .foregroundColor(.secondary)
                                                    Spacer()
                                                    SleepMetricValueBox(value: formatStagePercent(weeklyRemSleepPercent))
                                                }

                                                SleepStageSingleTrendChart(records: healthKitManager.dailySleepData, stage: .rem)
                                            }
                                            
                                            if hasEfficiencyTrendData {
                                                Divider()
                                                
                                                HStack {
                                                    Text("Sleep Efficiency Percentage Trend")
                                                        .font(.caption)
                                                        .fontWeight(.medium)
                                                        .foregroundColor(.secondary)
                                                    Spacer()
                                                    SleepMetricValueBox(value: formatStagePercent(weeklySleepEfficiencyPercent))
                                                }
                                                
                                                SleepEfficiencyTrendChart(
                                                    records: healthKitManager.dailySleepData,
                                                    fallbackEfficiency: healthKitManager.sleepEfficiency > 0 ? min(1.0, max(0.70, healthKitManager.sleepEfficiency)) : nil
                                                )
                                            }
                                        }
                                        .padding(.bottom, 6)
                                    } else {
                                        Text("No deep/REM/efficiency trend data yet. Connect Apple Watch sleep data to unlock quality trends.")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }

                                    Divider()
                                    
                                    HStack {
                                        Text("Sleep Duration Trend (hours)")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundColor(.secondary)
                                        Spacer()
                                        SleepMetricValueBox(value: weeklyDurationBoxValue)
                                    }
                                    
                                    // Hour scale on the left
                                    HStack(spacing: 0) {
                                        // Y-axis with hour labels
                                        VStack(alignment: .trailing, spacing: 0) {
                                            ForEach([10, 8, 6, 4, 2, 0], id: \.self) { hour in
                                                Text("\(hour)h")
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundColor(.secondary)
                                                    .frame(height: 20, alignment: .center)
                                            }
                                        }
                                        .frame(width: 30)

                                        // Chart area with bars
                                        VStack(spacing: 0) {
                                            ZStack(alignment: .bottom) {
                                                // Grid lines for reference
                                                VStack(spacing: 0) {
                                                    ForEach(0..<6) { _ in
                                                        Rectangle()
                                                            .fill(Color.gray.opacity(0.2))
                                                            .frame(height: 0.5)
                                                            .frame(maxWidth: .infinity)
                                                        Spacer()
                                                            .frame(height: 19.5)
                                                    }
                                                }
                                                .frame(height: 120)


                                                // Sleep bars
                                                HStack(alignment: .bottom, spacing: 8) {
                                                    ForEach(Array(healthKitManager.dailySleepData.enumerated()), id: \.offset) { index, dayRecord in
                                                        RealDataSleepDayBar(
                                                            dayRecord: dayRecord,
                                                            dayIndex: index,
                                                            averageSleep: healthKitManager.weekAverageSleep
                                                        )
                                                    }

                                                    // Fill empty days if less than 7 days of data
                                                    ForEach(healthKitManager.dailySleepData.count..<7, id: \.self) { dayIndex in
                                                        EmptyDayBar(dayIndex: dayIndex)
                                                    }
                                                }
                                                .frame(height: 120)
                                            }
                                        }
                                    }

                                    // One-line sleep duration legend (cleaner, less crowded)
                                    HStack(spacing: 12) {
                                        SleepLegendItem(color: .green, label: "7-9h")
                                        SleepLegendItem(color: .orange, label: "6-7h")
                                        SleepLegendItem(color: .red, label: "<6h")
                                        SleepLegendItem(color: .blue, label: ">9h")
                                        Spacer()
                                    }
                                    .padding(.top, 8)
                                }
                            }

                            Divider()

                            // Sleep insights
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Insights")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)

                                ForEach(getSleepInsights(), id: \.title) { insight in
                                    SleepInsightRow(insight: insight)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .onAppear {
            healthKitManager.loadDataIfAuthorized()
        }
    }

    private var sleepQualityColor: Color {
        switch healthKitManager.sleepQuality {
        case "Good": return .green
        case "Fair": return .orange
        case "Poor": return .red
        default: return .secondary
        }
    }

    private func formatSleepDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatSleepDuration(seconds)
    }

    // MARK: - Weekly Sleep Analysis Helper Functions

    private func formatWeeklyAverageSleep() -> String {
        if healthKitManager.weekAverageSleep > 0 {
            let hours = healthKitManager.weekAverageSleep / 3600
            return String(format: "%.1f", hours)
        }
        return "No data"
    }

    private func getSleepTrendIcon() -> String {
        switch healthKitManager.sleepTrend {
        case .better: return "arrow.up.circle.fill"
        case .neutral: return "minus.circle.fill"
        case .worse: return "arrow.down.circle.fill"
        }
    }

    private func getSleepTrendColor() -> Color {
        switch healthKitManager.sleepTrend {
        case .better: return .green
        case .neutral: return .blue
        case .worse: return .orange
        }
    }

    private func getSleepTrendText() -> String {
        switch healthKitManager.sleepTrend {
        case .better: return "Improving"
        case .neutral: return "Stable"
        case .worse: return "Declining"
        }
    }

    private var hasSleepStageData: Bool {
        healthKitManager.dailySleepData.contains { $0.deepSleepPercent != nil || $0.remSleepPercent != nil }
    }

    private var weeklyDeepSleepPercent: Double {
        let deepValues = healthKitManager.dailySleepData.compactMap { $0.deepSleepPercent }
        guard !deepValues.isEmpty else { return 0.0 }
        return deepValues.reduce(0, +) / Double(deepValues.count)
    }

    private var weeklyRemSleepPercent: Double {
        let remValues = healthKitManager.dailySleepData.compactMap { $0.remSleepPercent }
        guard !remValues.isEmpty else { return 0.0 }
        return remValues.reduce(0, +) / Double(remValues.count)
    }
    
    private var hasEfficiencyTrendData: Bool {
        healthKitManager.dailySleepData.contains {
            guard let efficiency = $0.efficiency else { return false }
            return efficiency.isFinite && efficiency > 0.0
        } || (healthKitManager.sleepEfficiency.isFinite && healthKitManager.sleepEfficiency > 0.0)
    }
    
    private var weeklySleepEfficiencyPercent: Double {
        let values = healthKitManager.dailySleepData.compactMap { record -> Double? in
            guard let efficiency = record.efficiency, efficiency.isFinite, efficiency > 0 else { return nil }
            return min(1.0, max(0.0, efficiency))
        }
        if values.isEmpty {
            let fallback = healthKitManager.sleepEfficiency
            return (fallback.isFinite && fallback > 0.0) ? min(1.0, max(0.0, fallback)) : 0.0
        }
        return values.reduce(0, +) / Double(values.count)
    }

    private func formatStagePercent(_ value: Double) -> String {
        guard value > 0 else { return "—" }
        return String(format: "%.0f%%", value * 100)
    }
    
    private var weeklyDurationBoxValue: String {
        guard healthKitManager.weekAverageSleep > 0 else { return "—" }
        return "\(formatWeeklyAverageSleep())h"
    }

    private func getSleepInsights() -> [SleepInsight] {
        var insights: [SleepInsight] = []

        // Sleep debt insight
        if healthKitManager.sleepDebt > 0 {
            let debtHours = healthKitManager.sleepDebt / 3600
            if debtHours >= 2 {
                insights.append(SleepInsight(
                    title: "Significant Sleep Debt",
                    description: "You're \(String(format: "%.1f", debtHours)) hours behind on sleep. Consider early bedtime tonight.",
                    icon: "exclamationmark.triangle.fill",
                    color: .red
                ))
            } else {
                insights.append(SleepInsight(
                    title: "Minor Sleep Debt",
                    description: "Small sleep debt of \(String(format: "%.1f", debtHours))h. Easily recoverable.",
                    icon: "info.circle.fill",
                    color: .orange
                ))
            }
        }

        // Sleep efficiency insight
        if healthKitManager.sleepEfficiency > 0 {
            if healthKitManager.sleepEfficiency < 0.8 {
                insights.append(SleepInsight(
                    title: "Low Sleep Efficiency",
                    description: "You're awake \(String(format: "%.0f", (1 - healthKitManager.sleepEfficiency) * 100))% of time in bed. Consider sleep hygiene improvements.",
                    icon: "bed.double.fill",
                    color: .orange
                ))
            } else if healthKitManager.sleepEfficiency > 0.9 {
                insights.append(SleepInsight(
                    title: "Excellent Sleep Efficiency",
                    description: "Great sleep quality! You're getting restful, efficient sleep.",
                    icon: "checkmark.circle.fill",
                    color: .green
                ))
            }
        }

        // Weekly trend insight
        if healthKitManager.weekAverageSleep > 0 {
            let avgHours = healthKitManager.weekAverageSleep / 3600
            if avgHours < 6.5 {
                insights.append(SleepInsight(
                    title: "Insufficient Weekly Sleep",
                    description: "Your 7-day average (\(String(format: "%.1f", avgHours))h) is below recommended 7-9 hours.",
                    icon: "clock.fill",
                    color: .red
                ))
            } else if avgHours >= 7 && avgHours <= 9 {
                insights.append(SleepInsight(
                    title: "Healthy Sleep Duration",
                    description: "Your weekly average (\(String(format: "%.1f", avgHours))h) is within the optimal range.",
                    icon: "heart.fill",
                    color: .green
                ))
            }
        }

        // Add a default insight if no data
        if insights.isEmpty {
            insights.append(SleepInsight(
                title: "Need More Data",
                description: "Track sleep for a few more days to get personalized insights.",
                icon: "chart.bar.fill",
                color: .blue
            ))
        }

        return insights
    }


    // MARK: - Data Source Helper Functions

    /// Check if any sleep data exists (HealthKit or Manual)
    private func hasAnySleepData() -> Bool {
        let hasHealthKitData = healthKitManager.lastNightSleep > 0 &&
                              healthKitManager.sleepQuality != "No data" &&
                              healthKitManager.sleepQuality != "Unknown"
        let hasManualData = ManualSleepManager.shared.hasLastNightSleep()
        return hasHealthKitData || hasManualData
    }

    /// Get the appropriate icon for current data source
    private func getDataSourceIcon() -> String {
        // ✅ FIX: Check dailySleepData directly for today's source instead of relying on sleepQuality string matching
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Check dailySleepData directly for today's source
        if let todayRecord = healthKitManager.dailySleepData.first(where: { 
            calendar.isDate($0.date, inSameDayAs: today) 
        }) {
            switch todayRecord.source {
            case .healthKit:
                return "applewatch"
            case .manual:
                return "pencil.circle.fill"
            case .estimated, .none:
                return "chart.line.uptrend.xyaxis"
            }
        }
        
        // Fallback to existing logic for backward compatibility
        if healthKitManager.sleepQuality.contains("(manual)") || ManualSleepManager.shared.hasLastNightSleep() {
            return "pencil.circle.fill"
        } else if healthKitManager.lastNightSleep > 0 && !healthKitManager.sleepQuality.contains("(estimated)") {
            return "applewatch"
        } else if healthKitManager.sleepQuality.contains("(estimated)") {
            return "chart.line.uptrend.xyaxis"
        } else {
            return "exclamationmark.circle.fill"
        }
    }

    /// Get the appropriate color for current data source
    private func getDataSourceColor() -> Color {
        // ✅ FIX: Check dailySleepData directly for today's source instead of relying on sleepQuality string matching
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Check dailySleepData directly for today's source
        if let todayRecord = healthKitManager.dailySleepData.first(where: { 
            calendar.isDate($0.date, inSameDayAs: today) 
        }) {
            switch todayRecord.source {
            case .healthKit:
                return .green
            case .manual:
                return .blue
            case .estimated, .none:
                return .orange
            }
        }
        
        // Fallback to existing logic for backward compatibility
        if healthKitManager.sleepQuality.contains("(manual)") || ManualSleepManager.shared.hasLastNightSleep() {
            return .blue
        } else if healthKitManager.lastNightSleep > 0 && !healthKitManager.sleepQuality.contains("(estimated)") {
            return .green
        } else if healthKitManager.sleepQuality.contains("(estimated)") {
            return .orange
        } else {
            return .red
        }
    }

    /// Get descriptive text for current data source
    private func getDataSourceDescription() -> String {
        // ✅ FIX: Check dailySleepData directly for today's source instead of relying on sleepQuality string matching
        // This ensures the UI updates immediately when HealthKit data syncs and overwrites manual data
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Check dailySleepData directly for today's source
        if let todayRecord = healthKitManager.dailySleepData.first(where: { 
            calendar.isDate($0.date, inSameDayAs: today) 
        }) {
            switch todayRecord.source {
            case .healthKit:
                return "HealthKit (Apple Watch/iPhone)"
            case .manual:
                return "Manual Entry (User Input)"
            case .estimated, .none:
                return "Estimated (Calculated from patterns)"
            }
        }
        
        // Fallback to existing logic for backward compatibility
        if healthKitManager.sleepQuality.contains("(manual)") {
            return "Manual Entry (User Input)"
        } else if ManualSleepManager.shared.hasLastNightSleep() {
            return "Manual Entry (User Input)"
        } else if healthKitManager.lastNightSleep > 0 && !healthKitManager.sleepQuality.contains("(estimated)") {
            return "HealthKit (Apple Watch/iPhone)"
        } else if healthKitManager.sleepQuality.contains("(estimated)") {
            return "Estimated (Calculated from patterns)"
        } else {
            return "No Data Available"
        }
    }
}

// MARK: - Supporting Views for Weekly Sleep Analysis

struct SleepStatItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RealDataSleepDayBar: View {
    let dayRecord: DailySleepRecord
    let dayIndex: Int
    let averageSleep: TimeInterval

    private var dayLabel: String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return String(formatter.string(from: dayRecord.date).prefix(1)) // First letter only
    }

    private var sleepHours: Double {
        return dayRecord.durationHours
    }

    private var barHeight: CGFloat {
        let maxHeight: CGFloat = 120
        if dayRecord.source == .none { return 0 }
        let normalizedHeight = min(sleepHours / 10.0, 1.0) // Normalize to 10 hours max
        return normalizedHeight * maxHeight
    }

    private var barColor: Color {
        switch dayRecord.source {
        case .none:
            return .gray.opacity(0.3)
        case .healthKit:
            if sleepHours >= 7 && sleepHours <= 9 {
                return .green
            } else if sleepHours >= 6 && sleepHours < 7 {
                return .orange
            } else if sleepHours < 6 {
                return .red
            } else {
                return .blue // >9 hours
            }
        case .manual:
            // Slightly different shade for manual data
            if sleepHours >= 7 && sleepHours <= 9 {
                return .green.opacity(0.8)
            } else if sleepHours >= 6 && sleepHours < 7 {
                return .orange.opacity(0.8)
            } else if sleepHours < 6 {
                return .red.opacity(0.8)
            } else {
                return .blue.opacity(0.8)
            }
        case .estimated:
            return .gray
        }
    }

    private var isToday: Bool {
        let calendar = Calendar.current
        return calendar.isDateInToday(dayRecord.date)
    }

    var body: some View {
        VStack(spacing: 4) {
            // Bar with hour label
            ZStack(alignment: .bottom) {
                // Background bar
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: 120)

                if dayRecord.source != .none {
                    // Actual sleep bar
                    RoundedRectangle(cornerRadius: 4)
                        .fill(barColor)
                        .frame(width: 28, height: barHeight)
                        .overlay(
                            // Data source indicator (small dot)
                            Circle()
                                .fill(dayRecord.source == .manual ? Color.blue : Color.clear)
                                .frame(width: 4, height: 4)
                                .offset(x: 8, y: -barHeight + 8),
                            alignment: .topTrailing
                        )

                    // Hour label on top of bar
                    if barHeight > 25 && sleepHours > 0 {
                        Text(String(format: "%.1f", sleepHours))
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.3), radius: 1)
                            .offset(y: -barHeight / 2)
                    }
                } else {
                    // No data indicator
                    Text("—")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .offset(y: -60)
                }
            }

            // Day label with emphasis for today
            Text(dayLabel)
                .font(.caption2)
                .fontWeight(isToday ? .bold : .regular)
                .foregroundColor(isToday ? .primary : .secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct EmptyDayBar: View {
    let dayIndex: Int

    private var dayLabel: String {
        let daysOfWeek = ["S", "M", "T", "W", "T", "F", "S"]
        return daysOfWeek[dayIndex]
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: 120)

                Text("—")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .offset(y: -60)
            }

            Text(dayLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct SleepLegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}

struct StageMetricChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(title) \(value)")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.gray.opacity(0.10))
        .cornerRadius(8)
    }
}

struct SleepMetricValueBox: View {
    let value: String
    
    var body: some View {
        HStack(spacing: 4) {
            Text("Avg")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(.secondary.opacity(0.9))
            Text(value)
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.gray.opacity(0.10))
        .cornerRadius(8)
    }
}

struct SleepStageSingleTrendChart: View {
    let records: [DailySleepRecord]
    let stage: SleepStageType

    enum SleepStageType {
        case deep
        case rem
    }

    private let deepColor = Color.indigo
    private let remColor = Color.cyan
    private let chartHeight: CGFloat = 52
    private let minPercent: Double = 0.10
    private let maxPercent: Double = 0.30
    private let axisFont: Font = .system(size: 10, weight: .medium)

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach([30, 20, 10] as [Int], id: \.self) { value in
                    Text("\(value)%")
                        .font(axisFont)
                        .foregroundColor(.secondary)
                        .frame(height: chartHeight / 3, alignment: .center)
                }
            }
            .frame(width: 30)

            GeometryReader { geo in
                let points = normalizedPoints(for: records, width: geo.size.width, height: chartHeight)
                let color = stage == .deep ? deepColor : remColor

                ZStack(alignment: .topLeading) {
                    // Grid lines
                    ForEach([0.10, 0.20, 0.30], id: \.self) { level in
                        Path { path in
                            let y = yPosition(for: level, height: chartHeight)
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        }
                        .stroke(Color.gray.opacity(0.20), lineWidth: 0.5)
                    }

                    // Stage-specific target lines for clean readability.
                    if stage == .deep {
                        targetLine(at: 0.15, width: geo.size.width, height: chartHeight, color: color.opacity(0.65))
                        targetLine(at: 0.25, width: geo.size.width, height: chartHeight, color: color.opacity(0.65))
                    } else {
                        targetLine(at: 0.20, width: geo.size.width, height: chartHeight, color: color.opacity(0.65))
                        targetLine(at: 0.25, width: geo.size.width, height: chartHeight, color: color.opacity(0.65))
                    }

                    segmentedLine(points: points, color: color)

                    pointMarkers(points: points, color: color)

                    // Missing-data markers (no fake interpolation across gaps)
                    ForEach(missingIndices(for: records), id: \.self) { idx in
                        Circle()
                            .fill(Color.gray.opacity(0.35))
                            .frame(width: 3, height: 3)
                            .position(x: xPosition(for: idx, width: geo.size.width), y: chartHeight - 2)
                    }
                }
            }
            .frame(height: chartHeight)
        }
        .frame(height: chartHeight)
    }

    private func normalizedPoints(for records: [DailySleepRecord], width: CGFloat, height: CGFloat) -> [CGPoint?] {
        let dayRecords = Array(records.prefix(7))
        return dayRecords.enumerated().map { index, record -> CGPoint? in
            let pct: Double?
            switch stage {
            case .deep: pct = record.deepSleepPercent
            case .rem: pct = record.remSleepPercent
            }
            guard let pct else { return nil }
            let clamped = min(maxPercent, max(minPercent, pct))
            return CGPoint(x: xPosition(for: index, width: width), y: yPosition(for: clamped, height: height))
        }
    }

    private func missingIndices(for records: [DailySleepRecord]) -> [Int] {
        let dayRecords = Array(records.prefix(7))
        return dayRecords.enumerated().compactMap { index, record in
            switch stage {
            case .deep: return record.deepSleepPercent == nil ? index : nil
            case .rem: return record.remSleepPercent == nil ? index : nil
            }
        }
    }

    @ViewBuilder
    private func segmentedLine(points: [CGPoint?], color: Color) -> some View {
        Canvas { context, size in
            var path = Path()
            var hasOpenSegment = false

            for point in points {
                if let point {
                    if !hasOpenSegment {
                        path.move(to: point)
                        hasOpenSegment = true
                    } else {
                        path.addLine(to: point)
                    }
                } else {
                    hasOpenSegment = false
                }
            }

            context.stroke(path, with: .color(color), lineWidth: 1.8)
        }
    }

    @ViewBuilder
    private func pointMarkers(points: [CGPoint?], color: Color) -> some View {
        ForEach(Array(points.enumerated()), id: \.offset) { _, point in
            if let point {
                Circle()
                    .fill(color)
                    .frame(width: 5, height: 5)
                    .position(point)
            }
        }
    }

    private func targetLine(at percent: Double, width: CGFloat, height: CGFloat, color: Color) -> some View {
        Path { path in
            let y = yPosition(for: percent, height: height)
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: width, y: y))
        }
        .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        .foregroundColor(color)
    }

    private func xPosition(for index: Int, width: CGFloat) -> CGFloat {
        guard records.count > 1 else { return width / 2 }
        let step = width / CGFloat(max(1, min(7, records.count) - 1))
        return CGFloat(index) * step
    }

    private func yPosition(for percent: Double, height: CGFloat) -> CGFloat {
        let normalized = (percent - minPercent) / (maxPercent - minPercent)
        let clamped = min(1.0, max(0.0, normalized))
        return height - (CGFloat(clamped) * height)
    }
}

struct SleepEfficiencyTrendChart: View {
    let records: [DailySleepRecord]
    let fallbackEfficiency: Double?
    
    private let chartHeight: CGFloat = 52
    private let minPercent: Double = 0.70
    private let maxPercent: Double = 1.00
    private let color = Color.teal
    private let axisFont: Font = .system(size: 10, weight: .medium)
    
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach([100, 90, 80, 70] as [Int], id: \.self) { value in
                    Text("\(value)%")
                        .font(axisFont)
                        .foregroundColor(.secondary)
                        .frame(height: chartHeight / 4, alignment: .center)
                }
            }
            .frame(width: 30)
            
            GeometryReader { geo in
                let points = normalizedPoints(for: records, width: geo.size.width, height: chartHeight)
                
                ZStack(alignment: .topLeading) {
                    ForEach([0.70, 0.80, 0.90, 1.00], id: \.self) { level in
                        Path { path in
                            let y = yPosition(for: level, height: chartHeight)
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        }
                        .stroke(Color.gray.opacity(0.20), lineWidth: 0.5)
                    }
                    
                    targetLine(at: 0.90, width: geo.size.width, height: chartHeight, color: color.opacity(0.65))
                    
                    segmentedLine(points: points, color: color)
                    pointMarkers(points: points, color: color)
                    
                    ForEach(missingIndices(for: records), id: \.self) { idx in
                        Circle()
                            .fill(Color.gray.opacity(0.35))
                            .frame(width: 3, height: 3)
                            .position(x: xPosition(for: idx, width: geo.size.width), y: chartHeight - 2)
                    }
                }
            }
            .frame(height: chartHeight)
        }
        .frame(height: chartHeight)
    }
    
    private func normalizedPoints(for records: [DailySleepRecord], width: CGFloat, height: CGFloat) -> [CGPoint?] {
        let dayRecords = Array(records.prefix(7))
        let recordPoints = dayRecords.enumerated().map { index, record -> CGPoint? in
            guard let efficiency = record.efficiency, efficiency.isFinite, efficiency > 0 else { return nil }
            let clamped = min(maxPercent, max(minPercent, efficiency))
            return CGPoint(x: xPosition(for: index, width: width), y: yPosition(for: clamped, height: height))
        }
        
        if recordPoints.contains(where: { $0 != nil }) {
            return recordPoints
        }
        
        guard let fallbackEfficiency else { return recordPoints }
        let clamped = min(maxPercent, max(minPercent, fallbackEfficiency))
        let count = max(1, min(7, max(records.count, 7)))
        return (0..<count).map { idx in
            CGPoint(x: xPosition(for: idx, width: width), y: yPosition(for: clamped, height: height))
        }
    }
    
    private func missingIndices(for records: [DailySleepRecord]) -> [Int] {
        let dayRecords = Array(records.prefix(7))
        return dayRecords.enumerated().compactMap { index, record in
            guard let efficiency = record.efficiency else { return index }
            return (efficiency.isFinite && efficiency > 0) ? nil : index
        }
    }
    
    @ViewBuilder
    private func segmentedLine(points: [CGPoint?], color: Color) -> some View {
        Canvas { context, _ in
            var path = Path()
            var hasOpenSegment = false
            
            for point in points {
                if let point {
                    if !hasOpenSegment {
                        path.move(to: point)
                        hasOpenSegment = true
                    } else {
                        path.addLine(to: point)
                    }
                } else {
                    hasOpenSegment = false
                }
            }
            
            context.stroke(path, with: .color(color), lineWidth: 1.8)
        }
    }
    
    @ViewBuilder
    private func pointMarkers(points: [CGPoint?], color: Color) -> some View {
        ForEach(Array(points.enumerated()), id: \.offset) { _, point in
            if let point {
                Circle()
                    .fill(color)
                    .frame(width: 5, height: 5)
                    .position(point)
            }
        }
    }
    
    private func targetLine(at percent: Double, width: CGFloat, height: CGFloat, color: Color) -> some View {
        Path { path in
            let y = yPosition(for: percent, height: height)
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: width, y: y))
        }
        .stroke(style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        .foregroundColor(color)
    }
    
    private func xPosition(for index: Int, width: CGFloat) -> CGFloat {
        guard records.count > 1 else { return width / 2 }
        let step = width / CGFloat(max(1, min(7, records.count) - 1))
        return CGFloat(index) * step
    }
    
    private func yPosition(for percent: Double, height: CGFloat) -> CGFloat {
        let normalized = (percent - minPercent) / (maxPercent - minPercent)
        let clamped = min(1.0, max(0.0, normalized))
        return height - (CGFloat(clamped) * height)
    }
}

struct SleepInsightRow: View {
    let insight: SleepInsight

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Icon
            Image(systemName: insight.icon)
                .font(.subheadline)
                .foregroundColor(insight.color)
                .frame(width: 20)

            // Content
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(insight.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Supporting Data Models

struct SleepInsight: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let icon: String
    let color: Color
}
