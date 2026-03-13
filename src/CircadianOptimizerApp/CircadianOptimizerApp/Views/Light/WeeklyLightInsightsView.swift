import SwiftUI

// MARK: - Weekly Light Insights View

/// Interactive dashboard for weekly light exposure insights
/// Shows charts, trends, and actionable recommendations
struct WeeklyLightInsightsView: View {
    @ObservedObject private var insightsManager = LightExposureInsightsManager.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedDay: Date?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    LightExposureGuidanceCard(selectedDay: $selectedDay)
                        .padding(.horizontal, 16)
                        .padding(.top, 20)
                }
            }
            .navigationTitle("Light Exposure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                do {
                    // Load fresh data for last 7 days
                    try await LightExposureStorageManager.shared.loadFreshLightData()
                    // Then refresh insights
                    try await insightsManager.refresh()
                } catch {
                    AppLogger.error("[LIGHT_INSIGHTS] Failed to refresh: \(error)", category: .insights)
                }
            }
        }
    }
    
}

// MARK: - Light Exposure Guidance Card

struct LightExposureGuidanceCard: View {
    @ObservedObject private var insightsManager = LightExposureInsightsManager.shared
    @Binding var selectedDay: Date?
    @State private var isSyncing = false
    
    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 16, waterTheme: true) {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                headerSection
                
                Divider()
                
                // Weekly Summary Stats
                if let summary = insightsManager.currentWeekSummary {
                    weeklyStatsSection(summary: summary)
                    
                    Divider()
                    
                    // Weekly Chart
                    weeklyChartSection(summary: summary)
                } else {
                    ProgressView("Loading insights...")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                }
            }
            .padding(20)
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        HStack(alignment: .top) {
            // Light icon
            ZStack {
                Circle()
                    .fill(Color.yellow.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Image(systemName: "sun.max.fill")
                    .font(.title2)
                    .foregroundColor(.yellow)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("☀️ Light Exposure")
                    .font(.title2.bold())
                    .foregroundColor(.primary)
                
                Text("Morning light for circadian health")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Weekly Stats Section
    
    private func weeklyStatsSection(summary: WeeklyLightSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Main metric with trend
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Weekly Average")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(Int(summary.averageMorningMinutes))")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        Text("min")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Trend indicator
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Trend")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 4) {
                        Image(systemName: trendIcon(summary.trend))
                            .font(.caption)
                            .foregroundColor(trendColor(summary.trend))
                        Text(summary.trend.description)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(trendColor(summary.trend))
                    }
                }
            }
            
            // Quick stats in compact format
            HStack(spacing: 16) {
                StatItem(
                    label: "Good Days",
                    value: "\(summary.daysWithGoodExposure)/\(summary.dailyRecords.count)"
                )
                
                StatItem(
                    label: "Natural Light",
                    value: String(format: "%.1fh", summary.averageNaturalLightHours)
                )
            }
        }
    }
    
    // MARK: - Weekly Chart Section
    
    private func weeklyChartSection(summary: WeeklyLightSummary) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Last 7 Days")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button(isSyncing ? "Syncing..." : "Sync Now") {
                    Task {
                        await syncLightData()
                    }
                }
                .font(.caption.bold())
                .foregroundColor(.blue)
                .disabled(isSyncing)
            }
            
            // Build the array of all 7 days outside ViewBuilder
            let allDays = buildAllDaysArray(from: summary)
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) ?? today
            let chartHeight: CGFloat = 120
            let axisTopMinutes = chartUpperBoundMinutes(from: allDays)
            let axisLabels = chartAxisLabels(top: axisTopMinutes)
            
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 0) {
                    // Y-axis labels (minutes)
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach(axisLabels, id: \.self) { minutes in
                            Text("\(minutes)m")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(height: chartHeight / 4, alignment: .center)
                        }
                    }
                    .frame(width: 30)
                    
                    // Chart area with grid and bars
                    ZStack(alignment: .bottom) {
                        VStack(spacing: 0) {
                            ForEach(0..<5, id: \.self) { index in
                                Rectangle()
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 0.5)
                                    .frame(maxWidth: .infinity)
                                
                                if index < 4 {
                                    Spacer()
                                        .frame(height: (chartHeight / 4) - 0.5)
                                }
                            }
                        }
                        .frame(height: chartHeight)
                        
                        HStack(alignment: .bottom, spacing: 8) {
                            ForEach(Array(allDays.enumerated()), id: \.offset) { index, record in
                                if let record = record {
                                    CompactDayBar(
                                        record: record,
                                        chartHeight: chartHeight,
                                        maxScaleMinutes: axisTopMinutes,
                                        isSelected: selectedDay == record.date,
                                        onTap: {
                                            selectedDay = selectedDay == record.date ? nil : record.date
                                        }
                                    )
                                } else {
                                    // Empty day placeholder
                                    EmptyLightDayBar(
                                        dayIndex: index,
                                        startDate: sixDaysAgo,
                                        chartHeight: chartHeight
                                    )
                                }
                            }
                        }
                        .frame(height: chartHeight)
                    }
                }
                
                Text("Scale: 0-\(axisTopMinutes) minutes")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 4)
        }
    }
    
    // MARK: - Helper Methods
    
    private func buildAllDaysArray(from summary: WeeklyLightSummary) -> [DailyLightRecord?] {
        // Ensure records are sorted (oldest first, today last)
        let sortedRecords = summary.dailyRecords.sorted { $0.date < $1.date }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) else {
            return []
        }
        
        // Create array of all 7 days, filling in missing days
        var allDays: [DailyLightRecord?] = []
        for dayOffset in 0..<7 {
            guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: sixDaysAgo) else {
                allDays.append(nil)
                continue
            }
            let dayRecord = sortedRecords.first { calendar.isDate($0.date, inSameDayAs: dayDate) }
            allDays.append(dayRecord)
        }
        
        return allDays
    }
    
    private func chartUpperBoundMinutes(from days: [DailyLightRecord?]) -> Int {
        let maxRecordedMinutes = days.compactMap { $0?.exposure.morningLightMinutes }.max() ?? 0
        // Keep a sensible visual range even when data is low.
        if maxRecordedMinutes <= 30 { return 30 }
        if maxRecordedMinutes <= 45 { return 45 }
        if maxRecordedMinutes <= 60 { return 60 }
        
        // Round up to nearest 15-minute step for readability.
        let step = 15
        return ((maxRecordedMinutes + step - 1) / step) * step
    }
    
    private func chartAxisLabels(top: Int) -> [Int] {
        let step = Double(top) / 4.0
        return (0...4).map { index in
            Int((Double(top) - (Double(index) * step)).rounded())
        }
    }
    
    // MARK: - Helper Methods
    
    @MainActor
    private func syncLightData() async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        
        do {
            try await LightExposureStorageManager.shared.loadFreshLightData()
            try await insightsManager.refresh()
        } catch {
            AppLogger.error("[LIGHT_INSIGHTS] Sync Now failed: \(error)", category: .insights)
        }
    }
    
    private func trendIcon(_ trend: LightExposureTrend) -> String {
        switch trend {
        case .improving: return "arrow.up.circle.fill"
        case .stable: return "minus.circle.fill"
        case .declining: return "arrow.down.circle.fill"
        case .insufficient: return "exclamationmark.circle.fill"
        }
    }
    
    private func trendColor(_ trend: LightExposureTrend) -> Color {
        switch trend {
        case .improving: return .green
        case .stable: return .blue
        case .declining: return .orange
        case .insufficient: return .red
        }
    }
    
}

// MARK: - Supporting Views

struct StatItem: View {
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

struct CompactDayBar: View {
    let record: DailyLightRecord
    let chartHeight: CGFloat
    let maxScaleMinutes: Int
    let isSelected: Bool
    let onTap: () -> Void
    
    private var barHeight: CGFloat {
        let maxMinutes = CGFloat(max(maxScaleMinutes, 1))
        let minutes = CGFloat(record.exposure.morningLightMinutes)
        return min((minutes / maxMinutes) * chartHeight, chartHeight)
    }
    
    private var barColor: Color {
        let minutes = record.exposure.morningLightMinutes
        if minutes >= 20 {
            return .green
        } else if minutes >= 15 {
            return .blue
        } else if minutes >= 10 {
            return .yellow
        } else if minutes >= 5 {
            return .orange
        } else {
            return .red
        }
    }
    
    var body: some View {
        VStack(spacing: 4) {
            // Bar
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: chartHeight)
                
                RoundedRectangle(cornerRadius: 4)
                    .fill(barColor)
                    .frame(width: 28, height: barHeight)
                
                if barHeight > 20 {
                    Text("\(Int(record.exposure.morningLightMinutes))")
                        .font(.caption2)
                        .foregroundColor(.white)
                        .fontWeight(.semibold)
                        .offset(y: -barHeight / 2)
                }
            }
            
            // Day label
            Text(dayLabel(record.date))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .onTapGesture(perform: onTap)
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
        )
    }
    
    private func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return String(formatter.string(from: date).prefix(1)) // First letter only
    }
}

// MARK: - Empty Light Day Bar
struct EmptyLightDayBar: View {
    let dayIndex: Int
    let startDate: Date
    let chartHeight: CGFloat
    
    private var dayLabel: String {
        let calendar = Calendar.current
        guard let dayDate = calendar.date(byAdding: .day, value: dayIndex, to: startDate) else {
            return "—"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return String(formatter.string(from: dayDate).prefix(1)) // First letter only
    }
    
    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: chartHeight)
                
                Text("—")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .offset(y: -(chartHeight / 2))
            }
            
            Text(dayLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}


#Preview {
    WeeklyLightInsightsView()
}

