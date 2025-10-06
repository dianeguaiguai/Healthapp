import Foundation
import SwiftUI
import CoreLocation
import EventKit
import HealthKit
import UserNotifications

struct ProfileView: View {
    let focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @State private var notificationsEnabled = true
    @State private var locationEnabled = true
    @State private var healthKitEnabled = true
    @State private var calendarEnabled = UserDefaults.standard.bool(forKey: "calendarSyncEnabled")
    @State private var darkModeEnabled = false
    @State private var showingEditProfile = false
    @State private var showingPrivacySettings = false
    @State private var showingEnergyDebug = false
    @State private var showingHealthKitInfo = false
    @StateObject private var healthKitManager = HealthKitManager()
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Profile")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Manage your preferences and settings")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // User Info
                CardView {
                    VStack(spacing: 16) {
                        HStack {
                            ZStack {
                                Circle()
                                    .fill(Color.primaryRed.opacity(0.2))
                                    .frame(width: 60, height: 60)

                                Text(getUserInitials())
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primaryRed)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(getUserName())
                                    .font(.headline)

                                Text("Member since September 2025")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Button("Edit") {
                                HapticManager.shared.impact(style: .light)
                                showingEditProfile = true
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
                .padding(.horizontal, 24)

                // Streak Stats
                CardView {
                    VStack(spacing: 20) {
                        HStack {
                            Label("Your Progress", systemImage: "chart.line.uptrend.xyaxis")
                                .font(.headline)
                                .foregroundColor(.primaryRed)
                            Spacer()
                        }

                        // Streak Stats Grid
                        HStack(spacing: 16) {
                            // Current Streak
                            VStack(spacing: 8) {
                                Text(streakManager.getStreakEmoji())
                                    .font(.system(size: 40))

                                Text("\(streakManager.currentStreak)")
                                    .font(.title.bold())
                                    .foregroundColor(.primary)

                                Text("Current Streak")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.orange.opacity(0.1))
                            )

                            // Longest Streak
                            VStack(spacing: 8) {
                                Text("🏆")
                                    .font(.system(size: 40))

                                Text("\(streakManager.longestStreak)")
                                    .font(.title.bold())
                                    .foregroundColor(.primary)

                                Text("Best Streak")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.primaryRed.opacity(0.1))
                            )

                            // Total Active Days
                            VStack(spacing: 8) {
                                Text("📅")
                                    .font(.system(size: 40))

                                Text("\(streakManager.totalActiveDays)")
                                    .font(.title.bold())
                                    .foregroundColor(.primary)

                                Text("Total Days")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.emeraldGreen.opacity(0.1))
                            )
                        }

                        // Motivational Message
                        if streakManager.currentStreak > 0 {
                            HStack(spacing: 8) {
                                Image(systemName: "star.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)

                                Text(getStreakMotivation())
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal)
                        }
                    }
                }
                .padding(.horizontal, 24)

                // Settings Sections
                VStack(alignment: .leading, spacing: 16) {
                    Text("Preferences")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 8) {
                        SettingsRow(
                            icon: "bell.fill",
                            title: "Notifications",
                            subtitle: "Activity reminders and tips",
                            action: {
                                Toggle("", isOn: $notificationsEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            }
                        )

                        SettingsRow(
                            icon: "location.fill",
                            title: "Location Services",
                            subtitle: "For sunrise/sunset calculations",
                            action: {
                                Toggle("", isOn: $locationEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            }
                        )

                        SettingsRow(
                            icon: "heart.fill",
                            title: "Apple Health",
                            subtitle: getHealthKitStatus(),
                            action: {
                                HStack {
                                    // Status badge (when active)
                                    if healthKitManager.authorizationStatus == .sharingAuthorized {
                                        Text("Active")
                                            .font(.caption2)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.green)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.green.opacity(0.15))
                                            .cornerRadius(6)
                                    }
                                    
                                    // Chevron (always visible - consistent with other rows)
                                    Button(action: {
                                        if healthKitManager.authorizationStatus == .notDetermined {
                                            healthKitManager.requestHealthKitPermissions()
                                        } else if healthKitManager.authorizationStatus == .sharingAuthorized {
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

                        SettingsRow(
                            icon: "calendar",
                            title: "Calendar Sync",
                            subtitle: "Focus blocks and events",
                            action: {
                                Toggle("", isOn: $calendarEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    .onChange(of: calendarEnabled) { _, newValue in
                                        UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
                                        UserDefaults.standard.set(newValue, forKey: "calendarSyncEnabled")

                                        // If disabling calendar sync, remove all existing calendar events
                                        if !newValue {
                                            removeAllFocusBlocksFromCalendar()
                                        }

                                        HapticManager.shared.impact(style: .light)
                                    }
                            }
                        )

                        SettingsRow(
                            icon: "moon.fill",
                            title: "Dark Mode",
                            subtitle: isDarkMode ? "Enabled" : "Follow system setting",
                            action: {
                                Toggle("", isOn: $isDarkMode)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    .onChange(of: isDarkMode) { _, newValue in
                                        updateAppearance(newValue)
                                    }
                            }
                        )

                        // MARK: - Development Testing Section
                        #if DEBUG
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                Image(systemName: "testtube.2")
                                    .font(.title3)
                                    .foregroundColor(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Color.orange)
                                    .cornerRadius(8)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sleep Testing")
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    Text("Simulate sleep debt for testing")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }

                            // Current sleep status
                            HStack {
                                Text("Current Sleep Debt:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                                Text("\(String(format: "%.1f", healthKitManager.sleepDebtHours)) hours")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(healthKitManager.sleepDebt > 0 ? .orange : .green)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(.systemGray6))
                            .cornerRadius(8)

                            // Testing buttons
                            HStack(spacing: 8) {
                                Button("No Debt") {
                                    healthKitManager.resetSleepSimulation()
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("1h Debt") {
                                    healthKitManager.simulateSleepDebt(hours: 1.0)
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("2h Debt") {
                                    healthKitManager.simulateSleepDebt(hours: 2.0)
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("3h Debt") {
                                    healthKitManager.simulateSleepDebt(hours: 3.0)
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        #endif

                        // Energy System Info (no toggle - unified system)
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

                            // Additional info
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

                // App Info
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
                                // Open help documentation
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
                                // Open terms of service URL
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

                // Developer Tools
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

                // Danger Zone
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
            .padding(.bottom, 100)
        }
        .sheet(isPresented: $showingEditProfile) {
            EditProfileView()
        }
        .sheet(isPresented: $showingHealthKitInfo) {
            HealthKitInfoSheet(healthKitManager: healthKitManager)
        }
        .onAppear {
            // Sync preferences with actual permissions
            syncPreferencesWithPermissions()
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
    }

    private func syncPreferencesWithPermissions() {
        // Check actual notification permissions
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notificationsEnabled = settings.authorizationStatus == .authorized
            }
        }

        // Check location permissions
        let locationManager = CLLocationManager()
        locationEnabled = locationManager.authorizationStatus == .authorizedWhenInUse ||
                         locationManager.authorizationStatus == .authorizedAlways

        // Check HealthKit permissions (simplified)
        if HKHealthStore.isHealthDataAvailable() {
            healthKitEnabled = true // Would need proper permission check in real app
        }

        // Don't override user's calendar sync preference automatically
        // Only update if not yet set by user
        if UserDefaults.standard.object(forKey: "calendarSyncUserSet") == nil {
            let hasPermission = EKEventStore.authorizationStatus(for: .event) == .fullAccess ||
                               EKEventStore.authorizationStatus(for: .event) == .writeOnly
            calendarEnabled = hasPermission
            // Set the user preference to match the initial permission state
            UserDefaults.standard.set(hasPermission, forKey: "calendarSyncEnabled")
            UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
        } else {
            // User has already set their preference, respect it
            calendarEnabled = UserDefaults.standard.bool(forKey: "calendarSyncEnabled")
        }

        // Sync dark mode state
        darkModeEnabled = isDarkMode || colorScheme == .dark
    }

    private func removeAllFocusBlocksFromCalendar() {
        let eventStore = EKEventStore()

        // Check if we have calendar access
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess ||
              EKEventStore.authorizationStatus(for: .event) == .writeOnly else {
            AppLogger.warning("No calendar access to remove events", category: .calendar)
            return
        }

        // Get all events from the last 30 days to the next 30 days
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let endDate = calendar.date(byAdding: .day, value: 30, to: Date()) ?? Date()

        let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
        let events = eventStore.events(matching: predicate)

        // Find and remove all Circadian Optimizer events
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
        // Create export data
        let exportData = [
            "focusBlocks": "User focus blocks data",
            "preferences": "User preferences data",
            "exported": DateFormatterCache.iso8601.string(from: Date())
        ]

        // In a real app, this would create a JSON file and share it
        AppLogger.info("Exporting user data: \(exportData)", category: .preferences)

        // Show success message (in a real app, use proper sharing)
        HapticManager.shared.notification(type: .success)
    }

    private func showDeleteDataAlert() {
        // In a real app, this would show an alert controller
        AppLogger.debug("Delete data alert would appear here", category: .preferences)

        // For now, just provide haptic feedback
        HapticManager.shared.notification(type: .warning)
    }

    private func getUserName() -> String {
        return UserDefaults.standard.string(forKey: "userName") ?? "User"
    }

    private func getUserInitials() -> String {
        let name = getUserName()
        let components = name.components(separatedBy: " ")
        if components.count >= 2 {
            return String(components[0].prefix(1) + components[1].prefix(1)).uppercased()
        } else {
            return String(name.prefix(2)).uppercased()
        }
    }

    private func getStreakMotivation() -> String {
        let streak = streakManager.currentStreak

        if streak >= 30 {
            return "Legendary! You've built an incredible habit. Keep it up!"
        } else if streak >= 14 {
            return "Amazing consistency! You're in the top tier of users."
        } else if streak >= 7 {
            return "One week strong! You're building real momentum."
        } else if streak >= 3 {
            return "Great job! Keep the streak alive for maximum benefits."
        } else {
            return "Keep going! Every day brings you closer to your goals."
        }
    }

    private func getHealthKitStatus() -> String {
        if healthKitManager.hasTodaysWakeTime {
            return "Active - Auto-detected wake: \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!))"
        } else if healthKitManager.authorizationStatus == .sharingAuthorized {
            return "Enabled - No recent data"
        } else {
            return "Tap to enable automatic sleep tracking"
        }
    }
}
