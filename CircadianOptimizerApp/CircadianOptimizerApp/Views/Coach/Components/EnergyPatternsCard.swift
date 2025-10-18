import SwiftUI

// MARK: - Energy Patterns Card (Enhanced)
/// Shows energy heatmap + learning progress + peak hours summary
/// Combines heatmap visualization with actionable insights
struct EnergyPatternsCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    
    @State private var selectedPeriod: WeekPeriod = .thisWeek
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header with week selector
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "flame.fill")
                            .foregroundColor(.orange)
                            .font(.title2)
                        
                        Text("Your Energy Patterns")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                    }
                    
                    // Week selector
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
                
                // Learning Stage & Confidence
                LearningStageContextBanner()
                
                // Heatmap visualization (compact version)
                CompactEnergyHeatmap(selectedPeriod: selectedPeriod)
                
                // Energy Legend (TCM System) - Two-row layout to prevent text wrapping
                VStack(spacing: 8) {
                    // First row: Very Low, Low, Medium-Low
                    HStack(spacing: 12) {
                        EnergyLegendItem(color: .blue.opacity(0.7), label: "Very Low")
                        EnergyLegendItem(color: .blue, label: "Low")
                        EnergyLegendItem(color: .cyan, label: "Medium-Low")
                        Spacer()
                    }
                    
                    // Second row: Medium, Medium-High, High
                    HStack(spacing: 12) {
                        EnergyLegendItem(color: .yellow, label: "Medium")
                        EnergyLegendItem(color: .orange, label: "Medium-High")
                        EnergyLegendItem(color: .red, label: "High")
                        Spacer()
                    }
                }
                .padding(.horizontal, 4)
                
                Divider()
                
                // Peak Hours Summary (NEW)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Key Insights")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    
                    // Peak hours
                    if let peakHours = getPeakHoursSummary() {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "bolt.circle.fill")
                                .foregroundColor(.orange)
                                .font(.body)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Peak Energy Hours")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                
                                Text(peakHours)
                                    .font(.subheadline)
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                    
                    // Low energy periods
                    if let lowEnergyHours = getLowEnergySummary() {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "moon.circle.fill")
                                .foregroundColor(.blue)
                                .font(.body)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Low Energy Periods")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                
                                Text(lowEnergyHours)
                                    .font(.subheadline)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
    
    // MARK: - Data Analysis Methods
    
    private func getPeakHoursSummary() -> String? {
        let energyByHour = calculateAverageEnergyByHour()
        
        guard !energyByHour.isEmpty else { return nil }
        
        // Find hours with energy >= 4.5
        let peakHours = energyByHour.filter { $0.value >= 4.5 }
            .sorted { $0.key < $1.key }
            .map { $0.key }
        
        guard !peakHours.isEmpty else { return nil }
        
        return formatHourRanges(peakHours)
    }
    
    private func getLowEnergySummary() -> String? {
        let energyByHour = calculateAverageEnergyByHour()
        
        guard !energyByHour.isEmpty else { return nil }
        
        // Find hours with energy <= 2.5
        let lowHours = energyByHour.filter { $0.value <= 2.5 }
            .sorted { $0.key < $1.key }
            .map { $0.key }
        
        guard !lowHours.isEmpty else { return nil }
        
        return formatHourRanges(lowHours)
    }
    
    private func calculateAverageEnergyByHour() -> [Int: Double] {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return [:] }
        
        let recentBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= range.start && block.startTime < range.end && !block.wasStoppedEarly
        }
        
        guard !recentBlocks.isEmpty else { return [:] }
        
        // Group by hour
        var energyByHour: [Int: [Double]] = [:]
        
        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            guard let energy = block.reportedEnergyLevel else { continue }
            
            if energyByHour[hour] == nil {
                energyByHour[hour] = []
            }
            energyByHour[hour]?.append(Double(energy))
        }
        
        // Calculate averages
        return energyByHour.mapValues { values in
            values.reduce(0, +) / Double(values.count)
        }
    }
    
    private func formatHourRanges(_ hours: [Int]) -> String {
        guard !hours.isEmpty else { return "None detected" }
        
        var ranges: [(start: Int, end: Int)] = []
        var currentStart = hours[0]
        var currentEnd = hours[0]
        
        for i in 1..<hours.count {
            if hours[i] == currentEnd + 1 {
                currentEnd = hours[i]
            } else {
                ranges.append((currentStart, currentEnd))
                currentStart = hours[i]
                currentEnd = hours[i]
            }
        }
        ranges.append((currentStart, currentEnd))
        
        // Format ranges
        let formatted = ranges.map { range in
            if range.start == range.end {
                return formatHour(range.start)
            } else {
                return "\(formatHour(range.start))-\(formatHour(range.end))"
            }
        }
        
        return formatted.prefix(3).joined(separator: ", ")
    }
    
    private func formatHour(_ hour: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h a"
        
        var components = DateComponents()
        components.hour = hour
        
        if let date = Calendar.current.date(from: components) {
            return formatter.string(from: date)
        }
        
        return "\(hour):00"
    }
}

// MARK: - Compact Energy Heatmap
struct CompactEnergyHeatmap: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let selectedPeriod: WeekPeriod
    
    @State private var heatmapData: [[HeatmapCell]] = []
    
    // Hours to display (8 AM - 10 PM = 15 hours)
    private let displayHours = Array(8...22)
    private let weekdays = ["S", "M", "T", "W", "T", "F", "S"] // Sunday first
    
    struct HeatmapCell: Identifiable {
        let id = UUID()
        let day: Int
        let hour: Int
        var energyLevel: Double?
        
        var color: Color {
            guard let energy = energyLevel else { return .gray.opacity(0.1) }
            
            // Use TCM energy color system (consistent with app)
            if energy >= 5.5 {
                return .red                    // High Energy - Hot
            } else if energy >= 4.5 {
                return .orange                 // Medium-High Energy - Warm
            } else if energy >= 3.5 {
                return .yellow                 // Medium Energy - Warm-neutral
            } else if energy >= 2.5 {
                return .cyan                   // Medium-Low Energy - Cool-neutral
            } else if energy >= 1.5 {
                return .blue                   // Low Energy - Cool
            } else {
                return .blue.opacity(0.7)      // Very Low Energy - Cold
            }
        }
    }
    
    var body: some View {
        if hasAnyData() {
            VStack(spacing: 4) {
                // Hour labels (every 2 hours)
                HStack(spacing: 0) {
                    Text("")
                        .frame(width: 20)

                    ForEach(stride(from: 8, through: 22, by: 2).map { $0 }, id: \.self) { hour in
                        Text("\(hour)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }

                // Grid rows (days)
                ForEach(0..<7, id: \.self) { dayIndex in
                    HStack(spacing: 2) {
                        // Day label
                        Text(weekdays[dayIndex])
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(width: 18, alignment: .leading)

                        // Hour cells
                        ForEach(displayHours, id: \.self) { hour in
                            if let cell = getCell(day: dayIndex, hour: hour) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(cell.color)
                                    .frame(height: 16)
                            }
                        }
                    }
                }
            }
            .onAppear {
                generateHeatmapData()
            }
            .onChange(of: selectedPeriod) {
                generateHeatmapData()
            }
            .onChange(of: focusBlockManager.focusBlocks.count) {
                generateHeatmapData()
            }
        } else {
            // Empty state
            VStack(spacing: 12) {
                Image(systemName: "calendar.badge.clock")
                    .font(.title2)
                    .foregroundColor(.secondary.opacity(0.5))

                Text("No energy data for this week")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text("Complete focus blocks with energy feedback to see your patterns")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .onAppear {
                generateHeatmapData()
            }
            .onChange(of: selectedPeriod) {
                generateHeatmapData()
            }
            .onChange(of: focusBlockManager.focusBlocks.count) {
                generateHeatmapData()
            }
        }
    }
    
    private func hasAnyData() -> Bool {
        // Check if any cell has energy data
        for day in heatmapData {
            for cell in day {
                if cell.energyLevel != nil {
                    return true
                }
            }
        }
        return false
    }

    private func getCell(day: Int, hour: Int) -> HeatmapCell? {
        guard day < heatmapData.count else { return nil }
        return heatmapData[day].first { $0.hour == hour }
    }

    private func generateHeatmapData() {
        let days = WeekPeriodHelper.getDaysInWeek(for: selectedPeriod)
        let calendar = Calendar.current
        var data: [[HeatmapCell]] = []
        
        for (dayIndex, targetDate) in days.enumerated() {
            var dayCells: [HeatmapCell] = []
            
            for hour in displayHours {
                var components = calendar.dateComponents([.year, .month, .day], from: targetDate)
                components.hour = hour
                
                guard let hourDate = calendar.date(from: components) else { continue }
                let hourEnd = calendar.date(byAdding: .hour, value: 1, to: hourDate) ?? hourDate
                
                let blocksAtHour = focusBlockManager.focusBlocks.filter { block in
                    block.startTime >= hourDate && block.startTime < hourEnd && !block.wasStoppedEarly
                }
                
                let avgEnergy = blocksAtHour.isEmpty ? nil : {
                    let energyLevels = blocksAtHour.compactMap { $0.reportedEnergyLevel }
                    return energyLevels.isEmpty ? nil : Double(energyLevels.reduce(0, +)) / Double(energyLevels.count)
                }()
                
                dayCells.append(HeatmapCell(day: dayIndex, hour: hour, energyLevel: avgEnergy))
            }
            
            data.append(dayCells)
        }
        
        heatmapData = data
    }
}

// MARK: - Energy Legend Item Component
struct EnergyLegendItem: View {
    let color: Color
    let label: String
    
    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 12, height: 8)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }
}

// MARK: - Preview
struct EnergyPatternsCard_Previews: PreviewProvider {
    static var previews: some View {
        EnergyPatternsCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}

