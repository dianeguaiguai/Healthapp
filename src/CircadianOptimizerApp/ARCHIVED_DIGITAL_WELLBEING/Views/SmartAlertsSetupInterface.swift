import SwiftUI

// MARK: - Smart Alerts Setup Interface
// Unified component used in both onboarding and settings
struct SmartAlertsSetupInterface: View {
    let selectedApps: [String]
    let isOnboarding: Bool
    @State private var appSetupStatus: [String: Bool] = [:]
    @State private var isRefreshing = false
    @Environment(\.dismiss) private var dismiss

    var allAppsSetup: Bool {
        selectedApps.allSatisfy { appSetupStatus[$0] == true }
    }

    var setupProgress: Double {
        guard !selectedApps.isEmpty else { return 0 }
        let completedCount = selectedApps.filter { appSetupStatus[$0] == true }.count
        return Double(completedCount) / Double(selectedApps.count)
    }

    var body: some View {
        VStack(spacing: 0) {
            if isOnboarding {
                // Onboarding header
                VStack(alignment: .leading, spacing: 16) {
                    Text("Smart Alerts")
                        .font(.title)
                        .fontWeight(.bold)

                    HStack {
                        Image(systemName: allAppsSetup ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(allAppsSetup ? .green : .orange)

                        Text(allAppsSetup ? "Active" : "Setup Required")
                            .font(.subheadline)
                            .foregroundColor(allAppsSetup ? .green : .orange)

                        Spacer()
                    }

                    Text("Get gentle reminders to avoid distractions during your peak energy hours")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 24)
            }

            ScrollView {
                VStack(spacing: 24) {
                    // Setup Instructions Card
                    SmartAlertsInstructionCard(
                        selectedApps: selectedApps,
                        isOnboarding: isOnboarding
                    )

                    // Shortcut Status Section
                    SmartAlertsStatusSection(
                        selectedApps: selectedApps,
                        appSetupStatus: $appSetupStatus,
                        isRefreshing: $isRefreshing,
                        onRefreshStatus: refreshSetupStatus
                    )

                    // Progress indicator for onboarding
                    if isOnboarding {
                        VStack(spacing: 16) {
                            // Progress bar
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Setup Progress")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Spacer()

                                    Text("\(Int(setupProgress * 100))% Complete")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(allAppsSetup ? .green : .orange)
                                }

                                ProgressView(value: setupProgress)
                                    .progressViewStyle(LinearProgressViewStyle(tint: allAppsSetup ? .green : .orange))
                            }
                            .padding(16)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)

                            if !allAppsSetup {
                                // Continue anyway option
                                VStack(spacing: 12) {
                                    Text("You can continue and complete setup later in Profile settings")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)

                                    Button("Continue Anyway") {
                                        dismiss()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            } else {
                                // Completion celebration
                                VStack(spacing: 12) {
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green)

                                        Text("Setup Complete!")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.green)
                                    }

                                    Text("Your smart alerts are now active and will help protect your focus time")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)

                                    Button("Continue") {
                                        dismiss()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                }
                                .padding(16)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(12)
                            }
                        }
                        .padding(.top, 16)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, isOnboarding ? 100 : 24)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isOnboarding {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            refreshSetupStatus()
        }
    }

    private func refreshSetupStatus() {
        isRefreshing = true

        // Check setup status for each app
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            var newStatus: [String: Bool] = [:]

            for app in selectedApps {
                // Check if shortcut has been triggered (intervention logged)
                let hasTriggeredIntervention = checkInterventionHistory(for: app)

                // Check manual completion flags
                let manuallyCompleted = UserDefaults.standard.bool(forKey: "manualShortcutSetup_\(app)")

                // Check if shortcuts have been validated through actual use
                let validatedThroughUse = UserDefaults.standard.bool(forKey: "shortcutValidated_\(app)")

                newStatus[app] = hasTriggeredIntervention || manuallyCompleted || validatedThroughUse
            }

            appSetupStatus = newStatus
            isRefreshing = false
        }
    }

    private func checkInterventionHistory(for app: String) -> Bool {
        // Check if we have any intervention logs for this app
        // This indicates the shortcut is working
        let interventionLogs = DistractionManager.shared.distractions.filter {
            $0.appName == app && $0.source == .wellbeing
        }
        return !interventionLogs.isEmpty
    }
}

// MARK: - Smart Alerts Instruction Card
struct SmartAlertsInstructionCard: View {
    let selectedApps: [String]
    let isOnboarding: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header with icon
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.orange)
                    .font(.title2)

                Text("Complete Your Setup")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()
            }

            Text("To activate smart alerts, create a Shortcuts automation for each selected app:")
                .font(.subheadline)
                .foregroundColor(.secondary)

            // Icon-driven step-by-step instructions (matching HealthKit style)
            VStack(spacing: 12) {
                SmartAlertsSetupStepRow(
                    stepNumber: 1,
                    icon: "square.grid.3x3.fill",
                    iconColor: .gray,
                    title: "Open the Shortcuts app"
                )

                SmartAlertsSetupStepRow(
                    stepNumber: 2,
                    icon: "gearshape.2.fill",
                    iconColor: .blue,
                    title: "Tap 'Automate' tab, then '+ Create Personal Automation'"
                )

                SmartAlertsSetupStepRow(
                    stepNumber: 3,
                    icon: "app.fill",
                    iconColor: .purple,
                    title: "Select 'App' → Choose your apps → Select 'Run Immediately'"
                )

                SmartAlertsSetupStepRow(
                    stepNumber: 4,
                    icon: "bolt.fill",
                    iconColor: .orange,
                    title: "Tap 'Add Action' → Search 'Open URL' or 'URL'"
                )

                SmartAlertsSetupStepRow(
                    stepNumber: 5,
                    icon: "link.circle.fill",
                    iconColor: .green,
                    title: "Paste the custom URL for each app"
                )
            }

            // Action button
            Button("Open Shortcuts") {
                openShortcutsApp()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(20)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.2), lineWidth: 1)
        )
    }

    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Smart Alerts Status Section
struct SmartAlertsStatusSection: View {
    let selectedApps: [String]
    @Binding var appSetupStatus: [String: Bool]
    @Binding var isRefreshing: Bool
    let onRefreshStatus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Section header
            HStack {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundColor(.blue)

                Text("Shortcut Status")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                Button("Refresh Status") {
                    onRefreshStatus()
                    HapticManager.shared.impact(style: .light)
                }
                .font(.caption)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isRefreshing)
            }

            // App status list
            VStack(spacing: 0) {
                ForEach(Array(selectedApps.enumerated()), id: \.element) { index, app in
                    AppSetupStatusRow(
                        appName: app,
                        isSetup: appSetupStatus[app] ?? false,
                        isRefreshing: isRefreshing,
                        onCopyURL: { copyURLForApp(app) },
                        onMarkComplete: { markAppAsComplete(app) }
                    )

                    if index < selectedApps.count - 1 {
                        Divider()
                            .padding(.vertical, 8)
                    }
                }
            }
            .padding(16)
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
    }

    private func copyURLForApp(_ app: String) {
        let url = "circadian://intervention?app=\(app)"
        UIPasteboard.general.string = url
        HapticManager.shared.notification(type: .success)
    }

    private func markAppAsComplete(_ app: String) {
        UserDefaults.standard.set(true, forKey: "manualShortcutSetup_\(app)")
        appSetupStatus[app] = true
        HapticManager.shared.notification(type: .success)
    }
}

// MARK: - App Setup Status Row
struct AppSetupStatusRow: View {
    let appName: String
    let isSetup: Bool
    let isRefreshing: Bool
    let onCopyURL: () -> Void
    let onMarkComplete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Status icon
            if isRefreshing {
                ProgressView()
                    .scaleEffect(0.8)
                    .frame(width: 20, height: 20)
            } else {
                Image(systemName: isSetup ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(isSetup ? .green : .red)
                    .font(.title3)
            }

            // App name
            Text(appName)
                .font(.subheadline)
                .fontWeight(.medium)

            Spacer()

            // Action button
            if isSetup {
                Text("Ready")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(8)
            } else {
                Menu {
                    Button("Copy URL") {
                        onCopyURL()
                    }

                    Button("Mark as Complete") {
                        onMarkComplete()
                    }
                } label: {
                    Text("Setup")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                }
            }
        }
    }
}

// MARK: - Setup Instruction Row
struct SetupInstructionRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 20, height: 20)
                .background(Color.orange)
                .clipShape(Circle())

            Text(text)
                .font(.subheadline)
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Smart Alerts Setup Step Row (matching HealthKit style)
struct SmartAlertsSetupStepRow: View {
    let stepNumber: Int
    let icon: String
    let iconColor: Color
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            // Step number
            Text("\(stepNumber)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Color.primaryRed)
                .clipShape(Circle())

            // Icon
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview
#Preview {
    NavigationView {
        SmartAlertsSetupInterface(
            selectedApps: ["Instagram", "TikTok", "Reddit"],
            isOnboarding: true
        )
    }
}