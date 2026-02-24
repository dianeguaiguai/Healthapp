import SwiftUI
import Foundation

// MARK: - Recovery Analytics Service
//
// Provides insights and analytics about recovery patterns and effectiveness

class RecoveryAnalyticsService: ObservableObject {
    let recoveryTrackingService: RecoveryTrackingService
    let focusBlockManager: FocusBlockManager

    @Published var insights: [RecoveryInsight] = []
    @Published var weeklyReport: WeeklyRecoveryReport?

    init(recoveryTrackingService: RecoveryTrackingService, focusBlockManager: FocusBlockManager) {
        self.recoveryTrackingService = recoveryTrackingService
        self.focusBlockManager = focusBlockManager
        generateInsights()
    }

    // MARK: - Insight Generation

    /// Generate actionable insights about user's recovery patterns
    func generateInsights() {
        var newInsights: [RecoveryInsight] = []

        // 1. Recovery effectiveness insights
        newInsights.append(contentsOf: generateEffectivenessInsights())

        // 2. Recovery timing insights
        newInsights.append(contentsOf: generateTimingInsights())

        // 3. Recovery activity insights
        newInsights.append(contentsOf: generateActivityInsights())

        // 4. Recovery frequency insights
        newInsights.append(contentsOf: generateFrequencyInsights())

        // Sort by importance and recency
        let sortedInsights = newInsights.sorted { lhs, rhs in
            if lhs.importance != rhs.importance {
                return lhs.importance > rhs.importance
            }
            return lhs.generatedAt > rhs.generatedAt
        }

        // Update @Published property on main thread to avoid view update conflicts
        DispatchQueue.main.async {
            self.insights = sortedInsights
        }

        AppLogger.info("Generated \(sortedInsights.count) recovery insights", category: .recovery)
    }

    private func generateEffectivenessInsights() -> [RecoveryInsight] {
        var insights: [RecoveryInsight] = []

        for triggerType in RecoveryTriggerType.allCases {
            let stats = recoveryTrackingService.getRecoveryEffectiveness(for: triggerType, timeframe: 14 * 24 * 3600) // Last 2 weeks

            if stats.totalSuggestions >= 3 {
                // Low acceptance rate insight
                if stats.acceptanceRate < 0.3 {
                    insights.append(RecoveryInsight(
                        type: .lowAcceptance,
                        triggerType: triggerType,
                        title: "\(triggerType.rawValue) Suggestions Often Ignored",
                        message: "You've dismissed \(Int(stats.dismissalRate * 100))% of \(triggerType.rawValue.lowercased()) suggestions recently. Consider adjusting the timing or type of activities suggested.",
                        importance: .high,
                        actionable: true,
                        metrics: [
                            "Acceptance Rate": "\(Int(stats.acceptanceRate * 100))%",
                            "Total Suggestions": "\(stats.totalSuggestions)",
                            "Dismissal Rate": "\(Int(stats.dismissalRate * 100))%"
                        ]
                    ))
                }

                // High effectiveness insight
                if stats.averageEffectiveness >= 4.0 && stats.completionRate >= 0.7 {
                    insights.append(RecoveryInsight(
                        type: .highEffectiveness,
                        triggerType: triggerType,
                        title: "\(triggerType.rawValue) Working Great",
                        message: "Your \(triggerType.rawValue.lowercased()) sessions average \(String(format: "%.1f", stats.averageEffectiveness)) stars and you complete \(Int(stats.completionRate * 100))% of them. Keep it up!",
                        importance: .medium,
                        actionable: false,
                        metrics: [
                            "Average Rating": "\(String(format: "%.1f", stats.averageEffectiveness))/5",
                            "Completion Rate": "\(Int(stats.completionRate * 100))%"
                        ]
                    ))
                }

                // Low completion rate insight
                if stats.acceptanceRate > 0.5 && stats.completionRate < 0.4 {
                    insights.append(RecoveryInsight(
                        type: .lowCompletion,
                        triggerType: triggerType,
                        title: "Starting but Not Finishing \(triggerType.rawValue)",
                        message: "You start \(Int(stats.acceptanceRate * 100))% of \(triggerType.rawValue.lowercased()) sessions but only complete \(Int(stats.completionRate * 100))%. Try shorter durations or different activities.",
                        importance: .high,
                        actionable: true,
                        metrics: [
                            "Start Rate": "\(Int(stats.acceptanceRate * 100))%",
                            "Completion Rate": "\(Int(stats.completionRate * 100))%"
                        ]
                    ))
                }
            }
        }

        return insights
    }

    private func generateTimingInsights() -> [RecoveryInsight] {
        var insights: [RecoveryInsight] = []

        // Analyze recovery session timing patterns
        let completedSessions = recoveryTrackingService.recoveryHistory.filter { $0.userResponse == .completed }

        if completedSessions.count >= 5 {
            // Find optimal recovery times by analyzing hour of day
            var hourlyEffectiveness: [Int: (totalRating: Double, count: Int)] = [:]

            for session in completedSessions {
                let hour = Calendar.current.component(.hour, from: session.actualStartTime ?? session.suggestedAt)
                let rating = Double(session.effectivenessRating ?? 3)

                if hourlyEffectiveness[hour] != nil {
                    hourlyEffectiveness[hour]!.totalRating += rating
                    hourlyEffectiveness[hour]!.count += 1
                } else {
                    hourlyEffectiveness[hour] = (totalRating: rating, count: 1)
                }
            }

            // Find best and worst hours
            let hourlyAverages = hourlyEffectiveness.mapValues { $0.totalRating / Double($0.count) }
            if let bestHour = hourlyAverages.max(by: { $0.value < $1.value }),
               let worstHour = hourlyAverages.min(by: { $0.value < $1.value }),
               bestHour.value > worstHour.value + 0.5 {

                insights.append(RecoveryInsight(
                    type: .optimalTiming,
                    triggerType: nil,
                    title: "Best Recovery Time: \(bestHour.key):00",
                    message: "Your recovery sessions at \(bestHour.key):00 average \(String(format: "%.1f", bestHour.value)) stars vs \(String(format: "%.1f", worstHour.value)) at \(worstHour.key):00. Consider scheduling more recovery around \(bestHour.key):00.",
                    importance: .medium,
                    actionable: true,
                    metrics: [
                        "Best Hour": "\(bestHour.key):00 (\(String(format: "%.1f", bestHour.value)) stars)",
                        "Sessions Analyzed": "\(completedSessions.count)"
                    ]
                ))
            }
        }

        return insights
    }

    private func generateActivityInsights() -> [RecoveryInsight] {
        var insights: [RecoveryInsight] = []

        // Analyze which activities work best for each trigger type
        for triggerType in RecoveryTriggerType.allCases {
            let triggerSessions = recoveryTrackingService.recoveryHistory.filter {
                $0.triggerType == triggerType &&
                $0.userResponse == .completed &&
                $0.selectedActivity != nil &&
                $0.effectivenessRating != nil
            }

            if triggerSessions.count >= 3 {
                // Find most and least effective activities
                var activityRatings: [String: [Int]] = [:]

                for session in triggerSessions {
                    let activityName = session.selectedActivity!.name
                    let rating = session.effectivenessRating!

                    if activityRatings[activityName] != nil {
                        activityRatings[activityName]!.append(rating)
                    } else {
                        activityRatings[activityName] = [rating]
                    }
                }

                let activityAverages = activityRatings.mapValues { ratings in
                    Double(ratings.reduce(0, +)) / Double(ratings.count)
                }

                if let bestActivity = activityAverages.max(by: { $0.value < $1.value }),
                   bestActivity.value >= 4.0 {

                    insights.append(RecoveryInsight(
                        type: .effectiveActivity,
                        triggerType: triggerType,
                        title: "\(bestActivity.key) Works Best for \(triggerType.rawValue)",
                        message: "\(bestActivity.key) averages \(String(format: "%.1f", bestActivity.value)) stars for \(triggerType.rawValue.lowercased()). We'll prioritize this activity in future suggestions.",
                        importance: .low,
                        actionable: false,
                        metrics: [
                            "Activity": bestActivity.key,
                            "Average Rating": "\(String(format: "%.1f", bestActivity.value))/5",
                            "Sessions": "\(activityRatings[bestActivity.key]?.count ?? 0)"
                        ]
                    ))
                }
            }
        }

        return insights
    }

    private func generateFrequencyInsights() -> [RecoveryInsight] {
        var insights: [RecoveryInsight] = []

        // Analyze if user is getting enough recovery
        let lastWeek = Date().addingTimeInterval(-7 * 24 * 3600)
        let recentRecoveryBlocks = focusBlockManager.getRecentFocusBlocks(since: lastWeek).filter { $0.type == .recovery }
        let recentWorkBlocks = focusBlockManager.getRecentFocusBlocks(since: lastWeek).filter { $0.type != .recovery }

        if recentWorkBlocks.count > 0 {
            let totalWorkTime = recentWorkBlocks.reduce(0) { $0 + ($1.actualDuration ?? $1.duration) }
            let totalRecoveryTime = recentRecoveryBlocks.reduce(0) { $0 + ($1.actualDuration ?? $1.duration) }

            let workToRecoveryRatio = totalWorkTime / max(totalRecoveryTime, 1)
            let workHours = totalWorkTime / 3600
            let recoveryHours = totalRecoveryTime / 3600

            // If working much more than recovering
            if workToRecoveryRatio > 10 && workHours > 5 {
                insights.append(RecoveryInsight(
                    type: .insufficientRecovery,
                    triggerType: nil,
                    title: "Consider More Recovery Time",
                    message: "This week you focused for \(String(format: "%.1f", workHours)) hours but only recovered for \(String(format: "%.1f", recoveryHours)) hours. Consider taking more breaks to maintain peak performance.",
                    importance: .high,
                    actionable: true,
                    metrics: [
                        "Work Time": "\(String(format: "%.1f", workHours)) hours",
                        "Recovery Time": "\(String(format: "%.1f", recoveryHours)) hours",
                        "Ratio": "\(String(format: "%.1f", workToRecoveryRatio)):1"
                    ]
                ))
            }

            // If recovering well
            if workToRecoveryRatio >= 4 && workToRecoveryRatio <= 8 && recoveryHours >= 1 {
                insights.append(RecoveryInsight(
                    type: .balancedRecovery,
                    triggerType: nil,
                    title: "Great Work-Recovery Balance",
                    message: "You're maintaining a healthy balance with \(String(format: "%.1f", workHours)) hours of focus and \(String(format: "%.1f", recoveryHours)) hours of recovery this week.",
                    importance: .low,
                    actionable: false,
                    metrics: [
                        "Work Time": "\(String(format: "%.1f", workHours)) hours",
                        "Recovery Time": "\(String(format: "%.1f", recoveryHours)) hours",
                        "Balance": "Optimal"
                    ]
                ))
            }
        }

        return insights
    }

    // MARK: - Weekly Reports

    /// Generate comprehensive weekly recovery report
    func generateWeeklyReport() -> WeeklyRecoveryReport {
        let weekAgo = Date().addingTimeInterval(-7 * 24 * 3600)

        // Get all recovery-related data for the week
        let weeklyHistory = recoveryTrackingService.recoveryHistory.filter { $0.suggestedAt >= weekAgo }
        let weeklyRecoveryBlocks = focusBlockManager.getRecentFocusBlocks(since: weekAgo).filter { $0.type == .recovery }
        let weeklyWorkBlocks = focusBlockManager.getRecentFocusBlocks(since: weekAgo).filter { $0.type != .recovery }

        // Calculate statistics
        let totalSuggestions = weeklyHistory.count
        let acceptedSuggestions = weeklyHistory.filter { $0.userResponse == .started || $0.userResponse == .completed }.count
        let completedSessions = weeklyHistory.filter { $0.userResponse == .completed }.count

        let totalWorkTime = weeklyWorkBlocks.reduce(0) { $0 + ($1.actualDuration ?? $1.duration) }
        let totalRecoveryTime = weeklyRecoveryBlocks.reduce(0) { $0 + ($1.actualDuration ?? $1.duration) }

        let averageEffectiveness = weeklyHistory.compactMap { $0.effectivenessRating }.reduce(0, +) /
            max(1, weeklyHistory.compactMap { $0.effectivenessRating }.count)

        // Find most used recovery activity
        let activityCounts = weeklyHistory.compactMap { $0.selectedActivity?.name }
            .reduce(into: [:]) { counts, activity in
                counts[activity, default: 0] += 1
            }
        let topActivity = activityCounts.max(by: { $0.value < $1.value })

        // Calculate stress level (high work:recovery ratio = higher stress)
        let stressLevel: StressLevel
        let workToRecoveryRatio = totalWorkTime / max(totalRecoveryTime, 1)
        switch workToRecoveryRatio {
        case 0..<4: stressLevel = .low
        case 4..<8: stressLevel = .moderate
        case 8..<12: stressLevel = .high
        default: stressLevel = .veryHigh
        }

        let report = WeeklyRecoveryReport(
            weekStarting: Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? weekAgo,
            totalSuggestions: totalSuggestions,
            acceptanceRate: totalSuggestions > 0 ? Double(acceptedSuggestions) / Double(totalSuggestions) : 0,
            completionRate: acceptedSuggestions > 0 ? Double(completedSessions) / Double(acceptedSuggestions) : 0,
            averageEffectiveness: Double(averageEffectiveness),
            totalWorkTime: totalWorkTime,
            totalRecoveryTime: totalRecoveryTime,
            workToRecoveryRatio: workToRecoveryRatio,
            topRecoveryActivity: topActivity?.key,
            stressLevel: stressLevel,
            improvementAreas: generateImprovementAreas(from: weeklyHistory),
            achievements: generateAchievements(from: weeklyHistory, workTime: totalWorkTime, recoveryTime: totalRecoveryTime)
        )

        DispatchQueue.main.async {
            self.weeklyReport = report
        }

        return report
    }

    private func generateImprovementAreas(from history: [RecoverySession]) -> [String] {
        var areas: [String] = []

        let acceptanceRate = Double(history.filter { $0.userResponse != .dismissed }.count) / max(1, Double(history.count))
        let completionRate = Double(history.filter { $0.userResponse == .completed }.count) / max(1, Double(history.filter { $0.userResponse != .dismissed }.count))

        if acceptanceRate < 0.4 {
            areas.append("Consider adjusting recovery suggestion timing")
        }

        if completionRate < 0.5 {
            areas.append("Try shorter recovery sessions or different activities")
        }

        if history.compactMap({ $0.effectivenessRating }).filter({ $0 >= 4 }).count < history.count / 2 {
            areas.append("Explore different recovery activities to find what works best")
        }

        return areas
    }

    private func generateAchievements(from history: [RecoverySession], workTime: TimeInterval, recoveryTime: TimeInterval) -> [String] {
        var achievements: [String] = []

        if history.filter({ $0.userResponse == .completed }).count >= 5 {
            achievements.append("🏆 Completed 5+ recovery sessions this week")
        }

        if history.compactMap({ $0.effectivenessRating }).filter({ $0 >= 4 }).count >= 3 {
            achievements.append("⭐ Had 3+ highly effective recovery sessions")
        }

        let workToRecoveryRatio = workTime / max(recoveryTime, 1)
        if workToRecoveryRatio >= 4 && workToRecoveryRatio <= 8 {
            achievements.append("⚖️ Maintained excellent work-recovery balance")
        }

        if recoveryTime >= 2 * 3600 { // 2+ hours of recovery
            achievements.append("🧘 Prioritized self-care with 2+ hours of recovery")
        }

        return achievements
    }
}

// MARK: - Data Models

struct RecoveryInsight: Identifiable {
    let id = UUID()
    let type: InsightType
    let triggerType: RecoveryTriggerType?
    let title: String
    let message: String
    let importance: InsightImportance
    let actionable: Bool
    let metrics: [String: String]
    let generatedAt: Date = Date()

    enum InsightType {
        case lowAcceptance
        case highEffectiveness
        case lowCompletion
        case optimalTiming
        case effectiveActivity
        case insufficientRecovery
        case balancedRecovery
    }

    enum InsightImportance: Int, Comparable {
        case low = 1
        case medium = 2
        case high = 3

        static func < (lhs: InsightImportance, rhs: InsightImportance) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}

struct WeeklyRecoveryReport: Identifiable {
    let id = UUID()
    let weekStarting: Date
    let totalSuggestions: Int
    let acceptanceRate: Double
    let completionRate: Double
    let averageEffectiveness: Double
    let totalWorkTime: TimeInterval
    let totalRecoveryTime: TimeInterval
    let workToRecoveryRatio: Double
    let topRecoveryActivity: String?
    let stressLevel: StressLevel
    let improvementAreas: [String]
    let achievements: [String]
}

enum StressLevel: String, CaseIterable {
    case low = "Low"
    case moderate = "Moderate"
    case high = "High"
    case veryHigh = "Very High"

    var color: Color {
        switch self {
        case .low: return .green
        case .moderate: return .yellow
        case .high: return .orange
        case .veryHigh: return .red
        }
    }

    var description: String {
        switch self {
        case .low: return "Great balance between work and recovery"
        case .moderate: return "Healthy work pace with adequate recovery"
        case .high: return "Consider taking more recovery breaks"
        case .veryHigh: return "High stress - prioritize recovery time"
        }
    }
}