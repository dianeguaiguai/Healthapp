import SwiftUI

// MARK: - Energy Heatmap Card
/// Visualizes energy patterns over time with a 7x24 grid
/// Rows: Days of week (Mon-Sun), Columns: Hours (8 AM - 10 PM)
/// Color intensity shows energy level at each time block
struct EnergyHeatmapCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let timeRangeDays: Int

    @State private var selectedCell: HeatmapCell?
    @State private var heatmapData: [[HeatmapCell]] = []

    // Hours to display (8 AM - 10 PM = 15 hours)
    private let displayHours = Array(8...22)
    private let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    struct HeatmapCell: Identifiable {
        let id = UUID()
        let day: Int // 0 = Monday, 6 = Sunday
        let hour: Int
        var energyLevel: Double? // 0-6 scale
        var blockCount: Int = 0

        var color: Color {
            guard let energy = energyLevel else { return .gray.opacity(0.1) }

            // Thermal color scale (hot = high energy, cold = low energy)
            if energy >= 5.0 {
                return Color(red: 0.8, green: 0.2, blue: 0.2) // Red (hot)
            } else if energy >= 4.0 {
                return Color(red: 0.9, green: 0.5, blue: 0.2) // Orange
            } else if energy >= 3.5 {
                return Color(red: 0.9, green: 0.7, blue: 0.2) // Yellow
            } else if energy >= 2.5 {
                return Color(red: 0.3, green: 0.7, blue: 0.8) // Cyan
            } else if energy >= 1.5 {
                return Color(red: 0.2, green: 0.5, blue: 0.9) // Blue
            } else {
                return Color(red: 0.2, green: 0.4, blue: 0.9).opacity(0.7) // Dark blue (cold)
            }
        }
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Energy Heatmap")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Your energy patterns over the past \(timeRangeDays) days")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "calendar.badge.clock")
                        .font(.title2)
                        .foregroundColor(.emeraldGreen)
                }
                
                // Learning Stage Context Banner
                LearningStageContextBanner()
                
                // Quality Requirements Info
                QualityRequirementsBanner()

                // Heatmap Grid
                VStack(spacing: 8) {
                    // Hour labels
                    HStack(spacing: 0) {
                        Text("")
                            .frame(width: 40)

                        ForEach(displayHours, id: \.self) { hour in
                            Text(hourLabel(hour))
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    // Grid rows (days)
                    ForEach(0..<7, id: \.self) { dayIndex in
                        HStack(spacing: 4) {
                            // Day label
                            Text(weekdays[dayIndex])
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 36, alignment: .leading)

                            // Hour cells
                            ForEach(displayHours, id: \.self) { hour in
                                if let cell = getCell(day: dayIndex, hour: hour) {
                                    Button(action: {
                                        selectedCell = cell
                                        HapticManager.shared.impact(style: .light)
                                    }) {
                                        Rectangle()
                                            .fill(cell.color)
                                            .frame(height: 24)
                                            .cornerRadius(4)
                                            .overlay(
                                                selectedCell?.id == cell.id ?
                                                    RoundedRectangle(cornerRadius: 4)
                                                        .stroke(Color.primary, lineWidth: 2) :
                                                    nil
                                            )
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    Rectangle()
                                        .fill(Color.gray.opacity(0.1))
                                        .frame(height: 24)
                                        .cornerRadius(4)
                                }
                            }
                        }
                    }
                }

                // Legend
                HStack(spacing: 16) {
                    Text("Energy Level:")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack(spacing: 4) {
                        ForEach([1.0, 2.5, 3.5, 4.5, 5.5], id: \.self) { level in
                            let dummyCell = HeatmapCell(day: 0, hour: 0, energyLevel: level)
                            Rectangle()
                                .fill(dummyCell.color)
                                .frame(width: 20, height: 12)
                                .cornerRadius(2)
                        }
                    }

                    Text("Low → High")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                // Selected cell info
                if let cell = selectedCell, let energy = cell.energyLevel {
                    Divider()

                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .font(.caption)
                            .foregroundColor(.blue)

                        Text(getCellDescription(cell: cell, energy: energy))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.blue.opacity(0.1))
                    )
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            generateHeatmapData()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) { _, _ in
            generateHeatmapData()
        }
    }

    // MARK: - Helper Methods

    private func hourLabel(_ hour: Int) -> String {
        if hour == 8 { return "8a" }
        if hour == 12 { return "12p" }
        if hour == 16 { return "4p" }
        if hour == 20 { return "8p" }
        return ""
    }

    private func getCell(day: Int, hour: Int) -> HeatmapCell? {
        guard day < heatmapData.count else { return nil }
        let hourIndex = displayHours.firstIndex(of: hour) ?? 0
        guard hourIndex < heatmapData[day].count else { return nil }
        return heatmapData[day][hourIndex]
    }

    private func getCellDescription(cell: HeatmapCell, energy: Double) -> String {
        let dayName = weekdays[cell.day]
        let timeString = String(format: "%d:00", cell.hour)
        let energyString = String(format: "%.1f", energy)

        return "\(dayName) at \(timeString) - Average energy: \(energyString)/6 (\(cell.blockCount) blocks)"
    }

    private func generateHeatmapData() {
        let calendar = Calendar.current
        let endDate = Date()
        guard let startDate = calendar.date(byAdding: .day, value: -timeRangeDays, to: endDate) else { return }

        // Get all blocks in time range with energy feedback
        let allBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= startDate &&
            block.startTime <= endDate &&
            block.status == .completed &&
            block.reportedEnergyLevel != nil
        }
        
        // Apply quality assessment to filter for meaningful data
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: allBlocks)
        
        // Use only quality blocks for heatmap visualization
        // This ensures consistency with goal system baseline requirements
        let qualityBlocks = allBlocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return Int(duration / 60) >= QualityConfiguration.shared.minimumDurationMinutes
        }
        
        AppLogger.debug("Energy Heatmap Data Generation:", category: .goals)
        AppLogger.debug("  Time range: \(timeRangeDays) days", category: .goals)
        AppLogger.debug("  Total blocks with energy: \(allBlocks.count)", category: .goals)
        AppLogger.debug("  Quality blocks (≥\(QualityConfiguration.shared.minimumDurationMinutes) min): \(qualityBlocks.count)", category: .goals)
        AppLogger.debug("  Quality assessment - tier1Eligible: \(qualityAssessment.tier1Eligible)", category: .goals)
        
        let blocks = qualityBlocks

        // Initialize 7x15 grid
        var grid: [[HeatmapCell]] = []
        for day in 0..<7 {
            var row: [HeatmapCell] = []
            for hour in displayHours {
                row.append(HeatmapCell(day: day, hour: hour, energyLevel: nil, blockCount: 0))
            }
            grid.append(row)
        }

        // Populate grid with quality block data
        for block in blocks {
            let weekday = calendar.component(.weekday, from: block.startTime) // 1 = Sunday
            let hour = calendar.component(.hour, from: block.startTime)

            // Convert to Monday = 0 index
            let dayIndex = (weekday == 1) ? 6 : weekday - 2

            guard let hourIndex = displayHours.firstIndex(of: hour),
                  dayIndex >= 0 && dayIndex < 7 else { continue }

            let energyLevel = Double(block.reportedEnergyLevel ?? 0)

            if grid[dayIndex][hourIndex].energyLevel == nil {
                grid[dayIndex][hourIndex].energyLevel = energyLevel
                grid[dayIndex][hourIndex].blockCount = 1
            } else {
                // Average with existing data
                let currentEnergy = grid[dayIndex][hourIndex].energyLevel ?? 0
                let currentCount = grid[dayIndex][hourIndex].blockCount
                let newCount = currentCount + 1
                
                // Break down complex expression for compiler
                let currentTotal = currentEnergy * Double(currentCount)
                let newTotal = currentTotal + energyLevel
                let newAverage = newTotal / Double(newCount)

                grid[dayIndex][hourIndex].energyLevel = newAverage
                grid[dayIndex][hourIndex].blockCount = newCount
            }
        }
        
        AppLogger.debug("Heatmap populated with \(blocks.count) quality blocks", category: .goals)

        heatmapData = grid
    }
}

// MARK: - Learning Stage Context Banner
struct LearningStageContextBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    // Cache stage data to avoid expensive recalculations
    @State private var cachedStageData: StageData?
    @State private var updateWorkItem: DispatchWorkItem?

    var body: some View {
        let stageData = cachedStageData ?? StageData(
            stage: "Loading",
            description: "Calculating your learning stage...",
            color: .gray,
            confidence: 0,
            nextStageInfo: nil
        )
        
        HStack(spacing: 12) {
            Image(systemName: "brain.head.profile")
                .font(.title3)
                .foregroundColor(stageData.color)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Learning Stage: \(stageData.stage)")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text(stageData.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(stageData.confidence)%")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(stageData.color)

                Text("Confidence")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                // Progress to next stage (if not at max)
                if let nextStage = stageData.nextStageInfo {
                    Text("\(nextStage.blocksRemaining) to \(nextStage.stageName)")
                        .font(.caption2)
                        .foregroundColor(stageData.color)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(stageData.color.opacity(0.1))
        .cornerRadius(12)
        .onAppear {
            // Initialize cache on first appearance
            if cachedStageData == nil {
                refreshStageData()
            }
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            // Debounce rapid focus block changes
            debouncedRefreshStageData()
        }
    }

    private func refreshStageData() {
        cachedStageData = calculateLearningStage()
    }

    private func debouncedRefreshStageData() {
        updateWorkItem?.cancel()
        updateWorkItem = DispatchWorkItem {
            DispatchQueue.main.async { [self] in
                self.refreshStageData()
            }
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.5, execute: updateWorkItem!)
    }
    
    private func calculateLearningStage() -> StageData {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
    
        let totalFeedback = completedBlocks.count
        let activeHours = Set(completedBlocks.map { 
            Calendar.current.component(.hour, from: $0.startTime) 
        }).count
        
        // Determine stage and confidence
        let stage: String
        let description: String
        let color: Color
        let confidence: Int
        var nextStageInfo: NextStageInfo? = nil

        if totalFeedback >= 50 && activeHours >= 12 {
            stage = "Expert"
            description = "Comprehensive energy patterns detected"
            color = .green
            confidence = 95
            // At max level - no next stage
        } else if totalFeedback >= 20 && activeHours >= 8 {
            stage = "Advanced"
            description = "Strong patterns emerging across time periods"
            color = .purple
            confidence = 85
            let blocksNeeded = max(0, 50 - totalFeedback)
            nextStageInfo = NextStageInfo(stageName: "Expert", blocksRemaining: blocksNeeded)
        } else if totalFeedback >= 10 && activeHours >= 5 {
            stage = "Intermediate"
            description = "Building reliable energy insights"
            color = .orange
            confidence = 70
            let blocksNeeded = max(0, 20 - totalFeedback)
            nextStageInfo = NextStageInfo(stageName: "Advanced", blocksRemaining: blocksNeeded)
        } else if totalFeedback >= 3 {
            stage = "Beginner"
            description = "Learning your energy patterns"
            color = .blue
            confidence = 50
            let blocksNeeded = max(0, 10 - totalFeedback)
            nextStageInfo = NextStageInfo(stageName: "Intermediate", blocksRemaining: blocksNeeded)
        } else {
            stage = "Newcomer"
            description = "Start tracking to unlock insights"
            color = .gray
            confidence = 25
            let blocksNeeded = max(0, 3 - totalFeedback)
            nextStageInfo = NextStageInfo(stageName: "Beginner", blocksRemaining: blocksNeeded)
        }

        return StageData(
            stage: stage,
            description: description,
            color: color,
            confidence: confidence,
            nextStageInfo: nextStageInfo
        )
    }
}

struct StageData {
    let stage: String
    let description: String
    let color: Color
    let confidence: Int
    let nextStageInfo: NextStageInfo?
}

struct NextStageInfo {
    let stageName: String
    let blocksRemaining: Int
}

// MARK: - Preview
struct EnergyHeatmapCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            EnergyHeatmapCard(timeRangeDays: 7)
                .environmentObject(FocusBlockManager())
        }
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Quality Requirements Banner
struct QualityRequirementsBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        let config = QualityConfiguration.shared
        
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.caption)
                .foregroundColor(qualityAssessment.tier1Eligible ? .emeraldGreen : .orange)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Quality Data Requirements")
                    .font(.caption)
                    .fontWeight(.medium)
                
                Text(qualityAssessment.tier1Eligible ? 
                     "✅ Showing quality data only (≥\(config.minimumDurationMinutes) min blocks)" : 
                     "📊 Need \(config.tier1Requirements.blocks - qualityAssessment.qualityBlocks) more quality blocks (≥\(config.minimumDurationMinutes) min each)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(qualityAssessment.tier1Eligible ? 
                      Color.emeraldGreen.opacity(0.1) : 
                      Color.orange.opacity(0.1))
        )
    }
}
