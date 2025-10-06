import SwiftUI
import UserNotifications

struct NotificationSettingsSheet: View {
    @ObservedObject var notificationManager: NotificationManager
    @ObservedObject var permissionManager = PermissionManager.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.blue)
                        
                        Text("Smart Notifications")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("Get intelligent reminders based on your energy patterns, meal times, and focus blocks.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding(.top)
                    
                    // Permission Status
                    if permissionManager.notificationStatus != .authorized {
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Notifications Not Enabled")
                                    .font(.headline)
                                    .foregroundColor(.orange)
                            }
                            
                            Text("Enable notifications to receive smart reminders about your energy patterns, meal times, and focus blocks.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                            
                            Button(action: {
                                permissionManager.requestNotificationPermission()
                            }) {
                                Text("Enable Notifications")
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(Color.blue)
                                    .cornerRadius(12)
                            }
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(12)
                        .padding(.horizontal)
                    }
                    
                    // Notification Categories
                    if permissionManager.notificationStatus == .authorized {
                        VStack(spacing: 16) {
                            // Master Toggle
                            VStack(spacing: 12) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("All Notifications")
                                            .font(.headline)
                                        Text("Enable or disable all smart notifications")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Toggle("", isOn: $permissionManager.notificationsEnabled)
                                        .toggleStyle(SwitchToggleStyle(tint: .blue))
                                        .onChange(of: permissionManager.notificationsEnabled) { _, _ in
                                            notificationManager.saveUserPreferences()
                                        }
                                }
                                .padding()
                                .background(Color(.systemGray6))
                                .cornerRadius(12)
                            }
                            
                            // Individual Categories
                            if permissionManager.notificationsEnabled {
                                VStack(spacing: 12) {
                                    ForEach(NotificationManager.NotificationCategory.allCases, id: \.rawValue) { category in
                                        NotificationCategoryRow(
                                            category: category,
                                            isEnabled: getCategoryEnabled(category),
                                            onToggle: { enabled in
                                                setCategoryEnabled(category, enabled: enabled)
                                            }
                                        )
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // How It Works
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How Smart Notifications Work")
                            .font(.headline)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            NotificationInfoRow(
                                icon: "brain.head.profile",
                                title: "Energy Dip Alerts",
                                description: "Get notified during your natural energy dips (6-7 hours after waking) with suggestions for NSDR or light movement."
                            )
                            
                            NotificationInfoRow(
                                icon: "fork.knife",
                                title: "Meal Time Reminders",
                                description: "Receive reminders 15 minutes before optimal meal times based on your wake and sleep schedule."
                            )
                            
                            NotificationInfoRow(
                                icon: "target",
                                title: "Focus Block Reminders",
                                description: "Get notified 10 minutes before scheduled focus blocks to help you prepare and stay on track."
                            )
                            
                            NotificationInfoRow(
                                icon: "flame.fill",
                                title: "Streak Reminders",
                                description: "Motivational reminders to maintain your focus block streak, sent 2 hours before your sleep time."
                            )
                            
                            NotificationInfoRow(
                                icon: "moon.zzz.fill",
                                title: "Sleep Debt Alerts",
                                description: "Get notified when sleep debt affects your energy predictions, with suggestions for lighter activities."
                            )
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    .padding(.horizontal)
                    
                    Spacer(minLength: 100)
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            permissionManager.checkAllPermissionStatuses()
        }
    }
    
    // MARK: - Helper Functions
    
    private func getCategoryEnabled(_ category: NotificationManager.NotificationCategory) -> Bool {
        switch category {
        case .energyDip:
            return permissionManager.energyDipNotifications
        case .mealTime:
            return permissionManager.mealTimeNotifications
        case .focusBlock:
            return permissionManager.focusBlockReminders
        case .streak:
            return permissionManager.streakReminders
        case .sleepDebt:
            return permissionManager.sleepDebtAlerts
        }
    }
    
    private func setCategoryEnabled(_ category: NotificationManager.NotificationCategory, enabled: Bool) {
        switch category {
        case .energyDip:
            permissionManager.energyDipNotifications = enabled
        case .mealTime:
            permissionManager.mealTimeNotifications = enabled
        case .focusBlock:
            permissionManager.focusBlockReminders = enabled
        case .streak:
            permissionManager.streakReminders = enabled
        case .sleepDebt:
            permissionManager.sleepDebtAlerts = enabled
        }
        notificationManager.saveUserPreferences()
    }
}

// MARK: - Supporting Views

struct NotificationCategoryRow: View {
    let category: NotificationManager.NotificationCategory
    let isEnabled: Bool
    let onToggle: (Bool) -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: getCategoryIcon(category))
                .font(.title3)
                .foregroundColor(getCategoryColor(category))
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(category.displayName)
                    .font(.headline)
                Text(category.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Toggle("", isOn: Binding(
                get: { isEnabled },
                set: onToggle
            ))
            .toggleStyle(SwitchToggleStyle(tint: getCategoryColor(category)))
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private func getCategoryIcon(_ category: NotificationManager.NotificationCategory) -> String {
        switch category {
        case .energyDip: return "brain.head.profile"
        case .mealTime: return "fork.knife"
        case .focusBlock: return "target"
        case .streak: return "flame.fill"
        case .sleepDebt: return "moon.zzz.fill"
        }
    }
    
    private func getCategoryColor(_ category: NotificationManager.NotificationCategory) -> Color {
        switch category {
        case .energyDip: return .purple
        case .mealTime: return .orange
        case .focusBlock: return .blue
        case .streak: return .red
        case .sleepDebt: return .indigo
        }
    }
}

struct NotificationInfoRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24, height: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

#Preview {
    NotificationSettingsSheet(notificationManager: NotificationManager.shared)
}
