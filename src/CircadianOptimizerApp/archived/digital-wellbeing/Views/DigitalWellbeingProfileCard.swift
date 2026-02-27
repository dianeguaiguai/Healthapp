import SwiftUI

// MARK: - Digital Wellbeing Profile Card
struct DigitalWellbeingProfileCard: View {
    @EnvironmentObject var distractionManager: DistractionManager
    @State private var showingDigitalWellbeingSettings = false
    
    private var distractingAppsCount: Int {
        UserPreferencesManager.shared.distractingApps.count
    }
    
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
        CardView {
            VStack(spacing: Spacing.md) {
                // Header
                HStack {
                    Image(systemName: "apps.iphone")
                        .font(.title2)
                        .foregroundColor(.primaryRed)
                    
                    Text("Digital Wellbeing")
                        .font(.h4)
                        .foregroundColor(.textPrimary)
                    
                    Spacer()
                    
                    Button("Settings") {
                        showingDigitalWellbeingSettings = true
                        HapticManager.shared.impact(style: .light)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                
                // Status Overview
                VStack(spacing: Spacing.sm) {
                    // Distracting Apps Status
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(distractingAppsCount > 0 ? .orange : .green)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Distracting Apps")
                                .font(.body)
                                .foregroundColor(.textSecondary)
                            
                            if distractingAppsCount > 0 {
                                Text("\(distractingAppsCount) apps configured")
                                    .font(.caption)
                                    .foregroundColor(.textPrimary)
                            } else {
                                Text("No apps configured")
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                            }
                        }
                        
                        Spacer()
                        
                        if distractingAppsCount > 0 {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        } else {
                            Image(systemName: "plus.circle")
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Shortcuts Setup Status
                    HStack {
                        Image(systemName: shortcutsSetupStatus.icon)
                            .foregroundColor(shortcutsSetupStatus.color)
                            .frame(width: 24)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Smart Alerts")
                                .font(.body)
                                .foregroundColor(.textSecondary)
                            
                            Text(shortcutsSetupStatus.description)
                                .font(.caption)
                                .foregroundColor(.textPrimary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: shortcutsSetupStatus.statusIcon)
                            .foregroundColor(shortcutsSetupStatus.color)
                    }
                }
                
                // Quick Stats (if data available)
                if distractingAppsCount > 0 {
                    Divider()
                    
                    VStack(spacing: Spacing.xs) {
                        HStack {
                            Text("This Week")
                                .font(.caption)
                                .foregroundColor(.textSecondary)
                            Spacer()
                        }
                        
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Distractions Logged")
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                                Text("\(getWeeklyDistractionCount())")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.textPrimary)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("Focus Score")
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                                Text("\(Int(distractionManager.calculateOverallFocusScore() * 100))%")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(focusScoreColor(distractionManager.calculateOverallFocusScore()))
                            }
                        }
                    }
                }
                
                // Setup Prompt (if not configured)
                if distractingAppsCount == 0 {
                    VStack(spacing: Spacing.sm) {
                        HStack {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.yellow)

                            Text("Protect your focus time")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.textPrimary)

                            Spacer()
                        }

                        Text("Configure distracting apps to get smart alerts during your peak energy hours")
                            .font(.caption2)
                            .foregroundColor(.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(Spacing.sm)
                    .background(Color.yellow.opacity(0.1))
                    .cornerRadius(8)
                }

                // Show tracked apps (if configured)
                if distractingAppsCount > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Currently Tracked")
                            .font(.caption)
                            .foregroundColor(.textSecondary)

                        AppChipFlowLayout(spacing: 8) {
                            ForEach(UserPreferencesManager.shared.distractingApps, id: \.self) { app in
                                Text(app)
                                    .font(.caption)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color(.systemGray5))
                                    .cornerRadius(12)
                            }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingDigitalWellbeingSettings) {
            DigitalWellbeingSettingsView()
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
}

// MARK: - Shortcuts Setup Status
enum ShortcutsSetupStatus {
    case notSetup
    case completed
    case declined
    
    var description: String {
        switch self {
        case .notSetup: return "Not configured"
        case .completed: return "Active"
        case .declined: return "Declined"
        }
    }
    
    var icon: String {
        switch self {
        case .notSetup: return "bell.slash"
        case .completed: return "bell.fill"
        case .declined: return "bell.slash.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .notSetup: return .secondary
        case .completed: return .green
        case .declined: return .orange
        }
    }
    
    var statusIcon: String {
        switch self {
        case .notSetup: return "plus.circle"
        case .completed: return "checkmark.circle.fill"
        case .declined: return "xmark.circle.fill"
        }
    }
}

// MARK: - App Chip Flow Layout

// MARK: - Preview
struct DigitalWellbeingProfileCard_Previews: PreviewProvider {
    static var previews: some View {
        DigitalWellbeingProfileCard()
            .environmentObject(DistractionManager.shared)
            .padding()
            .previewLayout(.sizeThatFits)
    }
}
