import SwiftUI
import EventKit
import UserNotifications
import UIKit

struct StayOnTrackView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    
    @State private var calendarGranted: Bool? = nil
    @State private var notificationGranted: Bool? = nil
    @State private var isRequestingCalendar = false
    @State private var isRequestingNotification = false
    
    let onNext: () -> Void
    let onBack: () -> Void
    
    private var bothDecided: Bool {
        calendarGranted != nil && notificationGranted != nil
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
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
                
                VStack(spacing: 8) {
                    Text("Stay on Track")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Two optional tools to help you maintain your rhythm")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                // Calendar Section
                permissionCard(
                    icon: "calendar",
                    iconGradient: [.purple, .blue],
                    title: "Smart Calendar",
                    subtitle: "Schedule focus blocks during your peak energy hours",
                    features: [
                        ("target", "Optimal focus blocks based on your energy curve"),
                        ("clock.arrow.2.circlepath", "Meeting times that match your rhythm"),
                        ("brain.head.profile", "Deep work slots when you're sharpest")
                    ],
                    isGranted: calendarGranted,
                    isRequesting: isRequestingCalendar,
                    enableLabel: "Enable Calendar",
                    onEnable: requestCalendar,
                    grantedLabel: "Calendar Connected"
                )
                
                // Notification Section
                permissionCard(
                    icon: "bell.fill",
                    iconGradient: [.yellow, .orange],
                    title: "Smart Reminders",
                    subtitle: "Get nudges timed to your energy pattern",
                    features: [
                        ("drop.fill", "Hydration reminders at optimal windows"),
                        ("battery.75percent", "Alerts before energy dips"),
                        ("moon.zzz.fill", "Wind-down cues for better sleep")
                    ],
                    isGranted: notificationGranted,
                    isRequesting: isRequestingNotification,
                    enableLabel: "Enable Notifications",
                    onEnable: requestNotification,
                    grantedLabel: "Notifications Enabled"
                )
                
                // Privacy note
                HStack(spacing: 10) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(.green)
                    Text("Both are optional. You can change these anytime in Settings.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.green.opacity(0.06))
                .cornerRadius(12)
                .padding(.horizontal)
                
                // Continue / Skip
                VStack(spacing: 12) {
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        Text(bothDecided ? "Continue" : "Skip for Now")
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
                    
                    if !bothDecided {
                        Button(action: {
                            onNext()
                        }) {
                            Text("I'll set these up later")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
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
            if permissionManager.calendarState == .granted {
                calendarGranted = true
                permissionManager.calendarEnabled = true
            }
            if permissionManager.notificationState == .granted {
                notificationGranted = true
                permissionManager.notificationsEnabled = true
            }
        }
    }
    
    // MARK: - Permission Requests
    
    private func requestCalendar() {
        guard !isRequestingCalendar else { return }
        isRequestingCalendar = true
        
        Task {
            var granted = await permissionManager.requestCalendarFullAccessPermission()
            if !granted {
                granted = await permissionManager.requestCalendarAddEventsOnlyPermission()
            }
            
            await MainActor.run {
                isRequestingCalendar = false
                calendarGranted = granted
                permissionManager.calendarEnabled = granted
                if granted {
                    permissionManager.refreshCalendarState()
                }
            }
        }
    }
    
    private func requestNotification() {
        guard !isRequestingNotification else { return }
        isRequestingNotification = true
        
        Task {
            let granted = await permissionManager.requestNotificationPermission()
            
            await MainActor.run {
                isRequestingNotification = false
                notificationGranted = granted
                permissionManager.notificationsEnabled = granted
                if granted {
                    UIApplication.shared.registerForRemoteNotifications()
                }
            }
        }
    }
    
    // MARK: - Reusable Permission Card
    
    @ViewBuilder
    private func permissionCard(
        icon: String,
        iconGradient: [Color],
        title: String,
        subtitle: String,
        features: [(icon: String, text: String)],
        isGranted: Bool?,
        isRequesting: Bool,
        enableLabel: String,
        onEnable: @escaping () -> Void,
        grantedLabel: String
    ) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    LinearGradient(colors: iconGradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                        .frame(width: 48, height: 48)
                        .cornerRadius(14)
                    
                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isGranted == true {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.title2)
                }
            }
            
            if isGranted == nil {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(features.indices, id: \.self) { idx in
                        HStack(spacing: 10) {
                            Image(systemName: features[idx].icon)
                                .foregroundColor(iconGradient.first ?? .blue)
                                .font(.subheadline)
                                .frame(width: 22)
                            Text(features[idx].text)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                if isRequesting {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(.white)
                        Text("Connecting...")
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(LinearGradient(colors: iconGradient, startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(12)
                } else {
                    Button(action: onEnable) {
                        Text(enableLabel)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(LinearGradient(colors: iconGradient, startPoint: .leading, endPoint: .trailing))
                            .cornerRadius(12)
                    }
                }
            } else if isGranted == true {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark")
                        .foregroundColor(.green)
                    Text(grantedLabel)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.green)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.green.opacity(0.08))
                .cornerRadius(10)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundColor(.orange)
                    Text("You can enable this later in Settings")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.06))
                .cornerRadius(10)
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
        .padding(.horizontal)
    }
}

struct StayOnTrackView_Previews: PreviewProvider {
    static var previews: some View {
        StayOnTrackView(onNext: {}, onBack: {})
    }
}
