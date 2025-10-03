import SwiftUI
import Foundation

// MARK: - Energy Manager
// Manages energy calculations, activity optimization, and wake-relative timing

class EnergyManager {

    // MARK: - Wake-Relative Activity Optimization

    /// Get optimal hours for an activity type (wake-relative)
    /// FIXED: All times calculated relative to wake time, not hardcoded
    static func getOptimalTimeForActivity(_ activityType: ActivityType) -> [Int] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        switch activityType {
        case .deepWork:
            // 2-4 hours after wake (cortisol peak + rising body temp)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24]
        case .creative:
            // 2-4 hours OR 8-10 hours after wake (two creative peaks)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .administrative:
            // 4-6 hours after wake (sustained energy, post-peak)
            return [(wakeHour + 4) % 24, (wakeHour + 5) % 24]
        case .physical:
            // 8-10 hours after wake (afternoon peak for exercise)
            return [(wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .social:
            // 5-6 hours (lunch) OR 12-13 hours after wake (evening)
            return [(wakeHour + 5) % 24, (wakeHour + 12) % 24]
        case .learning:
            // 10-11 hours after wake (memory consolidation window)
            return [(wakeHour + 10) % 24, (wakeHour + 11) % 24]
        case .recovery:
            // 6-7 hours after wake (natural afternoon dip)
            return [(wakeHour + 6) % 24, (wakeHour + 7) % 24]
        case .meal:
            // 1, 2 (breakfast), 5 (lunch), 11, 12 hours after wake (dinner)
            return [(wakeHour + 1) % 24, (wakeHour + 2) % 24, (wakeHour + 5) % 24, (wakeHour + 11) % 24, (wakeHour + 12) % 24]
        }
    }

    /// Check if an activity is optimal for a given hour
    static func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        let optimalHours = getOptimalTimeForActivity(activityType)
        return optimalHours.contains(hour) || optimalHours.contains(hour - 1) // Allow 1-hour window
    }

    /// Get energy mismatch warning for an activity scheduled at a suboptimal hour
    static func getEnergyMismatchWarning(
        for activityType: ActivityType,
        at hour: Int,
        focusBlockManager: FocusBlockManager
    ) -> String? {
        let currentEnergyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
        let optimalEnergyLevel = activityType.optimalEnergyLevel

        if currentEnergyLevel != optimalEnergyLevel {
            let optimalTimes = getOptimalTimeForActivity(activityType)
            let timeStrings = optimalTimes.map { "\($0):00" }.joined(separator: " or ")

            switch activityType {
            case .deepWork:
                return "⚠️ Deep work is most effective during peak energy hours (\(timeStrings))"
            case .physical:
                return "⚠️ Exercise performs best during afternoon energy peak (\(timeStrings))"
            case .recovery:
                return "⚠️ Recovery activities are most beneficial during natural energy dips (\(timeStrings))"
            case .learning:
                return "⚠️ Learning is optimized during memory consolidation windows (\(timeStrings))"
            default:
                return nil
            }
        }

        return nil
    }

    // MARK: - Energy Level Conversion

    /// Convert energy score (0-6) to human-readable level
    static func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 0..<1.5: return "Very Low"
        case 1.5..<2.5: return "Low"
        case 2.5..<3.5: return "Medium-Low"
        case 3.5..<4.5: return "Medium"
        case 4.5..<5.5: return "Medium-High"
        case 5.5...6.0: return "High"
        default: return "Medium"
        }
    }

    /// Get thermal color for Smart energy mode (based on score)
    static func getSmartEnergyColor(for score: Double) -> Color {
        switch score {
        case 0..<1.5: return .blue.opacity(0.7)      // Very Low - Cold
        case 1.5..<2.5: return .blue                 // Low - Cool
        case 2.5..<3.5: return .cyan                 // Medium-Low - Cool-neutral
        case 3.5..<4.5: return .yellow               // Medium - Warm-neutral
        case 4.5..<5.5: return .orange               // Medium-High - Warm
        case 5.5...6.0: return .red                  // High - Hot
        default: return .yellow                      // Default to Medium
        }
    }

    /// Get thermal color for TCM energy mode (based on level string)
    static func getTCMEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Medium Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Medium-Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .yellow                     // Default to Medium
        }
    }

    /// Get performance match color (traffic light system)
    static func getMatchColor(for percentage: Int) -> Color {
        switch percentage {
        case 80...100: return Color.emeraldGreen    // Excellent - Green
        case 40..<80: return .orange                // Good/Fair - Orange
        default: return .red                        // Poor - Red
        }
    }

    // MARK: - Energy Display Helpers

    /// Get energy level for a specific time (respects display mode)
    static func getEnergyLevel(
        for time: Date,
        energyDisplayMode: Bool,
        focusBlockManager: FocusBlockManager
    ) -> String {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional energy calculation
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
        }
    }

    /// Get energy color for a specific time (respects display mode)
    static func getEnergyColor(
        for time: Date,
        energyDisplayMode: Bool,
        focusBlockManager: FocusBlockManager
    ) -> Color {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - thermal scale based on score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - thermal scale based on TCM level
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
            return getTCMEnergyColor(for: energyLevel)
        }
    }

    /// Get match percentage for a focus block at a specific time
    static func getMatchPercentage(
        for focusBlock: FocusBlockManager.FocusBlock,
        at time: Date,
        energyDisplayMode: Bool,
        focusBlockManager: FocusBlockManager
    ) -> Int {
        let hour = Calendar.current.component(.hour, from: time)
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: focusBlock.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(
                SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
            )

        let match = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: energyScore,
            activityType: ActivityTypeMapper.activityType(for: focusBlock.type)
        )

        return Int(match)
    }

    // MARK: - Meal Timing (Wake-Relative)

    /// Get breakfast window (wake+1 to wake+3 hours)
    static func getBreakfastWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 1) % 24, wakeMinute),
            end: ((wakeHour + 3) % 24, wakeMinute)
        )
    }

    /// Get lunch window (wake+5 to wake+7 hours)
    static func getLunchWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 5) % 24, wakeMinute),
            end: ((wakeHour + 7) % 24, wakeMinute)
        )
    }

    /// Get dinner window (wake+11 to wake+13 hours)
    static func getDinnerWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 11) % 24, wakeMinute),
            end: ((wakeHour + 13) % 24, wakeMinute)
        )
    }

    /// Check if current time is within a meal window
    static func isCurrentMealTime(
        _ startHour: Int,
        _ startMinute: Int,
        _ endHour: Int,
        _ endMinute: Int,
        currentTime: Date
    ) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    // MARK: - Caffeine Timing (Huberman Protocol)

    /// Get optimal caffeine window (wake+1.5 to wake+8 hours)
    static func getCaffeineWindow() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime

        let caffeineStart = calendar.date(byAdding: .minute, value: 90, to: wakeTime) ?? wakeTime
        let caffeineEnd = calendar.date(byAdding: .hour, value: 8, to: wakeTime) ?? wakeTime

        return (start: caffeineStart, end: caffeineEnd)
    }

    /// Check if current time is within caffeine window
    static func isInCaffeineWindow(currentTime: Date) -> Bool {
        let window = getCaffeineWindow()
        return currentTime >= window.start && currentTime <= window.end
    }
}
