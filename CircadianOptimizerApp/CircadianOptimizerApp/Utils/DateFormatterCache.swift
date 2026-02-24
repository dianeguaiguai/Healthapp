import Foundation

/// Centralized cache for DateFormatter instances
///
/// DateFormatter creation is expensive (~1000x slower than reusing cached instances).
/// All date/time formatting in the app should use these cached formatters for optimal performance.
///
/// Usage:
/// ```swift
/// let timeString = DateFormatterCache.shortTime.string(from: date)
/// let dateString = DateFormatterCache.longDate.string(from: date)
/// ```
enum DateFormatterCache {

    // MARK: - Time Formatters

    /// Short time format (e.g., "2:30 PM")
    /// Used for: General time display throughout the app
    static let shortTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()

    /// Hour and minute format (e.g., "2:30 PM", "14:30")
    /// Used for: Time range displays, meal timing, caffeine timing
    static let hourMinute: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    /// 24-hour format (e.g., "14:30")
    /// Used for: Debug logging, backend communication
    static let time24Hour: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    // MARK: - Date Formatters

    /// Short date format (e.g., "5 Oct", "23 Dec")
    /// Used for: Schedule view date headers, compact date displays
    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    /// Long date format (e.g., "Monday, October 5")
    /// Used for: Schedule view full date headers
    static let longDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter
    }()

    /// Date key format (e.g., "2025-10-05")
    /// Used for: Dictionary keys, data storage, unique identifiers
    static let dateKey: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Day of week abbreviated (e.g., "Mon", "Tue")
    /// Used for: Weekly charts, day labels
    static let dayOfWeekShort: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }()

    /// Day of week single letter (e.g., "M", "T", "W")
    /// Used for: Compact weekly views
    static let dayOfWeekLetter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return formatter
    }()

    // MARK: - Combined Formatters

    /// Short date and time (e.g., "Mon 14:30")
    /// Used for: Alternative time slots in recommendations
    static let shortDateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "E HH:mm"
        return formatter
    }()

    /// ISO 8601 format (e.g., "2025-10-05T14:30:00Z")
    /// Used for: API communication, data export
    static let iso8601: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter
    }()

    /// Full date and time format (e.g., "Monday, October 5, 2025 at 2:30 PM")
    /// Used for: Detailed timestamps, reports, audit logs
    static let fullDateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        return formatter
    }()
}
