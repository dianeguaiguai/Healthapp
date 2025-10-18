import Foundation
import Combine
import SwiftUI

// MARK: - Pattern Detector (AI Engine)
/// Analyzes user's focus block data to detect patterns and generate AI insights
class PatternDetector: ObservableObject {
    @Published var insights: [AIInsight] = []
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Main Analysis Function
    
    func analyzePatterns(blocks: [FocusBlockManager.FocusBlock]) -> [AIInsight] {
        var detectedInsights: [AIInsight] = []
        
        // Need minimum data to generate reliable insights
        guard blocks.count >= 5 else {
            return []
        }
        
        // Pattern 1: Activity-Time Mismatch
        if let timingInsight = detectActivityTimingMismatch(blocks) {
            detectedInsights.append(timingInsight)
        }
        
        // Pattern 2: Day-of-Week Performance
        if let dayInsight = detectDayOfWeekPattern(blocks) {
            detectedInsights.append(dayInsight)
        }
        
        // Pattern 3: Overload Detection
        if let overloadInsight = detectOverloadPattern(blocks) {
            detectedInsights.append(overloadInsight)
        }
        
        // Pattern 4: Recovery Gap
        if let recoveryInsight = detectRecoveryGap(blocks) {
            detectedInsights.append(recoveryInsight)
        }
        
        // Sort by confidence (highest first)
        return detectedInsights.sorted { $0.confidence > $1.confidence }
    }
    
    // MARK: - Pattern Detection Methods
    
    // Pattern 1: Activity-Time Mismatch
    private func detectActivityTimingMismatch(_ blocks: [FocusBlockManager.FocusBlock]) -> AIInsight? {
        // Group blocks by activity type
        let blocksByActivity = Dictionary(grouping: blocks) { $0.type }
        
        // Need at least 2 different activity types with multiple blocks each
        let validActivities = blocksByActivity.filter { $0.value.count >= 3 }
        guard validActivities.count >= 2 else { return nil }
        
        // Analyze performance by hour for each activity
        var activityPerformance: [FocusBlockManager.FocusBlockType: [Int: Double]] = [:]
        
        for (activity, activityBlocks) in validActivities {
            var hourPerformance: [Int: [Double]] = [:]
            
            for block in activityBlocks where !block.wasStoppedEarly {
                let hour = Calendar.current.component(.hour, from: block.startTime)
                let performance = Double(block.reportedEnergyLevel ?? 3) // Default to 3 if nil
                
                if hourPerformance[hour] == nil {
                    hourPerformance[hour] = []
                }
                hourPerformance[hour]?.append(performance)
            }
            
            // Calculate average performance per hour
            let avgHourPerformance = hourPerformance.mapValues { values in
                values.reduce(0, +) / Double(values.count)
            }
            
            activityPerformance[activity] = avgHourPerformance
        }
        
        // Find best swap opportunity
        var bestSwap: (activity1: FocusBlockManager.FocusBlockType, activity2: FocusBlockManager.FocusBlockType, hour1: Int, hour2: Int, improvement: Int)? = nil
        var maxImprovement = 0.0
        
        let activities = Array(validActivities.keys)
        for i in 0..<activities.count {
            for j in (i+1)..<activities.count {
                let act1 = activities[i]
                let act2 = activities[j]
                
                if let perf1 = activityPerformance[act1],
                   let perf2 = activityPerformance[act2] {
                    
                    // Find common hours
                    let hours1 = Set(perf1.keys)
                    let hours2 = Set(perf2.keys)
                    let commonHours = hours1.intersection(hours2)
                    
                    for hour in commonHours {
                        if let p1 = perf1[hour], let p2 = perf2[hour] {
                            let improvement = abs(p1 - p2)
                            if improvement > maxImprovement && improvement > 1.0 {
                                maxImprovement = improvement
                                bestSwap = (act1, act2, hour, hour, Int(improvement * 100 / 5))
                            }
                        }
                    }
                }
            }
        }
        
        guard let swap = bestSwap, swap.improvement >= 15 else { return nil }
        
        return AIInsight(
            id: "activity-timing-\(UUID().uuidString.prefix(8))",
            type: .optimization,
            title: "Activity Timing Opportunity",
            explanation: "Your \(swap.activity1.rawValue) and \(swap.activity2.rawValue) blocks show different performance patterns. Swapping their typical times could improve completion by \(swap.improvement)%.",
            expectedImpact: swap.improvement,
            confidence: calculateConfidence(sampleSize: blocks.count),
            dataPoints: blocks.count
        )
    }
    
    // Pattern 2: Day-of-Week Performance
    private func detectDayOfWeekPattern(_ blocks: [FocusBlockManager.FocusBlock]) -> AIInsight? {
        var performanceByDay: [String: [Bool]] = [:]
        var blockCountByDay: [String: Int] = [:]
        
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE" // Full day name
        
        for block in blocks {
            let dayName = dayFormatter.string(from: block.startTime)
            let wasCompleted = !block.wasStoppedEarly
            
            if performanceByDay[dayName] == nil {
                performanceByDay[dayName] = []
                blockCountByDay[dayName] = 0
            }
            
            performanceByDay[dayName]?.append(wasCompleted)
            blockCountByDay[dayName]? += 1
        }
        
        // Calculate completion rate per day
        let completionRates = performanceByDay.mapValues { results in
            let completed = results.filter { $0 }.count
            return Double(completed) / Double(results.count)
        }
        
        guard let worstDay = completionRates.min(by: { $0.value < $1.value }),
              let bestDay = completionRates.max(by: { $0.value < $1.value }),
              completionRates.count >= 3 else {
            return nil
        }
        
        let difference = bestDay.value - worstDay.value
        
        // Only report if significant (>25% difference)
        guard difference > 0.25 else { return nil }
        
        let avgBlocksWorst = blockCountByDay[worstDay.key] ?? 0
        let avgBlocksBest = blockCountByDay[bestDay.key] ?? 0
        
        let explanation: String
        if avgBlocksWorst > avgBlocksBest {
            explanation = "Your \(worstDay.key) completion rate is \(Int(difference * 100))% lower than \(bestDay.key). Pattern: You schedule \(avgBlocksWorst) blocks on \(worstDay.key) vs \(avgBlocksBest) on \(bestDay.key). Consider spreading the load more evenly."
        } else {
            explanation = "Your \(worstDay.key) completion rate is \(Int(difference * 100))% lower than \(bestDay.key). This pattern suggests \(worstDay.key) may have external factors affecting your focus. Consider scheduling lighter workload on this day."
        }
        
        return AIInsight(
            id: "day-pattern-\(UUID().uuidString.prefix(8))",
            type: .pattern,
            title: "\(worstDay.key) Performance Pattern",
            explanation: explanation,
            expectedImpact: Int(difference * 50), // Conservative estimate
            confidence: calculateConfidence(sampleSize: blocks.count),
            dataPoints: blocks.count
        )
    }
    
    // Pattern 3: Overload Detection
    private func detectOverloadPattern(_ blocks: [FocusBlockManager.FocusBlock]) -> AIInsight? {
        let calendar = Calendar.current
        
        // Group blocks by day
        let blocksByDay = Dictionary(grouping: blocks) { block in
            calendar.startOfDay(for: block.startTime)
        }
        
        // Find days with 5+ blocks
        let overloadDays = blocksByDay.filter { $0.value.count >= 5 }
        guard !overloadDays.isEmpty else { return nil }
        
        // Calculate completion rates
        let overloadBlocks = overloadDays.values.flatMap { $0 }
        let normalBlocks = blocksByDay.filter { $0.value.count < 5 }.values.flatMap { $0 }
        
        guard !normalBlocks.isEmpty else { return nil }
        
        let overloadCompletion = calculateCompletionRate(overloadBlocks)
        let normalCompletion = calculateCompletionRate(normalBlocks)
        
        let difference = normalCompletion - overloadCompletion
        
        // Only report if overload days have significantly lower completion
        guard difference > 0.15 else { return nil }
        
        return AIInsight(
            id: "overload-\(UUID().uuidString.prefix(8))",
            type: .warning,
            title: "Overload Pattern Detected",
            explanation: "Days with 5+ blocks have \(Int(overloadCompletion * 100))% completion vs \(Int(normalCompletion * 100))% on lighter days. Consider limiting to 3-4 blocks per day for better completion rates.",
            expectedImpact: Int(difference * 100),
            confidence: 0.88,
            dataPoints: overloadBlocks.count
        )
    }
    
    // Pattern 4: Recovery Gap Detection
    private func detectRecoveryGap(_ blocks: [FocusBlockManager.FocusBlock]) -> AIInsight? {
        
        // Find intensive blocks (Deep Work, Admin, etc.)
        let intensiveBlocks = blocks.filter { block in
            block.type.rawValue == "Deep Work" || block.type.rawValue == "Admin"
        }.sorted { $0.startTime < $1.startTime }
        
        guard intensiveBlocks.count >= 5 else { return nil }
        
        // Check for recovery blocks after intensive sessions
        var intensiveSessionsWithoutRecovery = 0
        var totalIntensiveSessions = 0
        
        for i in 0..<intensiveBlocks.count - 1 {
            let currentBlock = intensiveBlocks[i]
            let nextBlock = intensiveBlocks[i + 1]
            
            let timeBetween = nextBlock.startTime.timeIntervalSince(currentBlock.endTime)
            let hoursBetween = timeBetween / 3600
            
            // If less than 2 hours between intensive blocks
            if hoursBetween < 2 {
                totalIntensiveSessions += 1
                
                // Check if there's a recovery block in between
                let hasRecoveryBetween = blocks.contains { block in
                    block.type.rawValue == "Recovery" &&
                    block.startTime > currentBlock.endTime &&
                    block.startTime < nextBlock.startTime
                }
                
                if !hasRecoveryBetween {
                    intensiveSessionsWithoutRecovery += 1
                }
            }
        }
        
        guard totalIntensiveSessions >= 3 else { return nil }
        
        let recoveryGapRate = Double(intensiveSessionsWithoutRecovery) / Double(totalIntensiveSessions)
        
        // Only report if significant gap (>60%)
        guard recoveryGapRate > 0.6 else { return nil }
        
        return AIInsight(
            id: "recovery-gap-\(UUID().uuidString.prefix(8))",
            type: .warning,
            title: "Recovery Gap Detected",
            explanation: "\(Int(recoveryGapRate * 100))% of your intensive work sessions are back-to-back without recovery blocks. Adding 15-30 min recovery periods between intensive sessions can prevent energy crashes.",
            expectedImpact: 20,
            confidence: 0.75,
            dataPoints: totalIntensiveSessions
        )
    }
    
    // MARK: - Helper Methods
    
    private func calculateCompletionRate(_ blocks: [FocusBlockManager.FocusBlock]) -> Double {
        guard !blocks.isEmpty else { return 0.0 }
        let completed = blocks.filter { !$0.wasStoppedEarly }.count
        return Double(completed) / Double(blocks.count)
    }
    
    private func calculateConfidence(sampleSize: Int) -> Double {
        switch sampleSize {
        case 30...: return 0.92
        case 20..<30: return 0.85
        case 15..<20: return 0.75
        case 10..<15: return 0.65
        case 5..<10: return 0.50
        default: return 0.35
        }
    }
    
    // MARK: - Public Helper Methods
    
    func getTopInsight() -> AIInsight? {
        return insights.first
    }
    
    func getOtherInsights() -> [AIInsight] {
        guard insights.count > 1 else { return [] }
        return Array(insights.dropFirst())
    }
    
    func hasMoreInsights() -> Bool {
        return insights.count > 1
    }
}

