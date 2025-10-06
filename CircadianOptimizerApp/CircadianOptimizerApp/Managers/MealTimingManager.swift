import Foundation
import SwiftUI

/// Centralized manager for meal timing logic
/// Uses fixed times based on TCM organ clock and circadian optimization principles
class MealTimingManager: ObservableObject {
    static let shared = MealTimingManager()
    
    private init() {}
    
    // MARK: - Research-Based Meal Timing Constants
    // Based on circadian rhythm research and metabolic optimization
    
    /// Breakfast: 1 hour after wake time (metabolism kickstart)
    static let breakfastHoursAfterWake: Double = 1.0
    
    /// Lunch: 4.5 hours after breakfast (optimal meal spacing)
    static let lunchHoursAfterBreakfast: Double = 4.5
    
    /// Dinner: 4 hours before sleep time (sleep quality protection)
    static let dinnerHoursBeforeSleep: Double = 4.0
    
    // MARK: - Meal Information Structure
    
    struct MealInfo {
        let emoji: String
        let friendlyTitle: String
        let friendlyDescription: String
        let timeRange: String
        let icon: String
        let color: Color
        let calories: String
        let tcmRationale: String
        let isActive: Bool
        let mealType: MealType
    }
    
    enum MealType {
        case breakfast
        case lunch
        case dinner
    }
    
    struct MealTimes {
        let breakfastStart: Date
        let breakfastEnd: Date
        let lunchStart: Date
        let lunchEnd: Date
        let dinnerStart: Date
        let dinnerEnd: Date
    }
    
    // MARK: - Public Methods
    
    /// Get current meal information based on the current time
    func getCurrentMealInfo(at currentTime: Date = Date()) -> MealInfo? {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        
        // Calculate meal times based on research-based approach
        let mealTimes = calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        
        // Check if we're in any meal window
        if isInMealWindow(.breakfast, at: currentTime, mealTimes: mealTimes) {
            return getBreakfastInfo(isActive: isInActiveMealWindow(.breakfast, at: currentTime, mealTimes: mealTimes), mealTimes: mealTimes)
        } else if isInMealWindow(.lunch, at: currentTime, mealTimes: mealTimes) {
            return getLunchInfo(isActive: isInActiveMealWindow(.lunch, at: currentTime, mealTimes: mealTimes), mealTimes: mealTimes)
        } else if isInMealWindow(.dinner, at: currentTime, mealTimes: mealTimes) {
            return getDinnerInfo(isActive: isInActiveMealWindow(.dinner, at: currentTime, mealTimes: mealTimes), mealTimes: mealTimes)
        }
        
        // Check if we're approaching any meal window (30 minutes before)
        let breakfastApproachTime = mealTimes.breakfastStart.addingTimeInterval(-30 * 60)
        let lunchApproachTime = mealTimes.lunchStart.addingTimeInterval(-30 * 60)
        let dinnerApproachTime = mealTimes.dinnerStart.addingTimeInterval(-30 * 60)
        
        if currentTime >= breakfastApproachTime && currentTime < mealTimes.breakfastStart {
            return getBreakfastInfo(isActive: false, mealTimes: mealTimes)
        } else if currentTime >= lunchApproachTime && currentTime < mealTimes.lunchStart {
            return getLunchInfo(isActive: false, mealTimes: mealTimes)
        } else if currentTime >= dinnerApproachTime && currentTime < mealTimes.dinnerStart {
            return getDinnerInfo(isActive: false, mealTimes: mealTimes)
        }
        
        return nil
    }
    
    /// Check if current time is within a meal window
    func isInMealWindow(_ mealType: MealType, at currentTime: Date = Date(), mealTimes: MealTimes? = nil) -> Bool {
        let mealTimes = mealTimes ?? calculateMealTimes(
            wakeTime: UserPreferencesManager.shared.wakeTime,
            sleepTime: UserPreferencesManager.shared.sleepTime
        )
        
        switch mealType {
        case .breakfast:
            return currentTime >= mealTimes.breakfastStart && currentTime <= mealTimes.breakfastEnd
            
        case .lunch:
            return currentTime >= mealTimes.lunchStart && currentTime <= mealTimes.lunchEnd
            
        case .dinner:
            return currentTime >= mealTimes.dinnerStart && currentTime <= mealTimes.dinnerEnd
        }
    }
    
    /// Check if current time is in the active part of a meal window (middle portion)
    func isInActiveMealWindow(_ mealType: MealType, at currentTime: Date = Date(), mealTimes: MealTimes? = nil) -> Bool {
        let mealTimes = mealTimes ?? calculateMealTimes(
            wakeTime: UserPreferencesManager.shared.wakeTime,
            sleepTime: UserPreferencesManager.shared.sleepTime
        )
        
        switch mealType {
        case .breakfast:
            let activeStart = mealTimes.breakfastStart.addingTimeInterval(15 * 60) // 15 min after start
            let activeEnd = mealTimes.breakfastEnd.addingTimeInterval(-15 * 60) // 15 min before end
            return currentTime >= activeStart && currentTime <= activeEnd
            
        case .lunch:
            let activeStart = mealTimes.lunchStart.addingTimeInterval(15 * 60) // 15 min after start
            let activeEnd = mealTimes.lunchEnd.addingTimeInterval(-15 * 60) // 15 min before end
            return currentTime >= activeStart && currentTime <= activeEnd
            
        case .dinner:
            let activeStart = mealTimes.dinnerStart.addingTimeInterval(15 * 60) // 15 min after start
            let activeEnd = mealTimes.dinnerEnd.addingTimeInterval(-15 * 60) // 15 min before end
            return currentTime >= activeStart && currentTime <= activeEnd
        }
    }
    
    /// Get meal times for conflict checking (returns absolute times based on user's wake/sleep time)
    func getMealTimesForConflicts() -> [(startHour: Int, endHour: Int, mealName: String)] {
        let mealTimes = calculateMealTimes(
            wakeTime: UserPreferencesManager.shared.wakeTime,
            sleepTime: UserPreferencesManager.shared.sleepTime
        )
        
        let calendar = Calendar.current
        
        let breakfastStartHour = calendar.component(.hour, from: mealTimes.breakfastStart)
        let breakfastEndHour = calendar.component(.hour, from: mealTimes.breakfastEnd)
        let lunchStartHour = calendar.component(.hour, from: mealTimes.lunchStart)
        let lunchEndHour = calendar.component(.hour, from: mealTimes.lunchEnd)
        let dinnerStartHour = calendar.component(.hour, from: mealTimes.dinnerStart)
        let dinnerEndHour = calendar.component(.hour, from: mealTimes.dinnerEnd)
        
        return [
            (breakfastStartHour, breakfastEndHour, "breakfast"),
            (lunchStartHour, lunchEndHour, "lunch"),
            (dinnerStartHour, dinnerEndHour, "dinner")
        ]
    }
    
    // MARK: - Private Helper Methods
    
    /// Calculate meal times based on research-based approach
    private func calculateMealTimes(wakeTime: Date, sleepTime: Date) -> MealTimes {
        let calendar = Calendar.current
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(Self.breakfastHoursAfterWake), to: wakeTime) ?? wakeTime
        let breakfastEnd = calendar.date(byAdding: .hour, value: 1, to: breakfastStart) ?? breakfastStart
        
        // Lunch: 4.5 hours after breakfast
        let lunchStart = calendar.date(byAdding: .hour, value: Int(Self.lunchHoursAfterBreakfast), to: breakfastStart) ?? breakfastStart
        let lunchEnd = calendar.date(byAdding: .hour, value: 1, to: lunchStart) ?? lunchStart
        
        // Dinner: 4 hours before sleep time
        let dinnerEnd = calendar.date(byAdding: .hour, value: -Int(Self.dinnerHoursBeforeSleep), to: sleepTime) ?? sleepTime
        let dinnerStart = calendar.date(byAdding: .hour, value: -1, to: dinnerEnd) ?? dinnerEnd
        
        return MealTimes(
            breakfastStart: breakfastStart,
            breakfastEnd: breakfastEnd,
            lunchStart: lunchStart,
            lunchEnd: lunchEnd,
            dinnerStart: dinnerStart,
            dinnerEnd: dinnerEnd
        )
    }
    
    private func getBreakfastInfo(isActive: Bool, mealTimes: MealTimes) -> MealInfo {
        return MealInfo(
            emoji: "🌅",
            friendlyTitle: isActive ? "Hey, time for breakfast!" : "Breakfast window opening soon",
            friendlyDescription: isActive ? "Your digestive fire is at its peak right now. Make this your biggest, most nourishing meal of the day!" : "Get ready! Your body will be primed for a substantial breakfast soon.",
            timeRange: formatTimeRange(start: mealTimes.breakfastStart, end: mealTimes.breakfastEnd),
            icon: "sun.and.horizon.fill",
            color: .orange,
            calories: "30-40% of daily calories",
            tcmRationale: "1 hour after waking: Peak digestive fire. Make this your largest meal for optimal energy throughout the day.",
            isActive: isActive,
            mealType: .breakfast
        )
    }
    
    private func getLunchInfo(isActive: Bool, mealTimes: MealTimes) -> MealInfo {
        return MealInfo(
            emoji: "🍽️",
            friendlyTitle: isActive ? "Lunch break! 🌟" : "Lunch time approaching",
            friendlyDescription: isActive ? "Perfect timing for a social meal. Your midday energy is strong—enjoy good food with good company!" : "Lunch window opens soon. A great time for connection and nourishment.",
            timeRange: formatTimeRange(start: mealTimes.lunchStart, end: mealTimes.lunchEnd),
            icon: "heart.fill",
            color: .red,
            calories: "20-30% of daily calories",
            tcmRationale: "4.5 hours after breakfast. Perfect for collaborative meals and social connection.",
            isActive: isActive,
            mealType: .lunch
        )
    }
    
    private func getDinnerInfo(isActive: Bool, mealTimes: MealTimes) -> MealInfo {
        return MealInfo(
            emoji: "🌙",
            friendlyTitle: isActive ? "Light dinner window 💫" : "Dinner time approaching",
            friendlyDescription: isActive ? "Keep it light and easy to digest. Your body is winding down for rest—a lighter meal means better sleep!" : "Dinner window opens soon. Remember: light and early is best for quality sleep.",
            timeRange: formatTimeRange(start: mealTimes.dinnerStart, end: mealTimes.dinnerEnd),
            icon: "moon.fill",
            color: .blue,
            calories: "20-25% of daily calories",
            tcmRationale: "4 hours before sleep. Digestion slows as body prepares for rest. Keep this meal light and early for better sleep.",
            isActive: isActive,
            mealType: .dinner
        )
    }
    
    private func formatTimeRange(start: Date, end: Date) -> String {
        return FormattingHelpers.formatTimeRange(start: start, end: end)
    }
}
