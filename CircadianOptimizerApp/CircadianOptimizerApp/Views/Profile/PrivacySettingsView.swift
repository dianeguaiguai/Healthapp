import Foundation
import SwiftUI
import CoreLocation
import EventKit

struct PrivacySettingsView: View {
    @State private var locationEnabled = true
    @State private var calendarEnabled = true
    @State private var healthKitEnabled = true
    @State private var notificationsEnabled = true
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
                            isEnabled: $locationEnabled
                        )

                        PrivacyToggleCard(
                            icon: "calendar",
                            title: "Calendar Access",
                            description: "Suggest optimal timing for focus blocks",
                            isEnabled: $calendarEnabled
                        )

                        PrivacyToggleCard(
                            icon: "heart.fill",
                            title: "Apple Health",
                            description: "Track sleep patterns and heart rate variability",
                            isEnabled: $healthKitEnabled
                        )

                        PrivacyToggleCard(
                            icon: "bell.fill",
                            title: "Notifications",
                            description: "Activity reminders and tips",
                            isEnabled: $notificationsEnabled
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
            loadCurrentSettings()
        }
    }

    private func loadCurrentSettings() {
        // Load current permission states
        let locationManager = CLLocationManager()
        locationEnabled = locationManager.authorizationStatus == .authorizedWhenInUse ||
                         locationManager.authorizationStatus == .authorizedAlways

        calendarEnabled = EKEventStore.authorizationStatus(for: .event) == .fullAccess ||
                         EKEventStore.authorizationStatus(for: .event) == .writeOnly

        // Health and notifications would need proper permission checking
        healthKitEnabled = true // Placeholder
        notificationsEnabled = true // Placeholder
    }
}
