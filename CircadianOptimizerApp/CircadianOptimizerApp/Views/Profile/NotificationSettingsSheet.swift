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
                                AppLogger.info("[PROFILE_SETTINGS] Notification permission requested via PermissionGate", category: .permissions)
                                PermissionGate.shared.requestPermission(.notifications, from: .profileSettings)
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
                            
                            // Individual Category Toggles (5 core types)
                            if permissionManager.notificationsEnabled {
                                VStack(spacing: 12) {
                                    ForEach(NotificationManager.NotificationCategory.allCases, id: \.rawValue) { category in
                                        // Only show Family toggle if family mode has been used
                                        if category != .family || hasFamilyModeData() {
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
                        }
                        .padding(.horizontal)
                    }
                    
                    // How It Works
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How Smart Notifications Work")
                            .font(.headline)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            NotificationInfoRow(
                                icon: "sun.max.fill",
                                title: "Daily Briefing",
                                description: "One morning notification with your sleep quality, energy outlook, streak status, and any sleep debt — all in one."
                            )
                            
                            NotificationInfoRow(
                                icon: "fork.knife",
                                title: "Meal Reminders",
                                description: "Reminders 15 minutes before optimal meal times based on your wake and sleep schedule."
                            )
                            
                            NotificationInfoRow(
                                icon: "target",
                                title: "Focus Block Reminders",
                                description: "Get notified 10 minutes before scheduled focus blocks to help you prepare."
                            )
                            
                            NotificationInfoRow(
                                icon: "drop.fill",
                                title: "Hydration Reminders",
                                description: "Smart reminders every 90 minutes during wake hours. Pauses during focus blocks and stops when goal is met."
                            )
                            
                            NotificationInfoRow(
                                icon: "person.2.fill",
                                title: "Family Notifications",
                                description: "Nudges, invites, and challenge updates from family members."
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
        case .dailyBriefing:
            return permissionManager.dailyBriefingNotifications
        case .mealTime:
            return permissionManager.mealTimeNotifications
        case .focusBlock:
            return permissionManager.focusBlockReminders
        case .hydration:
            return permissionManager.hydrationNotifications
        case .family:
            return permissionManager.familyNotifications
        }
    }
    
    private func setCategoryEnabled(_ category: NotificationManager.NotificationCategory, enabled: Bool) {
        switch category {
        case .dailyBriefing:
            permissionManager.dailyBriefingNotifications = enabled
        case .mealTime:
            permissionManager.mealTimeNotifications = enabled
        case .focusBlock:
            permissionManager.focusBlockReminders = enabled
        case .hydration:
            permissionManager.hydrationNotifications = enabled
            if enabled {
                HydrationManager.shared.forceScheduleHydrationReminders()
            } else {
                HydrationManager.shared.cancelHydrationReminders()
            }
        case .family:
            permissionManager.familyNotifications = enabled
        }
        notificationManager.saveUserPreferences()
    }
    
    private func hasFamilyModeData() -> Bool {
        // Show family toggle if user has used family mode (has stored family members)
        let members = UserDefaults.standard.data(forKey: "familyMembers")
        return members != nil
    }
}

// MARK: - Supporting Views

struct NotificationCategoryRow: View {
    let category: NotificationManager.NotificationCategory
    let isEnabled: Bool
    let onToggle: (Bool) -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: category.icon)
                .font(.title3)
                .foregroundColor(category.color)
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
            .toggleStyle(SwitchToggleStyle(tint: category.color))
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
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
