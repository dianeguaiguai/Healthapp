import Foundation
import SwiftUI
import CoreLocation
import EventKit
import HealthKit

struct ProfileView: View {
    let focusBlockManager: FocusBlockManager
    let energyScoringEngine: EnergyScoringEngine
    let energyProfileManager: EnergyDataManager
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var permissionManager = PermissionManager.shared
    @State private var showingAccountDetail = false
    @State private var showingSettings = false
    @State private var showingData = false
    @State private var showingPrivacyPolicy = false
    @State private var showingTermsOfService = false
    @State private var showingHealthVision = false
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Profile")
                        .font(.h1)
                    Text("Account and settings")
                        .font(.bodySecondary)
                        .foregroundColor(.textSecondary)
                }
                .padding(.top, 14)
                
                accountHeaderCard
                settingsDataCard
                appInfoSectionCard
                helpLegalSectionCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 120)
        }
        .sheet(isPresented: $showingAccountDetail) {
            AccountDetailView()
        }
        .sheet(isPresented: $showingSettings) {
            SettingsModal(
                healthKitManager: healthKitManager,
                focusBlockManager: focusBlockManager,
                energyScoringEngine: energyScoringEngine,
                energyProfileManager: energyProfileManager
            )
        }
        .sheet(isPresented: $showingData) {
            DataSettingsModal(
                focusBlockManager: focusBlockManager,
                energyScoringEngine: energyScoringEngine,
                energyProfileManager: energyProfileManager
            )
        }
        .sheet(isPresented: $showingPrivacyPolicy) {
            PrivacyPolicyView()
        }
        .sheet(isPresented: $showingTermsOfService) {
            TermsOfServiceView()
        }
        .sheet(isPresented: $showingHealthVision) {
            HealthVisionEditView()
        }
    }
    
    private var accountHeaderCard: some View {
        Button(action: {
            HapticManager.shared.impact(style: .light)
            showingAccountDetail = true
        }) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.primaryRed.opacity(0.15))
                        .frame(width: 58, height: 58)
                    Text(getUserInitials())
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(.primaryRed)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(getUserName())
                        .font(.h3)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(CoachRedesignFlags.familyModeEnabled ? "Edit Account, Profile and Friends" : "Edit Account and Profile")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(18)
            .background(Color(.secondarySystemBackground))
            .cornerRadius(20)
        }
        .buttonStyle(.plain)
    }
    
    private var settingsDataCard: some View {
        VStack(spacing: 0) {
            actionRow(
                title: "My Health Vision",
                systemImage: "heart.text.square.fill",
                color: .pink
            ) {
                HapticManager.shared.impact(style: .light)
                showingHealthVision = true
            }
            Divider().padding(.leading, 66)
            actionRow(
                title: "Preferences",
                systemImage: "gearshape.fill",
                color: .blue
            ) {
                HapticManager.shared.impact(style: .light)
                showingSettings = true
            }
            Divider().padding(.leading, 66)
            actionRow(
                title: "Data Management",
                systemImage: "externaldrive.fill",
                color: .purple
            ) {
                HapticManager.shared.impact(style: .light)
                showingData = true
            }
        }
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
    
    private var appInfoSectionCard: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.blue.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: "app.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.blue)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(getAppDisplayName())
                    .font(.system(size: 18, weight: .semibold))
                Text("v\(getAppVersionString())")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("Built by the Circadian Optimizer team to help you align focus, recovery, and daily routines with your body clock.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
            }
            
            Spacer()
        }
        .padding(.horizontal, 2)
    }
    
    private var helpLegalSectionCard: some View {
        VStack(spacing: 0) {
            actionRow(title: "Help & Support", systemImage: "questionmark.circle.fill", color: .blue) {
                HapticManager.shared.impact(style: .light)
                if let url = URL(string: "mailto:support@circadianoptimizer.com") {
                    UIApplication.shared.open(url)
                }
            }
            Divider().padding(.leading, 66)
            actionRow(title: "Privacy Policy", systemImage: "shield.fill", color: .green) {
                HapticManager.shared.impact(style: .light)
                showingPrivacyPolicy = true
            }
            Divider().padding(.leading, 66)
            actionRow(title: "Terms of Service", systemImage: "doc.text.fill", color: .orange) {
                HapticManager.shared.impact(style: .light)
                showingTermsOfService = true
            }
        }
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
    
    private func actionRow(
        title: String,
        systemImage: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(color.opacity(0.26))
                        .frame(width: 36, height: 36)
                    Image(systemName: systemImage)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(color)
                }
                
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 56)
        }
        .buttonStyle(.plain)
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
    
    private func getAppDisplayName() -> String {
        if let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
           !displayName.isEmpty {
            return displayName
        }
        if let bundleName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String,
           !bundleName.isEmpty {
            return bundleName
        }
        return "Circadian Optimizer"
    }
    
    private func getAppVersionString() -> String {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0.0"
        let build = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "1"
        return "\(version) (\(build))"
    }
}

private struct AccountDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showingEditProfile = false
    @State private var showingManageFriends = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color(.systemGray5))
                                .frame(width: 82, height: 82)
                            Text(getUserInitials())
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundColor(.secondary)
                        }
                        Text(getUserName())
                            .font(.system(size: 30, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if let email = UserDefaults.standard.string(forKey: "userEmail"), !email.isEmpty {
                            Text(email)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 10)
                    
                    VStack(spacing: 0) {
                        row(title: "Edit Profile") {
                            showingEditProfile = true
                        }
                        if CoachRedesignFlags.familyModeEnabled {
                            Divider().padding(.leading, 16)
                            row(title: "Manage Friends") {
                                showingManageFriends = true
                            }
                        }
                    }
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(16)
                    
                    Spacer(minLength: 20)
                }
                .padding(16)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.left")
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditProfile) {
            EditProfileView()
        }
        .sheet(isPresented: $showingManageFriends) {
            ManageFriendsView()
        }
    }
    
    private func row(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }
    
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

private struct ManageFriendsView: View {
    @Environment(\.dismiss) private var dismiss
    private let familyService = FamilyModeService.shared
    
    private var connectedFriends: [FamilyMemberActivity] {
        familyService.getFamilyMembers()
            .filter { !$0.isCurrentUser }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    
    var body: some View {
        NavigationView {
            List {
                if connectedFriends.isEmpty {
                    Text("No connected friends yet")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(connectedFriends) { friend in
                        HStack(spacing: 10) {
                            Text(friend.avatar)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(friend.name)
                                Text(friend.relationship)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Manage Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

