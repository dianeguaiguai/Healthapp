import SwiftUI
import Foundation
import CoreLocation
import HealthKit
import EventKit
import UserNotifications
import UIKit
import Darwin

// MARK: - Color Theme
extension Color {
    static let primaryRed = Color(red: 196/255, green: 30/255, blue: 58/255) // #C41E3A - Better contrast
    static let gradientStart = Color(red: 254/255, green: 242/255, blue: 242/255) // red-50
    static let gradientEnd = Color(red: 254/255, green: 243/255, blue: 239/255) // orange-50
    static let cardBackground = Color(white: 1, opacity: 0.8)
    static let emeraldGreen = Color(red: 16/255, green: 185/255, blue: 129/255)
    static let skyBlue = Color(red: 59/255, green: 130/255, blue: 246/255)
}

// MARK: - Date Formatting
extension DateFormatter {
    static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter
    }()
}

// MARK: - Onboarding Manager
class OnboardingManager: ObservableObject {
    @Published var isFirstTime: Bool
    @Published var currentStep: Int = 0
    @Published var hasCompletedOnboarding: Bool = false

    init() {
        self.isFirstTime = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
    }

    func completeOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        hasCompletedOnboarding = true
        isFirstTime = false
    }

    func nextStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            if currentStep < 3 {
                currentStep += 1
            } else {
                completeOnboarding()
            }
        }
    }

    func previousStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            if currentStep > 0 {
                currentStep -= 1
            }
        }
    }

    var progress: Double {
        return Double(currentStep) / 3.0
    }
}

// MARK: - Haptic Manager
class HapticManager {
    static let shared = HapticManager()

    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    func notification(type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
}

// MARK: - Card Component
struct CardView<Content: View>: View {
    let content: Content
    @Environment(\.colorScheme) var colorScheme

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(colorScheme == .dark ? Color(.systemGray6) : Color.cardBackground)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white)
                            .blur(radius: 40)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.gray.opacity(0.1), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

// MARK: - Progress Bar Component
struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 8)

                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.primaryRed, Color.orange]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geometry.size.width * value, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: value)
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Welcome Step
struct WelcomeStepView: View {
    let onNext: () -> Void
    @State private var isAnimated = false

    var body: some View {
        ZStack {
            // Gradient Background
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer()

                // App Icon and Title
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.primaryRed)
                            .frame(width: 96, height: 96)
                            .scaleEffect(isAnimated ? 1.0 : 0.8)
                            .animation(.spring(response: 0.6, dampingFraction: 0.6), value: isAnimated)

                        Image(systemName: "clock.badge.checkmark")
                            .font(.system(size: 44))
                            .foregroundColor(.white)
                    }

                    VStack(spacing: 8) {
                        Text("Welcome to")
                            .font(.title2)
                            .foregroundColor(.secondary)

                        Text("Circadian Optimizer")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.primaryRed)
                    }

                    Text("Optimize your daily schedule using\nTraditional Chinese Medicine and\nmodern circadian science")
                        .font(.body)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 40)
                }

                // Feature Cards
                VStack(spacing: 12) {
                    FeatureCard(
                        icon: "時",
                        iconColor: .primaryRed,
                        title: "TCM Organ Clock",
                        subtitle: "Ancient wisdom meets modern lifestyle"
                    )

                    FeatureCard(
                        systemIcon: "heart.fill",
                        iconColor: .emeraldGreen,
                        title: "Health Integration",
                        subtitle: "Connect with Apple Health & Calendar"
                    )

                    FeatureCard(
                        systemIcon: "sun.max.fill",
                        iconColor: .skyBlue,
                        title: "Smart Scheduling",
                        subtitle: "AI-powered optimal timing"
                    )
                }
                .padding(.horizontal, 24)

                Spacer()

                // Get Started Button
                VStack(spacing: 12) {
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        onNext()
                    }) {
                        Text("Get Started")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.primaryRed)
                            .cornerRadius(14)
                    }

                    Text("Takes about 2 minutes to set up")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) {
                isAnimated = true
            }
        }
    }
}

// MARK: - Feature Card Component
struct FeatureCard: View {
    var icon: String? = nil
    var systemIcon: String? = nil
    let iconColor: Color
    let title: String
    let subtitle: String

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 44, height: 44)

                    if let icon = icon {
                        Text(icon)
                            .font(.title2)
                            .foregroundColor(iconColor)
                    } else if let systemIcon = systemIcon {
                        Image(systemName: systemIcon)
                            .font(.title3)
                            .foregroundColor(iconColor)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
        }
    }
}

// MARK: - Permissions Step
struct PermissionsStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @StateObject private var locationManager = LocationManager()
    @StateObject private var healthKitManager = HealthKitManager()
    @StateObject private var calendarManager = CalendarManager()
    @State private var permissionsGranted: Set<String> = []

    var allPermissionsOptional: Bool {
        return true // Making permissions optional for better UX
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()

                    if allPermissionsOptional {
                        Button("Skip") {
                            HapticManager.shared.impact(style: .light)
                            onNext()
                        }
                        .foregroundColor(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Enable Features")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Grant permissions to unlock the full experience")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 16) {
                    PermissionCard(
                        icon: "location.fill",
                        title: "Location Access",
                        description: "Calculate sunrise/sunset times for your location",
                        isGranted: permissionsGranted.contains("location"),
                        action: {
                            locationManager.requestLocationPermission()
                            permissionsGranted.insert("location")
                            HapticManager.shared.notification(type: .success)
                        }
                    )

                    PermissionCard(
                        icon: "heart.fill",
                        title: "Health Data",
                        description: "Track sleep patterns and heart rate variability",
                        isGranted: permissionsGranted.contains("health"),
                        action: {
                            healthKitManager.requestHealthKitPermissions()
                            permissionsGranted.insert("health")
                            HapticManager.shared.notification(type: .success)
                        }
                    )

                    PermissionCard(
                        icon: "calendar",
                        title: "Calendar Access",
                        description: "Suggest optimal timing for focus blocks",
                        isGranted: permissionsGranted.contains("calendar"),
                        action: {
                            calendarManager.requestCalendarAccess()
                            permissionsGranted.insert("calendar")
                            HapticManager.shared.notification(type: .success)
                        }
                    )

                    PermissionCard(
                        icon: "bell.fill",
                        title: "Notifications",
                        description: "Remind you about optimal activity times",
                        isGranted: permissionsGranted.contains("notifications"),
                        action: {
                            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                                if granted {
                                    DispatchQueue.main.async {
                                        permissionsGranted.insert("notifications")
                                        HapticManager.shared.notification(type: .success)
                                    }
                                }
                            }
                        }
                    )
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 100)
            }

            // Continue Button
            VStack {
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.primaryRed)
                        .cornerRadius(14)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
            .background(Color(UIColor.systemBackground))
        }
    }
}

// MARK: - Permission Card
struct PermissionCard: View {
    let icon: String
    let title: String
    let description: String
    let isGranted: Bool
    let action: () -> Void

    var body: some View {
        CardView {
            HStack(alignment: .top, spacing: 16) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(isGranted ? .green : .primaryRed)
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

                if isGranted {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.title2)
                } else {
                    Button("Enable") {
                        action()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Privacy Step
struct PrivacyStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var hasReadPrivacy = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Privacy")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("How we protect your data")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PrivacyPoint(
                        icon: "lock.shield.fill",
                        title: "Data Encryption",
                        description: "All your health data is encrypted and stored locally on your device"
                    )

                    PrivacyPoint(
                        icon: "iphone",
                        title: "On-Device Processing",
                        description: "Your data never leaves your device. All calculations happen locally"
                    )

                    PrivacyPoint(
                        icon: "hand.raised.fill",
                        title: "No Third-Party Sharing",
                        description: "We never sell or share your personal information"
                    )

                    PrivacyPoint(
                        icon: "person.badge.key.fill",
                        title: "You're in Control",
                        description: "Delete your data anytime from Settings"
                    )

                    // Privacy Agreement
                    CardView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Privacy Agreement")
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("By continuing, you agree to our privacy practices. Your health data is used solely to provide personalized circadian recommendations.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .lineLimit(nil)

                            Toggle(isOn: $hasReadPrivacy) {
                                Text("I understand and agree")
                                    .font(.caption)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 100)
            }

            // Continue Button
            VStack {
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(hasReadPrivacy ? Color.primaryRed : Color.gray)
                        .cornerRadius(14)
                }
                .disabled(!hasReadPrivacy)
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
            .background(Color(UIColor.systemBackground))
        }
    }
}

// MARK: - Privacy Point
struct PrivacyPoint: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.primaryRed)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Profile Setup Step
struct ProfileSetupStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var name = ""
    @State private var wakeTime = Date()
    @State private var sleepTime = Date()
    @State private var selectedGoals: Set<String> = []

    let goals = [
        ("bed.double.fill", "Better Sleep", "sleep"),
        ("brain.head.profile", "Mental Clarity", "clarity"),
        ("figure.run", "Peak Performance", "performance"),
        ("heart.circle", "Stress Management", "stress")
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()

                    Button("Skip") {
                        HapticManager.shared.impact(style: .light)
                        onNext()
                    }
                    .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Personalize")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Tell us about your routine")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 24) {
                    // Name Input
                    CardView {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your Name")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            TextField("Enter your name", text: $name)
                                .font(.headline)
                        }
                    }

                    // Sleep Schedule
                    CardView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Sleep Schedule")
                                .font(.headline)

                            VStack(spacing: 12) {
                                HStack {
                                    Label("Wake Time", systemImage: "sunrise.fill")
                                        .foregroundColor(.orange)
                                    Spacer()
                                    DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                }

                                Divider()

                                HStack {
                                    Label("Sleep Time", systemImage: "moon.fill")
                                        .foregroundColor(.indigo)
                                    Spacer()
                                    DatePicker("", selection: $sleepTime, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                }
                            }
                        }
                    }

                    // Goals Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Goals")
                            .font(.headline)
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(goals, id: \.2) { icon, title, id in
                                GoalCard(
                                    icon: icon,
                                    title: title,
                                    isSelected: selectedGoals.contains(id),
                                    action: {
                                        HapticManager.shared.impact(style: .light)
                                        if selectedGoals.contains(id) {
                                            selectedGoals.remove(id)
                                        } else {
                                            selectedGoals.insert(id)
                                        }
                                    }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 100)
            }

            // Complete Setup Button
            VStack {
                Button(action: {
                    HapticManager.shared.notification(type: .success)
                    // Save user preferences
                    UserDefaults.standard.set(name, forKey: "userName")
                    UserDefaults.standard.set(wakeTime, forKey: "wakeTime")
                    UserDefaults.standard.set(sleepTime, forKey: "sleepTime")
                    UserDefaults.standard.set(Array(selectedGoals), forKey: "userGoals")
                    onNext()
                }) {
                    Text("Complete Setup")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.primaryRed)
                        .cornerRadius(14)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
            .background(Color(UIColor.systemBackground))
        }
    }
}

// MARK: - Goal Card
struct GoalCard: View {
    let icon: String
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title)
                    .foregroundColor(isSelected ? .white : .primaryRed)

                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 80)
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? Color.primaryRed : Color(UIColor.secondarySystemGroupedBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}
// MARK: - Onboarding Flow Container
struct OnboardingFlowView: View {
    @StateObject private var onboardingManager = OnboardingManager()
    @Binding var isFirstTime: Bool

    var body: some View {
        ZStack {
            // Current Step View
            Group {
                switch onboardingManager.currentStep {
                case 0:
                    WelcomeStepView(onNext: onboardingManager.nextStep)
                case 1:
                    PermissionsStepView(
                        onNext: onboardingManager.nextStep,
                        onBack: onboardingManager.previousStep
                    )
                case 2:
                    PrivacyStepView(
                        onNext: onboardingManager.nextStep,
                        onBack: onboardingManager.previousStep
                    )
                case 3:
                    ProfileSetupStepView(
                        onNext: {
                            onboardingManager.completeOnboarding()
                            isFirstTime = false
                        },
                        onBack: onboardingManager.previousStep
                    )
                default:
                    EmptyView()
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))

            // Progress Indicator (except for welcome) - positioned at top
            if onboardingManager.currentStep > 0 {
                VStack {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Setup Progress")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("\(onboardingManager.currentStep)/3")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        ProgressBar(value: onboardingManager.progress)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .background(Color(UIColor.systemBackground))

                    Spacer()
                }
            }
        }
    }
}

// MARK: - Tab View
enum Tab: String, CaseIterable {
    case home = "Home"
    case tcm = "TCM"
    case schedule = "Schedule"
    case sleep = "Sleep"
    case profile = "Profile"

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .tcm: return "clock.fill"
        case .schedule: return "calendar"
        case .sleep: return "moon.fill"
        case .profile: return "person.fill"
        }
    }
}

// MARK: - Custom Tab Bar
struct CustomTabBar: View {
    @Binding var selectedTab: Tab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        selectedTab = tab
                    }
                }) {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.title3)
                            .foregroundColor(selectedTab == tab ? .primaryRed : .gray)
                            .scaleEffect(selectedTab == tab ? 1.1 : 1.0)

                        Text(tab.rawValue)
                            .font(.caption2)
                            .foregroundColor(selectedTab == tab ? .primaryRed : .gray)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 8)
        .background(
            Color(UIColor.systemBackground)
                .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: -5)
        )
    }
}

// MARK: - Main App
struct MainAppView: View {
    @State private var selectedTab: Tab = .home
    @StateObject private var locationManager = LocationManager()
    @StateObject private var healthKitManager = HealthKitManager()
    @StateObject private var calendarManager = CalendarManager()
    @StateObject private var focusBlockManager = FocusBlockManager()
    @Environment(\.colorScheme) var colorScheme

    // Energy feedback management
    @State private var showingEnergyFeedback = false
    @State private var blockAwaitingFeedback: FocusBlockManager.FocusBlock?
    @State private var feedbackCheckTimer: Timer?

    var body: some View {
        ZStack {
            // Background
            Color(UIColor.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Status Bar (iOS style)
                HStack {
                    Text(Date(), style: .time)
                        .font(.caption)
                        .fontWeight(.medium)

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "wifi")
                        Image(systemName: "battery.100")
                    }
                    .font(.caption)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color(UIColor.systemBackground))

                // Content
                TabView(selection: $selectedTab) {
                    HomeView(locationManager: locationManager, healthKitManager: healthKitManager)
                        .tag(Tab.home)

                    TCMView()
                        .tag(Tab.tcm)

                    ScheduleView(calendarManager: calendarManager, focusBlockManager: focusBlockManager)
                        .tag(Tab.schedule)

                    SleepView(healthKitManager: healthKitManager)
                        .tag(Tab.sleep)

                    ProfileView()
                        .tag(Tab.profile)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                // Custom Tab Bar
                CustomTabBar(selectedTab: $selectedTab)
            }
        }
        .onAppear {
            // Connect calendar manager to focus block manager for sync
            focusBlockManager.setCalendarManager(calendarManager)

            // Request calendar permission if needed
            if calendarManager.authorizationStatus == .notDetermined {
                calendarManager.requestCalendarAccess()
            }

            // Start monitoring for completed focus blocks
            startFeedbackMonitoring()
        }
        .onDisappear {
            feedbackCheckTimer?.invalidate()
        }
        .sheet(isPresented: $showingEnergyFeedback) {
            if let block = blockAwaitingFeedback {
                EnergyFeedbackSheet(focusBlockManager: focusBlockManager, focusBlock: block)
            }
        }
    }

    private func startFeedbackMonitoring() {
        // Check every minute for completed focus blocks awaiting feedback
        feedbackCheckTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            checkForCompletedBlocks()
        }

        // Also check immediately
        checkForCompletedBlocks()
    }

    private func checkForCompletedBlocks() {
        let completedBlocks = focusBlockManager.getCompletedBlocksAwaitingFeedback()

        // Show feedback for the first completed block (one at a time)
        if let firstBlock = completedBlocks.first, blockAwaitingFeedback == nil {
            blockAwaitingFeedback = firstBlock
            showingEnergyFeedback = true
        }
    }
}

// MARK: - Content View (App Entry Point)
struct ContentView: View {
    @State private var isFirstTime = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") == false

    var body: some View {
        Group {
            if isFirstTime {
                OnboardingFlowView(isFirstTime: $isFirstTime)
            } else {
                MainAppView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isFirstTime)
    }
}

// MARK: - Home View
struct HomeView: View {
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var healthKitManager: HealthKitManager
    @State private var currentTime = Date()
    @State private var greeting = ""

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Greeting Header
                VStack(alignment: .leading, spacing: 8) {
                    Text(greeting)
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    if let userName = UserDefaults.standard.string(forKey: "userName"), !userName.isEmpty {
                        Text("Welcome back, \(userName)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Current Phase Display - Consistent with TCM Style
                VStack(spacing: 16) {
                    HStack {
                        Label("Current Phase", systemImage: "clock.fill")
                            .font(.headline)
                            .foregroundColor(.primaryRed)

                        Spacer()
                    }
                    .padding(.horizontal, 24)

                    // Main Phase Display
                    HStack(spacing: 20) {
                        // Chinese Character Circle
                        ZStack {
                            Circle()
                                .fill(Color.primaryRed)
                                .frame(width: 60, height: 60)

                            Text(getCurrentTCMPhase().character)
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(getCurrentTCMPhase().name)
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text(getCurrentTCMPhase().description)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .background(Color.primaryRed.opacity(0.05))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                }

                // Quick Stats
                HStack(spacing: 12) {
                    StatCard(
                        icon: "moon.fill",
                        value: formatHours(healthKitManager.lastNightSleep),
                        label: "Sleep",
                        color: .indigo
                    )

                    StatCard(
                        icon: "heart.fill",
                        value: String(format: "%.0f", healthKitManager.restingHeartRate),
                        label: "RHR",
                        color: .pink
                    )
                }
                .padding(.horizontal, 24)

                // Sunrise/Sunset Times
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                Image(systemName: "location.fill")
                                    .foregroundColor(.secondary)
                                Text(locationManager.locationString)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack {
                                VStack(alignment: .leading) {
                                    Label("Sunrise", systemImage: "sunrise.fill")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text(sunrise, style: .time)
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }

                                Spacer()

                                VStack(alignment: .trailing) {
                                    Label("Sunset", systemImage: "sunset.fill")
                                        .font(.caption)
                                        .foregroundColor(.purple)
                                    Text(sunset, style: .time)
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Recommendations
                VStack(alignment: .leading, spacing: 12) {
                    Text("Now is good for")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(getCurrentRecommendations(), id: \.self) { recommendation in
                                RecommendationChip(text: recommendation)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .onAppear {
            updateGreeting()
            healthKitManager.loadDataIfAuthorized()
        }
        .onReceive(timer) { _ in
            currentTime = Date()
            updateGreeting()
        }
    }

    private func updateGreeting() {
        let hour = Calendar.current.component(.hour, from: currentTime)
        greeting = hour < 12 ? "Good Morning" : hour < 18 ? "Good Afternoon" : "Good Evening"
    }

    private func getCurrentTCMPhase() -> (name: String, character: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("Large Intestine", "大腸", "Elimination and morning preparation")
        case 7..<9: return ("Stomach", "胃", "Best time for breakfast and digestion")
        case 9..<11: return ("Spleen", "脾", "Peak mental clarity and focus")
        case 11..<13: return ("Heart", "心", "Heart energy peaks, good for meetings")
        case 13..<15: return ("Small Intestine", "小腸", "Time for lunch and light activity")
        case 15..<17: return ("Bladder", "膀胱", "Optimal for deep work and study")
        case 17..<19: return ("Kidney", "腎", "Wind down and prepare for evening")
        case 19..<21: return ("Pericardium", "心包", "Social time and light activities")
        case 21..<23: return ("Triple Burner", "三焦", "Begin sleep preparation")
        case 23, 0: return ("Gallbladder", "膽", "Decision making and planning")
        case 1..<3: return ("Liver", "肝", "Deep sleep and detoxification")
        case 3..<5: return ("Lung", "肺", "Respiratory restoration")
        default: return ("Transition", "時", "Time for rest and recovery")
        }
    }

    private func getCurrentOrganPhase() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Large Intestine Time"
        case 7..<9: return "Stomach Time"
        case 9..<11: return "Spleen Time"
        case 11..<13: return "Heart Time"
        case 13..<15: return "Small Intestine Time"
        case 15..<17: return "Bladder Time"
        case 17..<19: return "Kidney Time"
        case 19..<21: return "Pericardium Time"
        case 21..<23: return "Triple Burner Time"
        case 23, 0: return "Gallbladder Time"
        case 1..<3: return "Liver Time"
        case 3..<5: return "Lung Time"
        default: return "Transition Phase"
        }
    }

    private func getPhaseDescription() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Ideal for elimination and starting your day"
        case 7..<9: return "Best time for breakfast and digestion"
        case 9..<11: return "Peak mental clarity and focus"
        case 11..<13: return "Heart energy peaks, good for meetings"
        case 13..<15: return "Time for lunch and light activity"
        case 15..<17: return "Optimal for deep work and study"
        case 17..<19: return "Wind down and prepare for evening"
        case 19..<21: return "Social time and light activities"
        case 21..<23: return "Begin sleep preparation"
        case 23, 0: return "Decision making and planning"
        case 1..<3: return "Deep sleep and detoxification"
        case 3..<5: return "Respiratory restoration"
        default: return "Time for rest and recovery"
        }
    }

    private func getCurrentRecommendations() -> [String] {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ["Drink warm water", "Light stretching", "Bathroom routine"]
        case 7..<9: return ["Eat breakfast", "Plan your day", "Light exercise"]
        case 9..<11: return ["Deep work", "Problem solving", "Creative tasks"]
        case 11..<13: return ["Important meetings", "Collaboration", "Social interaction"]
        case 13..<15: return ["Lunch break", "Short walk", "Power nap"]
        case 15..<17: return ["Focused work", "Data analysis", "Study"]
        case 17..<19: return ["Wrap up work", "Exercise", "Prepare dinner"]
        case 19..<21: return ["Family time", "Light reading", "Relaxation"]
        case 21..<23: return ["Dim lights", "Meditation", "Prepare for bed"]
        case 23, 0, 1, 2: return ["Sleep", "Rest", "Recovery"]
        case 3..<5: return ["Deep sleep", "Dream phase", "Restoration"]
        default: return ["Rest", "Recover", "Prepare"]
        }
    }

    private func formatHours(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
}

// MARK: - Stat Card
struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .foregroundColor(color)
                    Spacer()
                }

                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)

                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Recommendation Chip
struct RecommendationChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primaryRed.opacity(0.1))
            .foregroundColor(.primaryRed)
            .cornerRadius(20)
    }
}
// MARK: - Supporting Views (TCM, Schedule, Sleep, Profile)
// These would contain the full implementations from FIGMA_FUNCTIONAL_VERSION.swift
// but adapted with the new design system

struct TCMView: View {
    @State private var currentTime = Date()
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("TCM Organ Clock")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Traditional Chinese Medicine energy flow")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Current Phase - Simplified Style
                VStack(spacing: 16) {
                    HStack {
                        Text("Current Phase")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Spacer()

                        Text("ACTIVE")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.primaryRed)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 24)

                    // Main Phase Display
                    HStack(spacing: 20) {
                        // Chinese Character Circle
                        ZStack {
                            Circle()
                                .fill(Color.primaryRed)
                                .frame(width: 80, height: 80)

                            Text(getCurrentChineseCharacter())
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(getCurrentOrganName())
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text(getCurrentTimeRange())
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Text(getPhaseDescription())
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .background(Color.primaryRed.opacity(0.05))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                }

                // Optimal Activities Card
                CardView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Optimal Activities")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(getDetailedRecommendation())
                            .font(.body)
                            .foregroundColor(.secondary)
                            .lineSpacing(4)
                    }
                }
                .padding(.horizontal, 24)

                // 24-Hour Organ Clock - Simplified
                VStack(alignment: .leading, spacing: 16) {
                    Text("24-Hour Energy Cycle")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    LazyVStack(spacing: 8) {
                        ForEach(getOrganTimeSlots(), id: \.hour) { slot in
                            SimplifiedOrganTimeSlotView(
                                timeSlot: slot,
                                isActive: isCurrentTimeSlot(slot.hour)
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .onReceive(timer) { _ in
            currentTime = Date()
        }
    }

    private func getCurrentChineseCharacter() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "腸"
        case 7..<9: return "胃"
        case 9..<11: return "脾"
        case 11..<13: return "心"
        case 13..<15: return "腸"
        case 15..<17: return "膀"
        case 17..<19: return "腎"
        case 19..<21: return "包"
        case 21..<23: return "焦"
        case 23, 0: return "膽"
        case 1..<3: return "肝"
        case 3..<5: return "肺"
        default: return "時"
        }
    }

    private func getCurrentOrganName() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Large Intestine"
        case 7..<9: return "Stomach"
        case 9..<11: return "Spleen"
        case 11..<13: return "Heart"
        case 13..<15: return "Small Intestine"
        case 15..<17: return "Bladder"
        case 17..<19: return "Kidney"
        case 19..<21: return "Pericardium"
        case 21..<23: return "Triple Burner"
        case 23, 0: return "Gallbladder"
        case 1..<3: return "Liver"
        case 3..<5: return "Lung"
        default: return "Transition"
        }
    }

    private func getCurrentTimeRange() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "5 AM - 7 AM"
        case 7..<9: return "7 AM - 9 AM"
        case 9..<11: return "9 AM - 11 AM"
        case 11..<13: return "11 AM - 1 PM"
        case 13..<15: return "1 PM - 3 PM"
        case 15..<17: return "3 PM - 5 PM"
        case 17..<19: return "5 PM - 7 PM"
        case 19..<21: return "7 PM - 9 PM"
        case 21..<23: return "9 PM - 11 PM"
        case 23, 0: return "11 PM - 1 AM"
        case 1..<3: return "1 AM - 3 AM"
        case 3..<5: return "3 AM - 5 AM"
        default: return "Transition"
        }
    }

    private func getCurrentOrganPhase() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Large Intestine (大腸)"
        case 7..<9: return "Stomach (胃)"
        case 9..<11: return "Spleen (脾)"
        case 11..<13: return "Heart (心)"
        case 13..<15: return "Small Intestine (小腸)"
        case 15..<17: return "Bladder (膀胱)"
        case 17..<19: return "Kidney (腎)"
        case 19..<21: return "Pericardium (心包)"
        case 21..<23: return "Triple Burner (三焦)"
        case 23, 0: return "Gallbladder (膽)"
        case 1..<3: return "Liver (肝)"
        case 3..<5: return "Lung (肺)"
        default: return "Transition Phase"
        }
    }

    private func getPhaseDescription() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Elimination and morning preparation"
        case 7..<9: return "Digestion and nutrient absorption"
        case 9..<11: return "Mental clarity and analytical thinking"
        case 11..<13: return "Peak heart energy and social connection"
        case 13..<15: return "Nutrient processing and light activity"
        case 15..<17: return "Kidney energy and deep focus"
        case 17..<19: return "Fluid regulation and evening transition"
        case 19..<21: return "Emotional processing and circulation"
        case 21..<23: return "Metabolic regulation and wind down"
        case 23, 0: return "Decision making and planning"
        case 1..<3: return "Liver detoxification and anger processing"
        case 3..<5: return "Lung restoration and grief processing"
        default: return "Energy transition period"
        }
    }

    private func getDetailedRecommendation() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Focus on elimination and gentle morning preparation. Your body is in detoxification mode. Drink warm water, practice gentle stretching, and establish morning routines. Avoid heavy foods and stimulating activities."
        case 7..<9: return "Optimal time for eating your largest meal. The stomach energy is at its peak for digestion. Focus on nutrient-dense breakfast, planning your day, and light physical activity to support metabolic function."
        case 9..<11: return "Peak mental clarity and cognitive performance. This is the ideal time for deep work, problem-solving, analytical tasks, and important decision-making. Your mind is sharp and focused."
        case 11..<13: return "Heart energy peaks - perfect for social activities and emotional connections. Schedule important meetings, collaborative work, cardiovascular exercise, and interpersonal communications."
        case 13..<15: return "Light activities and gentle processing. Your body is working on nutrient absorption. Take a proper lunch break, enjoy a short walk, or consider a brief power nap if needed."
        case 15..<17: return "Excellent for focused work and detailed tasks. Kidney energy supports concentration and willpower. This is optimal for studying, data analysis, and tasks requiring sustained attention."
        case 17..<19: return "Transition to evening activities. Good time for moderate exercise, creative pursuits, and preparing for the evening. Begin to shift your energy from work to personal time."
        case 19..<21: return "Heart circulation and emotional processing time. Ideal for family activities, light socializing, creative expression, and reflection. Avoid intense physical exertion."
        case 21..<23: return "Begin sleep preparation and wind down routines. Focus on metabolic regulation - avoid heavy meals, dim lights, practice meditation or gentle yoga, and prepare your environment for rest."
        case 23, 0: return "Deep sleep and physical restoration. Your body is in repair mode. Maintain a dark, cool environment and avoid stimulating activities. This is crucial recovery time."
        case 1..<3: return "Deep restorative sleep phase. The liver is actively detoxifying and processing emotions. Ensure uninterrupted sleep for optimal physical and emotional cleansing."
        case 3..<5: return "Deepest sleep phase for respiratory and emotional restoration. The lungs are regenerating and processing grief or sadness. Maintain optimal sleep conditions for complete recovery."
        default: return "Rest and gentle transition between phases. Allow your body to naturally adjust its energy patterns."
        }
    }

    private func getCurrentActivities() -> [String] {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ["Hydrate", "Stretch", "Bathroom"]
        case 7..<9: return ["Breakfast", "Planning", "Light exercise"]
        case 9..<11: return ["Deep work", "Study", "Analysis"]
        case 11..<13: return ["Meetings", "Social", "Cardio"]
        case 13..<15: return ["Lunch", "Rest", "Walking"]
        case 15..<17: return ["Focus work", "Problem solving"]
        case 17..<19: return ["Exercise", "Creativity", "Prep dinner"]
        case 19..<21: return ["Family time", "Reflection", "Art"]
        case 21..<23: return ["Wind down", "Reading", "Meditation"]
        case 23, 0, 1, 2: return ["Sleep", "Rest", "Recovery"]
        case 3..<5: return ["Deep sleep", "Restoration"]
        default: return ["Rest", "Transition"]
        }
    }

    private func getOrganTimeSlots() -> [OrganTimeSlot] {
        return [
            OrganTimeSlot(hour: 5, organ: "Large Intestine", element: "Metal", emoji: "🤍"),
            OrganTimeSlot(hour: 7, organ: "Stomach", element: "Earth", emoji: "🟤"),
            OrganTimeSlot(hour: 9, organ: "Spleen", element: "Earth", emoji: "🟡"),
            OrganTimeSlot(hour: 11, organ: "Heart", element: "Fire", emoji: "❤️"),
            OrganTimeSlot(hour: 13, organ: "Small Intestine", element: "Fire", emoji: "🧡"),
            OrganTimeSlot(hour: 15, organ: "Bladder", element: "Water", emoji: "💙"),
            OrganTimeSlot(hour: 17, organ: "Kidney", element: "Water", emoji: "🖤"),
            OrganTimeSlot(hour: 19, organ: "Pericardium", element: "Fire", emoji: "💖"),
            OrganTimeSlot(hour: 21, organ: "Triple Burner", element: "Fire", emoji: "🔥"),
            OrganTimeSlot(hour: 23, organ: "Gallbladder", element: "Wood", emoji: "💚"),
            OrganTimeSlot(hour: 1, organ: "Liver", element: "Wood", emoji: "💚"),
            OrganTimeSlot(hour: 3, organ: "Lung", element: "Metal", emoji: "🤍")
        ]
    }

    private func isCurrentTimeSlot(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return (hour <= currentHour && currentHour < hour + 2) ||
               (hour == 23 && (currentHour == 23 || currentHour == 0))
    }
}

struct OrganTimeSlot {
    let hour: Int
    let organ: String
    let element: String
    let emoji: String
}

struct OrganTimeSlotView: View {
    let timeSlot: OrganTimeSlot
    let isActive: Bool

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                VStack {
                    Text(timeSlot.emoji)
                        .font(.title2)
                    Text("\(timeSlot.hour):00")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(timeSlot.organ)
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Text(timeSlot.element)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isActive {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title3)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
    }
}

struct SimplifiedOrganTimeSlotView: View {
    let timeSlot: OrganTimeSlot
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Chinese Character Circle - Red for active, Gray for inactive
            ZStack {
                Circle()
                    .fill(isActive ? Color.primaryRed : Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)

                Text(getChineseCharacter())
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }

            // Organ Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(timeSlot.organ)
                        .font(.headline)
                        .foregroundColor(isActive ? Color.primaryRed : .primary)

                    Text(getTimeRange())
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text(getShortDescription())
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isActive ? Color.primaryRed.opacity(0.05) : Color.clear)
        .cornerRadius(12)
    }

    private func getTimeRange() -> String {
        let endHour = (timeSlot.hour + 2) % 24
        return "\(formatHour(timeSlot.hour))-\(formatHour(endHour))"
    }

    private func formatHour(_ hour: Int) -> String {
        if hour == 0 { return "12 AM" }
        else if hour < 12 { return "\(hour) AM" }
        else if hour == 12 { return "12 PM" }
        else { return "\(hour - 12) PM" }
    }

    private func getChineseCharacter() -> String {
        switch timeSlot.organ {
        case "Large Intestine": return "大腸"
        case "Stomach": return "胃"
        case "Spleen": return "脾"
        case "Heart": return "心"
        case "Small Intestine": return "小腸"
        case "Bladder": return "膀胱"
        case "Kidney": return "腎"
        case "Pericardium": return "心包"
        case "Triple Burner": return "三焦"
        case "Gallbladder": return "膽"
        case "Liver": return "肝"
        case "Lung": return "肺"
        default: return "時"
        }
    }

    private func getShortDescription() -> String {
        switch timeSlot.organ {
        case "Lung": return "Deep sleep, breathing exercises"
        case "Large Intestine": return "Elimination, cold exposure"
        case "Stomach": return "Largest meal, nourishment"
        case "Spleen": return "Mental work, first focus block"
        case "Heart": return "Social interactions, light activities"
        case "Small Intestine": return "Processing info, second focus block"
        case "Bladder": return "Study, intellectual work, hydration"
        case "Kidney": return "Dinner, gentle exercise, family time"
        case "Pericardium": return "Relaxation, intimate conversations"
        case "Triple Burner": return "Preparing for sleep, stretching"
        case "Gallbladder": return "Decision making, planning"
        case "Liver": return "Deep sleep, detoxification"
        default: return "Energy transition"
        }
    }
}
struct ScheduleView: View {
    @ObservedObject var calendarManager: CalendarManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var currentTime = Date()
    @State private var showingAddFocusBlock = false
    @State private var selectedDay = 0 // 0 = Today, 1 = Tomorrow
    @State private var showingClockView = false
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Schedule")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Spacer()

                        Button(action: {
                            HapticManager.shared.impact(style: .medium)
                            showingAddFocusBlock = true
                        }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.primaryRed)
                        }
                    }

                    // Day Navigation
                    Picker("Select Day", selection: $selectedDay) {
                        Text("Today").tag(0)
                        Text("Tomorrow").tag(1)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal, 24)

                    Text(formatDate(selectedDay == 0 ? currentTime : Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Schedule Conflicts (if any)
                let conflicts = detectScheduleConflicts()
                if !conflicts.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Schedule Optimizations")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        LazyVStack(spacing: 8) {
                            ForEach(conflicts, id: \.id) { conflict in
                                ConflictAlertView(conflict: conflict) { action in
                                    handleConflictResolution(action)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Dynamic Schedule Section (Today or Tomorrow based on selection)
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(selectedDay == 0 ? "Today's" : "Tomorrow's") Schedule")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    if selectedDay == 0 && !UserDefaults.standard.bool(forKey: "calendarSyncEnabled") {
                        CardView {
                            VStack(spacing: 12) {
                                Image(systemName: "calendar.badge.minus")
                                    .font(.title)
                                    .foregroundColor(.secondary)
                                Text("Calendar Sync Disabled")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text("Focus blocks won't sync to your calendar. Enable in Profile > Preferences > Calendar Sync")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding()
                        }
                        .padding(.horizontal, 24)
                    } else if selectedDay == 0 && calendarManager.authorizationStatus == .denied {
                        CardView {
                            VStack(spacing: 12) {
                                Image(systemName: "calendar.badge.exclamationmark")
                                    .font(.title)
                                    .foregroundColor(.orange)
                                Text("Calendar Access Denied")
                                    .font(.headline)
                                Text("Enable calendar access in Settings to view events and sync focus blocks")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)

                                Button("Open Settings") {
                                    if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(settingsUrl)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                        .padding(.horizontal, 24)
                    } else {
                        let schedule = selectedDay == 0 ? getUnifiedSchedule() : getTomorrowSchedule()
                        if schedule.isEmpty {
                            CardView {
                                VStack(spacing: 12) {
                                    Image(systemName: selectedDay == 0 ? "calendar" : "calendar.badge.plus")
                                        .font(.title)
                                        .foregroundColor(.secondary)
                                    Text(selectedDay == 0 ? "No events today" : "Plan your tomorrow")
                                        .font(.headline)
                                    Text(selectedDay == 0 ? "Your schedule is clear!" : "Add focus blocks for better preparation")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                            }
                            .padding(.horizontal, 24)
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(schedule, id: \.id) { item in
                                    ScheduleItemView(
                                        item: item,
                                        currentTime: currentTime,
                                        focusBlockManager: focusBlockManager
                                    )
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Available Suggestions Section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Available Suggestions")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    LazyVStack(spacing: 8) {
                        ForEach(getAvailableSuggestions(for: selectedDay), id: \.id) { block in
                            FocusBlockCardView(
                                block: block,
                                currentTime: currentTime,
                                focusBlockManager: focusBlockManager
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                }


                // Enhanced Energy-Schedule Interface
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Energy-Optimized Scheduling")
                            .font(.headline)
                        Spacer()
                        Button(action: { showingClockView.toggle() }) {
                            Image(systemName: showingClockView ? "list.bullet" : "brain.head.profile")
                                .font(.title3)
                                .foregroundColor(.primaryRed)
                        }
                    }
                    .padding(.horizontal, 24)

                    if showingClockView {
                        EnhancedEnergyScheduleView(
                            timeSlots: getEnergyTimeSlots(),
                            focusBlocks: focusBlockManager.focusBlocks,
                            currentTime: currentTime
                        )
                        .padding(.horizontal, 24)
                    } else {
                        CardView {
                            VStack(spacing: 16) {
                                ForEach(getEnergyTimeSlots(), id: \.hour) { slot in
                                    EnergyTimeSlotView(
                                        timeSlot: slot,
                                        isActive: isCurrentHour(slot.hour)
                                    )
                                    if slot.hour != getEnergyTimeSlots().last?.hour {
                                        Divider()
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Meal Timing Guide
                VStack(alignment: .leading, spacing: 16) {
                    Text("Meal Timing Guide")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            MealTimingView(
                                time: "7:30 AM",
                                title: "Substantial Breakfast",
                                calories: "30-40% daily calories",
                                description: "Peak digestive fire - largest meal",
                                tcmPhase: "Stomach Time",
                                icon: "sun.and.horizon.fill",
                                isActive: isCurrentMealTime(7, 30, 8, 30)
                            )

                            Divider()

                            MealTimingView(
                                time: "12:00 PM",
                                title: "Moderate Lunch",
                                calories: "20-30% daily calories",
                                description: "Social connection optimal",
                                tcmPhase: "Heart Time",
                                icon: "heart.fill",
                                isActive: isCurrentMealTime(12, 0, 13, 0)
                            )

                            Divider()

                            MealTimingView(
                                time: "6:30 PM",
                                title: "Light Dinner",
                                calories: "20-25% daily calories",
                                description: "Early evening transition - lightest meal",
                                tcmPhase: "Kidney Time",
                                icon: "moon.fill",
                                isActive: isCurrentMealTime(18, 30, 19, 30)
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Caffeine Timing Alert
                if let caffeineWarning = getCaffeineTimingWarning() {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Caffeine Timing")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        CardView {
                            HStack(spacing: 16) {
                                Image(systemName: "cup.and.saucer.fill")
                                    .font(.title2)
                                    .foregroundColor(.orange)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(caffeineWarning)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)

                                    Text("Optimal window: 7:30 AM - 2:00 PM")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                            .padding()
                        }
                        .padding(.horizontal, 24)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .onReceive(timer) { _ in
            currentTime = Date()
        }
        .onAppear {
            calendarManager.requestCalendarAccess()
        }
        .sheet(isPresented: $showingAddFocusBlock) {
            AddFocusBlockView(
                focusBlockManager: focusBlockManager,
                todayEvents: calendarManager.todayEvents,
                now: currentTime
            )
        }
    }

    // Simple Mode structs removed

    // Static taps into existing instance-level helpers (minimal duplication)
    static func getEnergyLevelForHourStatic(_ hour: Int) -> String {
        let timeSlots = ScheduleView._getEnergyTimeSlotsStatic()
        let closestSlot = timeSlots.min { abs($0.hour - hour) < abs($1.hour - hour) }
        return closestSlot?.level ?? "Medium"
    }

    static func getEnergyLevelScoreStatic(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    static func getActivityEnergyRequirementStatic(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 4.0
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        case .sleep: return 1.0
        }
    }

    private static func _getEnergyTimeSlotsStatic() -> [EnergyTimeSlot] {
        // Reuse getEnergyTimeSlots() by reconstructing slots for the current day
        // We will call the existing global helper via a new lightweight builder
        let calendar = Calendar.current
        let hours = Array(0..<24)
        return hours.map { hour in
            EnergyTimeSlot(
                hour: hour,
                level: getEnergyLevelLabelForHourStatic(hour),
                activity: "",
                icon: "bolt.fill",
                tcmPhase: "",
                description: ""
            )
        }
    }

    private static func getEnergyLevelLabelForHourStatic(_ hour: Int) -> String {
        // Simple mapping using existing periods (approximation)
        switch hour {
        case 6...10: return "High"
        case 11...14: return "Medium"
        case 15...18: return "Medium-High"
        case 19...21: return "Medium-Low"
        default: return "Low"
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter.string(from: date)
    }

    private func getSuggestedFocusBlocks() -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        var suggestions: [SuggestedFocusBlock] = []

        // Helper function to check for overlapping times
        func isOverlapping(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> Bool {
            return max(aStart, bStart) < min(aEnd, bEnd)
        }

        // Date-aware status function
        func statusFor(start: Date, duration: TimeInterval) -> SuggestionStatus {
            let end = start.addingTimeInterval(duration)
            let now = currentTime

            // Check if this exact suggestion has been scheduled by user
            let isExactMatch = focusBlockManager.focusBlocks.contains { block in
                let timeDifference = abs(block.startTime.timeIntervalSince(start))
                let durationDifference = abs(block.duration - duration)
                return timeDifference <= 900 && durationDifference <= 900 // 15 minutes tolerance for exact match
            }

            if isExactMatch {
                return now > end ? .finished : .scheduled
            }

            // Check for conflicts with other focus blocks on the same day
            for block in focusBlockManager.focusBlocks {
                // Only check conflicts for the same day
                if calendar.isDate(block.startTime, inSameDayAs: start) {
                    let bEnd = block.startTime.addingTimeInterval(block.duration)
                    if isOverlapping(start, end, block.startTime, bEnd) {
                        return .notAvailable // Conflict with another block
                    }
                }
            }

            // Check for conflicts with calendar events on the same day
            let dayEvents = calendarManager.todayEvents.filter { event in
                calendar.isDate(event.startDate, inSameDayAs: start)
            }

            for event in dayEvents {
                if isOverlapping(start, end, event.startDate, event.endDate) {
                    return .notAvailable
                }
            }

            // Past and not scheduled
            if now > end { return .finishedUnscheduled }
            if now > start && now < end { return .notAvailable }
            return .available
        }

        // Generate suggestions for today and tomorrow
        let today = currentTime
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime

        for (dayIndex, day) in [today, tomorrow].enumerated() {
            let dayName = dayIndex == 0 ? "Today" : "Tomorrow"

            // Optimized timing windows based on exact document specifications
            let deepWorkStart = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
            let secondaryWorkStart = calendar.date(bySettingHour: 10, minute: 30, second: 0, of: day) ?? day
            let nsdrStart = calendar.date(bySettingHour: 13, minute: 0, second: 0, of: day) ?? day
            let lightTasksStart = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: day) ?? day
            let exerciseStart = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: day) ?? day
            let learningStart = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: day) ?? day

            // Deep Work Block 1 (9:00-10:30 AM) - Most challenging cognitive tasks
            let deepWork = SuggestedFocusBlock(
                id: UUID(),
                title: "Deep Work Block 1",
                startTime: deepWorkStart,
                duration: 1.5 * 3600, // 1.5 hours
                tcmPhase: "Spleen Time",
                reason: "Most challenging cognitive tasks & strategic thinking - \(dayName)",
                status: statusFor(start: deepWorkStart, duration: 1.5 * 3600),
                activityType: .deepWork
            )

            // Secondary Work (10:30-12:00 PM) - Administrative tasks and planning
            let secondaryWork = SuggestedFocusBlock(
                id: UUID(),
                title: "Administrative & Planning",
                startTime: secondaryWorkStart,
                duration: 1.5 * 3600, // 1.5 hours
                tcmPhase: "Spleen Time",
                reason: "Administrative tasks, meetings & project management - \(dayName)",
                status: statusFor(start: secondaryWorkStart, duration: 1.5 * 3600),
                activityType: .administrative
            )

            // NSDR & Recovery (13:00-14:00 PM) - Non-Sleep Deep Rest
            let nsdrBlock = SuggestedFocusBlock(
                id: UUID(),
                title: "NSDR & Recovery",
                startTime: nsdrStart,
                duration: 1 * 3600, // 1 hour
                tcmPhase: "Small Intestine Time",
                reason: "10-20 min Non-Sleep Deep Rest during natural dip - \(dayName)",
                status: statusFor(start: nsdrStart, duration: 1 * 3600),
                activityType: .recovery
            )

            // Light Tasks (14:00-15:00 PM) - Email and communication
            let lightTasks = SuggestedFocusBlock(
                id: UUID(),
                title: "Light Tasks & Email",
                startTime: lightTasksStart,
                duration: 1 * 3600, // 1 hour
                tcmPhase: "Small Intestine Time",
                reason: "Email, communication & pre-exercise preparation - \(dayName)",
                status: statusFor(start: lightTasksStart, duration: 1 * 3600),
                activityType: .administrative
            )

            // Exercise Peak (15:00-17:00 PM) - Most intense physical activity
            let exerciseBlock = SuggestedFocusBlock(
                id: UUID(),
                title: "Exercise Peak",
                startTime: exerciseStart,
                duration: 2 * 3600, // 2 hours
                tcmPhase: "Bladder Time",
                reason: "Most intense physical activity - peak coordination & power - \(dayName)",
                status: statusFor(start: exerciseStart, duration: 2 * 3600),
                activityType: .physical
            )

            // Learning & Skills (17:00-18:30 PM) - Skill practice and study
            let learningBlock = SuggestedFocusBlock(
                id: UUID(),
                title: "Learning & Skills",
                startTime: learningStart,
                duration: 1.5 * 3600, // 1.5 hours
                tcmPhase: "Kidney Time",
                reason: "Skill practice, study & knowledge consolidation - \(dayName)",
                status: statusFor(start: learningStart, duration: 1.5 * 3600),
                activityType: .learning
            )

            suggestions.append(contentsOf: [deepWork, secondaryWork, nsdrBlock, lightTasks, exerciseBlock, learningBlock])
        }

        return suggestions
    }

    // Legacy function for backward compatibility - now generates for both days
    private func getSuggestedFocusBlocksForToday() -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: currentTime) ?? currentTime
        let fifteen = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: currentTime) ?? currentTime
        let nineteen = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: currentTime) ?? currentTime

        func isOverlapping(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> Bool {
            return max(aStart, bStart) < min(aEnd, bEnd)
        }

        func hasConflict(start: Date, duration: TimeInterval) -> Bool {
            let end = start.addingTimeInterval(duration)
            // Check user-scheduled focus blocks
            for block in focusBlockManager.focusBlocks {
                let bEnd = block.startTime.addingTimeInterval(block.duration)
                if isOverlapping(start, end, block.startTime, bEnd) { return true }
            }
            // Check calendar events for today (if any)
            for event in calendarManager.todayEvents {
                if isOverlapping(start, end, event.startDate, event.endDate) { return true }
            }
            return false
        }

        func statusFor(start: Date, duration: TimeInterval) -> SuggestionStatus {
            let end = start.addingTimeInterval(duration)
            let now = currentTime

            // Check if this exact suggestion has been scheduled by user
            let isExactMatch = focusBlockManager.focusBlocks.contains { block in
                let timeDifference = abs(block.startTime.timeIntervalSince(start))
                let durationDifference = abs(block.duration - duration)
                return timeDifference <= 900 && durationDifference <= 900 // 15 minutes tolerance for exact match
            }

            if isExactMatch {
                return now > end ? .finished : .scheduled
            }

            // Check for conflicts with other blocks
            for block in focusBlockManager.focusBlocks {
                let bEnd = block.startTime.addingTimeInterval(block.duration)
                if isOverlapping(start, end, block.startTime, bEnd) {
                    return .notAvailable // Conflict with another block
                }
            }
            // conflicts with calendar?
            for event in calendarManager.todayEvents {
                if isOverlapping(start, end, event.startDate, event.endDate) {
                    return .notAvailable
                }
            }
            // past and not scheduled
            if now > end { return .finishedUnscheduled }
            if now > start && now < end { return .notAvailable }
            return .available
        }

        let deepWork = SuggestedFocusBlock(
            id: UUID(),
            title: "Deep Work",
            startTime: nine,
            duration: 2 * 3600,
            tcmPhase: "Spleen Time",
            reason: "Peak mental clarity period",
            status: statusFor(start: nine, duration: 2 * 3600),
            activityType: .deepWork
        )

        let creative = SuggestedFocusBlock(
            id: UUID(),
            title: "Creative Session",
            startTime: fifteen,
            duration: 1.5 * 3600,
            tcmPhase: "Bladder Time",
            reason: "Optimal for focused thinking",
            status: statusFor(start: fifteen, duration: 1.5 * 3600),
            activityType: .learning
        )

        let review = SuggestedFocusBlock(
            id: UUID(),
            title: "Planning & Review",
            startTime: nineteen,
            duration: 1 * 3600,
            tcmPhase: "Pericardium Time",
            reason: "Good for reflection and planning",
            status: statusFor(start: nineteen, duration: 1 * 3600),
            activityType: .administrative
        )

        return [deepWork, creative, review]
    }

    // Filter suggestions to only show unscheduled ones
    private func getAvailableSuggestions(for day: Int = 0) -> [SuggestedFocusBlock] {
        let allSuggestions = getSuggestedFocusBlocks()
        let calendar = Calendar.current
        let targetDate = day == 0 ? currentTime : calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime

        return allSuggestions.filter { suggestion in
            // Filter by selected day
            guard calendar.isDate(suggestion.startTime, inSameDayAs: targetDate) else { return false }

            // Filter out finished unscheduled suggestions
            guard suggestion.status != .finishedUnscheduled else { return false }

            // Filter out past suggestions (already ended) - only for today
            if day == 0 {
                let endTime = suggestion.startTime.addingTimeInterval(suggestion.duration)
                guard endTime > currentTime else { return false }
            }

            // Filter out suggestions that are already exactly scheduled
            guard suggestion.status != .scheduled else { return false }

            // Filter out suggestions that are not available due to conflicts
            guard suggestion.status != .notAvailable else { return false }

            return true
        }
    }

    // Helper for choosing a near-term good suggestion (used by Advanced too)
    private func getBestNowSuggestion() -> SuggestedFocusBlock? {
        let now = Date()
        let candidates = getAvailableSuggestions(for: 0)
        // Choose the suggestion starting soonest after now, preferring higher energy compatibility
        return candidates
            .filter { $0.startTime >= now }
            .sorted { a, b in
                let aDelta = a.startTime.timeIntervalSince(now)
                let bDelta = b.startTime.timeIntervalSince(now)
                if abs(aDelta - bDelta) < 1800 { // within 30min, prefer higher performance
                    let aScore = estimateSuggestionPerformance(a)
                    let bScore = estimateSuggestionPerformance(b)
                    return aScore > bScore
                }
                return aDelta < bDelta
            }
            .first
    }

    private func estimateSuggestionPerformance(_ suggestion: SuggestedFocusBlock) -> Double {
        let hour = Calendar.current.component(.hour, from: suggestion.startTime)
        // Use personalized energy score if available, otherwise fall back to system score
        let energyScore = focusBlockManager.getPersonalizedEnergyScore(for: hour)
        let requirement = ScheduleView.getActivityEnergyRequirementStatic(suggestion.activityType)
        let diff = abs(energyScore - requirement)
        let comp = max(0.0, 1.0 - (diff / 5.0)) * 100.0
        return comp
    }

    // Simple Mode helpers removed

    // Filter out calendar events that are actually focus blocks created by our app
    private func getNonFocusBlockEvents() -> [EKEvent] {
        return calendarManager.todayEvents.filter { event in
            // Focus blocks created by our app have titles starting with "🎯"
            !event.title.hasPrefix("🎯")
        }
    }

    // Unified schedule combining calendar events and focus blocks
    private func getUnifiedSchedule() -> [ScheduleItem] {
        var items: [ScheduleItem] = []

        // Add calendar events (excluding focus blocks)
        for event in getNonFocusBlockEvents() {
            items.append(ScheduleItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title,
                startTime: event.startDate,
                endTime: event.endDate,
                type: .calendarEvent,
                icon: "calendar",
                isActive: currentTime >= event.startDate && currentTime <= event.endDate
            ))
        }

        // Add today's scheduled focus blocks
        let todaysFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, inSameDayAs: currentTime)
        }

        for block in todaysFocusBlocks {
            let endTime = block.startTime.addingTimeInterval(block.duration)
            let isActive = currentTime >= block.startTime && currentTime <= endTime

            items.append(ScheduleItem(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: endTime,
                type: .focusBlock,
                icon: getIconForFocusBlockType(block.type),
                isActive: isActive
            ))
        }

        // Sort by start time
        return items.sorted { $0.startTime < $1.startTime }
    }

    // Tomorrow's schedule combining calendar events and focus blocks
    private func getTomorrowSchedule() -> [ScheduleItem] {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
        var items: [ScheduleItem] = []

        // Add tomorrow's focus blocks
        let tomorrowsFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, inSameDayAs: tomorrow)
        }

        for block in tomorrowsFocusBlocks {
            let endTime = block.startTime.addingTimeInterval(block.duration)
            let isActive = false // Tomorrow's blocks are never active today

            items.append(ScheduleItem(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: endTime,
                type: .focusBlock,
                icon: getIconForFocusBlockType(block.type),
                isActive: isActive
            ))
        }

        // TODO: Add tomorrow's calendar events when we have access to future calendar data

        // Sort by start time
        return items.sorted { $0.startTime < $1.startTime }
    }
    // Conflict Detection System
    private func detectScheduleConflicts() -> [ScheduleConflict] {
        var conflicts: [ScheduleConflict] = []
        let todaysItems = getUnifiedSchedule()

        // Check for time overlaps
        for i in 0..<todaysItems.count {
            for j in (i+1)..<todaysItems.count {
                let item1 = todaysItems[i]
                let item2 = todaysItems[j]

                if isOverlapping(item1.startTime, item1.endTime, item2.startTime, item2.endTime) {
                    let conflict = ScheduleConflict(
                        id: UUID(),
                        type: .timeOverlap,
                        severity: .high,
                        items: [item1, item2],
                        suggestion: "You have overlapping events at \(DateFormatter.timeFormatter.string(from: item1.startTime))",
                        actions: [
                            ConflictAction(
                                id: UUID(),
                                title: "Reschedule",
                                type: .reschedule(item: item2),
                                impact: 80
                            ),
                            ConflictAction(
                                id: UUID(),
                                title: "Keep Both",
                                type: .ignore,
                                impact: -20
                            )
                        ]
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // Check energy mismatches ONLY for scheduled user focus blocks (not suggestions)
        let userFocusBlocks = todaysItems.filter { $0.type == .focusBlock }
        for item in userFocusBlocks {
            let hour = Calendar.current.component(.hour, from: item.startTime)
            let currentEnergyLevel = getEnergyLevelForHour(hour)
            let activityType = getActivityTypeFromTitle(item.title)
            let optimalEnergyLevel = activityType.optimalEnergyLevel

            // Only show energy mismatches for significant differences
            if !isEnergyLevelCompatible(current: currentEnergyLevel, optimal: optimalEnergyLevel) {
                let severity = getEnergyMismatchSeverity(current: currentEnergyLevel, optimal: optimalEnergyLevel)

                // Only show medium/high severity mismatches to reduce noise
                if severity != .low {
                    let optimalTimes = getOptimalTimeForActivity(activityType)
                    let conflict = ScheduleConflict(
                        id: UUID(),
                        type: .energyMismatch,
                        severity: severity,
                        items: [item],
                        suggestion: getSpecificEnergyMismatchSuggestion(for: item, activityType: activityType, currentTime: hour, allItems: todaysItems),
                        actions: getAvailableTimeActions(for: item, activityType: activityType, allItems: todaysItems)
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // One-time caffeine timing notification (limit to once per session)
        let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
        if !UserDefaults.standard.bool(forKey: todayKey) {
            if let caffeineWarning = getCaffeineTimingWarning() {
                let conflict = ScheduleConflict(
                    id: UUID(),
                    type: .energyMismatch,
                    severity: .low,
                    items: [],
                    suggestion: caffeineWarning,
                    actions: [
                        ConflictAction(
                            id: UUID(),
                            title: "Got it",
                            type: .ignore,
                            impact: 0
                        )
                    ]
                )
                conflicts.append(conflict)
            }
        }

        // Limit total conflicts to top 3 most important
        let sortedConflicts = conflicts.sorted { (a, b) in
            if a.severity != b.severity {
                let severityOrder: [ConflictSeverity] = [.high, .medium, .low]
                return severityOrder.firstIndex(of: a.severity)! < severityOrder.firstIndex(of: b.severity)!
            }
            return a.type == .timeOverlap // Prioritize overlaps
        }

        return Array(sortedConflicts.prefix(3))
    }

    // Helper functions for enhanced conflict detection
    private func isEnergyLevelCompatible(current: String, optimal: String) -> Bool {
        let energyValues = ["Very Low": 0.5, "Low": 1, "Medium-Low": 2, "Medium": 3, "Medium-High": 3.5, "High": 4]
        let currentValue = energyValues[current] ?? 3
        let optimalValue = energyValues[optimal] ?? 3

        // More strict compatibility: exact match or very close for high-energy activities
        if optimal == "High" {
            // Deep Work and Physical activities need High energy - be strict
            return abs(currentValue - optimalValue) <= 0.5
        } else {
            // Other activities allow 1 level difference
            return abs(currentValue - optimalValue) <= 1
        }
    }

    private func getEnergyMismatchSeverity(current: String, optimal: String) -> ConflictSeverity {
        let energyValues = ["Very Low": 0.5, "Low": 1, "Medium-Low": 2, "Medium": 3, "Medium-High": 3.5, "High": 4]
        let currentValue = energyValues[current] ?? 3
        let optimalValue = energyValues[optimal] ?? 3
        let difference = abs(currentValue - optimalValue)

        switch difference {
        case 3...4: return .high
        case 1.5...2.9: return .medium
        default: return .low
        }
    }

    private func getEnergyMismatchSuggestion(for activityType: ActivityType, currentTime: Int, optimalTimes: [Int]) -> String {
        let optimalTimeStrings = optimalTimes.map { String(format: "%02d:00", $0) }.joined(separator: " or ")

        switch activityType {
        case .deepWork:
            return "🧠 Deep Work performs best during peak energy hours (\(optimalTimeStrings)) for maximum cognitive performance"
        case .physical:
            return "💪 Physical training is most effective during afternoon energy peak (\(optimalTimeStrings)) when coordination and power are optimal"
        case .learning:
            return "📚 Learning and skill development benefit from enhanced memory function (\(optimalTimeStrings))"
        case .recovery:
            return "🌿 Recovery activities align perfectly with natural energy dips (\(optimalTimeStrings))"
        default:
            return "⚡ Consider timing this activity during optimal energy windows (\(optimalTimeStrings))"
        }
    }

    private func getEnergyMismatchActions(for suggestion: SuggestedFocusBlock, optimalTimes: [Int]) -> [ConflictAction] {
        var actions: [ConflictAction] = []

        // Add specific time suggestions
        for optimalTime in optimalTimes.prefix(2) { // Limit to first 2 suggestions
            actions.append(ConflictAction(
                id: UUID(),
                title: "Move to \(String(format: "%02d:00", optimalTime))",
                type: .reschedule(item: ScheduleItem(
                    id: suggestion.id.uuidString,
                    title: suggestion.title,
                    startTime: suggestion.startTime,
                    endTime: suggestion.startTime.addingTimeInterval(suggestion.duration),
                    type: .focusBlock,
                    icon: suggestion.activityType.icon,
                    isActive: false
                )),
                impact: 70
            ))
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    private func getEnergyMismatchActionsForItem(for item: ScheduleItem, optimalTimes: [Int]) -> [ConflictAction] {
        var actions: [ConflictAction] = []

        // Add specific time suggestions
        for optimalTime in optimalTimes.prefix(2) { // Limit to first 2 suggestions
            actions.append(ConflictAction(
                id: UUID(),
                title: "Move to \(String(format: "%02d:00", optimalTime))",
                type: .reschedule(item: item),
                impact: 70
            ))
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    private func getSpecificEnergyMismatchSuggestion(for item: ScheduleItem, activityType: ActivityType, currentTime: Int, allItems: [ScheduleItem]) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short
        let itemTime = timeFormatter.string(from: item.startTime)

        switch activityType {
        case .deepWork:
            return "🧠 Deep Work at \(itemTime) is during low energy time. Move to peak energy hours for maximum cognitive performance."
        case .physical:
            return "💪 Physical training at \(itemTime) is during suboptimal energy time. Move to afternoon energy peak for better performance."
        case .learning:
            return "📚 Learning at \(itemTime) doesn't align with memory enhancement windows. Consider moving for better retention."
        default:
            return "⚡ Activity at \(itemTime) could be optimized by moving to a better energy window."
        }
    }

    private func getAvailableTimeActions(for item: ScheduleItem, activityType: ActivityType, allItems: [ScheduleItem]) -> [ConflictAction] {
        var actions: [ConflictAction] = []
        let optimalTimes = getOptimalTimeForActivity(activityType)

        // Find available time slots by checking conflicts
        let availableTimes = optimalTimes.filter { hour in
            let calendar = Calendar.current
            guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return false }
            let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

            // Check if this time conflicts with other items (excluding the current item)
            for otherItem in allItems {
                if otherItem.id != item.id {
                    if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                        return false
                    }
                }
            }
            return true
        }

        // Add specific time suggestions for available slots
        for availableTime in availableTimes.prefix(2) {
            actions.append(ConflictAction(
                id: UUID(),
                title: "Move to \(String(format: "%02d:00", availableTime))",
                type: .reschedule(item: item),
                impact: 70
            ))
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    private func getActivityTypeFromTitle(_ title: String) -> ActivityType {
        let titleLower = title.lowercased()

        if titleLower.contains("deep work") || titleLower.contains("creative") || titleLower.contains("focus") {
            return .deepWork
        } else if titleLower.contains("exercise") || titleLower.contains("workout") || titleLower.contains("physical") {
            return .physical
        } else if titleLower.contains("learn") || titleLower.contains("study") || titleLower.contains("skill") {
            return .learning
        } else if titleLower.contains("meeting") || titleLower.contains("social") || titleLower.contains("family") {
            return .social
        } else if titleLower.contains("admin") || titleLower.contains("planning") || titleLower.contains("email") {
            return .administrative
        } else if titleLower.contains("meal") || titleLower.contains("breakfast") || titleLower.contains("lunch") || titleLower.contains("dinner") {
            return .meal
        } else if titleLower.contains("rest") || titleLower.contains("recover") || titleLower.contains("meditation") {
            return .recovery
        } else {
            return .administrative // Default fallback
        }
    }

    private func isOverlapping(_ start1: Date, _ end1: Date, _ start2: Date, _ end2: Date) -> Bool {
        return max(start1, start2) < min(end1, end2)
    }

    private func handleConflictResolution(_ action: ConflictAction) {
        switch action.type {
        case .reschedule(let item):
            // Actually reschedule the focus block if it exists
            if item.type == .focusBlock, let uuid = UUID(uuidString: item.id) {
                // Extract target hour from action title (e.g., "Move to 15:00")
                if let targetHour = extractTargetHour(from: action.title) {
                    rescheduleUserFocusBlock(uuid: uuid, to: targetHour)
                    HapticManager.shared.notification(type: .success)

                    // Mark caffeine warning as shown to avoid re-showing
                    let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
                    UserDefaults.standard.set(true, forKey: todayKey)
                } else {
                    HapticManager.shared.impact(style: .light)
                }
            } else {
                HapticManager.shared.impact(style: .light)
            }
        case .changeType:
            HapticManager.shared.notification(type: .success)
        case .ignore:
            HapticManager.shared.impact(style: .light)

            // Mark caffeine warning as shown if user dismissed it
            if action.title == "Got it" {
                let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
                UserDefaults.standard.set(true, forKey: todayKey)
            }
        }
    }

    private func extractTargetHour(from actionTitle: String) -> Int? {
        let pattern = "Move to (\\d{2}):"
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: actionTitle, range: NSRange(actionTitle.startIndex..., in: actionTitle)),
           let hourRange = Range(match.range(at: 1), in: actionTitle) {
            return Int(actionTitle[hourRange])
        }
        return nil
    }

    private func rescheduleUserFocusBlock(uuid: UUID, to targetHour: Int) {
        // Find the focus block and update its time
        if let existingBlock = focusBlockManager.focusBlocks.first(where: { $0.id == uuid }) {
            let calendar = Calendar.current

            // Create new start time for today at target hour
            if let newStartTime = calendar.date(bySettingHour: targetHour, minute: 0, second: 0, of: currentTime) {

                // Create updated block with same ID but new start time
                let updatedBlock = FocusBlockManager.FocusBlock(copying: existingBlock, newStartTime: newStartTime)

                // Use the existing update method
                focusBlockManager.updateFocusBlock(updatedBlock)
            }
        }
    }

    private func getIconForFocusBlockType(_ type: FocusBlockManager.FocusBlockType) -> String {
        switch type {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .admin: return "doc.text.fill"
        case .meeting: return "person.2.fill"
        case .learning: return "book.fill"
        case .exercise: return "figure.run"
        }
    }

    private func getEnergyTimeSlots() -> [EnergyTimeSlot] {
        return [
            // Complete 24-hour coverage
            EnergyTimeSlot(
                hour: 0,
                level: "Very Low",
                activity: "Deep Sleep",
                icon: "bed.double.fill",
                tcmPhase: "Gallbladder",
                description: "Deep sleep regeneration and repair"
            ),
            EnergyTimeSlot(
                hour: 1,
                level: "Very Low",
                activity: "Liver Detox",
                icon: "drop.fill",
                tcmPhase: "Liver",
                description: "Primary detoxification and emotional processing"
            ),
            EnergyTimeSlot(
                hour: 2,
                level: "Very Low",
                activity: "Deep Rest",
                icon: "moon.zzz.fill",
                tcmPhase: "Liver",
                description: "Continued liver detoxification"
            ),
            EnergyTimeSlot(
                hour: 3,
                level: "Low",
                activity: "Lung Function",
                icon: "lungs.fill",
                tcmPhase: "Lung",
                description: "Immune function and respiratory regulation"
            ),
            EnergyTimeSlot(
                hour: 4,
                level: "Low",
                activity: "Early Rest",
                icon: "moon.fill",
                tcmPhase: "Lung",
                description: "Final restoration cycles before temperature minimum"
            ),
            EnergyTimeSlot(
                hour: 5,
                level: "Low",
                activity: "Pre-Dawn",
                icon: "sunrise.fill",
                tcmPhase: "Large Intestine",
                description: "Body temperature minimum, pre-awakening"
            ),
            EnergyTimeSlot(
                hour: 6,
                level: "Medium-Low",
                activity: "Wake & Morning Light",
                icon: "sun.and.horizon.fill",
                tcmPhase: "Large Intestine",
                description: "10-30 min outdoor light exposure immediately"
            ),
            EnergyTimeSlot(
                hour: 7,
                level: "Medium",
                activity: "Morning Movement",
                icon: "figure.walk",
                tcmPhase: "Large Intestine",
                description: "Gentle movement, stretching, breathing exercises"
            ),
            EnergyTimeSlot(
                hour: 8,
                level: "Medium",
                activity: "Substantial Breakfast",
                icon: "fork.knife",
                tcmPhase: "Stomach",
                description: "Largest meal (30-40% calories) + first caffeine"
            ),
            EnergyTimeSlot(
                hour: 9,
                level: "High",
                activity: "Deep Work Block 1",
                icon: "brain.head.profile",
                tcmPhase: "Spleen",
                description: "Most challenging cognitive tasks"
            ),
            EnergyTimeSlot(
                hour: 10,
                level: "High",
                activity: "Deep Work Block 2",
                icon: "brain.head.profile",
                tcmPhase: "Spleen",
                description: "Continued peak cognitive performance"
            ),
            EnergyTimeSlot(
                hour: 11,
                level: "High",
                activity: "Secondary Work",
                icon: "doc.text",
                tcmPhase: "Spleen",
                description: "Administrative tasks and planning"
            ),
            EnergyTimeSlot(
                hour: 12,
                level: "Medium-High",
                activity: "Lunch & Social",
                icon: "heart.fill",
                tcmPhase: "Heart",
                description: "Moderate meal (20-30% calories) + social connection"
            ),
            EnergyTimeSlot(
                hour: 13,
                level: "Medium-Low",
                activity: "NSDR & Rest",
                icon: "leaf",
                tcmPhase: "Small Intestine",
                description: "10-20 min Non-Sleep Deep Rest"
            ),
            EnergyTimeSlot(
                hour: 14,
                level: "Medium",
                activity: "Light Tasks",
                icon: "envelope",
                tcmPhase: "Small Intestine",
                description: "Email, communication, pre-exercise prep"
            ),
            EnergyTimeSlot(
                hour: 15,
                level: "High",
                activity: "Exercise Peak",
                icon: "figure.run",
                tcmPhase: "Bladder",
                description: "Most intense physical activity"
            ),
            EnergyTimeSlot(
                hour: 16,
                level: "High",
                activity: "Physical Training",
                icon: "dumbbell.fill",
                tcmPhase: "Bladder",
                description: "Continued exercise and physical activities"
            ),
            EnergyTimeSlot(
                hour: 17,
                level: "Medium-High",
                activity: "Learning & Skills",
                icon: "graduationcap.fill",
                tcmPhase: "Kidney",
                description: "Skill practice and knowledge consolidation"
            ),
            EnergyTimeSlot(
                hour: 18,
                level: "Medium",
                activity: "Light Dinner",
                icon: "fork.knife",
                tcmPhase: "Kidney",
                description: "Lightest meal (20-25% calories) - optimal dinner timing"
            ),
            EnergyTimeSlot(
                hour: 19,
                level: "Medium-Low",
                activity: "Family & Relaxation",
                icon: "person.2",
                tcmPhase: "Pericardium",
                description: "Social connection and light activities begin"
            ),
            EnergyTimeSlot(
                hour: 20,
                level: "Medium-Low",
                activity: "Light Activities",
                icon: "book",
                tcmPhase: "Pericardium",
                description: "Reading, gentle conversation, avoid work tasks"
            ),
            EnergyTimeSlot(
                hour: 21,
                level: "Low",
                activity: "Sleep Preparation",
                icon: "moon.fill",
                tcmPhase: "Triple Heater",
                description: "Dim lights, avoid screens, wind-down routine"
            ),
            EnergyTimeSlot(
                hour: 22,
                level: "Very Low",
                activity: "Final Wind-Down",
                icon: "bed.double",
                tcmPhase: "Triple Heater",
                description: "Complete darkness prep, no stimulation, in bed by 23:00"
            ),
            EnergyTimeSlot(
                hour: 23,
                level: "Very Low",
                activity: "Sleep Time",
                icon: "zzz",
                tcmPhase: "Gallbladder",
                description: "In bed, entering deep sleep cycles"
            )
        ]
    }

    private func isCurrentHour(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }

    private func isCurrentMealTime(_ startHour: Int, _ startMinute: Int, _ endHour: Int, _ endMinute: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    // MARK: - Activity Optimization Functions

    private func getOptimalTimeForActivity(_ activityType: ActivityType) -> [Int] {
        switch activityType {
        case .deepWork:
            return [9, 10] // 9:00-10:30 AM peak
        case .administrative:
            return [10, 11] // 10:30-12:00 PM sustained energy
        case .physical:
            return [15, 16] // 15:00-16:30 PM exercise peak
        case .social:
            return [12, 19] // 12:00 PM lunch, 19:00 PM family time
        case .learning:
            return [17, 18] // 17:00-18:30 PM memory enhancement
        case .recovery:
            return [13, 14] // 13:00-14:00 PM natural dip
        case .meal:
            return [7, 8, 12, 18, 19] // Optimal eating windows
        case .sleep:
            return [21, 22, 23] // Sleep preparation
        }
    }

    private func getEnergyLevelForHour(_ hour: Int) -> String {
        let timeSlots = getEnergyTimeSlots()

        // Find the closest time slot
        let closestSlot = timeSlots.min { abs($0.hour - hour) < abs($1.hour - hour) }

        return closestSlot?.level ?? "Medium"
    }

    private func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        let optimalHours = getOptimalTimeForActivity(activityType)
        return optimalHours.contains(hour) || optimalHours.contains(hour - 1) // Allow 1-hour window
    }

    private func getEnergyMismatchWarning(for activityType: ActivityType, at hour: Int) -> String? {
        let currentEnergyLevel = getEnergyLevelForHour(hour)
        let optimalEnergyLevel = activityType.optimalEnergyLevel

        if currentEnergyLevel != optimalEnergyLevel {
            let optimalTimes = getOptimalTimeForActivity(activityType)
            let timeStrings = optimalTimes.map { "\($0):00" }.joined(separator: " or ")

            switch activityType {
            case .deepWork:
                return "⚠️ Deep work is most effective during peak energy hours (\(timeStrings))"
            case .physical:
                return "⚠️ Exercise performs best during afternoon energy peak (\(timeStrings))"
            case .recovery:
                return "ℹ️ Recovery activities align well with natural energy dips (\(timeStrings))"
            case .meal:
                return "🍽️ Consider timing meals during optimal digestive windows (\(timeStrings))"
            case .sleep:
                return "💤 Sleep preparation works best during evening wind-down (\(timeStrings))"
            default:
                return nil
            }
        }

        return nil
    }

    // MARK: - Meal Timing Functions

    private func getMealTimingSuggestions() -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        var mealSuggestions: [SuggestedFocusBlock] = []

        // Generate for today and tomorrow
        for (dayIndex, day) in [currentTime, calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime].enumerated() {
            let dayName = dayIndex == 0 ? "Today" : "Tomorrow"

            // Substantial Breakfast (7:30-8:30 AM) - 30-40% daily calories
            let breakfastStart = calendar.date(bySettingHour: 7, minute: 30, second: 0, of: day) ?? day
            let breakfast = SuggestedFocusBlock(
                id: UUID(),
                title: "Substantial Breakfast",
                startTime: breakfastStart,
                duration: 1 * 3600, // 1 hour
                tcmPhase: "Stomach Time",
                reason: "Peak digestive fire - largest meal (30-40% calories) - \(dayName)",
                status: .available, // Meals are generally always available
                activityType: .meal
            )

            // Moderate Lunch (12:00-13:00 PM) - 20-30% daily calories
            let lunchStart = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
            let lunch = SuggestedFocusBlock(
                id: UUID(),
                title: "Moderate Lunch",
                startTime: lunchStart,
                duration: 1 * 3600, // 1 hour
                tcmPhase: "Heart Time",
                reason: "Social connection optimal - moderate meal (20-30% calories) - \(dayName)",
                status: .available,
                activityType: .meal
            )

            // Light Dinner (18:30-19:30 PM) - 20-25% daily calories
            let dinnerStart = calendar.date(bySettingHour: 18, minute: 30, second: 0, of: day) ?? day
            let dinner = SuggestedFocusBlock(
                id: UUID(),
                title: "Light Dinner",
                startTime: dinnerStart,
                duration: 1 * 3600, // 1 hour
                tcmPhase: "Kidney Time",
                reason: "Early evening transition - lightest meal (20-25% calories) - \(dayName)",
                status: .available,
                activityType: .meal
            )

            mealSuggestions.append(contentsOf: [breakfast, lunch, dinner])
        }

        return mealSuggestions
    }

    private func getCaffeineTimingWarning() -> String? {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        // Check if it's before 7:30 AM
        if currentHour < 7 || (currentHour == 7 && currentMinute < 30) {
            return "☕ Wait until 7:30 AM for optimal caffeine timing"
        }

        // Check if it's after 2:00 PM (avoid late caffeine)
        if currentHour >= 14 {
            return "⚠️ Avoid caffeine after 2:00 PM to protect sleep quality"
        }

        return nil
    }

    private func getMealConflictWarning(for focusBlock: SuggestedFocusBlock) -> String? {
        let calendar = Calendar.current
        let blockHour = calendar.component(.hour, from: focusBlock.startTime)
        let blockEnd = focusBlock.startTime.addingTimeInterval(focusBlock.duration)
        let blockEndHour = calendar.component(.hour, from: blockEnd)

        // Check for conflicts with optimal meal times
        let mealTimes = [(7, 8, "breakfast"), (12, 13, "lunch"), (18, 19, "dinner")]

        for (mealStart, mealEnd, mealName) in mealTimes {
            // Check if focus block overlaps with meal time
            if (blockHour >= mealStart && blockHour < mealEnd) ||
               (blockEndHour > mealStart && blockEndHour <= mealEnd) ||
               (blockHour < mealStart && blockEndHour > mealEnd) {

                // Allow meal activities during meal times
                if focusBlock.activityType == .meal {
                    return nil
                }

                return "🍽️ This overlaps with optimal \(mealName) time (\(mealStart):00-\(mealEnd):00). Consider meal timing."
            }
        }

        return nil
    }
    // MARK: - Circadian Rhythm Alerts & Proactive Suggestions

    private func getCircadianAlerts() -> [CircadianAlert] {
        var alerts: [CircadianAlert] = []
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        // Morning Light Alert (5:30-7:00 AM)
        if currentHour >= 5 && currentHour < 7 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .morningLight,
                priority: .high,
                title: "☀️ Morning Light Exposure",
                message: "Get 10-30 minutes of outdoor light to optimize your circadian rhythm",
                actionTitle: "Got it",
                timeWindow: "5:30-7:00 AM",
                tcmContext: "Large Intestine time - natural awakening and elimination"
            ))
        }

        // Caffeine Delay Warning (Before 7:30 AM)
        if currentHour < 7 || (currentHour == 7 && currentMinute < 30) {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .caffeineDelay,
                priority: .medium,
                title: "☕ Hold off on Caffeine",
                message: "Wait until 7:30 AM for optimal caffeine timing to avoid cortisol interference",
                actionTitle: "Remind me at 7:30",
                timeWindow: "Wait until 7:30 AM",
                tcmContext: "Allow natural cortisol peak to occur uninterrupted"
            ))
        }

        // NSDR Suggestion (1:00-2:00 PM)
        if currentHour == 13 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .nsdr,
                priority: .medium,
                title: "🧘‍♂️ NSDR Time",
                message: "Perfect time for 10-20 minutes of Non-Sleep Deep Rest to recharge",
                actionTitle: "Start NSDR",
                timeWindow: "1:00-2:00 PM",
                tcmContext: "Small Intestine time - natural energy dip for restoration"
            ))
        }

        // Exercise Peak Alert (3:00-5:00 PM)
        if currentHour >= 15 && currentHour < 17 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .exercisePeak,
                priority: .high,
                title: "💪 Peak Exercise Window",
                message: "Your body temperature and coordination are at their peak for physical activity",
                actionTitle: "Schedule workout",
                timeWindow: "3:00-5:00 PM",
                tcmContext: "Bladder time - peak metabolic activity and power output"
            ))
        }

        // Light Reduction Warning (After 7:00 PM)
        if currentHour >= 19 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .lightReduction,
                priority: .medium,
                title: "🔅 Reduce Light Exposure",
                message: "Begin dimming lights and reducing screen time to prepare for quality sleep",
                actionTitle: "Dim lights",
                timeWindow: "After 7:00 PM",
                tcmContext: "Pericardium time - emotional regulation and protection begins"
            ))
        }

        // Sleep Preparation Alert (9:00-10:00 PM)
        if currentHour >= 21 && currentHour < 22 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .sleepPrep,
                priority: .high,
                title: "💤 Sleep Preparation Time",
                message: "Create complete darkness, avoid stimulating activities, and begin wind-down routine",
                actionTitle: "Start wind-down",
                timeWindow: "9:00-10:00 PM",
                tcmContext: "Triple Heater time - system regulation for restorative sleep"
            ))
        }

        // Late Eating Warning (After 7:30 PM)
        if currentHour >= 19 && currentMinute >= 30 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .lateEating,
                priority: .low,
                title: "🍽️ Late Eating Alert",
                message: "Avoid eating after 7:30 PM to optimize digestion and sleep quality",
                actionTitle: "Understood",
                timeWindow: "Complete eating by 7:30 PM",
                tcmContext: "Allow digestive system to rest and prepare for sleep"
            ))
        }

        return alerts
    }

    private func getProactiveScheduleSuggestions() -> [String] {
        var suggestions: [String] = []
        let currentHour = Calendar.current.component(.hour, from: currentTime)

        switch currentHour {
        case 6...8:
            suggestions.append("🌅 Perfect time for your substantial breakfast (30-40% of daily calories)")
            suggestions.append("💧 Hydrate with 16-32oz of warm water")
        case 9...10:
            suggestions.append("🧠 Peak mental clarity window - tackle your most challenging cognitive tasks")
            suggestions.append("🎯 Schedule important decisions and strategic thinking")
        case 11...12:
            suggestions.append("🤝 Ideal for collaborative work and meetings")
            suggestions.append("📊 Administrative tasks and project planning")
        case 12...13:
            suggestions.append("🍽️ Social lunch time - moderate meal (20-30% of daily calories)")
            suggestions.append("💬 Great for networking and team building")
        case 13...14:
            suggestions.append("🧘‍♂️ Natural energy dip - perfect for NSDR or light meditation")
            suggestions.append("📚 Light reading or quiet activities")
        case 15...16:
            suggestions.append("🏃‍♂️ Peak exercise window - your coordination and power are at their highest")
            suggestions.append("💪 Ideal for cardio, strength training, or sports")
        case 17...18:
            suggestions.append("📖 Enhanced memory and willpower - great for learning new skills")
            suggestions.append("🎓 Study sessions or training programs")
        case 19...20:
            suggestions.append("👨‍👩‍👧‍👦 Family time and social connection")
            suggestions.append("🍽️ Light dinner (20-25% of daily calories)")
        case 21...22:
            suggestions.append("📱 Time to put away screens and dim all lights")
            suggestions.append("📖 Light reading, meditation, or journaling")
        default:
            break
        }

        return suggestions
    }
}

struct CircadianAlert {
    let id: UUID
    let type: CircadianAlertType
    let priority: CircadianAlertPriority
    let title: String
    let message: String
    let actionTitle: String
    let timeWindow: String
    let tcmContext: String
}

enum CircadianAlertType {
    case morningLight
    case caffeineDelay
    case nsdr
    case exercisePeak
    case lightReduction
    case sleepPrep
    case lateEating
}

enum CircadianAlertPriority {
    case high
    case medium
    case low

    var color: Color {
        switch self {
        case .high: return .red
        case .medium: return .orange
        case .low: return .blue
        }
    }
}

enum SuggestionStatus {
    case available
    case scheduled
    case finished        // scheduled block that has finished
    case notAvailable    // conflicts or currently occupied by something else
    case finishedUnscheduled // past suggestion that was never scheduled
}

enum ActivityType {
    case deepWork        // Cognitive challenges, creative work, important decisions
    case administrative  // Email, planning, organizational tasks
    case physical        // Exercise, movement, sports activities
    case social          // Meetings, collaboration, family time
    case learning        // Skill practice, study, knowledge consolidation
    case recovery        // NSDR, meditation, light activities
    case meal            // Eating periods
    case sleep           // Rest and sleep preparation

    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .administrative: return "doc.text"
        case .physical: return "figure.run"
        case .social: return "person.2"
        case .learning: return "graduationcap"
        case .recovery: return "leaf"
        case .meal: return "fork.knife"
        case .sleep: return "bed.double"
        }
    }

    var optimalEnergyLevel: String {
        switch self {
        case .deepWork: return "High"
        case .administrative: return "Medium"
        case .physical: return "High"
        case .social: return "High"
        case .learning: return "Medium"
        case .recovery: return "Medium-Low"
        case .meal: return "Medium"
        case .sleep: return "Low"
        }
    }
}

struct SuggestedFocusBlock {
    let id: UUID
    let title: String
    let startTime: Date
    let duration: TimeInterval
    let tcmPhase: String
    let reason: String
    let status: SuggestionStatus
    let activityType: ActivityType
}

struct EnergyTimeSlot {
    let hour: Int
    let level: String
    let activity: String
    let icon: String
    let tcmPhase: String
    let description: String
}

struct ScheduleItem {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let type: ScheduleItemType
    let icon: String
    let isActive: Bool
}

enum ScheduleItemType {
    case calendarEvent
    case focusBlock
}

struct ScheduleConflict {
    let id: UUID
    let type: ConflictType
    let severity: ConflictSeverity
    let items: [ScheduleItem]
    let suggestion: String
    let actions: [ConflictAction]
}

enum ConflictType {
    case timeOverlap
    case energyMismatch
    case focusFragmentation

    var icon: String {
        switch self {
        case .timeOverlap: return "exclamationmark.triangle.fill"
        case .energyMismatch: return "battery.25"
        case .focusFragmentation: return "shuffle"
        }
    }

    var title: String {
        switch self {
        case .timeOverlap: return "Schedule Conflict"
        case .energyMismatch: return "Energy Mismatch"
        case .focusFragmentation: return "Too Many Switches"
        }
    }
}

enum ConflictSeverity {
    case low, medium, high

    var color: Color {
        switch self {
        case .low: return .blue
        case .medium: return .orange
        case .high: return .red
        }
    }
}

struct ConflictAction {
    let id: UUID
    let title: String
    let type: ConflictActionType
    let impact: Double // -100 to 100 (energy benefit)
}

enum ConflictActionType {
    case reschedule(item: ScheduleItem)
    case changeType
    case ignore
}

struct EventCardView: View {
    let event: EKEvent
    let currentTime: Date

    private var isActive: Bool {
        currentTime >= event.startDate && currentTime <= event.endDate
    }

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                VStack {
                    Text(event.startDate, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Rectangle()
                        .fill(isActive ? Color.primaryRed : Color.secondary)
                        .frame(width: 3, height: 40)
                        .cornerRadius(2)
                    Text(event.endDate, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title ?? "Untitled Event")
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    if let location = event.location, !location.isEmpty {
                        Label(location, systemImage: "location")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Text("\(formatDuration(event.endDate.timeIntervalSince(event.startDate)))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isActive {
                    Image(systemName: "play.circle.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title2)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

struct ScheduleItemView: View {
    let item: ScheduleItem
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.startTime, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 60, alignment: .leading)

                    Rectangle()
                        .fill(item.isActive ? Color.primaryRed : Color.secondary)
                        .frame(width: 3, height: 40)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: item.icon)
                                .foregroundColor(item.type == .focusBlock ? .primaryRed : .blue)
                                .font(.system(size: 16))

                            Text(item.title)
                                .font(.headline)
                                .foregroundColor(item.isActive ? .primaryRed : .primary)

                            Spacer()

                            if item.isActive {
                                Image(systemName: "play.circle.fill")
                                    .foregroundColor(.primaryRed)
                                    .font(.title2)
                            }
                        }

                        Text(formatDuration(item.endTime.timeIntervalSince(item.startTime)))
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(item.type == .focusBlock ? "Focus Block" : "Calendar Event")
                            .font(.caption2)
                            .foregroundColor(item.type == .focusBlock ? .primaryRed : .blue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((item.type == .focusBlock ? Color.primaryRed : Color.blue).opacity(0.1))
                            .cornerRadius(4)
                    }
                }

                Text("\(item.endTime, style: .time)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.leading, 63)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(item.isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
        .contextMenu {
            if item.type == .focusBlock {
                Button("Edit", systemImage: "pencil") {
                    showingEditSheet = true
                }

                Button("Delete", systemImage: "trash", role: .destructive) {
                    showingDeleteAlert = true
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            if let focusBlock = getFocusBlockFromId(item.id) {
                EditFocusBlockView(
                    focusBlockManager: focusBlockManager,
                    block: focusBlock,
                    todayEvents: []
                )
            }
        }
        .alert("Delete Focus Block", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                deleteFocusBlockFromSchedule(item.id)
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func getFocusBlockFromId(_ id: String) -> FocusBlockManager.FocusBlock? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return focusBlockManager.focusBlocks.first { $0.id == uuid }
    }

    private func deleteFocusBlockFromSchedule(_ id: String) {
        guard let uuid = UUID(uuidString: id) else { return }
        focusBlockManager.deleteFocusBlock(withId: uuid)
        HapticManager.shared.impact(style: .medium)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

struct ConflictAlertView: View {
    let conflict: ScheduleConflict
    let onResolve: (ConflictAction) -> Void

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: conflict.type.icon)
                        .foregroundColor(conflict.severity.color)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(conflict.type.title)
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(conflict.suggestion)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // Energy impact indicator
                    let bestAction = conflict.actions.max(by: { $0.impact < $1.impact })
                    if let action = bestAction, action.impact > 0 {
                        VStack {
                            Text("+\(Int(action.impact))")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.green)

                            Text("energy")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Action Buttons
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(conflict.actions, id: \.id) { action in
                            Button(action.title) {
                                onResolve(action)
                            }
                            .buttonStyle(.bordered)
                            .tint(action.impact > 0 ? .green : (action.impact < 0 ? .red : .blue))
                            .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 1)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(conflict.severity.color.opacity(0.3), lineWidth: 1)
        )
    }
}
struct FocusBlockCardView: View {
    let block: SuggestedFocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager

    private var isActive: Bool {
        let endTime = block.startTime.addingTimeInterval(block.duration)
        return currentTime >= block.startTime && currentTime <= endTime
    }

    private var isPast: Bool {
        let endTime = block.startTime.addingTimeInterval(block.duration)
        return currentTime > endTime
    }

    private var isUnavailable: Bool {
        switch block.status {
        case .notAvailable, .finished:
            return true
        default:
            return false
        }
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(block.title)
                            .font(.headline)
                            .foregroundColor(isActive ? .primaryRed : .primary)

                        Text(block.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        // Energy level pill
                        HStack(spacing: 6) {
                            Circle()
                                .fill(energyLevelColor)
                                .frame(width: 8, height: 8)
                            Text(energyLevelLabel)
                                .font(.caption2)
                                .foregroundColor(energyLevelColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(energyLevelColor.opacity(0.12))
                                .cornerRadius(8)
                        }

                        Text(block.startTime, style: .time)
                            .font(.headline)
                            .foregroundColor(isActive ? .primaryRed : .primary)

                        Text(formatDuration(block.duration))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Text(block.reason)
                    .font(.caption)
                    .foregroundColor(.secondary)

                HStack {
                    if isPast {
                        Label("Finished", systemImage: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundColor(.green)
                    } else if isActive {
                        Label("Active", systemImage: "play.circle.fill")
                            .font(.caption)
                            .foregroundColor(.primaryRed)
                    } else {
                        switch block.status {
                        case .scheduled:
                            Label("Scheduled", systemImage: "checkmark.circle")
                                .font(.caption)
                                .foregroundColor(.green)
                        case .notAvailable:
                            Label("Not available", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                        case .finished:
                            Label("Finished", systemImage: "checkmark.seal.fill")
                                .font(.caption)
                                .foregroundColor(.green)
                        case .finishedUnscheduled:
                            Label("Finished", systemImage: "checkmark.seal.fill")
                                .font(.caption)
                                .foregroundColor(.green)
                        case .available:
                            Label("Available", systemImage: "clock.circle")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()

                    if isActive {
                        Button("Start Focus") {
                            HapticManager.shared.impact(style: .light)
                            handleStartFocus(block)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else if !isPast && !isUnavailable {
                        Button("Add") {
                            HapticManager.shared.impact(style: .light)
                            handleAddSuggestion(block)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }
        }
        .opacity((isPast || block.status == .finished || block.status == .finishedUnscheduled) ? 0.6 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
    }

    private var energyLevelLabel: String {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        return ScheduleView.getEnergyLevelForHourStatic(hour)
    }

    private var energyLevelColor: Color {
        switch energyLevelLabel {
        case "High": return .green
        case "Medium-High": return Color(red: 0.0, green: 0.8, blue: 0.4)
        case "Medium": return .orange
        case "Medium-Low": return .yellow
        case "Low": return .blue
        case "Very Low": return .purple
        default: return .secondary
        }
    }

    private func handleStartFocus(_ block: SuggestedFocusBlock) {
        // Update block status to active and provide haptic feedback
        HapticManager.shared.notification(type: .success)

        // In a real app, this would:
        // 1. Start a focus session timer
        // 2. Send notification when focus period ends
        // 3. Track focus session data
        print("🎯 Starting focus session: \(block.title)")
    }

    private func handleSetReminder(_ block: SuggestedFocusBlock) {
        // Schedule a local notification reminder
        let content = UNMutableNotificationContent()
        content.title = "Focus Block Reminder"
        content.body = "Time for your \(block.title) focus session"
        content.sound = .default
        content.categoryIdentifier = "FOCUS_REMINDER"

        // Schedule reminder 5 minutes before the block starts
        let reminderTime = block.startTime.addingTimeInterval(-300) // 5 minutes before

        if reminderTime > Date() {
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: reminderTime.timeIntervalSinceNow,
                repeats: false
            )

            let request = UNNotificationRequest(
                identifier: "focus_reminder_\(block.id)",
                content: content,
                trigger: trigger
            )

            UNUserNotificationCenter.current().add(request) { error in
                DispatchQueue.main.async {
                    if error == nil {
                        HapticManager.shared.notification(type: .success)
                        print("📅 Reminder set for \(block.title) at \(reminderTime)")
                    } else {
                        HapticManager.shared.notification(type: .error)
                        print("❌ Failed to set reminder: \(error?.localizedDescription ?? "Unknown error")")
                    }
                }
            }
        } else {
            // Block starts too soon for a 5-minute reminder
            HapticManager.shared.notification(type: .warning)
            print("⚠️ Block starts too soon for a reminder")
        }
    }

    private func handleAddSuggestion(_ block: SuggestedFocusBlock) {
        // Convert suggested block to actual focus block
        let focusBlockType = mapSuggestionToFocusBlockType(block.title)

        let newFocusBlock = FocusBlockManager.FocusBlock(
            title: block.title,
            startTime: block.startTime,
            duration: block.duration,
            tcmPhase: block.tcmPhase,
            type: focusBlockType,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil
        )

        focusBlockManager.addFocusBlock(newFocusBlock)
        HapticManager.shared.notification(type: .success)
        print("✅ Added \(block.title) to schedule")
    }

    private func mapSuggestionToFocusBlockType(_ title: String) -> FocusBlockManager.FocusBlockType {
        switch title.lowercased() {
        case let title where title.contains("deep work"):
            return .deepWork
        case let title where title.contains("creative"):
            return .creative
        case let title where title.contains("planning"), let title where title.contains("review"), let title where title.contains("admin"):
            return .admin
        case let title where title.contains("learning"):
            return .learning
        case let title where title.contains("meeting"):
            return .meeting
        case let title where title.contains("exercise"):
            return .exercise
        default:
            return .deepWork
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

struct UserFocusBlockCardView: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var showingEditSheet = false

    private var isActive: Bool {
        let endTime = block.startTime.addingTimeInterval(block.duration)
        return currentTime >= block.startTime && currentTime <= endTime
    }

    private var isPast: Bool {
        let endTime = block.startTime.addingTimeInterval(block.duration)
        return currentTime > endTime
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: block.type.icon)
                                .foregroundColor(block.type.color)
                                .font(.caption)
                            Text(block.title)
                                .font(.headline)
                                .foregroundColor(isActive ? .primaryRed : .primary)
                        }

                        Text(block.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        // Energy badge for the block time
                        HStack(spacing: 6) {
                            Circle()
                                .fill(energyLevelColor)
                                .frame(width: 8, height: 8)
                            Text(energyLevelLabel)
                                .font(.caption2)
                                .foregroundColor(energyLevelColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(energyLevelColor.opacity(0.12))
                                .cornerRadius(8)
                        }

                        Text(block.startTime, style: .time)
                            .font(.headline)
                            .foregroundColor(isActive ? .primaryRed : .primary)

                        Text(formatDuration(block.duration))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                HStack {
                    if isPast {
                        Label("Completed", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.green)
                    } else if isActive {
                        Label("Active", systemImage: "play.circle.fill")
                            .font(.caption)
                            .foregroundColor(.primaryRed)
                    } else {
                        Label("Scheduled", systemImage: "clock")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if !isPast {
                        Button(action: { showingEditSheet = true }) {
                            Image(systemName: "pencil")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .opacity(isPast ? 0.6 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !isPast {
                Button("Delete") {
                    focusBlockManager.deleteFocusBlock(block)
                    HapticManager.shared.impact(style: .medium)
                }
                .tint(.red)

                Button("Edit") {
                    showingEditSheet = true
                }
                .tint(.blue)
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EditFocusBlockView(
                focusBlockManager: focusBlockManager,
                block: block,
                todayEvents: []
            )
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private var energyLevelLabel: String {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        return ScheduleView.getEnergyLevelForHourStatic(hour)
    }

    private var energyLevelColor: Color {
        switch energyLevelLabel {
        case "High": return .green
        case "Medium-High": return Color(red: 0.0, green: 0.8, blue: 0.4)
        case "Medium": return .orange
        case "Medium-Low": return .yellow
        case "Low": return .blue
        case "Very Low": return .purple
        default: return .secondary
        }
    }
}

struct EnergyTimeSlotView: View {
    let timeSlot: EnergyTimeSlot
    let isActive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: timeSlot.icon)
                .font(.title3)
                .foregroundColor(isActive ? .primaryRed : .secondary)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(timeSlot.hour):00")
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Spacer()

                    Text(timeSlot.level)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(energyLevelColor.opacity(0.2))
                        .foregroundColor(energyLevelColor)
                        .cornerRadius(8)
                }

                Text(timeSlot.activity)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(timeSlot.tcmPhase)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .italic()

                Text(timeSlot.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    private var energyLevelColor: Color {
        switch timeSlot.level {
        case "High": return .green
        case "Medium-High": return Color(red: 0.0, green: 0.8, blue: 0.4) // Light green
        case "Medium": return .orange
        case "Medium-Low": return .yellow
        case "Low": return .blue
        case "Very Low": return .purple
        default: return .secondary
        }
    }
}

struct MealTimingView: View {
    let time: String
    let title: String
    let calories: String
    let description: String
    let tcmPhase: String
    let icon: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(isActive ? .primaryRed : .secondary)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(time)
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Spacer()

                    Text(calories)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.2))
                        .foregroundColor(.orange)
                        .cornerRadius(6)
                }

                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(tcmPhase)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .italic()

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}

struct AddFocusBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var focusBlockManager: FocusBlockManager
    let todayEvents: [EKEvent]
    let now: Date

    @State private var selectedType: FocusBlockManager.FocusBlockType = .deepWork
    @State private var startDate: Date = Date()
    @State private var durationMinutes: Int = 90

    private let typeOptions = FocusBlockManager.FocusBlockType.allCases
    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))

    init(focusBlockManager: FocusBlockManager, todayEvents: [EKEvent], now: Date) {
        self.focusBlockManager = focusBlockManager
        self.todayEvents = todayEvents
        self.now = now
        let defaults = AddFocusBlockView.computeDefault(
            now: now,
            existingBlocks: focusBlockManager.focusBlocks,
            events: todayEvents
        )
        _selectedType = State(initialValue: defaults.type)
        _startDate = State(initialValue: defaults.start)
        _durationMinutes = State(initialValue: defaults.durationMinutes)
    }

    // Small subview to stabilize type-checking and show energy/performance preview
    private struct EnergyPerformancePreview: View {
        let hour: Int
        let score: Double
        var body: some View {
            HStack(spacing: 8) {
                Text("Energy:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(ScheduleView.getEnergyLevelForHourStatic(hour))
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(6)
                Spacer()
                HStack(spacing: 6) {
                    Text("Est. Perf:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    let color: Color = score >= 80 ? .green : (score >= 60 ? .orange : .red)
                    Text("\(Int(score))%")
                        .font(.caption)
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(color.opacity(0.12))
                        .cornerRadius(6)
                }
            }
        }
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Focus Type")) {
                    Picker("Type", selection: $selectedType) {
                        ForEach(typeOptions, id: \.self) { type in
                            HStack {
                                Image(systemName: type.icon)
                                    .foregroundColor(type.color)
                                Text(type.rawValue)
                            }
                            .tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section(header: Text("Start Time")) {
                    VStack(alignment: .leading, spacing: 6) {
                    DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                        let currentHour = Calendar.current.component(.hour, from: startDate)
                        let level = ScheduleView.getEnergyLevelForHourStatic(currentHour)
                        let energy = ScheduleView.getEnergyLevelScoreStatic(level)
                        // Inline convertToActivity logic
                        let activityType: ActivityType = {
                            switch selectedType {
                            case .deepWork, .creative: return .deepWork
                            case .admin: return .administrative
                            case .learning: return .learning
                            case .meeting: return .social
                            case .exercise: return .physical
                            }
                        }()
                        let req = ScheduleView.getActivityEnergyRequirementStatic(activityType)
                        let diff = abs(energy - req)
                        let currentScore = max(0.0, 1.0 - (diff / 5.0)) * 100.0
                        EnergyPerformancePreview(
                            hour: currentHour,
                            score: currentScore
                        )
                    }
                }

                Section(header: Text("Duration")) {
                    Picker("Minutes", selection: $durationMinutes) {
                        ForEach(durationOptions, id: \.self) { minutes in
                            Text("\(minutes) min")
                        }
                    }
                }

                if hasConflict {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Schedule Conflict Detected")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.orange)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                if hasConflict && focusBlockManager.focusBlocks.contains(where: { block in
                                    let endTime = startDate.addingTimeInterval(TimeInterval(durationMinutes * 60))
                                    let overlapStart = max(startDate, block.startTime)
                                    let overlapEnd = min(endTime, block.endTime)
                                    return Calendar.current.isDate(startDate, inSameDayAs: block.startTime) && overlapStart < overlapEnd
                                }) {
                                    HStack {
                                        Image(systemName: "target")
                                            .foregroundColor(.secondary)
                                            .font(.caption2)
                                        Text("Overlaps with existing focus block")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                if hasConflict && focusBlockManager.calendarManager?.hasCalendarConflict(startTime: startDate, duration: TimeInterval(durationMinutes * 60)) == true {
                                    HStack {
                                        Image(systemName: "calendar")
                                            .foregroundColor(.secondary)
                                            .font(.caption2)
                                        Text("Overlaps with calendar event")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    // Calendar sync status
                    HStack {
                        Image(systemName: UserDefaults.standard.bool(forKey: "calendarSyncEnabled") ? "calendar.badge.checkmark" : "calendar.badge.minus")
                            .foregroundColor(UserDefaults.standard.bool(forKey: "calendarSyncEnabled") ? .green : .secondary)

                        Text(UserDefaults.standard.bool(forKey: "calendarSyncEnabled") ? "Will sync to calendar" : "Won't sync to calendar")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Spacer()
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    HStack {
                        Spacer()
                        Button("Add Focus Block") {
                            let durationSeconds = TimeInterval(durationMinutes * 60)
                            let tcmRecommendation = focusBlockManager.getTCMRecommendation(for: startDate)

                            let newBlock = FocusBlockManager.FocusBlock(
                                title: selectedType.rawValue,
                                startTime: startDate,
                                duration: durationSeconds,
                                tcmPhase: tcmRecommendation,
                                type: selectedType,
                                eventIdentifier: nil,
                                reminderOffsetMinutes: nil
                            )

                            focusBlockManager.addFocusBlock(newBlock)
                            HapticManager.shared.impact(style: .medium)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(hasConflict)
                        Spacer()
                    }
                }
            }
            .navigationTitle("Add Focus Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var hasConflict: Bool {
        let durationSeconds = TimeInterval(durationMinutes * 60)
        return focusBlockManager.hasConflict(startTime: startDate, duration: durationSeconds)
    }

    private func tcmPhase(for hour: Int) -> String {
        switch hour {
        case 9..<11: return "Spleen Time"
        case 11..<13: return "Heart Time"
        case 13..<15: return "Small Intestine Time"
        case 15..<17: return "Bladder Time"
        case 19..<21: return "Pericardium Time"
        default: return "Focus Window"
        }
    }

    private struct DefaultFocus {
        let type: FocusBlockManager.FocusBlockType
        let start: Date
        let durationMinutes: Int
    }

    private static func computeDefault(now: Date, existingBlocks: [FocusBlockManager.FocusBlock], events: [EKEvent]) -> DefaultFocus {
        let calendar = Calendar.current
        let today = now
        let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: today) ?? now
        let fifteen = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: today) ?? now
        let nineteen = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: today) ?? now

        let candidates: [DefaultFocus] = [
            DefaultFocus(type: .deepWork, start: nine, durationMinutes: 120),
            DefaultFocus(type: .creative, start: fifteen, durationMinutes: 90),
            DefaultFocus(type: .admin, start: nineteen, durationMinutes: 60)
        ]

        func overlaps(_ start: Date, _ durationMinutes: Int) -> Bool {
            let end = start.addingTimeInterval(TimeInterval(durationMinutes * 60))
            for block in existingBlocks {
                let bEnd = block.startTime.addingTimeInterval(block.duration)
                if max(start, block.startTime) < min(end, bEnd) { return true }
            }
            for ev in events {
                if max(start, ev.startDate) < min(end, ev.endDate) { return true }
            }
            return false
        }

        let futureCandidates = candidates.filter { candidate in
            candidate.start > now
        }
        for candidate in futureCandidates {
            if !overlaps(candidate.start, candidate.durationMinutes) {
                return candidate
            }
        }

        // If all have passed today, default to tomorrow 9:00
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let nextMorning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? now
        return DefaultFocus(type: .deepWork, start: nextMorning, durationMinutes: 120)
    }
}
// MARK: - Simple Add/Edit Focus Block Sheet
struct SimpleAddEditFocusBlockSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var focusBlockManager: FocusBlockManager
    let now: Date

    // Activity, Time, Duration
    @State private var selectedType: FocusBlockManager.FocusBlockType = .deepWork
    @State private var startDate: Date
    @State private var durationMinutes: Int = 60

    init(focusBlockManager: FocusBlockManager, now: Date) {
        self.focusBlockManager = focusBlockManager
        self.now = now
        // Default start: best today for deep work or next 30 minutes
        let calendar = Calendar.current
        let minute = calendar.component(.minute, from: now)
        let roundedMinute = minute < 30 ? 30 : 0
        let defaultStart = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute, second: 0, of: now) ?? now
        _startDate = State(initialValue: defaultStart)
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Activity row with three top picks
                HStack(spacing: 8) {
                    ForEach([FocusBlockManager.FocusBlockType.deepWork, .admin, .exercise], id: \.self) { type in
                        Button(action: { selectedType = type }) {
                            HStack(spacing: 6) {
                                Image(systemName: type.icon)
                                Text(type.rawValue)
                                    .font(.caption)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(selectedType == type ? Color.primaryRed : Color.clear)
                            .foregroundColor(selectedType == type ? .white : .primary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.primaryRed, lineWidth: 1)
                            )
                            .cornerRadius(8)
                        }
                    }
                }
                .padding(.horizontal, 16)

                // Time picker with performance pill
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Time")
                            .font(.headline)
                        Spacer()
                        PerformanceScoreBadge(score: performanceScore())
                    }
                    DatePicker("", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                        .datePickerStyle(.compact)

                    if performanceScore() < 60 {
                        HStack(spacing: 8) {
                            Image(systemName: "lightbulb.fill").foregroundColor(.orange)
                            Button("Use Best Time (\(bestTimeLabel()))") {
                                if let best = bestTimeForSelectedType() {
                                    startDate = best
                                }
                            }
                            .font(.caption)
                        }
                    }
                }
                .padding(.horizontal, 16)

                // Duration slider with hint
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Duration")
                            .font(.headline)
                        Spacer()
                        Text("\(durationMinutes) min")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Slider(value: Binding(get: { Double(durationMinutes) }, set: { durationMinutes = Int($0) }), in: 15...180, step: 15)
                    Text(recommendationForDuration())
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 16)

                Spacer()

                HStack {
                    Button("Cancel") { dismiss() }
                    Spacer()
                    Button("Save") {
                        let newBlock = FocusBlockManager.FocusBlock(
                            title: selectedType.rawValue,
                            startTime: startDate,
                            duration: TimeInterval(durationMinutes * 60),
                            tcmPhase: focusBlockManager.getTCMRecommendation(for: startDate),
                            type: selectedType,
                            eventIdentifier: nil,
                            reminderOffsetMinutes: nil
                        )
                        focusBlockManager.addFocusBlock(newBlock)
                        HapticManager.shared.impact(style: .medium)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .navigationTitle("Add Focus Block")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func performanceScore() -> Double {
        let hour = Calendar.current.component(.hour, from: startDate)
        let level = ScheduleView.getEnergyLevelForHourStatic(hour)
        let energy = ScheduleView.getEnergyLevelScoreStatic(level)
        let req = ScheduleView.getActivityEnergyRequirementStatic(convertToActivity(selectedType))
        let diff = abs(energy - req)
        let comp = max(0.0, 1.0 - (diff / 5.0)) * 100.0
        return comp
    }

    private var energyLevelForSelectedStart: String {
        let hour = Calendar.current.component(.hour, from: startDate)
        return ScheduleView.getEnergyLevelForHourStatic(hour)
    }

    private var estimatedPerformancePercent: Int {
        Int(performanceScore().rounded())
    }

    private var estimatedPerformanceColorValue: Color {
        let score = performanceScore()
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }

    // Small subview to stabilize type-checking and show energy/performance preview
    private struct EnergyPerformancePreview: View {
        let hour: Int
        let score: Double
        var body: some View {
            HStack(spacing: 8) {
                Text("Energy:")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(ScheduleView.getEnergyLevelForHourStatic(hour))
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(6)
                Spacer()
                HStack(spacing: 6) {
                    Text("Est. Perf:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    let color: Color = score >= 80 ? .green : (score >= 60 ? .orange : .red)
                    Text("\(Int(score))%")
                        .font(.caption)
                        .foregroundColor(.primary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(color.opacity(0.12))
                        .cornerRadius(6)
                }
            }
        }
    }

    private func convertToActivity(_ type: FocusBlockManager.FocusBlockType) -> ActivityType {
        switch type {
        case .deepWork, .creative: return .deepWork
        case .admin: return .administrative
        case .learning: return .learning
        case .meeting: return .social
        case .exercise: return .physical
        }
    }

    private func bestTimeForSelectedType() -> Date? {
        let hours = getOptimalHoursFor(selectedType)
        let cal = Calendar.current
        let today = now
        for hour in hours {
            if let date = cal.date(bySettingHour: hour, minute: 0, second: 0, of: today), date > now {
                return date
            }
        }
        return nil
    }

    private func bestTimeLabel() -> String {
        if let best = bestTimeForSelectedType() {
            return DateFormatter.timeFormatter.string(from: best)
        }
        return "—"
    }

    private func getOptimalHoursFor(_ type: FocusBlockManager.FocusBlockType) -> [Int] {
        switch type {
        case .deepWork, .creative: return [9, 10]
        case .admin: return [10, 11, 14]
        case .learning: return [17, 18]
        case .meeting: return [12, 14, 16]
        case .exercise: return [15, 16]
        }
    }

    private func recommendationForDuration() -> String {
        switch selectedType {
        case .deepWork, .creative:
            return "Recommended 60–90 minutes with 10–15 min breaks"
        case .admin:
            return "Recommended 30–60 minutes, batch small tasks"
        case .learning:
            return "Recommended 45–90 minutes, spaced repetition"
        case .meeting:
            return "Recommended 25–50 minutes, timebox agenda"
        case .exercise:
            return "Recommended 45–75 minutes based on intensity"
        }
    }
}

// MARK: - Smart Scheduling Components
struct SmartFocusTypeSelector: View {
    @Binding var selectedType: FocusBlockManager.FocusBlockType
    let currentTime: Date
    let onTypeChanged: (FocusBlockManager.FocusBlockType) -> Void

    private let typeOptions = FocusBlockManager.FocusBlockType.allCases

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                Text("What would you like to focus on?")
                    .font(.headline)
                    .foregroundColor(.primaryRed)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                    ForEach(typeOptions, id: \.self) { type in
                        SmartTypeButton(
                            type: type,
                            isSelected: selectedType == type,
                            isOptimalTime: isOptimalTimeForType(type)
                        ) {
                            selectedType = type
                            onTypeChanged(type)
                            HapticManager.shared.impact(style: .light)
                        }
                    }
                }

                if let recommendation = getTypeRecommendation() {
                    HStack {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.orange)
                        Text(recommendation)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 8)
                }
            }
            .padding()
        }
    }

    private func isOptimalTimeForType(_ type: FocusBlockManager.FocusBlockType) -> Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch type {
        case .deepWork, .creative: return hour >= 9 && hour <= 11
        case .admin: return hour >= 10 && hour <= 14
        case .learning: return hour >= 17 && hour <= 19
        case .meeting: return hour >= 12 && hour <= 16
        case .exercise: return hour >= 15 && hour <= 17
        }
    }

    private func getTypeRecommendation() -> String? {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 9...11: return "Perfect time for deep work and creative tasks"
        case 15...16: return "Ideal for physical activities or energizing tasks"
        case 17...18: return "Great for learning and skill development"
        default: return nil
        }
    }
}

struct SmartTypeButton: View {
    let type: FocusBlockManager.FocusBlockType
    let isSelected: Bool
    let isOptimalTime: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Image(systemName: type.icon)
                        .font(.title2)
                        .foregroundColor(isSelected ? .white : type.color)

                    if isOptimalTime && !isSelected {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                            .offset(x: 12, y: -12)
                    }
                }

                Text(type.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
                    .multilineTextAlignment(.center)
            }
            .frame(height: 80)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.primaryRed : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.primaryRed : (isOptimalTime ? Color.orange : Color.gray.opacity(0.3)), lineWidth: isSelected ? 2 : 1)
            )
            .cornerRadius(12)
        }
    }
}

struct EnergyAwareTimeSelector: View {
    @Binding var selectedDate: Date
    let selectedType: FocusBlockManager.FocusBlockType
    let duration: Int
    @Binding var showingOptimalTimes: Bool
    let now: Date

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("When would you like to schedule this?")
                        .font(.headline)
                        .foregroundColor(.primaryRed)

                    Spacer()

                    PerformanceIndicatorBadge(score: getPerformanceScore())
                }

                DatePicker("Start Time", selection: $selectedDate, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)

                if getPerformanceScore() < 60 {
                    OptimalTimeSuggestions(
                        activityType: selectedType,
                        onTimeSelected: { time in
                            selectedDate = time
                            HapticManager.shared.impact(style: .medium)
                        }
                    )
                }
            }
            .padding()
        }
    }

    private func getPerformanceScore() -> Double {
        let hour = Calendar.current.component(.hour, from: selectedDate)
        let energyLevel = getEnergyLevelForHour(hour)
        let activityType = convertToActivityType(selectedType)
        return calculateEnergyCompatibility(energyLevel: energyLevel, activityType: activityType) * 100
    }

    private func getEnergyLevelForHour(_ hour: Int) -> String {
        switch hour {
        case 0...5: return "Very Low"
        case 6...7: return "Medium-Low"
        case 8: return "Medium"
        case 9...11: return "High"
        case 12: return "Medium-High"
        case 13: return "Medium-Low"
        case 14: return "Medium"
        case 15...16: return "High"
        case 17: return "Medium-High"
        case 18: return "Medium"
        case 19...20: return "Medium-Low"
        case 21: return "Low"
        case 22...23: return "Very Low"
        default: return "Medium"
        }
    }

    private func convertToActivityType(_ focusType: FocusBlockManager.FocusBlockType) -> ActivityType {
        switch focusType {
        case .deepWork, .creative: return .deepWork
        case .admin: return .administrative
        case .learning: return .learning
        case .meeting: return .social
        case .exercise: return .physical
        }
    }

    private func calculateEnergyCompatibility(energyLevel: String, activityType: ActivityType) -> Double {
        let energyScore = getEnergyLevelScore(energyLevel)
        let activityRequirement = getActivityEnergyRequirement(activityType)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0
        let compatibility = 1.0 - (difference / maxDifference)
        return max(0.0, compatibility)
    }

    private func getEnergyLevelScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 4.0
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        case .sleep: return 1.0
        }
    }
}

struct PerformanceIndicatorBadge: View {
    let score: Double

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(scoreColor)
                .frame(width: 8, height: 8)

            Text("\(Int(score))%")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(scoreColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(scoreColor.opacity(0.1))
        .cornerRadius(12)
    }

    private var scoreColor: Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }
}

struct OptimalTimeSuggestions: View {
    let activityType: FocusBlockManager.FocusBlockType
    let onTimeSelected: (Date) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.orange)
                Text("Suggested optimal times:")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(getOptimalTimes(), id: \.self) { time in
                        OptimalTimeChip(
                            time: time,
                            onSelected: { onTimeSelected(time) }
                        )
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(.top, 8)
    }

    private func getOptimalTimes() -> [Date] {
        let calendar = Calendar.current
        let today = Date()
        var times: [Date] = []

        let optimalHours: [Int]
        switch activityType {
        case .deepWork, .creative: optimalHours = [9, 10]
        case .admin: optimalHours = [10, 11, 14]
        case .learning: optimalHours = [17, 18]
        case .meeting: optimalHours = [12, 14, 16]
        case .exercise: optimalHours = [15, 16]
        }

        for hour in optimalHours {
            if let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) {
                if time > Date() {
                    times.append(time)
                }
            }
        }

        return times
    }
}

struct OptimalTimeChip: View {
    let time: Date
    let onSelected: () -> Void

    var body: some View {
        Button(action: onSelected) {
            VStack(spacing: 2) {
                Text(timeString)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)

                Text("Optimal")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.green)
            .cornerRadius(8)
        }
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: time)
    }
}

struct SmartDurationSelector: View {
    @Binding var selectedDuration: Int
    let activityType: FocusBlockManager.FocusBlockType

    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Duration")
                        .font(.headline)
                        .foregroundColor(.primaryRed)

                    Spacer()

                    Text("\(selectedDuration) minutes")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Picker("Duration", selection: $selectedDuration) {
                    ForEach(durationOptions, id: \.self) { minutes in
                        Text("\(minutes) min").tag(minutes)
                    }
                }
                .pickerStyle(.wheel)
                .frame(height: 120)

                if let recommendation = getDurationRecommendation() {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        Text(recommendation)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
        }
    }

    private func getDurationRecommendation() -> String? {
        switch activityType {
        case .deepWork:
            return "Deep work sessions are most effective between 90-120 minutes"
        case .creative:
            return "Creative work benefits from 60-90 minute focused sessions"
        case .admin:
            return "Administrative tasks work well in 30-60 minute blocks"
        case .learning:
            return "Learning sessions are optimal at 45-60 minutes"
        case .meeting:
            return "Meeting blocks typically work best at 30-60 minutes"
        case .exercise:
            return "Exercise sessions are most effective at 45-90 minutes"
        }
    }
}
struct PerformanceImpactCard: View {
    let activityType: FocusBlockManager.FocusBlockType
    let selectedTime: Date
    let duration: Int
    let existingBlocks: [FocusBlockManager.FocusBlock]
    let events: [EKEvent]

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Performance Impact")
                        .font(.headline)
                        .foregroundColor(.primaryRed)

                    Spacer()

                    PerformanceScoreBadge(score: getPerformanceScore())
                }

                VStack(alignment: .leading, spacing: 8) {
                    PerformanceFactorRow(
                        icon: "brain.head.profile",
                        title: "Energy Alignment",
                        score: getEnergyAlignmentScore(),
                        description: getEnergyAlignmentDescription()
                    )

                    PerformanceFactorRow(
                        icon: "clock",
                        title: "Timing Optimization",
                        score: getTimingScore(),
                        description: getTimingDescription()
                    )

                    PerformanceFactorRow(
                        icon: "calendar",
                        title: "Schedule Harmony",
                        score: getScheduleHarmonyScore(),
                        description: getScheduleHarmonyDescription()
                    )
                }
            }
            .padding()
        }
    }

    private func getPerformanceScore() -> Double {
        let energyScore = getEnergyAlignmentScore()
        let timingScore = getTimingScore()
        let harmonyScore = getScheduleHarmonyScore()
        return (energyScore + timingScore + harmonyScore) / 3
    }

    private func getEnergyAlignmentScore() -> Double {
        let hour = Calendar.current.component(.hour, from: selectedTime)
        let energyLevel = getEnergyLevelForHour(hour)
        let activityRequirement = getActivityEnergyRequirement()
        let energyScore = getEnergyLevelScore(energyLevel)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0
        let compatibility = 1.0 - (difference / maxDifference)
        return max(0.0, compatibility) * 100
    }

    private func getTimingScore() -> Double {
        let hour = Calendar.current.component(.hour, from: selectedTime)
        switch activityType {
        case .deepWork, .creative:
            return hour >= 9 && hour <= 11 ? 100 : (hour >= 8 && hour <= 12 ? 70 : 40)
        case .admin:
            return hour >= 10 && hour <= 14 ? 100 : (hour >= 9 && hour <= 16 ? 70 : 40)
        case .learning:
            return hour >= 17 && hour <= 19 ? 100 : (hour >= 16 && hour <= 20 ? 70 : 40)
        case .meeting:
            return hour >= 12 && hour <= 16 ? 100 : (hour >= 10 && hour <= 18 ? 70 : 40)
        case .exercise:
            return hour >= 15 && hour <= 17 ? 100 : (hour >= 14 && hour <= 18 ? 70 : 40)
        }
    }

    private func getScheduleHarmonyScore() -> Double {
        let hasConflicts = hasTimeConflicts()
        let bufferTime = hasAdequateBuffer()

        if hasConflicts { return 0 }
        if bufferTime { return 100 }
        return 70
    }

    private func getEnergyLevelForHour(_ hour: Int) -> String {
        switch hour {
        case 0...5: return "Very Low"
        case 6...7: return "Medium-Low"
        case 8: return "Medium"
        case 9...11: return "High"
        case 12: return "Medium-High"
        case 13: return "Medium-Low"
        case 14: return "Medium"
        case 15...16: return "High"
        case 17: return "Medium-High"
        case 18: return "Medium"
        case 19...20: return "Medium-Low"
        case 21: return "Low"
        case 22...23: return "Very Low"
        default: return "Medium"
        }
    }

    private func getEnergyLevelScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    private func getActivityEnergyRequirement() -> Double {
        switch activityType {
        case .deepWork, .creative: return 6.0
        case .learning: return 5.0
        case .admin: return 4.0
        case .meeting: return 4.0
        case .exercise: return 6.0
        }
    }

    private func hasTimeConflicts() -> Bool {
        let endTime = selectedTime.addingTimeInterval(TimeInterval(duration * 60))

        let focusConflict = existingBlocks.contains { block in
            selectedTime < block.endTime && endTime > block.startTime
        }

        let eventConflict = events.contains { event in
            selectedTime < event.endDate && endTime > event.startDate
        }

        return focusConflict || eventConflict
    }

    private func hasAdequateBuffer() -> Bool {
        let bufferMinutes: TimeInterval = 15 * 60 // 15 minutes
        let startBuffer = selectedTime.addingTimeInterval(-bufferMinutes)
        let endBuffer = selectedTime.addingTimeInterval(TimeInterval(duration * 60) + bufferMinutes)

        let hasStartBuffer = !existingBlocks.contains { block in
            startBuffer < block.endTime && selectedTime > block.startTime
        }

        let hasEndBuffer = !existingBlocks.contains { block in
            selectedTime.addingTimeInterval(TimeInterval(duration * 60)) < block.endTime && endBuffer > block.startTime
        }

        return hasStartBuffer && hasEndBuffer
    }

    private func getEnergyAlignmentDescription() -> String {
        let score = getEnergyAlignmentScore()
        if score >= 80 { return "Perfect energy match" }
        if score >= 60 { return "Good energy alignment" }
        return "Energy mismatch detected"
    }

    private func getTimingDescription() -> String {
        let score = getTimingScore()
        if score >= 80 { return "Optimal timing window" }
        if score >= 60 { return "Acceptable timing" }
        return "Suboptimal timing"
    }

    private func getScheduleHarmonyDescription() -> String {
        let score = getScheduleHarmonyScore()
        if score >= 80 { return "Well-spaced in schedule" }
        if score >= 60 { return "Adequate spacing" }
        return "Schedule conflicts exist"
    }
}

struct PerformanceScoreBadge: View {
    let score: Double

    var body: some View {
        VStack(spacing: 2) {
            Text("\(Int(score))%")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(scoreColor)

            Text("performance")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(scoreColor.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(scoreColor, lineWidth: 1)
        )
    }

    private var scoreColor: Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }
}

struct PerformanceFactorRow: View {
    let icon: String
    let title: String
    let score: Double
    let description: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(scoreColor)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(description)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Text("\(Int(score))%")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(scoreColor)
        }
    }

    private var scoreColor: Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }
}

struct ProactiveSchedulingAssistant: View {
    let activityType: FocusBlockManager.FocusBlockType
    let currentSelection: Date
    let duration: Int
    let onOptimalTimeSelected: (Date) -> Void

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                    Text("Scheduling Assistant")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                }

                Text("Your current timing isn't optimal for \(activityType.rawValue.lowercased()). Here are better alternatives:")
                    .font(.caption)
                    .foregroundColor(.secondary)

                VStack(spacing: 8) {
                    ForEach(getOptimalSuggestions(), id: \.time) { suggestion in
                        OptimalSuggestionRow(
                            suggestion: suggestion,
                            onSelected: { onOptimalTimeSelected(suggestion.time) }
                        )
                    }
                }
            }
            .padding()
        }
    }

    private func getOptimalSuggestions() -> [OptimalSuggestion] {
        let calendar = Calendar.current
        var suggestions: [OptimalSuggestion] = []

        let optimalHours: [(Int, String)]
        switch activityType {
        case .deepWork, .creative:
            optimalHours = [(9, "Peak cognitive performance"), (10, "Sustained focus ability")]
        case .admin:
            optimalHours = [(11, "Good organizational thinking"), (14, "Post-lunch productivity")]
        case .learning:
            optimalHours = [(17, "Enhanced memory consolidation"), (18, "Optimal retention period")]
        case .meeting:
            optimalHours = [(12, "Social energy peak"), (14, "Post-lunch collaboration")]
        case .exercise:
            optimalHours = [(15, "Physical performance peak"), (16, "Coordination optimal")]
        }

        for (hour, reason) in optimalHours {
            if let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: currentSelection) {
                if time > Date() {
                    suggestions.append(OptimalSuggestion(time: time, reason: reason))
                }
            }
        }

        return suggestions
    }
}

struct OptimalSuggestion {
    let time: Date
    let reason: String
}

struct OptimalSuggestionRow: View {
    let suggestion: OptimalSuggestion
    let onSelected: () -> Void

    var body: some View {
        Button(action: onSelected) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeString)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    Text(suggestion.reason)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "arrow.right.circle.fill")
                    .foregroundColor(.green)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.1))
            .cornerRadius(8)
        }
    }

    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: suggestion.time)
    }
}

struct CircadianInsightsCard: View {
    let activityType: FocusBlockManager.FocusBlockType
    let selectedTime: Date

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.blue)
                    Text("Circadian Insights")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                }

                Text(getInsightText())
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)

                if let tip = getPerformanceTip() {
                    HStack {
                        Image(systemName: "star.fill")
                            .foregroundColor(.orange)
                        Text(tip)
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.orange)
                    }
                    .padding(.top, 4)
                }
            }
            .padding()
        }
    }

    private func getInsightText() -> String {
        let hour = Calendar.current.component(.hour, from: selectedTime)

        switch activityType {
        case .deepWork, .creative:
            if hour >= 9 && hour <= 11 {
                return "Perfect timing! Your cortisol levels are naturally elevated during morning hours, providing peak cognitive performance and focus capabilities."
            } else {
                return "Deep work is most effective when your natural cortisol rhythm supports sustained attention. Morning hours (9-11 AM) offer the highest cognitive performance."
            }
        case .learning:
            if hour >= 17 && hour <= 19 {
                return "Excellent choice! Late afternoon features enhanced memory consolidation and improved retention due to optimal neurotransmitter balance."
            } else {
                return "Learning effectiveness peaks in late afternoon (5-7 PM) when your brain's memory consolidation processes are most active."
            }
        case .admin:
            return "Administrative tasks benefit from steady energy levels. Mid-morning to early afternoon provides consistent performance without the peaks and valleys of extreme energy states."
        case .meeting:
            if hour >= 12 && hour <= 16 {
                return "Excellent timing for collaboration! Afternoon hours feature balanced energy and good social engagement capabilities."
            } else {
                return "Meeting effectiveness is highest during afternoon hours when social energy and communication skills are optimized."
            }
        case .exercise:
            if hour >= 15 && hour <= 17 {
                return "Perfect timing for physical activity! Late afternoon offers peak coordination, strength, and cardiovascular performance."
            } else {
                return "Exercise performance peaks in late afternoon when body temperature and coordination are optimal."
            }
        }
    }

    private func getPerformanceTip() -> String? {
        let hour = Calendar.current.component(.hour, from: selectedTime)

        switch activityType {
        case .deepWork, .creative:
            if hour < 9 { return "Consider waiting until 9 AM for peak cognitive performance" }
            if hour > 11 { return "Try scheduling before 11 AM for optimal focus" }
        case .learning:
            if hour < 17 { return "Late afternoon (5-6 PM) enhances memory retention" }
            if hour > 19 { return "Earlier timing may improve information retention" }
        default:
            break
        }

        return nil
    }
}

struct ConflictWarningCard: View {
    let hasTimeConflict: Bool
    let onResolveConflict: () -> Void

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Schedule Conflict")
                        .font(.headline)
                        .foregroundColor(.orange)
                }

                Text("This time overlaps with existing commitments. We can suggest optimal alternatives.")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button("Find Better Time") {
                    onResolveConflict()
                }
                .buttonStyle(.bordered)
                .foregroundColor(.orange)
            }
            .padding()
        }
    }
}

struct EditFocusBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var focusBlockManager: FocusBlockManager
    let block: FocusBlockManager.FocusBlock
    let todayEvents: [EKEvent]

    @State private var selectedType: FocusBlockManager.FocusBlockType
    @State private var startDate: Date
    @State private var durationMinutes: Int

    private let typeOptions = FocusBlockManager.FocusBlockType.allCases
    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))

    init(focusBlockManager: FocusBlockManager, block: FocusBlockManager.FocusBlock, todayEvents: [EKEvent]) {
        self.focusBlockManager = focusBlockManager
        self.block = block
        self.todayEvents = todayEvents

        _selectedType = State(initialValue: block.type)
        _startDate = State(initialValue: block.startTime)
        _durationMinutes = State(initialValue: Int(block.duration / 60))
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Focus Type")) {
                    Picker("Type", selection: $selectedType) {
                        ForEach(typeOptions, id: \.self) { type in
                            HStack {
                                Image(systemName: type.icon)
                                    .foregroundColor(type.color)
                                Text(type.rawValue)
                            }
                            .tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section(header: Text("Start Time")) {
                    DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                }

                Section(header: Text("Duration")) {
                    Picker("Minutes", selection: $durationMinutes) {
                        ForEach(durationOptions, id: \.self) { minutes in
                            Text("\(minutes) min")
                        }
                    }
                }

                if hasConflict {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("This time overlaps another focus block.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Button("Delete") {
                            focusBlockManager.deleteFocusBlock(block)
                            HapticManager.shared.impact(style: .medium)
                            dismiss()
                        }
                        .foregroundColor(.red)

                        Spacer()

                        Button("Save Changes") {
                            let durationSeconds = TimeInterval(durationMinutes * 60)
                            let tcmRecommendation = focusBlockManager.getTCMRecommendation(for: startDate)

                            let updatedBlock = FocusBlockManager.FocusBlock(
                                title: selectedType.rawValue,
                                startTime: startDate,
                                duration: durationSeconds,
                                tcmPhase: tcmRecommendation,
                                type: selectedType,
                                eventIdentifier: block.eventIdentifier,
                                reminderOffsetMinutes: block.reminderOffsetMinutes
                            )

                            focusBlockManager.updateFocusBlock(updatedBlock)
                            HapticManager.shared.impact(style: .medium)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(hasConflict)
                    }
                }
            }
            .navigationTitle("Edit Focus Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var hasConflict: Bool {
        let durationSeconds = TimeInterval(durationMinutes * 60)
        return focusBlockManager.hasConflict(startTime: startDate, duration: durationSeconds, excludingId: block.id)
    }
}
struct SleepView: View {
    @ObservedObject var healthKitManager: HealthKitManager

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sleep Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Track your recovery and optimize your rest")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Last Night's Sleep
                VStack(alignment: .leading, spacing: 16) {
                    Text("Last Night")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Total Sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    if healthKitManager.lastNightSleep > 0 {
                                        Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                            .font(.title2)
                                            .fontWeight(.bold)
                                    } else {
                                        Text("No data")
                                            .font(.title2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("Quality")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Text(healthKitManager.sleepQuality)
                                        .font(.headline)
                                        .foregroundColor(sleepQualityColor)
                                }
                            }

                            if let bedtime = healthKitManager.bedtime,
                               let wakeTime = healthKitManager.wakeTime {
                                Divider()

                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Label("Bedtime", systemImage: "moon.fill")
                                            .font(.caption)
                                            .foregroundColor(.indigo)
                                        Text(bedtime, style: .time)
                                            .font(.title3)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 4) {
                                        Label("Wake Time", systemImage: "sunrise.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                        Text(wakeTime, style: .time)
                                            .font(.title3)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Sleep Metrics
                VStack(alignment: .leading, spacing: 16) {
                    Text("Health Metrics")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    HStack(spacing: 12) {
                        SleepMetricCard(
                            title: "HRV",
                            value: healthKitManager.heartRateVariability > 0
                                ? String(format: "%.0f ms", healthKitManager.heartRateVariability)
                                : "No data",
                            subtitle: "Heart Rate Variability",
                            icon: "waveform.path.ecg",
                            color: .green
                        )

                        SleepMetricCard(
                            title: "RHR",
                            value: healthKitManager.restingHeartRate > 0
                                ? String(format: "%.0f bpm", healthKitManager.restingHeartRate)
                                : "No data",
                            subtitle: "Resting Heart Rate",
                            icon: "heart.fill",
                            color: .pink
                        )
                    }
                    .padding(.horizontal, 24)

                    if healthKitManager.sleepDebt > 0 {
                        CardView {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.title2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sleep Debt")
                                        .font(.headline)
                                        .foregroundColor(.orange)

                                    Text("You need \(formatSleepDuration(healthKitManager.sleepDebt)) more sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Sleep Recommendations
                VStack(alignment: .leading, spacing: 16) {
                    Text("Recommendations")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    LazyVStack(spacing: 8) {
                        ForEach(getSleepRecommendations(), id: \.title) { recommendation in
                            SleepRecommendationCard(recommendation: recommendation)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Optimal Sleep Schedule
                VStack(alignment: .leading, spacing: 16) {
                    Text("Optimal Schedule")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                Text("Based on your circadian rhythm")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("Recommended Bedtime", systemImage: "moon.stars.fill")
                                        .font(.caption)
                                        .foregroundColor(.indigo)
                                    Text("22:30")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Label("Wake Time", systemImage: "sun.max.fill")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text("06:30")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                }
                            }

                            Text("8 hours of sleep")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .onAppear {
            healthKitManager.loadDataIfAuthorized()
        }
    }

    private var sleepQualityColor: Color {
        switch healthKitManager.sleepQuality {
        case "Good": return .green
        case "Fair": return .orange
        case "Poor": return .red
        default: return .secondary
        }
    }

    private func formatSleepDuration(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    private func getSleepRecommendations() -> [SleepRecommendation] {
        var recommendations: [SleepRecommendation] = []

        let currentHour = Calendar.current.component(.hour, from: Date())

        if currentHour >= 21 {
            recommendations.append(SleepRecommendation(
                title: "Dim the Lights",
                description: "Reduce blue light exposure to prepare for sleep",
                icon: "lightbulb.slash",
                color: .indigo
            ))
        }

        if currentHour >= 18 {
            recommendations.append(SleepRecommendation(
                title: "Avoid Caffeine",
                description: "Stop caffeine intake 6 hours before bedtime",
                icon: "cup.and.saucer.fill",
                color: .brown
            ))
        }

        recommendations.append(SleepRecommendation(
            title: "Cool Environment",
            description: "Keep bedroom temperature between 65-68°F",
            icon: "thermometer.low",
            color: .blue
        ))

        recommendations.append(SleepRecommendation(
            title: "Morning Light",
            description: "Get 10-15 minutes of sunlight within first hour",
            icon: "sun.max.fill",
            color: .orange
        ))

        return recommendations
    }
}

struct SleepRecommendation {
    let title: String
    let description: String
    let icon: String
    let color: Color
}

struct SleepMetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .foregroundColor(color)
                    Spacer()
                }

                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)

                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct SleepRecommendationCard: View {
    let recommendation: SleepRecommendation

    var body: some View {
        CardView {
            HStack(spacing: 12) {
                Image(systemName: recommendation.icon)
                    .foregroundColor(recommendation.color)
                    .font(.title2)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 4) {
                    Text(recommendation.title)
                        .font(.headline)

                    Text(recommendation.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
        }
    }
}

struct ProfileView: View {
    @State private var notificationsEnabled = true
    @State private var locationEnabled = true
    @State private var healthKitEnabled = true
    @State private var calendarEnabled = UserDefaults.standard.bool(forKey: "calendarSyncEnabled")
    @State private var darkModeEnabled = false
    @State private var showingEditProfile = false
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("preferTCMSystem") private var preferTCMSystem = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Profile")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Manage your preferences and settings")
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

                            Button("Edit") {
                                HapticManager.shared.impact(style: .light)
                                showingEditProfile = true
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
                .padding(.horizontal, 24)

                // Settings Sections
                VStack(alignment: .leading, spacing: 16) {
                    Text("Preferences")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 8) {
                        SettingsRow(
                            icon: "bell.fill",
                            title: "Notifications",
                            subtitle: "Activity reminders and tips",
                            action: {
                                Toggle("", isOn: $notificationsEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            }
                        )

                        SettingsRow(
                            icon: "location.fill",
                            title: "Location Services",
                            subtitle: "For sunrise/sunset calculations",
                            action: {
                                Toggle("", isOn: $locationEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            }
                        )

                        SettingsRow(
                            icon: "heart.fill",
                            title: "Apple Health",
                            subtitle: "Sleep and heart rate tracking",
                            action: {
                                Toggle("", isOn: $healthKitEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                            }
                        )

                        SettingsRow(
                            icon: "calendar",
                            title: "Calendar Sync",
                            subtitle: "Focus blocks and events",
                            action: {
                                Toggle("", isOn: $calendarEnabled)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    .onChange(of: calendarEnabled) { _, newValue in
                                        UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
                                        UserDefaults.standard.set(newValue, forKey: "calendarSyncEnabled")
                                        HapticManager.shared.impact(style: .light)
                                    }
                            }
                        )

                        SettingsRow(
                            icon: "moon.fill",
                            title: "Dark Mode",
                            subtitle: isDarkMode ? "Enabled" : "Follow system setting",
                            action: {
                                Toggle("", isOn: $isDarkMode)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    .onChange(of: isDarkMode) { _, newValue in
                                        updateAppearance(newValue)
                                    }
                            }
                        )
                        SettingsRow(
                            icon: "yin.yang",
                            title: "Traditional Chinese Medicine",
                            subtitle: preferTCMSystem ? "TCM organ clock primary" : "Energy timeline primary",
                            action: {
                                Toggle("", isOn: $preferTCMSystem)
                                    .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    .onChange(of: preferTCMSystem) { _, newValue in
                                        HapticManager.shared.impact(style: .light)
                                    }
                            }
                        )
                    }
                    .padding(.horizontal, 24)
                }

                // Goals Section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Your Goals")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(getUserGoals(), id: \.self) { goal in
                            GoalProgressCard(goal: goal)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // App Info
                VStack(alignment: .leading, spacing: 16) {
                    Text("About")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 8) {
                        SettingsRow(
                            icon: "info.circle.fill",
                            title: "App Version",
                            subtitle: "1.0.0 (Build 1)",
                            showChevron: false
                        )

                        SettingsRow(
                            icon: "questionmark.circle.fill",
                            title: "Help & Support",
                            subtitle: "Get help and contact us"
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                // Open help documentation
                                if let url = URL(string: "mailto:support@circadianoptimizer.com") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                        }

                        SettingsRow(
                            icon: "shield.fill",
                            title: "Privacy Policy",
                            subtitle: "How we protect your data"
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                // Open privacy policy URL
                                if let url = URL(string: "https://circadianoptimizer.com/privacy") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                        }

                        SettingsRow(
                            icon: "doc.text.fill",
                            title: "Terms of Service",
                            subtitle: "App terms and conditions"
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                // Open terms of service URL
                                if let url = URL(string: "https://circadianoptimizer.com/terms") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Danger Zone
                VStack(alignment: .leading, spacing: 16) {
                    Text("Data Management")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 8) {
                        SettingsRow(
                            icon: "arrow.up.doc.fill",
                            title: "Export Data",
                            subtitle: "Download your data",
                            titleColor: .blue
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                exportUserData()
                            }) {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                        }

                        SettingsRow(
                            icon: "trash.fill",
                            title: "Delete All Data",
                            subtitle: "Permanently remove all data",
                            titleColor: .red
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .medium)
                                showDeleteDataAlert()
                            }) {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .sheet(isPresented: $showingEditProfile) {
            EditProfileView()
        }
        .onAppear {
            // Sync preferences with actual permissions
            syncPreferencesWithPermissions()
        }
    }

    private func syncPreferencesWithPermissions() {
        // Check actual notification permissions
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notificationsEnabled = settings.authorizationStatus == .authorized
            }
        }

        // Check location permissions
        let locationManager = CLLocationManager()
        locationEnabled = locationManager.authorizationStatus == .authorizedWhenInUse ||
                         locationManager.authorizationStatus == .authorizedAlways

        // Check HealthKit permissions (simplified)
        if HKHealthStore.isHealthDataAvailable() {
            healthKitEnabled = true // Would need proper permission check in real app
        }

        // Don't override user's calendar sync preference automatically
        // Only update if not yet set by user
        if UserDefaults.standard.object(forKey: "calendarSyncUserSet") == nil {
            let eventStore = EKEventStore()
            let hasPermission = EKEventStore.authorizationStatus(for: .event) == .authorized ||
                               EKEventStore.authorizationStatus(for: .event) == .fullAccess
            calendarEnabled = hasPermission
            // Set the user preference to match the initial permission state
            UserDefaults.standard.set(hasPermission, forKey: "calendarSyncEnabled")
            UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
        }

        // Sync dark mode state
        darkModeEnabled = isDarkMode || colorScheme == .dark
    }

    private func updateAppearance(_ isDark: Bool) {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }

        window.overrideUserInterfaceStyle = isDark ? .dark : .light
        HapticManager.shared.impact(style: .light)
    }

    private func exportUserData() {
        // Create export data
        let exportData = [
            "focusBlocks": "User focus blocks data",
            "preferences": "User preferences data",
            "exported": DateFormatter().string(from: Date())
        ]

        // In a real app, this would create a JSON file and share it
        print("📤 Exporting user data: \(exportData)")

        // Show success message (in a real app, use proper sharing)
        HapticManager.shared.notification(type: .success)
    }

    private func showDeleteDataAlert() {
        // In a real app, this would show an alert controller
        print("🗑️ Delete data alert would appear here")

        // For now, just provide haptic feedback
        HapticManager.shared.notification(type: .warning)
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

    private func getUserGoals() -> [String] {
        return UserDefaults.standard.stringArray(forKey: "userGoals") ?? ["sleep", "clarity"]
    }
}

// MARK: - Edit Profile View
struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = UserDefaults.standard.string(forKey: "userName") ?? ""
    @State private var wakeTime = UserDefaults.standard.object(forKey: "wakeTime") as? Date ?? Date()
    @State private var sleepTime = UserDefaults.standard.object(forKey: "sleepTime") as? Date ?? Date()
    @State private var selectedGoals: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "userGoals") ?? ["sleep", "clarity"])

    let goals = [
        ("bed.double.fill", "Better Sleep", "sleep"),
        ("brain.head.profile", "Mental Clarity", "clarity"),
        ("figure.run", "Peak Performance", "performance"),
        ("heart.circle", "Stress Management", "stress")
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Name Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Name")
                            .font(.headline)

                        TextField("Enter your name", text: $name)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                    .padding(.horizontal, 24)

                    // Sleep Schedule Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sleep Schedule")
                            .font(.headline)

                        HStack {
                            Label("Wake Time", systemImage: "sun.max.fill")
                                .foregroundColor(.orange)
                            Spacer()
                            DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        HStack {
                            Label("Sleep Time", systemImage: "moon.fill")
                                .foregroundColor(.blue)
                            Spacer()
                            DatePicker("", selection: $sleepTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                    .padding(.horizontal, 24)

                    // Goals Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Your Goals")
                            .font(.headline)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(goals, id: \.2) { icon, title, id in
                                GoalCard(
                                    icon: icon,
                                    title: title,
                                    isSelected: selectedGoals.contains(id),
                                    action: {
                                        if selectedGoals.contains(id) {
                                            selectedGoals.remove(id)
                                        } else {
                                            selectedGoals.insert(id)
                                        }
                                    }
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 24)
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveProfile()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func saveProfile() {
        UserDefaults.standard.set(name, forKey: "userName")
        UserDefaults.standard.set(wakeTime, forKey: "wakeTime")
        UserDefaults.standard.set(sleepTime, forKey: "sleepTime")
        UserDefaults.standard.set(Array(selectedGoals), forKey: "userGoals")
        HapticManager.shared.notification(type: .success)
    }
}
struct SettingsRow<ActionView: View>: View {
    let icon: String
    let title: String
    let subtitle: String?
    let titleColor: Color
    let showChevron: Bool
    let action: () -> ActionView

    init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        titleColor: Color = .primary,
        showChevron: Bool = true,
        @ViewBuilder action: @escaping () -> ActionView = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.titleColor = titleColor
        self.showChevron = showChevron
        self.action = action
    }

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .foregroundColor(.primaryRed)
                    .font(.title3)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(titleColor)

                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer()

                action()

                if showChevron && action() is EmptyView {
                    Image(systemName: "chevron.right")
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
            }
            .frame(height: 80)
        }
    }
}

struct GoalProgressCard: View {
    let goal: String

    private var goalInfo: (title: String, icon: String, progress: Double) {
        switch goal {
        case "sleep":
            return ("Better Sleep", "bed.double.fill", 0.75)
        case "clarity":
            return ("Mental Clarity", "brain.head.profile", 0.60)
        case "performance":
            return ("Peak Performance", "figure.run", 0.85)
        case "stress":
            return ("Stress Management", "heart.circle", 0.45)
        default:
            return ("Wellness", "heart.fill", 0.50)
        }
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: goalInfo.icon)
                        .foregroundColor(.primaryRed)
                        .font(.title3)
                    Spacer()
                    Text("\(Int(goalInfo.progress * 100))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.primaryRed)
                }

                Text(goalInfo.title)
                    .font(.headline)

                ProgressView(value: goalInfo.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: .primaryRed))
                    .scaleEffect(y: 0.5)
            }
        }
    }
}

// MARK: - Data Managers (from FIGMA_FUNCTIONAL_VERSION.swift)

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()

    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var sunrise: Date?
    @Published var sunset: Date?
    @Published var locationString = "Unknown location"

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyReduced
        requestLocationPermission()
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }

    func requestLocation() {
        locationManager.requestLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        DispatchQueue.main.async {
            self.location = location
            print("📍 Location updated: \(location.coordinate.latitude), \(location.coordinate.longitude)")
            self.calculateSunriseSunset(for: location)
            self.getLocationString(for: location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async {
            self.authorizationStatus = status
            print("📍 Location authorization changed to: \(status)")

            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.requestLocation()
            } else if status == .denied {
                print("📍 Location access denied")
                self.locationString = "Location access denied"
            }
        }
    }

    private func calculateSunriseSunset(for location: CLLocation) {
        let calendar = Calendar.current
        let today = Date()

        let latitude = location.coordinate.latitude
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: today) ?? 1

        let sunriseHour = calculateSunriseHour(latitude: latitude, dayOfYear: dayOfYear)
        let sunsetHour = calculateSunsetHour(latitude: latitude, dayOfYear: dayOfYear)

        var sunriseComponents = calendar.dateComponents([.year, .month, .day], from: today)
        sunriseComponents.hour = Int(sunriseHour)
        sunriseComponents.minute = Int((sunriseHour - floor(sunriseHour)) * 60)

        var sunsetComponents = calendar.dateComponents([.year, .month, .day], from: today)
        sunsetComponents.hour = Int(sunsetHour)
        sunsetComponents.minute = Int((sunsetHour - floor(sunsetHour)) * 60)

        sunrise = calendar.date(from: sunriseComponents)
        sunset = calendar.date(from: sunsetComponents)
    }

    private func calculateSunriseHour(latitude: Double, dayOfYear: Int) -> Double {
        let seasonalVariation = Foundation.sin(2 * .pi * Double(dayOfYear) / 365.0) * 2.0
        let result = 6.0 - seasonalVariation - (latitude / 90.0) * 2.0
        return max(4.0, min(8.0, result))
    }

    private func calculateSunsetHour(latitude: Double, dayOfYear: Int) -> Double {
        let seasonalVariation = Foundation.sin(2 * .pi * Double(dayOfYear) / 365.0) * 2.0
        let result = 18.0 + seasonalVariation + (latitude / 90.0) * 2.0
        return max(16.0, min(22.0, result))
    }

    private func getLocationString(for location: CLLocation) {
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            DispatchQueue.main.async {
                if let placemark = placemarks?.first {
                    let city = placemark.locality ?? "Unknown"
                    let country = placemark.country ?? "Unknown"
                    self?.locationString = "\(city), \(country)"
                    print("📍 Location geocoded: \(city), \(country)")
                } else {
                    self?.locationString = "Location found"
                    print("📍 Geocoding failed: \(error?.localizedDescription ?? "Unknown error")")
                }
            }
        }
    }

    func forceLocationUpdate() {
        print("📍 Force requesting new location...")
        print("📍 Current authorization status: \(authorizationStatus)")

        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            print("📍 Authorization granted, requesting location...")
            locationManager.requestLocation()
        } else {
            print("📍 No authorization, requesting permission first...")
            requestLocationPermission()
        }
    }
}

class HealthKitManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var isHealthKitAvailable = false
    @Published var authorizationStatus: HKAuthorizationStatus = .notDetermined
    @Published var lastNightSleep: TimeInterval = 0
    @Published var sleepQuality: String = "Unknown"
    @Published var bedtime: Date?
    @Published var wakeTime: Date?
    @Published var heartRateVariability: Double = 0
    @Published var restingHeartRate: Double = 0
    @Published var sleepDebt: TimeInterval = 0

    init() {
        isHealthKitAvailable = HKHealthStore.isHealthDataAvailable()
    }

    func requestHealthKitPermissions() {
        guard isHealthKitAvailable else {
            print("HealthKit is not available on this device")
            return
        }

        let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
        let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate)!
        let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!

        let typesToRead: Set<HKObjectType> = [
            sleepAnalysis,
            heartRateVariability,
            restingHeartRate,
            activeEnergyBurned
        ]

        healthStore.requestAuthorization(toShare: [], read: typesToRead) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.authorizationStatus = .sharingAuthorized
                    self?.loadHealthData()
                } else {
                    self?.authorizationStatus = .sharingDenied
                    print("HealthKit authorization failed: \(error?.localizedDescription ?? "Unknown error")")
                }
            }
        }
    }

    func loadDataIfAuthorized() {
        if authorizationStatus == .sharingAuthorized {
            loadHealthData()
        }
    }

    private func loadHealthData() {
        loadSleepData()
        loadHeartRateVariability()
        loadRestingHeartRate()
    }

    private func loadSleepData() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -7, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample], error == nil else {
                print("❤️ Error loading sleep data: \(error?.localizedDescription ?? "Unknown error")")
                DispatchQueue.main.async {
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
                return
            }

            DispatchQueue.main.async {
                let sleepSamples = samples.filter { sample in
                    if #available(iOS 16.0, *) {
                        return sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    } else {
                        return sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue
                    }
                }

                if !sleepSamples.isEmpty {
                    print("❤️ Found \(sleepSamples.count) sleep samples")
                    let totalSleep = sleepSamples.reduce(0) { total, sample in
                        total + sample.endDate.timeIntervalSince(sample.startDate)
                    }
                    self?.lastNightSleep = totalSleep
                    self?.bedtime = sleepSamples.first?.startDate
                    self?.wakeTime = sleepSamples.last?.endDate

                    // Calculate sleep debt (assuming 8 hours target)
                    let targetSleep: TimeInterval = 8 * 3600
                    self?.sleepDebt = max(0, targetSleep - totalSleep)

                    // Determine sleep quality
                    if totalSleep >= 7.5 * 3600 {
                        self?.sleepQuality = "Good"
                    } else if totalSleep >= 6 * 3600 {
                        self?.sleepQuality = "Fair"
                    } else {
                        self?.sleepQuality = "Poor"
                    }

                    print("❤️ Sleep data loaded: \(self?.formatDuration(totalSleep) ?? "0h 0m"), Quality: \(self?.sleepQuality ?? "Unknown")")
                } else {
                    print("❤️ No sleep samples found in last 7 days")
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
            }
        }

        healthStore.execute(query)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = Int(seconds) % 3600 / 60
        return "\(hours)h \(minutes)m"
    }

    private func loadHeartRateVariability() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: hrvType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                print("Error loading HRV data: \(error?.localizedDescription ?? "No data available")")
                return
            }

            DispatchQueue.main.async {
                self?.heartRateVariability = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
            }
        }

        healthStore.execute(query)
    }

    private func loadRestingHeartRate() {
        guard let rhrType = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: rhrType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                print("Error loading resting heart rate: \(error?.localizedDescription ?? "No data available")")
                return
            }

            DispatchQueue.main.async {
                self?.restingHeartRate = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
            }
        }

        healthStore.execute(query)
    }
}

class CalendarManager: ObservableObject {
    private let eventStore = EKEventStore()

    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined
    @Published var todayEvents: [EKEvent] = []

    init() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        print("📅 Initial calendar authorization status: \(authorizationStatus.rawValue)")
        print("📅 Status meanings: 0=notDetermined, 1=restricted, 2=denied, 3=authorized, 4=fullAccess")
    }

    func requestCalendarAccess() {
        if #available(iOS 17.0, *) {
            eventStore.requestFullAccessToEvents { [weak self] granted, error in
                DispatchQueue.main.async {
                    self?.authorizationStatus = granted ? .fullAccess : .denied
                    if granted {
                        self?.loadTodayEvents()
                    }
                }
            }
        } else {
            eventStore.requestAccess(to: .event) { [weak self] granted, error in
                DispatchQueue.main.async {
                    self?.authorizationStatus = granted ? .authorized : .denied
                    if granted {
                        self?.loadTodayEvents()
                    }
                }
            }
        }
    }

    private func loadTodayEvents() {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        DispatchQueue.main.async {
            self.todayEvents = events
        }
    }

    // MARK: - Focus Block Calendar Sync

    func addFocusBlockToCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> String? {
        // Check if user has enabled calendar sync
        guard UserDefaults.standard.bool(forKey: "calendarSyncEnabled") else {
            print("📅 Calendar sync disabled by user")
            return nil
        }

        guard authorizationStatus == .authorized || authorizationStatus == .fullAccess else {
            print("📅 Calendar access not authorized")
            return nil
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.endTime
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"
        event.calendar = eventStore.defaultCalendarForNewEvents

        // Add alert 5 minutes before
        let alarm = EKAlarm(relativeOffset: -300) // 5 minutes
        event.addAlarm(alarm)

        do {
            try eventStore.save(event, span: .thisEvent)
            print("📅 Added focus block '\(focusBlock.title)' to calendar")
            return event.eventIdentifier
        } catch {
            print("📅 Error adding focus block to calendar: \(error)")
            return nil
        }
    }

    func updateFocusBlockInCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .authorized || authorizationStatus == .fullAccess else {
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            print("📅 Could not find calendar event with identifier: \(eventIdentifier)")
            return false
        }

        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.endTime
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"

        do {
            try eventStore.save(event, span: .thisEvent)
            print("📅 Updated focus block '\(focusBlock.title)' in calendar")
            return true
        } catch {
            print("📅 Error updating focus block in calendar: \(error)")
            return false
        }
    }

    func removeFocusBlockFromCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        // Check if user has enabled calendar sync
        guard UserDefaults.standard.bool(forKey: "calendarSyncEnabled") else {
            print("📅 Calendar sync disabled by user")
            return true // Return true since deletion "succeeded" (no action needed)
        }

        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .authorized || authorizationStatus == .fullAccess else {
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            print("📅 Could not find calendar event with identifier: \(eventIdentifier)")
            return false
        }

        do {
            try eventStore.remove(event, span: .thisEvent)
            print("📅 Removed focus block '\(focusBlock.title)' from calendar")
            return true
        } catch {
            print("📅 Error removing focus block from calendar: \(error)")
            return false
        }
    }

    func hasCalendarConflict(startTime: Date, duration: TimeInterval, excludingEventId: String? = nil) -> Bool {
        let endTime = startTime.addingTimeInterval(duration)
        let predicate = eventStore.predicateForEvents(withStart: startTime, end: endTime, calendars: nil)
        let conflictingEvents = eventStore.events(matching: predicate)

        return conflictingEvents.contains { event in
            // Skip the event we're editing
            if let excludingEventId = excludingEventId, event.eventIdentifier == excludingEventId {
                return false
            }

            // Check for overlap
            let eventStart = event.startDate!
            let eventEnd = event.endDate!
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }

    func hasCalendarConflictExcluding(startTime: Date, duration: TimeInterval, excludingEventIds: Set<String>) -> Bool {
        let endTime = startTime.addingTimeInterval(duration)
        let predicate = eventStore.predicateForEvents(withStart: startTime, end: endTime, calendars: nil)
        let conflictingEvents = eventStore.events(matching: predicate)

        return conflictingEvents.contains { event in
            // Skip any events in our exclusion list (focus block events)
            if let eventId = event.eventIdentifier, excludingEventIds.contains(eventId) {
                return false
            }

            // Check for overlap with non-focus-block events only
            let eventStart = event.startDate!
            let eventEnd = event.endDate!
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }
}
class FocusBlockManager: ObservableObject {
    @Published var focusBlocks: [FocusBlock] = []
    private let saveKey = "focusBlocks.v1"
    private var saveTimer: Timer?
    var calendarManager: CalendarManager?

    // Energy profile management
    @Published var energyProfiles: [Int: EnergyProfile] = [:]
    private let energyProfilesKey = "energyProfiles.v1"

    // Activity-specific energy profiles
    @Published var activityEnergyProfiles: [FocusBlockType: [Int: EnergyProfile]] = [:]
    private let activityEnergyProfilesKey = "activityEnergyProfiles.v1"

    // Energy insights and analytics
    @Published var weeklyEnergyPatterns: [String: Double] = [:]
    @Published var energyInsights: [EnergyInsight] = []

    init(calendarManager: CalendarManager? = nil) {
        self.calendarManager = calendarManager
        loadFocusBlocks()
        loadEnergyProfiles()
        loadActivityEnergyProfiles()
        generateEnergyInsights()
    }

    func setCalendarManager(_ calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    struct FocusBlock: Codable, Identifiable {
        let id: UUID
        let title: String
        let startTime: Date
        let duration: TimeInterval
        let tcmPhase: String
        let type: FocusBlockType
        let eventIdentifier: String? // For calendar sync
        let reminderOffsetMinutes: Int? // For notifications
        let createdAt: Date

        // Energy feedback data
        var reportedEnergyLevel: Int? // 1-5 scale
        var contextTags: [ContextTag] = []
        var feedbackSubmittedAt: Date?

        // Computed properties
        var endTime: Date {
            return startTime.addingTimeInterval(duration)
        }

        init(title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil) {
            self.id = UUID()
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = Date()
        }

        // Copy constructor with modified start time
        init(copying existing: FocusBlock, newStartTime: Date) {
            self.id = existing.id
            self.title = existing.title
            self.startTime = newStartTime
            self.duration = existing.duration
            self.tcmPhase = existing.tcmPhase
            self.type = existing.type
            self.eventIdentifier = existing.eventIdentifier
            self.reminderOffsetMinutes = existing.reminderOffsetMinutes
            self.createdAt = existing.createdAt
        }

        var status: FocusBlockStatus {
            let now = Date()
            if now >= startTime && now <= endTime {
                return .active
            } else if now > endTime {
                return .completed
            } else {
                return .scheduled
            }
        }
    }

    enum FocusBlockType: String, CaseIterable, Codable {
        case deepWork = "Deep Work"
        case creative = "Creative"
        case admin = "Admin"
        case learning = "Learning"
        case meeting = "Meeting"
        case exercise = "Exercise"

        var icon: String {
            switch self {
            case .deepWork: return "brain.head.profile"
            case .creative: return "paintbrush.fill"
            case .admin: return "doc.text.fill"
            case .learning: return "book.fill"
            case .meeting: return "person.2.fill"
            case .exercise: return "figure.run"
            }
        }

        var color: Color {
            switch self {
            case .deepWork: return .blue
            case .creative: return .purple
            case .admin: return .orange
            case .learning: return .green
            case .meeting: return .red
            case .exercise: return .pink
            }
        }
    }

    enum ContextTag: String, CaseIterable, Codable {
        // Sleep factors
        case goodSleep = "Good Sleep"
        case poorSleep = "Poor Sleep"
        case earlyWakeup = "Early Wakeup"

        // Physical factors
        case hadCoffee = "Had Coffee"
        case postMeal = "Post Meal"
        case dehydrated = "Dehydrated"
        case exercised = "Exercised Today"

        // Mental factors
        case stressed = "Stressed"
        case motivated = "Motivated"
        case distracted = "Distracted"
        case flowState = "In Flow"

        // Environmental
        case noisyEnvironment = "Noisy"
        case perfectSetup = "Perfect Setup"
        case interruptions = "Many Interruptions"

        var icon: String {
            switch self {
            case .goodSleep: return "bed.double.fill"
            case .poorSleep: return "bed.double"
            case .earlyWakeup: return "sun.min"
            case .hadCoffee: return "cup.and.saucer.fill"
            case .postMeal: return "fork.knife"
            case .dehydrated: return "drop"
            case .exercised: return "figure.run"
            case .stressed: return "exclamationmark.triangle.fill"
            case .motivated: return "flame.fill"
            case .distracted: return "brain.head.profile"
            case .flowState: return "bolt.fill"
            case .noisyEnvironment: return "speaker.wave.2.fill"
            case .perfectSetup: return "checkmark.circle.fill"
            case .interruptions: return "phone.fill"
            }
        }

        var color: Color {
            switch self {
            case .goodSleep, .perfectSetup, .motivated, .flowState: return .green
            case .poorSleep, .stressed, .noisyEnvironment, .interruptions, .distracted: return .red
            case .hadCoffee, .exercised: return .blue
            case .earlyWakeup, .postMeal: return .orange
            case .dehydrated: return .cyan
            }
        }
    }

    struct EnergyProfile: Codable {
        let hour: Int
        var avgReportedScore: Double
        var samples: Int
        var lastUpdated: Date

        init(hour: Int) {
            self.hour = hour
            self.avgReportedScore = 3.0 // Default to middle energy
            self.samples = 0
            self.lastUpdated = Date()
        }

        mutating func addFeedback(score: Int) {
            let weight = 1.0
            let timeDecayFactor = max(0.1, 1.0 - (Date().timeIntervalSince(lastUpdated) / (30 * 24 * 3600))) // 30 day decay

            avgReportedScore = (avgReportedScore * Double(samples) * timeDecayFactor + Double(score) * weight) / (Double(samples) * timeDecayFactor + weight)
            samples += 1
            lastUpdated = Date()
        }
    }

    struct EnergyInsight: Identifiable, Codable {
        let id: UUID
        let type: InsightType
        let title: String
        let message: String
        let confidence: Double // 0.0-1.0
        let actionable: Bool
        let createdAt: Date
        let relevantHours: [Int]
        let relevantTags: [ContextTag]

        init(type: InsightType, title: String, message: String, confidence: Double, actionable: Bool = true, relevantHours: [Int] = [], relevantTags: [ContextTag] = []) {
            self.id = UUID()
            self.type = type
            self.title = title
            self.message = message
            self.confidence = confidence
            self.actionable = actionable
            self.createdAt = Date()
            self.relevantHours = relevantHours
            self.relevantTags = relevantTags
        }
    }

    enum InsightType: String, Codable, CaseIterable {
        case energyPeak = "Energy Peak"
        case energyDip = "Energy Dip"
        case contextualPattern = "Contextual Pattern"
        case activityMismatch = "Activity Mismatch"
        case weeklyPattern = "Weekly Pattern"
        case improvement = "Improvement"

        var icon: String {
            switch self {
            case .energyPeak: return "arrow.up.circle.fill"
            case .energyDip: return "arrow.down.circle.fill"
            case .contextualPattern: return "lightbulb.fill"
            case .activityMismatch: return "exclamationmark.triangle.fill"
            case .weeklyPattern: return "calendar.circle.fill"
            case .improvement: return "checkmark.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .energyPeak, .improvement: return .green
            case .energyDip, .activityMismatch: return .orange
            case .contextualPattern, .weeklyPattern: return .blue
            }
        }
    }

    enum FocusBlockStatus {
        case scheduled
        case active
        case completed
    }

    // MARK: - Persistence Methods

    private func loadFocusBlocks() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            print("📋 No saved focus blocks found")
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            focusBlocks = try decoder.decode([FocusBlock].self, from: data)
            print("📋 Loaded \(focusBlocks.count) focus blocks")

            // Clean up old blocks (older than 7 days)
            self.cleanupOldBlocks()
        } catch {
            print("📋 Error loading focus blocks: \(error)")
            focusBlocks = []
        }
    }

    private func saveFocusBlocks() {
        // Debounce saves to avoid excessive writes
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            self.performSave()
        }
    }

    private func performSave() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(focusBlocks)
            UserDefaults.standard.set(data, forKey: saveKey)
            print("📋 Saved \(focusBlocks.count) focus blocks")
        } catch {
            print("📋 Error saving focus blocks: \(error)")
        }
    }

    private func cleanupOldBlocks() {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let initialCount = focusBlocks.count
        focusBlocks.removeAll { block in
            block.endTime < sevenDaysAgo
        }

        if focusBlocks.count != initialCount {
            print("📋 Cleaned up \(initialCount - focusBlocks.count) old focus blocks")
            saveFocusBlocks()
        }
    }

    // MARK: - CRUD Operations

    func addFocusBlock(_ block: FocusBlock) {
        var newBlock = block

        // Add to calendar if calendar manager is available
        if let calendarManager = calendarManager {
            if let eventIdentifier = calendarManager.addFocusBlockToCalendar(block) {
                // Create new block with calendar event identifier
                newBlock = FocusBlock(
                    title: block.title,
                    startTime: block.startTime,
                    duration: block.duration,
                    tcmPhase: block.tcmPhase,
                    type: block.type,
                    eventIdentifier: eventIdentifier,
                    reminderOffsetMinutes: block.reminderOffsetMinutes
                )
            }
        }

        focusBlocks.append(newBlock)
        focusBlocks.sort { $0.startTime < $1.startTime }
        saveFocusBlocks()
        print("📋 Added focus block: \(newBlock.title) at \(newBlock.startTime)")
    }

    func updateFocusBlock(_ block: FocusBlock) {
        if let index = focusBlocks.firstIndex(where: { $0.id == block.id }) {
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(block)
            }

            focusBlocks[index] = block
            focusBlocks.sort { $0.startTime < $1.startTime }
            saveFocusBlocks()
            print("📋 Updated focus block: \(block.title)")
        }
    }

    func deleteFocusBlock(_ block: FocusBlock) {
        // Remove from calendar if calendar manager is available
        if let calendarManager = calendarManager {
            _ = calendarManager.removeFocusBlockFromCalendar(block)
        }

        focusBlocks.removeAll { $0.id == block.id }
        saveFocusBlocks()
        print("📋 Deleted focus block: \(block.title)")
    }

    func deleteFocusBlock(withId id: UUID) {
        // Find the block first to remove from calendar
        if let block = focusBlocks.first(where: { $0.id == id }) {
            if let calendarManager = calendarManager {
                _ = calendarManager.removeFocusBlockFromCalendar(block)
            }
        }

        focusBlocks.removeAll { $0.id == id }
        saveFocusBlocks()
        print("📋 Deleted focus block with ID: \(id)")
    }

    // MARK: - Conflict Detection

    func hasConflict(startTime: Date, duration: TimeInterval, excludingId: UUID? = nil) -> Bool {
        let endTime = startTime.addingTimeInterval(duration)

        // Check conflicts with existing focus blocks
        let focusBlockConflict = focusBlocks.contains { block in
            // Skip the block we're editing
            if let excludingId = excludingId, block.id == excludingId {
                return false
            }

            // Only check conflicts on the same day
            guard Calendar.current.isDate(startTime, inSameDayAs: block.startTime) else {
                return false
            }

            // Check for time overlap: two intervals overlap if max(start1, start2) < min(end1, end2)
            let overlapStart = max(startTime, block.startTime)
            let overlapEnd = min(endTime, block.endTime)
            return overlapStart < overlapEnd
        }

        // Only check calendar conflicts if we have a calendar manager and we're scheduling for today
        // AND we don't already have a focus block conflict (to avoid double-counting)
        let calendarConflict: Bool
        if !focusBlockConflict, // Only check calendar if no focus block conflict
           let calendarManager = calendarManager,
           Calendar.current.isDateInToday(startTime) {

            // Get list of focus block event IDs to exclude (avoid conflicts with our own events)
            let focusBlockEventIds = focusBlocks.compactMap { $0.eventIdentifier }

            // Use improved calendar conflict detection that excludes focus block events
            calendarConflict = calendarManager.hasCalendarConflictExcluding(
            startTime: startTime,
            duration: duration,
                excludingEventIds: Set(focusBlockEventIds)
            )
        } else {
            calendarConflict = false
        }

        let hasConflict = focusBlockConflict || calendarConflict

        // Reduced debug logging - only log when there's an actual conflict and it's a new check
        if hasConflict {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            print("⚠️ Conflict: \(formatter.string(from: startTime))-\(formatter.string(from: endTime)) (FB:\(focusBlockConflict) CAL:\(calendarConflict))")
        }

        return hasConflict
    }

    func getUpcomingBlocks() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { $0.endTime > now }
    }

    func getActiveBlock() -> FocusBlock? {
        let now = Date()
        return focusBlocks.first { block in
            now >= block.startTime && now <= block.endTime
        }
    }

    // MARK: - Smart Suggestions

    func getNextAvailableSlot(duration: TimeInterval = 90 * 60, preferredTimes: [Int] = [9, 15, 19]) -> Date {
        let now = Date()
        let calendar = Calendar.current

        // Try today first
        for hour in preferredTimes {
            if let slot = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) {
                if slot > now && !hasConflict(startTime: slot, duration: duration) {
                    return slot
                }
            }
        }

        // Try tomorrow at 9 AM
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           let slot = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
            return slot
        }

        // Fallback to now + 1 hour
        return now.addingTimeInterval(3600)
    }

    func getTCMRecommendation(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)
        switch hour {
        case 9..<11: return "Spleen Time - Peak mental clarity"
        case 11..<13: return "Heart Time - Social interactions"
        case 13..<15: return "Small Intestine Time - Processing work"
        case 15..<17: return "Bladder Time - Deep focus"
        case 17..<19: return "Kidney Time - Creative work"
        case 19..<21: return "Pericardium Time - Reflection"
        default: return "Energy transition period"
        }
    }

    // MARK: - Energy Profile Management

    private func loadEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: energyProfilesKey) else {
            print("📊 No stored energy profiles found")
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            energyProfiles = try decoder.decode([Int: EnergyProfile].self, from: data)
            print("📊 Loaded \(energyProfiles.count) energy profiles")
        } catch {
            print("📊 Error loading energy profiles: \(error)")
            energyProfiles = [:]
        }
    }

    private func saveEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(energyProfiles)
            UserDefaults.standard.set(data, forKey: energyProfilesKey)
            print("📊 Saved \(energyProfiles.count) energy profiles")
        } catch {
            print("📊 Error saving energy profiles: \(error)")
        }
    }

    func submitEnergyFeedback(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag]) {
        // Find and update the focus block
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            focusBlocks[index].reportedEnergyLevel = energyLevel
            focusBlocks[index].contextTags = contextTags
            focusBlocks[index].feedbackSubmittedAt = Date()
            saveFocusBlocks()

            // Update energy profile
            let hour = Calendar.current.component(.hour, from: focusBlocks[index].startTime)
            updateEnergyProfile(for: hour, with: energyLevel)

            print("📊 Submitted energy feedback for block: \(focusBlocks[index].title), Energy: \(energyLevel), Tags: \(contextTags.map { $0.rawValue })")
        }
    }

    private func updateEnergyProfile(for hour: Int, with energyLevel: Int) {
        if energyProfiles[hour] == nil {
            energyProfiles[hour] = EnergyProfile(hour: hour)
        }
        energyProfiles[hour]?.addFeedback(score: energyLevel)
        saveEnergyProfiles()
    }

    func getPersonalizedEnergyScore(for hour: Int) -> Double {
        let systemScore = getSystemEnergyScore(for: hour)

        guard let userProfile = energyProfiles[hour], userProfile.samples > 0 else {
            return systemScore
        }

        // Dynamic blending ratio: start with 10% user data, grow to 40% with more samples
        let maxUserWeight = 0.4
        let blendRatio = min(maxUserWeight, Double(userProfile.samples) / 20.0 * maxUserWeight)

        let blendedScore = (1.0 - blendRatio) * systemScore + blendRatio * userProfile.avgReportedScore
        return blendedScore
    }

    private func getSystemEnergyScore(for hour: Int) -> Double {
        // Convert existing energy level labels to numeric scores
        switch hour {
        case 0..<6: return 1.5  // Very Low to Low
        case 6..<9: return 2.5  // Low to Medium
        case 9..<11: return 4.5 // High (Peak mental clarity)
        case 11..<13: return 4.0 // High
        case 13..<15: return 3.0 // Medium
        case 15..<17: return 4.0 // High (Deep focus)
        case 17..<19: return 3.5 // Medium-High
        case 19..<21: return 2.5 // Medium
        case 21..<24: return 1.5 // Low
        default: return 3.0 // Default medium
        }
    }

    func getCompletedBlocksAwaitingFeedback() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { block in
            let blockEndTime = block.startTime.addingTimeInterval(block.duration)
            return blockEndTime < now && // Block has ended
                   now.timeIntervalSince(blockEndTime) < 3600 && // Within 1 hour of completion
                   block.reportedEnergyLevel == nil // No feedback yet
        }
    }

    // MARK: - Phase 3: Activity-Specific Learning & Advanced Analytics

    private func loadActivityEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: activityEnergyProfilesKey) else {
            print("📊 No stored activity energy profiles found")
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            activityEnergyProfiles = try decoder.decode([FocusBlockType: [Int: EnergyProfile]].self, from: data)
            print("📊 Loaded activity profiles for \(activityEnergyProfiles.count) activity types")
        } catch {
            print("📊 Error loading activity energy profiles: \(error)")
            activityEnergyProfiles = [:]
        }
    }

    private func saveActivityEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(activityEnergyProfiles)
            UserDefaults.standard.set(data, forKey: activityEnergyProfilesKey)
            print("📊 Saved activity profiles for \(activityEnergyProfiles.count) activity types")
        } catch {
            print("📊 Error saving activity energy profiles: \(error)")
        }
    }

    func submitEnergyFeedbackEnhanced(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag]) {
        // Find and update the focus block
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]
            focusBlocks[index].reportedEnergyLevel = energyLevel
            focusBlocks[index].contextTags = contextTags
            focusBlocks[index].feedbackSubmittedAt = Date()
            saveFocusBlocks()

            // Update general energy profile
            let hour = Calendar.current.component(.hour, from: block.startTime)
            updateEnergyProfile(for: hour, with: energyLevel)

            // Update activity-specific energy profile
            updateActivityEnergyProfile(for: block.type, hour: hour, energyLevel: energyLevel)

            // Analyze context patterns
            analyzeContextPatterns(energyLevel: energyLevel, tags: contextTags, activityType: block.type, hour: hour)

            // Regenerate insights
            generateEnergyInsights()

            print("📊 Enhanced energy feedback submitted for \(block.title)")
        }
    }

    private func updateActivityEnergyProfile(for activityType: FocusBlockType, hour: Int, energyLevel: Int) {
        if activityEnergyProfiles[activityType] == nil {
            activityEnergyProfiles[activityType] = [:]
        }

        if activityEnergyProfiles[activityType]![hour] == nil {
            activityEnergyProfiles[activityType]![hour] = EnergyProfile(hour: hour)
        }

        activityEnergyProfiles[activityType]![hour]?.addFeedback(score: energyLevel)
        saveActivityEnergyProfiles()
    }

    func getActivitySpecificEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double {
        // Try activity-specific profile first
        if let activityProfile = activityEnergyProfiles[activityType]?[hour], activityProfile.samples > 0 {
            let systemScore = getSystemEnergyScore(for: hour)
            let blendRatio = min(0.6, Double(activityProfile.samples) / 15.0 * 0.6) // Up to 60% for activity-specific
            return (1.0 - blendRatio) * systemScore + blendRatio * activityProfile.avgReportedScore
        }

        // Fall back to general personalized score
        return getPersonalizedEnergyScore(for: hour)
    }

    private func analyzeContextPatterns(energyLevel: Int, tags: [ContextTag], activityType: FocusBlockType, hour: Int) {
        // Store context correlation data for future pattern analysis
        let contextKey = "\(activityType.rawValue)_\(hour)"

        // Simple pattern detection: if consistently low energy with specific tags
        let recentBlocks = focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, equalTo: Date(), toGranularity: .weekOfYear) &&
            block.type == activityType &&
            block.reportedEnergyLevel != nil
        }

        if recentBlocks.count >= 3 {
            let avgEnergyForActivity = recentBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / recentBlocks.count

            if avgEnergyForActivity < 3 && energyLevel >= 4 {
                // User is improving for this activity
                createImprovementInsight(for: activityType, hour: hour, improvement: Double(energyLevel - avgEnergyForActivity))
            }
        }
    }

    func generateEnergyInsights() {
        energyInsights.removeAll()

        // Generate various types of insights
        generateEnergyPeakInsights()
        generateContextualPatternInsights()
        generateActivityMismatchInsights()
        generateWeeklyPatternInsights()

        // Sort by confidence and recency
        energyInsights.sort { $0.confidence > $1.confidence }

        // Limit to top 10 insights to avoid overwhelming user
        if energyInsights.count > 10 {
            energyInsights = Array(energyInsights.prefix(10))
        }

        print("📊 Generated \(energyInsights.count) energy insights")
    }

    private func generateEnergyPeakInsights() {
        guard !energyProfiles.isEmpty else { return }

        let sortedHours = energyProfiles.sorted { $0.value.avgReportedScore > $1.value.avgReportedScore }

        if let bestHour = sortedHours.first, bestHour.value.samples >= 3 {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Your Peak Energy Hour",
                message: "You consistently report highest energy at \(bestHour.key):00. Consider scheduling important tasks during this time.",
                confidence: min(0.9, Double(bestHour.value.samples) / 10.0),
                relevantHours: [bestHour.key]
            )
            energyInsights.append(insight)
        }

        if let worstHour = sortedHours.last, worstHour.value.samples >= 3 && worstHour.value.avgReportedScore < 2.5 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Consistent Energy Dip",
                message: "You often report low energy around \(worstHour.key):00. Consider lighter tasks or a break during this time.",
                confidence: min(0.8, Double(worstHour.value.samples) / 8.0),
                relevantHours: [worstHour.key]
            )
            energyInsights.append(insight)
        }
    }

    private func generateContextualPatternInsights() {
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < 14 * 24 * 3600 // Last 2 weeks
        }

        // Analyze coffee correlation
        let coffeeBlocks = recentBlocks.filter { $0.contextTags.contains(.hadCoffee) }
        let nonCoffeeBlocks = recentBlocks.filter { !$0.contextTags.contains(.hadCoffee) }

        if coffeeBlocks.count >= 3 && nonCoffeeBlocks.count >= 3 {
            let coffeeAvg = coffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / coffeeBlocks.count
            let nonCoffeeAvg = nonCoffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / nonCoffeeBlocks.count

            if coffeeAvg - nonCoffeeAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Coffee Boost Pattern",
                    message: "Your energy tends to be \(coffeeAvg - nonCoffeeAvg) points higher when you've had coffee. Consider timing your caffeine intake strategically.",
                    confidence: 0.7,
                    relevantTags: [.hadCoffee]
                )
                energyInsights.append(insight)
            }
        }

        // Analyze sleep correlation
        let goodSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.goodSleep) }
        let poorSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.poorSleep) }

        if goodSleepBlocks.count >= 2 && poorSleepBlocks.count >= 2 {
            let goodSleepAvg = goodSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / goodSleepBlocks.count
            let poorSleepAvg = poorSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / poorSleepBlocks.count

            if goodSleepAvg - poorSleepAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep Quality Impact",
                    message: "Good sleep significantly boosts your energy (+\(goodSleepAvg - poorSleepAvg) points). Prioritizing sleep quality will improve your focus sessions.",
                    confidence: 0.8,
                    relevantTags: [.goodSleep, .poorSleep]
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateActivityMismatchInsights() {
        for (activityType, hourProfiles) in activityEnergyProfiles {
            for (hour, profile) in hourProfiles where profile.samples >= 3 {
                let systemScore = getSystemEnergyScore(for: hour)
                let userScore = profile.avgReportedScore

                if abs(systemScore - userScore) > 1.5 {
                    let direction = userScore > systemScore ? "higher" : "lower"
                    let insight = EnergyInsight(
                        type: .activityMismatch,
                        title: "Personal \(activityType.rawValue) Pattern",
                        message: "You report \(direction) energy for \(activityType.rawValue.lowercased()) at \(hour):00 than expected. Your personal rhythm differs from the standard pattern.",
                        confidence: min(0.7, Double(profile.samples) / 5.0),
                        relevantHours: [hour]
                    )
                    energyInsights.append(insight)
                }
            }
        }
    }
    private func generateWeeklyPatternInsights() {
        let calendar = Calendar.current
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < 28 * 24 * 3600 // Last 4 weeks
        }

        var weekdayEnergyMap: [Int: [Int]] = [:] // weekday -> [energy levels]

        for block in recentBlocks {
            guard let energyLevel = block.reportedEnergyLevel else { continue }
            let weekday = calendar.component(.weekday, from: block.startTime)

            if weekdayEnergyMap[weekday] == nil {
                weekdayEnergyMap[weekday] = []
            }
            weekdayEnergyMap[weekday]!.append(energyLevel)
        }

        let weekdayAverages = weekdayEnergyMap.compactMapValues { levels in
            levels.count >= 2 ? Double(levels.reduce(0, +)) / Double(levels.count) : nil
        }

        if let bestWeekday = weekdayAverages.max(by: { $0.value < $1.value }),
           let worstWeekday = weekdayAverages.min(by: { $0.value < $1.value }),
           bestWeekday.value - worstWeekday.value > 1.0 {

            let bestDayName = calendar.weekdaySymbols[bestWeekday.key - 1]
            let worstDayName = calendar.weekdaySymbols[worstWeekday.key - 1]

            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Weekly Energy Rhythm",
                message: "Your energy peaks on \(bestDayName) and dips on \(worstDayName). Plan intensive tasks earlier in the week.",
                confidence: 0.6
            )
            energyInsights.append(insight)
        }
    }

    private func createImprovementInsight(for activityType: FocusBlockType, hour: Int, improvement: Double) {
        let insight = EnergyInsight(
            type: .improvement,
            title: "Energy Improvement Detected",
            message: "Your energy for \(activityType.rawValue.lowercased()) at \(hour):00 has improved by \(String(format: "%.1f", improvement)) points recently. Great progress!",
            confidence: 0.8,
            relevantHours: [hour]
        )
        energyInsights.append(insight)
    }

    // Enhanced suggestion system with intelligent nudging
    func getIntelligentSuggestions(for date: Date = Date()) -> [IntelligentSuggestion] {
        var suggestions: [IntelligentSuggestion] = []

        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: date)

        // Suggest optimal times based on personal energy patterns
        for activityType in FocusBlockType.allCases {
            if let optimalHour = findOptimalTimeForActivity(activityType, around: date) {
                let energyScore = getActivitySpecificEnergyScore(for: activityType, hour: optimalHour)

                if energyScore > 3.5 {
                    let suggestion = IntelligentSuggestion(
                        type: .optimalTiming,
                        activityType: activityType,
                        suggestedHour: optimalHour,
                        confidence: min(0.9, energyScore / 5.0),
                        reason: "Based on your personal energy patterns, \(optimalHour):00 is optimal for \(activityType.rawValue.lowercased())",
                        energyScore: energyScore
                    )
                    suggestions.append(suggestion)
                }
            }
        }

        // Context-based suggestions
        suggestions.append(contentsOf: generateContextBasedSuggestions())

        return suggestions.sorted { $0.confidence > $1.confidence }
    }

    private func findOptimalTimeForActivity(_ activityType: FocusBlockType, around date: Date) -> Int? {
        // Check activity-specific profiles first
        if let activityProfiles = activityEnergyProfiles[activityType], !activityProfiles.isEmpty {
            return activityProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        // Fall back to general energy patterns
        if !energyProfiles.isEmpty {
            return energyProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        return nil
    }

    private func generateContextBasedSuggestions() -> [IntelligentSuggestion] {
        var suggestions: [IntelligentSuggestion] = []

        // Analyze recent patterns for context-based suggestions
        let recentBlocks = focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < 7 * 24 * 3600 // Last week
        }

        let lowEnergyBlocks = recentBlocks.filter { ($0.reportedEnergyLevel ?? 3) < 3 }

        if lowEnergyBlocks.count >= 2 {
            let commonTags = findMostCommonTags(in: lowEnergyBlocks)

            if commonTags.contains(.poorSleep) {
                let suggestion = IntelligentSuggestion(
                    type: .contextualNudge,
                    activityType: .admin, // Lighter tasks
                    suggestedHour: Calendar.current.component(.hour, from: Date()) + 1,
                    confidence: 0.7,
                    reason: "You've reported poor sleep recently. Consider lighter tasks and focus on sleep hygiene tonight.",
                    energyScore: 2.0
                )
                suggestions.append(suggestion)
            }
        }

        return suggestions
    }

    private func findMostCommonTags(in blocks: [FocusBlock]) -> [ContextTag] {
        var tagCounts: [ContextTag: Int] = [:]

        for block in blocks {
            for tag in block.contextTags {
                tagCounts[tag, default: 0] += 1
            }
        }

        return tagCounts.filter { $0.value >= 2 }.map { $0.key }
    }

    struct IntelligentSuggestion: Identifiable {
        let id = UUID()
        let type: SuggestionType
        let activityType: FocusBlockType
        let suggestedHour: Int
        let confidence: Double
        let reason: String
        let energyScore: Double

        enum SuggestionType {
            case optimalTiming
            case contextualNudge
            case energyBoost
        }
    }
}

// MARK: - Circular Energy Clock View (Integrated with Energy Feedback)
struct CircularEnergyClockView: View {
    let timeSlots: [EnergyTimeSlot]
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var selectedHour: Int? = nil
    @State private var showingAddFocusBlock = false
    @State private var schedulingHour: Int = 9

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Text("Energy-Optimized Schedule")
                    .font(.headline)
                    .foregroundColor(.primaryRed)

                    Spacer()

                    Button(action: {
                        showingAddFocusBlock = true
                    }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.primaryRed)
                    }
                }

                Text("Tap hours to schedule focus blocks")
                    .font(.caption)
                    .foregroundColor(.secondary)

                ZStack {
                    // Clean background circle
                    Circle()
                        .stroke(Color.gray.opacity(0.1), lineWidth: 1)
                        .frame(width: 300, height: 300)

                    ClockTickMarksView(radius: 150)
                    MinuteTickMarksView(radius: 132)
                    MinuteLabelsView(radius: 122)

                    // Hour numbers positioned around the circle with personalized energy
                    ForEach(0..<24, id: \.self) { hour in
                        PersonalizedHourView(
                            hour: hour,
                            focusBlockManager: focusBlockManager,
                            currentTime: currentTime,
                            selectedHour: selectedHour
                        )
                        .onTapGesture {
                            // Set up for scheduling
                            schedulingHour = hour
                            showingAddFocusBlock = true
                        }
                    }

                    // Current time indicator hand (arrow style)
                    RealTimeClockPointer(currentTime: currentTime, clockRadius: 150)
                }
                .frame(width: 300, height: 300)

                // Performance indicators legend
                HStack(spacing: 20) {
                    LegendItem(color: .green, label: "Optimal (80%+)")
                    LegendItem(color: .orange, label: "Good (60-79%)")
                    LegendItem(color: .red, label: "Suboptimal (<60%)")
                }
                .font(.caption2)
                .padding(.horizontal)
            }
            .padding()
        }
        .sheet(isPresented: $showingAddFocusBlock) {
            AddFocusBlockView(
                focusBlockManager: focusBlockManager,
                todayEvents: [],
                now: Calendar.current.date(bySettingHour: schedulingHour, minute: 0, second: 0, of: Date()) ?? Date()
            )
        }
    }
}

// MARK: - Personalized Hour View (Integrated with Energy Feedback)
struct PersonalizedHourView: View {
    let hour: Int
    @ObservedObject var focusBlockManager: FocusBlockManager
    let currentTime: Date
    let selectedHour: Int?

    var body: some View {
        let angle = Double(hour) * 15.0 - 90.0 // 0 hours at top, each hour is 15 degrees
        let distance: CGFloat = 120.0

        // Calculate position on circle
        let radians = angle * .pi / 180.0
        let xOffset = distance * Foundation.cos(radians)
        let yOffset = distance * Foundation.sin(radians)

        // Get personalized energy score
        let personalizedScore = focusBlockManager.getPersonalizedEnergyScore(for: hour)
        let energyColor = colorFromScore(personalizedScore)
        let performancePercentage = Int(personalizedScore / 5.0 * 100)

        // Check if there's a scheduled focus block at this hour
        let hasScheduledBlock = focusBlockManager.focusBlocks.contains { block in
            Calendar.current.component(.hour, from: block.startTime) == hour &&
            Calendar.current.isDateInToday(block.startTime)
        }

        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour

        ZStack {
            // Hour circle background
            Circle()
                .fill(energyColor.opacity(0.85))
                .frame(width: hasScheduledBlock ? 44 : 38, height: hasScheduledBlock ? 44 : 38)
                .overlay(
                    Circle()
                        .stroke(isCurrentHour ? Color.primaryRed : Color.white.opacity(0.6), lineWidth: isCurrentHour ? 3 : 1)
                )

            // Hour number
            Text("\(hour)")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)

            // Performance percentage (small text)
            if !hasScheduledBlock {
                Text("\(performancePercentage)%")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
                    .offset(y: 18)
            } else {
                // Scheduled indicator
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                    .offset(y: 18)
            }
        }
        .offset(x: xOffset, y: yOffset)
        .scaleEffect(isCurrentHour ? 1.1 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isCurrentHour)
    }

    private func colorFromScore(_ score: Double) -> Color {
        if score >= 4.0 { return .green }      // 80%+
        if score >= 3.0 { return .orange }     // 60-79%
        return .red                            // <60%
    }
}

struct CleanHourView: View {
    let hour: Int
    let timeSlots: [EnergyTimeSlot]
    let currentTime: Date
    let selectedHour: Int?

    var body: some View {
        let angle = Double(hour) * 15 - 90 // 360/24 = 15 degrees per hour, -90 to start at top
        let radius: CGFloat = 130
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        let isSelected = selectedHour == hour

        let energyColor = getEnergyColor(for: hour)

        VStack {
            Circle()
                .fill(energyColor.opacity(0.85))
                .frame(width: isCurrentHour ? 42 : (isSelected ? 36 : 32),
                       height: isCurrentHour ? 42 : (isSelected ? 36 : 32))
                .overlay(
                    Text("\(hour)")
                        .font(.system(size: isCurrentHour ? 18 : 16, weight: isCurrentHour ? .bold : .medium))
                        .foregroundColor(.white)
                )
                .shadow(color: isCurrentHour ? .primaryRed : .clear, radius: 4)
                .scaleEffect(isSelected ? 1.1 : 1.0)
                .animation(.spring(response: 0.3), value: isSelected)
        }
        .offset(x: Foundation.cos(angle * .pi / 180) * radius, y: Foundation.sin(angle * .pi / 180) * radius)
    }

    private func getEnergyColor(for hour: Int) -> Color {
        guard let slot = timeSlots.first(where: { $0.hour == hour }) else { return .gray }

        switch slot.level {
        case "High", "Medium-High": return .green
        case "Medium": return .orange
        case "Medium-Low", "Low", "Very Low": return .red
        default: return .gray
        }
    }
}

struct RealTimeClockPointer: View {
    let currentTime: Date
    let clockRadius: CGFloat

    var body: some View {
        GeometryReader { geometry in
            let calendar = Calendar.current
            let hour = calendar.component(.hour, from: currentTime)
            let minute = calendar.component(.minute, from: currentTime)
            let second = calendar.component(.second, from: currentTime)

            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2

            ZStack {
                ClockHandPath(radius: radius, lengthRatio: 0.40, width: 6, color: .primaryRed, angle: angleForHour(hour: hour, minute: minute))
                ClockHandPath(radius: radius, lengthRatio: 0.65, width: 4, color: .primary, angle: angleForMinute(minute: minute, second: second))
                SecondHandPath(radius: radius, lengthRatio: 0.85, color: .orange, angle: angleForSecond(second: second))
                Circle()
            .fill(Color.primaryRed)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.25), radius: 2)
            }
            .frame(width: size, height: size)
        }
        .frame(width: clockRadius * 2, height: clockRadius * 2)
    }

    private func angleForHour(hour: Int, minute: Int) -> Double {
        Double(hour % 24) * 15.0 + Double(minute) * 0.25 - 90.0
    }

    private func angleForMinute(minute: Int, second: Int) -> Double {
        Double(minute) * 6.0 + Double(second) * 0.1 - 90.0
    }

    private func angleForSecond(second: Int) -> Double {
        Double(second) * 6.0 - 90.0
    }
}

private struct ClockHandPath: View {
    let radius: CGFloat
    let lengthRatio: CGFloat
    let width: CGFloat
    let color: Color
    let angle: Double

    var body: some View {
        Path { path in
            let length = radius * lengthRatio
            let radians = angle * .pi / 180
            let start = CGPoint(x: radius, y: radius)
            let end = CGPoint(
                x: start.x + Foundation.cos(radians) * length,
                y: start.y + Foundation.sin(radians) * length
            )
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

private struct SecondHandPath: View {
    let radius: CGFloat
    let lengthRatio: CGFloat
    let color: Color
    let angle: Double

    var body: some View {
        let length = radius * lengthRatio
        let radians = angle * .pi / 180
        let start = CGPoint(x: radius, y: radius)
        let end = CGPoint(
            x: start.x + Foundation.cos(radians) * length,
            y: start.y + Foundation.sin(radians) * length
        )
        let headLength: CGFloat = 12
        let base = CGPoint(
            x: end.x - Foundation.cos(radians) * headLength,
            y: end.y - Foundation.sin(radians) * headLength
        )
        let perpendicular = radians + .pi / 2
        let headWidth = headLength * 0.6
        let left = CGPoint(
            x: base.x + Foundation.cos(perpendicular) * headWidth,
            y: base.y + Foundation.sin(perpendicular) * headWidth
        )
        let right = CGPoint(
            x: base.x - Foundation.cos(perpendicular) * headWidth,
            y: base.y - Foundation.sin(perpendicular) * headWidth
        )

        return ZStack {
            Path { path in
                path.move(to: start)
                path.addLine(to: base)
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))

            Path { path in
                path.move(to: end)
                path.addLine(to: left)
                path.addLine(to: right)
                path.closeSubpath()
            }
            .fill(color)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct ClockTickMarksView: View {
    let radius: CGFloat
    private let tickCount = 24

    var body: some View {
        ForEach(0..<tickCount, id: \.self) { index in
            let angle = Double(index) * 15.0 - 90.0
            let radians = angle * .pi / 180
            let tipRadius = radius - 8
            let baseRadius = radius - 20
            let baseHalfWidth: CGFloat = 6

            let tip = CGPoint(x: radius + Foundation.cos(radians) * tipRadius,
                              y: radius + Foundation.sin(radians) * tipRadius)
            let baseCenter = CGPoint(x: radius + Foundation.cos(radians) * baseRadius,
                                     y: radius + Foundation.sin(radians) * baseRadius)
            let perpendicular = radians + .pi / 2
            let baseLeft = CGPoint(x: baseCenter.x + Foundation.cos(perpendicular) * baseHalfWidth,
                                   y: baseCenter.y + Foundation.sin(perpendicular) * baseHalfWidth)
            let baseRight = CGPoint(x: baseCenter.x - Foundation.cos(perpendicular) * baseHalfWidth,
                                    y: baseCenter.y - Foundation.sin(perpendicular) * baseHalfWidth)

            Path { path in
                path.move(to: tip)
                path.addLine(to: baseLeft)
                path.addLine(to: baseRight)
                path.closeSubpath()
            }
            .fill(Color.gray.opacity(0.25))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct MinuteTickMarksView: View {
    let radius: CGFloat

    var body: some View {
        ForEach(0..<60, id: \.self) { minute in
            let angle = Double(minute) * 6.0 - 90.0
            let dotRadius: CGFloat = minute % 5 == 0 ? 3 : 2
            Circle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: dotRadius, height: dotRadius)
                .offset(x: Foundation.cos(angle * .pi / 180) * (radius - 30),
                        y: Foundation.sin(angle * .pi / 180) * (radius - 30))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct MinuteLabelsView: View {
    let radius: CGFloat

    var body: some View {
        ForEach(0..<12, id: \.self) { index in
            let minute = index * 5
            let angle = Double(minute) * 6.0 - 90.0
            Text("\(minute)")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.gray)
                .offset(x: Foundation.cos(angle * .pi / 180) * (radius - 34),
                        y: Foundation.sin(angle * .pi / 180) * (radius - 34))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct LegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .foregroundColor(.secondary)
        }
    }
}

struct SelectedHourDetailView: View {
    let slot: EnergyTimeSlot

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: slot.icon)
                    .foregroundColor(.primaryRed)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(slot.hour):00 - \(slot.activity)")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text("\(slot.level) Energy • \(slot.tcmPhase)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            Text(slot.description)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primaryRed.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Enhanced Energy-Schedule Interface
struct EnhancedEnergyScheduleView: View {
    let timeSlots: [EnergyTimeSlot]
    let focusBlocks: [FocusBlockManager.FocusBlock]
    let currentTime: Date
    @State private var selectedHour: Int? = nil
    @State private var showingSchedulingMode = false
    @State private var potentialActivityType: ActivityType = .deepWork
    @State private var showingPerformanceImpact = false

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Energy-Optimized Schedule")
                            .font(.headline)
                            .foregroundColor(.primaryRed)
                        Text("Tap hours to see performance impact")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        showingSchedulingMode.toggle()
                        HapticManager.shared.impact(style: .light)
                    }) {
                        Image(systemName: showingSchedulingMode ? "xmark.circle.fill" : "plus.circle.fill")
                            .foregroundColor(.primaryRed)
                            .font(.title2)
                    }
                }

                ZStack {
                    // Energy background circle
                    Circle()
                        .stroke(Color.gray.opacity(0.1), lineWidth: 2)
                        .frame(width: 320, height: 320)

                    ClockTickMarksView(radius: 160)
                    MinuteTickMarksView(radius: 140)
                    MinuteLabelsView(radius: 130)

                    // Hour slots with energy levels
                    ForEach(0..<24, id: \.self) { hour in
                        EnhancedHourView(
                            hour: hour,
                            timeSlots: timeSlots,
                            focusBlocks: focusBlocks,
                            currentTime: currentTime,
                            selectedHour: selectedHour,
                            schedulingMode: showingSchedulingMode,
                            potentialActivity: potentialActivityType
                        )
                        .onTapGesture {
                            if showingSchedulingMode {
                                showPerformanceImpactForHour(hour)
                            } else {
                                selectedHour = selectedHour == hour ? nil : hour
                            }
                        }
                    }

                    // Current time indicator with enhanced styling
                    RealTimeClockPointer(currentTime: currentTime, clockRadius: 160)

                    // Scheduling mode overlay
                    if showingSchedulingMode {
                        SchedulingAssistantOverlay(
                            activityType: $potentialActivityType,
                            timeSlots: timeSlots,
                            focusBlocks: focusBlocks
                        )
                    }
                }
                .frame(width: 320, height: 320)

                // Activity type selector (when in scheduling mode)
                if showingSchedulingMode {
                    ActivityTypeSelector(selectedType: $potentialActivityType)
                        .transition(.opacity)
                }

                // Performance legend with optimization indicators
                EnhancedPerformanceLegend()

                // Selected hour details with performance impact
                if let selectedHour = selectedHour,
                   let slot = timeSlots.first(where: { $0.hour == selectedHour }) {
                    EnhancedHourDetailView(
                        slot: slot,
                        focusBlocks: focusBlocks,
                        potentialActivity: potentialActivityType,
                        schedulingMode: showingSchedulingMode
                    )
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.3), value: selectedHour)
                }
            }
            .padding()
        }
    }

    private func showPerformanceImpactForHour(_ hour: Int) {
        selectedHour = hour
        showingPerformanceImpact = true
        HapticManager.shared.impact(style: .medium)
    }
}
// MARK: - Enhanced Hour View with Scheduling Overlay
struct EnhancedHourView: View {
    let hour: Int
    let timeSlots: [EnergyTimeSlot]
    let focusBlocks: [FocusBlockManager.FocusBlock]
    let currentTime: Date
    let selectedHour: Int?
    let schedulingMode: Bool
    let potentialActivity: ActivityType

    var body: some View {
        let angle = Double(hour) * 15 - 90 // 360/24 = 15 degrees per hour, -90 to start at top
        let radius: CGFloat = 140
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        let isSelected = selectedHour == hour
        let energyColor = getEnergyColor(for: hour)
        let hasScheduledBlock = focusBlocks.contains { block in
            Calendar.current.component(.hour, from: block.startTime) == hour
        }
        let performanceScore = getPerformanceScore(for: hour, activity: potentialActivity)
        let displayColor = colorFromScore(performanceScore)

        VStack {
            ZStack {
                // Background circle matching energy/performance color
                Circle()
                    .fill(displayColor.opacity(0.9))
                    .frame(width: frameSize, height: frameSize)

                // Scheduled highlight ring
                if hasScheduledBlock {
                    Circle()
                        .stroke(Color.white, lineWidth: 3)
                        .frame(width: frameSize, height: frameSize)
                }

                // Hour label
                Text("\(hour)")
                    .font(.system(size: fontSize, weight: isCurrentHour ? .bold : .medium))
                    .foregroundColor(.white)

                // Performance score indicator
                if schedulingMode {
                    Text(performanceScore > 0 ? "\(Int(performanceScore))%" : "")
                            .font(.system(size: 8, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                        .offset(y: frameSize / 2 - 10)
                }
            }
            .shadow(color: isCurrentHour ? .primaryRed.opacity(0.5) : .clear, radius: 6)
            .scaleEffect(isSelected ? 1.2 : (isCurrentHour ? 1.1 : 1.0))
            .animation(.spring(response: 0.3), value: isSelected)
        }
        .offset(x: Foundation.cos(angle * .pi / 180) * radius, y: Foundation.sin(angle * .pi / 180) * radius)
    }

    private var frameSize: CGFloat {
        if Calendar.current.component(.hour, from: currentTime) == hour { return 42 }
        if selectedHour == hour { return 36 }
        return 32
    }

    private var fontSize: CGFloat {
        if Calendar.current.component(.hour, from: currentTime) == hour { return 18 }
        if selectedHour == hour { return 16 }
        return 14
    }

    private func colorFromScore(_ score: Double) -> Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }

    private func getEnergyColor(for hour: Int) -> Color {
        guard let slot = timeSlots.first(where: { $0.hour == hour }) else { return .gray }
        switch slot.level {
        case "High", "Medium-High": return .green
        case "Medium": return .orange
        case "Medium-Low", "Low", "Very Low": return .red
        default: return .gray
        }
    }

    private func getPerformanceScore(for hour: Int, activity: ActivityType) -> Double {
        guard let slot = timeSlots.first(where: { $0.hour == hour }) else { return 0 }

        let energyCompatibility = calculateEnergyCompatibility(
            energyLevel: slot.level,
            activityType: activity
        )

        return energyCompatibility * 100
    }

    private func calculateEnergyCompatibility(energyLevel: String, activityType: ActivityType) -> Double {
        let energyScore = getEnergyLevelScore(energyLevel)
        let activityRequirement = getActivityEnergyRequirement(activityType)

        // Calculate compatibility (closer match = higher score)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0 // Maximum possible difference
        let compatibility = 1.0 - (difference / maxDifference)

        return max(0.0, compatibility)
    }

    private func getEnergyLevelScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0  // Requires high energy
        case .physical: return 6.0  // Requires high energy
        case .learning: return 5.0  // Requires medium-high energy
        case .administrative: return 4.0  // Requires medium energy
        case .social: return 4.0  // Requires medium energy
        case .recovery: return 2.0  // Requires low energy
        case .meal: return 3.0  // Requires medium-low energy
        case .sleep: return 1.0  // Requires very low energy
        }
    }
}
// MARK: - Activity Type Selector for Scheduling Mode
struct ActivityTypeSelector: View {
    @Binding var selectedType: ActivityType

    private let activityTypes: [ActivityType] = [
        .deepWork, .administrative, .physical, .social, .learning, .recovery
    ]

    var body: some View {
        VStack(spacing: 8) {
            Text("What would you like to schedule?")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(activityTypes, id: \.self) { activityType in
                    ActivityTypeButton(
                        activityType: activityType,
                        isSelected: selectedType == activityType
                    ) {
                        selectedType = activityType
                        HapticManager.shared.impact(style: .light)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }
}
struct ActivityTypeButton: View {
    let activityType: ActivityType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: activityType.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : .primaryRed)

                Text(activityType.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.primaryRed : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.primaryRed, lineWidth: 1)
            )
            .cornerRadius(8)
        }
    }
}
// MARK: - Enhanced Performance Legend
struct EnhancedPerformanceLegend: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Performance Indicators")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
                PerformanceLegendItem(color: .green, label: "Optimal", score: "80%+")
                PerformanceLegendItem(color: .orange, label: "Good", score: "60-79%")
                PerformanceLegendItem(color: .red, label: "Suboptimal", score: "<60%")
            }
        }
        .font(.caption2)
    }
}
struct PerformanceLegendItem: View {
    let color: Color
    let label: String
    let score: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .fontWeight(.medium)
                Text(score)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Enhanced Hour Detail View with Performance Analysis
struct EnhancedHourDetailView: View {
    let slot: EnergyTimeSlot
    let focusBlocks: [FocusBlockManager.FocusBlock]
    let potentialActivity: ActivityType
    let schedulingMode: Bool

    var body: some View {
        VStack(spacing: 12) {
            // Hour summary
            HStack {
                Image(systemName: slot.icon)
                    .foregroundColor(.primaryRed)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(slot.hour):00 - \(slot.activity)")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text("\(slot.level) Energy • \(slot.tcmPhase)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if schedulingMode {
                    PerformanceScoreIndicator(
                        score: getPerformanceScore(),
                        activityType: potentialActivity
                    )
                }
            }

            // Energy description
            Text(slot.description)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Scheduling analysis (when in scheduling mode)
            if schedulingMode {
                SchedulingAnalysisView(
                    slot: slot,
                    activityType: potentialActivity,
                    performanceScore: getPerformanceScore()
                )
            }

            // Existing focus blocks at this hour
            let blocksAtThisHour = focusBlocks.filter { block in
                Calendar.current.component(.hour, from: block.startTime) == slot.hour
            }

            if !blocksAtThisHour.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Scheduled:")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)

                    ForEach(blocksAtThisHour, id: \.id) { block in
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundColor(.green)
                                .font(.caption)

                            Text(block.title)
                                .font(.caption)
                                .foregroundColor(.primary)

                            Spacer()

                            Text(formatDuration(block.duration))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(6)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primaryRed.opacity(0.2), lineWidth: 1)
        )
    }

    private func getPerformanceScore() -> Double {
        let energyScore = getEnergyLevelScore(slot.level)
        let activityRequirement = getActivityEnergyRequirement(potentialActivity)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0
        let compatibility = 1.0 - (difference / maxDifference)
        return max(0.0, compatibility) * 100
    }

    private func getEnergyLevelScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 4.0
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        case .sleep: return 1.0
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Performance Score Indicator
struct PerformanceScoreIndicator: View {
    let score: Double
    let activityType: ActivityType

    var body: some View {
        VStack(spacing: 2) {
            Text("\(Int(score))%")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(scoreColor)

            Text("performance")
                .font(.system(size: 8))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(scoreColor.opacity(0.1))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(scoreColor, lineWidth: 1)
        )
    }

    private var scoreColor: Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
    }
}

// MARK: - Scheduling Analysis View
struct SchedulingAnalysisView: View {
    let slot: EnergyTimeSlot
    let activityType: ActivityType
    let performanceScore: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Scheduling Analysis")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Spacer()

                Text(getRecommendationLevel())
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(getRecommendationColor())
            }

            Text(getSchedulingAdvice())
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)

            if performanceScore < 60 {
                HStack {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                        .font(.caption)

                    Text(getAlternativeTimeAdvice())
                        .font(.caption)
                        .foregroundColor(.orange)
                        .fontWeight(.medium)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(getRecommendationColor().opacity(0.1))
        .cornerRadius(8)
    }

    private func getRecommendationLevel() -> String {
        if performanceScore >= 80 { return "Highly Recommended" }
        if performanceScore >= 60 { return "Good Choice" }
        return "Not Recommended"
    }

    private func getRecommendationColor() -> Color {
        if performanceScore >= 80 { return .green }
        if performanceScore >= 60 { return .orange }
        return .red
    }

    private func getSchedulingAdvice() -> String {
        let energyMatch = getEnergyCompatibilityAdvice()
        let performanceImpact = getPerformanceImpactAdvice()

        return "\(energyMatch) \(performanceImpact)"
    }

    private func getEnergyCompatibilityAdvice() -> String {
        let energyLevel = slot.level

        switch activityType {
        case .deepWork:
            if energyLevel.contains("High") {
                return "Perfect timing for deep work - your cognitive performance is at its peak."
            } else {
                return "Deep work during \(energyLevel.lowercased()) energy may reduce focus and productivity."
            }
        case .physical:
            if energyLevel.contains("High") {
                return "Ideal for physical training - coordination and power are optimized."
            } else {
                return "Exercise during \(energyLevel.lowercased()) energy may increase injury risk."
            }
        case .learning:
            if energyLevel.contains("Medium-High") || energyLevel.contains("High") {
                return "Great for learning - memory consolidation and attention are enhanced."
            } else {
                return "Learning efficiency may be reduced during \(energyLevel.lowercased()) energy periods."
            }
        case .recovery:
            if energyLevel.contains("Low") || energyLevel.contains("Medium-Low") {
                return "Perfect timing for recovery activities and restoration."
            } else {
                return "Consider more active tasks during higher energy periods."
            }
        case .administrative:
            return "Administrative tasks work well with steady energy levels. This timing provides consistent performance."
        case .social:
            if energyLevel.contains("Medium") || energyLevel.contains("High") {
                return "Good timing for social activities - you have adequate energy for interaction."
            } else {
                return "Social activities may feel draining during low energy periods."
            }
        case .meal:
            return "Meal timing aligns with your natural energy cycles for optimal digestion."
        case .sleep:
            if energyLevel.contains("Low") || energyLevel.contains("Very Low") || energyLevel.contains("Medium-Low") {
                return "Excellent time for sleep and recovery based on your energy cycle."
            } else {
                return "Sleep may be less restorative during higher energy periods."
            }
        }
    }

    private func getPerformanceImpactAdvice() -> String {
        if performanceScore >= 80 {
            return "You'll likely feel energized and perform at your best."
        } else if performanceScore >= 60 {
            return "Performance will be adequate but not optimal."
        } else {
            return "You may feel sluggish and experience reduced performance."
        }
    }

    private func getAlternativeTimeAdvice() -> String {
        switch activityType {
        case .deepWork:
            return "Consider 9:00-11:00 AM for optimal cognitive performance."
        case .physical:
            return "Try 3:00-5:00 PM when coordination and power peak."
        case .learning:
            return "5:00-6:30 PM offers enhanced memory function."
        case .recovery:
            return "1:00-2:00 PM or 9:00-10:00 PM are ideal for rest."
        case .administrative:
            return "10:00 AM-2:00 PM provides steady energy for admin tasks."
        case .social:
            return "12:00-4:00 PM offers good social energy and engagement."
        case .meal:
            return "8:00 AM, 12:00 PM, or 6:00 PM align with natural hunger cycles."
        case .sleep:
            return "Aim for 10:00 PM-6:00 AM to align with circadian rhythms."
        }
    }
}

// MARK: - Scheduling Assistant Overlay
struct SchedulingAssistantOverlay: View {
    @Binding var activityType: ActivityType
    let timeSlots: [EnergyTimeSlot]
    let focusBlocks: [FocusBlockManager.FocusBlock]

    var body: some View {
        VStack {
            Spacer()

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Scheduling Assistant")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.primaryRed)

                    Text("Tap hours to see performance impact")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button("Optimal Times") {
                    // Show optimal times for selected activity
                }
                .font(.caption)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.primaryRed)
                .foregroundColor(.white)
                .cornerRadius(6)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.95))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.1), radius: 4)
        }
        .frame(width: 280, height: 280)
    }
}

extension ActivityType {
    var displayName: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .administrative: return "Admin Tasks"
        case .physical: return "Exercise"
        case .social: return "Social"
        case .learning: return "Learning"
        case .recovery: return "Recovery"
        case .meal: return "Meals"
        case .sleep: return "Sleep"
        }
    }
}

// MARK: - Energy Feedback Views

struct EnergyFeedbackSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var focusBlockManager: FocusBlockManager
    let focusBlock: FocusBlockManager.FocusBlock

    @State private var energyRating: Int = 3
    @State private var selectedTags: Set<FocusBlockManager.ContextTag> = []

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 8) {
                    Text("How was your energy?")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text(focusBlock.title)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Text("\(formatTime(focusBlock.startTime)) - \(formatTime(focusBlock.startTime.addingTimeInterval(focusBlock.duration)))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top)

                // Energy Rating
                VStack(spacing: 12) {
                    Text("Energy Level")
                        .font(.headline)

                    HStack(spacing: 16) {
                        ForEach(1...5, id: \.self) { rating in
                            Button(action: {
                                energyRating = rating
                            }) {
                                VStack(spacing: 4) {
                                    Image(systemName: rating <= energyRating ? "star.fill" : "star")
                                        .font(.title2)
                                        .foregroundColor(rating <= energyRating ? .yellow : .gray)

                                    Text(energyLabel(for: rating))
                                        .font(.caption2)
                                        .foregroundColor(rating <= energyRating ? .primary : .secondary)
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }

                // Context Tags
                VStack(spacing: 12) {
                    Text("Why? (Optional)")
                        .font(.headline)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                        ForEach(FocusBlockManager.ContextTag.allCases, id: \.self) { tag in
                            Button(action: {
                                if selectedTags.contains(tag) {
                                    selectedTags.remove(tag)
                                } else {
                                    selectedTags.insert(tag)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: tag.icon)
                                        .font(.caption)
                                        .frame(width: 16)

                                    Text(tag.rawValue)
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(selectedTags.contains(tag) ? tag.color.opacity(0.2) : Color.gray.opacity(0.1))
                                .foregroundColor(selectedTags.contains(tag) ? tag.color : .primary)
                                .cornerRadius(8)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }

                Spacer()

                // Action Buttons
                HStack(spacing: 12) {
                    Button("Skip") {
                        dismiss()
                    }
                    .font(.body)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)

                    Button("Submit") {
                        submitFeedback()
                    }
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.blue)
                    .cornerRadius(12)
                }
                .padding(.bottom)
            }
            .padding()
            .navigationTitle("Energy Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func energyLabel(for rating: Int) -> String {
        switch rating {
        case 1: return "Very Low"
        case 2: return "Low"
        case 3: return "Medium"
        case 4: return "High"
        case 5: return "Very High"
        default: return "Medium"
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func submitFeedback() {
        focusBlockManager.submitEnergyFeedbackEnhanced(
            for: focusBlock.id,
            energyLevel: energyRating,
            contextTags: Array(selectedTags)
        )
        dismiss()
    }
}

// MARK: - Energy Insights View

struct EnergyInsightsView: View {
    @ObservedObject var focusBlockManager: FocusBlockManager

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(spacing: 16) {
                    if focusBlockManager.energyInsights.isEmpty {
                        EmptyInsightsView()
                    } else {
                        ForEach(focusBlockManager.energyInsights) { insight in
                            EnergyInsightCard(insight: insight)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Energy Insights")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Refresh") {
                        focusBlockManager.generateEnergyInsights()
                    }
                    .foregroundColor(.blue)
                }
            }
        }
    }
}
struct EnergyInsightCard: View {
    let insight: FocusBlockManager.EnergyInsight

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: insight.type.icon)
                        .font(.title2)
                        .foregroundColor(insight.type.color)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(insight.title)
                            .font(.headline)
                            .foregroundColor(.primary)

                        HStack {
                            Text("\(Int(insight.confidence * 100))% confidence")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text(insight.createdAt, style: .relative)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()
                }

                Text(insight.message)
                    .font(.body)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)

                if !insight.relevantTags.isEmpty {
                    HStack {
                        Text("Related:")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ForEach(insight.relevantTags, id: \.self) { tag in
                            HStack(spacing: 4) {
                                Image(systemName: tag.icon)
                                    .font(.caption2)
                                Text(tag.rawValue)
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tag.color.opacity(0.2))
                            .foregroundColor(tag.color)
                            .cornerRadius(6)
                        }
                    }
                }

                if !insight.relevantHours.isEmpty {
                    HStack {
                        Text("Peak times:")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        ForEach(insight.relevantHours, id: \.self) { hour in
                            Text("\(hour):00")
                                .font(.caption)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.2))
                                .foregroundColor(.blue)
                                .cornerRadius(6)
                        }
                    }
                }
            }
        }
    }
}

struct EmptyInsightsView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lightbulb")
                .font(.system(size: 48))
                .foregroundColor(.secondary)

            Text("No Insights Yet")
                .font(.headline)
                .foregroundColor(.primary)

            Text("Complete a few focus blocks and provide energy feedback to start seeing personalized insights.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding(.top, 40)
    }
}

// MARK: - App Entry Point (Remove @main if using existing App file)
// @main - Comment out since you already have CircadianOptimizerAppApp.swift with @main
// struct CircadianOptimizerApp: App {
//     var body: some Scene {
//         WindowGroup {
//             ContentView()
//         }
//     }
// }
