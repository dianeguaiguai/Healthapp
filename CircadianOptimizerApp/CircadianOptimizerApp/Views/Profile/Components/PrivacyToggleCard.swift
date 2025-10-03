import Foundation
import SwiftUI

struct PrivacyToggleCard: View {
    let icon: String
    let title: String
    let description: String
    @Binding var isEnabled: Bool

    var body: some View {
        CardView {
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

                Toggle("", isOn: $isEnabled)
                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                    .onChange(of: isEnabled) { _, newValue in
                        HapticManager.shared.impact(style: .light)
                        // Handle permission changes here
                        handlePermissionChange(newValue)
                    }
            }
            .padding(.vertical, 4)
        }
    }

    private func handlePermissionChange(_ enabled: Bool) {
        // Handle permission changes based on the type
        switch title {
        case "Location Services":
            if enabled {
                // Request location permission
            } else {
                // Location permission denied
            }
        case "Calendar Access":
            if enabled {
                // Request calendar permission
            } else {
                // Calendar permission denied
            }
        case "Apple Health":
            if enabled {
                // Request HealthKit permission
            } else {
                // HealthKit permission denied
            }
        case "Notifications":
            if enabled {
                // Request notification permission
            } else {
                // Notification permission denied
            }
        default:
            break
        }
    }
}
