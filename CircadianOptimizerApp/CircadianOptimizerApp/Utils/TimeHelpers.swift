import Foundation

/// Centralized time-based helper functions
///
/// This enum consolidates duplicate time logic found across multiple files.
/// All time-based conditionals and calculations should use these helpers.
///
/// Previously duplicated in:
/// - HomeView.swift
/// - CurrentMealGuidanceCard.swift
/// - MorningBriefingCard.swift
/// - EveningReflectionCard.swift
enum TimeHelpers {

    // MARK: - Card Display Conditionals

    /// Check if morning briefing card should be displayed
    ///
    /// Shows between 6 AM and 10 AM to encourage morning planning ritual
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: true if card should be shown
    static func shouldShowMorningBriefing(at currentTime: Date = Date()) -> Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return hour >= 6 && hour < 10
    }

    /// Check if evening reflection card should be displayed
    ///
    /// Shows between 7 PM and 1 AM to encourage evening reflection ritual
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: true if card should be shown
    static func shouldShowEveningReflection(at currentTime: Date = Date()) -> Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return hour >= 19 || hour < 1
    }

    /// Check if streak risk warning should be displayed
    ///
    /// Shows after 8 PM if user hasn't completed any activity today
    ///
    /// - Parameters:
    ///   - currentTime: Current time (defaults to Date())
    ///   - todayHasActivity: Whether user has recorded activity today
    /// - Returns: true if warning should be shown
    static func shouldShowStreakRiskWarning(at currentTime: Date = Date(), todayHasActivity: Bool) -> Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return hour >= 20 && !todayHasActivity
    }

    // MARK: - Meal Window Checks

    /// Check if current time is within a meal window
    ///
    /// - Parameters:
    ///   - mealType: Type of meal ("breakfast", "lunch", "dinner")
    ///   - currentTime: Current time (defaults to Date())
    /// - Returns: true if within the meal window
    static func isInMealWindow(_ mealType: String, at currentTime: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        var hoursAfterWake = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch mealType.lowercased() {
        case "breakfast":
            return hoursAfterWake >= 0.5 && hoursAfterWake < 2.5
        case "lunch":
            return hoursAfterWake >= 4.0 && hoursAfterWake < 6.0
        case "dinner":
            return hoursAfterWake >= 10.0 && hoursAfterWake < 12.0
        default:
            return false
        }
    }

    /// Check if current time is within active meal window (1-2 hours into window)
    ///
    /// - Parameters:
    ///   - mealType: Type of meal ("breakfast", "lunch", "dinner")
    ///   - currentTime: Current time (defaults to Date())
    /// - Returns: true if in the prime part of the meal window
    static func isInActiveMealWindow(_ mealType: String, at currentTime: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        var hoursAfterWake = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch mealType.lowercased() {
        case "breakfast":
            return hoursAfterWake >= 1.0 && hoursAfterWake < 2.0
        case "lunch":
            return hoursAfterWake >= 4.5 && hoursAfterWake < 5.5
        case "dinner":
            return hoursAfterWake >= 10.5 && hoursAfterWake < 11.5
        default:
            return false
        }
    }

    // MARK: - Time Calculations

    /// Calculate hours after wake time
    ///
    /// - Parameters:
    ///   - currentTime: Current time (defaults to Date())
    ///   - wakeTime: Wake time from user preferences
    /// - Returns: Hours after wake (0-23.99), wraps around midnight
    static func hoursAfterWake(at currentTime: Date = Date(), wakeTime: Date? = nil) -> Double {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)

        let wake = wakeTime ?? UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wake)

        var hours = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hours < 0 { hours += 24 }
        return hours
    }

    /// Check if a given hour matches the current hour
    ///
    /// - Parameters:
    ///   - hour: Hour to check (0-23)
    ///   - currentTime: Current time (defaults to Date())
    /// - Returns: true if hour matches current hour
    static func isCurrentHour(_ hour: Int, at currentTime: Date = Date()) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }

    /// Get current hour from time
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: Hour (0-23)
    static func getCurrentHour(from currentTime: Date = Date()) -> Int {
        return Calendar.current.component(.hour, from: currentTime)
    }

    /// Check if current time is within sleep window
    ///
    /// Sleep window is 16-22 hours after wake time
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: true if within sleep window
    static func isInSleepWindow(at currentTime: Date = Date()) -> Bool {
        let hours = hoursAfterWake(at: currentTime)
        return hours >= 16 && hours < 22
    }

    // MARK: - Greeting Helpers

    /// Get time-appropriate greeting
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: Greeting string ("Good Morning", "Good Afternoon", "Good Evening")
    static func getGreeting(at currentTime: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        if hour < 12 {
            return "Good Morning"
        } else if hour < 18 {
            return "Good Afternoon"
        } else {
            return "Good Evening"
        }
    }

    /// Get greeting icon for current time
    ///
    /// - Parameter currentTime: Current time (defaults to Date())
    /// - Returns: SF Symbol name for greeting icon
    static func getGreetingIcon(at currentTime: Date = Date()) -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        if hour < 12 {
            return "sunrise.fill"
        } else if hour < 18 {
            return "sun.max.fill"
        } else {
            return "moon.stars.fill"
        }
    }
}
