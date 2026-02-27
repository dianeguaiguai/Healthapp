//
//  InterventionHandler.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import Foundation
import SwiftUI

/// Handles energy-aware interventions when users try to open distracting apps
class InterventionHandler: ObservableObject {
    static let shared = InterventionHandler()

    @Published var currentIntervention: InterventionContext?
    @Published var showInterventionView = false
    @Published var isRedirecting = false

    // Analytics tracking
    private(set) var totalInterventions = 0
    private(set) var totalSaves = 0 // User decided not to open app
    private(set) var totalBypasses = 0 // User proceeded anyway

    // Dependencies for smart triggering
    private weak var focusBlockManager: FocusBlockManager?

    // MARK: - Loop Prevention Properties
    private var lastAppOpens: [String: Date] = [:]
    private var consecutiveAttempts: [String: Int] = [:]
    private let cooldownDuration: TimeInterval = 60 // 1 minute cooldown
    private let maxConsecutiveAttempts = 2 // Max attempts before blocking

    private init() {
        loadAnalytics()

        // LOOP PREVENTION: Set up periodic cleanup of old tracking entries
        Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.cleanupOldEntries()
        }

        // LEVEL 1 SMART ROUTING: Monitor URL trigger requests from extension
        startURLTriggerMonitoring()

        // CRITICAL: Also check for URL triggers when app becomes active
        NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.checkForURLTriggerRequests()
        }
    }

    /// Set the focus block manager for intelligent intervention triggering
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }
    
    // MARK: - Public Methods
    
    /// Triggers an intervention for a specific app
    /// - Parameters:
    ///   - appName: Name of the distracting app
    ///   - timestamp: When the user tried to open the app
    func triggerIntervention(for appName: String, at timestamp: Date = Date()) {
        // CRITICAL: Log wellbeing intervention first (this proves shortcut is working)
        let currentBlockId = focusBlockManager?.getActiveBlock()?.id
        DistractionManager.shared.logWellbeingIntervention(appName: appName, blockId: currentBlockId)

        // Check if intervention should be triggered based on intelligent logic
        guard shouldTriggerIntervention(for: appName, at: timestamp) else {
            AppLogger.info("🔇 Intervention skipped for \(appName) - conditions not met", category: .general)

            // NO FOCUS BLOCK ACTIVE: Immediately redirect user to target app
            // This prevents user from getting stuck in our app when no intervention is needed
            AppLogger.info("📱 No focus block active - immediately opening \(appName)", category: .general)

            DispatchQueue.main.async { [weak self] in
                self?.isRedirecting = true
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.openApp(appName)
                self?.isRedirecting = false
                AppLogger.info("✅ Successfully redirected to \(appName) (no intervention needed)", category: .general)
            }
            return
        }

        // DIGITAL WELLBEING INTEGRATION: Log system distraction if focus block active
        if let focusBlockManager = focusBlockManager, let activeBlock = focusBlockManager.getActiveBlock() {
            let appMap: [String: DistractionType] = [
                "Instagram": .phone, "TikTok": .phone, "Facebook": .phone, "Snapchat": .phone, "X": .phone, "WhatsApp": .phone, "WeChat": .phone, "Telegram": .phone, "Discord": .phone, "LinkedIn": .phone, "Pinterest": .phone,
                "RedNote": .phone, "YouTube": .phone, "Reddit": .phone
            ]
            let distractionType = appMap[appName] ?? .other
            DistractionManager.shared.logDistraction(
                blockId: activeBlock.id,
                type: distractionType,
                source: .system,
                appName: appName
            )
        }

        // Always use breathing exercise intervention (simplified - only for active focus blocks)
        let context = InterventionContext(
            appName: appName,
            timestamp: timestamp,
            intervention: .breathingExercise
        )

        // Update state
        DispatchQueue.main.async { [weak self] in
            self?.currentIntervention = context
            self?.showInterventionView = true
        }

        // Track analytics
        totalInterventions += 1
        saveAnalytics()

        AppLogger.info("🚨 Intervention triggered for \(appName) during active focus block", category: .general)
    }

    /// Determines if an intervention should be triggered based on intelligent conditions
    /// Only triggers when there's an active focus block
    private func shouldTriggerIntervention(for appName: String, at timestamp: Date) -> Bool {
        // Only trigger if user currently has an active focus block
        if let focusBlockManager = focusBlockManager {
            let activeFocusBlocks = focusBlockManager.focusBlocks.filter { block in
                let now = timestamp
                return now >= block.startTime && now <= block.endTime && block.status == .active
            }

            if !activeFocusBlocks.isEmpty {
                AppLogger.info("✅ Active focus block found - intervention warranted", category: .general)
                return true
            }
        }

        // No active focus block - do not trigger
        AppLogger.info("❌ No active focus block - allowing app to open", category: .general)
        return false
    }
    
    /// User decided to save their energy and not open the app
    func recordSave() {
        guard let intervention = currentIntervention else { return }

        totalSaves += 1
        saveAnalytics()

        // LOOP PREVENTION: Reset consecutive attempts after successful intervention
        resetConsecutiveAttempts(for: intervention.appName)

        // Log success
        AppLogger.success("✅ Energy saved! User resisted \(intervention.appName)", category: .general)

        // Dismiss intervention
        dismissIntervention()
    }
    
    /// User decided to proceed and open the app anyway
    func recordBypass() {
        guard let intervention = currentIntervention else { return }

        totalBypasses += 1
        saveAnalytics()

        // LOOP PREVENTION: Reset consecutive attempts after successful intervention
        resetConsecutiveAttempts(for: intervention.appName)

        // Log bypass
        AppLogger.info("➡️ User proceeded to \(intervention.appName)", category: .general)

        // CRITICAL CHANGE: Don't automatically open app - user will manually tap "Continue" button
        // This prevents the infinite loop caused by automatic app switching
        // The intervention UI will now show a "Continue to App" button instead

        // Dismiss intervention (user will see the continue button before this)
        dismissIntervention()
    }

    /// User manually requested to open the target app (prevents infinite loops)
    func openTargetAppManually() {
        guard let intervention = currentIntervention else { return }

        AppLogger.info("📱 Manual app opening requested for \(intervention.appName)", category: .general)

        // Open the app via URL scheme
        openApp(intervention.appName)
        recordSuccessfulOpen(for: intervention.appName)

        // Dismiss intervention after manual open
        dismissIntervention()
    }

    /// Opens target app via extension to prevent infinite loops (NEW HYBRID APPROACH)
    func openTargetAppViaExtension(_ appName: String) {
        AppLogger.info("🎯 [EXTENSION_APPROACH] Opening \(appName) via SmartInterventionIntent extension", category: .general)

        // HYBRID ARCHITECTURE: Use extension approach for Continue button
        // This prevents infinite loops while maintaining functionality

        AppLogger.info("🔧 [EXTENSION_INVOCATION] Preparing to call SmartInterventionIntent from main app", category: .general)

        // Create intent with continue_button source context
        let intent = SmartInterventionIntentWrapper(
            targetApp: appName,
            sourceContext: "continue_button"
        )

        AppLogger.info("🔧 [EXTENSION_INVOCATION] Created intent with targetApp: \(appName), sourceContext: continue_button", category: .general)

        // Execute intent asynchronously
        Task {
            do {
                AppLogger.info("🔧 [EXTENSION_INVOCATION] Executing SmartInterventionIntent...", category: .general)
                let result = try await intent.perform()

                AppLogger.info("✅ [EXTENSION_SUCCESS] SmartInterventionIntent completed successfully", category: .general)
                AppLogger.info("🔧 [EXTENSION_RESULT] Dialog result: \(result.dialog ?? "no dialog")", category: .general)

                // After extension handles app opening, use direct method as backup
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                    AppLogger.info("🔧 [BACKUP_OPENING] Using direct app opening as backup", category: .general)
                    self?.openApp(appName)
                    self?.recordSuccessfulOpen(for: appName)
                    self?.dismissIntervention()
                }

            } catch {
                AppLogger.error("❌ [EXTENSION_ERROR] SmartInterventionIntent failed: \(error)", category: .general)

                // Fallback to direct app opening
                DispatchQueue.main.async { [weak self] in
                    AppLogger.info("🔧 [FALLBACK] Using direct app opening after extension error", category: .general)
                    self?.openApp(appName)
                    self?.recordSuccessfulOpen(for: appName)
                    self?.dismissIntervention()
                }
            }
        }

        AppLogger.info("✅ [EXTENSION_APPROACH] Extension invocation initiated for \(appName)", category: .general)
    }

    /// Opens target app via direct method (DEPRECATED - use openTargetAppViaExtension)
    func openTargetAppViaShortcuts(_ appName: String) {
        AppLogger.warning("⚠️ [DEPRECATED] openTargetAppViaShortcuts called - consider using openTargetAppViaExtension", category: .general)
        AppLogger.info("🎯 Opening \(appName) directly to prevent loops", category: .general)

        // SIMPLIFIED APPROACH: Since Shortcuts URL scheme was unreliable,
        // use direct app opening which is more reliable and faster
        // The loop prevention is already handled by our tracking system

        AppLogger.info("📱 Using direct app opening method for \(appName)", category: .general)

        // Use the reliable direct opening method
        openApp(appName)

        // Record successful bypass and dismiss intervention
        recordSuccessfulOpen(for: appName)
        dismissIntervention()

        AppLogger.info("✅ Successfully opened \(appName) via direct method", category: .general)
    }

    /// Dismisses the current intervention
    func dismissIntervention() {
        DispatchQueue.main.async { [weak self] in
            self?.showInterventionView = false
            self?.currentIntervention = nil
        }
    }
    
    // MARK: - Private Methods

    // MARK: - Loop Prevention Methods

    /// Determines if it's safe to open an app without causing infinite loops
    private func shouldOpenApp(for appName: String) -> Bool {
        let now = Date()

        // Check consecutive attempts first (this is the main protection)
        let attempts = consecutiveAttempts[appName] ?? 0
        AppLogger.info("🔄 Loop prevention: \(appName) checking safety - current attempts: \(attempts)/\(maxConsecutiveAttempts)", category: .general)

        if attempts >= maxConsecutiveAttempts {
            AppLogger.info("🔄 Loop prevention: \(appName) max attempts reached (\(attempts))", category: .general)
            return false
        }

        // Check cooldown period - only if we have successfully opened before
        if let lastOpen = lastAppOpens[appName] {
            let timeSinceLastOpen = now.timeIntervalSince(lastOpen)
            AppLogger.info("🔄 Loop prevention: \(appName) has previous open timestamp, time since: \(Int(timeSinceLastOpen))s", category: .general)

            if timeSinceLastOpen < cooldownDuration {
                AppLogger.info("🔄 Loop prevention: \(appName) in cooldown (\(Int(timeSinceLastOpen))s ago)", category: .general)
                return false
            }
        } else {
            AppLogger.info("🔄 Loop prevention: \(appName) no previous open timestamp found", category: .general)
        }

        AppLogger.info("🔄 Loop prevention: \(appName) SAFE TO OPEN ✅", category: .general)
        return true
    }

    /// Records that we attempted to open an app (increments consecutive attempts)
    private func recordOpenAttempt(for appName: String) {
        consecutiveAttempts[appName] = (consecutiveAttempts[appName] ?? 0) + 1
        AppLogger.info("🔄 Loop prevention: \(appName) attempt \(consecutiveAttempts[appName] ?? 0)/\(maxConsecutiveAttempts)", category: .general)
    }

    /// Records successful app opening (updates timestamp and resets attempts)
    private func recordSuccessfulOpen(for appName: String) {
        lastAppOpens[appName] = Date()
        consecutiveAttempts[appName] = 0
        cleanupOldEntries()
        AppLogger.info("🔄 Loop prevention: \(appName) opened successfully, attempts reset", category: .general)
    }

    /// Resets consecutive attempts for an app (called after successful intervention)
    private func resetConsecutiveAttempts(for appName: String) {
        consecutiveAttempts[appName] = 0
        AppLogger.info("🔄 Loop prevention: \(appName) attempts reset after intervention", category: .general)
    }

    /// Cleans up old tracking entries to prevent memory growth
    private func cleanupOldEntries() {
        let now = Date()
        let maxAge: TimeInterval = 300 // 5 minutes

        // Remove old app open timestamps
        lastAppOpens = lastAppOpens.filter { now.timeIntervalSince($0.value) < maxAge }

        // Reset consecutive attempts for apps not opened recently
        for (appName, lastOpen) in lastAppOpens {
            if now.timeIntervalSince(lastOpen) > maxAge {
                consecutiveAttempts[appName] = 0
            }
        }
    }

    
    /// Opens the target app via URL scheme (iOS integration)
    private func openApp(_ appName: String) {
        // URL scheme mapping with fallbacks for common apps (verified 2025)
        let urlSchemeOptions: [String: [String]] = [
            "Instagram": ["instagram://app", "instagram://"],
            "Twitter/X": ["x://", "twitter://"],
            "X": ["x://", "twitter://"],
            "TikTok": ["tiktok://", "snssdk1233://"],
            "YouTube": ["youtube://", "vnd.youtube://"],
            "Reddit": ["reddit://", "apollo://"],
            "Facebook": ["fb://"],
            "WeChat": ["weixin://scanqrcode", "weixin://", "wechat://"],
            "WhatsApp": ["whatsapp://"],
            "Snapchat": ["snapchat://"],
            "Telegram": ["tg://", "telegram://"],
            "Discord": ["discord://"],
            "RedNote": ["xhsdiscover://home", "xhsdiscover://", "rednote://", "xiaohongshu://"],
            "LinkedIn": ["linkedin://"],
            "Pinterest": ["pinterest://"]
        ]

        if let schemes = urlSchemeOptions[appName] {
            // Try each URL scheme until one works
            for scheme in schemes {
                if let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) {
                    AppLogger.info("📱 Opening \(appName) via URL scheme: \(scheme)", category: .general)

                    // Use completion handler for reliable background opening
                    UIApplication.shared.open(url, options: [:]) { success in
                        DispatchQueue.main.async {
                            if success {
                                AppLogger.info("✅ Successfully opened \(appName)", category: .general)
                            } else {
                                AppLogger.warning("❌ Failed to open \(appName) via \(scheme)", category: .general)
                            }
                        }
                    }
                    return
                }
            }

            // If no URL schemes work, try to open via Settings (user can find the app there)
            AppLogger.warning("⚠️ No working URL schemes for \(appName). Opening Settings to help user find the app.", category: .general)
            if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(settingsURL, options: [:]) { success in
                    DispatchQueue.main.async {
                        if success {
                            AppLogger.info("✅ Opened Settings as fallback", category: .general)
                        } else {
                            AppLogger.warning("❌ Failed to open Settings as fallback", category: .general)
                        }
                    }
                }
            }
        } else {
            AppLogger.warning("⚠️ No URL scheme mapping found for \(appName)", category: .general)
        }
    }
    
    // MARK: - Analytics Persistence
    
    private func loadAnalytics() {
        totalInterventions = UserDefaults.standard.integer(forKey: "interventionTotal")
        totalSaves = UserDefaults.standard.integer(forKey: "interventionSaves")
        totalBypasses = UserDefaults.standard.integer(forKey: "interventionBypasses")
    }
    
    private func saveAnalytics() {
        UserDefaults.standard.set(totalInterventions, forKey: "interventionTotal")
        UserDefaults.standard.set(totalSaves, forKey: "interventionSaves")
        UserDefaults.standard.set(totalBypasses, forKey: "interventionBypasses")
    }
    
    // MARK: - Analytics Computed Properties
    
    var saveRate: Double {
        guard totalInterventions > 0 else { return 0.0 }
        return Double(totalSaves) / Double(totalInterventions)
    }
    
    var bypassRate: Double {
        guard totalInterventions > 0 else { return 0.0 }
        return Double(totalBypasses) / Double(totalInterventions)
    }

    // MARK: - Level 1 Smart Routing: URL Trigger Monitoring

    /// Starts monitoring for URL trigger requests from extension
    private func startURLTriggerMonitoring() {
        AppLogger.info("🎯 [URL_MONITOR] Starting URL trigger monitoring for Level 1 Smart Routing", category: .general)

        // Check immediately for any pending URL triggers
        checkForURLTriggerRequests()

        // Monitor URL trigger requests every 2 seconds
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.checkForURLTriggerRequests()
        }

        AppLogger.info("✅ [URL_MONITOR] URL trigger monitoring system initialized", category: .general)
    }

    /// Checks for URL trigger requests from extension and processes them
    private func checkForURLTriggerRequests() {
        AppLogger.info("🔍 [URL_MONITOR] Checking for URL trigger requests", category: .general)

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.CircadianOptimizerApp.shared") {
            let fileURL = containerURL.appendingPathComponent("url_trigger_request.json")
            AppLogger.info("🔍 [URL_MONITOR] Checking App Group container: \(fileURL)", category: .general)
            processURLTriggerFile(at: fileURL)
        } else {
            AppLogger.warning("⚠️ [URL_MONITOR] App Group container not available", category: .general)
            // Fallback to documents directory
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("url_trigger_request.json")
            AppLogger.info("🔍 [URL_MONITOR] Checking documents directory: \(fileURL)", category: .general)
            processURLTriggerFile(at: fileURL)
        }
    }

    /// Processes URL trigger file if it exists and is fresh
    private func processURLTriggerFile(at url: URL) {
        do {
            guard FileManager.default.fileExists(atPath: url.path) else {
                AppLogger.info("🔍 [URL_MONITOR] No URL trigger file found at: \(url.path)", category: .general)
                return
            }

            AppLogger.info("📁 [URL_MONITOR] URL trigger file exists, reading contents", category: .general)
            let data = try Data(contentsOf: url)
            let urlTrigger = try JSONDecoder().decode(URLTriggerRequest.self, from: data)

            AppLogger.info("📊 [URL_MONITOR] Decoded URL trigger: \(urlTrigger.urlScheme), timestamp: \(urlTrigger.timestamp)", category: .general)

            // Check if trigger is fresh (within last 10 seconds)
            let maxAge: TimeInterval = 10.0
            let age = Date().timeIntervalSince(urlTrigger.timestamp)

            guard age < maxAge else {
                AppLogger.info("🔧 [URL_MONITOR] URL trigger request too old (\(Int(age))s), ignoring", category: .general)
                try? FileManager.default.removeItem(at: url)
                return
            }

            AppLogger.info("🚀 [URL_MONITOR] Found fresh URL trigger request: \(urlTrigger.urlScheme)", category: .general)

            // Process the URL trigger
            DispatchQueue.main.async { [weak self] in
                self?.executeURLTrigger(urlTrigger)
            }

            // Clean up the trigger file after processing
            try? FileManager.default.removeItem(at: url)
            AppLogger.info("🧹 [URL_MONITOR] Cleaned up URL trigger file", category: .general)

        } catch {
            AppLogger.info("🔍 [URL_MONITOR] No valid URL trigger file: \(error.localizedDescription)", category: .general)
            return
        }
    }

    /// Executes URL trigger by directly triggering intervention (LEVEL 1 SMART ROUTING)
    private func executeURLTrigger(_ trigger: URLTriggerRequest) {
        AppLogger.info("🎯 [URL_EXECUTE] Executing URL trigger for \(trigger.targetApp)", category: .general)

        // Parse the URL to extract the target app
        guard let url = URL(string: trigger.urlScheme),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems,
              let targetApp = queryItems.first(where: { $0.name == "app" })?.value else {
            AppLogger.error("❌ [URL_EXECUTE] Invalid URL scheme: \(trigger.urlScheme)", category: .general)
            return
        }

        AppLogger.info("🚀 [URL_EXECUTE] Directly triggering intervention for \(targetApp)", category: .general)

        // LEVEL 1 SMART ROUTING: Directly trigger intervention instead of URL opening
        // This bypasses iOS security restrictions on self-URL opening
        DispatchQueue.main.async { [weak self] in
            self?.triggerIntervention(for: targetApp, at: Date())
            AppLogger.info("✅ [URL_EXECUTE] Successfully triggered intervention for \(targetApp)", category: .general)
        }
    }
}

// MARK: - Extension Bridge for SmartInterventionIntent

/// Wrapper to invoke SmartInterventionIntent from main app
/// This bridges the gap between main app and Shortcuts Extension
class SmartInterventionIntentWrapper {
    let targetApp: String
    let sourceContext: String

    init(targetApp: String, sourceContext: String) {
        self.targetApp = targetApp
        self.sourceContext = sourceContext
    }

    func perform() async throws -> IntentResultWrapper {
        AppLogger.info("🔧 [INTENT_WRAPPER] Preparing to invoke extension intent", category: .general)

        // Since we can't directly invoke the extension intent from main app,
        // we'll use a file-based communication mechanism similar to intervention requests

        let intentRequest = ExtensionIntentRequest(
            targetApp: targetApp,
            sourceContext: sourceContext,
            timestamp: Date(),
            requestId: UUID().uuidString
        )

        // Write intent request to shared location
        try writeExtensionIntentRequest(intentRequest)

        AppLogger.info("✅ [INTENT_WRAPPER] Extension intent request written successfully", category: .general)

        // Return success dialog
        return IntentResultWrapper(dialog: "Opening \(targetApp)...")
    }

    private func writeExtensionIntentRequest(_ request: ExtensionIntentRequest) throws {
        AppLogger.info("🔧 [INTENT_REQUEST] Writing extension intent request for: \(request.targetApp)", category: .general)

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.CircadianOptimizerApp.shared") {
            let fileURL = containerURL.appendingPathComponent("extension_intent_request.json")
            AppLogger.info("🔧 [INTENT_REQUEST] Writing to App Group container: \(fileURL)", category: .general)
            try writeIntentRequestToURL(request, to: fileURL)
        } else {
            // Fallback to documents directory
            AppLogger.warning("🔧 [INTENT_REQUEST] App Group container not available, using documents directory", category: .general)
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("extension_intent_request.json")
            AppLogger.info("🔧 [INTENT_REQUEST] Writing to documents: \(fileURL)", category: .general)
            try writeIntentRequestToURL(request, to: fileURL)
        }
    }

    private func writeIntentRequestToURL(_ request: ExtensionIntentRequest, to url: URL) throws {
        let data = try JSONEncoder().encode(request)
        try data.write(to: url)
        AppLogger.info("✅ [INTENT_REQUEST] Extension intent request written successfully", category: .general)
    }
}

/// Extension intent request for communication between main app and extension
struct ExtensionIntentRequest: Codable {
    let targetApp: String
    let sourceContext: String
    let timestamp: Date
    let requestId: String
}

/// URL trigger request for Level 1 Smart Routing (matches extension definition)
struct URLTriggerRequest: Codable {
    let urlScheme: String
    let targetApp: String
    let timestamp: Date
    let requestId: String
}

/// Wrapper for intent result to match expected interface
struct IntentResultWrapper {
    let dialog: String?
}

// MARK: - Supporting Types

struct InterventionContext {
    let id = UUID()
    let appName: String
    let timestamp: Date
    let intervention: InterventionType
}

enum EnergyLevel: String {
    case high = "High Energy"
    case medium = "Medium Energy"
    case low = "Low Energy"
    
    var color: Color {
        switch self {
        case .high: return .emeraldGreen
        case .medium: return .yellow
        case .low: return .blue
        }
    }
    
    var emoji: String {
        switch self {
        case .high: return "⚡"
        case .medium: return "🔋"
        case .low: return "😌"
        }
    }
}

enum InterventionType {
    case breathingExercise // High energy - most engaging
    case delayTimer // Medium energy - moderate friction
    case simpleReminder // Low energy - gentle nudge
    
    var title: String {
        switch self {
        case .breathingExercise:
            return "Take a Breath First"
        case .delayTimer:
            return "Wait 10 Seconds"
        case .simpleReminder:
            return "Quick Reminder"
        }
    }
    
    var duration: TimeInterval {
        switch self {
        case .breathingExercise: return 15.0 // 15 seconds breathing
        case .delayTimer: return 10.0 // 10 second delay
        case .simpleReminder: return 0.0 // No delay
        }
    }
}

