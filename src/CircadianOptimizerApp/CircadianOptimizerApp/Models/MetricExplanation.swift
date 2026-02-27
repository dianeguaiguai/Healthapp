import Foundation
import SwiftUI

// MARK: - Metric Explanation Model
/// Provides clear, simple explanations for all metrics used in goal tracking

enum MetricType {
    case activityEnergyMatch
    case timingAlignment
    case energyCrash
    case performanceGap
    case highEnergyPerformance
    case lowEnergyPerformance
    case peakUtilization
    case weeklyFocusHours
    case consistencyDays
    case currentStreak
    case selfCareScore
    case averageSleepHours
    case exerciseFrequency
    case energyCrashFrequencySelfCare
    
    var title: String {
        switch self {
        case .activityEnergyMatch:
            return "Activity Match (Subjective)"
        case .timingAlignment:
            return "Timing Alignment (Objective)"
        case .energyCrash:
            return "Energy Crashes"
        case .performanceGap:
            return "Performance Gap"
        case .highEnergyPerformance:
            return "High Energy Performance"
        case .lowEnergyPerformance:
            return "Low Energy Performance"
        case .peakUtilization:
            return "Peak Utilization"
        case .weeklyFocusHours:
            return "Weekly Focus Hours"
        case .consistencyDays:
            return "Consistency Days"
        case .currentStreak:
            return "Current Streak"
        case .selfCareScore:
            return "Self-Care Score"
        case .averageSleepHours:
            return "Average Sleep Hours"
        case .exerciseFrequency:
            return "Exercise Frequency"
        case .energyCrashFrequencySelfCare:
            return "Energy Crash Frequency"
        }
    }
    
    var shortDescription: String {
        switch self {
        case .activityEnergyMatch:
            return "Doing the right activity for how you feel"
        case .timingAlignment:
            return "Working when your body naturally has high energy"
        case .energyCrash:
            return "Sudden drops in energy during focus blocks"
        case .performanceGap:
            return "Difference between high and low energy performance"
        case .highEnergyPerformance:
            return "Your performance when energy is high (4-5)"
        case .lowEnergyPerformance:
            return "Your performance when energy is low (1-2)"
        case .peakUtilization:
            return "Using your peak energy hours effectively"
        case .weeklyFocusHours:
            return "Total hours of focus time this week"
        case .consistencyDays:
            return "Days with focus time this week"
        case .currentStreak:
            return "Consecutive days with focus blocks"
        case .selfCareScore:
            return "Overall self-care practices score"
        case .averageSleepHours:
            return "Average hours of sleep per night"
        case .exerciseFrequency:
            return "Number of workouts per week"
        case .energyCrashFrequencySelfCare:
            return "Days with energy crashes"
        }
    }
    
    var detailedExplanation: String {
        switch self {
        case .activityEnergyMatch:
            return """
            What it measures:
            Whether you're doing the right TYPE of activity for your current energy level.
            
            How it works:
            • High-demand activities (deep work, creative) should match high energy (4-5)
            • Medium-demand activities (admin, meetings) should match medium energy (2-4)
            • Low-demand activities (recovery) should match low energy (1-2)
            
            Example:
            ✓ Good: Deep work when you report energy 5
            ✗ Poor: Deep work when you report energy 2
            
            This is SUBJECTIVE because it's based on how YOU feel.
            """
            
        case .timingAlignment:
            return """
            What it measures:
            Whether you're working at times when your body naturally has high energy.
            
            How it works:
            Compares your reported energy to your circadian rhythm pattern (what your body expects at that time of day).
            
            Example:
            ✓ Good: Working at 10 AM when your body expects high energy
            ✗ Poor: Working at 11 PM when your body expects low energy
            
            This is OBJECTIVE because it's based on your natural circadian rhythm (scientific pattern).
            """
            
        case .energyCrash:
            return """
            What it measures:
            How often your energy drops suddenly during focus blocks.
            
            How it works:
            Tracks when your energy drops by 2+ levels during a single focus block.
            
            Example:
            Energy starts at 5, drops to 2 during the block = crash
            
            Lower is better. Good: <20%, Excellent: <10%
            """
            
        case .performanceGap:
            return """
            What it measures:
            The difference between your performance at high energy vs low energy.
            
            How it works:
            Compares average performance when energy is high (4-5) vs low (1-2).
            
            Higher gap is better - it shows you perform significantly better when energy is high.
            
            Target: ≥2.0 points difference
            """
            
        case .highEnergyPerformance:
            return """
            What it measures:
            Your average performance score when you report high energy (4-5).
            
            This shows how well you perform when you feel energetic.
            
            Target: ≥4.0/5
            """
            
        case .lowEnergyPerformance:
            return """
            What it measures:
            Your average performance score when you report low energy (1-2).
            
            This shows your baseline performance when energy is low.
            
            Lower is expected, but the gap with high energy should be significant.
            """
            
        case .peakUtilization:
            return """
            What it measures:
            How often you schedule focus blocks during your peak energy hours.
            
            Peak hours are identified from your energy patterns.
            
            Target: ≥50% of blocks during peak hours
            """
            
        case .weeklyFocusHours:
            return """
            What it measures:
            Total hours of completed focus blocks this week.
            
            This tracks your actual focus time, not just scheduled time.
            
            Compare to your weekly target to see progress.
            """
            
        case .consistencyDays:
            return """
            What it measures:
            Number of unique days with at least one completed focus block.
            
            Consistency is key - it's better to have focus time every day than many hours on one day.
            
            Target: ≥5 days/week
            """
            
        case .currentStreak:
            return """
            What it measures:
            Consecutive days with completed focus blocks.
            
            Streaks help build habits and maintain momentum.
            
            Higher is better - aim for consistency!
            """
            
        case .selfCareScore:
            return """
            What it measures:
            Overall score combining all self-care practices.
            
            Includes:
            • Sleep quality and consistency
            • Exercise frequency
            • Recovery practices
            • Hydration
            • Meal timing
            • Energy sustainability
            
            Target: ≥60/100
            """
            
        case .averageSleepHours:
            return """
            What it measures:
            Average hours of sleep per night over the last 7 days.
            
            Uses HealthKit data when available, otherwise manual entries or profile settings.
            
            Target: ≥7 hours/night
            """
            
        case .exerciseFrequency:
            return """
            What it measures:
            Number of workouts per week.
            
            Includes both manual exercise blocks and HealthKit-synced workouts.
            
            Target: ≥3 workouts/week
            """
            
        case .energyCrashFrequencySelfCare:
            return """
            What it measures:
            Percentage of days with energy crashes (2+ level drops).
            
            Lower is better - indicates more stable energy levels.
            
            Target: <20% of days
            """
        }
    }
    
    var goodThreshold: Double {
        switch self {
        case .activityEnergyMatch:
            return 60.0
        case .timingAlignment:
            return 50.0
        case .energyCrash, .energyCrashFrequencySelfCare:
            return 20.0 // Lower is better
        case .performanceGap:
            return 2.0
        case .highEnergyPerformance:
            return 4.0
        case .lowEnergyPerformance:
            return 2.0
        case .peakUtilization:
            return 50.0
        case .weeklyFocusHours:
            return 0.0 // Depends on target
        case .consistencyDays:
            return 5.0
        case .currentStreak:
            return 3.0
        case .selfCareScore:
            return 60.0
        case .averageSleepHours:
            return 7.0
        case .exerciseFrequency:
            return 3.0
        }
    }
    
    var excellentThreshold: Double {
        switch self {
        case .activityEnergyMatch:
            return 80.0
        case .timingAlignment:
            return 75.0
        case .energyCrash, .energyCrashFrequencySelfCare:
            return 10.0 // Lower is better
        case .performanceGap:
            return 3.0
        case .highEnergyPerformance:
            return 4.5
        case .lowEnergyPerformance:
            return 2.5
        case .peakUtilization:
            return 70.0
        case .weeklyFocusHours:
            return 0.0 // Depends on target
        case .consistencyDays:
            return 6.0
        case .currentStreak:
            return 7.0
        case .selfCareScore:
            return 80.0
        case .averageSleepHours:
            return 8.0
        case .exerciseFrequency:
            return 5.0
        }
    }
    
    var isLowerBetter: Bool {
        switch self {
        case .energyCrash, .energyCrashFrequencySelfCare:
            return true
        default:
            return false
        }
    }
}

struct MetricExplanation {
    let type: MetricType
    let currentValue: Double
    let baselineValue: Double?
    
    var status: (icon: String, color: Color, message: String) {
        let threshold = isGood ? excellentThreshold : goodThreshold
        let isExcellent = isLowerBetter ? currentValue <= threshold : currentValue >= threshold
        
        if isExcellent {
            return ("checkmark.circle.fill", .emeraldGreen, "Excellent")
        } else if isGood {
            return ("checkmark.circle", .blue, "Good")
        } else {
            return ("exclamationmark.circle.fill", .orange, "Needs Improvement")
        }
    }
    
    private var isGood: Bool {
        if isLowerBetter {
            return currentValue <= goodThreshold
        } else {
            return currentValue >= goodThreshold
        }
    }
    
    private var goodThreshold: Double {
        type.goodThreshold
    }
    
    private var excellentThreshold: Double {
        type.excellentThreshold
    }
    
    private var isLowerBetter: Bool {
        type.isLowerBetter
    }
}

