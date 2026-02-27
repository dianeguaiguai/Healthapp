import SwiftUI
import UserNotifications
import UIKit

/// Notification permission screen for onboarding flow
struct OnboardingNotificationPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequesting = false
    @State private var permissionStep: PermissionStep = .initial

    let onNext: () -> Void
    let onBack: () -> Void

    enum PermissionStep {
        case initial        // Show permission request
        case granted        // Permission granted
        case denied         // Permission denied
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                HStack {
                    Button(action: onBack) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 40, height: 40)
                            .shadow(radius: 4)
                            .overlay(
                                Image(systemName: "chevron.left")
                                    .foregroundColor(.primary)
                            )
                    }
                    Spacer()
                }
                .padding(.horizontal)

                if permissionStep == .initial {
                    NotificationsBeforeState(
                        isLoading: isRequesting,
                        onEnable: requestPermission,
                        onSkip: skip
                    )
                } else {
                    NotificationsAfterState(
                        isGranted: permissionStep == .granted,
                        onNext: onNext
                    )
                }
            }
            .padding()
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .onAppear {
            // Check if permission was already granted
            if permissionManager.notificationState == .granted {
                permissionStep = .granted
            } else if permissionManager.notificationState == .denied {
                permissionStep = .denied
            }
        }
    }

    private func requestPermission() {
        guard !isRequesting else { return }

        isRequesting = true
        AppLogger.info("🔔 User initiated notification permission request during onboarding", category: .permissions)

        Task {
            let granted = await permissionManager.requestNotificationPermission()

            await MainActor.run {
                isRequesting = false

                if granted {
                    permissionManager.notificationsEnabled = true
                    permissionStep = .granted
                    AppLogger.info("🔔 Notification permission granted during onboarding", category: .permissions)
                    
                    // Register for remote push notifications now that permission is granted
                    UIApplication.shared.registerForRemoteNotifications()
                    AppLogger.info("🔔 Registered for remote push notifications after onboarding permission grant", category: .permissions)
                } else {
                    permissionManager.notificationsEnabled = false
                    permissionStep = .denied
                    AppLogger.info("🔔 Notification permission denied during onboarding", category: .permissions)
                }
            }
        }
    }

    private func skip() {
        permissionManager.notificationsEnabled = false
        onNext()
    }
}

// MARK: - Before State
struct NotificationsBeforeState: View {
    let isLoading: Bool
    let onEnable: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Stay on track with reminders")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Get personalized nudges at the right time")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Icon
            ZStack {
                LinearGradient(
                    colors: [Color.yellow, Color.orange],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: 128, height: 128)
                .cornerRadius(32)
                .shadow(color: .orange.opacity(0.3), radius: 16, y: 8)

                Image(systemName: "bell.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)

            // Example notifications
            VStack(alignment: .leading, spacing: 12) {
                Text("Example reminders:")
                    .font(.headline)

                NotificationExample(
                    icon: "💧",
                    title: "Hydration reminder",
                    message: "You're in an optimal hydration window. Drink some water!",
                    time: "10:30 AM"
                )

                NotificationExample(
                    icon: "🧘",
                    title: "Energy dip ahead",
                    message: "Take a 5-minute break before your afternoon slump",
                    time: "2:00 PM"
                )

                NotificationExample(
                    icon: "😴",
                    title: "Wind down time",
                    message: "Start your evening routine for better sleep",
                    time: "9:00 PM"
                )
            }

            // Privacy note
            HStack(spacing: 8) {
                Text("🔕")
                Text("**Smart & respectful.** We'll only send helpful reminders during your active hours. You can customize anytime.")
                    .font(.subheadline)
                    .foregroundColor(Color.yellow.opacity(0.9))
            }
            .padding()
            .background(Color.yellow.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.yellow.opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Buttons
            VStack(spacing: 12) {
                if isLoading {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text("Connecting...")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                } else {
                    Button(action: onEnable) {
                        Text("Enable Notifications")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: [Color.purple, Color.blue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                            .shadow(radius: 8)
                    }
                }

                Button(action: onSkip) {
                    Text("Skip for now")
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }
}

// MARK: - After State
struct NotificationsAfterState: View {
    let isGranted: Bool
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Success icon
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green : Color.orange)
                    .frame(width: 128, height: 128)
                    .shadow(color: (isGranted ? Color.green : Color.orange).opacity(0.3), radius: 16, y: 8)

                Image(systemName: isGranted ? "checkmark" : "info")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(.white)
            }

            // Title
            VStack(spacing: 8) {
                Text(isGranted ? "Notifications Enabled!" : "Notifications Disabled")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text(isGranted ?
                     "Here's your personalized schedule" :
                     "You can enable notifications later in Settings if you change your mind")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Scheduled notifications (only show if granted)
            if isGranted {
                VStack(spacing: 12) {
                    ScheduledNotification(
                        icon: "💧",
                        title: "Morning hydration",
                        time: "10:00 AM",
                        description: "Optimal time for water intake"
                    )

                    ScheduledNotification(
                        icon: "🍽️",
                        title: "Lunch reminder",
                        time: "12:30 PM",
                        description: "Fuel your metabolic energy"
                    )

                    ScheduledNotification(
                        icon: "🧘",
                        title: "Afternoon break",
                        time: "3:00 PM",
                        description: "Recharge before evening tasks"
                    )

                    ScheduledNotification(
                        icon: "😴",
                        title: "Evening wind-down",
                        time: "9:30 PM",
                        description: "Prepare for quality sleep"
                    )
                }
            }

            // Success message
            HStack(spacing: 8) {
                Text("🔔")
                Text(isGranted ?
                     "**All set!** Your reminders are timed to your unique energy pattern." :
                     "**No problem!** You can still use the app without notifications.")
                    .font(.subheadline)
                    .foregroundColor((isGranted ? Color.purple : Color.orange).opacity(0.9))
            }
            .padding()
            .background((isGranted ? Color.purple : Color.orange).opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke((isGranted ? Color.purple : Color.orange).opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Continue button
            Button(action: onNext) {
                Text("Continue")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(radius: 8)
            }
        }
    }
}

// MARK: - Supporting Views
struct NotificationExample: View {
    let icon: String
    let title: String
    let message: String
    let time: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(icon)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .fontWeight(.semibold)
                    Spacer()
                    Text(time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text(message)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}

struct ScheduledNotification: View {
    let icon: String
    let title: String
    let time: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.purple.opacity(0.2))
                    .frame(width: 56, height: 56)

                Text(icon)
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .fontWeight(.semibold)

                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Text(time)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.purple)
            }

            Spacer()

            Image(systemName: "checkmark")
                .foregroundColor(.green)
                .font(.title3)
        }
        .padding()
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.purple.opacity(0.3), lineWidth: 2)
        )
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}

// MARK: - Preview
struct OnboardingNotificationPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingNotificationPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}
