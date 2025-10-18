import Foundation
import SwiftUI

// MARK: - Coach Action
/// Represents an actionable suggestion that can be triggered from coaching/suggestion cards
/// Follows the "Do/Plan/Learn" architecture by routing actions to appropriate tabs
enum CoachAction {
    case createBlock(suggestedTime: Date?, suggestedActivity: FocusBlockManager.FocusBlockType?)
    case optimizeSchedule(blocksToOptimize: [UUID]?)
    case navigateToSchedule
    case navigateToInsights
    case quickBlock30Min

    var analyticsEvent: String {
        switch self {
        case .createBlock: return "coach_action_create_block"
        case .optimizeSchedule: return "coach_action_optimize_schedule"
        case .navigateToSchedule: return "coach_action_navigate_schedule"
        case .navigateToInsights: return "coach_action_navigate_insights"
        case .quickBlock30Min: return "coach_action_quick_block"
        }
    }
}

// MARK: - Coach Action Handler
/// Handles coach action execution with tab navigation and context passing
class CoachActionHandler: ObservableObject {
    @Published var pendingBlockCreation: (time: Date?, activity: FocusBlockManager.FocusBlockType?)?
    @Published var pendingOptimization: [UUID]?

    /// Execute a coach action
    /// - Parameters:
    ///   - action: The action to execute
    ///   - selectedTab: Binding to the current tab for navigation
    ///   - onShowBlockCreator: Callback to show block creator sheet
    func execute(
        _ action: CoachAction,
        selectedTab: Binding<Tab>,
        onShowBlockCreator: @escaping () -> Void
    ) {
        // Provide satisfying haptic feedback for action taken
        HapticManager.shared.notification(type: .success)

        // Log analytics
        AppLogger.info("Coach action executed: \(action.analyticsEvent)", category: .general)

        switch action {
        case .createBlock(let suggestedTime, let suggestedActivity):
            // Store context for block creator
            pendingBlockCreation = (suggestedTime, suggestedActivity)

            // Show block creator sheet
            onShowBlockCreator()

        case .optimizeSchedule(let blocksToOptimize):
            // Store optimization context
            pendingOptimization = blocksToOptimize

            // Navigate to Schedule tab
            selectedTab.wrappedValue = .schedule

            // Schedule tab will read pendingOptimization and highlight blocks

        case .navigateToSchedule:
            // Simple navigation to Schedule tab
            selectedTab.wrappedValue = .schedule

        case .navigateToInsights:
            // Simple navigation to Insights tab
            selectedTab.wrappedValue = .insights

        case .quickBlock30Min:
            // Create a quick 30-min block starting now
            pendingBlockCreation = (Date(), nil) // No specific activity
            onShowBlockCreator()
        }
    }

    /// Clear pending context after it's been consumed
    func clearPendingContext() {
        pendingBlockCreation = nil
        pendingOptimization = nil
    }
}
