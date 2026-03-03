import SwiftUI
import EventKit
import HealthKit

// MARK: - Settings Modal
/// Full-screen modal containing all app settings
struct SettingsModal: View {
    @Environment(\.dismiss) var dismiss
    let healthKitManager: HealthKitManager
    let focusBlockManager: FocusBlockManager
    let energyScoringEngine: EnergyScoringEngine
    let energyProfileManager: EnergyDataManager

    @ObservedObject var notificationManager = NotificationManager.shared
    @ObservedObject var permissionManager = PermissionManagerV2.shared
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true

    @State private var showingEnergyDebug = false
    @State private var showingHealthKitInfo = false
    @State private var healthKitInfoMode: HealthKitSheetMode = .sleep
    @State private var showingNotificationSettings = false
    @State private var showingIntermittentFastingSettings = false
    @State private var showingCycleSettings = false
    @State private var showingDebugMenu = false
    @State private var showingPrivacyPolicy = false
    @State private var showingTermsOfService = false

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
                                        // Status indicator
                                        if permissionManager.locationState == .granted {
                                            // Green circle with checkmark (granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.green)
                                                .clipShape(Circle())
                                        } else {
                                            // Gray circle (not granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.gray)
                                                .clipShape(Circle())
                                        }
                                        
                                        // Chevron button (always shown)
                                        Button(action: {
                                            AppLogger.info("[PROFILE_SETTINGS] Location settings requested - redirecting to iOS Settings", category: .permissions)
                                            permissionManager.openSettings()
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
                                        // Status indicator
                                        if permissionManager.notificationState == .granted {
                                            // Green circle with checkmark (granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.green)
                                                .clipShape(Circle())

                                            // Chevron button (when granted)
                                            Button(action: {
                                                showingNotificationSettings = true
                                                HapticManager.shared.impact(style: .light)
                                            }) {
                                                Image(systemName: "chevron.right")
                                                    .foregroundColor(.secondary)
                                                    .font(.caption)
                                            }
                                        } else {
                                            // Gray circle (not granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.gray)
                                                .clipShape(Circle())

                                            // Chevron button (when not granted)
                                            Button(action: {
                                                AppLogger.info("[PROFILE_SETTINGS] Notification settings requested - redirecting to iOS Settings", category: .permissions)
                                                permissionManager.openSettings()
                                                HapticManager.shared.impact(style: .light)
                                            }) {
                                                Image(systemName: "chevron.right")
                                                    .foregroundColor(.secondary)
                                                    .font(.caption)
                                            }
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
                                        // Status indicator
                                        if permissionManager.calendarState == .granted && permissionManager.calendarEnabled {
                                            // Green circle with checkmark (granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.green)
                                                .clipShape(Circle())
                                        } else {
                                            // Gray circle (not granted)
                                            Image(systemName: "checkmark")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(.white)
                                                .frame(width: 24, height: 24)
                                                .background(Color.gray)
                                                .clipShape(Circle())
                                        }
                                        
                                        // Chevron button (always shown)
                                        Button(action: {
                                            AppLogger.info("[PROFILE_SETTINGS] Calendar settings requested - redirecting to iOS Settings", category: .permissions)
                                            
                                            // Debug: Log current calendar state before redirecting
                                            let currentStatus = EKEventStore.authorizationStatus(for: .event)
                                            AppLogger.info("[PROFILE_SETTINGS] Current calendar status before redirect: \(currentStatus.rawValue) (\(currentStatus))", category: .permissions)
                                            AppLogger.info("[PROFILE_SETTINGS] Current app calendar state: \(permissionManager.calendarState)", category: .permissions)
                                            
                                            permissionManager.openSettings()
                                            HapticManager.shared.impact(style: .light)
                                            
                                            // Force refresh calendar state after a delay
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                                AppLogger.info("[PROFILE_SETTINGS] Force refreshing calendar state after settings redirect", category: .permissions)
                                                permissionManager.refreshCalendarState()
                                            }
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Apple Health Setup
                            SettingsRow(
                                icon: "heart.fill",
                                title: "Sleep",
                                subtitle: getHealthKitSetupStatus(),
                                action: {
                                    HStack {
                                        let displayStatus = healthKitManager.getHealthKitDisplayStatusSync()

                                        // Status indicator
                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(width: 24, height: 24)
                                            .background(displayStatus == .automatic ? Color.green : Color.blue)
                                            .clipShape(Circle())

                                        // Chevron button
                                        Button(action: {
                                            healthKitInfoMode = .sleep
                                            // Refresh status before showing
                                            let manager = PermissionManagerV2.shared
                                            manager.refreshHealthKitState()
                                            showingHealthKitInfo = true
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Exercise Activity
                            SettingsRow(
                                icon: "figure.walk",
                                title: "Exercise Activity",
                                subtitle: getExerciseActivityStatus(),
                                action: {
                                    HStack {
                                        let activityStatus = healthKitManager.getActivityDisplayStatusSync()

                                        // Status indicator
                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(width: 24, height: 24)
                                            .background(activityStatus == .automatic ? Color.green : Color.blue)
                                            .clipShape(Circle())

                                        // Chevron button
                                        Button(action: {
                                            healthKitInfoMode = .exercise
                                            // Refresh activity status before showing
                                            let manager = PermissionManagerV2.shared
                                            healthKitManager.loadHealthData()
                                            manager.refreshAllPermissionStates()
                                            showingHealthKitInfo = true
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Intermittent Fasting
                            SettingsRow(
                                icon: "fork.knife",
                                title: "Intermittent Fasting",
                                subtitle: getIntermittentFastingStatus(),
                                action: {
                                    HStack {
                                        // Status indicator
                                        let isActive = IntermittentFastingManager.shared.isActive

                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(width: 24, height: 24)
                                            .background(isActive ? Color.green : Color.gray)
                                            .clipShape(Circle())

                                        // Chevron button
                                        Button(action: {
                                            showingIntermittentFastingSettings = true
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

                            // Cycle Tracking
                            SettingsRow(
                                icon: "moon.stars.fill",
                                title: "Cycle Tracking",
                                subtitle: getCycleTrackingStatus(),
                                action: {
                                    HStack {
                                        let isActive = UserPreferencesManager.shared.cycleTrackingEnabled

                                        Image(systemName: "checkmark")
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.white)
                                            .frame(width: 24, height: 24)
                                            .background(isActive ? Color.purple : Color.gray)
                                            .clipShape(Circle())

                                        Button(action: {
                                            showingCycleSettings = true
                                            HapticManager.shared.impact(style: .light)
                                        }) {
                                            Image(systemName: "chevron.right")
                                                .foregroundColor(.secondary)
                                                .font(.caption)
                                        }
                                    }
                                }
                            )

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
                                title: "Privacy Policy",
                                subtitle: "How we protect your data"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showingPrivacyPolicy = true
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
                                    showingTermsOfService = true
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
                                icon: "chart.line.uptrend.xyaxis.circle.fill",
                                title: "Energy Profile",
                                subtitle: "View your personal energy patterns",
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

                    // Developer Section (Debug builds only)
                    #if DEBUG
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Developer")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        VStack(spacing: 8) {

                            SettingsRow(
                                icon: "bug.fill",
                                title: "Debug Menu",
                                subtitle: "Notification testing & system debugging"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showingDebugMenu = true
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }

                            SettingsRow(
                                icon: "flame.fill",
                                title: "Reset Onboarding",
                                subtitle: "Test new permission flow"
                            ) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    // Reset onboarding flags
                                    UserDefaults.standard.removeObject(forKey: "hasCompletedOnboarding")
                                    UserDefaults.standard.removeObject(forKey: "hasCompletedPermissionFlowV2")
                                }) {
                                    Image(systemName: "chevron.right")
                                        .foregroundColor(.secondary)
                                        .font(.caption)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                    #endif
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
            .sheet(isPresented: $showingHealthKitInfo, onDismiss: {
                // Force refresh HealthKit state when user returns from HealthKit info sheet
                AppLogger.info("[PROFILE_SETTINGS] HealthKit info sheet dismissed - refreshing HealthKit state", category: .permissions)
                let manager = PermissionManagerV2.shared
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    AppLogger.info("[PROFILE_SETTINGS] Executing HealthKit state refresh after sheet dismissal", category: .permissions)
                    healthKitManager.loadHealthData()
                    manager.refreshHealthKitState()
                    manager.refreshAllPermissionStates()
                }
            }) {
                HealthKitInfoSheet(healthKitManager: healthKitManager, mode: healthKitInfoMode)
            }
            .sheet(isPresented: $showingNotificationSettings) {
                NotificationSettingsSheet(notificationManager: notificationManager)
            }
            .sheet(isPresented: $showingIntermittentFastingSettings) {
                IntermittentFastingSettingsView()
            }
            .sheet(isPresented: $showingCycleSettings) {
                CycleTrackingSettingsView()
            }
            .sheet(isPresented: $showingDebugMenu) {
                DebugMenuView()
            }
            .sheet(isPresented: $showingPrivacyPolicy) {
                PrivacyPolicyView()
            }
            .sheet(isPresented: $showingTermsOfService) {
                TermsOfServiceView()
            }
            .sheet(isPresented: $showingEnergyDebug) {
                NavigationView {
                    EnergyDebugView(
                        focusBlockManager: focusBlockManager,
                        energyScoringEngine: energyScoringEngine,
                        energyProfileManager: energyProfileManager
                    )
                    .navigationBarItems(trailing: Button("Done") {
                        showingEnergyDebug = false
                    })
                }
            }
        .onAppear {
            AppLogger.info("⚙️ Settings modal appeared - refreshing permission states", category: .permissions)
            permissionManager.refreshAllPermissionStates()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            AppLogger.info("⚙️ Settings modal detected app became active - refreshing permission states", category: .permissions)
            // Additional refresh when app becomes active while Settings modal is shown
            // This catches cases where user goes to iOS Settings from the Settings button
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                permissionManager.refreshAllPermissionStates()
            }
        }
        }
    }

    // MARK: - Helper Functions

    private func getHealthKitSetupStatus() -> String {
        let displayStatus = healthKitManager.getHealthKitDisplayStatusSync()
        let sleepSchedule = healthKitManager.getCurrentSleepSchedule()

        let wakeTimeStr = DateFormatter.localizedString(from: sleepSchedule.wakeTime, dateStyle: .none, timeStyle: .short)
        let sleepTimeStr = DateFormatter.localizedString(from: sleepSchedule.sleepTime, dateStyle: .none, timeStyle: .short)

        switch displayStatus {
        case .automatic:
            return "Automatic • Wake: \(wakeTimeStr) • Sleep: \(sleepTimeStr)"
        case .manual:
            return "Manual • Wake: \(wakeTimeStr) • Sleep: \(sleepTimeStr)"
        }
    }

    private func getLocationStatusDescription() -> String {
        switch permissionManager.locationState {
        case .granted:
            return "Active - For sunrise/sunset calculations"
        case .denied:
            return "Permission denied - Enable in Settings"
        case .notRequested:
            return "Tap to enable location services"
        case .restricted:
            return "Restricted - Check Settings"
        }
    }

    private func getDarkModeStatusDescription() -> String {
        if isDarkMode {
            return "Dark mode enabled"
        } else {
            return "Follow system setting"
        }
    }

    private func getExerciseActivityStatus() -> String {
        let activityStatus = healthKitManager.getActivityDisplayStatusSync()
        
        switch activityStatus {
        case .automatic:
            return "Automatic (HealthKit)"
        case .manual:
            return "Manual • No exercise data found"
        }
    }

    private func getIntermittentFastingStatus() -> String {
        let manager = IntermittentFastingManager.shared
        if manager.isActive, let fastingProtocol = manager.activeProtocol {
            return "\(fastingProtocol.rawValue) • Active"
        } else {
            return "Not configured"
        }
    }

    private func getCycleTrackingStatus() -> String {
        let prefs = UserPreferencesManager.shared
        guard prefs.cycleTrackingEnabled else { return "Off" }
        if let day = prefs.currentCycleDay() {
            let phase: String
            switch day {
            case 1...5:   phase = "Menstrual"
            case 6...13:  phase = "Follicular"
            case 14...19: phase = "Ovulatory"
            default:      phase = "Luteal"
            }
            return "Day \(day) • \(phase)"
        }
        return "On • Set start date"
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

// MARK: - Cycle Tracking Settings Sheet
struct CycleTrackingSettingsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var prefs = UserPreferencesManager.shared
    @State private var showingDatePicker = false

    private var cycleDay: Int? { prefs.currentCycleDay() }

    private var phaseLabel: String {
        guard let day = cycleDay else { return "" }
        switch day {
        case 1...5:   return "Menstrual"
        case 6...13:  return "Follicular"
        case 14...19: return "Ovulatory"
        default:      return "Luteal"
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    Toggle("Track menstrual cycle", isOn: $prefs.cycleTrackingEnabled)
                        .tint(.purple)
                } footer: {
                    Text("Applies a ~10% energy adjustment during the Luteal phase (days 20–28). Data stays on device.")
                }

                if prefs.cycleTrackingEnabled {
                    Section("Last period") {
                        DatePicker(
                            "Started",
                            selection: Binding(
                                get: { prefs.lastPeriodStartDate ?? Date() },
                                set: { prefs.lastPeriodStartDate = $0 }
                            ),
                            in: ...Date(),
                            displayedComponents: .date
                        )

                        Button("Started today") {
                            prefs.lastPeriodStartDate = Calendar.current.startOfDay(for: Date())
                            HapticManager.shared.impact(style: .light)
                        }
                    }

                    if let day = cycleDay {
                        Section("Current status") {
                            LabeledContent("Cycle day", value: "\(day)")
                            LabeledContent("Phase", value: phaseLabel)
                            if (20...28).contains(day) {
                                Label("Luteal energy adjustment active (×0.9)", systemImage: "moon.stars.fill")
                                    .font(.caption)
                                    .foregroundColor(.purple)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Cycle Tracking")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
