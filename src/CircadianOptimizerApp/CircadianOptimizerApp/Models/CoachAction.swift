import Foundation
import SwiftUI

// MARK: - Coach Action
/// Represents an actionable suggestion that can be triggered from coaching/suggestion cards
/// Follows the "Do/Plan/Learn" architecture by routing actions to appropriate tabs
enum CoachAction {
    case createBlock(suggestedTime: Date?, suggestedActivity: FocusBlockType?)
    case optimizeSchedule(blocksToOptimize: [UUID]?)
    case navigateToSchedule
    case navigateToLogbook
    case quickBlock30Min
    case planTomorrow
    case startRecoverySession(trigger: RecoveryTrigger)

    var analyticsEvent: String {
        switch self {
        case .createBlock: return "coach_action_create_block"
        case .optimizeSchedule: return "coach_action_optimize_schedule"
        case .navigateToSchedule: return "coach_action_navigate_schedule"
        case .navigateToLogbook: return "coach_action_navigate_logbook"
        case .quickBlock30Min: return "coach_action_quick_block"
        case .planTomorrow: return "coach_action_plan_tomorrow"
        case .startRecoverySession: return "coach_action_start_recovery_session"
        }
    }
}

// MARK: - Coach Action Handler
/// Handles coach action execution with tab navigation and context passing
class CoachActionHandler: ObservableObject {
    @Published var pendingBlockCreation: (time: Date?, activity: FocusBlockType?)?
    @Published var pendingOptimization: [UUID]?
    @Published var pendingRecoverySession: RecoveryTrigger?

    /// Execute a coach action
    /// - Parameters:
    ///   - action: The action to execute
    ///   - selectedTab: Binding to the current tab for navigation
    ///   - onShowBlockCreator: Callback to show block creator sheet
    ///   - onShowRecoverySession: Callback to show recovery session sheet
    func execute(
        _ action: CoachAction,
        selectedTab: Binding<Tab>,
        onShowBlockCreator: @escaping (SmartFocusBlockCreatorConfig.CreationFlow?) -> Void,
        onShowRecoverySession: @escaping () -> Void = {}
    ) {
        // Provide satisfying haptic feedback for action taken
        HapticManager.shared.notification(type: .success)

        // Log analytics
        AppLogger.info("Coach action executed: \(action.analyticsEvent)", category: .general)

        switch action {
        case .createBlock(let suggestedTime, let suggestedActivity):
            print("🎯 CoachActionHandler: createBlock action with time: \(suggestedTime ?? Date()) and activity: \(suggestedActivity?.rawValue ?? "nil")")
            // Store context for block creator
            pendingBlockCreation = (suggestedTime, suggestedActivity)
            print("🎯 CoachActionHandler: Stored pendingBlockCreation: \(pendingBlockCreation!)")

            // Use smart flow for specific suggestions, generic for others
            if suggestedActivity != nil && suggestedTime != nil {
                // Specific suggestion - use direct flow to skip choice screen
                onShowBlockCreator(.startNow)
            } else {
                // Generic suggestion - use default adaptive interface
                onShowBlockCreator(nil)
            }

        case .optimizeSchedule(let blocksToOptimize):
            // Store optimization context
            pendingOptimization = blocksToOptimize

            // Navigate to Schedule tab
            selectedTab.wrappedValue = .schedule

            // Schedule tab will read pendingOptimization and highlight blocks

        case .navigateToSchedule:
            // Simple navigation to Schedule tab
            selectedTab.wrappedValue = .schedule

        case .navigateToLogbook:
            // Navigate to Logbook tab
            selectedTab.wrappedValue = .logbook

        case .quickBlock30Min:
            // Create a quick 30-min block starting now
            pendingBlockCreation = (Date(), nil) // No specific activity
            onShowBlockCreator(.startNow) // Direct flow for quick block

        case .planTomorrow:
            // Navigate to Schedule tab for tomorrow planning
            selectedTab.wrappedValue = .schedule
            // TODO: Add tomorrow planning mode context if needed

        case .startRecoverySession(let trigger):
            // Store recovery context for session
            pendingRecoverySession = trigger

            // Show recovery session sheet
            onShowRecoverySession()
        }
    }

    /// Clear pending context after it's been consumed
    func clearPendingContext() {
        pendingBlockCreation = nil
        pendingOptimization = nil
        pendingRecoverySession = nil
    }
}
