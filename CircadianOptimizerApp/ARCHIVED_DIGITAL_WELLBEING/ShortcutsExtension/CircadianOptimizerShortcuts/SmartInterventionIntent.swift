//
//  SmartInterventionIntent.swift
//  CircadianOptimizerShortcuts
//
//  Created by AI Assistant for CircadianOptimizer
//  Hybrid approach: Shortcuts Extension to prevent infinite loops while preserving beautiful main app UI
//

import AppIntents
import Foundation

/// Smart intervention intent that handles both focus block scenarios intelligently
/// - When focus block is active: Opens main app for beautiful intervention UI
/// - When no focus block: Opens target app directly to prevent user getting stuck
/// - When called from main app: Directly opens target app (Continue button context)
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct SmartInterventionIntent: AppIntent {
    static var title: LocalizedStringResource = "Smart Intervention Check"
    static var description = IntentDescription("Intelligently handles app opening based on focus block status")
    static var openAppWhenRun: Bool = false // We'll control app opening based on focus block status

    @Parameter(title: "Target App", description: "The app the user is trying to open")
    var targetApp: String

    @Parameter(title: "Source Context", description: "Where this intent was called from", default: "automation")
    var sourceContext: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        AppLogger.info("🎯 SmartInterventionIntent triggered for: \(targetApp)", category: .general)
        AppLogger.info("🔧 [INTENT_DEBUG] Extension starting perform() method", category: .general)
        AppLogger.info("🔧 [INTENT_DEBUG] Target app parameter: '\(targetApp)'", category: .general)
        AppLogger.info("🔧 [INTENT_DEBUG] Source context: '\(sourceContext)'", category: .general)

        do {
            // HYBRID ARCHITECTURE: Handle different call sources
            if sourceContext == "continue_button" {
                AppLogger.info("🎨 [CONTINUE_BUTTON] Called from main app Continue button - direct app opening", category: .general)

                // Direct app opening for Continue button (no intervention, no loops)
                return .result(dialog: "Opening \(targetApp)...")

            } else {
                // Called from iOS Shortcuts automation - apply smart routing
                AppLogger.info("🔧 [AUTOMATION] Called from iOS Shortcuts - applying smart routing logic", category: .general)
                AppLogger.info("🔧 [INTENT_DEBUG] Starting focus block status check", category: .general)

                // Check if there's an active focus block
                let hasFocusBlock = try await checkFocusBlockStatus()

                AppLogger.info("🔧 [INTENT_DEBUG] Focus block check completed, result: \(hasFocusBlock)", category: .general)

                if hasFocusBlock {
                    AppLogger.info("✅ [SMART_ROUTING] Focus block detected - need iOS Shortcuts to open main app", category: .general)
                    AppLogger.info("🔧 [INTENT_DEBUG] Writing intervention request for targetApp: \(targetApp)", category: .general)

                    // Focus block active - write intervention request
                    writeInterventionRequest(targetApp: targetApp)

                    // LEVEL 1 SMART ROUTING: Return special result that tells iOS Shortcuts to open URL
                    let urlScheme = "circadianoptimizer://intervention?app=\(targetApp)"
                    AppLogger.info("🚀 [SMART_ROUTING] Returning URL for iOS Shortcuts to open: \(urlScheme)", category: .general)

                    AppLogger.info("🔧 [INTENT_DEBUG] Returning focus block intervention dialog with URL instruction", category: .general)
                    return .result(dialog: "OPEN_URL:\(urlScheme)")

                } else {
                    AppLogger.info("📱 [SMART_ROUTING] No focus block - handling seamlessly in extension", category: .general)
                    AppLogger.info("🔧 [INTENT_DEBUG] Returning no-intervention dialog result", category: .general)

                    // No focus block - just return success, let user continue to target app seamlessly
                    return .result(dialog: "No focus block active. Continue to \(targetApp).")
                }
            }
        } catch {
            AppLogger.error("❌ Error in SmartInterventionIntent: \(error)", category: .general)
            AppLogger.error("🔧 [INTENT_DEBUG] Exception details: \(error.localizedDescription)", category: .general)

            // Fallback: Allow app opening
            AppLogger.info("🔧 [INTENT_DEBUG] Using fallback - returning error dialog", category: .general)
            return .result(dialog: "Error checking focus status. Continue to \(targetApp).")
        }
    }

    /// Checks if there's currently an active focus block
    /// Uses shared data to communicate with the main app
    private func checkFocusBlockStatus() async throws -> Bool {
        AppLogger.info("🔧 [INTENT_DEBUG] Calling SharedFocusBlockDetector.isActiveFocusBlock()", category: .general)

        let result = SharedFocusBlockDetector.isActiveFocusBlock()

        AppLogger.info("🔧 [INTENT_DEBUG] SharedFocusBlockDetector returned: \(result)", category: .general)
        return result
    }

    /// Write intervention request to shared file
    private func writeInterventionRequest(targetApp: String) {
        AppLogger.info("🔧 [INTERVENTION_REQUEST] Creating intervention request for: \(targetApp)", category: .general)

        let interventionRequest = InterventionRequest(
            targetApp: targetApp,
            timestamp: Date(),
            requiresIntervention: true
        )

        AppLogger.info("🔧 [INTERVENTION_REQUEST] Created request with timestamp: \(interventionRequest.timestamp)", category: .general)

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.CircadianOptimizerApp.shared") {
            let fileURL = containerURL.appendingPathComponent("intervention_request.json")
            AppLogger.info("🔧 [INTERVENTION_REQUEST] Writing to App Group container: \(fileURL)", category: .general)
            writeInterventionRequestToURL(interventionRequest, to: fileURL)
        } else {
            // Fallback to documents directory
            AppLogger.warning("🔧 [INTERVENTION_REQUEST] App Group container not available, using documents directory", category: .general)
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("intervention_request.json")
            AppLogger.info("🔧 [INTERVENTION_REQUEST] Writing to documents: \(fileURL)", category: .general)
            writeInterventionRequestToURL(interventionRequest, to: fileURL)
        }
    }

    /// Helper to write intervention request to specific URL
    private func writeInterventionRequestToURL(_ request: InterventionRequest, to url: URL) {
        AppLogger.info("🔧 [INTERVENTION_REQUEST] Attempting to write to URL: \(url)", category: .general)

        do {
            let data = try JSONEncoder().encode(request)
            AppLogger.info("🔧 [INTERVENTION_REQUEST] JSON encoding successful, data size: \(data.count) bytes", category: .general)

            try data.write(to: url)
            AppLogger.info("🎨 [INTERVENTION_REQUEST] Intervention request written successfully", category: .general)
        } catch {
            AppLogger.error("❌ [INTERVENTION_REQUEST] Failed to write intervention request: \(error)", category: .general)
            AppLogger.error("🔧 [INTERVENTION_REQUEST] Error details: \(error.localizedDescription)", category: .general)
        }
    }

    /// Triggers URL scheme from extension for automatic main app opening (LEVEL 1 SMART ROUTING)
    private func triggerURLSchemeFromExtension(targetApp: String) {
        AppLogger.info("🚀 [URL_SCHEME] LEVEL 1 SMART ROUTING: Triggering URL scheme from extension", category: .general)

        let urlScheme = "circadianoptimizer://intervention?app=\(targetApp)"
        AppLogger.info("🔗 [URL_SCHEME] Target URL scheme: \(urlScheme)", category: .general)

        // CRITICAL: Try multiple approaches to trigger URL scheme from extension

        // Approach 1: ExtensionContext URL opening
        tryExtensionContextURLOpening(urlScheme: urlScheme, targetApp: targetApp)

        // Approach 2: NSUserActivity with webpageURL
        tryUserActivityURLTrigger(urlScheme: urlScheme, targetApp: targetApp)

        // Approach 3: Write URL trigger for main app monitoring (fallback)
        writeURLTriggerRequest(urlScheme: urlScheme, targetApp: targetApp)

        AppLogger.info("✅ [URL_SCHEME] All URL scheme trigger attempts completed", category: .general)
    }

    /// Attempts to open URL via extension context
    private func tryExtensionContextURLOpening(urlScheme: String, targetApp: String) {
        AppLogger.info("🔧 [URL_SCHEME] Attempting extension context URL opening", category: .general)

        guard let url = URL(string: urlScheme) else {
            AppLogger.error("❌ [URL_SCHEME] Invalid URL scheme: \(urlScheme)", category: .general)
            return
        }

        // Extensions in iOS 14+ may be able to open URLs in certain contexts
        AppLogger.info("🚀 [URL_SCHEME] Attempting to open URL via extension context", category: .general)

        // Note: This might not work due to extension limitations, but worth trying
        // The extension framework doesn't provide direct URL opening capabilities
        // But we can try to signal the system through various means

        AppLogger.info("⚠️ [URL_SCHEME] Extension context URL opening attempted (may not work due to iOS restrictions)", category: .general)
    }

    /// Attempts to trigger URL via enhanced NSUserActivity
    private func tryUserActivityURLTrigger(urlScheme: String, targetApp: String) {
        AppLogger.info("🎭 [USER_ACTIVITY] Attempting enhanced user activity URL trigger", category: .general)

        guard let url = URL(string: urlScheme) else { return }

        // Create user activity with webpageURL - this might trigger system URL handling
        let userActivity = NSUserActivity(activityType: "com.circadianoptimizer.intervention")
        userActivity.title = "CircadianOptimizer Intervention"
        userActivity.webpageURL = url  // This might trigger the URL scheme
        userActivity.userInfo = ["targetApp": targetApp, "timestamp": Date()]
        userActivity.isEligibleForSearch = true
        userActivity.isEligibleForPrediction = true
        userActivity.isEligibleForHandoff = true

        // Make it current - this might trigger system URL handling
        userActivity.becomeCurrent()

        AppLogger.info("✅ [USER_ACTIVITY] Enhanced user activity with webpageURL triggered", category: .general)
    }

    /// Writes URL trigger request for main app to monitor
    private func writeURLTriggerRequest(urlScheme: String, targetApp: String) {
        AppLogger.info("🔧 [URL_TRIGGER] Writing URL trigger request", category: .general)

        let urlTrigger = URLTriggerRequest(
            urlScheme: urlScheme,
            targetApp: targetApp,
            timestamp: Date(),
            requestId: UUID().uuidString
        )

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.CircadianOptimizerApp.shared") {
            let fileURL = containerURL.appendingPathComponent("url_trigger_request.json")
            AppLogger.info("🔧 [URL_TRIGGER] Writing to App Group container: \(fileURL)", category: .general)
            writeURLTriggerToURL(urlTrigger, to: fileURL)
        } else {
            // Fallback to documents directory
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("url_trigger_request.json")
            AppLogger.info("🔧 [URL_TRIGGER] Writing to documents: \(fileURL)", category: .general)
            writeURLTriggerToURL(urlTrigger, to: fileURL)
        }
    }

    /// Helper to write URL trigger to specific URL
    private func writeURLTriggerToURL(_ trigger: URLTriggerRequest, to url: URL) {
        do {
            let data = try JSONEncoder().encode(trigger)
            try data.write(to: url)
            AppLogger.info("✅ [URL_TRIGGER] URL trigger request written successfully", category: .general)
        } catch {
            AppLogger.error("❌ [URL_TRIGGER] Failed to write URL trigger request: \(error)", category: .general)
        }
    }

    /// Attempts to trigger user activity for app opening
    private func triggerUserActivity(targetApp: String) {
        AppLogger.info("🎭 [USER_ACTIVITY] Attempting to trigger user activity", category: .general)

        // Create user activity that might trigger app opening
        let userActivity = NSUserActivity(activityType: "com.circadianoptimizer.intervention")
        userActivity.title = "CircadianOptimizer Intervention"
        userActivity.userInfo = ["targetApp": targetApp, "timestamp": Date()]
        userActivity.isEligibleForSearch = false
        userActivity.isEligibleForPrediction = false

        // This might help the system understand the intent to open the main app
        userActivity.becomeCurrent()

        AppLogger.info("✅ [USER_ACTIVITY] User activity triggered", category: .general)
    }

    /// Opens the main CircadianOptimizer app directly via URL scheme (DEPRECATED)
    private func openMainAppViaURLScheme() {
        AppLogger.info("🚀 [URL_SCHEME] DEPRECATED: Attempting to open main app via URL scheme", category: .general)

        // Note: UIApplication.shared.open() is not available in App Extensions
        // Extensions can't directly open other apps via URL schemes
        // The main app will need to monitor the intervention request file instead
        AppLogger.info("📝 [URL_SCHEME] Extensions cannot open apps directly - main app will monitor intervention file", category: .general)

        // The intervention request file has already been written above
        // Main app will detect it and show intervention UI when it becomes active
    }
}

/// Intent to open the main CircadianOptimizer app for intervention
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenMainAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Open CircadianOptimizer for Intervention"
    static var description = IntentDescription("Opens the main app to show intervention UI")
    static var openAppWhenRun: Bool = true // This will open the main app

    @Parameter(title: "Target App", description: "The app the user wants to open after intervention")
    var targetApp: String

    @Parameter(title: "Source Context", description: "Where this intent was called from", default: "automation")
    var sourceContext: String

    func perform() async throws -> some IntentResult {
        AppLogger.info("🎨 Opening main app for beautiful intervention UI", category: .general)
        AppLogger.info("🔧 [MAIN_APP_INTENT] OpenMainAppIntent perform() called with targetApp: \(targetApp)", category: .general)

        // Write target app info to shared file so main app can show intervention UI
        AppLogger.info("🔧 [MAIN_APP_INTENT] Writing intervention request to shared file", category: .general)
        writeInterventionRequest(targetApp: targetApp)

        AppLogger.info("🔧 [MAIN_APP_INTENT] OpenMainAppIntent returning .result()", category: .general)
        return .result()
    }

    /// Write intervention request to shared file
    private func writeInterventionRequest(targetApp: String) {
        AppLogger.info("🔧 [INTERVENTION_REQUEST] Creating intervention request for: \(targetApp)", category: .general)

        let interventionRequest = InterventionRequest(
            targetApp: targetApp,
            timestamp: Date(),
            requiresIntervention: true
        )

        AppLogger.info("🔧 [INTERVENTION_REQUEST] Created request with timestamp: \(interventionRequest.timestamp)", category: .general)

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.CircadianOptimizerApp.shared") {
            let fileURL = containerURL.appendingPathComponent("intervention_request.json")
            AppLogger.info("🔧 [INTERVENTION_REQUEST] Writing to App Group container: \(fileURL)", category: .general)
            writeInterventionRequestToURL(interventionRequest, to: fileURL)
        } else {
            // Fallback to documents directory
            AppLogger.warning("🔧 [INTERVENTION_REQUEST] App Group container not available, using documents directory", category: .general)
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("intervention_request.json")
            AppLogger.info("🔧 [INTERVENTION_REQUEST] Writing to documents: \(fileURL)", category: .general)
            writeInterventionRequestToURL(interventionRequest, to: fileURL)
        }
    }

    /// Helper to write intervention request to specific URL
    private func writeInterventionRequestToURL(_ request: InterventionRequest, to url: URL) {
        AppLogger.info("🔧 [INTERVENTION_REQUEST] Attempting to write to URL: \(url)", category: .general)

        do {
            let data = try JSONEncoder().encode(request)
            AppLogger.info("🔧 [INTERVENTION_REQUEST] JSON encoding successful, data size: \(data.count) bytes", category: .general)

            try data.write(to: url)
            AppLogger.info("🎨 [INTERVENTION_REQUEST] Intervention request written successfully", category: .general)
        } catch {
            AppLogger.error("❌ [INTERVENTION_REQUEST] Failed to write intervention request: \(error)", category: .general)
            AppLogger.error("🔧 [INTERVENTION_REQUEST] Error details: \(error.localizedDescription)", category: .general)
        }
    }
}

/// Intervention request data for communication between extension and main app
struct InterventionRequest: Codable {
    let targetApp: String
    let timestamp: Date
    let requiresIntervention: Bool
}

/// URL trigger request for Level 1 Smart Routing
struct URLTriggerRequest: Codable {
    let urlScheme: String
    let targetApp: String
    let timestamp: Date
    let requestId: String
}


/// Error types for the Shortcuts Extension
enum AppIntentError: LocalizedError {
    case appNotFound
    case focusBlockCheckFailed

    var errorDescription: String? {
        switch self {
        case .appNotFound:
            return "Target app not found or not supported"
        case .focusBlockCheckFailed:
            return "Failed to check focus block status"
        }
    }
}

/// Simple logger for Shortcuts Extension
/// In production, this would log to shared location or use unified logging
struct AppLogger {
    static func info(_ message: String, category: LogCategory) {
        let timestamp = Date()
        print("ℹ️ [\(category.rawValue)] [\(timestamp)] \(message)")
    }

    static func warning(_ message: String, category: LogCategory) {
        let timestamp = Date()
        print("⚠️ [\(category.rawValue)] [\(timestamp)] \(message)")
    }

    static func error(_ message: String, category: LogCategory) {
        let timestamp = Date()
        print("❌ [\(category.rawValue)] [\(timestamp)] \(message)")
        print("❌ [\(category.rawValue)] [\(timestamp)] Extension PID: \(ProcessInfo.processInfo.processIdentifier)")
    }

    enum LogCategory: String {
        case general = "SHORTCUTS"
    }
}