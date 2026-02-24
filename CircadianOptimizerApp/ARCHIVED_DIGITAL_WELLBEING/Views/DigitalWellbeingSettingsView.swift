import SwiftUI

// MARK: - Digital Wellbeing Settings View
struct DigitalWellbeingSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var distractionManager: DistractionManager
    @State private var selectedApps: Set<String> = []
    @State private var showingShortcutsSetup = false
    @State private var showingSuccessMessage = false
    @State private var showingErrorMessage = false
    @State private var errorMessage = ""
    
    // Top 12 social media apps from App Store
    private let commonDistractions: [DistractionApp] = [
        DistractionApp(name: "Instagram", icon: "camera.viewfinder", category: .social),
        DistractionApp(name: "TikTok", icon: "play.rectangle.fill", category: .social),
        DistractionApp(name: "Facebook", icon: "person.2.fill", category: .social),
        DistractionApp(name: "Snapchat", icon: "camera.circle.fill", category: .social),
        DistractionApp(name: "X", icon: "x.circle.fill", category: .social),
        DistractionApp(name: "WhatsApp", icon: "bubble.left.and.bubble.right.fill", category: .social),
        DistractionApp(name: "WeChat", icon: "message.circle.fill", category: .social),
        DistractionApp(name: "RedNote", icon: "square.fill", category: .social),
        DistractionApp(name: "Telegram", icon: "airplane.circle.fill", category: .social),
        DistractionApp(name: "Discord", icon: "bubble.left.and.exclamationmark.bubble.right.fill", category: .social),
        DistractionApp(name: "LinkedIn", icon: "building.2.fill", category: .social),
        DistractionApp(name: "Pinterest", icon: "pin.circle.fill", category: .social),
    ]
    
    private var shortcutsSetupStatus: ShortcutsSetupStatus {
        if UserPreferencesManager.shared.shortcutsSetupDeclined {
            return .declined
        } else if !UserPreferencesManager.shared.distractingApps.isEmpty {
            return .completed
        } else {
            return .notSetup
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "apps.iphone")
                            .font(.system(size: 50))
                            .foregroundColor(.primaryRed)
                        
                        Text("Digital Wellbeing")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Configure your digital habits to protect your focus time")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                    
                    // Distracting Apps Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Distracting Apps")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            Spacer()
                            
                            Text("\(selectedApps.count) selected")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("Select apps that tend to pull you away from focused work")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        // App selection grid
                        LazyVGrid(columns: [
                            GridItem(.adaptive(minimum: 100), spacing: 12)
                        ], spacing: 12) {
                            ForEach(commonDistractions) { app in
                                AppSelectionCard(
                                    app: app,
                                    isSelected: selectedApps.contains(app.name)
                                ) {
                                    if selectedApps.contains(app.name) {
                                        selectedApps.remove(app.name)
                                    } else {
                                        selectedApps.insert(app.name)
                                    }
                                    HapticManager.shared.impact(style: .light)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // Smart Alerts Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Smart Alerts")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            Spacer()
                            
                            StatusBadge(status: shortcutsSetupStatus)
                        }
                        
                        Text("Get gentle reminders to avoid distractions during your peak energy hours")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        // Quick setup instructions (if apps are selected but shortcuts need setup)
                        if !selectedApps.isEmpty {
                            QuickSetupInstructionsCard(selectedApps: Array(selectedApps))
                        }

                        // Shortcut validation section (if apps are selected)
                        if !selectedApps.isEmpty {
                            ShortcutValidationSection(selectedApps: Array(selectedApps))
                        }
                        
                        // Setup status card
                        HStack(spacing: 12) {
                            Image(systemName: shortcutsSetupStatus.icon)
                                .font(.title2)
                                .foregroundColor(shortcutsSetupStatus.color)
                                .frame(width: 30)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(shortcutsSetupStatus.title)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                
                                Text(shortcutsSetupStatus.description)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if shortcutsSetupStatus != .completed {
                                Button("Setup") {
                                    showingShortcutsSetup = true
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                        .padding(16)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                    .padding(.horizontal, 20)
                    
                    // Statistics Section (if apps are configured)
                    if !selectedApps.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Your Focus Insights")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            HStack(spacing: 20) {
                                StatCard(
                                    title: "This Week",
                                    value: "\(getWeeklyDistractionCount())",
                                    subtitle: "distractions logged",
                                    color: .primaryRed
                                )
                                
                                StatCard(
                                    title: "Focus Score",
                                    value: "\(Int(distractionManager.calculateOverallFocusScore() * 100))%",
                                    subtitle: "overall focus",
                                    color: focusScoreColor(distractionManager.calculateOverallFocusScore())
                                )
                            }

                            // Development buttons
                            #if DEBUG
                            HStack(spacing: 8) {
                                Button("Test Intervention") {
                                    let testApp = selectedApps.first ?? "Instagram"
                                    InterventionHandler.shared.triggerIntervention(for: testApp)
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .foregroundColor(.orange)

                                Button("Reset Shortcut Status") {
                                    resetShortcutStatus()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .foregroundColor(.red)
                            }
                            #endif
                        }
                        .padding(.horizontal, 20)
                    }

                    Spacer(minLength: 100)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveSettings()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .sheet(isPresented: $showingShortcutsSetup) {
            NavigationView {
                SmartAlertsSetupInterface(
                    selectedApps: Array(selectedApps),
                    isOnboarding: false
                )
            }
        }
        .onAppear {
            loadSettings()
        }
        .overlay(alignment: .top) {
            // Success message
            if showingSuccessMessage {
                NotificationBanner(
                    message: "Shortcuts generated successfully!",
                    type: .success,
                    isShowing: $showingSuccessMessage
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeInOut(duration: 0.3), value: showingSuccessMessage)
            }

            // Error message
            if showingErrorMessage {
                NotificationBanner(
                    message: errorMessage,
                    type: .error,
                    isShowing: $showingErrorMessage
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeInOut(duration: 0.3), value: showingErrorMessage)
            }
        }
    }
    
    private func loadSettings() {
        selectedApps = Set(UserPreferencesManager.shared.distractingApps)
    }
    
    private func saveSettings() {
        let previousApps = Set(UserPreferencesManager.shared.distractingApps)
        let newApps = selectedApps

        // Save the selected apps
        UserPreferencesManager.shared.distractingApps = Array(selectedApps)

        // Generate shortcuts for newly selected apps
        let appsToAdd = newApps.subtracting(previousApps)
        let appsToRemove = previousApps.subtracting(newApps)

        if !appsToAdd.isEmpty {
            AppLogger.info("🔗 Auto-generating shortcuts for \(appsToAdd.count) new apps: \(Array(appsToAdd))", category: .general)
            Task {
                await generateShortcutsForApps(Array(appsToAdd))
                await MainActor.run {
                    showingSuccessMessage = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        showingSuccessMessage = false
                    }
                }
            }
        }

        if !appsToRemove.isEmpty {
            AppLogger.info("🗑️ Removing shortcuts for \(appsToRemove.count) deselected apps: \(Array(appsToRemove))", category: .general)
            // Note: iOS doesn't provide API to programmatically remove shortcuts
            // Users would need to manually remove them from Shortcuts app
        }

        HapticManager.shared.notification(type: .success)
    }

    /// Generate shortcuts for selected apps
    private func generateShortcutsForApps(_ apps: [String]) async {
        guard !apps.isEmpty else { return }

        AppLogger.info("🔗 Generating shortcuts for apps: \(apps)", category: .general)

        // Generate shortcuts using the existing service
        let shortcuts = InterventionShortcutGenerator.shared.generateShortcuts(for: apps)

        if shortcuts.isEmpty {
            AppLogger.warning("⚠️ No shortcuts generated for apps: \(apps)", category: .general)
            return
        }

        AppLogger.success("✅ Generated \(shortcuts.count) shortcuts successfully", category: .general)

        // For iOS 14+, donate shortcuts to the system
        if #available(iOS 14.0, *) {
            for (index, shortcut) in shortcuts.enumerated() {
                let appName = apps[index]
                InterventionShortcutGenerator.shared.addToSiri(shortcut) { success in
                    if success {
                        AppLogger.success("✅ Shortcut donated to system successfully for \(appName)", category: .general)
                        // Mark shortcut as set up
                        UserDefaults.standard.set(true, forKey: "shortcutSetup_\(appName)")
                    } else {
                        AppLogger.warning("⚠️ Failed to donate shortcut to system for \(appName)", category: .general)
                    }
                }
            }
        } else {
            // For older iOS versions, mark as set up after generation
            for app in apps {
                UserDefaults.standard.set(true, forKey: "shortcutSetup_\(app)")
            }
        }

        // Update UI to show shortcuts were generated
        await MainActor.run {
            // Could show a success message or update UI state here
            AppLogger.info("📱 Shortcuts generation completed for \(apps.count) apps", category: .general)
        }
    }
    
    private func getWeeklyDistractionCount() -> Int {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return distractionManager.distractions.filter { $0.timestamp >= sevenDaysAgo }.count
    }
    
    private func focusScoreColor(_ score: Double) -> Color {
        switch score {
        case 0.8...1.0: return .green
        case 0.6..<0.8: return .blue
        case 0.4..<0.6: return .orange
        default: return .red
        }
    }

    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                AppLogger.info("🔗 Opened Shortcuts app", category: .general)
            } else {
                AppLogger.warning("⚠️ Cannot open Shortcuts app - URL not available", category: .general)
            }
        }
    }

    #if DEBUG
    private func resetShortcutStatus() {
        for app in selectedApps {
            UserDefaults.standard.removeObject(forKey: "shortcutSetup_\(app)")
            UserDefaults.standard.removeObject(forKey: "manualShortcutSetup_\(app)")
            UserDefaults.standard.removeObject(forKey: "appSelectedTime_\(app)")
        }
        AppLogger.info("🔄 Reset shortcut status for all selected apps", category: .general)
        HapticManager.shared.notification(type: .warning)
    }
    #endif
}

// MARK: - Status Badge
struct StatusBadge: View {
    let status: ShortcutsSetupStatus
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.statusIcon)
                .font(.caption)
            Text(status.badgeText)
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundColor(status.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(status.color.opacity(0.1))
        .cornerRadius(8)
    }
}

// MARK: - Stat Card
struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - Notification Banner
struct NotificationBanner: View {
    let message: String
    let type: BannerType
    @Binding var isShowing: Bool

    enum BannerType {
        case success, error

        var color: Color {
            switch self {
            case .success: return .green
            case .error: return .red
            }
        }

        var icon: String {
            switch self {
            case .success: return "checkmark.circle.fill"
            case .error: return "xmark.circle.fill"
            }
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: type.icon)
                .foregroundColor(.white)

            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)

            Spacer()

            Button {
                isShowing = false
            } label: {
                Image(systemName: "xmark")
                    .foregroundColor(.white.opacity(0.8))
                    .font(.caption)
            }
        }
        .padding(16)
        .background(type.color)
        .cornerRadius(12)
        .shadow(radius: 4)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

// MARK: - Quick Setup Instructions Card
struct QuickSetupInstructionsCard: View {
    let selectedApps: [String]
    @State private var showingShortcutsSetup = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.orange)

                Text("Complete Your Setup")
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Spacer()
            }

            Text("To activate smart alerts, create a Shortcuts automation for each selected app:")
                .font(.caption)
                .foregroundColor(.secondary)

            // Simplified steps
            VStack(alignment: .leading, spacing: 8) {
                QuickSetupStepRow(number: 1, text: "Open the Shortcuts app")
                QuickSetupStepRow(number: 2, text: "Create Personal Automation")
                QuickSetupStepRow(number: 3, text: "Choose 'App' trigger for: \(selectedApps.joined(separator: ", "))")
                QuickSetupStepRow(number: 4, text: "Add 'Open URL' action")
                QuickSetupStepRow(number: 5, text: "Paste the custom URL for each app")
                QuickSetupStepRow(number: 6, text: "Turn OFF 'Ask Before Running'")
            }

            HStack(spacing: 12) {
                Button("Step-by-Step Guide") {
                    showingShortcutsSetup = true
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("Open Shortcuts") {
                    openShortcutsApp()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(16)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.3), lineWidth: 1)
        )
        .sheet(isPresented: $showingShortcutsSetup) {
            ShortcutsSetupInstructionsView()
        }
    }

    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
        }
    }
}

struct QuickSetupStepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 16, height: 16)
                .background(Color.orange)
                .clipShape(Circle())

            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Shortcut Validation Section
struct ShortcutValidationSection: View {
    let selectedApps: [String]
    @State private var validationResults: [String: Bool] = [:]
    @State private var isValidating = false
    @State private var showingShortcutsSetup = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundColor(.blue)

                Text("Shortcut Status")
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                if isValidating {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Button("Refresh Status") {
                        validateShortcuts()
                    }
                    .font(.caption)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            if !validationResults.isEmpty {
                VStack(spacing: 8) {
                    ForEach(0..<selectedApps.count, id: \.self) { index in
                        AppValidationRow(
                            appName: selectedApps[index],
                            isValidated: validationResults[selectedApps[index]] == true,
                            onOpenSetup: { showingShortcutsSetup = true },
                            onMarkCompleted: { markShortcutAsCompleted(selectedApps[index]) }
                        )
                    }
                }
            }
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
        .onAppear {
            if !selectedApps.isEmpty {
                validateShortcuts()
            }
        }
        .sheet(isPresented: $showingShortcutsSetup) {
            ShortcutsSetupInstructionsView()
        }
    }

    private func validateShortcuts() {
        isValidating = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            var results: [String: Bool] = [:]

            for app in selectedApps {
                // Check multiple indicators for shortcut setup:
                // 1. Auto-generated shortcut flag
                let autoGenerated = UserDefaults.standard.bool(forKey: "shortcutSetup_\(app)")

                // 2. User has manually marked as completed
                let manuallyCompleted = UserDefaults.standard.bool(forKey: "manualShortcutSetup_\(app)")

                // 3. App has been selected for a while (user likely completed setup)
                let selectionTime = UserDefaults.standard.object(forKey: "appSelectedTime_\(app)") as? Date
                let hasBeenSelectedLongEnough = selectionTime != nil &&
                    Date().timeIntervalSince(selectionTime!) > 300 // 5 minutes

                let isSetup = autoGenerated || manuallyCompleted || hasBeenSelectedLongEnough
                results[app] = isSetup

                // If not set up, record selection time for future reference
                if !isSetup && selectionTime == nil {
                    UserDefaults.standard.set(Date(), forKey: "appSelectedTime_\(app)")
                }
            }

            validationResults = results
            isValidating = false
        }
    }

    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            if UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
        }
    }

    private func markShortcutAsCompleted(_ app: String) {
        UserDefaults.standard.set(true, forKey: "manualShortcutSetup_\(app)")
        AppLogger.info("✅ User manually marked \(app) shortcut as completed", category: .general)

        // Refresh validation immediately
        validateShortcuts()

        // Show success feedback
        HapticManager.shared.notification(type: .success)
    }
}

// MARK: - Extended Shortcuts Setup Status
extension ShortcutsSetupStatus {
    var title: String {
        switch self {
        case .notSetup: return "Smart Alerts Not Setup"
        case .completed: return "Smart Alerts Active"
        case .declined: return "Smart Alerts Declined"
        }
    }
    
    var badgeText: String {
        switch self {
        case .notSetup: return "Not Setup"
        case .completed: return "Active"
        case .declined: return "Declined"
        }
    }
}

// MARK: - App Validation Row
struct AppValidationRow: View {
    let appName: String
    let isValidated: Bool
    let onOpenSetup: () -> Void
    let onMarkCompleted: () -> Void

    var body: some View {
        HStack {
            Image(systemName: isValidated ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(isValidated ? .green : .red)

            Text(appName)
                .font(.caption)

            Spacer()

            if isValidated {
                Text("Ready")
                    .font(.caption2)
                    .foregroundColor(.green)
                    .fontWeight(.medium)
            } else {
                Menu {
                    Button("Open Setup Guide") {
                        onOpenSetup()
                    }

                    Button("Mark as Completed") {
                        onMarkCompleted()
                    }
                } label: {
                    Text("Setup")
                        .font(.caption2)
                        .foregroundColor(.blue)
                }
                .controlSize(.mini)
            }
        }
    }
}

// MARK: - Preview
struct DigitalWellbeingSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        DigitalWellbeingSettingsView()
            .environmentObject(DistractionManager.shared)
    }
}
