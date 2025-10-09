import Foundation
import SwiftUI

// MARK: - User Goal Model
/// Energy-centric goals aligned with app capabilities
enum UserGoal: String, CaseIterable, Codable, Identifiable {
    case energyOptimization = "Energy Optimization"
    case peakPerformance = "Peak Performance"
    case focusConsistency = "Focus Consistency"
    case workLifeBalance = "Work-Life Balance"

    var id: String { rawValue }

    // MARK: - Goal Properties

    var icon: String {
        switch self {
        case .energyOptimization: return "bolt.fill"
        case .peakPerformance: return "chart.line.uptrend.xyaxis"
        case .focusConsistency: return "target"
        case .workLifeBalance: return "scale.3d"
        }
    }

    var color: Color {
        switch self {
        case .energyOptimization: return .blue
        case .peakPerformance: return .orange
        case .focusConsistency: return .purple
        case .workLifeBalance: return .emeraldGreen
        }
    }

    var whatItMeans: String {
        switch self {
        case .energyOptimization:
            return "Maximize energy efficiency throughout the day"
        case .peakPerformance:
            return "Achieve best results during high-energy periods"
        case .focusConsistency:
            return "Build reliable focus block habits"
        case .workLifeBalance:
            return "Optimize energy for both work and personal time"
        }
    }

    var howWeHelp: [String] {
        switch self {
        case .energyOptimization:
            return [
                "Schedule demanding tasks during peak energy windows",
                "Suggest lighter activities during low-energy periods",
                "Prevent energy crashes through smart timing",
                "Learn personal energy patterns over time"
            ]
        case .peakPerformance:
            return [
                "Identify personal peak energy windows",
                "Schedule important work during optimal times",
                "Protect peak hours from low-value interruptions",
                "Track performance quality by timing"
            ]
        case .focusConsistency:
            return [
                "Create consistent focus block schedules",
                "Track completion rates and streaks",
                "Suggest optimal focus block timing",
                "Provide habit formation support"
            ]
        case .workLifeBalance:
            return [
                "Schedule work during peak energy hours",
                "Reserve low-energy periods for personal activities",
                "Create clear boundaries between work and personal time",
                "Optimize energy distribution across all activities"
            ]
        }
    }

    var measurableMetrics: [String] {
        switch self {
        case .energyOptimization:
            return [
                "Energy scores and trends",
                "Task completion rates by energy level",
                "Energy crash frequency tracking",
                "Personalized energy optimization tips"
            ]
        case .peakPerformance:
            return [
                "Peak performance hour identification",
                "Quality scores for work done during peak vs. off-peak",
                "Performance trend analysis",
                "Peak hour protection recommendations"
            ]
        case .focusConsistency:
            return [
                "Focus block completion rates",
                "Streak tracking and milestones",
                "Consistency metrics and trends",
                "Habit formation progress"
            ]
        case .workLifeBalance:
            return [
                "Energy distribution between work and personal activities",
                "Work-life balance scores",
                "Boundary setting recommendations",
                "Energy optimization across all life areas"
            ]
        }
    }

    var expectedOutcomes: [String] {
        switch self {
        case .energyOptimization:
            return [
                "20-30% improvement in task completion during peak hours",
                "Reduced afternoon energy crashes",
                "Better energy distribution throughout the day"
            ]
        case .peakPerformance:
            return [
                "Higher quality output during peak hours",
                "Better focus and concentration when it matters most",
                "Improved work satisfaction and achievement"
            ]
        case .focusConsistency:
            return [
                "80%+ focus block completion rate",
                "Consistent daily focus block habits",
                "Improved deep work capabilities"
            ]
        case .workLifeBalance:
            return [
                "Better energy management across work and personal life",
                "Reduced work-related burnout",
                "More satisfying personal time"
            ]
        }
    }

    // MARK: - Helper Methods

    /// Get short description for compact displays
    var shortDescription: String {
        switch self {
        case .energyOptimization:
            return "Optimize energy throughout your day"
        case .peakPerformance:
            return "Maximize output during peak hours"
        case .focusConsistency:
            return "Build consistent focus habits"
        case .workLifeBalance:
            return "Balance work and personal energy"
        }
    }
}

// MARK: - Goal Progress Data

/// Tracks progress toward a specific goal
struct GoalProgress: Codable {
    let goal: UserGoal
    var baselineEstablished: Bool
    var baselineDate: Date?
    var baselineMetrics: BaselineMetrics?
    var currentMetrics: CurrentMetrics?
    var weeklyProgress: [WeeklyProgressSnapshot]

    init(goal: UserGoal) {
        self.goal = goal
        self.baselineEstablished = false
        self.baselineDate = nil
        self.baselineMetrics = nil
        self.currentMetrics = nil
        self.weeklyProgress = []
    }

    /// Calculate overall progress percentage (0-100)
    func calculateProgressPercentage() -> Int {
        guard baselineEstablished,
              let baseline = baselineMetrics,
              let current = currentMetrics else {
            return 0
        }

        // Calculate improvement based on goal type
        switch goal {
        case .energyOptimization:
            let improvement = (current.energyOptimizationScore - baseline.energyOptimizationScore) / baseline.energyOptimizationScore
            return min(100, max(0, Int(improvement * 100)))

        case .peakPerformance:
            let improvement = (current.peakHourUtilization - baseline.peakHourUtilization) / baseline.peakHourUtilization
            return min(100, max(0, Int(improvement * 100)))

        case .focusConsistency:
            let improvement = (current.completionRate - baseline.completionRate) / baseline.completionRate
            return min(100, max(0, Int(improvement * 100)))

        case .workLifeBalance:
            let improvement = (current.balanceScore - baseline.balanceScore) / baseline.balanceScore
            return min(100, max(0, Int(improvement * 100)))
        }
    }

    /// Get progress status message
    func getProgressStatus() -> String {
        let percentage = calculateProgressPercentage()

        if percentage >= 30 {
            return "Excellent progress! Keep it up!"
        } else if percentage >= 15 {
            return "Good improvement, you're on track"
        } else if percentage >= 5 {
            return "Making progress, stay consistent"
        } else if percentage > 0 {
            return "Starting to see improvement"
        } else if baselineEstablished {
            return "Continue tracking to see progress"
        } else {
            return "Establishing baseline..."
        }
    }
}

// MARK: - Metrics Structures

/// Baseline metrics captured at goal selection
struct BaselineMetrics: Codable {
    let captureDate: Date
    let focusBlockCount: Int

    // Energy Optimization metrics
    let energyOptimizationScore: Double
    let energyCrashFrequency: Double

    // Peak Performance metrics
    let peakHourUtilization: Double
    let peakHourPerformanceQuality: Double

    // Focus Consistency metrics
    let completionRate: Double
    let currentStreak: Int

    // Work-Life Balance metrics
    let balanceScore: Double
    let workEnergyRatio: Double
}

/// Current metrics for comparison
struct CurrentMetrics: Codable {
    let updateDate: Date
    let focusBlockCount: Int

    // Energy Optimization metrics
    let energyOptimizationScore: Double
    let energyCrashFrequency: Double

    // Peak Performance metrics
    let peakHourUtilization: Double
    let peakHourPerformanceQuality: Double

    // Focus Consistency metrics
    let completionRate: Double
    let currentStreak: Int

    // Work-Life Balance metrics
    let balanceScore: Double
    let workEnergyRatio: Double
}

/// Weekly progress snapshot
struct WeeklyProgressSnapshot: Codable, Identifiable {
    let id: UUID
    let weekStartDate: Date
    let weekEndDate: Date
    let progressPercentage: Int
    let keyAchievements: [String]
    let improvementAreas: [String]

    init(weekStartDate: Date, weekEndDate: Date, progressPercentage: Int, keyAchievements: [String], improvementAreas: [String]) {
        self.id = UUID()
        self.weekStartDate = weekStartDate
        self.weekEndDate = weekEndDate
        self.progressPercentage = progressPercentage
        self.keyAchievements = keyAchievements
        self.improvementAreas = improvementAreas
    }
}
