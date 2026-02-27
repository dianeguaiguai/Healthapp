import Foundation
import SwiftUI

/// Manages in-app UI notification overlays (banners, toasts, celebration screens)
///
/// **Responsibility:** UI-level notification displays within the app
/// - Shows achievement celebrations and level-ups
/// - Displays contextual tips and coaching messages
/// - Presents streak milestones and progress updates
/// - Renders as SwiftUI overlays on top of app content
///
/// **NOT responsible for:** OS-level push notifications (see NotificationManager)
///
/// **Key Difference:**
/// - `NotificationManager` → System notifications (notification center, lock screen)
/// - `InAppNotificationManager` → In-app UI overlays (only visible when app is open)
///
/// **Usage:**
/// ```swift
/// // Show achievement celebration
/// InAppNotificationManager.shared.showNotification(
///     InAppNotification(
///         type: .achievement,
///         title: "Level Up!",
///         message: "You reached Level 5",
///         icon: "star.fill"
///     )
/// )
/// ```
class InAppNotificationManager: ObservableObject {
    static let shared = InAppNotificationManager()
    
    // MARK: - Published Properties
    
    @Published var isShowing = false
    @Published var currentNotification: InAppNotification?
    
    // MARK: - Private Properties
    
    private var dismissTimer: Timer?
    
    // MARK: - Initialization
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Shows an in-app notification that covers the entire app
    /// - Parameters:
    ///   - notification: The notification to display
    ///   - autoDismiss: Whether to automatically dismiss after duration (default: true)
    ///   - duration: Auto-dismiss duration in seconds (default: 5.0)
    func showNotification(_ notification: InAppNotification, autoDismiss: Bool = true, duration: TimeInterval = 5.0) {
        DispatchQueue.main.async { [weak self] in
            self?.currentNotification = notification
            self?.isShowing = true
            
            if autoDismiss {
                self?.scheduleAutoDismiss(after: duration)
            }
        }
    }
    
    /// Dismisses the current notification
    func dismissNotification() {
        DispatchQueue.main.async { [weak self] in
            self?.dismissTimer?.invalidate()
            self?.dismissTimer = nil
            self?.isShowing = false
            self?.currentNotification = nil
        }
    }
    
    // MARK: - Private Methods
    
    private func scheduleAutoDismiss(after duration: TimeInterval) {
        dismissTimer?.invalidate()
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            self?.dismissNotification()
        }
    }
}

// MARK: - InAppNotification Model

struct InAppNotification: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let type: NotificationType
    let icon: String
    let actionTitle: String?
    let action: (() -> Void)?
    let dismissible: Bool
    
    enum NotificationType {
        case success
        case warning
        case info
        case error
        
        var backgroundColor: Color {
            switch self {
            case .success: return .green
            case .warning: return .orange
            case .info: return .blue
            case .error: return .red
            }
        }
        
        var textColor: Color {
            return .white
        }
    }
    
    init(
        title: String,
        message: String,
        type: NotificationType = .info,
        icon: String = "bell.fill",
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        dismissible: Bool = true
    ) {
        self.title = title
        self.message = message
        self.type = type
        self.icon = icon
        self.actionTitle = actionTitle
        self.action = action
        self.dismissible = dismissible
    }
}

// MARK: - InAppNotificationView

struct InAppNotificationView: View {
    let notification: InAppNotification
    let onDismiss: () -> Void
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    if notification.dismissible {
                        onDismiss()
                    }
                }
            
            // Notification card
            VStack(spacing: 16) {
                // Header with icon and close button
                HStack {
                    Image(systemName: notification.icon)
                        .font(.title2)
                        .foregroundColor(notification.type.textColor)
                    
                    Text(notification.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(notification.type.textColor)
                    
                    Spacer()
                    
                    if notification.dismissible {
                        Button(action: onDismiss) {
                            Image(systemName: "xmark")
                                .font(.title3)
                                .foregroundColor(notification.type.textColor)
                        }
                    }
                }
                
                // Message
                Text(notification.message)
                    .font(.subheadline)
                    .foregroundColor(notification.type.textColor.opacity(0.9))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                // Action button (if provided)
                if let actionTitle = notification.actionTitle, let action = notification.action {
                    Button(action: {
                        action()
                        onDismiss()
                    }) {
                        Text(actionTitle)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(notification.type.backgroundColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white)
                            .cornerRadius(8)
                    }
                }
            }
            .padding(20)
            .background(notification.type.backgroundColor)
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 5)
            .padding(.horizontal, 20)
        }
        .transition(.asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .move(edge: .top).combined(with: .opacity)
        ))
        .animation(.easeInOut(duration: 0.3), value: notification.id)
    }
}

// MARK: - InAppNotificationOverlay

struct InAppNotificationOverlay: View {
    @ObservedObject var notificationManager = InAppNotificationManager.shared
    
    var body: some View {
        ZStack {
            if notificationManager.isShowing, let notification = notificationManager.currentNotification {
                InAppNotificationView(
                    notification: notification,
                    onDismiss: {
                        notificationManager.dismissNotification()
                    }
                )
                .zIndex(1000) // Ensure it's on top of everything
            }
        }
    }
}
