import SwiftUI
import UserNotifications
import CoreLocation
import EventKit
import HealthKit

struct PermissionsStepView: View {
    @ObservedObject var permissionManager = PermissionManager.shared
    @State private var showingPermissionAlert = false
    @State private var alertMessage = ""
    let onNext: () -> Void
    let onBack: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Header
                VStack(spacing: 16) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Enable Permissions")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                    
                    Text("To provide the best experience, we need access to a few key features. You can always change these later in Settings.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .padding(.top, 60)

                // Simulator Warning
                #if targetEnvironment(simulator)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("Running in Simulator")
                            .font(.headline)
                            .foregroundColor(.orange)
                    }
                    Text("Calendar and HealthKit permissions have known issues in iOS Simulator. For accurate permission testing, please use a real device.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.orange.opacity(0.1))
                .cornerRadius(12)
                .padding(.horizontal, 24)
                #endif

                // Permission Cards
                VStack(spacing: 16) {
                    // Notifications Permission
                    PermissionCard(
                        icon: "bell.fill",
                        title: "Smart Notifications",
                        description: "Get personalized reminders for energy dips, meal times, and focus blocks",
                        isEnabled: permissionManager.isNotificationAuthorized,
                        onTap: {
                            if permissionManager.notificationStatus == .notDetermined {
                                permissionManager.requestNotificationPermission()
                            } else if permissionManager.notificationStatus == .denied {
                                alertMessage = "Notifications are disabled. You can enable them in Settings > Notifications > CircadianOptimizerApp"
                                showingPermissionAlert = true
                            }
                        }
                    )

                    // HealthKit Permission
                    PermissionCard(
                        icon: "heart.fill",
                        title: "Apple Health",
                        description: "Automatically track your sleep patterns and energy levels",
                        isEnabled: permissionManager.isHealthKitAuthorized,
                        onTap: {
                            if permissionManager.healthKitStatus == .notDetermined {
                                permissionManager.requestHealthKitPermission()
                            } else if permissionManager.healthKitStatus == .sharingDenied {
                                alertMessage = "HealthKit access is disabled. You can enable it in Settings > Privacy & Security > Health > CircadianOptimizerApp"
                                showingPermissionAlert = true
                            }
                        }
                    )

                    // Calendar Permission
                    PermissionCard(
                        icon: "calendar",
                        title: "Calendar Sync",
                        description: "Sync your focus blocks with your calendar for better scheduling",
                        isEnabled: permissionManager.isCalendarAuthorized,
                        onTap: {
                            if permissionManager.calendarStatus == .notDetermined {
                                permissionManager.requestCalendarPermission()
                            } else if permissionManager.calendarStatus == .denied {
                                alertMessage = "Calendar access is disabled. You can enable it in Settings > Privacy & Security > Calendars > CircadianOptimizerApp"
                                showingPermissionAlert = true
                            }
                        }
                    )

                    // Location Permission
                    PermissionCard(
                        icon: "location.fill",
                        title: "Location Services",
                        description: "Calculate accurate sunrise/sunset times for your circadian rhythm",
                        isEnabled: permissionManager.isLocationAuthorized,
                        onTap: {
                            if permissionManager.locationStatus == .notDetermined {
                                permissionManager.requestLocationPermission()
                            } else if permissionManager.locationStatus == .denied {
                                alertMessage = "Location access is disabled. You can enable it in Settings > Privacy & Security > Location Services > CircadianOptimizerApp"
                                showingPermissionAlert = true
                            }
                        }
                    )
                }
                .padding(.horizontal, 20)
                
                // Continue Button
                VStack(spacing: 16) {
                    Button(action: onNext) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 24)
                    
                    Text("You can change these permissions anytime in Settings")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 40)
            }
        }
        .alert("Permission Required", isPresented: $showingPermissionAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(alertMessage)
        }
    }
}

struct PermissionCard: View {
    let icon: String
    let title: String
    let description: String
    let isEnabled: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Icon
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(isEnabled ? .green : .blue)
                    .frame(width: 40, height: 40)
                    .background(isEnabled ? Color.green.opacity(0.1) : Color.blue.opacity(0.1))
                    .cornerRadius(8)
                
                // Content
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(title)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        if isEnabled {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.title3)
                        } else {
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                                .font(.subheadline)
                        }
                    }
                    
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 20)
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

#Preview {
    PermissionsStepView(
        onNext: {},
        onBack: {}
    )
}
