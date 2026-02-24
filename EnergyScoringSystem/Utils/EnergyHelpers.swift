import Foundation
import SwiftUI

/// Centralized energy-related helper functions
///
/// This enum consolidates duplicate energy logic found across multiple files.
/// All energy calculations and conversions should use these helpers.
///
/// Previously duplicated in:
/// - EnergyNowCard.swift
/// - EnergyInsightsView.swift
/// - SmartFocusBlockCreator.swift
/// - ScheduleItemView.swift
/// - FocusBlockSuggestionCard.swift
/// - TCMClockComponents.swift
/// - EnergyScoringEngine.swift
enum EnergyHelpers {

    // MARK: - Energy Score to Level Conversion

    /// Convert energy score (0-6) to human-readable level string
    ///
    /// Examples:
    /// - 0.5 → "Sleep" (during sleep window)
    /// - 5.8 → "High"
    /// - 4.2 → "Medium"
    /// - 2.0 → "Low"
    ///
    /// - Parameter score: Energy score from 0 (sleep) to 6 (very high)
    /// - Returns: Level string ("Sleep", "Very Low", "Low", "Medium-Low", "Medium", "Medium-High", "High")
    static func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 0..<1.0: return "Sleep"  // Sleep window (0.5 score)
        case 1.0..<1.5: return "Very Low"
        case 1.5..<2.5: return "Low"
        case 2.5..<3.5: return "Medium-Low"
        case 3.5..<4.5: return "Medium"
        case 4.5..<5.5: return "Medium-High"
        case 5.5...6.0: return "High"
        default: return "Medium"
        }
    }

    // MARK: - TCM Phase Information

    /// TCM Phase data structure
    struct TCMPhase {
        let character: String
        let name: String
        let description: String
        let timeRange: String
    }

    /// Get TCM phase information for a given hour
    ///
    /// Returns Chinese character, organ name, description, and time range
    /// for the Traditional Chinese Medicine energy phase at the specified hour.
    ///
    /// - Parameter hour: Hour of day (0-23)
    /// - Returns: TCM phase information (character, name, description, time range)
    static func getTCMPhase(for hour: Int) -> TCMPhase {
        switch hour {
        case 5..<7:
            return TCMPhase(
                character: "大",
                name: "Large Intestine",
                description: "Elimination and morning preparation",
                timeRange: "5-7 AM"
            )
        case 7..<9:
            return TCMPhase(
                character: "胃",
                name: "Stomach",
                description: "Best time for breakfast and digestion",
                timeRange: "7-9 AM"
            )
        case 9..<11:
            return TCMPhase(
                character: "脾",
                name: "Spleen",
                description: "Peak mental clarity and focus",
                timeRange: "9-11 AM"
            )
        case 11..<13:
            return TCMPhase(
                character: "心",
                name: "Heart",
                description: "Heart energy peaks, good for meetings",
                timeRange: "11 AM-1 PM"
            )
        case 13..<15:
            return TCMPhase(
                character: "小",
                name: "Small Intestine",
                description: "Time for lunch and light activity",
                timeRange: "1-3 PM"
            )
        case 15..<17:
            return TCMPhase(
                character: "膀",
                name: "Bladder",
                description: "Optimal for deep work and study",
                timeRange: "3-5 PM"
            )
        case 17..<19:
            return TCMPhase(
                character: "肾",
                name: "Kidney",
                description: "Wind down and prepare for evening",
                timeRange: "5-7 PM"
            )
        case 19..<21:
            return TCMPhase(
                character: "心",
                name: "Pericardium",
                description: "Social time and light activities",
                timeRange: "7-9 PM"
            )
        case 21..<23:
            return TCMPhase(
                character: "三",
                name: "Triple Burner",
                description: "Begin sleep preparation",
                timeRange: "9-11 PM"
            )
        case 23, 0:
            return TCMPhase(
                character: "胆",
                name: "Gallbladder",
                description: "Decision making and planning",
                timeRange: "11 PM-1 AM"
            )
        case 1..<3:
            return TCMPhase(
                character: "肝",
                name: "Liver",
                description: "Deep sleep and detoxification",
                timeRange: "1-3 AM"
            )
        case 3..<5:
            return TCMPhase(
                character: "肺",
                name: "Lung",
                description: "Breathing and oxygen circulation",
                timeRange: "3-5 AM"
            )
        default:
            return TCMPhase(
                character: "转",
                name: "Transition",
                description: "Energy transition period",
                timeRange: ""
            )
        }
    }

    // MARK: - Energy Level Descriptions
    
    /// Get user-friendly description for an energy level
    ///
    /// Provides actionable guidance based on the current energy level
    ///
    /// - Parameter level: Energy level string (e.g., "High", "Medium", "Low", "Sleep")
    /// - Returns: User-friendly description with actionable advice
    static func getEnergyLevelDescription(for level: String) -> String {
        switch level {
        case "Sleep":
            return "Sleep time - you should be resting and recharging"
        case "Very High":
            return "Excellent time for challenging and demanding tasks"
        case "High":
            return "Great for focus work, meetings, and complex tasks"
        case "Medium-High":
            return "Good for focus work, meetings, and complex tasks"
        case "Medium":
            return "Suitable for moderate activities and planning"
        case "Medium-Low":
            return "Best for lighter tasks and routine work"
        case "Low":
            return "Consider breaks, easy tasks, or delegation"
        case "Very Low":
            return "Time to rest and recharge your energy"
        default:
            return "Monitor your energy and plan accordingly"
        }
    }

    // MARK: - Energy Emojis

    /// Get emoji representation for energy rating (1-5 scale)
    ///
    /// Used in energy check-ins and reflections
    ///
    /// - Parameter rating: Energy rating from 1 (lowest) to 5 (highest)
    /// - Returns: Emoji representing the energy level
    static func getEnergyEmoji(for rating: Int) -> String {
        switch rating {
        case 5: return "🔥"  // Peak energy
        case 4: return "⚡"  // High energy
        case 3: return "😊"  // Moderate energy
        case 2: return "😴"  // Low energy
        case 1: return "😵"  // Very low energy
        default: return "❓" // Unknown
        }
    }
}
