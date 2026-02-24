import Foundation
import SwiftUI
import CoreLocation
import EventKit
import HealthKit
import UserNotifications

struct ProfileView: View {
    let focusBlockManager: FocusBlockManager
    let energyScoringEngine: EnergyScoringEngine
    let energyProfileManager: EnergyDataManager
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
            VStack(spacing: 28) {
                // Header
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("Profile")
                        .font(.h1)

                    Text("Your personal dashboard and progress")
                        .font(.bodySecondary)
                        .foregroundColor(.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .screenPadding()
                .padding(.top, 20)

                // User Info
                CardView {
                    VStack(spacing: Spacing.md) {
                        HStack {
                            ZStack {
                                Circle()
                                    .fill(Color.primaryRed.opacity(0.2))
                                    .frame(width: 60, height: 60)

                                Text(getUserInitials())
                                    .font(.h3)
                                    .foregroundColor(.primaryRed)
                            }

                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                Text(getUserName())
                                    .font(.h4)

                                if let age = UserPreferencesManager.shared.userAge {
                                    Text("Age \(age) • Member since September 2025")
                                        .font(.caption)
                                        .foregroundColor(.textSecondary)
                                } else {
                                Text("Member since September 2025")
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                                }
                            }

                            Spacer()

                            HStack(spacing: Spacing.md) {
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
                .screenPadding()

                // Unified Progress Card (goals section removed)
                UnifiedProgressCard()
                    .screenPadding()

                // Learning Journey Card
                SimplifiedLearningJourneyCard()
                    .screenPadding()

            }
            .padding(.bottom, 100)
        }
        .sheet(isPresented: $showingEditProfile) {
            EditProfileView()
        }
        .sheet(isPresented: $showingSettings) {
            SettingsModal(
                healthKitManager: healthKitManager,
                focusBlockManager: focusBlockManager,
                energyScoringEngine: energyScoringEngine,
                energyProfileManager: energyProfileManager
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

