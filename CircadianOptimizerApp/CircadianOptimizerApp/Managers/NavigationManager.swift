import Foundation
import SwiftUI

// MARK: - Navigation Manager
/// Centralized navigation state manager to handle app-wide navigation
/// without relying on complex callback chains
class NavigationManager: ObservableObject {
    static let shared = NavigationManager()

    @Published var pendingTabNavigation: Tab?
    @Published var shouldDismissSheet = false
    @Published var alreadyOnTargetTab = false

    private init() {
        print("🏗️ [NavigationManager] Singleton instance created")
    }

    /// Navigate to a specific tab after dismissing any presented sheets
    func navigateToTab(_ tab: Tab, currentTab: Tab) {
        print("🚀 [NavigationManager] navigateToTab called with: \(tab), currentTab: \(currentTab)")

        // Check if already on target tab
        if currentTab == tab {
            print("ℹ️ [NavigationManager] Already on \(tab) tab - showing feedback")
            alreadyOnTargetTab = true
            shouldDismissSheet = true

            // Reset the feedback state after showing it
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                self.alreadyOnTargetTab = false
                self.shouldDismissSheet = false
            }
            return
        }

        // First navigate to the tab immediately (user can see it through the sheet)
        print("⚡ [NavigationManager] Setting pendingTabNavigation immediately to: \(tab)")
        pendingTabNavigation = tab

        // Then dismiss sheet after a short delay so user sees the navigation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            print("📱 [NavigationManager] Now dismissing sheet after navigation is visible")
            self.shouldDismissSheet = true
        }
    }

    /// Clear navigation state after navigation is complete
    func clearPendingNavigation() {
        print("🧹 [NavigationManager] Clearing pending navigation")
        pendingTabNavigation = nil
        shouldDismissSheet = false
    }
}