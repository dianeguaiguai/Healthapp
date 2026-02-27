//
//  SentryIntegration.swift
//  CircadianOptimizerApp
//
//  Created by Claude Code on 08/10/2025.
//  P0 Task 2: Crash Reporting Integration
//

import Foundation
// Uncomment after adding Sentry package:
// import Sentry

/// Integrates Sentry crash reporting with AppLogger
/// Automatically sends errors and warnings to Sentry while maintaining local logs
struct SentryIntegration {

    /// Send breadcrumb to Sentry for user action tracking
    /// - Parameters:
    ///   - message: Description of the action
    ///   - category: Log category
    ///   - level: Breadcrumb level (uncomment SentryLevel after adding package)
    static func addBreadcrumb(_ message: String, category: LogCategory, level: String = "info") {
        // Uncomment after adding Sentry package:
        /*
        let crumb = Breadcrumb()
        crumb.message = message
        crumb.category = category.rawValue
        crumb.level = level
        crumb.timestamp = Date()
        SentrySDK.addBreadcrumb(crumb)
        */
    }

    /// Log error to Sentry
    /// - Parameters:
    ///   - message: Error message
    ///   - category: Log category
    ///   - error: Optional Error object
    ///   - file: Source file
    ///   - function: Source function
    ///   - line: Source line
    static func logError(
        _ message: String,
        category: LogCategory,
        error: Error? = nil,
        file: String,
        function: String,
        line: Int
    ) {
        // Uncomment after adding Sentry package:
        /*
        let event = Event(level: .error)
        event.message = SentryMessage(formatted: message)

        // Add context
        event.tags = [
            "category": category.rawValue,
            "file": (file as NSString).lastPathComponent,
            "function": function
        ]

        // Add exception if available
        if let error = error {
            let exception = Exception(value: error.localizedDescription, type: String(describing: type(of: error)))
            exception.stacktrace = Stacktrace(frames: [], registers: [:])
            event.exceptions = [exception]
        }

        // Send to Sentry
        SentrySDK.capture(event: event)
        */
    }

    /// Set custom user context
    /// - Parameter properties: Dictionary of user properties (anonymous only!)
    static func setUserContext(_ properties: [String: String]) {
        // Uncomment after adding Sentry package:
        /*
        SentrySDK.configureScope { scope in
            for (key, value) in properties {
                scope.setContext(value: [key: value], key: "user_context")
            }
        }
        */
    }

    /// Track performance of key operations
    /// - Parameter operation: Operation name (e.g., "focus_block_creation")
    /// - Returns: Transaction to finish when operation completes
    static func startTransaction(_ operation: String) -> Any? {
        // Uncomment after adding Sentry package:
        /*
        let transaction = SentrySDK.startTransaction(name: operation, operation: operation)
        return transaction
        */
        return nil
    }

    /// Log key app state changes
    static func logAppState(_ state: String, details: [String: Any] = [:]) {
        // Uncomment after adding Sentry package:
        /*
        SentrySDK.configureScope { scope in
            scope.setContext(value: details, key: state)
        }
        addBreadcrumb("App state: \(state)", category: .mainApp)
        */
    }
}

// MARK: - Enhanced AppLogger with Sentry Integration

extension AppLogger {

    /// Log error with automatic Sentry reporting
    static func error(
        _ message: String,
        category: LogCategory = .general,
        error: Error? = nil,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        // Local logging (existing)
        log(message, level: .error, category: category, file: file, function: function, line: line)

        // Send to Sentry (only errors)
        SentryIntegration.logError(
            message,
            category: category,
            error: error,
            file: file,
            function: function,
            line: line
        )
    }

    /// Log warning with breadcrumb
    static func warning(
        _ message: String,
        category: LogCategory = .general,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        log(message, level: .warning, category: category, file: file, function: function, line: line)
        // SentryIntegration.addBreadcrumb(message, category: category, level: .warning)
    }

    /// Log success with breadcrumb
    static func success(
        _ message: String,
        category: LogCategory = .general,
        file: String = #file,
        function: String = #function,
        line: Int = #line
    ) {
        log(message, level: .success, category: category, file: file, function: function, line: line)
        // SentryIntegration.addBreadcrumb(message, category: category, level: .info)
    }
}

// MARK: - Key Integration Points

/// Add these calls at critical points in your app:

extension SentryIntegration {

    /// Call when focus block is created
    static func trackFocusBlockCreated(type: String, duration: TimeInterval) {
        addBreadcrumb("Focus block created: \(type) for \(Int(duration/60))min", category: LogCategory.focusBlock)

        // Track performance (optional)
        // let transaction = startTransaction("focus_block_creation")
        // ... perform creation ...
        // transaction?.finish()
    }

    /// Call when goal is selected
    static func trackGoalSelected(goal: String) {
        addBreadcrumb("Goal selected: \(goal)", category: LogCategory.general)
        setUserContext(["active_goals": goal])
    }

    /// Call when baseline is established
    static func trackBaselineEstablished(blocksCount: Int) {
        addBreadcrumb("Baseline established with \(blocksCount) blocks", category: LogCategory.general)
        setUserContext(["baseline_blocks": "\(blocksCount)"])
    }

    /// Call on app launch
    static func trackAppLaunch() {
        addBreadcrumb("App launched", category: LogCategory.mainApp, level: "info")
        logAppState("app_launch", details: [
            "timestamp": Date().timeIntervalSince1970,
            "timezone": TimeZone.current.identifier
        ])
    }

    /// Call when permissions are granted/denied
    static func trackPermission(type: String, granted: Bool) {
        addBreadcrumb("Permission \(type): \(granted ? "granted" : "denied")", category: LogCategory.general)
    }
}

// MARK: - Test Crash Helper (Development Only)

#if DEBUG
struct CrashTestHelper {

    /// Trigger test crash to verify Sentry integration
    /// WARNING: Only use in development builds!
    static func triggerTestCrash() {
        // Uncomment after adding Sentry package:
        // SentrySDK.crash()

        // Alternative: Force unwrap nil
        // let test: String? = nil
        // _ = test!
    }

    /// Send test error to Sentry
    static func sendTestError() {
        AppLogger.error("This is a test error from CrashTestHelper", category: .general)
    }

    /// Send test warning
    static func sendTestWarning() {
        AppLogger.warning("This is a test warning from CrashTestHelper", category: .general)
    }
}
#endif
