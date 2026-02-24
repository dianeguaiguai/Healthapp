//
//  InterventionShortcutGenerator.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import Foundation
import Intents
import IntentsUI

/// Generates iOS Shortcuts for app intervention automations
class InterventionShortcutGenerator {
    static let shared = InterventionShortcutGenerator()
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Generates shortcuts for all selected distracting apps
    /// - Parameter apps: List of app names to create interventions for
    /// - Returns: Array of INShortcut objects ready to be added to Siri
    func generateShortcuts(for apps: [String]) -> [INShortcut] {
        return apps.compactMap { appName in
            createInterventionShortcut(for: appName)
        }
    }
    
    /// Creates a single intervention shortcut for an app
    /// - Parameter appName: Name of the distracting app
    /// - Returns: INShortcut if successful
    func createInterventionShortcut(for appName: String) -> INShortcut? {
        // Create URL scheme to trigger intervention
        let urlString = "circadianoptimizer://intervention?app=\(appName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
        
        guard let _ = URL(string: urlString) else {
            AppLogger.error("Failed to create URL for app: \(appName)", category: .general)
            return nil
        }
        
        // Create user activity
        let userActivity = NSUserActivity(activityType: "com.circadianoptimizer.intervention")
        userActivity.title = "Check Energy Level"
        userActivity.userInfo = ["appName": appName]
        userActivity.isEligibleForSearch = true
        userActivity.isEligibleForPrediction = true
        userActivity.persistentIdentifier = NSUserActivityPersistentIdentifier("intervention-\(appName)")
        
        // Create shortcut
        let shortcut = INShortcut(userActivity: userActivity)
        
        AppLogger.info("Created intervention shortcut for: \(appName)", category: .general)
        return shortcut
    }
    
    /// Adds a shortcut to Siri voice shortcuts
    /// - Parameters:
    ///   - shortcut: The shortcut to add
    ///   - completion: Callback with success/failure
    @available(iOS 14.0, *)
    func addToSiri(_ shortcut: INShortcut, completion: @escaping (Bool) -> Void) {
        // In iOS 14+, shortcuts can be donated to the system
        // Users then set them up in the Shortcuts app
        
        if let userActivity = shortcut.userActivity {
            userActivity.becomeCurrent()
            completion(true)
            AppLogger.success("Shortcut donated successfully", category: .general)
        } else {
            completion(false)
            AppLogger.error("Failed to donate shortcut", category: .general)
        }
    }
    
    // MARK: - Setup Instructions
    
    /// Returns user-friendly setup instructions for manual shortcut configuration
    /// - Parameter appName: Name of the app
    /// - Returns: Array of instruction steps
    func getSetupInstructions(for appName: String) -> [ShortcutSetupStep] {
        return [
            ShortcutSetupStep(
                number: 1,
                title: "Open Shortcuts App",
                description: "Find and open the 'Shortcuts' app on your iPhone.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 2,
                title: "Go to Automation Tab",
                description: "Tap on the 'Automation' tab at the bottom of the screen.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 3,
                title: "Create Personal Automation",
                description: "Tap the '+' button, then select 'Create Personal Automation'.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 4,
                title: "Select 'App' Trigger",
                description: "Scroll down and choose 'App' as the trigger type.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 5,
                title: "Choose \(appName)",
                description: "Select '\(appName)' from the list of apps and choose 'Is Opened'.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 6,
                title: "Add Action",
                description: "Tap 'Add Action', search for 'Open URL', and add it.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 7,
                title: "Set URL",
                description: "Set the URL to: circadianoptimizer://intervention?app=\(appName)",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 8,
                title: "Disable 'Ask Before Running'",
                description: "IMPORTANT: Turn off 'Ask Before Running' so the intervention appears automatically.",
                isCompleted: false
            ),
            ShortcutSetupStep(
                number: 9,
                title: "Save Automation",
                description: "Tap 'Done' to save your automation.",
                isCompleted: false
            )
        ]
    }
    
    /// Gets simplified instructions for all selected apps
    /// - Parameter apps: Array of app names
    /// - Returns: Formatted instruction string
    func getSimplifiedInstructions(for apps: [String]) -> String {
        let appList = apps.joined(separator: ", ")
        return """
        To enable smart alerts for \(apps.count) app(s):
        
        1. Open the Shortcuts app
        2. Go to the Automation tab
        3. Create a new Personal Automation
        4. Choose "App" as the trigger
        5. Select: \(appList)
        6. Add action: "Open URL"
        7. Use URL: circadianoptimizer://intervention?app={appName}
        8. Disable "Ask Before Running"
        9. Save your automation
        
        Repeat for each app: \(appList)
        """
    }
}

// MARK: - Supporting Types

struct ShortcutSetupStep: Identifiable {
    let id = UUID()
    let number: Int
    let title: String
    let description: String
    var isCompleted: Bool
}

// MARK: - URL Scheme Handler Extension

extension InterventionShortcutGenerator {
    /// Handles incoming URL scheme calls from iOS Shortcuts
    /// - Parameter url: The URL that triggered the app
    /// - Returns: True if handled successfully
    static func handleShortcutURL(_ url: URL) -> Bool {
        guard url.scheme == "circadianoptimizer",
              url.host == "intervention" else {
            return false
        }
        
        // Parse query parameters
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems,
              let appName = queryItems.first(where: { $0.name == "app" })?.value else {
            AppLogger.error("Invalid intervention URL: \(url)", category: .general)
            return false
        }
        
        // SMART URL SCHEME HANDLING: Only trigger intervention if focus block is active
        DispatchQueue.main.async {
            AppLogger.info("📱 URL scheme triggered for: \(appName) - checking focus block status first", category: .general)

            // Check if there's actually an active focus block before triggering intervention
            let hasFocusBlock = SharedFocusBlockDetector.isActiveFocusBlock()

            if hasFocusBlock {
                AppLogger.info("✅ Focus block active - triggering intervention for \(appName)", category: .general)
                InterventionHandler.shared.triggerIntervention(for: appName)
            } else {
                AppLogger.info("📱 No focus block active - dismissing main app and redirecting to \(appName)", category: .general)

                // No focus block - immediately redirect to target app without intervention
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    // Use the public method that handles app opening without intervention
                    openTargetAppDirectly(appName)
                }
            }
        }
        
        return true
    }

    /// Opens target app directly without triggering intervention (prevents loops)
    private static func openTargetAppDirectly(_ appName: String) {
        AppLogger.info("🚀 Opening \(appName) directly (no intervention)", category: .general)

        // URL scheme mapping for common apps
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

                    UIApplication.shared.open(url, options: [:]) { success in
                        DispatchQueue.main.async {
                            if success {
                                AppLogger.info("✅ Successfully opened \(appName) (no intervention)", category: .general)
                            } else {
                                AppLogger.warning("❌ Failed to open \(appName) via \(scheme)", category: .general)
                            }
                        }
                    }
                    return
                }
            }
            AppLogger.warning("⚠️ No working URL schemes for \(appName)", category: .general)
        } else {
            AppLogger.warning("⚠️ No URL scheme mapping found for \(appName)", category: .general)
        }
    }
}



