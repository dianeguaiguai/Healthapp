//
//  CircadianOptimizerAppApp.swift
//  CircadianOptimizerApp
//
//  Created by An Dai on 19/09/2025.
//

import SwiftUI
// MARK: - Crash Reporting (P0 Task 2)
// Uncomment after adding Sentry via Swift Package Manager
// import Sentry

@main
struct CircadianOptimizerAppApp: App {

    init() {
        // MARK: - Initialize Sentry Crash Reporting
        // TODO: Replace YOUR_SENTRY_DSN with actual DSN from https://sentry.io
        // Uncomment after adding Sentry package:
        /*
        SentrySDK.start { options in
            options.dsn = "YOUR_SENTRY_DSN" // Replace with your DSN
            options.environment = "production" // Change to "development" for debug builds
            options.debug = false // Set to true during setup/testing

            // Privacy: Don't send personally identifiable information
            options.sendDefaultPii = false

            // Performance monitoring (optional)
            options.enableAutoPerformanceTracing = true
            options.tracesSampleRate = 0.2 // 20% of transactions

            // Filter sensitive data before sending
            options.beforeSend = { event in
                // Remove any user-entered text from error messages
                if var message = event.message {
                    // Redact potential PII from error messages
                    message.formatted = message.formatted.replacingOccurrences(
                        of: #"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b"#,
                        with: "[REDACTED_EMAIL]",
                        options: .regularExpression
                    )
                    event.message = message
                }
                return event
            }
        }

        // Add user context (anonymous)
        SentrySDK.configureScope { scope in
            // Use anonymous identifier, never real user data
            let anonymousId = UserDefaults.standard.string(forKey: "anonymousUserId") ?? UUID().uuidString
            if UserDefaults.standard.string(forKey: "anonymousUserId") == nil {
                UserDefaults.standard.set(anonymousId, forKey: "anonymousUserId")
            }
            let user = User(userId: anonymousId)
            scope.setUser(user)

            // Add app version
            if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                scope.setTag(value: version, key: "app_version")
            }
        }

        AppLogger.success("Sentry crash reporting initialized", category: .general)
        */
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
