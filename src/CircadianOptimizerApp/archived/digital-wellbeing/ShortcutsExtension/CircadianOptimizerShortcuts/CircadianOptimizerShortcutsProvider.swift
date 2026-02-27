//
//  CircadianOptimizerShortcutsProvider.swift
//  CircadianOptimizerShortcuts
//
//  Created by AI Assistant for CircadianOptimizer
//

import AppIntents

/// Provider for CircadianOptimizer Shortcuts Extension
@available(iOS 16.0, macOS 13.0, watchOS 9.0, tvOS 16.0, *)
struct CircadianOptimizerShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        print("🔧 [EXTENSION_LIFECYCLE] CircadianOptimizerShortcutsProvider: appShortcuts accessed")
        print("🔧 [EXTENSION_LIFECYCLE] Extension is being initialized by iOS Shortcuts system")

        return [AppShortcut(
            intent: SmartInterventionIntent(),
            phrases: [
                "Check for intervention with \(.applicationName)",
                "Smart intervention check with \(.applicationName)"
            ],
            shortTitle: "Smart Intervention",
            systemImageName: "brain.head.profile"
        )]
    }
}