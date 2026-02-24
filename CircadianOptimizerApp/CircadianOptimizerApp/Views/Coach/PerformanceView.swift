import Foundation
import SwiftUI

struct PerformanceView: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @State private var selectedTimeRange: TimeRange = .week

    enum TimeRange: String, CaseIterable {
        case day = "Today"
        case week = "This Week"
        case month = "This Month"
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Performance Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Track your energy patterns and optimize your productivity")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Overall Performance Score
                VStack(alignment: .leading, spacing: 16) {
                    Text("Overall Performance")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                                VStack(spacing: 24) {
                                    // Time Range Selector (positioned as top-right legend)
                                    HStack {
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 8) {
                                            Text("Time Range")
                                                .font(.caption)
                                                .fontWeight(.medium)
                                                .foregroundColor(.secondary)

                                            HStack(spacing: 6) {
                                                ForEach(TimeRange.allCases, id: \.self) { range in
                                                    Button(action: {
                                                        selectedTimeRange = range
                                                    }) {
                                                        Text(range.rawValue)
                                                            .font(.caption2)
                                                            .fontWeight(.medium)
                                                            .foregroundColor(selectedTimeRange == range ? .white : .primary)
                                                            .padding(.horizontal, 10)
                                                            .padding(.vertical, 4)
                                                            .background(
                                                                RoundedRectangle(cornerRadius: 4)
                                                                    .fill(selectedTimeRange == range ? Color.primaryRed : Color.clear)
                                                            )
                                                            .overlay(
                                                                RoundedRectangle(cornerRadius: 4)
                                                                    .stroke(Color.primaryRed, lineWidth: 1)
                                                            )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    
                                    HStack(alignment: .top, spacing: 16) {
                                        // Current Score section
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Current Score")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                                .textCase(.uppercase)
                                                .tracking(0.5)

                                            Text("\(Int(getOverallPerformanceScore()))%")
                                                .font(.title2)
                                                .fontWeight(.bold)
                                                .foregroundColor(getPerformanceColor(getOverallPerformanceScore()))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                        // Trend section
                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text("Trend")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                                .textCase(.uppercase)
                                                .tracking(0.5)

                                            HStack(spacing: 3) {
                                                Image(systemName: getTrendIcon())
                                                    .foregroundColor(getTrendColor())
                                                    .font(.caption2)
                                                Text(getTrendText())
                                                    .font(.subheadline)
                                                    .fontWeight(.bold)
                                                    .foregroundColor(getTrendColor())
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                            
                            // Performance breakdown by activity
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Activity Performance")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                
                                ForEach(getSortedActivitiesByPerformance(), id: \.self) { activity in
                                    HStack(alignment: .top, spacing: 12) {
                                        // Icon with fixed width for alignment
                                        Image(systemName: activity.icon)
                                            .foregroundColor(.primaryRed)
                                            .frame(width: 24, height: 24)
                                        
                                        // Activity name and time with consistent spacing
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(activity.rawValue)
                                                .font(.body)
                                                .fontWeight(.medium)
                                                .foregroundColor(.primary)
                                            
                                            let timeData = getTotalHoursForActivity(activity)
                                            Text("\(timeData.hours) hr \(timeData.minutes) min")
                                                .font(.subheadline)
                                                .fontWeight(.semibold)
                                                .foregroundColor(getPerformanceColor(getActivityPerformanceScore(activity)))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        
                                        // Performance score with semi-transparent text box
                                        let score = getActivityPerformanceScore(activity)
                                        if score < 0 {
                                            // No focus blocks - show blank
                                            Text("—")
                                                .font(.body)
                                                .fontWeight(.bold)
                                                .foregroundColor(.gray.opacity(0.5))
                                                .frame(width: 60, alignment: .trailing)
                                        } else {
                                            Text("\(Int(score))%")
                                                .font(.body)
                                                .fontWeight(.bold)
                                                .foregroundColor(getPerformanceColor(score))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(getPerformanceColor(score).opacity(0.2))
                                                .cornerRadius(6)
                                                .frame(width: 60, alignment: .trailing)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .padding(20)
                    }
                    .padding(.horizontal, 24)
                }


                // Energy Level Analysis
                VStack(alignment: .leading, spacing: 16) {
                    Text("Energy Level Analysis")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        EnergyPerformanceChart(
                            timeRange: selectedTimeRange,
                            focusBlockManager: focusBlockManager
                        )
                        .padding(20)
                    }
                    .padding(.horizontal, 24)
                }

                // Performance Insights
                VStack(alignment: .leading, spacing: 16) {
                    Text("Performance Insights")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(alignment: .leading, spacing: 20) {
                            // Header with cute styling
                            HStack(spacing: 12) {
                                Text("💡")
                                    .font(.title2)
                                
                                Text("Optimization Tips")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                            }
                            
                            // Tips with better typography
                            VStack(alignment: .leading, spacing: 16) {
                                TipRow(icon: "🧠", text: "Schedule deep work during your peak energy hours")
                                TipRow(icon: "☕", text: "Take breaks during low energy periods")
                                TipRow(icon: "🏃‍♂️", text: "Align physical activities with high energy times")
                                TipRow(icon: "📋", text: "Use recovery periods for administrative tasks")
                            }
                        }
                        .padding(24)
                    }
                    .padding(.horizontal, 24)
                }

                Spacer(minLength: 100)
            }
        }
    }
    
    // MARK: - Performance Calculations
    
    private func getSortedActivitiesByPerformance() -> [FocusBlockType] {
        let activities = FocusBlockType.allCases
        return activities.sorted { activity1, activity2 in
            let score1 = getActivityPerformanceScore(activity1)
            let score2 = getActivityPerformanceScore(activity2)
            
            // Handle cases where no focus blocks exist (score = -1)
            if score1 < 0 && score2 < 0 {
                return activity1.rawValue < activity2.rawValue // Alphabetical if both have no data
            } else if score1 < 0 {
                return false // Put activities with no data at the end
            } else if score2 < 0 {
                return true // Put activities with no data at the end
            } else {
                return score1 > score2 // Sort by performance score (high to low)
            }
        }
    }
    
    private func getOverallPerformanceScore() -> Double {
        let allBlocks = getFilteredFocusBlocks()
        #if DEBUG
        AppLogger.debug("getOverallPerformanceScore called with \(allBlocks.count) blocks", category: .performance)
        #endif
        guard !allBlocks.isEmpty else { return 0 }
        
        let totalScore = allBlocks.reduce(0.0) { total, block in
            // Check if user has provided feedback for this block
            if let reportedEnergy = block.reportedEnergyLevel {
                // Use actual user feedback (convert 1-5 scale to percentage)
                // 1 = 20%, 2 = 40%, 3 = 60%, 4 = 80%, 5 = 100%
                let performanceScore = (Double(reportedEnergy) / 5.0) * 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ?
                    (block.actualDuration ?? block.duration) / block.duration : 1.0

                #if DEBUG
                AppLogger.debug("Performance calculation for \(block.title) (ID: \(block.id.uuidString.prefix(8))):", category: .performance)
                AppLogger.debug("Reported energy: \(reportedEnergy)", category: .performance)
                AppLogger.debug("Performance score: \(performanceScore)", category: .performance)
                AppLogger.debug("Was stopped early: \(block.wasStoppedEarly)", category: .performance)
                AppLogger.debug("Original duration: \(block.duration)", category: .performance)
                AppLogger.debug("Actual duration: \(block.actualDuration ?? 0)", category: .performance)
                AppLogger.debug("Duration factor: \(durationFactor)", category: .performance)
                AppLogger.debug("Final score: \(performanceScore * durationFactor)", category: .performance)
                #endif

                return total + (performanceScore * durationFactor)
            } else {
                // Fall back to theoretical calculation
                let hour = Calendar.current.component(.hour, from: block.startTime)
                let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour)
                let activityType = ActivityTypeMapper.activityType(for: block.type)
                let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (compatibility * 100 * durationFactor)
            }
        }
        
        return totalScore / Double(allBlocks.count)
    }
    
    private func getActivityPerformanceScore(_ activity: FocusBlockType) -> Double {
        let filteredBlocks = getFilteredFocusBlocks()
        let activityBlocks = filteredBlocks.filter { $0.type == activity }
        guard !activityBlocks.isEmpty else { return -1 } // Return -1 to indicate no blocks
        
        // Use actual user feedback if available, otherwise calculate theoretical performance
        let totalScore = activityBlocks.reduce(0.0) { total, block in
            // Check if user has provided feedback for this block
            if let reportedEnergy = block.reportedEnergyLevel {
                // Use actual user feedback (convert 1-5 scale to percentage)
                // 1 = 20%, 2 = 40%, 3 = 60%, 4 = 80%, 5 = 100%
                let performanceScore = (Double(reportedEnergy) / 5.0) * 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (performanceScore * durationFactor)
            } else {
                // Fall back to theoretical calculation
                let hour = Calendar.current.component(.hour, from: block.startTime)
                let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour)
                let activityType = ActivityTypeMapper.activityType(for: block.type)
                let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (compatibility * 100 * durationFactor)
            }
        }
        
        return totalScore / Double(activityBlocks.count)
    }
    
    private func getPeakPerformanceHours() -> [(hour: Int, energyLevel: String, performanceScore: Double)] {
        var hourScores: [(hour: Int, energyLevel: String, performanceScore: Double)] = []
        let filteredBlocks = getFilteredFocusBlocks()
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
            
            // Calculate performance based on actual focus blocks at this hour
            let blocksAtHour = filteredBlocks.filter { 
                Calendar.current.component(.hour, from: $0.startTime) == hour 
            }
            
            if blocksAtHour.isEmpty {
                // If no blocks at this hour, calculate theoretical performance
                let activityTypes = FocusBlockType.allCases
                let totalScore = activityTypes.reduce(0.0) { total, activity in
                    let activityType = ActivityTypeMapper.activityType(for: activity)
                    let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                    return total + (compatibility * 100)
                }
                let averageScore = totalScore / Double(activityTypes.count)
                hourScores.append((hour: hour, energyLevel: energyLevel, performanceScore: averageScore))
            } else {
                // Calculate actual performance from focus blocks
                let totalScore = blocksAtHour.reduce(0.0) { total, block in
                    let activityType = ActivityTypeMapper.activityType(for: block.type)
                    let requirement = ScheduleView.getActivityEnergyRequirementStatic(activityType)
                    let compatibility = max(0.0, 1.0 - abs(energyScore - requirement) / 5.0)
                    return total + (compatibility * 100)
                }
                let averageScore = totalScore / Double(blocksAtHour.count)
                hourScores.append((hour: hour, energyLevel: energyLevel, performanceScore: averageScore))
            }
        }
        
        // Return top 5 hours with actual performance data
        return hourScores.sorted { $0.performanceScore > $1.performanceScore }.prefix(5).map { $0 }
    }
    
    private func getTotalHoursForActivity(_ activity: FocusBlockType) -> (hours: Int, minutes: Int) {
        let filteredBlocks = getFilteredFocusBlocks()
        let activityBlocks = filteredBlocks.filter { $0.type == activity }
        let totalMinutes = activityBlocks.reduce(0.0) { total, block in
            // Use actual duration if the block was stopped early, otherwise use planned duration
            let duration = block.wasStoppedEarly ? (block.actualDuration ?? block.duration) : block.duration
            return total + duration / 60.0 // Convert seconds to minutes
        }
        let hours = Int(totalMinutes) / 60
        let minutes = Int(totalMinutes) % 60
        return (hours: hours, minutes: minutes)
    }
    
    private func getFilteredFocusBlocks() -> [FocusBlock] {
        let calendar = Calendar.current
        let now = Date()

        #if DEBUG
        AppLogger.debug("PerformanceView.getFilteredFocusBlocks() called with timeRange: \(selectedTimeRange)", category: .performance)
        AppLogger.debug("Total focus blocks in manager: \(focusBlockManager.focusBlocks.count)", category: .performance)
        #endif

        switch selectedTimeRange {
        case .day:
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfDay && block.startTime < endOfDay
            }
            #if DEBUG
            AppLogger.debug("Day filter: \(filtered.count) blocks", category: .performance)
            for block in filtered {
                AppLogger.debug("\(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)", category: .performance)
            }
            #endif
            return filtered
        case .week:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let endOfWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfWeek) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfWeek && block.startTime < endOfWeek
            }
            #if DEBUG
            AppLogger.debug("Week filter: \(filtered.count) blocks", category: .performance)
            for block in filtered {
                AppLogger.debug("\(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)", category: .performance)
            }
            #endif
            return filtered
        case .month:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let endOfMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfMonth && block.startTime < endOfMonth
            }
            #if DEBUG
            AppLogger.debug("Month filter: \(filtered.count) blocks", category: .performance)
            for block in filtered {
                AppLogger.debug("\(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)", category: .performance)
            }
            #endif
            return filtered
        }
    }
    
    private func getPerformanceColor(_ score: Double) -> Color {
        // Handle case where no focus blocks exist (score = -1)
        if score < 0 {
            return .gray.opacity(0.5)         // Light grey for no data
        }
        
        // Use same color system as PerformanceBadge in focus block suggestions
        if score >= 80 { return .red }        // Peak Performance (≥80%)
        if score >= 60 { return .orange }     // High Performance (≥60%)
        return .blue                          // Low Performance (<60%)
    }
    
    private func getPerformanceLevel(_ score: Double) -> String {
        // Handle case where no focus blocks exist (score = -1)
        if score < 0 {
            return "No Data"
        }
        
        // Map performance scores to levels (similar to energy levels but for performance)
        if score >= 80 { return "High" }           // Peak Performance
        if score >= 60 { return "Medium-High" }    // High Performance  
        if score >= 40 { return "Medium" }         // Moderate Performance
        if score >= 20 { return "Medium-Low" }     // Low Performance
        return "Low"                               // Very Low Performance
    }
    
    // MARK: - Trend Calculation
    
    private func getTrendText() -> String {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return "0%"
        } else if difference > 0 {
            return "+\(Int(difference))%"
        } else {
            return "\(Int(difference))%"
        }
    }
    
    private func getTrendIcon() -> String {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return "minus"
        } else if difference > 0 {
            return "arrow.up.right"
        } else {
            return "arrow.down.right"
        }
    }
    
    private func getTrendColor() -> Color {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return .secondary
        } else if difference > 0 {
            return .red            // Peak Energy (75-100%)
        } else {
            return .blue           // Low Energy (0-25%)
        }
    }
    
    private func getPreviousPeriodPerformanceScore() -> Double {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedTimeRange {
        case .day:
            // Compare with yesterday
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
            let startOfYesterday = calendar.startOfDay(for: yesterday)
            let endOfYesterday = calendar.date(byAdding: .day, value: 1, to: startOfYesterday) ?? now
            let yesterdayBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfYesterday && block.startTime < endOfYesterday
            }
            return calculatePerformanceScore(for: yesterdayBlocks)
            
        case .week:
            // Compare with previous week
            let previousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: now) ?? now
            let startOfPreviousWeek = calendar.dateInterval(of: .weekOfYear, for: previousWeek)?.start ?? now
            let endOfPreviousWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfPreviousWeek) ?? now
            let previousWeekBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfPreviousWeek && block.startTime < endOfPreviousWeek
            }
            return calculatePerformanceScore(for: previousWeekBlocks)
            
        case .month:
            // Compare with previous month
            let previousMonth = calendar.date(byAdding: .month, value: -1, to: now) ?? now
            let startOfPreviousMonth = calendar.dateInterval(of: .month, for: previousMonth)?.start ?? now
            let endOfPreviousMonth = calendar.date(byAdding: .month, value: 1, to: startOfPreviousMonth) ?? now
            let previousMonthBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfPreviousMonth && block.startTime < endOfPreviousMonth
            }
            return calculatePerformanceScore(for: previousMonthBlocks)
        }
    }
    
    private func calculatePerformanceScore(for blocks: [FocusBlock]) -> Double {
        guard !blocks.isEmpty else { return 0 }
        
        let totalScore = blocks.reduce(0.0) { total, block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour)
            let activityType = ActivityTypeMapper.activityType(for: block.type)
            let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
            return total + (compatibility * 100)
        }
        
        return totalScore / Double(blocks.count)
    }
    
    // MARK: - Energy Level Color Coding
    
    private func getEnergyLevelColor(_ energyLevel: String) -> Color {
        switch energyLevel.lowercased() {
        case "high":
            return .red            // Peak Energy (75-100%)
        case "medium-high":
            return .orange         // High Energy (50-75%)
        case "medium":
            return .green           // Moderate (25-50%)
        case "medium-low":
            return .blue            // Low Energy (0-25%)
        case "low":
            return .blue            // Low Energy (0-25%)
        default:
            return .secondary
        }
    }
}
