import Foundation
import SwiftUI

struct PrivacyToggleCard: View {
    let icon: String
    let title: String
    let description: String
    @Binding var isEnabled: Bool
    @ObservedObject var permissionManager = PermissionManager.shared
    
    @State private var showingCalendarUpgradeAlert = false

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(isEnabled ? .green : .primaryRed)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineLimit(3)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 8) {
                        // Show Configure button for Smart Notifications and Location Services
                        if title == "Notifications" || title == "Location Services" {
                            Button("Configure") {
                                HapticManager.shared.impact(style: .light)
                                permissionManager.openSettings()
                            }
                            .font(.caption)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.primaryRed)
                            .cornerRadius(12)
                        }

                        Toggle("", isOn: $isEnabled)
                            .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            .onChange(of: isEnabled) { _, newValue in
                                HapticManager.shared.impact(style: .light)
                                // Handle permission changes here
                                handlePermissionChange(newValue)
                            }
                    }
                }
                .padding(.vertical, 4)
                
                // Calendar permission status information
                if title == "Calendar Access" {
                    // Show write-only access warning
                    if permissionManager.calendarStatus == .writeOnly {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)

                                Text("Write-Only Access")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.orange)
                            }

                            Text("You have limited calendar access. Toggle ON for full access with all features.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)

                            Button(action: {
                                showingCalendarUpgradeAlert = true
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .font(.caption)
                                    Text("Upgrade to Full Access")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                }
                                .foregroundColor(.blue)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.top, 4)
                        .padding(.leading, 48) // Align with content above
                    }
                    // Show iOS permission but app disabled warning
                    else if permissionManager.calendarStatus == .fullAccess && !permissionManager.calendarEnabled {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.blue)

                                Text("Permission Granted - Feature Disabled")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.blue)
                            }

                            Text("iOS permission is granted but feature is disabled in app. Toggle ON to enable.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(.top, 4)
                        .padding(.leading, 48)
                    }
                }

                // HealthKit permission status information
                if title == "Apple Health" {
                    // Show iOS permission but app disabled warning
                    if permissionManager.healthKitStatus == .sharingAuthorized && !permissionManager.healthKitEnabled {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.blue)

                                Text("Permission Granted - Feature Disabled")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.blue)
                            }

                            Text("iOS permission is granted but feature is disabled in app. Toggle ON to enable.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(.top, 4)
                        .padding(.leading, 48)
                    }
                }
                
                // Exercise Activity permission status information
                if title == "Exercise Activity" {
                    let activityStatus = HealthKitManager.shared.getActivityDisplayStatusSync()
                    // Show status information
                    if activityStatus == .automatic {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.green)

                                Text("Automatic (HealthKit)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.green)
                            }

                            Text("Exercise data is being synced from Apple Health")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(.top, 4)
                        .padding(.leading, 48)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.blue)

                                Text("Manual Schedule")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.blue)
                            }

                            Text("No exercise data found. Enable Apple Health permission and start tracking workouts.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(.top, 4)
                        .padding(.leading, 48)
                    }
                }
            }
        }
        .alert("Upgrade Calendar Access", isPresented: $showingCalendarUpgradeAlert) {
            Button("Upgrade") {
                // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                AppLogger.info("[PROFILE_SETTINGS] Full calendar access upgrade requested via PermissionGate", category: .permissions)
                PermissionGate.shared.requestPermission(.calendar, from: .profileSettings)
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Full calendar access allows the app to read existing events for better duplicate detection and conflict checking. This is more secure than the current limited access.")
        }
        .onAppear {
            // Trigger permission status refresh when view appears
            permissionManager.refreshPermissionStatuses()
        }
    }

    private func handlePermissionChange(_ enabled: Bool) {
        let permissionManager = PermissionManager.shared
        // Store the intended state for later verification
        let intendedState = enabled

        // Handle permission changes based on the type
        switch title {
        case "Location Services":
            if enabled {
                if permissionManager.canRequestPermission(for: .location) {
                    // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                    AppLogger.info("[PROFILE_SETTINGS] Location permission requested via PermissionGate", category: .permissions)
                    PermissionGate.shared.requestPermission(.location, from: .profileSettings)
                    // Set up a delayed check to revert toggle if permission wasn't granted
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        if !permissionManager.isLocationAuthorized && intendedState {
                            self.isEnabled = false
                        }
                    }
                } else {
                    // Permission was denied, guide user to Settings
                    showSettingsAlert(for: .location)
                    // Revert toggle state
                    DispatchQueue.main.async {
                        self.isEnabled = false
                    }
                }
            } else {
                // User wants to disable location
                permissionManager.locationEnabled = false
                // Keep toggle state synced - it will update automatically via binding
            }

        case "Calendar Access":
            AppLogger.info("[UI_CALENDAR] Calendar toggle changed to: \(enabled)", category: .general)
            AppLogger.info("[UI_CALENDAR] Current calendar status: \(permissionManager.calendarStatus.rawValue)", category: .general)
            AppLogger.info("[UI_CALENDAR] Current calendar enabled: \(permissionManager.calendarEnabled)", category: .general)
            
            if enabled {
                if permissionManager.canRequestPermission(for: .calendar) {
                    AppLogger.info("[UI_CALENDAR] Can request permission - showing choice or requesting directly", category: .general)
                    // For iOS 17+, show choice between write-only and full access
                    if #available(iOS 17.0, *) {
                        AppLogger.info("[UI_CALENDAR] iOS 17+ - showing permission choice dialog", category: .general)
                        showCalendarPermissionChoice()
                    } else {
                        AppLogger.info("[UI_CALENDAR] iOS 16 and earlier - requesting full access directly", category: .general)
                        // iOS 16 and earlier - request full access directly
                        // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                        AppLogger.info("[PROFILE_SETTINGS] Calendar permission requested via PermissionGate", category: .permissions)
                        PermissionGate.shared.requestPermission(.calendar, from: .profileSettings)
                        // Set up a delayed check to revert toggle if permission wasn't granted
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            if !permissionManager.isCalendarAuthorized && intendedState {
                                AppLogger.info("[UI_CALENDAR] Permission not granted after 2 seconds - reverting toggle", category: .general)
                                self.isEnabled = false
                            }
                        }
                    }
                } else {
                    AppLogger.info("[UI_CALENDAR] Cannot request permission - showing settings alert", category: .general)
                    // Permission was denied, guide user to Settings
                    showSettingsAlert(for: .calendar)
                    // Revert toggle state
                    DispatchQueue.main.async {
                        self.isEnabled = false
                    }
                }
            } else {
                // User wants to disable calendar
                AppLogger.info("[UI_CALENDAR] Disabling calendar sync", category: .general)
                permissionManager.calendarEnabled = false
                // Toggle will show OFF for write-only access, or when disabled
            }

        case "Apple Health":
            if enabled {
                if permissionManager.canRequestPermission(for: .healthKit) {
                    // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                    AppLogger.info("[PROFILE_SETTINGS] HealthKit permission requested via PermissionGate", category: .permissions)
                    PermissionGate.shared.requestPermission(.healthKit, from: .profileSettings)
                    // Set up a delayed check to revert toggle if permission wasn't granted
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        if !permissionManager.isHealthKitAuthorized && intendedState {
                            self.isEnabled = false
                        }
                    }
                } else {
                    // Permission was denied, guide user to Settings
                    showSettingsAlert(for: .healthKit)
                    // Revert toggle state
                    DispatchQueue.main.async {
                        self.isEnabled = false
                    }
                }
            } else {
                // User wants to disable HealthKit
                permissionManager.healthKitEnabled = false
                // Toggle state will update automatically via binding
            }

        case "Exercise Activity":
            // Exercise activity uses the same HealthKit permission as sleep
            // The toggle state is determined by actual activity data availability
            if enabled {
                if permissionManager.canRequestPermission(for: .healthKit) {
                    // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                    AppLogger.info("[PROFILE_SETTINGS] HealthKit permission requested for exercise activity via PermissionGate", category: .permissions)
                    PermissionGate.shared.requestPermission(.healthKit, from: .profileSettings)
                    // Refresh activity data after permission is granted
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                        // Reload workout data to check for activity
                        HealthKitManager.shared.loadHealthData()
                        // Update toggle state based on actual data availability
                        permissionManager.refreshPermissionStatuses()
                    }
                } else {
                    // Permission was denied, guide user to Settings
                    showSettingsAlert(for: .healthKit)
                    // Revert toggle state
                    DispatchQueue.main.async {
                        self.isEnabled = false
                    }
                }
            } else {
                // For exercise activity, we can't really "disable" it - it's based on data availability
                // The toggle will automatically reflect the actual data status
                AppLogger.info("[PROFILE_SETTINGS] Exercise activity toggle disabled - status based on data availability", category: .permissions)
            }

        case "Notifications":
            if enabled {
                if permissionManager.canRequestPermission(for: .notifications) {
                    // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                    AppLogger.info("[PROFILE_SETTINGS] Notification permission requested via PermissionGate", category: .permissions)
                    PermissionGate.shared.requestPermission(.notifications, from: .profileSettings)
                    // Set up a delayed check to revert toggle if permission wasn't granted
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        if !permissionManager.isNotificationAuthorized && intendedState {
                            self.isEnabled = false
                        }
                    }
                } else {
                    // Permission was denied, guide user to Settings
                    showSettingsAlert(for: .notifications)
                    // Revert toggle state
                    DispatchQueue.main.async {
                        self.isEnabled = false
                    }
                }
            } else {
                // User wants to disable notifications
                permissionManager.notificationsEnabled = false
                // Toggle state will update automatically via binding
            }

        default:
            break
        }
    }

    private func syncToggleWithPermissionState() {
        // Note: Sync is now handled automatically through the toggle state bindings
        // The bindings directly reflect iOS permission status, so manual sync is not needed
        AppLogger.debug("[UI_SYNC] Toggle state is now synchronized through bindings for \(title)", category: .general)
    }
    
    private func showSettingsAlert(for permissionType: PermissionManager.PermissionType) {
        let permissionManager = PermissionManager.shared
        let instructions = permissionManager.getPermissionInstructions(for: permissionType)

        // Use iOS alert to guide user to Settings
        DispatchQueue.main.async {
            let alert = UIAlertController(
                title: "\(permissionType.displayName) Permission Required",
                message: instructions,
                preferredStyle: .alert
            )

            alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
                permissionManager.openSettings()
            })

            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                // Reset toggle to off since permission wasn't granted
                self.isEnabled = false
            })

            // Present alert from the root view controller
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootViewController = windowScene.windows.first?.rootViewController {
                rootViewController.present(alert, animated: true)
            }
        }
    }

    @available(iOS 17.0, *)
    private func showCalendarPermissionChoice() {
        let permissionManager = PermissionManager.shared
        AppLogger.info("[UI_CALENDAR] Showing calendar permission choice dialog", category: .general)

        DispatchQueue.main.async {
            let alert = UIAlertController(
                title: "Calendar Access Level",
                message: "Choose the level of calendar access for better focus block scheduling:",
                preferredStyle: .alert
            )

            alert.addAction(UIAlertAction(title: "Write Only", style: .default) { _ in
                AppLogger.info("[UI_CALENDAR] User selected Write Only access", category: .general)
                // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                AppLogger.info("[PROFILE_SETTINGS] Write-only calendar access requested via PermissionGate", category: .permissions)
                PermissionGate.shared.requestPermission(.calendar, from: .profileSettings)
            })

            alert.addAction(UIAlertAction(title: "Full Access", style: .default) { _ in
                AppLogger.info("[UI_CALENDAR] User selected Full Access", category: .general)
                // 🔐 [SECURITY] Route through PermissionGate from authorized profile settings entry point
                AppLogger.info("[PROFILE_SETTINGS] Full calendar access requested via PermissionGate", category: .permissions)
                PermissionGate.shared.requestPermission(.calendar, from: .profileSettings)
            })

            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                AppLogger.info("[UI_CALENDAR] User cancelled permission request", category: .general)
                // Reset toggle to off since permission wasn't granted
                self.isEnabled = false
            })

            // Present alert from the root view controller
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootViewController = windowScene.windows.first?.rootViewController {
                rootViewController.present(alert, animated: true)
                AppLogger.info("[UI_CALENDAR] Calendar permission choice dialog presented", category: .general)
            } else {
                AppLogger.error("[UI_CALENDAR] Failed to present calendar permission choice dialog - no root view controller", category: .general)
            }
        }
    }
}
