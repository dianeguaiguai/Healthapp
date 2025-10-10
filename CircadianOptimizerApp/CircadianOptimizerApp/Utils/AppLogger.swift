import Foundation

/// Log levels for categorizing log messages
enum LogLevel: String {
    case debug = "🔍"    // Detailed debugging information
    case info = "ℹ️"     // General information
    case warning = "⚠️"  // Warning messages
    case error = "❌"    // Error messages
    case success = "✅"  // Success messages
}

/// Log categories for organizing logs by feature area
enum LogCategory: String {
    case feedback = "Feedback"
    case schedule = "Schedule"
    case energy = "Energy"
    case mainApp = "MainApp"
    case focusBlock = "FocusBlock"
    case tcm = "TCM"
    case calendar = "Calendar"
    case health = "Health"
    case location = "Location"
    case performance = "Performance"
    case preferences = "Preferences"
    case insights = "Insights"
    case goals = "Goals"
    case general = "General"
}

/// Centralized logging system for the app
/// Replaces scattered print statements with organized, categorized logging
struct AppLogger {

    /// Log a message with specified level and category
    ///
    /// - Parameters:
    ///   - message: The message to log
    ///   - level: Log level (debug, info, warning, error, success)
    ///   - category: Category for organizing logs
    ///   - file: Source file (auto-populated)
    ///   - function: Source function (auto-populated)
    ///   - line: Source line number (auto-populated)
    static func log(
        _ message: String,
        level: LogLevel = .debug,
        category: LogCategory = .general,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        #if DEBUG
        let filename = (file as NSString).lastPathComponent
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        print("\(timestamp) \(level.rawValue) [\(category.rawValue)] \(message)")
        #endif
    }

    /// Convenience method for debug logs
    static func debug(_ message: String, category: LogCategory = .general) {
        log(message, level: .debug, category: category)
    }

    /// Convenience method for info logs
    static func info(_ message: String, category: LogCategory = .general) {
        log(message, level: .info, category: category)
    }

    /// Convenience method for warning logs
    static func warning(_ message: String, category: LogCategory = .general) {
        log(message, level: .warning, category: category)
    }

    /// Convenience method for error logs
    static func error(_ message: String, category: LogCategory = .general) {
        log(message, level: .error, category: category)
    }

    /// Convenience method for success logs
    static func success(_ message: String, category: LogCategory = .general) {
        log(message, level: .success, category: category)
    }
}
