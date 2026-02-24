import Foundation
import SwiftUI

struct PrivacySettingsView: View {
    @ObservedObject private var permissionManager = PermissionManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Privacy Settings")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Text("Control what data Circadian Optimizer can access")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    // Privacy Controls
                    VStack(spacing: 16) {
                        PrivacyToggleCard(
                            icon: "location.fill",
                            title: "Location Services",
                            description: "Calculate sunrise/sunset times for your location",
                            isEnabled: $permissionManager.locationToggleState
                        )

                        PrivacyToggleCard(
                            icon: "calendar",
                            title: "Calendar Access",
                            description: "Suggest optimal timing for focus blocks",
                            isEnabled: $permissionManager.calendarToggleState
                        )

                        PrivacyToggleCard(
                            icon: "heart.fill",
                            title: "Apple Health",
                            description: "Track sleep patterns and heart rate variability",
                            isEnabled: $permissionManager.healthKitToggleState
                        )

                        PrivacyToggleCard(
                            icon: "figure.walk",
                            title: "Exercise Activity",
                            description: "Sync workouts and exercise data from Apple Health",
                            isEnabled: $permissionManager.activityToggleState
                        )

                        PrivacyToggleCard(
                            icon: "bell.fill",
                            title: "Notifications",
                            description: "Activity reminders and tips",
                            isEnabled: $permissionManager.notificationToggleState
                        )
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.bottom, 100)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            // Force refresh permission statuses when view appears
            permissionManager.refreshPermissionStatuses()

        }
    }
}
