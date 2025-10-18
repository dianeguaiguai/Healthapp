import SwiftUI

// MARK: - Coach View
struct CoachView: View {
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var selectedSection: CoachSection = .coach
    @State private var currentTime = Date()

    // Fixed 7-day time range (removed 30D/90D options for simplicity)
    private let timeRangeDays = 7

    enum CoachSection: String, CaseIterable {
        case coach = "Coach"
        case energy = "Energy"
        case performance = "Performance"

        var icon: String {
            switch self {
            case .coach: return "brain.head.profile"
            case .energy: return "bolt.fill"
            case .performance: return "chart.line.uptrend.xyaxis"
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                // Header
                VStack(alignment: .leading, spacing: 12) {
                    // Title - single line
                    Text("Your Personal Coach")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    // Subtitle
                    Text("TCM-powered guidance for optimal performance")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    // Section Picker
                    Picker("Coach Section", selection: $selectedSection) {
                        ForEach(CoachSection.allCases, id: \.self) { section in
                            Text(section.rawValue)
                                .tag(section)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .animation(.easeInOut(duration: 0.2), value: selectedSection)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 12)
                .background(Color(UIColor.systemBackground))

                // Content based on selected section
                ScrollView {
                    VStack(spacing: 24) {
                        switch selectedSection {
                        case .coach:
                            coachSection
                        case .energy:
                            energySection
                        case .performance:
                            performanceSection
                        }
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 100) // Account for tab bar
                }
            }
        }
        .background(Color(UIColor.systemBackground))
        .onAppear {
            currentTime = Date()
        }
    }

    // MARK: - Section Views

    private var coachSection: some View {
        Group {
            // Daily Coaching Message
            DailyCoachingMessageCard(
                focusBlockManager: focusBlockManager,
                energyDisplayMode: energyDisplayMode
            )

            // Coaching Insights
            CoachingInsightsCard(
                focusBlockManager: focusBlockManager,
                energyDisplayMode: energyDisplayMode
            )

            // Energy Optimization Tips
            EnergyOptimizationTipsCard(focusBlockManager: focusBlockManager)

            // Coach summary
            Text("Personalized coaching and optimization recommendations")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 24)
        }
    }

    private var energySection: some View {
        Group {
            // Energy Heatmap Card
            EnergyHeatmapCard(timeRangeDays: timeRangeDays)

            // Energy Alignment Score Card
            EnergyAlignmentScoreCard(
                focusBlockManager: focusBlockManager,
                energyDisplayMode: energyDisplayMode,
                timeRangeDays: timeRangeDays
            )

            Text("Analyze your energy patterns and alignment over the past week")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 24)
        }
    }

    private var performanceSection: some View {
        Group {
            // Focus Block Momentum Card
            FocusBlockMomentumCard(
                focusBlockManager: focusBlockManager,
                selectedPeriod: .thisWeek
            )

            // Performance Matrix Card
            PerformanceMatrixCard(timeRangeDays: timeRangeDays)

            Text("Track your focus performance over the past week")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 24)
        }
    }
}


// MARK: - Performance Matrix Chart
struct PerformanceMatrixChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRangeDays: Int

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
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRangeDays, to: Date()) ?? Date()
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


struct ActivityPerformanceChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let selectedPeriod: WeekPeriod
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Activity Completion Rates")
                .font(.caption)
                .foregroundColor(.secondary)
            
            VStack(spacing: 6) {
                ForEach(getActivityPerformanceData(), id: \.activity) { data in
                    ActivityPerformanceRow(
                        activity: data.activity,
                        blockCount: data.blockCount,
                        totalDuration: data.totalDuration,
                        completionRate: data.completionRate
                    )
                }
            }
        }
    }
    
    private func getActivityPerformanceData() -> [ActivityPerformanceData] {
        guard let range = WeekPeriodHelper.getWeekRange(for: selectedPeriod) else { return [] }
        let recentBlocks = focusBlockManager.focusBlocks.filter { 
            $0.startTime >= range.start && $0.startTime < range.end 
        }
        
        var activityData: [FocusBlockManager.FocusBlockType: ActivityPerformanceData] = [:]
        
        // Initialize all activity types
        for activityType in FocusBlockManager.FocusBlockType.allCases {
            activityData[activityType] = ActivityPerformanceData(
                activity: activityType,
                blockCount: 0,
                totalDuration: 0,
                completedBlocks: 0
            )
        }
        
        // Calculate metrics for each activity
        for block in recentBlocks {
            guard let currentData = activityData[block.type] else { continue }
            let actualDuration = block.actualDuration ?? block.duration
            let isCompleted = !block.wasStoppedEarly

            activityData[block.type] = ActivityPerformanceData(
                activity: block.type,
                blockCount: currentData.blockCount + 1,
                totalDuration: currentData.totalDuration + actualDuration,
                completedBlocks: currentData.completedBlocks + (isCompleted ? 1 : 0)
            )
        }
        
        // Convert to array and sort by block count (descending)
        return activityData.values
            .filter { $0.blockCount > 0 } // Only show activities with blocks
            .sorted { $0.blockCount > $1.blockCount }
    }
}

// MARK: - Activity Performance Data
struct ActivityPerformanceData {
    let activity: FocusBlockManager.FocusBlockType
    let blockCount: Int
    let totalDuration: TimeInterval
    let completedBlocks: Int
    
    var completionRate: Double {
        guard blockCount > 0 else { return 0 }
        return Double(completedBlocks) / Double(blockCount) * 100
    }
    
    var formattedDuration: String {
        let hours = Int(totalDuration) / Int(AppConstants.Duration.oneHour)
        let minutes = Int(totalDuration.truncatingRemainder(dividingBy: AppConstants.Duration.oneHour)) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Activity Performance Row
struct ActivityPerformanceRow: View {
    let activity: FocusBlockManager.FocusBlockType
    let blockCount: Int
    let totalDuration: TimeInterval
    let completionRate: Double
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Top row: Activity name, performance bar, and percentage
            HStack(spacing: 8) {
                // Activity icon and name
                HStack(spacing: 6) {
                    Image(systemName: activity.icon)
                        .foregroundColor(activity.color)
                        .font(.caption)
                        .frame(width: 16)
                    
                    Text(activity.rawValue)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(width: 100, alignment: .leading) // Increased from 80 to 100
                
                // Performance bar
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background track
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.secondary.opacity(0.2))
                            .frame(height: 8)
                        
                        // Completion rate bar
                        RoundedRectangle(cornerRadius: 2)
                            .fill(getCompletionColor())
                            .frame(width: geometry.size.width * CGFloat(completionRate / 100), height: 8)
                    }
                }
                .frame(height: 8)
                
                // Completion rate percentage
                Text("\(Int(completionRate))%")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(getCompletionColor())
                    .lineLimit(1)
                    .frame(width: 35, alignment: .trailing) // Increased width and added lineLimit
            }
            
            // Bottom row: Block count and duration details
            HStack(spacing: 8) {
                // Spacer to align with activity name
                Spacer()
                    .frame(width: 22) // Icon width (16) + spacing (6)
                
                // Details (blocks and duration) - now has full width
                Text("(\(blockCount) blocks, \(formatDuration(totalDuration)))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minHeight: 32) // Increased height to accommodate two rows
    }
    
    private func getCompletionColor() -> Color {
        switch completionRate {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(duration)
    }
}

