import SwiftUI

/// Centralized energy color system - Single source of truth for all energy visualizations
///
/// This class eliminates duplication across 15+ files and ensures consistent color coding.
/// Thermal scale metaphor: Red (high energy/hot) → Orange → Yellow → Cyan → Blue (low energy/cold)
///
/// Usage:
/// - For numeric scores (0-6): `EnergyColorSystem.getEnergyColor(score: 4.5)`
/// - For level strings: `EnergyColorSystem.getEnergyColor(level: "Medium-Low")`
/// - For performance scores: `EnergyColorSystem.getPerformanceColor(score: 75.0)`
class EnergyColorSystem {

    // MARK: - Energy Score to Color

    /// Convert energy score (0-6 scale) to thermal color
    /// - Parameter score: Energy score from 0 (sleep) to 6 (very high)
    /// - Returns: Color representing energy level on thermal scale
    static func getEnergyColor(score: Double) -> Color {
        switch score {
        case 0..<1.0:
            return .purple.opacity(0.5)  // Sleep - Dark/Night
        case 1.0..<1.5:
            return .blue.opacity(0.7)    // Very Low - Cold
        case 1.5..<2.5:
            return .blue                 // Low - Cool
        case 2.5..<3.5:
            return .cyan                 // Medium-Low - Cool-neutral
        case 3.5..<4.5:
            return .yellow               // Medium - Warm-neutral
        case 4.5..<5.5:
            return .orange               // Medium-High - Warm
        case 5.5...6.0:
            return .red                  // High - Hot
        default:
            return .yellow               // Default to Medium
        }
    }

    // MARK: - Energy Level String to Color

    /// Convert energy level string to thermal color
    /// - Parameter level: Energy level as string ("High", "Medium-Low", "Sleep", etc.)
    /// - Returns: Color representing energy level on thermal scale
    static func getEnergyColor(level: String) -> Color {
        switch level {
        case "Sleep":
            return .purple.opacity(0.5)    // Sleep - Dark/Night
        case "High":
            return .red                    // Peak Energy - Hot
        case "Medium-High":
            return .orange                 // High Energy - Warm
        case "Medium":
            return .yellow                 // Moderate Energy - Warm-neutral
        case "Medium-Low":
            return .cyan                   // Low Energy - Cool-neutral
        case "Low":
            return .blue                   // Low Energy - Cool
        case "Very Low":
            return .blue.opacity(0.7)      // Very Low Energy - Cold
        default:
            return .gray                   // Unknown/undefined
        }
    }

    // MARK: - Performance Match Score to Color

    /// Convert performance match percentage to color (traffic light system)
    /// - Parameter score: Performance match percentage (0-100)
    /// - Returns: Color representing match quality
    static func getPerformanceColor(score: Double) -> Color {
        switch score {
        case 80...100:
            return .green      // Excellent match (80-100%)
        case 60..<80:
            return .orange     // Good match (60-80%)
        case 40..<60:
            return .orange     // Fair match (40-60%)
        default:
            return .red        // Poor match (0-40%)
        }
    }

    // MARK: - Emerald Green for Excellent Matches

    /// Get emerald green color for excellent energy-activity matches
    /// Used in performance badges and match indicators
    static var emeraldGreen: Color {
        return Color(red: 16/255, green: 185/255, blue: 129/255)
    }
}
