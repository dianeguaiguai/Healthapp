import Foundation

// MARK: - Health Data Model
/// Hourly health data structure for timeline visualization
/// Each array represents data for 24 hours (0-23)
struct HealthData {
    var water: [Int] = Array(repeating: 0, count: 24) // ml per hour
    var meals: [Int] = Array(repeating: 0, count: 24) // count per hour
    var coffee: [Int] = Array(repeating: 0, count: 24) // count per hour
    var exercise: [Int] = Array(repeating: 0, count: 24) // minutes per hour
    var sleep: [Int] = Array(repeating: 0, count: 24) // minutes per hour
    var light: [Int] = Array(repeating: 0, count: 24) // minutes per hour
    var recovery: [Int] = Array(repeating: 0, count: 24) // count per hour
    var movement: [Int] = Array(repeating: 0, count: 24) // quality score per hour (0-4)
    var focus: [Int] = Array(repeating: 0, count: 24) // count per hour
    
    static var empty: HealthData {
        HealthData()
    }
    
    /// Get total count for a specific action type
    func totalCount(for type: ActionType) -> Int {
        switch type {
        case .water:
            return water.reduce(0, +)
        case .meals:
            return meals.reduce(0, +)
        case .coffee:
            return coffee.reduce(0, +)
        case .exercise:
            return exercise.reduce(0, +)
        case .sleep:
            return sleep.reduce(0, +)
        case .light:
            return light.reduce(0, +)
        case .recovery:
            return recovery.reduce(0, +)
        case .movement:
            return movement.reduce(0, +)
        case .focus:
            return focus.reduce(0, +)
        }
    }
}

// MARK: - Action Type
/// Enum representing different health action types
enum ActionType: String, CaseIterable {
    case water = "water"
    case meals = "meals"
    case coffee = "coffee"
    case exercise = "exercise"
    case sleep = "sleep"
    case light = "light"
    case recovery = "recovery"
    case movement = "movement"
    case focus = "focus"
    
    var label: String {
        switch self {
        case .water: return "Water"
        case .meals: return "Meals"
        case .coffee: return "Coffee"
        case .exercise: return "Exercise"
        case .sleep: return "Sleep"
        case .light: return "Light Exposure"
        case .recovery: return "Recovery"
        case .movement: return "Post-Meal Movement"
        case .focus: return "Focus"
        }
    }
    
    var emoji: String {
        switch self {
        case .water: return "💧"
        case .coffee: return "☕"
        case .meals: return "🍽️"
        case .exercise: return "💪"
        case .sleep: return "😴"
        case .light: return "☀️"
        case .recovery: return "☘️"
        case .movement: return "🚶‍♂️"
        case .focus: return "🎯"
        }
    }
    
    var color: Color {
        switch self {
        case .water: return .cyan
        case .meals: return .orange
        case .coffee: return .brown
        case .exercise: return .purple
        case .sleep: return .indigo  // ✅ Changed from .yellow to .indigo
        case .light: return .orange
        case .recovery: return .green
        case .movement: return .mint
        case .focus: return .red
        }
    }
    
    var icon: String {
        switch self {
        case .water: return "drop.fill"
        case .meals: return "fork.knife"
        case .coffee: return "cup.and.saucer.fill"
        case .exercise: return "figure.strengthtraining.traditional"
        case .sleep: return "moon.zzz.fill"
        case .light: return "sun.max.fill"
        case .recovery: return "leaf.fill"
        case .movement: return "figure.walk"
        case .focus: return "target"
        }
    }
}

import SwiftUI

