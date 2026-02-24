import Foundation

/// Log levels for categorizing log messages
enum LogLevel: String {
    case debug = "🔍"    // Detailed debugging information
    case info = "ℹ️"     // General information
    case warning = "⚠️"  // Warning messages
    case error = "❌"    // Error messages
    case success = "✅"  // Success messages
}

// MARK: - Energy Log Verbosity Control

/// Controls verbosity of energy calculation logs
/// Set these flags to reduce log noise during normal operation
struct EnergyLogConfig {
    /// Shared instance for global access
    static var shared = EnergyLogConfig()
    
    /// Log every hour's calculation details (very verbose - 24 logs per profile)
    /// Set to false to only log summary at end of profile generation
    var logPerHourDetails: Bool = false
    
    /// Log full input data (meals, coffee, hydration, focus blocks) for each calculation
    /// Set to false to only log counts, not full details
    var logFullInputData: Bool = false
    
    /// Log scientific pillar breakdown for each hour
    /// Set to false to only log final score
    var logPillarBreakdown: Bool = false
    
    /// Log scenario calculation details
    /// Set to false to only log scenario summaries
    var logScenarioDetails: Bool = false
    
    /// Log TCM modifier start/end for each hour
    /// Set to false to reduce noise from [TCM_MODIFIERS] logs
    var logTCMModifiers: Bool = false
    
    /// Log energy ring processing for each score display
    /// Set to false to reduce noise from [ENERGY_RING] logs
    var logEnergyRing: Bool = false
    
    /// Log timezone calculations per hour
    /// Set to false to reduce noise from [TIMEZONE] logs during backfill
    var logTimezoneDetails: Bool = false
    
    /// Log CloudKit sync operations
    /// Set to false to reduce noise from CloudKit sync messages
    var logCloudKitSync: Bool = false
    
    /// Enable all verbose logging (useful for debugging specific issues)
    mutating func enableVerbose() {
        logPerHourDetails = true
        logFullInputData = true
        logPillarBreakdown = true
        logScenarioDetails = true
        logTCMModifiers = true
        logEnergyRing = true
        logTimezoneDetails = true
        logCloudKitSync = true
    }
    
    /// Disable all verbose logging (recommended for normal operation)
    mutating func disableVerbose() {
        logPerHourDetails = false
        logFullInputData = false
        logPillarBreakdown = false
        logScenarioDetails = false
        logTCMModifiers = false
        logEnergyRing = false
        logTimezoneDetails = false
        logCloudKitSync = false
    }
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
    case permissions = "Permissions"
    case recovery = "Recovery"
    case ai = "AI"

    // 3-Pillar Mitochondrial Energy System Categories
    case mitochondrial = "Mitochondrial"
    case metabolic = "Metabolic"
    case circadian = "Circadian"
    case neural = "Neural"
    case crossTalk = "CrossTalk"
    case lightEstimation = "LightEstimation"
    case dopamine = "Dopamine"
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
        let _ = (file as NSString).lastPathComponent
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let logMessage = "\(timestamp) \(level.rawValue) [\(category.rawValue)] \(message)"

        #if DEBUG
        print(logMessage)
        #else
        // For release builds, you could add alternative logging here
        // e.g., os_log, file logging, or remote logging service
        #endif

        // TEMPORARY: Always print certain categories for testing
        // Remove this section once you confirm logging is working
        if category == .mitochondrial || category == .metabolic || category == .circadian || category == .neural || category == .crossTalk {
            print("🔍 [TEMP DEBUG] \(logMessage)")
        }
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
