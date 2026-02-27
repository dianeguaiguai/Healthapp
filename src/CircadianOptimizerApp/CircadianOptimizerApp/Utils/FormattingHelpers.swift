import Foundation

/// Centralized formatting utilities for consistent display throughout the app
///
/// This enum consolidates duplicate formatting functions found across multiple files.
/// All formatting logic should use these helpers to ensure consistency.
///
/// Previously duplicated in:
/// - HealthKitManager.swift
/// - ScheduleItemView.swift
/// - EnergyInsightsView.swift
/// - TCMView.swift
/// - UserFocusBlockCardView.swift
/// - EventCardView.swift
enum FormattingHelpers {

    // MARK: - Duration Formatting

    /// Formats a time duration in seconds to human-readable string
    ///
    /// Examples:
    /// - 3600 seconds → "1h 0m"
    /// - 5400 seconds → "1h 30m"
    /// - 1800 seconds → "30m"
    /// - 30 seconds → "1m" (minimum display for completed blocks)
    ///
    /// - Parameter duration: Duration in seconds (TimeInterval)
    /// - Returns: Formatted string like "2h 30m" or "45m"
    static func formatDuration(_ duration: TimeInterval) -> String {
        let totalSeconds = Int(duration)
        let hours = totalSeconds / Int(AppConstants.Duration.oneHour)
        let minutes = (totalSeconds % Int(AppConstants.Duration.oneHour)) / 60
        
        // For completed blocks, show minimum 1 minute to avoid "0m" display
        let displayMinutes = max(1, minutes)

        if hours > 0 {
            return "\(hours)h \(displayMinutes)m"
        } else {
            return "\(displayMinutes)m"
        }
    }

    /// Formats a time duration to show only hours or minutes when appropriate
    ///
    /// Examples:
    /// - 3600 seconds → "1 hour"
    /// - 7200 seconds → "2 hours"
    /// - 1800 seconds → "30 minutes"
    ///
    /// - Parameter duration: Duration in seconds (TimeInterval)
    /// - Returns: Formatted string with singular/plural units
    static func formatDurationLong(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / Int(AppConstants.Duration.oneHour)
        let minutes = (Int(duration) % Int(AppConstants.Duration.oneHour)) / 60

        if hours > 0 && minutes > 0 {
            let hourText = hours == 1 ? "hour" : "hours"
            let minuteText = minutes == 1 ? "minute" : "minutes"
            return "\(hours) \(hourText) \(minutes) \(minuteText)"
        } else if hours > 0 {
            let hourText = hours == 1 ? "hour" : "hours"
            return "\(hours) \(hourText)"
        } else {
            let minuteText = minutes == 1 ? "minute" : "minutes"
            return "\(minutes) \(minuteText)"
        }
    }

    // MARK: - Time Range Formatting

    /// Formats a time range using hours relative to wake time
    ///
    /// Example:
    /// - formatTimeRange(start: 9, end: 11) → "9:00 AM - 11:00 AM"
    ///
    /// - Parameters:
    ///   - start: Start hour (0-23)
    ///   - end: End hour (0-23)
    /// - Returns: Formatted time range string
    static func formatTimeRange(start: Int, end: Int) -> String {
        let calendar = Calendar.current
        let now = Date()

        guard let startDate = calendar.date(bySettingHour: start, minute: 0, second: 0, of: now),
              let endDate = calendar.date(bySettingHour: end, minute: 0, second: 0, of: now) else {
            return "\(start):00 - \(end):00"
        }

        let startString = DateFormatterCache.hourMinute.string(from: startDate)
        let endString = DateFormatterCache.hourMinute.string(from: endDate)

        return "\(startString) - \(endString)"
    }
    
    /// Format a time range with Date objects
    /// - Parameters:
    ///   - start: Start date
    ///   - end: End date
    /// - Returns: Formatted time range string
    static func formatTimeRange(start: Date, end: Date) -> String {
        let startString = DateFormatterCache.hourMinute.string(from: start)
        let endString = DateFormatterCache.hourMinute.string(from: end)
        return "\(startString) - \(endString)"
    }

    /// Formats a time range with custom minutes
    ///
    /// - Parameters:
    ///   - startHour: Start hour (0-23)
    ///   - startMinute: Start minute (0-59)
    ///   - endHour: End hour (0-23)
    ///   - endMinute: End minute (0-59)
    /// - Returns: Formatted time range string
    static func formatTimeRange(startHour: Int, startMinute: Int, endHour: Int, endMinute: Int) -> String {
        let calendar = Calendar.current
        let now = Date()

        guard let startDate = calendar.date(bySettingHour: startHour, minute: startMinute, second: 0, of: now),
              let endDate = calendar.date(bySettingHour: endHour, minute: endMinute, second: 0, of: now) else {
            return "\(startHour):\(String(format: "%02d", startMinute)) - \(endHour):\(String(format: "%02d", endMinute))"
        }

        let startString = DateFormatterCache.hourMinute.string(from: startDate)
        let endString = DateFormatterCache.hourMinute.string(from: endDate)

        return "\(startString) - \(endString)"
    }

    // MARK: - Relative Time Formatting

    /// Formats a date relative to current time
    ///
    /// Examples:
    /// - Today → "Today at 2:30 PM"
    /// - Yesterday → "Yesterday at 2:30 PM"
    /// - Last week → "Monday at 2:30 PM"
    /// - Long ago → "Oct 5 at 2:30 PM"
    ///
    /// - Parameter date: The date to format
    /// - Returns: Relative time string
    static func formatRelativeTime(_ date: Date) -> String {
        let calendar = Calendar.current
        let now = Date()

        if calendar.isDateInToday(date) {
            return "Today at \(DateFormatterCache.shortTime.string(from: date))"
        } else if calendar.isDateInYesterday(date) {
            return "Yesterday at \(DateFormatterCache.shortTime.string(from: date))"
        } else if let daysAgo = calendar.dateComponents([.day], from: date, to: now).day, daysAgo < 7 {
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "EEEE"
            return "\(dayFormatter.string(from: date)) at \(DateFormatterCache.shortTime.string(from: date))"
        } else {
            return "\(DateFormatterCache.shortDate.string(from: date)) at \(DateFormatterCache.shortTime.string(from: date))"
        }
    }

    // MARK: - Sleep Duration Formatting

    /// Formats sleep duration specifically (alias for formatDuration)
    ///
    /// - Parameter duration: Sleep duration in seconds
    /// - Returns: Formatted string like "7h 30m"
    static func formatSleepDuration(_ duration: TimeInterval) -> String {
        return formatDuration(duration)
    }
}
