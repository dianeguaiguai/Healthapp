//
//  AppOpeningIntents.swift
//  CircadianOptimizerShortcuts
//
//  Created by AI Assistant for CircadianOptimizer
//  Individual intents for opening specific apps to prevent automation loops
//

import AppIntents
import Foundation

// MARK: - Generic Target App Opening Intent

/// Intent to open any supported target app directly (when no focus block is active)
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenTargetAppDirectlyIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Target App Directly"
    static var description = IntentDescription("Opens the target app directly when no intervention is needed")
    static var openAppWhenRun: Bool = false // We don't want to open our app

    @Parameter(title: "Target App", description: "The app to open")
    var targetApp: String

    func perform() async throws -> some IntentResult & ProvidesDialog & OpensIntent {
        AppLogger.info("⚡ Opening \(targetApp) directly - no intervention needed", category: .general)
        AppLogger.info("🔧 [TARGET_APP_INTENT] OpenTargetAppDirectlyIntent perform() called", category: .general)
        AppLogger.info("🔧 [TARGET_APP_INTENT] Target app parameter: '\(targetApp)'", category: .general)
        AppLogger.info("🔧 [TARGET_APP_INTENT] Checking app-specific intent mapping", category: .general)

        // Create app-specific intent based on the target app
        switch targetApp.lowercased() {
        case "instagram":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'instagram' - creating OpenInstagramIntent", category: .general)
            let intent = OpenInstagramIntent()
            return .result(opensIntent: intent, dialog: "Opening Instagram...")
        case "wechat":
            AppLogger.info("🔧 [WECHAT] Matched 'wechat' - creating WeChat intent", category: .general)
            let intent = OpenWeChatIntent()
            return .result(opensIntent: intent, dialog: "Opening WeChat...")
        case "rednote":
            AppLogger.info("🔧 [REDNOTE] Matched 'rednote' - creating RedNote intent", category: .general)
            let intent = OpenRedNoteIntent()
            return .result(opensIntent: intent, dialog: "Opening RedNote...")
        case "tiktok":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'tiktok' - creating OpenTikTokIntent", category: .general)
            let intent = OpenTikTokIntent()
            return .result(opensIntent: intent, dialog: "Opening TikTok...")
        case "youtube":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'youtube' - creating OpenYouTubeIntent", category: .general)
            let intent = OpenYouTubeIntent()
            return .result(opensIntent: intent, dialog: "Opening YouTube...")
        case "twitter", "x":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'twitter/x' - creating OpenTwitterIntent", category: .general)
            let intent = OpenTwitterIntent()
            return .result(opensIntent: intent, dialog: "Opening Twitter/X...")
        case "facebook":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'facebook' - creating OpenFacebookIntent", category: .general)
            let intent = OpenFacebookIntent()
            return .result(opensIntent: intent, dialog: "Opening Facebook...")
        case "reddit":
            AppLogger.info("🔧 [TARGET_APP_INTENT] Matched 'reddit' - creating OpenRedditIntent", category: .general)
            let intent = OpenRedditIntent()
            return .result(opensIntent: intent, dialog: "Opening Reddit...")
        default:
            // For unsupported apps, return with message
            AppLogger.warning("⚠️ App \(targetApp) not yet supported for direct opening", category: .general)
            AppLogger.info("🔧 [TARGET_APP_INTENT] No match found for '\(targetApp)' - returning unsupported message", category: .general)
            return .result(dialog: "App \(targetApp) is not yet supported. Please open it manually.")
        }
    }
}

// MARK: - App-Specific Opening Intents

/// Intent to open Instagram directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenInstagramIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Instagram"
    static var description = IntentDescription("Opens Instagram app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("📸 Opening Instagram directly", category: .general)
        // In iOS Shortcuts, this will trigger the "Open App" action for Instagram
        // The key is that this happens within the automation session
        return .result()
    }
}

/// Intent to open WeChat directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenWeChatIntent: AppIntent {
    static var title: LocalizedStringResource = "Open WeChat"
    static var description = IntentDescription("Opens WeChat app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("💬 Opening WeChat directly", category: .general)
        AppLogger.info("🔧 [WECHAT_INTENT] OpenWeChatIntent perform() method called", category: .general)
        print("🔧 [WECHAT_INTENT] WeChat intent executed successfully")
        AppLogger.info("🔧 [WECHAT_INTENT] Returning .result() for WeChat", category: .general)
        return .result()
    }
}

/// Intent to open RedNote directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenRedNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Open RedNote"
    static var description = IntentDescription("Opens RedNote app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("🟥 Opening RedNote directly", category: .general)
        AppLogger.info("🔧 [REDNOTE_INTENT] OpenRedNoteIntent perform() method called", category: .general)
        print("🔧 [REDNOTE_INTENT] RedNote intent executed successfully")
        AppLogger.info("🔧 [REDNOTE_INTENT] Returning .result() for RedNote", category: .general)
        return .result()
    }
}

/// Intent to open TikTok directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenTikTokIntent: AppIntent {
    static var title: LocalizedStringResource = "Open TikTok"
    static var description = IntentDescription("Opens TikTok app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("🎵 Opening TikTok directly", category: .general)
        return .result()
    }
}

/// Intent to open YouTube directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenYouTubeIntent: AppIntent {
    static var title: LocalizedStringResource = "Open YouTube"
    static var description = IntentDescription("Opens YouTube app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("📺 Opening YouTube directly", category: .general)
        return .result()
    }
}

/// Intent to open Twitter/X directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenTwitterIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Twitter/X"
    static var description = IntentDescription("Opens Twitter/X app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("🐦 Opening Twitter/X directly", category: .general)
        return .result()
    }
}

/// Intent to open Facebook directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenFacebookIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Facebook"
    static var description = IntentDescription("Opens Facebook app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("👥 Opening Facebook directly", category: .general)
        return .result()
    }
}

/// Intent to open Reddit directly
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct OpenRedditIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Reddit"
    static var description = IntentDescription("Opens Reddit app")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult {
        AppLogger.info("🤖 Opening Reddit directly", category: .general)
        return .result()
    }
}