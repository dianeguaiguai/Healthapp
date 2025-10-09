import SwiftUI
import EventKit

// MARK: - Settings Modal
/// Full-screen modal containing all app settings
struct SettingsModal: View {
    @Environment(\.dismiss) var dismiss
    let healthKitManager: HealthKitManager
    let focusBlockManager: FocusBlockManager

    @ObservedObject var notificationManager = NotificationManager.shared
    @ObservedObject var permissionManager = PermissionManager.shared
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true

    @State private var showingPrivacySettings = false
    @State private var showingEnergyDebug = false
    @State private var showingHealthKitInfo = false
    @State private var showingNotificationSettings = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Preferences Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Preferences")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        VStack(spacing: 8) {
                            // Location Services
                            SettingsRow(
                                icon: "location.fill",
                                title: "Location Services",
                                subtitle: getLocationStatusDescription(),
                                action: {
                                    HStack {
                                        if permissionManager.isLocationAuthorized {
                                            Text("Active")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.green)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .cornerRadius(6)
                                        } else if permissionManager.locationStatus == .denied {
                                            Text("Disabled")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.red)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.red.opacity(0.15))
                                                .cornerRadius(6)
                                        }

                                        Button(action: {
                                            if permissionManager.locationStatus == .notDetermined {
                                                permissionManager.requestLocationPermission()
                                            } else {
                                                permissionManager.locationEnabled.toggle()
                                            }
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Test In-App Notification
                            SettingsRow(
                                icon: "bell.badge",
                                title: "Test In-App Notification",
                                subtitle: "Demonstrate the new notification overlay system"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showTestNotification()
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }

                            // Apple Health
                            SettingsRow(
                                icon: "heart.fill",
                                title: "Apple Health",
                                subtitle: getHealthKitStatus(),
                                action: {
                                    HStack {
                                        if permissionManager.isHealthKitAuthorized {
                                            Text("Active")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.green)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .cornerRadius(6)
                                        } else if permissionManager.healthKitStatus == .sharingDenied {
                                            Text("Disabled")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.red)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.red.opacity(0.15))
                                                .cornerRadius(6)
                                        }

                                        Button(action: {
                                            if permissionManager.healthKitStatus == .notDetermined {
                                                permissionManager.requestHealthKitPermission()
                                            } else if permissionManager.isHealthKitAuthorized {
                                                showingHealthKitInfo = true
                                            } else {
                                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                                    UIApplication.shared.open(url)
                                                }
                                            }
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Smart Notifications
                            SettingsRow(
                                icon: "bell.fill",
                                title: "Smart Notifications",
                                subtitle: permissionManager.getNotificationStatusDescription(),
                                action: {
                                    HStack {
                                        if permissionManager.isNotificationAuthorized {
                                            Text("Active")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.green)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .cornerRadius(6)
                                        } else if permissionManager.notificationStatus == .denied {
                                            Text("Disabled")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.red)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.red.opacity(0.15))
                                                .cornerRadius(6)
                                        }

                                        Button(action: {
                                            if permissionManager.notificationStatus == .notDetermined {
                                                permissionManager.requestNotificationPermission()
                                            } else {
                                                showingNotificationSettings = true
                                            }
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Calendar Sync
                            SettingsRow(
                                icon: "calendar",
                                title: "Calendar Sync",
                                subtitle: permissionManager.getCalendarStatusDescription(),
                                action: {
                                    HStack {
                                        if permissionManager.isCalendarAuthorized {
                                            Text("Active")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.green)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .cornerRadius(6)
                                        } else if permissionManager.calendarStatus == .denied {
                                            Text("Disabled")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.red)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.red.opacity(0.15))
                                                .cornerRadius(6)
                                        }

                                        Button(action: {
                                            if permissionManager.calendarStatus == .notDetermined {
                                                permissionManager.requestCalendarPermission()
                                            } else {
                                                permissionManager.calendarEnabled.toggle()
                                                if !permissionManager.calendarEnabled {
                                                    removeAllFocusBlocksFromCalendar()
                                                }
                                            }
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Dark Mode
                            SettingsRow(
                                icon: "moon.fill",
                                title: "Dark Mode",
                                subtitle: getDarkModeStatusDescription(),
                                action: {
                                    HStack {
                                        if isDarkMode {
                                            Text("Enabled")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.green)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.green.opacity(0.15))
                                                .cornerRadius(6)
                                        } else {
                                            Text("System")
                                                .font(.caption2)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.blue)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.blue.opacity(0.15))
                                                .cornerRadius(6)
                                        }

                                        Button(action: {
                                            isDarkMode.toggle()
                                            updateAppearance(isDarkMode)
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Energy System Info
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 12) {
                                    Image(systemName: "brain.head.profile")
                                        .font(.title3)
                                        .foregroundColor(.white)
                                        .frame(width: 32, height: 32)
                                        .background(Color.primaryRed.opacity(0.2))
                                        .cornerRadius(8)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Energy System")
                                            .font(.headline)
                                        Text("TCM + Neuroscience")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                    }

                                    Spacer()
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(.emeraldGreen)
                                        Text("Personalized to your unique rhythm")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }

                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(.emeraldGreen)
                                        Text("Adapts to your wake/sleep schedule")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }

                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(.emeraldGreen)
                                        Text("Learns from your activity feedback")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.leading, 44)
                            }
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                        }
                        .padding(.horizontal, 24)
                    }

                    // About Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("About")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        VStack(spacing: 8) {
                            SettingsRow(
                                icon: "info.circle.fill",
                                title: "App Version",
                                subtitle: "1.0.0 (Build 1)",
                                showChevron: false
                            )

                            SettingsRow(
                                icon: "questionmark.circle.fill",
                                title: "Help & Support",
                                subtitle: "Get help and contact us"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    if let url = URL(string: "mailto:support@circadianoptimizer.com") {
                                        UIApplication.shared.open(url)
                                    }
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }

                            SettingsRow(
                                icon: "shield.fill",
                                title: "Privacy Settings",
                                subtitle: "Manage your privacy preferences"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showingPrivacySettings = true
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }

                            SettingsRow(
                                icon: "doc.text.fill",
                                title: "Terms of Service",
                                subtitle: "App terms and conditions"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    if let url = URL(string: "https://circadianoptimizer.com/terms") {
                                        UIApplication.shared.open(url)
                                    }
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }

                    // Developer Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Developer")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        VStack(spacing: 8) {
                            SettingsRow(
                                icon: "hammer.fill",
                                title: "Energy Debug",
                                subtitle: "View energy scores and initialization",
                                titleColor: .purple
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showingEnergyDebug = true
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }

                    // Data Management Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Data Management")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        VStack(spacing: 8) {
                            SettingsRow(
                                icon: "arrow.up.doc.fill",
                                title: "Export Data",
                                subtitle: "Download your data",
                                titleColor: .blue
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    exportUserData()
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }

                            SettingsRow(
                                icon: "trash.fill",
                                title: "Delete All Data",
                                subtitle: "Permanently remove all data",
                                titleColor: .red
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .medium)
                                    showDeleteDataAlert()
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }
                .padding(.vertical, 24)
                .padding(.bottom, 32)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingHealthKitInfo) {
                HealthKitInfoSheet(healthKitManager: healthKitManager)
            }
            .sheet(isPresented: $showingNotificationSettings) {
                NotificationSettingsSheet(notificationManager: notificationManager)
            }
            .sheet(isPresented: $showingPrivacySettings) {
                PrivacySettingsView()
            }
            .sheet(isPresented: $showingEnergyDebug) {
                NavigationView {
                    EnergyDebugView(focusBlockManager: focusBlockManager)
                        .navigationBarItems(trailing: Button("Done") {
                            showingEnergyDebug = false
                        })
                }
            }
            .onAppear {
                permissionManager.checkAllPermissionStatuses()
            }
        }
    }

    // MARK: - Helper Functions

    private func getHealthKitStatus() -> String {
        if healthKitManager.hasTodaysWakeTime {
            return "Active - Auto-detected wake: \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!))"
        } else if permissionManager.isHealthKitAuthorized {
            return "Enabled - No recent data"
        } else if permissionManager.healthKitStatus == .sharingDenied {
            return "Permission denied - Enable in Settings"
        } else {
            return "Tap to enable automatic sleep tracking"
        }
    }

    private func getLocationStatusDescription() -> String {
        if permissionManager.isLocationAuthorized {
            return "Active - For sunrise/sunset calculations"
        } else if permissionManager.locationStatus == .denied {
            return "Permission denied - Enable in Settings"
        } else {
            return "Tap to enable location services"
        }
    }

    private func getDarkModeStatusDescription() -> String {
        if isDarkMode {
            return "Dark mode enabled"
        } else {
            return "Follow system setting"
        }
    }

    private func showTestNotification() {
        let notification = InAppNotification(
            title: "Test Notification",
            message: "This is a test of the new in-app notification system that covers the entire app!",
            type: .success,
            icon: "checkmark.circle.fill",
            actionTitle: "Got it!",
            action: {
                AppLogger.info("User acknowledged test notification", category: .general)
            }
        )
        InAppNotificationManager.shared.showNotification(notification)
    }

    private func removeAllFocusBlocksFromCalendar() {
        let eventStore = EKEventStore()

        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess ||
              EKEventStore.authorizationStatus(for: .event) == .writeOnly else {
            AppLogger.warning("No calendar access to remove events", category: .calendar)
            return
        }

        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let endDate = calendar.date(byAdding: .day, value: 30, to: Date()) ?? Date()

        let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
        let events = eventStore.events(matching: predicate)

        let focusBlockEvents = events.filter { event in
            event.title?.contains("🎯") == true &&
            event.notes?.contains("Created by Circadian Optimizer") == true
        }

        for event in focusBlockEvents {
            do {
                try eventStore.remove(event, span: .thisEvent)
                AppLogger.success("Removed focus block event: \(event.title ?? "Unknown")", category: .calendar)
            } catch {
                AppLogger.error("Error removing focus block event: \(error)", category: .calendar)
            }
        }

        AppLogger.info("Removed \(focusBlockEvents.count) focus block events from calendar", category: .calendar)
    }

    private func updateAppearance(_ isDark: Bool) {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }

        window.overrideUserInterfaceStyle = isDark ? .dark : .light
        HapticManager.shared.impact(style: .light)
    }

    private func exportUserData() {
        let exportData = [
            "focusBlocks": "User focus blocks data",
            "preferences": "User preferences data",
            "exported": DateFormatterCache.iso8601.string(from: Date())
        ]

        AppLogger.info("Exporting user data: \(exportData)", category: .preferences)
        HapticManager.shared.notification(type: .success)
    }

    private func showDeleteDataAlert() {
        AppLogger.debug("Delete data alert would appear here", category: .preferences)
        HapticManager.shared.notification(type: .warning)
    }
}
