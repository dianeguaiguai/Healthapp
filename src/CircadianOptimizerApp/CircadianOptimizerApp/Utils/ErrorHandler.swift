//
//  ErrorHandler.swift
//  CircadianOptimizerApp
//
//  Created by Claude Code on 08/10/2025.
//  P0 Task 3: Critical Path Error Handling
//

import Foundation
import SwiftUI

/// Centralized error handling for critical app operations
/// Provides user-friendly messages and graceful degradation
struct ErrorHandler {

    // MARK: - Error Types

    enum AppError: LocalizedError {
        case healthKitPermissionDenied
        case healthKitUnavailable
        case notificationPermissionDenied
        case calendarPermissionDenied
        case calendarSyncFailed(Error)
        case locationPermissionDenied
        case noFocusBlocks
        case noGoalsSelected
        case baselineNotEstablished
        case networkUnavailable

        var errorDescription: String? {
            switch self {
            case .healthKitPermissionDenied:
                return "HealthKit Access Required"
            case .healthKitUnavailable:
                return "HealthKit Not Available"
            case .notificationPermissionDenied:
                return "Notifications Disabled"
            case .calendarPermissionDenied:
                return "Calendar Access Required"
            case .calendarSyncFailed:
                return "Calendar Sync Failed"
            case .locationPermissionDenied:
                return "Location Access Required"
            case .noFocusBlocks:
                return "No Focus Blocks Yet"
            case .noGoalsSelected:
                return "No Goals Selected"
            case .baselineNotEstablished:
                return "Baseline Not Established"
            case .networkUnavailable:
                return "Network Unavailable"
            }
        }

        var recoverySuggestion: String? {
            switch self {
            case .healthKitPermissionDenied:
                return "Enable HealthKit access in Settings → Privacy & Security → Health → CircadianOptimizer to automatically track sleep. You can still enter sleep times manually."
            case .healthKitUnavailable:
                return "HealthKit is not available on this device. You can still use manual sleep entry."
            case .notificationPermissionDenied:
                return "Enable notifications in Settings → Notifications → CircadianOptimizer to get smart reminders. You can still use the app without notifications."
            case .calendarPermissionDenied:
                return "Enable calendar access in Settings → Privacy & Security → Calendars → CircadianOptimizer to sync focus blocks. You can still create blocks without calendar sync."
            case .calendarSyncFailed(let error):
                return "Unable to sync to calendar: \(error.localizedDescription). Your focus block was saved locally."
            case .locationPermissionDenied:
                return "Enable location access in Settings → Privacy & Security → Location Services → CircadianOptimizer for accurate sunrise/sunset times."
            case .noFocusBlocks:
                return "Create your first focus block to start tracking your energy and productivity patterns."
            case .noGoalsSelected:
                return "Select at least one goal to track your progress and get personalized insights."
            case .baselineNotEstablished:
                return "Complete 5 focus blocks with energy feedback to establish your baseline and track progress."
            case .networkUnavailable:
                return "Check your internet connection and try again."
            }
        }

        var icon: String {
            switch self {
            case .healthKitPermissionDenied, .healthKitUnavailable:
                return "heart.slash"
            case .notificationPermissionDenied:
                return "bell.slash"
            case .calendarPermissionDenied, .calendarSyncFailed:
                return "calendar.badge.exclamationmark"
            case .locationPermissionDenied:
                return "location.slash"
            case .noFocusBlocks:
                return "calendar.badge.plus"
            case .noGoalsSelected:
                return "target"
            case .baselineNotEstablished:
                return "chart.line.uptrend.xyaxis"
            case .networkUnavailable:
                return "wifi.slash"
            }
        }

        var canOpenSettings: Bool {
            switch self {
            case .healthKitPermissionDenied, .notificationPermissionDenied, .calendarPermissionDenied, .locationPermissionDenied:
                return true
            default:
                return false
            }
        }
    }

    // MARK: - Error Handling

    /// Handle error with user-facing alert and logging
    /// - Parameters:
    ///   - error: The error to handle
    ///   - category: Log category
    ///   - onDismiss: Optional callback when alert is dismissed
    static func handle(
        _ error: AppError,
        category: LogCategory = .general,
        onDismiss: (() -> Void)? = nil
    ) {
        // Log error
        AppLogger.error(error.localizedDescription, category: category)

        // Track in Sentry
        SentryIntegration.logError(
            error.localizedDescription,
            category: category,
            file: #file,
            function: #function,
            line: #line
        )

        // Store for UI to show
        ErrorAlertManager.shared.showError(error, onDismiss: onDismiss)
    }

    /// Handle error silently with graceful degradation
    /// - Parameters:
    ///   - error: The error to handle
    ///   - category: Log category
    ///   - fallbackAction: Action to take instead
    static func handleSilently(
        _ error: AppError,
        category: LogCategory = .general,
        fallbackAction: (() -> Void)? = nil
    ) {
        // Log warning
        AppLogger.warning(error.localizedDescription, category: category)

        // Track in Sentry as breadcrumb
        SentryIntegration.addBreadcrumb(
            "Graceful degradation: \(error.localizedDescription)",
            category: category,
            level: "warning"
        )

        // Execute fallback
        fallbackAction?()
    }
}

// MARK: - Error Alert Manager

/// Manages showing error alerts in the UI
class ErrorAlertManager: ObservableObject {
    static let shared = ErrorAlertManager()

    @Published var currentError: ErrorHandler.AppError?
    @Published var showingAlert = false
    private var onDismiss: (() -> Void)?

    private init() {}

    func showError(_ error: ErrorHandler.AppError, onDismiss: (() -> Void)? = nil) {
        DispatchQueue.main.async {
            self.currentError = error
            self.onDismiss = onDismiss
            self.showingAlert = true
        }
    }

    func dismiss() {
        showingAlert = false
        onDismiss?()
        onDismiss = nil
        currentError = nil
    }

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        dismiss()
    }
}

// MARK: - Error Alert View Modifier

struct ErrorAlertModifier: ViewModifier {
    @ObservedObject var errorManager = ErrorAlertManager.shared

    func body(content: Content) -> some View {
        content
            .alert(
                errorManager.currentError?.localizedDescription ?? "Error",
                isPresented: $errorManager.showingAlert
            ) {
                if errorManager.currentError?.canOpenSettings == true {
                    Button("Open Settings") {
                        errorManager.openSettings()
                    }
                    Button("Not Now", role: .cancel) {
                        errorManager.dismiss()
                    }
                } else {
                    Button("OK") {
                        errorManager.dismiss()
                    }
                }
            } message: {
                Text(errorManager.currentError?.recoverySuggestion ?? "")
            }
    }
}

extension View {
    /// Add error alert handling to any view
    func withErrorHandling() -> some View {
        modifier(ErrorAlertModifier())
    }
}

// MARK: - Empty State Component

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    let actionTitle: String?
    let action: (() -> Void)?

    init(
        icon: String,
        title: String,
        message: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        VStack(spacing: Spacing.lg) {
            // Icon
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(.textTertiary)
            
            // Content
            VStack(spacing: Spacing.sm) {
                Text(title)
                    .font(.h3)
                    .foregroundColor(.textPrimary)
                    .multilineTextAlignment(.center)
                
                Text(message)
                    .font(.bodySecondary)
                    .foregroundColor(.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
            }
            
            // Action Button (if provided)
            if let actionTitle = actionTitle, let action = action {
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    action()
                }) {
                    Text(actionTitle)
                        .font(.button)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.md)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.primaryRed)
                        )
                }
                .padding(.horizontal, Spacing.xl)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Empty State Helpers

extension EmptyStateView {
    /// Empty state for no focus blocks
    static func noFocusBlocks(onCreate: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "calendar.badge.plus",
            title: "No Focus Blocks Yet",
            message: "Create your first focus block to start tracking your energy and productivity patterns.",
            actionTitle: "Create First Block",
            action: onCreate
        )
    }

    /// Empty state for no goals selected
    static func noGoals(onSelect: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "target",
            title: "No Goals Selected",
            message: "Select at least one goal to track your progress and get personalized insights.",
            actionTitle: "Select Goals",
            action: onSelect
        )
    }

    /// Empty state for baseline not established
    static func baselineNotEstablished(currentCount: Int) -> EmptyStateView {
        EmptyStateView(
            icon: "chart.line.uptrend.xyaxis",
            title: "Building Your Baseline",
            message: "Complete \(5 - currentCount) more focus blocks with energy feedback to establish your baseline and start tracking progress.",
            actionTitle: nil,
            action: nil
        )
    }

    /// Empty state for no HealthKit data
    static func noHealthKitData(onManualEntry: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "heart.text.square",
            title: "No Sleep Data Available",
            message: "Enable HealthKit access to automatically track sleep, or enter your sleep schedule manually.",
            actionTitle: "Enter Sleep Schedule",
            action: onManualEntry
        )
    }
    
    /// Empty state for insufficient data in coach tab
    static func insufficientData(blocksCompleted: Int, requiredBlocks: Int = 5) -> EmptyStateView {
        EmptyStateView(
            icon: "chart.line.uptrend.xyaxis",
            title: "Building Your Insights",
            message: "Complete \(requiredBlocks) focus blocks with feedback to see personalized insights and recommendations",
            actionTitle: nil,
            action: nil
        )
    }
    
    /// Empty state for no energy data
    static func noEnergyData(onAdd: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "battery.25",
            title: "No Energy Data",
            message: "Start tracking your energy levels to see patterns and get personalized recommendations",
            actionTitle: "Start Tracking",
            action: onAdd
        )
    }
    
    /// Empty state for no notifications
    static func noNotifications(onEnable: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "bell.slash",
            title: "Notifications Disabled",
            message: "Enable notifications to get reminders for optimal focus times and energy dips",
            actionTitle: "Enable Notifications",
            action: onEnable
        )
    }
    
    /// Empty state for no calendar events
    static func noCalendarEvents(onSync: @escaping () -> Void) -> EmptyStateView {
        EmptyStateView(
            icon: "calendar",
            title: "No Calendar Events",
            message: "Sync your calendar to get smart scheduling recommendations and avoid conflicts",
            actionTitle: "Sync Calendar",
            action: onSync
        )
    }
}
