import Foundation
import SwiftUI
import CoreLocation
import EventKit
import HealthKit
import UserNotifications

struct ProfileView: View {
    let focusBlockManager: FocusBlockManager
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var streakManager = StreakManager.shared
    @ObservedObject var notificationManager = NotificationManager.shared
    @ObservedObject var permissionManager = PermissionManager.shared
    @State private var showingEditProfile = false
    @State private var showingSettings = false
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

                    Text("Your personal dashboard and progress")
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

                            HStack(spacing: 12) {
                                Button("Edit") {
                                    HapticManager.shared.impact(style: .light)
                                    showingEditProfile = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    showingSettings = true
                                }) {
                                    Image(systemName: "gear")
                                        .font(.title3)
                                        .foregroundColor(.primary)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)

                // Goal Management Section
                GoalManagementCard()
                    .padding(.horizontal, 24)

                // Learning Journey Section
                SimplifiedLearningJourneyCard()
                    .padding(.horizontal, 24)

            }
            .padding(.bottom, 100)
        }
        .sheet(isPresented: $showingEditProfile) {
            EditProfileView()
        }
        .sheet(isPresented: $showingSettings) {
            SettingsModal(
                healthKitManager: healthKitManager,
                focusBlockManager: focusBlockManager
            )
        }
    }

    // MARK: - Helper Functions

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
}
