import SwiftUI
import Foundation
import CoreLocation
import HealthKit
import EventKit
import UserNotifications
import UIKit
import Darwin
import Combine
import SwiftUI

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

// MARK: - Performance Baseline Data Models
struct UserPerformanceProfile: Codable {
    var sleepSchedule: SleepSchedule
    var energyPatterns: EnergyPatterns
    var lifestyleFactors: LifestyleFactors
    var performanceGoals: PerformanceGoals
    var stressLevel: Int // 1-5 scale
    var activityLevel: Int // 1-5 scale
    var workSchedule: WorkSchedule
    var createdAt: Date
    
    init() {
        self.sleepSchedule = SleepSchedule()
        self.energyPatterns = EnergyPatterns()
        self.lifestyleFactors = LifestyleFactors()
        self.performanceGoals = PerformanceGoals()
        self.stressLevel = 3
        self.activityLevel = 3
        self.workSchedule = WorkSchedule()
        self.createdAt = Date()
    }
}

struct SleepSchedule: Codable {
    var typicalBedtime: Date
    var typicalWakeTime: Date
    var sleepDuration: Double // in hours
    var sleepQuality: Int // 1-5 scale
    var isConsistent: Bool
    
    init() {
        self.typicalBedtime = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()
        self.typicalWakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
        self.sleepDuration = 8.0
        self.sleepQuality = 3
        self.isConsistent = true
    }
}

struct EnergyPatterns: Codable {
    var morningEnergy: Int // 1-5 scale
    var afternoonEnergy: Int // 1-5 scale
    var eveningEnergy: Int // 1-5 scale
    var peakEnergyTime: String // "morning", "afternoon", "evening"
    var energyCrashTime: String // "morning", "afternoon", "evening"
    
    init() {
        self.morningEnergy = 3
        self.afternoonEnergy = 3
        self.eveningEnergy = 3
        self.peakEnergyTime = "morning"
        self.energyCrashTime = "afternoon"
    }
}

struct LifestyleFactors: Codable {
    var caffeineIntake: Int // 1-5 scale (1=none, 5=heavy)
    var exerciseFrequency: Int // 1-5 scale
    var screenTime: Int // 1-5 scale
    var socialActivity: Int // 1-5 scale
    var workFromHome: Bool
    
    init() {
        self.caffeineIntake = 3
        self.exerciseFrequency = 3
        self.screenTime = 3
        self.socialActivity = 3
        self.workFromHome = false
    }
}

struct PerformanceGoals: Codable {
    var primaryGoal: String
    var secondaryGoals: [String]
    var focusAreas: [String]
    
    init() {
        self.primaryGoal = "productivity"
        self.secondaryGoals = []
        self.focusAreas = []
    }
}

struct WorkSchedule: Codable {
    var workStartTime: Date
    var workEndTime: Date
    var workDays: [Int] // 0=Sunday, 1=Monday, etc.
    var hasFlexibleHours: Bool
    
    init() {
        self.workStartTime = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        self.workEndTime = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        self.workDays = [1, 2, 3, 4, 5] // Monday to Friday
        self.hasFlexibleHours = false
    }
}

// MARK: - Onboarding Data Models
enum ProductivityGoal: String, CaseIterable {
    case focus = "Focus & Deep Work"
    case energy = "Energy Optimization"
    case balance = "Work-Life Balance"

    var icon: String {
        switch self {
        case .focus: return "brain.head.profile"
        case .energy: return "bolt.fill"
        case .balance: return "scale.3d"
        }
    }

    var description: String {
        switch self {
        case .focus: return "Maximize deep work and concentration"
        case .energy: return "Optimize energy levels throughout the day"
        case .balance: return "Balance productivity with well-being"
        }
    }
}

struct EnergyPrediction {
    let optimalTime: Date
    let tcmPhase: String
    let tcmCharacter: String
    let energyLevel: String
    let activityType: String
    let confidence: String
    let explanation: String
}

// MARK: - TCM Energy Calculator
class TCMEnergyCalculator {
    static func generateEnergyPrediction(wakeTime: Date, goal: ProductivityGoal, currentTime: Date) -> EnergyPrediction {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)

        print("🔍 TCM Debug - Current time: \(currentHour):\(currentMinute)")
        print("🔍 TCM Debug - Wake time hour: \(calendar.component(.hour, from: wakeTime))")
        print("🔍 TCM Debug - Goal: \(goal.rawValue)")

        // Find next optimal time based on current time and TCM phases
        let optimalTimes = getOptimalTimes(for: wakeTime, goal: goal)

        print("🔍 TCM Debug - Optimal hours: \(optimalTimes.map { calendar.component(.hour, from: $0) })")

        // Find next time that is AFTER current time (including minutes)
        let nextOptimalTime = optimalTimes.first { time in
            time > currentTime
        } ?? optimalTimes.first ?? currentTime

        let optimalHour = calendar.component(.hour, from: nextOptimalTime)
        print("🔍 TCM Debug - Selected optimal hour: \(optimalHour)")

        let tcmPhase = getTCMPhase(for: optimalHour)
        let activityType = getOptimalActivity(for: goal, hour: optimalHour)

        return EnergyPrediction(
            optimalTime: nextOptimalTime,
            tcmPhase: tcmPhase.name,
            tcmCharacter: tcmPhase.character,
            energyLevel: tcmPhase.energyLevel,
            activityType: activityType,
            confidence: "Based on 5000-year-old TCM wisdom",
            explanation: "Your body's energy peaks during \(tcmPhase.name) (\(tcmPhase.character)), making it perfect for \(activityType.lowercased())."
        )
    }

    private static func getOptimalTimes(for wakeTime: Date, goal: ProductivityGoal) -> [Date] {
        let calendar = Calendar.current
        let baseDate = calendar.startOfDay(for: Date())
        let wakeHour = calendar.component(.hour, from: wakeTime)

        // TCM-based optimal times (fixed, no adjustment)
        var optimalHours: [Int] = []

        switch goal {
        case .focus:
            optimalHours = [9, 11, 15, 17] // Spleen, Heart, Bladder, Kidney times
        case .energy:
            optimalHours = [7, 9, 19] // Stomach, Spleen, Pericardium times
        case .balance:
            optimalHours = [9, 13, 17, 21] // Balanced throughout day
        }

        // Filter out times before wake time, then add tomorrow's first slot if needed
        var validHours = optimalHours.filter { $0 >= wakeHour }

        // If no valid hours today, use tomorrow's first optimal hour
        if validHours.isEmpty {
            validHours = [optimalHours.first ?? 9]
        }

        print("🔍 TCM Debug - Wake hour: \(wakeHour), Base optimal hours: \(optimalHours), Valid hours: \(validHours)")

        return validHours.compactMap { hour in
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate)
        }
    }

    private static func getTCMPhase(for hour: Int) -> (name: String, character: String, energyLevel: String) {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return ("Large Intestine Time", "大", "Medium")
        case 2..<4: return ("Spleen Time", "脾", "High")
        case 4..<6: return ("Heart Time", "心", "High")
        case 6..<8: return ("Small Intestine Time", "小", "Medium")
        case 8..<10: return ("Bladder Time", "膀", "Medium-High")
        case 10..<12: return ("Kidney Time", "腎", "Medium-High")
        case 12..<14: return ("Pericardium Time", "包", "Medium")
        case 14..<16: return ("Triple Burner Time", "三", "Low")
        case 16..<18: return ("Gallbladder Time", "胆", "Very Low")
        case 18..<20: return ("Liver Time", "肝", "Very Low")
        case 20..<22: return ("Lung Time", "肺", "Very Low")
        case 22..<24: return ("Stomach Time", "胃", "Low")
        default: return ("Rest Time", "休", "Low")
        }
    }

    private static func getOptimalActivity(for goal: ProductivityGoal, hour: Int) -> String {
        let tcmPhase = getTCMPhase(for: hour)
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch goal {
        case .focus:
            switch hoursAfterWake {
            case 2..<4: return "Deep Work & Analysis"
            case 4..<6: return "Creative Projects"
            case 8..<10: return "Learning & Problem Solving"
            default: return "Focused Tasks"
            }
        case .energy:
            switch tcmPhase.energyLevel {
            case "High": return "High-Energy Activities"
            case "Medium-High": return "Moderate Intensity Work"
            case "Medium": return "Steady Progress Tasks"
            default: return "Light Activities"
            }
        case .balance:
            switch hoursAfterWake {
            case 2..<4: return "Important Work"
            case 6..<8: return "Administrative Tasks"
            case 10..<12: return "Creative Projects"
            case 12..<14: return "Reflection & Planning"
            default: return "Balanced Activities"
            }
        }
    }
}

// MARK: - Onboarding Step Enum
enum OnboardingStep: Int, CaseIterable {
    case videoDemo = 0
    case welcome = 1
    case name = 2
    case sleepSchedule = 3
    case goals = 4
    case energyPatterns = 5
    case activityRequirements = 6

    var title: String {
        switch self {
        case .videoDemo: return "Demo"
        case .welcome: return "Welcome"
        case .name: return "Your Name"
        case .sleepSchedule: return "Sleep Schedule"
        case .goals: return "Your Goals"
        case .energyPatterns: return "Energy Patterns"
        case .activityRequirements: return "Activity Needs"
        }
    }
}

// MARK: - Onboarding Manager
class OnboardingManager: ObservableObject {
    @Published var isFirstTime: Bool
    @Published var currentStep: Int = 0
    @Published var hasCompletedOnboarding: Bool = false
    @Published var performanceProfile: UserPerformanceProfile = UserPerformanceProfile()

    // Magic Moment essential data
    @Published var userName: String = ""
    @Published var wakeTime: Date = Date()
    @Published var selectedGoals: Set<ProductivityGoal> = []
    @Published var hasGeneratedMagicMoment: Bool = false
    @Published var magicMomentResult: EnergyPrediction?
    @Published var hasCreatedFirstFocusBlock: Bool = false

    init() {
        self.isFirstTime = !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")
        loadEssentialData()
    }

    func completeOnboarding() {
        // Save performance profile
        savePerformanceProfile()
        UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        hasCompletedOnboarding = true
        isFirstTime = false
    }
    
    func savePerformanceProfile() {
        if let encoded = try? JSONEncoder().encode(performanceProfile) {
            UserDefaults.standard.set(encoded, forKey: "userPerformanceProfile")
        }
    }
    
    func loadPerformanceProfile() {
        if let data = UserDefaults.standard.data(forKey: "userPerformanceProfile"),
           let decoded = try? JSONDecoder().decode(UserPerformanceProfile.self, from: data) {
            performanceProfile = decoded
        }
    }

    func nextStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            if currentStep < OnboardingStep.allCases.count - 1 {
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
        return Double(currentStep + 1) / Double(OnboardingStep.allCases.count)
    }

    var currentStepEnum: OnboardingStep {
        return OnboardingStep(rawValue: currentStep) ?? .welcome
    }

    // MARK: - Essential Data Management
    func loadEssentialData() {
        let prefs = UserPreferencesManager.shared
        userName = prefs.userName
        wakeTime = prefs.wakeTime
        selectedGoals = prefs.selectedGoals
    }

    func saveEssentialData() {
        let prefs = UserPreferencesManager.shared
        prefs.userName = userName
        prefs.wakeTime = wakeTime
        prefs.selectedGoals = selectedGoals
    }

    func generateMagicMoment() {
        guard !userName.isEmpty else { return }

        // Generate energy prediction based on current time and wake schedule
        // Use first selected goal, or default to focus if none selected
        let primaryGoal = selectedGoals.first ?? .focus
        let prediction = TCMEnergyCalculator.generateEnergyPrediction(
            wakeTime: wakeTime,
            goal: primaryGoal,
            currentTime: Date()
        )

        magicMomentResult = prediction
        hasGeneratedMagicMoment = true

        // Save the magic moment generation
        UserDefaults.standard.set(true, forKey: "hasGeneratedMagicMoment")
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

// MARK: - OLD Welcome Step (REMOVED - using new one-question-per-screen version)
// Old WelcomeStepView and FeatureCard have been removed to avoid duplicate declaration
// The new professional WelcomeStepView is defined later in "New Onboarding Step Views" section

// MARK: - Feature Card Component (Legacy - keeping for potential reuse)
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
    @State private var isRequestingLocation = false
    @State private var isRequestingCalendar = false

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
                            isRequestingLocation = true
                            locationManager.requestLocationPermission()
                            HapticManager.shared.impact(style: .light)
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

                    CalendarPermissionCard(
                        isGranted: permissionsGranted.contains("calendar"),
                        onRequestAccess: {
                            isRequestingCalendar = true
                            calendarManager.requestCalendarAccess()
                            HapticManager.shared.impact(style: .light)
                        },
                        onGmailSync: {
                            // Handle Gmail/Google Calendar sync
                            HapticManager.shared.impact(style: .light)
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
        .onAppear {
            // Check initial permission states
            checkPermissionStates()
        }
        .onChange(of: locationManager.authorizationStatus) { _, status in
            print("📍 Location authorization status changed to: \(status.rawValue)")
            if isRequestingLocation {
                print("📍 User was requesting location permission")
                if status == .authorizedWhenInUse || status == .authorizedAlways {
                    print("📍 Location permission granted!")
                    permissionsGranted.insert("location")
                    HapticManager.shared.notification(type: .success)
                } else if status == .denied {
                    print("📍 Location permission denied")
                    HapticManager.shared.notification(type: .error)
                }
                isRequestingLocation = false
            }
        }
        .onChange(of: calendarManager.authorizationStatus) { _, status in
            if isRequestingCalendar {
                if status == .fullAccess || status == .writeOnly {
                    permissionsGranted.insert("calendar")
                    // Update calendar sync preference
                    UserDefaults.standard.set(true, forKey: "calendarSyncEnabled")
                    UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
                    HapticManager.shared.notification(type: .success)
                } else if status == .denied {
                    HapticManager.shared.notification(type: .error)
                }
                isRequestingCalendar = false
            }
        }
    }
    
    private func checkPermissionStates() {
        print("📍 Checking initial permission states...")
        print("📍 Location status: \(locationManager.authorizationStatus.rawValue)")
        print("📍 Calendar status: \(calendarManager.authorizationStatus.rawValue)")
        
        // Check location permission
        if locationManager.authorizationStatus == .authorizedWhenInUse || 
           locationManager.authorizationStatus == .authorizedAlways {
            print("📍 Location already authorized")
            permissionsGranted.insert("location")
        }
        
        // Check calendar permission
        if calendarManager.authorizationStatus == .fullAccess || 
           calendarManager.authorizationStatus == .writeOnly {
            print("📍 Calendar already authorized")
            permissionsGranted.insert("calendar")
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

// MARK: - Calendar Permission Card
struct CalendarPermissionCard: View {
    let isGranted: Bool
    let onRequestAccess: () -> Void
    let onGmailSync: () -> Void
    @State private var showSyncOptions = false
    @State private var selectedSyncOption: CalendarSyncOption = .appleOnly
    
    enum CalendarSyncOption: String, CaseIterable {
        case appleOnly = "apple_only"
        case gmailSync = "gmail_sync"
        case both = "both"
        
        var title: String {
            switch self {
            case .appleOnly: return "Apple Calendar Only"
            case .gmailSync: return "Gmail/Google Calendar"
            case .both: return "Both Apple & Gmail"
            }
        }
        
        var description: String {
            switch self {
            case .appleOnly: return "Use your iPhone's built-in calendar"
            case .gmailSync: return "Sync with your Gmail account"
            case .both: return "Sync with both calendars"
            }
        }
        
        var icon: String {
            switch self {
            case .appleOnly: return "calendar"
            case .gmailSync: return "envelope.circle"
            case .both: return "calendar.badge.plus"
            }
        }
    }
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Main Calendar Access Section
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: "calendar")
                        .font(.title2)
                        .foregroundColor(isGranted ? .green : .primaryRed)
                        .frame(width: 32)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Calendar Access")
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Create and manage focus blocks in your calendar")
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
                            onRequestAccess()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(.vertical, 4)
                
                // Sync Options (shown when calendar access is granted)
                if isGranted {
                    Divider()
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Calendar Sync Options")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Spacer()
                            Button(showSyncOptions ? "Hide" : "Configure") {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    showSyncOptions.toggle()
                                }
                            }
                            .font(.caption)
                            .foregroundColor(.primaryRed)
                        }
                        
                        if showSyncOptions {
                            VStack(spacing: 8) {
                                ForEach(CalendarSyncOption.allCases, id: \.self) { option in
                                    SyncOptionRow(
                                        option: option,
                                        isSelected: selectedSyncOption == option,
                                        onSelect: {
                                            selectedSyncOption = option
                                            saveSyncPreference(option)
                                        }
                                    )
                                }
                                
                                // Gmail Connect Button
                                if selectedSyncOption == .gmailSync || selectedSyncOption == .both {
                                    Button(action: onGmailSync) {
                                        HStack {
                                            Image(systemName: "envelope.circle.fill")
                                                .foregroundColor(.white)
                                            Text("Connect Gmail Account")
                                                .foregroundColor(.white)
                                                .fontWeight(.medium)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(Color.blue)
                                        .cornerRadius(8)
                                    }
                                    .padding(.top, 8)
                                }
                            }
                        }
                    }
                }
            }
        }
        .onAppear {
            loadSyncPreference()
        }
    }
    
    private func saveSyncPreference(_ option: CalendarSyncOption) {
        UserDefaults.standard.set(option.rawValue, forKey: "calendarSyncOption")
    }
    
    private func loadSyncPreference() {
        if let savedOption = UserDefaults.standard.string(forKey: "calendarSyncOption"),
           let option = CalendarSyncOption(rawValue: savedOption) {
            selectedSyncOption = option
        }
    }
}

struct SyncOptionRow: View {
    let option: CalendarPermissionCard.CalendarSyncOption
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: option.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .primaryRed : .secondary)
                    .frame(width: 24)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.subheadline)
                        .fontWeight(isSelected ? .medium : .regular)
                        .foregroundColor(.primary)
                    Text(option.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title3)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(isSelected ? Color.primaryRed.opacity(0.1) : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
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
// MARK: - Performance Baseline Questionnaire
struct PerformanceBaselineStepView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var currentQuestionIndex = 0
    
    private let questions = [
        QuestionData(
            title: "Basic Info",
            subtitle: "Let's start with your name",
            type: .basicInfo
        ),
        QuestionData(
            title: "Sleep Schedule",
            subtitle: "Tell us about your typical sleep pattern",
            type: .sleepSchedule
        ),
        QuestionData(
            title: "Energy Patterns",
            subtitle: "When do you feel most and least energetic?",
            type: .energyPatterns
        ),
        QuestionData(
            title: "Lifestyle Factors",
            subtitle: "Help us understand your daily habits",
            type: .lifestyleFactors
        ),
        QuestionData(
            title: "Performance Goals",
            subtitle: "What do you want to optimize?",
            type: .performanceGoals
        ),
        QuestionData(
            title: "Work Schedule",
            subtitle: "Tell us about your work routine",
            type: .workSchedule
        )
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        if currentQuestionIndex > 0 {
                            currentQuestionIndex -= 1
                        } else {
                            onBack()
                        }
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
                    Text(questions[currentQuestionIndex].title)
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text(questions[currentQuestionIndex].subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 24) {
                    // Question Content
                    Group {
                        switch questions[currentQuestionIndex].type {
                        case .basicInfo:
                            BasicInfoQuestionView(onboardingManager: onboardingManager)
                        case .sleepSchedule:
                            SleepScheduleQuestionView(profile: $onboardingManager.performanceProfile.sleepSchedule)
                        case .energyPatterns:
                            EnergyPatternsQuestionView(profile: $onboardingManager.performanceProfile.energyPatterns)
                        case .lifestyleFactors:
                            LifestyleFactorsQuestionView(profile: $onboardingManager.performanceProfile.lifestyleFactors)
                        case .performanceGoals:
                            PerformanceGoalsQuestionView(profile: $onboardingManager.performanceProfile.performanceGoals)
                        case .workSchedule:
                            WorkScheduleQuestionView(profile: $onboardingManager.performanceProfile.workSchedule)
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }

            // Navigation
            VStack(spacing: 12) {
                // Progress indicator
                HStack(spacing: 8) {
                    ForEach(0..<questions.count, id: \.self) { index in
                        Circle()
                            .fill(index <= currentQuestionIndex ? Color.primaryRed : Color.gray.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                
                HStack(spacing: 16) {
                    if currentQuestionIndex > 0 {
                        Button("Previous") {
                            HapticManager.shared.impact(style: .light)
                            currentQuestionIndex -= 1
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }
                    
                    Button(currentQuestionIndex == questions.count - 1 ? "Complete" : "Next") {
                        HapticManager.shared.impact(style: .medium)
                        if currentQuestionIndex == questions.count - 1 {
                            onNext()
                        } else {
                            currentQuestionIndex += 1
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.primaryRed)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }
}

// MARK: - Question Data Structure
struct QuestionData {
    let title: String
    let subtitle: String
    let type: QuestionType
}

enum QuestionType {
    case basicInfo
    case sleepSchedule
    case energyPatterns
    case lifestyleFactors
    case performanceGoals
    case workSchedule
}

// MARK: - Question Views
struct BasicInfoQuestionView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    @State private var userName = ""
    
    var body: some View {
        VStack(spacing: 20) {
            // Name Input
            VStack(alignment: .leading, spacing: 8) {
                Text("What's your name?")
                    .font(.headline)
                TextField("Enter your name", text: $userName)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .onChange(of: userName) { _, newValue in
                        UserDefaults.standard.set(newValue, forKey: "userName")
                    }
            }
        }
    }
}


struct SleepScheduleQuestionView: View {
    @Binding var profile: SleepSchedule
    
    var body: some View {
        VStack(spacing: 20) {
            // Bedtime
            VStack(alignment: .leading, spacing: 8) {
                Text("Typical Bedtime")
                    .font(.headline)
                DatePicker("", selection: $profile.typicalBedtime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Wake Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Typical Wake Time")
                    .font(.headline)
                DatePicker("", selection: $profile.typicalWakeTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Sleep Quality
            VStack(alignment: .leading, spacing: 8) {
                Text("Sleep Quality (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.sleepQuality = rating
                        }) {
                            Image(systemName: rating <= profile.sleepQuality ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.sleepQuality ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Consistency
            Toggle("Consistent Sleep Schedule", isOn: $profile.isConsistent)
                .font(.headline)
        }
    }
}

struct EnergyPatternsQuestionView: View {
    @Binding var profile: EnergyPatterns
    
    var body: some View {
        VStack(spacing: 20) {
            // Morning Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Morning Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.morningEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.morningEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.morningEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Afternoon Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Afternoon Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.afternoonEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.afternoonEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.afternoonEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Evening Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Evening Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.eveningEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.eveningEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.eveningEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Peak Energy Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Peak Energy Time")
                    .font(.headline)
                Picker("Peak Energy", selection: $profile.peakEnergyTime) {
                    Text("Morning").tag("morning")
                    Text("Afternoon").tag("afternoon")
                    Text("Evening").tag("evening")
                }
                .pickerStyle(SegmentedPickerStyle())
            }
        }
    }
}

struct LifestyleFactorsQuestionView: View {
    @Binding var profile: LifestyleFactors
    
    var body: some View {
        VStack(spacing: 20) {
            // Caffeine Intake
            VStack(alignment: .leading, spacing: 8) {
                Text("Caffeine Intake (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.caffeineIntake = rating
                        }) {
                            Image(systemName: rating <= profile.caffeineIntake ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.caffeineIntake ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Exercise Frequency
            VStack(alignment: .leading, spacing: 8) {
                Text("Exercise Frequency (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.exerciseFrequency = rating
                        }) {
                            Image(systemName: rating <= profile.exerciseFrequency ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.exerciseFrequency ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Work From Home
            Toggle("Work From Home", isOn: $profile.workFromHome)
                .font(.headline)
        }
    }
}

struct PerformanceGoalsQuestionView: View {
    @Binding var profile: PerformanceGoals
    @State private var selectedGoals: Set<String> = []
    
    private let goalOptions = [
        ("productivity", "Productivity", "brain.head.profile"),
        ("focus", "Focus & Concentration", "target"),
        ("energy", "Energy Management", "bolt.fill"),
        ("sleep", "Better Sleep", "bed.double.fill"),
        ("stress", "Stress Reduction", "heart.circle"),
        ("creativity", "Creativity", "lightbulb.fill")
    ]
    
    var body: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("What do you want to optimize?")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("Select your primary goals")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(goalOptions, id: \.0) { goal in
                    GoalCard(
                        icon: goal.2,
                        title: goal.1,
                        isSelected: selectedGoals.contains(goal.0),
                        action: {
                            toggleGoal(goal.0)
                        }
                    )
                }
            }
            
            if !selectedGoals.isEmpty {
                VStack(spacing: 8) {
                    Text("Selected: \(selectedGoals.count) goal\(selectedGoals.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if selectedGoals.count > 1 {
                        Text("You can select multiple goals to optimize")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 8)
            }
        }
        .onAppear {
            selectedGoals = Set(profile.secondaryGoals)
        }
    }
    
    private func toggleGoal(_ goalId: String) {
        if selectedGoals.contains(goalId) {
            selectedGoals.remove(goalId)
        } else {
            selectedGoals.insert(goalId)
        }
        
        profile.secondaryGoals = Array(selectedGoals)
        if let first = selectedGoals.first {
            profile.primaryGoal = first
        }
    }
}


struct WorkScheduleQuestionView: View {
    @Binding var profile: WorkSchedule
    
    var body: some View {
        VStack(spacing: 20) {
            // Work Start Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Work Start Time")
                    .font(.headline)
                DatePicker("", selection: $profile.workStartTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Work End Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Work End Time")
                    .font(.headline)
                DatePicker("", selection: $profile.workEndTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Flexible Hours
            Toggle("Flexible Work Hours", isOn: $profile.hasFlexibleHours)
                .font(.headline)
        }
    }
}

// MARK: - Onboarding Flow Container
struct OnboardingFlowView: View {
    @StateObject private var onboardingManager = OnboardingManager()
    @Binding var isFirstTime: Bool
    let locationManager: LocationManager
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager

    var body: some View {
        ZStack {
            // Current Step View
            switch onboardingManager.currentStepEnum {
            case .videoDemo:
                VideoPlayerDemoView(
                    onContinue: onboardingManager.nextStep,
                    onSkip: onboardingManager.nextStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .welcome:
                WelcomeStepView(
                    onNext: onboardingManager.nextStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .name:
                NameStepView(
                    onboardingManager: onboardingManager,
                    onNext: onboardingManager.nextStep,
                    onBack: onboardingManager.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .sleepSchedule:
                SleepScheduleStepView(
                    onboardingManager: onboardingManager,
                    onNext: onboardingManager.nextStep,
                    onBack: onboardingManager.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .goals:
                GoalsStepView(
                    onboardingManager: onboardingManager,
                    onNext: onboardingManager.nextStep,
                    onBack: onboardingManager.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .energyPatterns:
                PersonalEnergyPatternsStepView(
                    onboardingManager: onboardingManager,
                    onNext: onboardingManager.nextStep,
                    onBack: onboardingManager.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .activityRequirements:
                ActivityEnergyRequirementsStepView(
                    onboardingManager: onboardingManager,
                    onNext: {
                        onboardingManager.completeOnboarding()
                        isFirstTime = false
                    },
                    onBack: onboardingManager.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }

            // Progress Indicator (except for welcome) - positioned at top
            if onboardingManager.currentStep > 0 {
                VStack {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Setup Progress")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("\(onboardingManager.currentStep)/6")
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

// MARK: - New Onboarding Step Views (One Question Per Screen)

// MARK: - Step 0: Welcome Screen
struct WelcomeStepView: View {
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 32) {
                // App Icon or Logo
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.primaryRed.opacity(0.1), Color.orange.opacity(0.1)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)

                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 48))
                        .foregroundColor(Color.primaryRed)
                }

                // Welcome Message
                VStack(spacing: 20) {
                    Text("Ancient Wisdom Meets Modern Neuroscience")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 16) {
                        Text("For 5,000 years, Traditional Chinese Medicine observed energy patterns in the body.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)

                        Text("Today, neuroscience reveals WHY those patterns exist:")
                            .font(.body)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)

                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                Image(systemName: "waveform.path.ecg")
                                    .foregroundColor(.primaryRed)
                                Text("Cortisol rhythms")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "brain")
                                    .foregroundColor(.primaryRed)
                                Text("Adenosine buildup")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "thermometer")
                                    .foregroundColor(.primaryRed)
                                Text("Body temperature cycles")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                        }
                        .padding(.horizontal, 8)

                        Text("Our app combines both + AI to create the smartest energy coach, personalized to YOUR unique rhythm.")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primaryRed)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            // Get Started Button
            Button(action: {
                HapticManager.shared.impact(style: .medium)
                onNext()
            }) {
                Text("Get Started")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.primaryRed, Color.orange]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

// MARK: - Step 1: Name Question
struct NameStepView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    let onNext: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of 6")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            // Question
            VStack(alignment: .leading, spacing: 24) {
                Text("What's your name?")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)

                TextField("Enter your name", text: $onboardingManager.userName)
                    .font(.title3)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color(.systemGray6))
                    )
                    .autocapitalization(.words)
                    .disableAutocorrection(true)
            }
            .padding(.horizontal, 32)

            Spacer()

            // Back and Continue Buttons
            HStack(spacing: 16) {
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    onBack()
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                }

                Button(action: {
                    onboardingManager.saveEssentialData()
                    HapticManager.shared.notification(type: .success)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(canContinue ? Color.primaryRed : Color.gray)
                        )
                }
                .disabled(!canContinue)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var canContinue: Bool {
        !onboardingManager.userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Step 3: Sleep Schedule Question
struct SleepScheduleStepView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var refreshID = UUID()

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of 6")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("When do you sleep?")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.primary)

                    Text("We'll use this to calculate your optimal energy times")
                        .font(.title3)
                        .foregroundColor(.secondary)

                    // Compact Time Pickers
                    HStack(spacing: 16) {
                        // Wake Time - Compact
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "sun.max.fill")
                                    .foregroundColor(.orange)
                                    .font(.caption)
                                Text("Wake Up Time")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            DatePicker("", selection: $onboardingManager.wakeTime, displayedComponents: .hourAndMinute)
                                .datePickerStyle(CompactDatePickerStyle())
                                .labelsHidden()
                                .scaleEffect(0.9)
                                .onChange(of: onboardingManager.wakeTime) { _ in
                                    refreshID = UUID()
                                }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)

                        // Sleep Time - Compact
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "moon.fill")
                                    .foregroundColor(.blue)
                                    .font(.caption)
                                Text("Bed Time")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            DatePicker("", selection: Binding(
                                get: { UserPreferencesManager.shared.sleepTime },
                                set: {
                                    UserPreferencesManager.shared.sleepTime = $0
                                    refreshID = UUID()
                                }
                            ), displayedComponents: .hourAndMinute)
                                .datePickerStyle(CompactDatePickerStyle())
                                .labelsHidden()
                                .scaleEffect(0.9)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }

                    // Sleep Insights Cards
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Sleep Insights")
                            .font(.headline)
                            .foregroundColor(.secondary)

                        VStack(spacing: 12) {
                            // Sleep Duration Card
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "bed.double.fill")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                    Text("Sleep Duration")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                }

                                Text(calculateSleepDuration())
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.white)

                                Text(sleepQualityText())
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(sleepQualityColor())
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue.opacity(0.8), Color.purple.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .cornerRadius(16)

                            // Peak Energy Card
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "bolt.fill")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                    Text("Peak Energy")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                }

                                Text(formatPeakEnergyTime())
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white)

                                Text("Best for focused work")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.emeraldGreen.opacity(0.8), Color.primaryRed.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .cornerRadius(16)
                        }
                        .id(refreshID)
                    }
                }
                .padding(.horizontal, 32)
            }

            Spacer()

            // Back and Continue Buttons
            HStack(spacing: 16) {
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    onBack()
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                }

                Button(action: {
                    onboardingManager.saveEssentialData()
                    HapticManager.shared.notification(type: .success)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.primaryRed)
                        )
                }
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func calculateSleepDuration() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        return String(format: "%.1f hrs", totalHours)
    }

    private func sleepQualityText() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        switch totalHours {
        case 7.5...9.0:
            return "✓ Optimal"
        case 7.0..<7.5, 9.0..<9.5:
            return "Good"
        case 6.0..<7.0:
            return "Could improve"
        default:
            return "Review needed"
        }
    }

    private func sleepQualityColor() -> Color {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        switch totalHours {
        case 7.5...9.0:
            return .emeraldGreen
        case 7.0..<7.5, 9.0..<9.5:
            return .yellow
        case 6.0..<7.0:
            return .orange
        default:
            return .red
        }
    }

    private func formatPeakEnergyTime() -> String {
        // Calculate peak energy based on wake time (2-3 hours after waking)
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)

        // Peak alertness occurs 2-3 hours after awakening
        let peakStartHour = (wakeHour + 2) % 24
        let peakEndHour = (wakeHour + 3) % 24

        let formatter = DateFormatter()
        formatter.dateFormat = "h a"

        let startDate = calendar.date(bySettingHour: peakStartHour, minute: 0, second: 0, of: Date()) ?? Date()
        let endDate = calendar.date(bySettingHour: peakEndHour, minute: 0, second: 0, of: Date()) ?? Date()

        let startTime = formatter.string(from: startDate)
        let endTime = formatter.string(from: endDate)

        return "\(startTime)-\(endTime)"
    }
}

// MARK: - Step 3: Goals Question
struct GoalsStepView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    let onNext: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of 6")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            // Question
            VStack(alignment: .leading, spacing: 24) {
                Text("What's your main productivity goal?")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)

                Text("Select all that apply")
                    .font(.title3)
                    .foregroundColor(.secondary)

                VStack(spacing: 16) {
                    ForEach(ProductivityGoal.allCases, id: \.self) { goal in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                if onboardingManager.selectedGoals.contains(goal) {
                                    onboardingManager.selectedGoals.remove(goal)
                                    HapticManager.shared.impact(style: .light)
                                } else {
                                    onboardingManager.selectedGoals.insert(goal)
                                    HapticManager.shared.impact(style: .medium)
                                }
                            }
                        }) {
                            HStack(spacing: 16) {
                                Image(systemName: goal.icon)
                                    .font(.title2)
                                    .foregroundColor(onboardingManager.selectedGoals.contains(goal) ? .white : Color.primaryRed)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(goal.rawValue)
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(onboardingManager.selectedGoals.contains(goal) ? .white : .primary)

                                    Text(goal.description)
                                        .font(.subheadline)
                                        .foregroundColor(onboardingManager.selectedGoals.contains(goal) ? .white.opacity(0.9) : .secondary)
                                }

                                Spacer()

                                if onboardingManager.selectedGoals.contains(goal) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.title2)
                                        .foregroundColor(.white)
                                }
                            }
                            .padding(20)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(onboardingManager.selectedGoals.contains(goal) ? Color.primaryRed : Color(.systemGray6))
                            )
                            .scaleEffect(onboardingManager.selectedGoals.contains(goal) ? 1.02 : 1.0)
                            .shadow(color: onboardingManager.selectedGoals.contains(goal) ? Color.primaryRed.opacity(0.3) : Color.clear, radius: 8, x: 0, y: 4)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            // Back and Continue Buttons
            HStack(spacing: 16) {
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    onBack()
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                }

                Button(action: {
                    onboardingManager.saveEssentialData()
                    HapticManager.shared.notification(type: .success)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(canContinue ? Color.primaryRed : Color.gray)
                        )
                }
                .disabled(!canContinue)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var canContinue: Bool {
        !onboardingManager.selectedGoals.isEmpty
    }
}

// MARK: - Focus Block Creation View (for Onboarding)
struct FocusBlockCreationView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    let prediction: EnergyPrediction
    let onComplete: () -> Void
    @State private var taskTitle: String = ""
    @State private var selectedDuration: Int = 60 // minutes

    private let durationOptions = [30, 45, 60, 90, 120]

    var body: some View {
        VStack(spacing: 20) {
            // Header
            Text("Create Your First Focus Block")
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)

            // Task Title Input
            VStack(alignment: .leading, spacing: 8) {
                Text("What would you like to focus on?")
                    .font(.subheadline)
                    .fontWeight(.medium)

                TextField("e.g., Deep work, Writing, Learning", text: $taskTitle)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .font(.body)
            }

            // Duration Selection
            VStack(alignment: .leading, spacing: 8) {
                Text("How long would you like to focus?")
                    .font(.subheadline)
                    .fontWeight(.medium)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(durationOptions, id: \.self) { duration in
                            Button(action: {
                                selectedDuration = duration
                                HapticManager.shared.impact(style: .light)
                            }) {
                                VStack(spacing: 4) {
                                    Text("\(duration)")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                    Text("min")
                                        .font(.caption)
                                }
                                .foregroundColor(selectedDuration == duration ? .white : Color.primaryRed)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selectedDuration == duration ? Color.primaryRed : Color.clear)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(Color.primaryRed, lineWidth: 1.5)
                                        )
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.horizontal, 2)
                }
            }

            // Optimal Time Display
            HStack(spacing: 12) {
                Image(systemName: "clock.fill")
                    .font(.subheadline)
                    .foregroundColor(Color.emeraldGreen)

                Text("Scheduled for \(DateFormatter.timeFormatter.string(from: prediction.optimalTime)) (\(prediction.tcmPhase))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.emeraldGreen.opacity(0.1))
            )

            // Create Button
            Button(action: {
                createFocusBlock()
                onComplete()
            }) {
                Text("Create Focus Block")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(canCreate ? Color.primaryRed : Color.gray)
                    )
            }
            .disabled(!canCreate)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 4)
        )
        .onAppear {
            // Pre-fill based on first selected goal
            switch onboardingManager.selectedGoals.first ?? .focus {
            case .focus:
                taskTitle = "Deep Work Session"
            case .energy:
                taskTitle = "High-Energy Task"
            case .balance:
                taskTitle = "Important Work"
            }
        }
    }

    private var canCreate: Bool {
        !taskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func createFocusBlock() {
        // This would integrate with the existing FocusBlockManager
        // For now, we'll save the essential data to indicate completion
        UserDefaults.standard.set(true, forKey: "hasCreatedFirstFocusBlock")
        UserDefaults.standard.set(taskTitle, forKey: "firstFocusBlockTitle")
        UserDefaults.standard.set(selectedDuration, forKey: "firstFocusBlockDuration")
        UserDefaults.standard.set(prediction.optimalTime, forKey: "firstFocusBlockTime")

        print("🎯 First focus block created:")
        print("📝 Task: \(taskTitle)")
        print("⏱️ Duration: \(selectedDuration) minutes")
        print("🕐 Time: \(DateFormatter.timeFormatter.string(from: prediction.optimalTime))")
        print("🌀 TCM Phase: \(prediction.tcmPhase)")
    }
}

// MARK: - Onboarding Permission Card Component
struct OnboardingPermissionCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let benefit: String
    @Binding var isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Icon
                ZStack {
                    Circle()
                        .fill(Color.primaryRed.opacity(0.1))
                        .frame(width: 48, height: 48)

                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundColor(Color.primaryRed)
                }

                // Content
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    Text(benefit)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(Color.emeraldGreen)
                }

                Spacer()

                // Status indicator
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isEnabled {
                        Circle()
                            .fill(Color.emeraldGreen)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isEnabled ? Color.emeraldGreen : Color.gray.opacity(0.2), lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Privacy Settings View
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

// MARK: - Privacy Toggle Card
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

// MARK: - Active Focus Block Card
struct ActiveFocusBlockCard: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var timeRemaining: TimeInterval = 0
    
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: block.type.icon)
                        .foregroundColor(.primaryRed)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(block.title)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(block.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(formatTimeRemaining(timeRemaining))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.primaryRed)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        
                        Text("remaining")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Progress bar
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Progress")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(progressPercentage))%")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primaryRed)
                    }
                    
                    ProgressView(value: progressPercentage, total: 100)
                        .progressViewStyle(LinearProgressViewStyle(tint: .primaryRed))
                }
                
                // Action buttons
                HStack(spacing: 12) {
                    Button(action: {
                        // Mark as completed
                        focusBlockManager.markFocusBlockCompleted(block)
                    }) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Complete")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .cornerRadius(8)
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        // Skip this block
                        focusBlockManager.deleteFocusBlock(block)
                    }) {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                            Text("Skip")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.orange)
                        .cornerRadius(8)
                    }
                }
            }
        }
        .onAppear {
            updateTimeRemaining()
        }
        .onReceive(timer) { _ in
            updateTimeRemaining()
        }
    }
    
    private var progressPercentage: Double {
        let totalDuration = block.duration
        let elapsed = currentTime.timeIntervalSince(block.startTime)
        let progress = min(max(elapsed / totalDuration * 100, 0), 100)
        return progress
    }
    
    private func updateTimeRemaining() {
        let endTime = block.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(currentTime))
    }
    
    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
}

// MARK: - Tab View
enum Tab: String, CaseIterable {
    case home = "Home"
    case schedule = "Schedule"
    case coach = "Coach"
    case profile = "Profile"

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .schedule: return "calendar"
        case .coach: return "person.badge.plus"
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
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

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
                    HomeView(locationManager: locationManager, healthKitManager: healthKitManager, focusBlockManager: focusBlockManager, selectedTab: $selectedTab, energyDisplayMode: energyDisplayMode)
                        .tag(Tab.home)

                    ScheduleView(calendarManager: calendarManager, focusBlockManager: focusBlockManager, energyDisplayMode: energyDisplayMode)
                        .tag(Tab.schedule)

                    CoachView(focusBlockManager: focusBlockManager, energyDisplayMode: energyDisplayMode)
                        .tag(Tab.coach)

                    ProfileView(focusBlockManager: focusBlockManager)
                        .tag(Tab.profile)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                // Custom Tab Bar
                CustomTabBar(selectedTab: $selectedTab)
            }
        }
        .onAppear {
            // Apply dark mode setting on app startup
            applyDarkModeSetting()
            
            // Connect calendar manager to focus block manager for sync
            focusBlockManager.setCalendarManager(calendarManager)

            // Request calendar permission if needed
            if calendarManager.authorizationStatus == .notDetermined {
                calendarManager.requestCalendarAccess()
            }

            // Start monitoring for completed focus blocks
            startFeedbackMonitoring()
        }
        .onChange(of: isDarkMode) { _, newValue in
            applyDarkModeSetting()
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
    
    private func applyDarkModeSetting() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }
        
        window.overrideUserInterfaceStyle = isDarkMode ? .dark : .light
    }
}

// MARK: - Content View (App Entry Point)
struct ContentView: View {
    @State private var isFirstTime = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") == false
    @StateObject private var locationManager = LocationManager()
    @StateObject private var focusBlockManager = FocusBlockManager()
    @StateObject private var calendarManager = CalendarManager()

    var body: some View {
        Group {
            if isFirstTime {
                OnboardingFlowView(
                    isFirstTime: $isFirstTime,
                    locationManager: locationManager,
                    focusBlockManager: focusBlockManager,
                    calendarManager: calendarManager
                )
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
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var currentTime = Date()
    @State private var greeting = ""
    @State private var showingClockView = false

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(greeting), \(getUserName())")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Ready to optimize your day?")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Section 1: Energy Now Card (Replaces Current State Hero)
                EnergyNowCard(
                    currentTime: currentTime,
                    focusBlockManager: focusBlockManager,
                    locationManager: locationManager,
                    energyDisplayMode: energyDisplayMode
                )

                // Section 2: Current Meal Guidance (Context-Aware - Only Shows During Meal Windows)
                CurrentMealGuidanceCard(currentTime: currentTime)

                // Section 3: Smart Actions (Suggestions + Schedule Navigation)
                SmartActionsSection(
                    currentTime: currentTime,
                    focusBlockManager: focusBlockManager,
                    selectedTab: $selectedTab
                )

                // Section 4: Daily Progress Ring
                DailyProgressSection(
                    focusBlockManager: focusBlockManager
                )

                // Section 5: Quick Energy Check
                QuickEnergyCheckSection()
            }
            .padding(.horizontal, 24)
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
    
    private func getUserName() -> String {
        // In a real app, this would come from user profile or authentication
        // For now, return a default name or get from UserDefaults
        return UserDefaults.standard.string(forKey: "userName") ?? "User"
    }
    
    // MARK: - Helper Functions
    
    private func getEnergyTimeSlots() -> [EnergyTimeSlot] {
        var slots: [EnergyTimeSlot] = []
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let activity = getOptimalActivityForHour(hour)
            let tcmPhase = getTCMPhaseForHour(hour)
            
            slots.append(EnergyTimeSlot(
                hour: hour,
                level: energyLevel,
                activity: activity,
                icon: getIconForActivity(activity),
                tcmPhase: tcmPhase,
                description: getDescriptionForHour(hour)
            ))
        }
        
        return slots
    }
    
    private func isCurrentHour(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }
    
    private func getOptimalActivityForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Morning Routine"
        case 7..<9: return "Breakfast & Planning"
        case 9..<11: return "Deep Work"
        case 11..<13: return "Meetings & Communication"
        case 13..<15: return "Lunch & Light Tasks"
        case 15..<17: return "Creative Work"
        case 17..<19: return "Exercise & Movement"
        case 19..<21: return "Social & Family"
        case 21..<23: return "Wind Down"
        default: return "Rest & Sleep"
        }
    }
    
    private func getIconForActivity(_ activity: String) -> String {
        switch activity {
        case "Morning Routine": return "sunrise.fill"
        case "Breakfast & Planning": return "fork.knife"
        case "Deep Work": return "brain.head.profile"
        case "Meetings & Communication": return "person.2.fill"
        case "Lunch & Light Tasks": return "fork.knife.circle"
        case "Creative Work": return "paintbrush.fill"
        case "Exercise & Movement": return "figure.run"
        case "Social & Family": return "heart.fill"
        case "Wind Down": return "moon.fill"
        default: return "bed.double.fill"
        }
    }
    
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        // Calculate hours since wake for personalized TCM phases
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // TCM phases relative to wake time
        switch hoursAfterWake {
        case 0..<2: return "Large Intestine Time"  // 0-2 hrs: Elimination
        case 2..<4: return "Spleen Time"           // 2-4 hrs: Peak mental clarity
        case 4..<6: return "Heart Time"            // 4-6 hrs: Social energy
        case 6..<8: return "Small Intestine Time"  // 6-8 hrs: Processing
        case 8..<10: return "Bladder Time"         // 8-10 hrs: Deep focus
        case 10..<12: return "Kidney Time"         // 10-12 hrs: Wind down
        case 12..<14: return "Pericardium Time"    // 12-14 hrs: Social time
        case 14..<16: return "Triple Burner Time"  // 14-16 hrs: Sleep prep
        case 16..<18: return "Gallbladder Time"    // 16-18 hrs: Sleep window
        case 18..<20: return "Liver Time"          // 18-20 hrs: Deep sleep
        case 20..<22: return "Lung Time"           // 20-22 hrs: Deep restoration
        case 22..<24: return "Stomach Time"        // 22-24 hrs: Pre-wake prep
        default: return "Transition Phase"
        }
    }

    private func getPhaseDescription() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return "Ideal for elimination and starting your day"
        case 2..<4: return "Peak mental clarity and focus"
        case 4..<6: return "Heart energy peaks, good for meetings"
        case 6..<8: return "Time for meals and light activity"
        case 8..<10: return "Optimal for deep work and study"
        case 10..<12: return "Wind down and prepare for evening"
        case 12..<14: return "Social time and light activities"
        case 14..<16: return "Begin sleep preparation"
        case 16..<18: return "Sleep window - time to rest"
        case 18..<20: return "Deep sleep and detoxification"
        case 20..<22: return "Deep restoration and dream phase"
        case 22..<24: return "Final sleep cycle, prepare to wake"
        default: return "Time for rest and recovery"
        }
    }

    private func getCurrentRecommendations() -> [String] {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return ["Drink warm water", "Light stretching", "Bathroom routine"]
        case 2..<4: return ["Deep work", "Problem solving", "Creative tasks"]
        case 4..<6: return ["Important meetings", "Collaboration", "Social interaction"]
        case 6..<8: return ["Meal break", "Short walk", "Light tasks"]
        case 8..<10: return ["Focused work", "Data analysis", "Study"]
        case 10..<12: return ["Wrap up work", "Exercise", "Prepare meals"]
        case 12..<14: return ["Family time", "Light reading", "Relaxation"]
        case 14..<16: return ["Dim lights", "Meditation", "Prepare for bed"]
        case 16..<18: return ["Sleep", "Rest", "Recovery"]
        case 18..<20: return ["Deep sleep", "Detoxification", "Restoration"]
        case 20..<22: return ["Deep rest", "Dream phase", "Restoration"]
        case 22..<24: return ["Final sleep cycle", "Prepare to wake", "Recovery"]
        default: return ["Rest", "Recover", "Prepare"]
        }
    }

    private func formatHours(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }
}

// MARK: - Home View Sections

// MARK: - Energy Now Card (Replaces CurrentStateHeroSection)
struct EnergyNowCard: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var locationManager: LocationManager
    let energyDisplayMode: Bool
    @State private var showingFullClock = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var showingSmartCreator = false
    @State private var modalSelectedHour: Int? = nil

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                // Top: Energy Status Display (No button here anymore)
                HStack(spacing: 12) {
                    // Smaller Chinese Character Circle
                    ZStack {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 70, height: 70)

                        Text(getCurrentTCMPhase().character)
                            .font(.system(size: 30))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        // Energy Level
                        Text("\(getCurrentEnergyLevel()) Energy")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(getCurrentEnergyColor())
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        // TCM Phase Name with Time Range
                        Text("\(getCurrentTCMPhase().name) (\(getCurrentTimeRange()))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        // Activity Suggestion
                        Text(getCurrentTCMPhase().description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()
                }

                Divider()

                // Bottom: Active Focus Block or Schedule CTA
                if let activeBlock = activeBlock {
                    // Active Focus Block Section
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: activeBlock.type.icon)
                                .font(.title3)
                                .foregroundColor(.primaryRed)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(activeBlock.title)
                                    .font(.headline)
                                    .foregroundColor(.primary)

                                Text("Ends at \(activeBlock.actualEndTime, style: .time)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            // Timer
                            Text(formatTimeRemaining(timeRemaining))
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.primaryRed)
                                .monospacedDigit()
                        }

                        // Progress Bar
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 6)

                                Capsule()
                                    .fill(LinearGradient(
                                        colors: [getCurrentEnergyColor(), getCurrentEnergyColor().opacity(0.7)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ))
                                    .frame(width: geometry.size.width * progressPercentage, height: 6)
                            }
                        }
                        .frame(height: 6)

                        // Action Buttons
                        HStack(spacing: 12) {
                            Button(action: {
                                HapticManager.shared.impact(style: .medium)
                                focusBlockManager.extendFocusBlock(activeBlock.id, byMinutes: 15)
                            }) {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                    Text("Extend 15m")
                                }
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primaryRed)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(Color.primaryRed.opacity(0.1))
                                .cornerRadius(12)
                            }

                            Button(action: {
                                HapticManager.shared.notification(type: .success)
                                focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                            }) {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("Complete")
                                }
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(LinearGradient(
                                    colors: [.primaryRed, .primaryRed.opacity(0.8)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                                .cornerRadius(12)
                            }
                        }
                    }
                } else {
                    // Schedule Focus Block CTA
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        showingSmartCreator = true
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Schedule Focus Block")
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text("Perfect for \(getOptimalActivityType())")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .foregroundColor(.primary)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(Color.primaryRed.opacity(0.05))
                        .cornerRadius(12)
                    }
                }

                // Full-width Learn More button at bottom
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    showingFullClock = true
                }) {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .font(.subheadline)
                        Text("Learn More About Energy Clock")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                    }
                    .foregroundColor(getCurrentEnergyColor())
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(getCurrentEnergyColor().opacity(0.1))
                    .cornerRadius(12)
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .onAppear {
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .sheet(isPresented: $showingFullClock) {
            NavigationView {
                ScrollView {
                    VStack(spacing: 32) {
                        // Larger, better-centered clock
                        ZStack {
                            // Sun-based background circle
                            SunBasedBackgroundCircle(
                                sunrise: locationManager.sunrise,
                                sunset: locationManager.sunset,
                                currentTime: currentTime
                            )
                            .frame(width: 320, height: 320)

                            TCMClockTickMarksView(radius: 150)
                            TCMClockMinuteTickMarksView(radius: 125)
                            TCMClockMinuteLabelsView(radius: 112)
                            TCMHourLabelsView(radius: 137)

                            // Hour slots with TCM energy levels
                            ForEach(0..<24, id: \.self) { hour in
                                TCMHourView(
                                    hour: hour,
                                    currentTime: currentTime,
                                    selectedHour: modalSelectedHour,
                                    potentialActivity: .deepWork,
                                    schedulingMode: false,
                                    sunrise: locationManager.sunrise,
                                    sunset: locationManager.sunset,
                                    showSmartEnergy: energyDisplayMode,
                                    focusBlockManager: focusBlockManager
                                )
                                .onTapGesture {
                                    HapticManager.shared.impact(style: .light)
                                    modalSelectedHour = modalSelectedHour == hour ? nil : hour
                                }
                            }

                            // Sunrise and Sunset markers
                            if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                                SunriseSunsetMarkers(
                                    sunrise: sunrise,
                                    sunset: sunset,
                                    clockRadius: 150
                                )
                            }

                            // Current time indicator
                            TCMRealTimeClockPointer(
                                currentTime: currentTime,
                                clockRadius: 150,
                                showSmartEnergy: energyDisplayMode,
                                focusBlockManager: focusBlockManager
                            )
                        }
                        .frame(width: 320, height: 320)
                        .padding(.horizontal, 24)

                        // TCM Energy Legend
                        TCMEnergyLegend()
                            .padding(.horizontal, 24)
                        
                        // Footnote instruction
                        Text("Click the hour circle to see more")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)

                        // Selected hour details with TCM information
                        if let selectedHour = modalSelectedHour {
                            TCMHourDetailView(
                                hour: selectedHour,
                                currentTime: currentTime,
                                potentialActivity: .deepWork,
                                schedulingMode: false,
                                showSmartEnergy: energyDisplayMode,
                                focusBlockManager: focusBlockManager
                            )
                            .padding(.horizontal, 24)
                            .transition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: modalSelectedHour)
                        }
                    }
                    .padding(.top, 32)
                    .padding(.bottom, 50)
                }
                .navigationTitle("24-Hour Energy Clock")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingFullClock = false
                        }
                        .fontWeight(.semibold)
                        .foregroundColor(.primaryRed)
                    }
                }
                .onAppear {
                    // Auto-select current hour when modal opens
                    let currentHour = Calendar.current.component(.hour, from: currentTime)
                    modalSelectedHour = currentHour
                }
            }
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: CalendarManager(),
                config: .default,
                energyDisplayMode: energyDisplayMode
            )
        }
    }

    // MARK: - Helper Functions

    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }

    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(max(elapsed / totalDuration, 0), 1)
    }

    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder", "Decision making and planning")
        case 1..<3: return ("肝", "Liver", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung", "Breathing and oxygen circulation")
        default: return ("转", "Transition", "Energy transition period")
        }
    }

    private func getCurrentTimeRange() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "5-7 AM"
        case 7..<9: return "7-9 AM"
        case 9..<11: return "9-11 AM"
        case 11..<13: return "11 AM-1 PM"
        case 13..<15: return "1-3 PM"
        case 15..<17: return "3-5 PM"
        case 17..<19: return "5-7 PM"
        case 19..<21: return "7-9 PM"
        case 21..<23: return "9-11 PM"
        case 23, 0: return "11 PM-1 AM"
        case 1..<3: return "1-3 AM"
        case 3..<5: return "3-5 AM"
        default: return ""
        }
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            switch energyLevel {
            case "High": return .red
            case "Medium-High": return .orange
            case "Medium": return .yellow
            case "Medium-Low": return .cyan
            case "Low": return .blue
            default: return .secondary
            }
        }
    }

    private func getSmartEnergyColor(for score: Double) -> Color {
        switch score {
        case 5.5...6.0: return .red
        case 4.5..<5.5: return .orange
        case 3.5..<4.5: return .yellow
        case 2.5..<3.5: return .green
        case 1.5..<2.5: return .blue
        default: return .purple
        }
    }

    private func getOptimalActivityType() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 2..<4: return "deep work"
        case 4..<6: return "meetings"
        case 8..<10: return "focused learning"
        case 0..<2: return "planning tasks"
        case 10..<12: return "creative work"
        default: return "recovery"
        }
    }
}

// MARK: - Current Meal Guidance Card (Context-Aware)
struct CurrentMealGuidanceCard: View {
    let currentTime: Date
    @State private var isDismissed = false
    @State private var showingMealGuide = false

    var body: some View {
        if let mealInfo = getCurrentMealInfo(), !isDismissed {
            CardView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        // Meal Emoji Icon
                        Text(mealInfo.emoji)
                            .font(.system(size: 44))

                        VStack(alignment: .leading, spacing: 4) {
                            // Friendly Title
                            Text(mealInfo.friendlyTitle)
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text(mealInfo.timeRange)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            isDismissed = true
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(.secondary.opacity(0.6))
                        }
                    }

                    // Friendly Description
                    Text(mealInfo.friendlyDescription)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    // Calorie Guidance
                    HStack {
                        Image(systemName: "flame.fill")
                            .font(.caption)
                            .foregroundColor(mealInfo.color)
                        Text(mealInfo.calories)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(mealInfo.color.opacity(0.1))
                    .cornerRadius(8)

                    // Learn More Button
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        showingMealGuide = true
                    }) {
                        HStack {
                            Text("Learn More About Meal Timing")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.subheadline)
                        }
                        .foregroundColor(mealInfo.color)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(mealInfo.color.opacity(0.1))
                        .cornerRadius(10)
                    }
                }
                .padding(20)
            }
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(.spring(), value: isDismissed)
            .sheet(isPresented: $showingMealGuide) {
                MealTimingGuideModal()
            }
        }
    }

    // MARK: - Helper Functions

    private func getCurrentMealInfo() -> (emoji: String, friendlyTitle: String, friendlyDescription: String, timeRange: String, icon: String, color: Color, calories: String, tcmRationale: String, isActive: Bool)? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since wake (with fractional hours for minutes)
        var hoursAfterWake = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Breakfast Window: 0.5-2.5 hours after wake (based on Huberman - cortisol peak)
        if hoursAfterWake >= 0.5 && hoursAfterWake < 2.5 {
            let breakfastStartHour = (wakeHour + 1) % 24
            let breakfastEndHour = (wakeHour + 2) % 24
            let isActive = hoursAfterWake >= 1.0 && hoursAfterWake < 2.0
            return (
                emoji: "🌅",
                friendlyTitle: isActive ? "Hey, time for breakfast!" : "Breakfast window opening soon",
                friendlyDescription: isActive ? "Your digestive fire is at its peak right now. Make this your biggest, most nourishing meal of the day!" : "Get ready! Your body will be primed for a substantial breakfast soon.",
                timeRange: formatTimeRange(start: breakfastStartHour, end: breakfastEndHour),
                icon: "sun.and.horizon.fill",
                color: .orange,
                calories: "30-40% of daily calories",
                tcmRationale: "Peak digestive fire 1-2 hours after waking. Make this your largest meal for optimal energy throughout the day.",
                isActive: isActive
            )
        }

        // Lunch Window: 4-6 hours after wake
        if hoursAfterWake >= 4.0 && hoursAfterWake < 6.0 {
            let lunchStartHour = (wakeHour + 4) % 24
            let lunchEndHour = (wakeHour + 5) % 24
            let isActive = hoursAfterWake >= 4.5 && hoursAfterWake < 5.5
            return (
                emoji: "🍽️",
                friendlyTitle: isActive ? "Lunch break! 🌟" : "Lunch time approaching",
                friendlyDescription: isActive ? "Perfect timing for a social meal. Your midday energy is strong—enjoy good food with good company!" : "Lunch window opens soon. A great time for connection and nourishment.",
                timeRange: formatTimeRange(start: lunchStartHour, end: lunchEndHour),
                icon: "heart.fill",
                color: .red,
                calories: "20-30% of daily calories",
                tcmRationale: "Midday energy peaks. Perfect for collaborative meals and social connection.",
                isActive: isActive
            )
        }

        // Dinner Window: 10-12 hours after wake (before wind-down)
        if hoursAfterWake >= 10.0 && hoursAfterWake < 12.0 {
            let dinnerStartHour = (wakeHour + 10) % 24
            let dinnerEndHour = (wakeHour + 11) % 24
            let isActive = hoursAfterWake >= 10.5 && hoursAfterWake < 11.5
            return (
                emoji: "🌙",
                friendlyTitle: isActive ? "Light dinner window 💫" : "Dinner time approaching",
                friendlyDescription: isActive ? "Keep it light and easy to digest. Your body is winding down for rest—a lighter meal means better sleep!" : "Dinner window opens soon. Remember: light and early is best for quality sleep.",
                timeRange: formatTimeRange(start: dinnerStartHour, end: dinnerEndHour),
                icon: "moon.fill",
                color: .blue,
                calories: "20-25% of daily calories",
                tcmRationale: "Digestion slows as body prepares for rest. Keep this meal light and early for better sleep.",
                isActive: isActive
            )
        }

        return nil
    }

    // Helper function to format time ranges dynamically
    private func formatTimeRange(start: Int, end: Int) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"

        let calendar = Calendar.current
        let startDate = calendar.date(bySettingHour: start, minute: 0, second: 0, of: Date()) ?? Date()
        let endDate = calendar.date(bySettingHour: end, minute: 0, second: 0, of: Date()) ?? Date()

        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }
}

// MARK: - Meal Timing Guide Modal
struct MealTimingGuideModal: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TCM Meal Timing Guide")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Text("Optimize your energy by eating at the right times")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    // Meal Cards
                    VStack(spacing: 16) {
                        MealTimingDetailCard(
                            time: "7:30 AM - 8:30 AM",
                            title: "Substantial Breakfast",
                            calories: "30-40% of daily calories",
                            description: "Peak digestive fire - largest meal",
                            tcmPhase: "Stomach Time (7-9 AM)",
                            icon: "sun.and.horizon.fill",
                            color: .orange,
                            recommendations: [
                                "Protein-rich foods for sustained energy",
                                "Complex carbohydrates for fuel",
                                "Warm, cooked foods preferred",
                                "Take time to eat mindfully"
                            ]
                        )

                        MealTimingDetailCard(
                            time: "12:00 PM - 1:00 PM",
                            title: "Moderate Lunch",
                            calories: "20-30% of daily calories",
                            description: "Social connection optimal",
                            tcmPhase: "Heart Time (11 AM-1 PM)",
                            icon: "heart.fill",
                            color: .red,
                            recommendations: [
                                "Balanced meal with vegetables",
                                "Lighter than breakfast",
                                "Good time for social meals",
                                "Avoid heavy, greasy foods"
                            ]
                        )

                        MealTimingDetailCard(
                            time: "6:30 PM - 7:30 PM",
                            title: "Light Dinner",
                            calories: "20-25% of daily calories",
                            description: "Early evening transition - lightest meal",
                            tcmPhase: "Kidney Time (5-7 PM)",
                            icon: "moon.fill",
                            color: .blue,
                            recommendations: [
                                "Lightest meal of the day",
                                "Eat at least 3 hours before bed",
                                "Easily digestible foods",
                                "Avoid cold or raw foods"
                            ]
                        )
                    }
                    .padding(.horizontal, 24)

                    // General Tips
                    VStack(alignment: .leading, spacing: 12) {
                        Text("General Tips")
                            .font(.headline)
                            .foregroundColor(.primary)

                        VStack(alignment: .leading, spacing: 8) {
                            TipRow(icon: "clock.fill", text: "Front-load your calories earlier in the day")
                            TipRow(icon: "flame.fill", text: "Digestive fire is strongest in the morning")
                            TipRow(icon: "moon.zzz.fill", text: "Light dinner improves sleep quality")
                            TipRow(icon: "heart.fill", text: "Consistent meal timing optimizes energy")
                        }
                    }
                    .padding(20)
                    .background(Color.primaryRed.opacity(0.05))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }
}

// MARK: - Energy Resources Card
struct EnergyResourcesCard: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @State private var showingFullClock = false
    @State private var showingMealGuide = false

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Text("Energy Resources")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Spacer()

                    Image(systemName: "book.circle.fill")
                        .font(.title3)
                        .foregroundColor(.primaryRed.opacity(0.6))
                }

                Divider()

                // Button: View Full Energy Clock
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    showingFullClock = true
                }) {
                    HStack {
                        Image(systemName: "clock.circle.fill")
                            .font(.title3)
                            .foregroundColor(.primaryRed)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("24-Hour Energy Clock")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            Text("View complete TCM organ clock")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.4))
                    }
                    .padding(.vertical, 8)
                }

                Divider()

                // Button: Meal Timing Guide
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    showingMealGuide = true
                }) {
                    HStack {
                        Image(systemName: "fork.knife.circle.fill")
                            .font(.title3)
                            .foregroundColor(.orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Meal Timing Guide")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            Text("Optimal eating windows & portions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.4))
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingFullClock) {
            NavigationView {
                ScrollView {
                    VStack(spacing: 24) {
                        TCMEnergyClock(
                            currentTime: currentTime,
                            locationManager: locationManager,
                            focusBlockManager: focusBlockManager,
                            energyDisplayMode: energyDisplayMode,
                            autoSelectCurrentHour: true // Auto-select current hour when navigating from Learn More
                        )
                        .padding(.top, 20)
                    }
                    .padding(.bottom, 40)
                }
                .navigationTitle("TCM Energy Clock")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingFullClock = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
        .sheet(isPresented: $showingMealGuide) {
            NavigationView {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        // Header
                        VStack(alignment: .leading, spacing: 8) {
                            Text("TCM Meal Timing Guide")
                                .font(.largeTitle)
                                .fontWeight(.bold)

                            Text("Optimize your energy by eating at the right times")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 24)
                        .padding(.top, 20)

                        // Meal Cards
                        VStack(spacing: 16) {
                            MealTimingDetailCard(
                                time: "7:30 AM - 8:30 AM",
                                title: "Substantial Breakfast",
                                calories: "30-40% of daily calories",
                                description: "Peak digestive fire - largest meal",
                                tcmPhase: "Stomach Time (7-9 AM)",
                                icon: "sun.and.horizon.fill",
                                color: .orange,
                                recommendations: [
                                    "Protein-rich foods for sustained energy",
                                    "Complex carbohydrates for fuel",
                                    "Warm, cooked foods preferred",
                                    "Take time to eat mindfully"
                                ]
                            )

                            MealTimingDetailCard(
                                time: "12:00 PM - 1:00 PM",
                                title: "Moderate Lunch",
                                calories: "20-30% of daily calories",
                                description: "Social connection optimal",
                                tcmPhase: "Heart Time (11 AM-1 PM)",
                                icon: "heart.fill",
                                color: .red,
                                recommendations: [
                                    "Balanced meal with vegetables",
                                    "Lighter than breakfast",
                                    "Good time for social meals",
                                    "Avoid heavy, greasy foods"
                                ]
                            )

                            MealTimingDetailCard(
                                time: "6:30 PM - 7:30 PM",
                                title: "Light Dinner",
                                calories: "20-25% of daily calories",
                                description: "Early evening transition - lightest meal",
                                tcmPhase: "Kidney Time (5-7 PM)",
                                icon: "moon.fill",
                                color: .blue,
                                recommendations: [
                                    "Lightest meal of the day",
                                    "Eat at least 3 hours before bed",
                                    "Easily digestible foods",
                                    "Avoid cold or raw foods"
                                ]
                            )
                        }
                        .padding(.horizontal, 24)

                        // General Tips
                        VStack(alignment: .leading, spacing: 12) {
                            Text("General Tips")
                                .font(.headline)
                                .foregroundColor(.primary)

                            VStack(alignment: .leading, spacing: 8) {
                                TipRow(icon: "clock.fill", text: "Front-load your calories earlier in the day")
                                TipRow(icon: "flame.fill", text: "Digestive fire is strongest in the morning")
                                TipRow(icon: "moon.zzz.fill", text: "Light dinner improves sleep quality")
                                TipRow(icon: "heart.fill", text: "Consistent meal timing optimizes energy")
                            }
                        }
                        .padding(20)
                        .background(Color.primaryRed.opacity(0.05))
                        .cornerRadius(16)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 40)
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingMealGuide = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
    }
}

// MARK: - Helper Views for Meal Guide

struct MealTimingDetailCard: View {
    let time: String
    let title: String
    let calories: String
    let description: String
    let tcmPhase: String
    let icon: String
    let color: Color
    let recommendations: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 60, height: 60)

                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title3)
                        .fontWeight(.bold)

                    Text(time)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "flame.fill")
                        .font(.caption)
                        .foregroundColor(color)
                    Text(calories)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }

                HStack(alignment: .top) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption)
                        .foregroundColor(color)
                    Text("\(tcmPhase): \(description)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Recommendations:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)

                ForEach(recommendations, id: \.self) { recommendation in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(color)
                        Text(recommendation)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .background(color.opacity(0.05))
        .cornerRadius(16)
    }
}

struct TipRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.primaryRed)
                .frame(width: 20)

            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TimeLocationSection: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager

    var body: some View {
        CardView {
                VStack(spacing: 16) {
                // Time and Date
                VStack(spacing: 8) {
                    Text(currentTime, style: .time)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundColor(.primary)
                    
                    Text(currentTime, style: .date)
                        .font(.title3)
                        .foregroundColor(.secondary)
                    
                    // Timezone information
                    if let timeZone = TimeZone.current.abbreviation() {
                        Text(timeZone)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
                
                // Location and Sunrise/Sunset
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    VStack(spacing: 12) {
                    HStack {
                            Image(systemName: "location.fill")
                                .foregroundColor(.secondary)
                            Text(locationManager.locationString)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Sunrise", systemImage: "sunrise.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                Text(sunrise, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 4) {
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
            }
            .padding(20)
        }
    }
}

// MARK: - Current State Hero Section (Consolidated)
struct CurrentStateHeroSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var timeRemaining: TimeInterval = 0
    @State private var showingSmartCreator = false

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                HeroEnergyDisplaySection(
                    currentTime: currentTime,
                    activeBlock: activeBlock,
                    getCurrentEnergyColor: getCurrentEnergyColor,
                    getCurrentTCMPhase: getCurrentTCMPhase,
                    getCurrentEnergyLevel: getCurrentEnergyLevel,
                    getOptimalActivitySuggestion: getOptimalActivitySuggestion,
                    getSimplifiedActivitySuggestion: getSimplifiedActivitySuggestion
                )

                // Active Focus Block or CTA
                if let activeBlock = activeBlock {
                    CurrentStateActiveFocusBlockSection(
                        activeBlock: activeBlock,
                        timeRemaining: timeRemaining,
                        progressPercentage: progressPercentage,
                        focusBlockManager: focusBlockManager,
                        formatTimeRemaining: formatTimeRemaining,
                        getEnergyAlignmentText: getEnergyAlignmentText,
                        getEnergyAlignmentColor: getEnergyAlignmentColor
                    )
                } else {
                    ScheduleFocusBlockCTA(
                        showingSmartCreator: $showingSmartCreator,
                        getOptimalActivityType: getOptimalActivityType
                    )
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .onAppear {
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: CalendarManager(),
                config: .default
            )
        }
    }

    // MARK: - Helper Functions

    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }

    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(100, max(0, (elapsed / totalDuration) * 100))
    }

    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder", "Decision making and planning")
        case 1..<3: return ("肝", "Liver", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung", "Breathing and oxygen circulation")
        default: return ("转", "Transition", "Energy transition period")
        }
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional TCM energy levels
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }
    
    private func getSmartEnergyColor(for score: Double) -> Color {
        // Thermal color scale: Red (high) -> Orange -> Yellow -> Green -> Blue (low)
        switch score {
        case 5.5...6.0: return .red
        case 4.5..<5.5: return .orange
        case 3.5..<4.5: return .yellow
        case 2.5..<3.5: return .green
        case 1.5..<2.5: return .blue
        default: return .purple
        }
    }
    
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        if energyDisplayMode {
            // Smart mode - use thermal color scale based on energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - use traditional TCM energy colors
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            switch energyLevel {
            case "High": return .red                    // Peak Energy (75-100%)
            case "Medium-High": return .orange          // High Energy (50-75%)
            case "Medium": return .yellow               // Moderate Energy - Warm-neutral
            case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
            case "Low": return .blue                    // Low Energy (0-25%)
            default: return .secondary
            }
        }
    }

    private func getOptimalActivitySuggestion() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 9..<11: return "Perfect for Deep Work"
        case 11..<13: return "Ideal for Meetings & Social Tasks"
        case 15..<17: return "Great for Learning & Focus Work"
        case 7..<9: return "Best for Planning & Admin Tasks"
        case 17..<19: return "Good for Creative & Light Tasks"
        default: return "Time for Rest & Recovery"
        }
    }

    private func getSimplifiedActivitySuggestion() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 9..<11: return "Perfect for deep work"
        case 11..<13: return "Great for meetings"
        case 15..<17: return "Good for learning"
        case 7..<9: return "Best for planning"
        case 17..<19: return "Time for creative work"
        case 19..<21: return "Good for light tasks"
        case 21..<23: return "Begin sleep preparation"
        default: return "Time for rest"
        }
    }

    private func getOptimalActivityType() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 2..<4: return "deep work"
        case 4..<6: return "meetings"
        case 8..<10: return "focused learning"
        case 0..<2: return "planning tasks"
        case 10..<12: return "creative work"
        default: return "recovery"
        }
    }

    private func getEnergyAlignmentText() -> String {
        let currentEnergyLevel = getCurrentEnergyLevel()
        let hour = Calendar.current.component(.hour, from: currentTime)
        guard let activeBlock = activeBlock else { return "" }

        // Smart context awareness: Late evening (after 20:00) focus on completion encouragement
        if hour >= 20 {
            let remainingMinutes = Int(timeRemaining / 60)
            if remainingMinutes > 0 {
                return "\(remainingMinutes) minutes left - you've got this!"
            } else {
                return "Almost done!"
            }
        }

        // High energy activities: Deep Work, Creative, Learning
        // Medium energy: Meetings, Admin
        // Low energy: Rest, Light tasks

        switch (currentEnergyLevel, activeBlock.type) {
        case ("High", .deepWork), ("High", .creative), ("Medium-High", .deepWork):
            return "Great energy match!"
        case ("Medium", .meeting), ("Medium-High", .meeting), ("Medium", .admin):
            return "Good energy level"
        case ("Low", .admin), ("Medium-Low", .admin):
            return "Light energy work"
        case ("High", .exercise), ("Medium-High", .exercise):
            return "Perfect energy for exercise"
        case ("Low", .exercise), ("Medium-Low", .exercise):
            return "Consider lighter movement"
        default:
            // Softer language instead of harsh "mismatch"
            return "Consider adjusting pace"
        }
    }

    private func getEnergyAlignmentColor() -> Color {
        let alignmentText = getEnergyAlignmentText()
        let hour = Calendar.current.component(.hour, from: currentTime)

        // Late evening completion encouragement is always positive
        if hour >= 20 && alignmentText.contains("minutes left") {
            return .green
        }

        switch alignmentText {
        case "Great energy match!", "Perfect energy for exercise", "Good energy level":
            return .green
        case "Light energy work", "Consider lighter movement":
            return .orange
        default:
            return .orange  // Changed from .red to .orange for softer feedback
        }
    }
}

// MARK: - CurrentStateHeroSection Sub-Views

struct HeroEnergyDisplaySection: View {
    let currentTime: Date
    let activeBlock: FocusBlockManager.FocusBlock?
    let getCurrentEnergyColor: () -> Color
    let getCurrentTCMPhase: () -> (character: String, name: String, description: String)
    let getCurrentEnergyLevel: () -> String
    let getOptimalActivitySuggestion: () -> String
    let getSimplifiedActivitySuggestion: () -> String
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Large Chinese Character Circle
                ZStack {
                    Circle()
                        .fill(getCurrentEnergyColor())
                        .frame(width: 80, height: 80)

                    Text(getCurrentTCMPhase().character)
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    // Simplified Energy Level + Time Display
                    HStack(spacing: 6) {
                        Text(getCurrentEnergyLevel())
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(getCurrentEnergyColor())
                            .lineLimit(1)

                        Text("•")
                            .foregroundColor(.secondary)

                        Text(currentTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                    }

                    // Short TCM Phase Context
                    Text(getCurrentTCMPhase().name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    // Always show activity suggestion (even with active block)
                    Text(getSimplifiedActivitySuggestion())
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()
            }
        }
    }
}

struct CurrentStateActiveFocusBlockSection: View {
    let activeBlock: FocusBlockManager.FocusBlock
    let timeRemaining: TimeInterval
    let progressPercentage: Double
    @ObservedObject var focusBlockManager: FocusBlockManager
    let formatTimeRemaining: (TimeInterval) -> String
    let getEnergyAlignmentText: () -> String
    let getEnergyAlignmentColor: () -> Color
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "play.circle.fill")
                    .foregroundColor(.green)
                    .font(.title2)

                Text("Active Focus Block")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Spacer()

                // Large Countdown Timer
                Text(formatTimeRemaining(timeRemaining))
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.green)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            HStack(spacing: 12) {
                Image(systemName: activeBlock.type.icon)
                    .foregroundColor(.primaryRed)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(activeBlock.title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeBlock.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        
                        Text(getEnergyAlignmentText())
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(getEnergyAlignmentColor())
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer()

                // Progress indicator
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(progressPercentage))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)

                    ProgressView(value: progressPercentage, total: 100)
                        .progressViewStyle(LinearProgressViewStyle(tint: .green))
                        .frame(width: 60)
                }
            }

            // Action Buttons for Active Block
            HStack(spacing: 12) {
                Button("Extend +15m") {
                    print("🔄 Extending focus block: \(activeBlock.title)")
                    focusBlockManager.extendFocusBlock(activeBlock.id, byMinutes: 15)
                    HapticManager.shared.impact(style: .light)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .frame(maxWidth: .infinity)

                Button("Complete") {
                    focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                    HapticManager.shared.impact(style: .medium)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(.green)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(Color.green.opacity(0.05))
        .cornerRadius(12)
    }
}

struct ScheduleFocusBlockCTA: View {
    @Binding var showingSmartCreator: Bool
    let getOptimalActivityType: () -> String
    
    var body: some View {
        VStack(spacing: 12) {
            Button(action: {
                showingSmartCreator = true
                HapticManager.shared.impact(style: .medium)
            }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                    Text("Schedule Focus Block")
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                }
                .foregroundColor(.white)
                .padding()
                .background(Color.primaryRed)
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())

            Text("Optimal for \(getOptimalActivityType()) right now")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Smart Actions Section (Consolidated)
struct SmartActionsSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab
    @State private var showingSmartCreator = false
    @State private var creatorConfig: SmartFocusBlockCreatorConfig = .default

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Today's Suggestions", systemImage: "lightbulb.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    
                    Spacer()

                    Button("View Full Schedule") {
                        selectedTab = .schedule
                        HapticManager.shared.impact(style: .light)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.primaryRed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                VStack(spacing: 12) {
                    ForEach(getSmartSuggestions(), id: \.id) { suggestion in
                        SmartSuggestionRow(
                            suggestion: suggestion,
                            onAdd: {
                                creatorConfig = SmartFocusBlockCreatorConfig(
                                    preselectedType: ActivityTypeMapper.focusType(for: suggestion.activityType),
                                    preferredStartTime: suggestion.startTime,
                                    source: .suggestion(suggestion)
                                )
                                showingSmartCreator = true
                                HapticManager.shared.impact(style: .medium)
                            }
                        )
                    }

                    if getSmartSuggestions().isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text("Great day! No more optimal times today.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Text("Check back tomorrow for new suggestions.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: CalendarManager(),
                config: creatorConfig
            )
        }
    }

    private func getSmartSuggestions() -> [SuggestedFocusBlock] {
        // Generate 2-3 AI-powered suggestions based on current time and TCM phase
        var suggestions: [SuggestedFocusBlock] = []
        let calendar = Calendar.current
        let _ = calendar.component(.hour, from: currentTime)

        // Generate suggestions for the next few optimal time slots
        let suggestedTimes = getNextOptimalTimes()

        for (index, time) in suggestedTimes.prefix(3).enumerated() {
            let suggestion = generateSuggestionForTime(time, priority: index)
            if !focusBlockManager.hasConflict(startTime: suggestion.startTime, duration: suggestion.duration) {
                suggestions.append(suggestion)
            }
        }

        return suggestions
    }

    private func getNextOptimalTimes() -> [Date] {
        let calendar = Calendar.current
        var optimalTimes: [Date] = []
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Define optimal time slots relative to wake time (hours after waking)
        // Based on circadian rhythm: peak energy at 2-6 hours, second peak at 8-10 hours
        let optimalHoursAfterWake = [2, 4, 5, 6, 7, 8, 9, 10, 11] // Peak productivity periods

        for hoursAfterWake in optimalHoursAfterWake {
            let absoluteHour = (wakeHour + hoursAfterWake) % 24

            // Only suggest times that are at least 30 minutes in the future and still today
            if absoluteHour > currentHour || (absoluteHour == currentHour && currentMinute < 30) {
                if let time = calendar.date(bySettingHour: absoluteHour, minute: 0, second: 0, of: currentTime) {
                    optimalTimes.append(time)
                }
            }
        }

        // If it's late in the day (12+ hours after wake), suggest evening wind-down activities
        var currentHoursAfterWake = currentHour - wakeHour
        if currentHoursAfterWake < 0 { currentHoursAfterWake += 24 }

        if currentHoursAfterWake >= 12 {
            let eveningHoursAfterWake = [12, 13, 14] // Wind-down period
            for hoursAfterWake in eveningHoursAfterWake {
                let absoluteHour = (wakeHour + hoursAfterWake) % 24
                // Only suggest times that are in the future
                if absoluteHour > currentHour || (absoluteHour == currentHour && currentMinute < 30) {
                    if let time = calendar.date(bySettingHour: absoluteHour, minute: 0, second: 0, of: currentTime) {
                        optimalTimes.append(time)
                    }
                }
            }
        }

        // Only return today's suggestions - no tomorrow suggestions
        return optimalTimes
    }

    private func generateSuggestionForTime(_ time: Date, priority: Int) -> SuggestedFocusBlock {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let tcmPhase = getTCMPhaseForHour(hour)

        let (activityType, title, duration, reason) = getSuggestionForHour(hour, tcmPhase: tcmPhase, priority: priority)

        return SuggestedFocusBlock(
            id: UUID(),
            title: title,
            startTime: time,
            duration: duration,
            tcmPhase: tcmPhase,
            reason: reason,
            status: .available,
            activityType: activityType
        )
    }

    private func getTCMPhaseForHour(_ hour: Int) -> String {
        // Calculate hours since wake for personalized TCM phases
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // TCM phases relative to wake time
        switch hoursAfterWake {
        case 0..<2: return "Large Intestine Time"  // 0-2 hrs: Elimination
        case 2..<4: return "Spleen Time"           // 2-4 hrs: Peak mental clarity
        case 4..<6: return "Heart Time"            // 4-6 hrs: Social energy
        case 6..<8: return "Small Intestine Time"  // 6-8 hrs: Processing
        case 8..<10: return "Bladder Time"         // 8-10 hrs: Deep focus
        case 10..<12: return "Kidney Time"         // 10-12 hrs: Wind down
        case 12..<14: return "Pericardium Time"    // 12-14 hrs: Social time
        case 14..<16: return "Triple Burner Time"  // 14-16 hrs: Sleep prep
        case 16..<18: return "Gallbladder Time"    // 16-18 hrs: Sleep window
        case 18..<20: return "Liver Time"          // 18-20 hrs: Deep sleep
        case 20..<22: return "Lung Time"           // 20-22 hrs: Deep restoration
        case 22..<24: return "Stomach Time"        // 22-24 hrs: Pre-wake prep
        default: return "Transition Phase"
        }
    }

    private func getSuggestionForHour(_ hour: Int, tcmPhase: String, priority: Int) -> (ActivityType, String, TimeInterval, String) {
        // Calculate hours since wake for wake-time-relative suggestions
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Circadian-based activity suggestions relative to wake time
        switch hoursAfterWake {
        case 2..<6: // Peak mental clarity (cortisol peak + rising body temp)
            return (.deepWork, "Deep Work Session", 90 * 60, "Peak mental clarity during \(tcmPhase)")
        case 6..<8: // Still high energy but starting to dip
            return (.social, "Team Meeting", 60 * 60, "Good energy for collaboration during \(tcmPhase)")
        case 8..<10: // Second peak - creative hours
            switch priority {
            case 0:
                return (.learning, "Learning Session", 90 * 60, "Optimal for study and focus during \(tcmPhase)")
            default:
                return (.deepWork, "Creative Work", 75 * 60, "Great time for creative problem solving")
            }
        case 10..<12: // Evening - creative projects
            return (.deepWork, "Creative Project", 60 * 60, "Good for creative work during \(tcmPhase)")
        case 12..<14: // Wind-down period
            return (.administrative, "Admin & Planning", 60 * 60, "Good for organizing and light tasks")
        default: // Early morning (0-2 hrs) or late evening (14+ hrs)
            return (.recovery, "Light Tasks", 45 * 60, "Good time for easier activities")
        }
    }
}

// MARK: - Smart Suggestion Row
struct SmartSuggestionRow: View {
    let suggestion: SuggestedFocusBlock
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.startTime, style: .time)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Text("\(Int(suggestion.duration / 60))m")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(width: 50, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Text(suggestion.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(suggestion.reason)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button("Add") {
                onAdd()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.primaryRed)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(8)
    }
}

// MARK: - Daily Progress Ring Section
struct DailyProgressSection: View {
    @ObservedObject var focusBlockManager: FocusBlockManager

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                HStack {
                    Label("Energy Alignment", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }

                HStack(spacing: 24) {
                    // Simplified Progress Ring
                    ZStack {
                        Circle()
                            .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                            .frame(width: 100, height: 100)

                        Circle()
                            .trim(from: 0.0, to: energyOptimizationScore / 100.0)
                            .stroke(
                                ringColor,
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .frame(width: 100, height: 100)
                            .rotationEffect(.degrees(-90))
                            .animation(.easeInOut(duration: 1.0), value: energyOptimizationScore)

                        VStack(spacing: 2) {
                            Text("\(Int(energyOptimizationScore))%")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text("Optimized")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        // Better Text Wrapping for Alignment Stats
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(alignedActivitiesCount) of \(totalActivitiesCount) activities")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Text("perfectly timed")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                        }
                    }

                    Spacer()
                }
            }
            .padding(20)
        }
    }

    // MARK: - Computed Properties

    private var energyOptimizationScore: Double {
        calculateEnergyOptimizationScore()
    }

    private var alignedActivitiesCount: Int {
        getAlignedActivitiesCount()
    }

    private var totalActivitiesCount: Int {
        getTotalActivitiesCount()
    }

    private var ringColor: Color {
        switch energyOptimizationScore {
        case 80...100:
            return .green
        case 60..<80:
            return .orange
        default:
            return .red
        }
    }


    // MARK: - Helper Functions

    private func calculateEnergyOptimizationScore() -> Double {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }

        guard !todayBlocks.isEmpty else { return 0 }

        let alignedBlocks = todayBlocks.filter { block in
            isEnergyAligned(block: block)
        }

        return (Double(alignedBlocks.count) / Double(todayBlocks.count)) * 100
    }

    private func getAlignedActivitiesCount() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }

        return todayBlocks.filter { block in
            isEnergyAligned(block: block)
        }.count
    }

    private func getTotalActivitiesCount() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }.count
    }


    private func isEnergyAligned(block: FocusBlockManager.FocusBlock) -> Bool {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        // Define alignment rules
        switch (energyLevel, block.type) {
        case ("High", .deepWork), ("High", .creative), ("High", .learning):
            return true
        case ("Medium-High", .deepWork), ("Medium-High", .meeting), ("Medium-High", .creative):
            return true
        case ("Medium", .meeting), ("Medium", .admin):
            return true
        case ("Medium-Low", .admin):
            return true
        case ("Low", .admin):
            return true
        default:
            return false
        }
    }
}

// MARK: - Quick Energy Check Section
struct QuickEnergyCheckSection: View {
    @State private var selectedEnergyRating: Int? = nil
    @State private var lastCheckTime: Date = Date()
    @State private var showingCheckAnimation = false

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Energy Check-in", systemImage: "heart.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()

                    if let lastCheck = getLastCheckTime() {
                        Text("Last: \(lastCheck, style: .time)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if shouldShowEnergyCheck() {
                    VStack(spacing: 12) {
                        Text("How's your energy feeling right now?")
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)

                        HStack(spacing: 16) {
                            ForEach(1...5, id: \.self) { rating in
                                EnergyRatingButton(
                                    rating: rating,
                                    isSelected: selectedEnergyRating == rating,
                                    showAnimation: showingCheckAnimation && selectedEnergyRating == rating,
                                    onTap: {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                                            selectedEnergyRating = rating
                                            showingCheckAnimation = true
                                        }

                                        saveEnergyRating(rating)

                                        HapticManager.shared.impact(style: .light)

                                        // Reset animation after delay
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                            showingCheckAnimation = false
                                        }
                                    }
                                )
                            }
                        }

                        if selectedEnergyRating != nil {
                            Text(getEnergyResponseText())
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .transition(.opacity.combined(with: .scale))
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Text(getLastRatingEmoji())
                                .font(.title2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Energy logged: \(getLastRatingText())")
                                    .font(.subheadline)
                                    .foregroundColor(.primary)

                                Text("Check back in \(getNextCheckTime())")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Button("Check Again") {
                            resetEnergyCheck()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(.primaryRed)
                    }
                }
            }
            .padding(20)
        }
    }

    // MARK: - Helper Functions

    private func shouldShowEnergyCheck() -> Bool {
        // Show check-in if no rating today or if it's been more than 2 hours
        if selectedEnergyRating == nil {
            return true
        }

        let timeSinceLastCheck = Date().timeIntervalSince(lastCheckTime)
        return timeSinceLastCheck > (2 * 60 * 60) // 2 hours
    }

    private func saveEnergyRating(_ rating: Int) {
        lastCheckTime = Date()

        // Save to UserDefaults for persistence
        let key = "energyRating_\(DateFormatter.dateKey.string(from: Date()))"
        UserDefaults.standard.set(rating, forKey: key)
        UserDefaults.standard.set(Date(), forKey: "lastEnergyCheckTime")

        // Could also send to analytics or learning system here
        print("Energy rating saved: \(rating) at \(lastCheckTime)")
    }

    private func getLastCheckTime() -> Date? {
        return UserDefaults.standard.object(forKey: "lastEnergyCheckTime") as? Date
    }

    private func getLastRatingEmoji() -> String {
        let key = "energyRating_\(DateFormatter.dateKey.string(from: Date()))"
        let rating = UserDefaults.standard.integer(forKey: key)

        switch rating {
        case 5: return "🔥"
        case 4: return "⚡"
        case 3: return "😊"
        case 2: return "😴"
        case 1: return "😵"
        default: return "❓"
        }
    }

    private func getLastRatingText() -> String {
        let key = "energyRating_\(DateFormatter.dateKey.string(from: Date()))"
        let rating = UserDefaults.standard.integer(forKey: key)

        switch rating {
        case 5: return "Peak Energy"
        case 4: return "High Energy"
        case 3: return "Good Energy"
        case 2: return "Low Energy"
        case 1: return "Very Low"
        default: return "Unknown"
        }
    }

    private func getNextCheckTime() -> String {
        guard let lastCheck = getLastCheckTime() else { return "2 hours" }

        let nextCheck = lastCheck.addingTimeInterval(2 * 60 * 60) // 2 hours
        let timeUntilNext = nextCheck.timeIntervalSince(Date())

        if timeUntilNext <= 0 {
            return "now"
        }

        let hours = Int(timeUntilNext) / 3600
        let minutes = Int(timeUntilNext) % 3600 / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getEnergyResponseText() -> String {
        guard let rating = selectedEnergyRating else { return "" }

        switch rating {
        case 5:
            return "Amazing! Perfect time for your most challenging tasks. 🚀"
        case 4:
            return "Great energy! Good for focus work and creative tasks. ✨"
        case 3:
            return "Solid energy. Perfect for meetings and moderate tasks. 👍"
        case 2:
            return "Low energy. Consider lighter tasks or a short break. 🌱"
        case 1:
            return "Time to rest and recharge. Your body needs recovery. 🛌"
        default:
            return ""
        }
    }

    private func resetEnergyCheck() {
        selectedEnergyRating = nil
    }
}

// MARK: - Energy Rating Button
struct EnergyRatingButton: View {
    let rating: Int
    let isSelected: Bool
    let showAnimation: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(emoji)
                    .font(.largeTitle)
                    .scaleEffect(isSelected ? (showAnimation ? 1.3 : 1.1) : 1.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: showAnimation)

                Text(label)
                    .font(.caption2)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundColor(isSelected ? .primaryRed : .secondary)
            }
            .frame(width: 50, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.primaryRed.opacity(0.1) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var emoji: String {
        switch rating {
        case 5: return "🔥"
        case 4: return "⚡"
        case 3: return "😊"
        case 2: return "😴"
        case 1: return "😵"
        default: return "❓"
        }
    }

    private var label: String {
        switch rating {
        case 5: return "Peak"
        case 4: return "High"
        case 3: return "Good"
        case 2: return "Low"
        case 1: return "Tired"
        default: return "?"
        }
    }
}

// MARK: - DateFormatter Extension
extension DateFormatter {
    static let dateKey: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

struct TCMEnergyStateWithActiveBlockSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var timeRemaining: TimeInterval = 0
    
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }
    
    var body: some View {
                    CardView {
            VStack(spacing: 20) {
                            HStack {
                    Label("Current TCM-Energy State", systemImage: "brain.head.profile")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                HStack(spacing: 20) {
                    // Chinese Character Circle
                    ZStack {
                        Circle()
                            .fill(getCurrentEnergyColor())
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
                        
                        // Energy level indicator
                        HStack(spacing: 4) {
                            Text("Energy:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            Text(getCurrentEnergyLevel())
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(getCurrentEnergyColor())
                        }
                        .padding(.top, 4)
                    }
                    
                                Spacer()
                            }

                // Active Focus Block with Countdown
                if let activeBlock = activeBlock {
                    VStack(spacing: 12) {
                            HStack {
                            Image(systemName: "play.circle.fill")
                                .foregroundColor(.green)
                                        .font(.title3)
                            
                            Text("Active Focus Block")
                                .font(.subheadline)
                                        .fontWeight(.semibold)
                                .foregroundColor(.primary)

                                Spacer()

                            Text(formatTimeRemaining(timeRemaining))
                                        .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.green)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            
                            Button(action: {
                                focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Color.red)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        HStack(spacing: 12) {
                            Image(systemName: activeBlock.type.icon)
                                .foregroundColor(.primaryRed)
                                .font(.title2)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(activeBlock.title)
                        .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text(activeBlock.tcmPhase)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                }

                                Spacer()

                            // Progress indicator
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("\(Int(progressPercentage))%")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                                
                                ProgressView(value: progressPercentage, total: 100)
                                    .progressViewStyle(LinearProgressViewStyle(tint: .green))
                                    .frame(width: 60)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(12)
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            updateTimeRemaining()
        }
        .onAppear {
            updateTimeRemaining()
        }
    }
    
    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        // Use actualEndTime if the block was stopped early, otherwise use planned endTime
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }
    
    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(100, max(0, (elapsed / totalDuration) * 100))
    }
    
    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine Time", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach Time", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen Time", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart Time", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine Time", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder Time", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney Time", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium Time", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner Time", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder Time", "Decision making and planning")
        case 1..<3: return ("肝", "Liver Time", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung Time", "Breathing and oxygen circulation")
        default: return ("转", "Transition Phase", "Energy transition period")
        }
    }
    
    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
    }
    
    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        switch energyLevel {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        default: return .secondary
        }
    }
}

struct ActiveFocusBlockSection: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Active Focus Block", systemImage: "play.circle.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                ActiveFocusBlockCard(
                    block: block,
                    currentTime: currentTime,
                    focusBlockManager: focusBlockManager
                )
            }
            .padding(20)
        }
    }
}

struct SchedulePreviewSection: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let currentTime: Date
    
    var body: some View {
                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                    Label("Today's Schedule Preview", systemImage: "calendar")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                let upcomingBlocks = getUpcomingFocusBlocks()
                
                if upcomingBlocks.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title2)
                                    .foregroundColor(.secondary)
                        Text("No focus blocks scheduled")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    VStack(spacing: 12) {
                        ForEach(upcomingBlocks.prefix(4), id: \.id) { block in
                            HStack(spacing: 12) {
                                // Time
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(block.startTime, style: .time)
                                    .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)
                                    
                                    Text("\(Int(block.duration / 60))m")
                                        .font(.caption2)
                                    .foregroundColor(.secondary)
                                }
                                .frame(width: 50, alignment: .leading)
                                
                                // Activity
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(block.title)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    Text(block.tcmPhase)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                // Status indicator (all upcoming focus blocks are blue)
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 8, height: 8)
                            }
                            .padding(.vertical, 4)
                            
                            if block.id != upcomingBlocks.prefix(4).last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
    
    private func getUpcomingFocusBlocks() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: currentTime)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? currentTime
        
        return focusBlockManager.focusBlocks
            .filter { block in
                // Only show focus blocks that are scheduled for today AND have a start time in the future
                block.startTime >= startOfDay && block.startTime < endOfDay && block.startTime > currentTime
            }
            .sorted { $0.startTime < $1.startTime }
    }
}

struct PerformanceScoreSection: View {
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Performance Score", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                VStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis.circle")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    
                    Text("Coming Soon")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text("Track your performance patterns and get personalized insights")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
            .padding(20)
        }
    }
}
    
    private func getDescriptionForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Elimination and morning preparation"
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
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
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
                
                // Location and Sun Information
                LocationSunInfoSection(
                    currentTime: currentTime,
                    locationManager: locationManager
                )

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
                                .fill(getCurrentEnergyColor())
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


                // TCM Energy Clock
                CardView {
                    TCMEnergyClock(
                        currentTime: currentTime,
                        locationManager: locationManager,
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode,
                        autoSelectCurrentHour: true // Auto-select current hour in main Energy page
                    )
                    }
                    .padding(.horizontal, 24)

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

                // Sleep Data
                VStack(alignment: .leading, spacing: 16) {
                    Text("Sleep Data")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: "moon.fill")
                                    .font(.title3)
                                    .foregroundColor(.blue)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Last Night")
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(healthKitManager.sleepQuality)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(getSleepQualityColor(healthKitManager.sleepQuality))
                                        .cornerRadius(8)

                                    if healthKitManager.sleepDebt > 0 {
                                        Text("Sleep Debt: \(formatSleepDuration(healthKitManager.sleepDebt))")
                                            .font(.caption2)
                                            .foregroundColor(.orange)
                                    }
                                }
                            }

                            if !healthKitManager.isHealthKitAvailable {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(.orange)
                                    Text("HealthKit not available")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                }
                                .padding(.top, 8)
                            } else if healthKitManager.authorizationStatus == .sharingDenied {
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .foregroundColor(.red)
                                    Text("HealthKit access denied")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                }
                                .padding(.top, 8)
                            }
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
        case 21..<23: return "三"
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
        case 23, 0, 1, 2: return "Sleep, rest, and recovery. Your body is in repair mode. Maintain a dark, cool environment and avoid stimulating activities. This is crucial recovery time."
        case 3..<5: return "Deep sleep, dream phase, and restoration. Your body is regenerating and restoring. Ensure uninterrupted sleep for optimal physical and emotional cleansing."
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
    
    // Get energy color for current hour to match TCM clock
    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        if energyDisplayMode {
            // Smart mode - use thermal color scale based on energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - use traditional TCM energy colors
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            switch energyLevel {
            case "High": return .red                    // Peak Energy (75-100%)
            case "Medium-High": return .orange          // High Energy (50-75%)
            case "Medium": return .yellow               // Moderate Energy - Warm-neutral
            case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
            case "Low": return .blue                    // Low Energy (0-25%)
            case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
            default: return .secondary
            }
        }
    }
    
    private func getSmartEnergyColor(for score: Double) -> Color {
        // Thermal color scale: Red (high) -> Orange -> Yellow -> Green -> Blue (low)
        switch score {
        case 5.5...6.0: return .red
        case 4.5..<5.5: return .orange
        case 3.5..<4.5: return .yellow
        case 2.5..<3.5: return .green
        case 1.5..<2.5: return .blue
        default: return .purple
        }
    }

    private func isCurrentMealTime(_ startHour: Int, _ startMinute: Int, _ endHour: Int, _ endMinute: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    private func formatSleepDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration.truncatingRemainder(dividingBy: 3600)) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getSleepQualityColor(_ quality: String) -> Color {
        switch quality.lowercased() {
        case "excellent", "good":
            return .green
        case "fair":
            return .orange
        case "poor", "bad":
            return .red
        default:
            return .secondary
        }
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
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var currentTime = Date()
    @State private var showingSmartCreator = false
    @State private var creatorConfig: SmartFocusBlockCreatorConfig = .default
    @State private var selectedDay = 0 // 0 = Today, 1 = Tomorrow
    @State private var showingClockView = false
    @State private var dismissedConflicts: Set<UUID> = [] // Track dismissed conflicts
    @State private var lastLoadedDay: Date? = nil // Track when dismissed conflicts were last loaded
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
                            creatorConfig = .default
                            showingSmartCreator = true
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
                                ConflictAlertView(conflict: conflict) { action, conflictId in
                                    handleConflictResolution(action, conflictId: conflictId)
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

                    if selectedDay == 0 && !UserDefaults.standard.bool(forKey: "calendarSyncEnabled") && calendarManager.authorizationStatus != .fullAccess && calendarManager.authorizationStatus != .writeOnly {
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
                                        focusBlockManager: focusBlockManager,
                                        energyDisplayMode: energyDisplayMode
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

                    let availableSuggestions = getAvailableSuggestions(for: selectedDay)

                    if availableSuggestions.isEmpty {
                        // Empty state
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.emeraldGreen)

                            Text("No Available Suggestions")
                                .font(.headline)
                                .foregroundColor(.primary)

                            Text("All optimal time slots are either occupied or have passed. Check back later or view tomorrow's suggestions.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 32)
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(availableSuggestions, id: \.id) { block in
                                FocusBlockSuggestionCard(
                                    block: block,
                                    currentTime: currentTime,
                                    focusBlockManager: focusBlockManager,
                                    energyDisplayMode: energyDisplayMode,
                                    onAdd: { suggestion in
                                        HapticManager.shared.impact(style: .medium)
                                        creatorConfig = SmartFocusBlockCreatorConfig(
                                            preselectedType: ActivityTypeMapper.focusType(for: suggestion.activityType),
                                            preferredStartTime: suggestion.startTime,
                                            source: .suggestion(suggestion)
                                        )
                                        showingSmartCreator = true
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 24)
                    }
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

                                    Text(getOptimalCaffeineWindow())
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
            loadDismissedConflicts() // Check for day changes
        }
        .onAppear {
            calendarManager.requestCalendarAccess()
            loadDismissedConflicts()
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                config: creatorConfig,
                energyDisplayMode: energyDisplayMode,
                now: currentTime
            )
        }
    }

    // Static taps into existing instance-level helpers (minimal duplication)


    static func getActivityEnergyRequirementStatic(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .creative: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 3.5
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        }
    }

    private static func _getEnergyTimeSlotsStatic() -> [EnergyTimeSlot] {
        // Reuse getEnergyTimeSlots() by reconstructing slots for the current day
        // We will call the existing global helper via a new lightweight builder
        let hours = Array(0..<24)
        return hours.map { hour in
            EnergyTimeSlot(
                hour: hour,
                level: SmartRecommendationEngine.getTCMEnergyLevel(for: hour),
                activity: "",
                icon: "bolt.fill",
                tcmPhase: "",
                description: ""
            )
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
                    let bEnd = block.actualEndTime
                    if isOverlapping(start, end, block.startTime, bEnd) {
                        return .notAvailable // Conflict with another block
                    }
                }
            }

            // Check for conflicts with calendar events on the same day
            // FIXED: Only check today's events for today's suggestions, not for tomorrow's
            let isToday = calendar.isDateInToday(start)
            if isToday {
                let dayEvents = getTimeSpecificEvents().filter { event in
                    calendar.isDate(event.startDate, inSameDayAs: start)
                }

                for event in dayEvents {
                    if isOverlapping(start, end, event.startDate, event.endDate) {
                        return .notAvailable
                    }
                }
            }
            // For tomorrow's suggestions, we don't have access to tomorrow's calendar events yet
            // So we skip calendar conflict checking for tomorrow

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
                let bEnd = block.actualEndTime
                if isOverlapping(start, end, block.startTime, bEnd) { return true }
            }
            // FIXED: Only check calendar events for today's suggestions
            let isToday = calendar.isDateInToday(start)
            if isToday {
                for event in getTimeSpecificEvents() {
                    if isOverlapping(start, end, event.startDate, event.endDate) { return true }
                }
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
                let bEnd = block.actualEndTime
                if isOverlapping(start, end, block.startTime, bEnd) {
                    return .notAvailable // Conflict with another block
                }
            }
            // FIXED: Only check calendar conflicts for today's suggestions
            let isToday = calendar.isDateInToday(start)
            if isToday {
                for event in getTimeSpecificEvents() {
                    if isOverlapping(start, end, event.startDate, event.endDate) {
                        return .notAvailable
                    }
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
        let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: suggestion.activityType)
    }

    // Filter out calendar events that are actually focus blocks created by our app
    private func getNonFocusBlockEvents() -> [EKEvent] {
        return calendarManager.todayEvents.filter { event in
            // Focus blocks created by our app have titles starting with "🎯"
            !event.title.hasPrefix("🎯")
        }
    }
    
    // Filter out all-day events from conflict detection
    private func getTimeSpecificEvents() -> [EKEvent] {
        let allEvents = getNonFocusBlockEvents()
        let timeSpecificEvents = allEvents.filter { event in
            // Exclude all-day events from conflict detection
            !event.isAllDay
        }
        
        // Debug logging
        let allDayEvents = allEvents.filter { $0.isAllDay }
        if !allDayEvents.isEmpty {
            print("📅 Found \(allDayEvents.count) all-day events (excluded from conflicts): \(allDayEvents.map { $0.title ?? "Unknown" })")
        }
        if !timeSpecificEvents.isEmpty {
            print("📅 Found \(timeSpecificEvents.count) time-specific events (included in conflicts): \(timeSpecificEvents.map { $0.title ?? "Unknown" })")
        }
        
        return timeSpecificEvents
    }

    // Unified schedule combining calendar events and focus blocks
    private func getUnifiedSchedule() -> [ScheduleItem] {
        var items: [ScheduleItem] = []

        // Add calendar events (excluding focus blocks and all-day events for conflict detection)
        for event in getTimeSpecificEvents() {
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
        
        // Add all-day events separately (for display only, not conflict detection)
        for event in getNonFocusBlockEvents().filter({ $0.isAllDay }) {
            items.append(ScheduleItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title,
                startTime: event.startDate,
                endTime: event.endDate,
                type: .calendarEvent,
                icon: "calendar",
                isActive: false // All-day events are never "active" in the traditional sense
            ))
        }

        // Add today's scheduled focus blocks
        let todaysFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, inSameDayAs: currentTime)
        }

        for block in todaysFocusBlocks {
            let endTime = block.actualEndTime
            let isActive = currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly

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
            let endTime = block.actualEndTime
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
    // Get time-specific schedule items for conflict detection (excludes all-day events)
    private func getTimeSpecificScheduleItems() -> [ScheduleItem] {
        var items: [ScheduleItem] = []

        // Add only time-specific calendar events (exclude all-day events)
        for event in getTimeSpecificEvents() {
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
            let endTime = block.actualEndTime
            let isActive = currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly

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

    // Conflict Detection System
    private func detectScheduleConflicts() -> [ScheduleConflict] {
        var conflicts: [ScheduleConflict] = []
        
        // Get only time-specific items for conflict detection (exclude all-day events)
        let todaysItems = getTimeSpecificScheduleItems()

        // Check for time overlaps
        for i in 0..<todaysItems.count {
            for j in (i+1)..<todaysItems.count {
                let item1 = todaysItems[i]
                let item2 = todaysItems[j]

                if isOverlapping(item1.startTime, item1.endTime, item2.startTime, item2.endTime) {
                    // Create stable UUID based on the two overlapping items
                    let overlapContent = "\(item1.title)_\(item2.title)_\(DateFormatter.timeFormatter.string(from: item1.startTime))_overlap"
                    let overlapHash = overlapContent.hashValue
                    let overlapUuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                                                 overlapHash & 0xFFFFFFFF, 
                                                 (overlapHash >> 32) & 0xFFFF, 
                                                 (overlapHash >> 48) & 0xFFFF, 
                                                 (overlapHash >> 64) & 0xFFFF, 
                                                 overlapHash & 0xFFFFFFFFFFFF)
                    let stableId = UUID(uuidString: overlapUuidString) ?? UUID()
                    
                    let conflict = ScheduleConflict(
                        id: stableId,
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
            let activityType = getActivityTypeFromTitle(item.title)
            
            // Use the same energy calculation as UI display for consistency
            let focusBlockType = ActivityTypeMapper.focusType(for: activityType)
            let currentEnergyScore = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: focusBlockType, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
            
            // Calculate match score using the same method as UI
            let matchScore = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)
            
            // Debug logging for energy mismatch detection
            let mode = energyDisplayMode ? "Smart" : "TCM"
            print("🔍 Energy Check (\(mode)): \(item.title) at \(hour):00 - Current Score: \(String(format: "%.1f", currentEnergyScore))")
            print("📊 Match Score: \(String(format: "%.1f", matchScore))% for \(activityType)")

            // Use 50% threshold for optimization triggers (same as UI logic)
            if matchScore <= 50 {
                let severity: ConflictSeverity = matchScore <= 30 ? .high : .medium
                print("⚠️ Energy Mismatch Detected: \(item.title) at \(hour):00 - Severity: \(severity)")

                // Only show medium/high severity mismatches to reduce noise
                if severity != .low {
                    // Create stable UUID based on conflict content
                    let stableId = createStableConflictId(for: item, type: .energyMismatch)
                    
                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .energyMismatch,
                        severity: severity,
                        items: [item],
                        suggestion: getSpecificEnergyMismatchSuggestion(for: item, activityType: activityType, currentTime: hour, allItems: todaysItems),
                        actions: getAvailableTimeActions(for: item, activityType: activityType, allItems: todaysItems)
                    )
                    conflicts.append(conflict)
                    print("✅ Energy Conflict Added: \(item.title) at \(hour):00 with stable ID: \(stableId)")
                }
            }
        }

        // One-time caffeine timing notification (limit to once per session)
        let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
        if !UserDefaults.standard.bool(forKey: todayKey) {
            if let caffeineWarning = getCaffeineTimingWarning() {
                // Create stable UUID for caffeine warning (same every day)
                let caffeineContent = "caffeine_warning_\(Calendar.current.startOfDay(for: currentTime).timeIntervalSince1970)"
                let caffeineHash = caffeineContent.hashValue
                let caffeineUuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                                               caffeineHash & 0xFFFFFFFF, 
                                               (caffeineHash >> 32) & 0xFFFF, 
                                               (caffeineHash >> 48) & 0xFFFF, 
                                               (caffeineHash >> 64) & 0xFFFF, 
                                               caffeineHash & 0xFFFFFFFFFFFF)
                let stableId = UUID(uuidString: caffeineUuidString) ?? UUID()
                
                let conflict = ScheduleConflict(
                    id: stableId,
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

        // Filter out dismissed conflicts
        let filteredConflicts = conflicts.filter { !dismissedConflicts.contains($0.id) }
        if conflicts.count != filteredConflicts.count {
            print("📋 Filtered out \(conflicts.count - filteredConflicts.count) dismissed conflicts")
            for conflict in conflicts {
                if dismissedConflicts.contains(conflict.id) {
                    print("📋 Dismissed conflict: \(conflict.id) - \(conflict.suggestion)")
                }
            }
        }
        
        // Limit total conflicts to top 3 most important
        let sortedConflicts = filteredConflicts.sorted { (a, b) in
            if a.severity != b.severity {
                let severityOrder: [ConflictSeverity] = [.high, .medium, .low]
                return severityOrder.firstIndex(of: a.severity)! < severityOrder.firstIndex(of: b.severity)!
            }
            return a.type == .timeOverlap // Prioritize overlaps
        }

        return Array(sortedConflicts.prefix(3))
    }

    // Helper functions for enhanced conflict detection
    
    private func createStableConflictId(for item: ScheduleItem, type: ConflictType) -> UUID {
        // Create a stable UUID based on the conflict content
        let content = "\(item.title)_\(DateFormatter.timeFormatter.string(from: item.startTime))_\(type)"
        let hash = content.hashValue
        let uuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                               hash & 0xFFFFFFFF, 
                               (hash >> 32) & 0xFFFF, 
                               (hash >> 48) & 0xFFFF, 
                               (hash >> 64) & 0xFFFF, 
                               hash & 0xFFFFFFFFFFFF)
        return UUID(uuidString: uuidString) ?? UUID()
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

    private func handleConflictResolution(_ action: ConflictAction, conflictId: UUID) {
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
            print("🔘 Ignore action triggered: \(action.title)")

            // Mark caffeine warning as shown if user dismissed it
            if action.title == "Got it" {
                let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
                UserDefaults.standard.set(true, forKey: todayKey)
            }
        }
        
        // Dismiss the conflict notification by marking it as dismissed
        dismissConflictForAction(action, conflictId: conflictId)
    }
    
    private func dismissConflictForAction(_ action: ConflictAction, conflictId: UUID) {
        // Mark the specific conflict as dismissed
        dismissedConflicts.insert(conflictId)
        
        // Persist dismissed conflicts to UserDefaults for the current day
        let today = Calendar.current.startOfDay(for: currentTime)
        let todayKey = "dismissedConflicts_\(today.timeIntervalSince1970)"
        let dismissedIds = dismissedConflicts.map { $0.uuidString }
        UserDefaults.standard.set(dismissedIds, forKey: todayKey)
        
        print("✅ Dismissed conflict: \(conflictId) for action: \(action.title)")
    }
    
    private func loadDismissedConflicts() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        // Check if we need to reload dismissed conflicts (new day)
        if lastLoadedDay != today {
            dismissedConflicts.removeAll()
            lastLoadedDay = today
            
            // Load dismissed conflicts for the current day
            let todayKey = "dismissedConflicts_\(today.timeIntervalSince1970)"
            if let dismissedIds = UserDefaults.standard.array(forKey: todayKey) as? [String] {
                dismissedConflicts = Set(dismissedIds.compactMap { UUID(uuidString: $0) })
                print("📋 Loaded \(dismissedConflicts.count) dismissed conflicts for today")
            } else {
                print("📋 No dismissed conflicts found for today")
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
        case .recovery: return "leaf.fill"
        case .meal: return "fork.knife"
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
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        switch activityType {
        case .deepWork:
            // 2-4 hours after wake (cortisol peak + rising body temp)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24]
        case .creative:
            // 2-4 hours OR 8-10 hours after wake (two creative peaks)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .administrative:
            // 4-6 hours after wake (sustained energy, post-peak)
            return [(wakeHour + 4) % 24, (wakeHour + 5) % 24]
        case .physical:
            // 8-10 hours after wake (afternoon peak for exercise)
            return [(wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .social:
            // 5-6 hours (lunch) OR 12-13 hours after wake (evening)
            return [(wakeHour + 5) % 24, (wakeHour + 12) % 24]
        case .learning:
            // 10-11 hours after wake (memory consolidation window)
            return [(wakeHour + 10) % 24, (wakeHour + 11) % 24]
        case .recovery:
            // 6-7 hours after wake (natural afternoon dip)
            return [(wakeHour + 6) % 24, (wakeHour + 7) % 24]
        case .meal:
            // 1, 2 (breakfast), 5 (lunch), 11, 12 hours after wake (dinner)
            return [(wakeHour + 1) % 24, (wakeHour + 2) % 24, (wakeHour + 5) % 24, (wakeHour + 11) % 24, (wakeHour + 12) % 24]
        }
    }


    private func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        let optimalHours = getOptimalTimeForActivity(activityType)
        return optimalHours.contains(hour) || optimalHours.contains(hour - 1) // Allow 1-hour window
    }
    private func getEnergyMismatchWarning(for activityType: ActivityType, at hour: Int) -> String? {
        let currentEnergyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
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
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since wake (with fractional hours for minutes)
        var hoursAfterWake = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Huberman protocol: Wait 90-120 minutes after waking (cortisol peak)
        if hoursAfterWake < 1.5 {
            let optimalStartHour = (wakeHour + 2) % 24
            let optimalStartMinute = 0
            let formatter = DateFormatter()
            formatter.dateFormat = "h:mm a"
            if let optimalTime = calendar.date(bySettingHour: optimalStartHour, minute: optimalStartMinute, second: 0, of: currentTime) {
                return "☕ Wait until \(formatter.string(from: optimalTime)) for optimal caffeine timing"
            }
        }

        // Avoid caffeine 8-10 hours after wake (caffeine half-life + sleep protection)
        if hoursAfterWake >= 8 {
            return "⚠️ Avoid caffeine this late to protect sleep quality"
        }

        return nil
    }

    private func getOptimalCaffeineWindow() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Optimal window: 1.5-8 hours after wake (Huberman protocol)
        let startHour = (wakeHour + 2) % 24  // ~2 hours after wake
        let endHour = (wakeHour + 8) % 24    // 8 hours after wake

        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"

        if let startTime = calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: currentTime),
           let endTime = calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: currentTime) {
            return "Optimal window: \(formatter.string(from: startTime)) - \(formatter.string(from: endTime))"
        }

        return "Optimal window: 1.5-8 hours after waking"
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
    case creative        // Creative work, artistic activities
    case administrative  // Email, planning, organizational tasks
    case physical        // Exercise, movement, sports activities
    case social          // Meetings, collaboration, family time
    case learning        // Skill practice, study, knowledge consolidation
    case recovery        // NSDR, meditation, light activities
    case meal            // Eating periods

    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .administrative: return "doc.text"
        case .physical: return "figure.run"
        case .social: return "person.2"
        case .learning: return "graduationcap"
        case .recovery: return "leaf"
        case .meal: return "fork.knife"
        }
    }

    var optimalEnergyLevel: String {
        switch self {
        case .deepWork: return "High"
        case .creative: return "High"
        case .administrative: return "Medium"
        case .physical: return "High"
        case .social: return "High"
        case .learning: return "Medium"
        case .recovery: return "Medium-Low"
        case .meal: return "Medium"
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
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false
    
    private var isCompleted: Bool {
        return currentTime > item.endTime
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.startTime, style: .time)
                        .font(.caption)
                        .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                        .frame(width: 60, alignment: .leading)

                    Rectangle()
                        .fill(item.isActive ? Color.primaryRed : (isCompleted ? Color.secondary.opacity(0.4) : Color.secondary))
                        .frame(width: 3, height: 40)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: item.icon)
                                .foregroundColor(isCompleted ? .secondary.opacity(0.6) : (item.type == .focusBlock ? .primaryRed : .blue))
                                .font(.system(size: 16))

                            Text(item.title)
                                .font(.headline)
                                .foregroundColor(isCompleted ? .primary.opacity(0.6) : (item.isActive ? .primaryRed : .primary))

                            Spacer()

                            if item.isActive {
                                Image(systemName: "play.circle.fill")
                                    .foregroundColor(.primaryRed)
                                    .font(.title2)
                            } else if isCompleted && item.type == .focusBlock {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green.opacity(0.7))
                                    .font(.title2)
                            }
                        }

                        Text(formatDuration(item.endTime.timeIntervalSince(item.startTime)))
                            .font(.caption)
                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)

                        HStack(spacing: 8) {
                            Text(item.type == .focusBlock ? "Focus Block" : "Calendar Event")
                                .font(.caption2)
                                .foregroundColor(isCompleted ? .secondary.opacity(0.6) : (item.type == .focusBlock ? .primaryRed : .blue))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(isCompleted ? Color.secondary.opacity(0.1) : (item.type == .focusBlock ? Color.primaryRed : Color.blue).opacity(0.1))
                                .cornerRadius(4)

                            // Energy and match info for focus blocks
                            if item.type == .focusBlock {
                                HStack(spacing: 6) {
                                    // Energy level indicator
                                    HStack(spacing: 3) {
                                        Circle()
                                            .fill(getEnergyColor(for: item.startTime))
                                            .frame(width: 8, height: 8)
                                        Text(getEnergyLevel(for: item.startTime))
                                            .font(.caption2)
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                                    }

                                    // Match percentage
                                    HStack(spacing: 3) {
                                        Image(systemName: "target")
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : getMatchColor(for: item.startTime))
                                            .font(.caption2)
                                        Text("\(getMatchPercentage(for: item.startTime))%")
                                            .font(.caption2)
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Text("\(item.endTime, style: .time)")
                    .font(.caption)
                    .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                    .padding(.leading, 63)
            }
        }
        .opacity(isCompleted ? 0.6 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(item.isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
        .contextMenu {
            if item.type == .focusBlock && !isCompleted {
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

    // MARK: - Energy and Match Calculation Methods

    private func getEnergyLevel(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional energy calculation
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getEnergyColor(for time: Date) -> Color {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - thermal scale based on score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - thermal scale based on TCM level
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return getTCMEnergyColor(for: energyLevel)
        }
    }

    private func getMatchPercentage(for time: Date) -> Int {
        guard let focusBlock = getFocusBlockFromItem() else { return 0 }

        let hour = Calendar.current.component(.hour, from: time)
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: focusBlock.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        let match = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: energyScore,
            activityType: ActivityTypeMapper.activityType(for: focusBlock.type)
        )

        return Int(match)
    }

    private func getMatchColor(for time: Date) -> Color {
        let percentage = getMatchPercentage(for: time)

        switch percentage {
        case 80...100: return Color.emeraldGreen
        case 40..<80: return .orange
        default: return .red
        }
    }

    private func getFocusBlockFromItem() -> FocusBlockManager.FocusBlock? {
        return getFocusBlockFromId(item.id)
    }

    // Helper functions for energy color mapping
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 0..<1.5: return "Very Low"
        case 1.5..<2.5: return "Low"
        case 2.5..<3.5: return "Medium-Low"
        case 3.5..<4.5: return "Medium"
        case 4.5..<5.5: return "Medium-High"
        case 5.5...6.0: return "High"
        default: return "Medium"
        }
    }

    private func getSmartEnergyColor(for score: Double) -> Color {
        switch score {
        case 0..<1.5: return .blue.opacity(0.7)      // Very Low - Cold
        case 1.5..<2.5: return .blue                 // Low - Cool
        case 2.5..<3.5: return .cyan                 // Medium-Low - Cool-neutral
        case 3.5..<4.5: return .yellow               // Medium - Warm-neutral
        case 4.5..<5.5: return .orange               // Medium-High - Warm
        case 5.5...6.0: return .red                  // High - Hot
        default: return .yellow                      // Default to Medium
        }
    }

    private func getTCMEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .gray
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

struct ConflictAlertView: View {
    let conflict: ScheduleConflict
    let onResolve: (ConflictAction, UUID) -> Void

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

                // Action Buttons (wrapped layout)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(stride(from: 0, to: conflict.actions.count, by: 2)), id: \.self) { index in
                        HStack(spacing: 8) {
                            Button(conflict.actions[index].title) {
                                HapticManager.shared.impact(style: .light)
                                onResolve(conflict.actions[index], conflict.id)
                            }
                            .buttonStyle(.bordered)
                            .tint(conflict.actions[index].impact > 0 ? .green : (conflict.actions[index].impact < 0 ? .red : .blue))
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)

                            if index + 1 < conflict.actions.count {
                                Button(conflict.actions[index + 1].title) {
                                    HapticManager.shared.impact(style: .light)
                                    onResolve(conflict.actions[index + 1], conflict.id)
                                }
                                .buttonStyle(.bordered)
                                .tint(conflict.actions[index + 1].impact > 0 ? .green : (conflict.actions[index + 1].impact < 0 ? .red : .blue))
                                .controlSize(.small)
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(conflict.severity.color.opacity(0.3), lineWidth: 1)
        )
    }
}
struct UserFocusBlockCardView: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var showingEditSheet = false

    private var isActive: Bool {
        let endTime = block.actualEndTime
        return currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly
    }

    private var isPast: Bool {
        let endTime = block.actualEndTime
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
        return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
    }

    private var energyLevelColor: Color {
        switch energyLevelLabel {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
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
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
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
        case .recovery: return hour >= 13 && hour <= 14
        case .meal: return hour >= 7 && hour <= 8 || hour >= 12 && hour <= 13 || hour >= 18 && hour <= 19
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
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        let activityType = convertToActivityType(selectedType)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel), activityType: activityType)
    }


    private func convertToActivityType(_ focusType: FocusBlockManager.FocusBlockType) -> ActivityType {
        switch focusType {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .admin: return .administrative
        case .learning: return .learning
        case .meeting: return .social
        case .exercise: return .physical
        case .recovery: return .recovery
        case .meal: return .meal
        }
    }



    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 3.5
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        case .creative: return 6.0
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
        if score >= 80 { return .red }      // Peak Energy (75-100%)
        if score >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                        // Low Energy (0-25%)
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
        case .recovery: optimalHours = [13, 14]
        case .meal: optimalHours = [7, 12, 18]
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
        case .recovery:
            return "Recovery sessions work best in 15-30 minute intervals"
        case .meal:
            return "Meal times are typically 15-30 minutes for optimal digestion"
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
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        let activityRequirement = getActivityEnergyRequirement()
        let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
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
        case .recovery:
            return hour >= 13 && hour <= 14 ? 100 : (hour >= 12 && hour <= 15 ? 70 : 40)
        case .meal:
            return (hour >= 7 && hour <= 8) || (hour >= 12 && hour <= 13) || (hour >= 18 && hour <= 19) ? 100 : 60
        }
    }

    private func getScheduleHarmonyScore() -> Double {
        let hasConflicts = hasTimeConflicts()
        let bufferTime = hasAdequateBuffer()

        if hasConflicts { return 0 }
        if bufferTime { return 100 }
        return 70
    }



    private func getActivityEnergyRequirement() -> Double {
        switch activityType {
        case .deepWork, .creative: return 6.0
        case .learning: return 5.0
        case .admin: return 4.0
        case .meeting: return 4.0
        case .exercise: return 6.0
        case .recovery: return 2.0
        case .meal: return 3.0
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
        if score >= 80 { return .red }      // Peak Energy (75-100%)
        if score >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                        // Low Energy (0-25%)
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
        if score >= 80 { return .red }      // Peak Energy (75-100%)
        if score >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                        // Low Energy (0-25%)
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
        case .recovery:
            optimalHours = [(13, "Natural energy dip"), (14, "Restorative period")]
        case .meal:
            optimalHours = [(7, "Breakfast energy"), (12, "Lunch digestion"), (18, "Dinner timing")]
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
        case .recovery:
            if hour >= 13 && hour <= 14 {
                return "Ideal time for recovery! Natural energy dip provides perfect conditions for restorative activities."
            } else {
                return "Recovery activities are most beneficial during natural energy dips when your body is primed for restoration."
            }
        case .meal:
            if (hour >= 7 && hour <= 8) || (hour >= 12 && hour <= 13) || (hour >= 18 && hour <= 19) {
                return "Perfect meal timing! Your digestive system is optimally prepared for nutrient absorption during these windows."
            } else {
                return "Optimal meal times align with your body's natural digestive rhythms for better nutrient absorption."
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

                            // Create updated block preserving the original ID and other properties
                            let updatedBlock = FocusBlockManager.FocusBlock(
                                id: block.id, // Preserve original ID
                                title: selectedType.rawValue,
                                startTime: startDate,
                                duration: durationSeconds,
                                tcmPhase: tcmRecommendation,
                                type: selectedType,
                                eventIdentifier: block.eventIdentifier,
                                reminderOffsetMinutes: block.reminderOffsetMinutes,
                                createdAt: block.createdAt, // Preserve original creation date
                                reportedEnergyLevel: block.reportedEnergyLevel, // Preserve feedback data
                                contextTags: block.contextTags, // Preserve context tags
                                feedbackSubmittedAt: block.feedbackSubmittedAt // Preserve feedback timestamp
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

struct PerformanceView: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var selectedTimeRange: TimeRange = .week

    enum TimeRange: String, CaseIterable {
        case day = "Today"
        case week = "This Week"
        case month = "This Month"
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Performance Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Track your energy patterns and optimize your productivity")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Overall Performance Score
                VStack(alignment: .leading, spacing: 16) {
                    Text("Overall Performance")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                                VStack(spacing: 24) {
                                    // Time Range Selector (positioned as top-right legend)
                                    HStack {
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 8) {
                                            Text("Time Range")
                                                .font(.caption)
                                                .fontWeight(.medium)
                                                .foregroundColor(.secondary)

                                            HStack(spacing: 6) {
                                                ForEach(TimeRange.allCases, id: \.self) { range in
                                                    Button(action: {
                                                        selectedTimeRange = range
                                                    }) {
                                                        Text(range.rawValue)
                                                            .font(.caption2)
                                                            .fontWeight(.medium)
                                                            .foregroundColor(selectedTimeRange == range ? .white : .primary)
                                                            .padding(.horizontal, 10)
                                                            .padding(.vertical, 4)
                                                            .background(
                                                                RoundedRectangle(cornerRadius: 4)
                                                                    .fill(selectedTimeRange == range ? Color.primaryRed : Color.clear)
                                                            )
                                                            .overlay(
                                                                RoundedRectangle(cornerRadius: 4)
                                                                    .stroke(Color.primaryRed, lineWidth: 1)
                                                            )
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    
                                    HStack(alignment: .top, spacing: 16) {
                                        // Current Score section
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Current Score")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                                .textCase(.uppercase)
                                                .tracking(0.5)

                                            Text("\(Int(getOverallPerformanceScore()))%")
                                                .font(.title2)
                                                .fontWeight(.bold)
                                                .foregroundColor(getPerformanceColor(getOverallPerformanceScore()))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                        // Trend section
                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text("Trend")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                                .textCase(.uppercase)
                                                .tracking(0.5)

                                            HStack(spacing: 3) {
                                                Image(systemName: getTrendIcon())
                                                    .foregroundColor(getTrendColor())
                                                    .font(.caption2)
                                                Text(getTrendText())
                                                    .font(.subheadline)
                                                    .fontWeight(.bold)
                                                    .foregroundColor(getTrendColor())
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                            
                            // Performance breakdown by activity
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Activity Performance")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                
                                ForEach(getSortedActivitiesByPerformance(), id: \.self) { activity in
                                    HStack(alignment: .top, spacing: 12) {
                                        // Icon with fixed width for alignment
                                        Image(systemName: activity.icon)
                                            .foregroundColor(.primaryRed)
                                            .frame(width: 24, height: 24)
                                        
                                        // Activity name and time with consistent spacing
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(activity.rawValue)
                                                .font(.body)
                                                .fontWeight(.medium)
                                                .foregroundColor(.primary)
                                            
                                            let timeData = getTotalHoursForActivity(activity)
                                            Text("\(timeData.hours) hr \(timeData.minutes) min")
                                                .font(.subheadline)
                                                .fontWeight(.semibold)
                                                .foregroundColor(getPerformanceColor(getActivityPerformanceScore(activity)))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        
                                        // Performance score with semi-transparent text box
                                        let score = getActivityPerformanceScore(activity)
                                        if score < 0 {
                                            // No focus blocks - show blank
                                            Text("—")
                                                .font(.body)
                                                .fontWeight(.bold)
                                                .foregroundColor(.gray.opacity(0.5))
                                                .frame(width: 60, alignment: .trailing)
                                        } else {
                                            Text("\(Int(score))%")
                                                .font(.body)
                                                .fontWeight(.bold)
                                                .foregroundColor(getPerformanceColor(score))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(getPerformanceColor(score).opacity(0.2))
                                                .cornerRadius(6)
                                                .frame(width: 60, alignment: .trailing)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .padding(20)
                    }
                    .padding(.horizontal, 24)
                }


                // Energy Level Analysis
                VStack(alignment: .leading, spacing: 16) {
                    Text("Energy Level Analysis")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        EnergyPerformanceChart(
                            timeRange: selectedTimeRange,
                            focusBlockManager: focusBlockManager
                        )
                        .padding(20)
                    }
                    .padding(.horizontal, 24)
                }

                // Performance Insights
                VStack(alignment: .leading, spacing: 16) {
                    Text("Performance Insights")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(alignment: .leading, spacing: 20) {
                            // Header with cute styling
                            HStack(spacing: 12) {
                                Text("💡")
                                    .font(.title2)
                                
                                Text("Optimization Tips")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                            }
                            
                            // Tips with better typography
                            VStack(alignment: .leading, spacing: 16) {
                                TipRow(icon: "🧠", text: "Schedule deep work during your peak energy hours")
                                TipRow(icon: "☕", text: "Take breaks during low energy periods")
                                TipRow(icon: "🏃‍♂️", text: "Align physical activities with high energy times")
                                TipRow(icon: "📋", text: "Use recovery periods for administrative tasks")
                            }
                        }
                        .padding(24)
                    }
                    .padding(.horizontal, 24)
                }

                Spacer(minLength: 100)
            }
        }
    }
    
    // MARK: - Performance Calculations
    
    private func getSortedActivitiesByPerformance() -> [FocusBlockManager.FocusBlockType] {
        let activities = FocusBlockManager.FocusBlockType.allCases
        return activities.sorted { activity1, activity2 in
            let score1 = getActivityPerformanceScore(activity1)
            let score2 = getActivityPerformanceScore(activity2)
            
            // Handle cases where no focus blocks exist (score = -1)
            if score1 < 0 && score2 < 0 {
                return activity1.rawValue < activity2.rawValue // Alphabetical if both have no data
            } else if score1 < 0 {
                return false // Put activities with no data at the end
            } else if score2 < 0 {
                return true // Put activities with no data at the end
            } else {
                return score1 > score2 // Sort by performance score (high to low)
            }
        }
    }
    
    private func getOverallPerformanceScore() -> Double {
        let allBlocks = getFilteredFocusBlocks()
        print("📊 getOverallPerformanceScore called with \(allBlocks.count) blocks")
        guard !allBlocks.isEmpty else { return 0 }
        
        let totalScore = allBlocks.reduce(0.0) { total, block in
            // Check if user has provided feedback for this block
            if let reportedEnergy = block.reportedEnergyLevel {
                // Use actual user feedback (convert 1-5 scale to percentage)
                // 1 = 20%, 2 = 40%, 3 = 60%, 4 = 80%, 5 = 100%
                let performanceScore = (Double(reportedEnergy) / 5.0) * 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                print("📊 Performance calculation for \(block.title) (ID: \(block.id.uuidString.prefix(8))):")
                print("📊 - Reported energy: \(reportedEnergy)")
                print("📊 - Performance score: \(performanceScore)")
                print("📊 - Was stopped early: \(block.wasStoppedEarly)")
                print("📊 - Original duration: \(block.duration)")
                print("📊 - Actual duration: \(block.actualDuration ?? 0)")
                print("📊 - Duration factor: \(durationFactor)")
                print("📊 - Final score: \(performanceScore * durationFactor)")
                
                return total + (performanceScore * durationFactor)
            } else {
                // Fall back to theoretical calculation
                let hour = Calendar.current.component(.hour, from: block.startTime)
                let energyScore = focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour)
                let activityType = ActivityTypeMapper.activityType(for: block.type)
                let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (compatibility * 100 * durationFactor)
            }
        }
        
        return totalScore / Double(allBlocks.count)
    }
    
    private func getActivityPerformanceScore(_ activity: FocusBlockManager.FocusBlockType) -> Double {
        let filteredBlocks = getFilteredFocusBlocks()
        let activityBlocks = filteredBlocks.filter { $0.type == activity }
        guard !activityBlocks.isEmpty else { return -1 } // Return -1 to indicate no blocks
        
        // Use actual user feedback if available, otherwise calculate theoretical performance
        let totalScore = activityBlocks.reduce(0.0) { total, block in
            // Check if user has provided feedback for this block
            if let reportedEnergy = block.reportedEnergyLevel {
                // Use actual user feedback (convert 1-5 scale to percentage)
                // 1 = 20%, 2 = 40%, 3 = 60%, 4 = 80%, 5 = 100%
                let performanceScore = (Double(reportedEnergy) / 5.0) * 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (performanceScore * durationFactor)
            } else {
                // Fall back to theoretical calculation
                let hour = Calendar.current.component(.hour, from: block.startTime)
                let energyScore = focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour)
                let activityType = ActivityTypeMapper.activityType(for: block.type)
                let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                
                // Apply duration completion factor if block was stopped early
                let durationFactor = block.wasStoppedEarly ? 
                    (block.actualDuration ?? block.duration) / block.duration : 1.0
                
                return total + (compatibility * 100 * durationFactor)
            }
        }
        
        return totalScore / Double(activityBlocks.count)
    }
    
    private func getPeakPerformanceHours() -> [(hour: Int, energyLevel: String, performanceScore: Double)] {
        var hourScores: [(hour: Int, energyLevel: String, performanceScore: Double)] = []
        let filteredBlocks = getFilteredFocusBlocks()
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
            
            // Calculate performance based on actual focus blocks at this hour
            let blocksAtHour = filteredBlocks.filter { 
                Calendar.current.component(.hour, from: $0.startTime) == hour 
            }
            
            if blocksAtHour.isEmpty {
                // If no blocks at this hour, calculate theoretical performance
                let activityTypes = FocusBlockManager.FocusBlockType.allCases
                let totalScore = activityTypes.reduce(0.0) { total, activity in
                    let activityType = ActivityTypeMapper.activityType(for: activity)
                    let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                    return total + (compatibility * 100)
                }
                let averageScore = totalScore / Double(activityTypes.count)
                hourScores.append((hour: hour, energyLevel: energyLevel, performanceScore: averageScore))
            } else {
                // Calculate actual performance from focus blocks
                let totalScore = blocksAtHour.reduce(0.0) { total, block in
                    let activityType = ActivityTypeMapper.activityType(for: block.type)
                    let requirement = ScheduleView.getActivityEnergyRequirementStatic(activityType)
                    let compatibility = max(0.0, 1.0 - abs(energyScore - requirement) / 5.0)
                    return total + (compatibility * 100)
                }
                let averageScore = totalScore / Double(blocksAtHour.count)
                hourScores.append((hour: hour, energyLevel: energyLevel, performanceScore: averageScore))
            }
        }
        
        // Return top 5 hours with actual performance data
        return hourScores.sorted { $0.performanceScore > $1.performanceScore }.prefix(5).map { $0 }
    }
    
    private func getTotalHoursForActivity(_ activity: FocusBlockManager.FocusBlockType) -> (hours: Int, minutes: Int) {
        let filteredBlocks = getFilteredFocusBlocks()
        let activityBlocks = filteredBlocks.filter { $0.type == activity }
        let totalMinutes = activityBlocks.reduce(0.0) { total, block in
            // Use actual duration if the block was stopped early, otherwise use planned duration
            let duration = block.wasStoppedEarly ? (block.actualDuration ?? block.duration) : block.duration
            return total + duration / 60.0 // Convert seconds to minutes
        }
        let hours = Int(totalMinutes) / 60
        let minutes = Int(totalMinutes) % 60
        return (hours: hours, minutes: minutes)
    }
    
    private func getFilteredFocusBlocks() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let now = Date()
        
        print("📊 PerformanceView.getFilteredFocusBlocks() called with timeRange: \(selectedTimeRange)")
        print("📊 Total focus blocks in manager: \(focusBlockManager.focusBlocks.count)")
        
        switch selectedTimeRange {
        case .day:
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfDay && block.startTime < endOfDay
            }
            print("📊 Day filter: \(filtered.count) blocks")
            for block in filtered {
                print("📊 - \(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)")
            }
            return filtered
        case .week:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let endOfWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfWeek) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfWeek && block.startTime < endOfWeek
            }
            print("📊 Week filter: \(filtered.count) blocks")
            for block in filtered {
                print("📊 - \(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)")
            }
            return filtered
        case .month:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let endOfMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) ?? now
            let filtered = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfMonth && block.startTime < endOfMonth
            }
            print("📊 Month filter: \(filtered.count) blocks")
            for block in filtered {
                print("📊 - \(block.title) (ID: \(block.id.uuidString.prefix(8))) - Was stopped early: \(block.wasStoppedEarly)")
            }
            return filtered
        }
    }
    
    private func getPerformanceColor(_ score: Double) -> Color {
        // Handle case where no focus blocks exist (score = -1)
        if score < 0 {
            return .gray.opacity(0.5)         // Light grey for no data
        }
        
        // Use same color system as PerformanceBadge in focus block suggestions
        if score >= 80 { return .red }        // Peak Performance (≥80%)
        if score >= 60 { return .orange }     // High Performance (≥60%)
        return .blue                          // Low Performance (<60%)
    }
    
    private func getPerformanceLevel(_ score: Double) -> String {
        // Handle case where no focus blocks exist (score = -1)
        if score < 0 {
            return "No Data"
        }
        
        // Map performance scores to levels (similar to energy levels but for performance)
        if score >= 80 { return "High" }           // Peak Performance
        if score >= 60 { return "Medium-High" }    // High Performance  
        if score >= 40 { return "Medium" }         // Moderate Performance
        if score >= 20 { return "Medium-Low" }     // Low Performance
        return "Low"                               // Very Low Performance
    }
    
    // MARK: - Trend Calculation
    
    private func getTrendText() -> String {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return "0%"
        } else if difference > 0 {
            return "+\(Int(difference))%"
        } else {
            return "\(Int(difference))%"
        }
    }
    
    private func getTrendIcon() -> String {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return "minus"
        } else if difference > 0 {
            return "arrow.up.right"
        } else {
            return "arrow.down.right"
        }
    }
    
    private func getTrendColor() -> Color {
        let currentScore = getOverallPerformanceScore()
        let previousScore = getPreviousPeriodPerformanceScore()
        let difference = currentScore - previousScore
        
        if abs(difference) < 1 {
            return .secondary
        } else if difference > 0 {
            return .red            // Peak Energy (75-100%)
        } else {
            return .blue           // Low Energy (0-25%)
        }
    }
    
    private func getPreviousPeriodPerformanceScore() -> Double {
        let calendar = Calendar.current
        let now = Date()
        
        switch selectedTimeRange {
        case .day:
            // Compare with yesterday
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
            let startOfYesterday = calendar.startOfDay(for: yesterday)
            let endOfYesterday = calendar.date(byAdding: .day, value: 1, to: startOfYesterday) ?? now
            let yesterdayBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfYesterday && block.startTime < endOfYesterday
            }
            return calculatePerformanceScore(for: yesterdayBlocks)
            
        case .week:
            // Compare with previous week
            let previousWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: now) ?? now
            let startOfPreviousWeek = calendar.dateInterval(of: .weekOfYear, for: previousWeek)?.start ?? now
            let endOfPreviousWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfPreviousWeek) ?? now
            let previousWeekBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfPreviousWeek && block.startTime < endOfPreviousWeek
            }
            return calculatePerformanceScore(for: previousWeekBlocks)
            
        case .month:
            // Compare with previous month
            let previousMonth = calendar.date(byAdding: .month, value: -1, to: now) ?? now
            let startOfPreviousMonth = calendar.dateInterval(of: .month, for: previousMonth)?.start ?? now
            let endOfPreviousMonth = calendar.date(byAdding: .month, value: 1, to: startOfPreviousMonth) ?? now
            let previousMonthBlocks = focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfPreviousMonth && block.startTime < endOfPreviousMonth
            }
            return calculatePerformanceScore(for: previousMonthBlocks)
        }
    }
    
    private func calculatePerformanceScore(for blocks: [FocusBlockManager.FocusBlock]) -> Double {
        guard !blocks.isEmpty else { return 0 }
        
        let totalScore = blocks.reduce(0.0) { total, block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyScore = focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour)
            let activityType = ActivityTypeMapper.activityType(for: block.type)
            let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
            return total + (compatibility * 100)
        }
        
        return totalScore / Double(blocks.count)
    }
    
    // MARK: - Energy Level Color Coding
    
    private func getEnergyLevelColor(_ energyLevel: String) -> Color {
        switch energyLevel.lowercased() {
        case "high":
            return .red            // Peak Energy (75-100%)
        case "medium-high":
            return .orange         // High Energy (50-75%)
        case "medium":
            return .green           // Moderate (25-50%)
        case "medium-low":
            return .blue            // Low Energy (0-25%)
        case "low":
            return .blue            // Low Energy (0-25%)
        default:
            return .secondary
        }
    }
}

struct EnergyPerformanceChart: View {
    let timeRange: PerformanceView.TimeRange
    let focusBlockManager: FocusBlockManager
    
    @State private var selectedHour: Int? = nil
    @State private var showTooltip = false
    @State private var tooltipPosition: CGPoint = .zero
    @State private var animationProgress: Double = 0.0
    
    // Professional color palette
    private let backgroundColor = Color(hex: "#F8FAFC")
    private let primaryTextColor = Color(hex: "#1F2937")
    private let secondaryTextColor = Color(hex: "#6B7280")
    private let gridLineColor = Color(hex: "#E5E7EB")
    
    // Energy gradient colors (blue to red)
    private let energyGradientColors = [
        Color(hex: "#3B82F6"), // Blue
        Color(hex: "#EF4444")  // Red
    ]
    
    private let performanceColor = Color(hex: "#8B5CF6") // Purple
    
    // TCM Energy zone colors with transparency
    private let tcmZoneColors = [
        Color.blue.opacity(0.15),      // Low Energy (0-25%) - Blue
        Color.green.opacity(0.15),     // Moderate (25-50%) - Green  
        Color.orange.opacity(0.15),    // High Energy (50-75%) - Orange
        Color.red.opacity(0.15)        // Peak Energy (75-100%) - Red
    ]
    
    private let energyZoneColors = [
        Color(hex: "#3b82f6").opacity(0.1),      // Low Energy (0-25%) - Blue
        Color(hex: "#10b981").opacity(0.1),      // Moderate (25-50%) - Green  
        Color(hex: "#f59e0b").opacity(0.1),      // High Energy (50-75%) - Orange
        Color(hex: "#ef4444").opacity(0.1)       // Peak Energy (75-100%) - Red
    ]
    
    private var chartData: [(hour: Int, energyLevel: String, energyScore: Double, performanceScore: Double)] {
        var data: [(hour: Int, energyLevel: String, energyScore: Double, performanceScore: Double)] = []
        let filteredBlocks = getFilteredFocusBlocks()
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
            
            // Calculate performance based on actual focus blocks at this hour
            let blocksAtHour = filteredBlocks.filter { 
                Calendar.current.component(.hour, from: $0.startTime) == hour 
            }
            
            let performanceScore: Double
            if blocksAtHour.isEmpty {
                // If no blocks at this hour, calculate theoretical performance
                let activityTypes = FocusBlockManager.FocusBlockType.allCases
                let totalScore = activityTypes.reduce(0.0) { total, activity in
                    let activityType = ActivityTypeMapper.activityType(for: activity)
                    let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                    return total + (compatibility * 100)
                }
                performanceScore = totalScore / Double(activityTypes.count)
            } else {
                // Calculate actual performance from focus blocks
                let totalScore = blocksAtHour.reduce(0.0) { total, block in
                    let activityType = ActivityTypeMapper.activityType(for: block.type)
                    let requirement = ScheduleView.getActivityEnergyRequirementStatic(activityType)
                    let compatibility = max(0.0, 1.0 - abs(energyScore - requirement) / 5.0)
                    return total + (compatibility * 100)
                }
                performanceScore = totalScore / Double(blocksAtHour.count)
            }
            
            data.append((hour: hour, energyLevel: energyLevel, energyScore: energyScore, performanceScore: performanceScore))
        }
        
        return data
    }
    
    private func getFilteredFocusBlocks() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let now = Date()
        
        switch timeRange {
        case .day:
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfDay && block.startTime < endOfDay
            }
        case .week:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let endOfWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfWeek) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfWeek && block.startTime < endOfWeek
            }
        case .month:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let endOfMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfMonth && block.startTime < endOfMonth
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Enhanced Header with gradient background
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Energy Schedule")
                            .font(.system(size: 24, weight: .bold, design: .default))
                            .foregroundColor(.white)
                        
                        Text("Your personalized energy pattern for today")
                            .font(.system(size: 14, weight: .medium, design: .default))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    
                    Spacer()
                    
                    // Energy status indicator
                    VStack(spacing: 3) {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 10, height: 10)
                        Text("Now")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                
                // Quick stats row
                HStack(spacing: 16) {
                    QuickStatView(
                        title: "Peak",
                        value: getPeakEnergyTime(),
                        color: .red
                    )
                    QuickStatView(
                        title: "Current",
                        value: "\(Int(getCurrentEnergyPercentage()))%",
                        color: getCurrentEnergyColor()
                    )
                    QuickStatView(
                        title: "Trend",
                        value: getEnergyTrend(),
                        color: getTrendColor()
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color(hex: "#667eea"),
                        Color(hex: "#764ba2")
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(20, corners: [.topLeft, .topRight])
            
            // Enhanced Chart Container with modern design
            VStack(spacing: 0) {
                GeometryReader { geometry in
                    let chartWidth = geometry.size.width
                    let chartHeight = geometry.size.height
                    let padding: CGFloat = 40
                    let plotWidth = chartWidth - (padding * 2)
                    let plotHeight = chartHeight - (padding * 2)
                    
                    ZStack {
                        // Modern background with subtle gradient
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color.white,
                                        Color(hex: "#f8fafc")
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        
                        // Background energy zones removed for cleaner look
                        
                        // Enhanced grid lines with better styling
                        ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                            let y = padding + (CGFloat(hour) / 23.0) * plotHeight
                            
                            Path { path in
                                path.move(to: CGPoint(x: padding, y: y))
                                path.addLine(to: CGPoint(x: chartWidth - padding, y: y))
                            }
                            .stroke(
                                Color(hex: "#e2e8f0"),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                            )
                        }
                        
                        // Enhanced Energy Line with gradient and glow effect
                        Path { path in
                            let data = chartData
                            var points: [CGPoint] = []
                            
                            for (index, dataPoint) in data.enumerated() {
                                let energyPercentage = (dataPoint.energyScore / 5.0) * 100.0
                                let x = padding + (CGFloat(energyPercentage) / 100.0) * plotWidth
                                let y = padding + (CGFloat(index) / 23.0) * plotHeight
                                points.append(CGPoint(x: x, y: y))
                            }
                            
                            if !points.isEmpty {
                                path.move(to: points[0])
                                for i in 1..<points.count {
                                    let previousPoint = points[i-1]
                                    let currentPoint = points[i]
                                    let controlPoint1 = CGPoint(
                                        x: previousPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.3
                                    )
                                    let controlPoint2 = CGPoint(
                                        x: currentPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.7
                                    )
                                    path.addCurve(to: currentPoint, control1: controlPoint1, control2: controlPoint2)
                                }
                            }
                        }
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.blue,      // Low energy
                                    Color.yellow,    // Medium energy  
                                    Color.orange,    // High energy
                                    Color.red        // Peak energy
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                        .scaleEffect(x: animationProgress)
                        .animation(.easeInOut(duration: 1.5), value: animationProgress)
                        .shadow(color: Color.red.opacity(0.3), radius: 8, x: 0, y: 2)
                        
                        // Enhanced Performance Line with modern styling
                        Path { path in
                            let data = chartData
                            var points: [CGPoint] = []
                            
                            for (index, dataPoint) in data.enumerated() {
                                let x = padding + (CGFloat(dataPoint.performanceScore) / 100.0) * plotWidth
                                let y = padding + (CGFloat(index) / 23.0) * plotHeight
                                points.append(CGPoint(x: x, y: y))
                            }
                            
                            if !points.isEmpty {
                                path.move(to: points[0])
                                for i in 1..<points.count {
                                    let previousPoint = points[i-1]
                                    let currentPoint = points[i]
                                    let controlPoint1 = CGPoint(
                                        x: previousPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.3
                                    )
                                    let controlPoint2 = CGPoint(
                                        x: currentPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.7
                                    )
                                    path.addCurve(to: currentPoint, control1: controlPoint1, control2: controlPoint2)
                                }
                            }
                        }
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "#9c27b0"),
                                    Color(hex: "#673ab7")
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [12, 6])
                        )
                        .scaleEffect(x: animationProgress)
                        .animation(.easeInOut(duration: 1.5), value: animationProgress)
                        .shadow(color: Color(hex: "#9c27b0").opacity(0.3), radius: 8, x: 0, y: 2)
                        
                        // Interactive data points with hover tooltips
                        ForEach(Array(chartData.enumerated()), id: \.offset) { index, dataPoint in
                            let energyPercentage = (dataPoint.energyScore / 5.0) * 100.0
                            let x = padding + (CGFloat(energyPercentage) / 100.0) * plotWidth
                            let y = padding + (CGFloat(index) / 23.0) * plotHeight
                            
                            Circle()
                                .fill(Color.white)
                                .frame(width: 8, height: 8)
                                .overlay(
                                    Circle()
                                        .stroke(getTCMEnergyColorForScore(dataPoint.energyScore), lineWidth: 2)
                                )
                                .position(x: x, y: y)
                                .scaleEffect(animationProgress)
                                .animation(.easeInOut(duration: 1.5).delay(Double(index) * 0.05), value: animationProgress)
                                .onTapGesture {
                                    selectedHour = index
                                    tooltipPosition = CGPoint(x: x, y: y - 60)
                                    showTooltip = true
                                }
                        }
                        
                        // Enhanced Time Labels with better typography
                        ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                            let y = padding + (CGFloat(hour) / 23.0) * plotHeight
                            let timeText = hour == 0 ? "12 AM" : 
                                          hour == 6 ? "6 AM" : 
                                          hour == 12 ? "12 PM" : 
                                          hour == 18 ? "6 PM" : "11 PM"
                            
                            Text(timeText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Color(hex: "#475569"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.9))
                                        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
                                )
                                .position(x: 18, y: y)
                        }
                        
                        // Enhanced Energy Level Labels - aligned with TCM colors
                        ForEach([(20, "Low", Color.blue), 
                                 (40, "Medium", Color.green), 
                                 (60, "High", Color.orange), 
                                 (80, "Peak", Color.red)], 
                                id: \.0) { level in
                            let x = padding + (CGFloat(level.0) / 100.0) * plotWidth
                            
                            VStack(spacing: 3) {
                                Circle()
                                    .fill(level.2)
                                    .frame(width: 6, height: 6)
                                Text(level.1)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(Color(hex: "#475569"))
                            }
                            .position(x: x, y: chartHeight - 16)
                        }
                        
                        // Enhanced current time indicator with modern design
                        let currentHour = Calendar.current.component(.hour, from: Date())
                        let currentY = padding + (CGFloat(currentHour) / 23.0) * plotHeight
                        
                        VStack(spacing: 0) {
                            Path { path in
                                path.move(to: CGPoint(x: padding, y: currentY))
                                path.addLine(to: CGPoint(x: chartWidth - padding, y: currentY))
                            }
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color(hex: "#ef4444"),
                                        Color(hex: "#dc2626")
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .shadow(color: Color(hex: "#ef4444").opacity(0.5), radius: 4, x: 0, y: 0)
                            
                            // Current time label
                            Text("NOW")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(Color(hex: "#ef4444"))
                                )
                                .position(x: chartWidth - 30, y: currentY)
                        }
                        
                        // Enhanced Tooltip with detailed information
                        if showTooltip, let hour = selectedHour {
                            let dataPoint = chartData[hour]
                            let timeText = hour == 0 ? "12:00 AM" : 
                                          hour < 12 ? "\(hour):00 AM" : 
                                          hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
                            
                            VStack(spacing: 10) {
                                // Header
                                HStack {
                                    Text("Time: \(timeText)")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(Color(hex: "#1e293b"))
                                    Spacer()
                                    Button(action: { showTooltip = false }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(Color(hex: "#94a3b8"))
                                    }
                                }
                                
                                Divider()
                                
                                // Energy Level
                                HStack {
                                    Circle()
                                        .fill(getTCMEnergyColorForScore(dataPoint.energyScore))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Natural Energy")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text("\(Int(dataPoint.energyScore * 20))% - \(getEnergyLevelName(dataPoint.energyScore))")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                                
                                // Performance Score
                                HStack {
                                    Circle()
                                        .fill(Color(hex: "#9c27b0"))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Task Performance")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text("\(Int(dataPoint.performanceScore))% - \(getPerformanceDescription(dataPoint.performanceScore))")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                                
                                // TCM Phase Info
                                HStack {
                                    Circle()
                                        .fill(Color(hex: "#f59e0b"))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("TCM Phase")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text(getTCMPhaseForHour(hour))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white)
                                    .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 8)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(hex: "#e2e8f0"), lineWidth: 1)
                            )
                            .position(x: tooltipPosition.x, y: tooltipPosition.y)
                        }
                    }
                }
                .frame(height: 500) // Increased height for better proportions
            }
            .background(Color.white)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 6)
            .padding(.horizontal, 12) // Reduced padding to make chart wider
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5)) {
                    animationProgress = 1.0
                }
            }
            .onTapGesture {
                showTooltip = false
            }
            
            // Enhanced Legend with TCM colors and explanation
            VStack(spacing: 12) {
                HStack(spacing: 24) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.green, Color.orange, Color.red]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 20, height: 3)
                            .cornerRadius(1.5)
                        Text("Natural Energy (TCM)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                    }
                    
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(Color(hex: "#9c27b0"))
                            .frame(width: 20, height: 3)
                            .cornerRadius(1.5)
                            .overlay(
                                Rectangle()
                                    .fill(Color.clear)
                                    .frame(width: 20, height: 3)
                                    .background(
                                        Path { path in
                                            path.move(to: CGPoint(x: 0, y: 1.5))
                                            path.addLine(to: CGPoint(x: 5, y: 1.5))
                                            path.move(to: CGPoint(x: 7, y: 1.5))
                                            path.addLine(to: CGPoint(x: 12, y: 1.5))
                                            path.move(to: CGPoint(x: 14, y: 1.5))
                                            path.addLine(to: CGPoint(x: 20, y: 1.5))
                                        }
                                        .stroke(Color(hex: "#9c27b0"), lineWidth: 3)
                                    )
                            )
                        Text("Task Performance")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                    }
                    
                    Spacer()
                }
                
                // Explanation text
                Text("Task Performance shows how well you can perform different activities based on your natural energy levels and focus blocks")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(Color(hex: "#94A3B8"))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            // Bottom Color Legend - Shows TCM energy zones
            HStack(spacing: 0) {
                ForEach([(Color.blue, "Low Energy\n0-25%"), 
                         (Color.yellow, "Medium\n25-50%"), 
                         (Color.orange, "High Energy\n50-75%"), 
                         (Color.red, "Peak Energy\n75-100%")], 
                        id: \.1) { color, label in
                    VStack(spacing: 6) {
                        Circle()
                            .fill(color)
                            .frame(width: 10, height: 10)
                        Text(label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(color.opacity(0.1))
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            // Enhanced Insights Section with modern design
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Key Insights")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(primaryTextColor)
                    
                    Spacer()
                    
                    // Insight type selector
                    HStack(spacing: 8) {
                        Text("Today")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "#667eea"))
                            )
                        
                        Text("Week")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748b"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "#f1f5f9"))
                            )
                    }
                }
                .padding(.horizontal, 24)
                
                // Enhanced insights grid
                VStack(spacing: 16) {
                    // Top row - Main insights
                    HStack(spacing: 16) {
                        EnhancedInsightCard(
                            title: "Peak Performance",
                            value: getPeakEnergyTime(),
                            subtitle: "Best for deep work",
                            color: Color(hex: "#ef4444"),
                            icon: "arrow.up.circle.fill",
                            trend: getPerformanceTrend()
                        )
                        
                        EnhancedInsightCard(
                            title: "Energy Dip",
                            value: getEnergyDipTime(),
                            subtitle: "Take a break",
                            color: Color(hex: "#3b82f6"),
                            icon: "arrow.down.circle.fill",
                            trend: nil
                        )
                    }
                    
                    // Bottom row - Additional insights
                    HStack(spacing: 16) {
                        EnhancedInsightCard(
                            title: "Optimal Window",
                            value: getOptimalWindow(),
                            subtitle: "High performance zone",
                            color: Color(hex: "#10b981"),
                            icon: "clock.fill",
                            trend: nil
                        )
                        
                        EnhancedInsightCard(
                            title: "Current Status",
                            value: "\(Int(getCurrentEnergyPercentage()))%",
                            subtitle: getEnergyTrend(),
                            color: getCurrentEnergyColor(),
                            icon: "battery.100.bolt",
                            trend: nil
                        )
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.top, 32)
        }
    }
    
    // Helper function to get TCM color for performance score
    private func getTCMColorForPerformance(_ score: Double) -> Color {
        switch score {
        case 80...100:
            return Color.emeraldGreen  // Peak Performance
        case 60..<80:
            return Color.orange   // High Performance
        case 40..<60:
            return Color.green    // Moderate Performance
        case 20..<40:
            return Color.blue     // Low Performance
        default:
            return Color.blue.opacity(0.7)  // Very Low Performance
        }
    }
    
    // Helper function to get energy level colors for grid lines
    private func getEnergyLevelColor(for percentage: Int) -> Color {
        switch percentage {
        case 75...100:
            return Color.red      // Peak Energy
        case 50..<75:
            return Color.orange   // High Energy
        case 25..<50:
            return Color.yellow   // Moderate Energy
        default:
            return Color.blue     // Low Energy
        }
    }
    
    // Insight calculation functions
    private func getPeakEnergyTime() -> String {
        let data = chartData
        let maxEnergy = data.max { $0.energyScore < $1.energyScore }
        guard let peak = maxEnergy else { return "N/A" }
        
        let hour = peak.hour
        let timeText = hour == 0 ? "12:00 AM" : 
                      hour < 12 ? "\(hour):00 AM" : 
                      hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
        return timeText
    }
    
    private func getEnergyDipTime() -> String {
        let data = chartData
        let minEnergy = data.min { $0.energyScore < $1.energyScore }
        guard let dip = minEnergy else { return "N/A" }
        
        let hour = dip.hour
        let timeText = hour == 0 ? "12:00 AM" : 
                      hour < 12 ? "\(hour):00 AM" : 
                      hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
        return timeText
    }
    
    private func getPerformanceGap() -> String {
        let data = chartData
        let avgEnergy = data.map { $0.energyScore * 20 }.reduce(0, +) / Double(data.count)
        let avgPerformance = data.map { $0.performanceScore }.reduce(0, +) / Double(data.count)
        let gap = avgEnergy - avgPerformance
        
        if gap > 0 {
            return "\(Int(gap))% below optimal"
        } else {
            return "\(Int(-gap))% above optimal"
        }
    }
    
    private func getOptimalWindow() -> String {
        let data = chartData
        let highEnergyHours = data.filter { $0.energyScore >= 4.0 }
        
        if highEnergyHours.count >= 2 {
            let startHour = highEnergyHours.first!.hour
            let endHour = highEnergyHours.last!.hour
            
            let startText = startHour == 0 ? "12 AM" : 
                           startHour < 12 ? "\(startHour) AM" : 
                           startHour == 12 ? "12 PM" : "\(startHour - 12) PM"
            let endText = endHour == 0 ? "12 AM" : 
                         endHour < 12 ? "\(endHour) AM" : 
                         endHour == 12 ? "12 PM" : "\(endHour - 12) PM"
            
            return "\(startText) - \(endText)"
        }
        
        return "Variable"
    }
    
    // New helper functions for enhanced chart
    private func getCurrentEnergyPercentage() -> Double {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        if let currentData = data.first(where: { $0.hour == currentHour }) {
            return currentData.energyScore * 20 // Convert to percentage
        }
        return 50.0 // Default
    }
    
    private func getEnergyTrend() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        
        if currentHour > 0 && currentHour < 23 {
            let currentEnergy = data.first(where: { $0.hour == currentHour })?.energyScore ?? 0
            let nextEnergy = data.first(where: { $0.hour == currentHour + 1 })?.energyScore ?? 0
            
            if nextEnergy > currentEnergy + 0.5 {
                return "↗️ Rising"
            } else if nextEnergy < currentEnergy - 0.5 {
                return "↘️ Falling"
            } else {
                return "→ Stable"
            }
        }
        return "→ Stable"
    }
    
    private func getTrendColor() -> Color {
        let trend = getEnergyTrend()
        if trend.contains("↗️") {
            return .green
        } else if trend.contains("↘️") {
            return .red
        } else {
            return .blue
        }
    }
    
    private func getEnergyColorForScore(_ score: Double) -> Color {
        switch score {
        case 0..<1.5: return Color(hex: "#3b82f6")      // Low
        case 1.5..<2.5: return Color(hex: "#10b981")    // Medium-Low
        case 2.5..<3.5: return Color(hex: "#f59e0b")    // Medium
        case 3.5..<4.5: return Color(hex: "#f97316")    // Medium-High
        case 4.5...5.0: return Color(hex: "#ef4444")    // High
        default: return Color(hex: "#6b7280")           // Default
        }
    }
    
    private func getTCMEnergyColorForScore(_ score: Double) -> Color {
        switch score {
        case 0..<1.0: return Color.blue.opacity(0.7)    // Very Low - Cold
        case 1.0..<1.5: return Color.blue               // Low - Cool
        case 1.5..<2.5: return Color.cyan               // Medium-Low - Cool-neutral
        case 2.5..<3.5: return Color.yellow             // Medium - Warm-neutral
        case 3.5..<4.5: return Color.orange             // Medium-High - Warm
        case 4.5...5.0: return Color.red                // High - Hot
        default: return Color.gray                       // Default
        }
    }
    
    private func getPerformanceTrend() -> String? {
        let data = chartData
        let currentHour = Calendar.current.component(.hour, from: Date())
        
        if currentHour > 0 && currentHour < 23 {
            let currentPerformance = data.first(where: { $0.hour == currentHour })?.performanceScore ?? 0
            let nextPerformance = data.first(where: { $0.hour == currentHour + 1 })?.performanceScore ?? 0
            
            if nextPerformance > currentPerformance + 10 {
                return "↗️ +\(Int(nextPerformance - currentPerformance))%"
            } else if nextPerformance < currentPerformance - 10 {
                return "↘️ -\(Int(currentPerformance - nextPerformance))%"
            }
        }
        return nil
    }
    
    private func getCurrentEnergyColor() -> Color {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        if let currentData = data.first(where: { $0.hour == currentHour }) {
            return getTCMEnergyColorForScore(currentData.energyScore)
        }
        return Color.gray // Default gray
    }
    
    private func getEnergyLevelName(_ score: Double) -> String {
        switch score {
        case 0..<1.5: return "Low"
        case 1.5..<2.5: return "Medium-Low"
        case 2.5..<3.5: return "Medium"
        case 3.5..<4.5: return "Medium-High"
        case 4.5...5.0: return "High"
        default: return "Unknown"
        }
    }
    
    private func getPerformanceDescription(_ score: Double) -> String {
        switch score {
        case 0..<20: return "Poor"
        case 20..<40: return "Low"
        case 40..<60: return "Fair"
        case 60..<80: return "Good"
        case 80...100: return "Excellent"
        default: return "Unknown"
        }
    }
    
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        switch hour {
        case 23, 0: return "Gallbladder (胆) - Decision making"
        case 1..<3: return "Liver (肝) - Deep sleep"
        case 3..<5: return "Lung (肺) - Breathing"
        case 5..<7: return "Large Intestine (大肠) - Elimination"
        case 7..<9: return "Stomach (胃) - Digestion"
        case 9..<11: return "Spleen (脾) - Mental clarity"
        case 11..<13: return "Heart (心) - Social energy"
        case 13..<15: return "Small Intestine (小肠) - Processing"
        case 15..<17: return "Bladder (膀胱) - Focus"
        case 17..<19: return "Kidney (肾) - Willpower"
        case 19..<21: return "Pericardium (心包) - Emotional"
        case 21..<23: return "Triple Burner (三焦) - Preparation"
        default: return "Transition Phase"
        }
    }
}

// Color extension for hex colors
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// View extension for corner radius
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// Professional Insight Card component
struct ProfessionalInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon with background
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: "#F3F4F6"))
                    .frame(width: 40, height: 40)
                
                Text(icon)
                    .font(.system(size: 20))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: "#1F2937"))
                
                Text(value)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(color)
                
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color(hex: "#6B7280"))
            }
            
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 1)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(hex: "#E5E7EB"), lineWidth: 1)
                )
        )
    }
}

// Improved Insight Card component with better layout
struct ImprovedInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with icon and title
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(color.opacity(0.1))
                        .frame(width: 44, height: 44)
                    
                    Text(icon)
                        .font(.system(size: 22))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color(hex: "#1F2937"))
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(Color(hex: "#6B7280"))
                }
                
                Spacer()
            }
            
            // Value with emphasis
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color(hex: "#F3F4F6"), lineWidth: 1)
                )
        )
    }
}

// Rise-inspired Insight Card - Clean and minimal with wider layout
struct RiseInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: "#64748B"))
            
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#94A3B8"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "#F8FAFC"))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color(hex: "#E2E8F0"), lineWidth: 1)
                )
        )
    }
}

// Enhanced Insight Card with modern design
struct EnhancedInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    let icon: String
    let trend: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(color)
                
                Spacer()
                
                if let trend = trend {
                    Text(trend)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(trend.contains("↗️") ? .green : .red)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill((trend.contains("↗️") ? Color.green : Color.red).opacity(0.1))
                        )
                }
            }
            
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: "#64748B"))
            
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#94A3B8"))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(color.opacity(0.2), lineWidth: 1)
        )
    }
}

// Quick Stat View for header
struct QuickStatView: View {
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
            
            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule()
                .fill(color.opacity(0.2))
        )
    }
}

// Legacy Insight Card component (keeping for compatibility)
struct InsightCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(icon)
                    .font(.title2)
                Spacer()
            }
            
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .default))
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .default))
                .foregroundColor(color)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
    }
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
    let focusBlockManager: FocusBlockManager
    @State private var notificationsEnabled = true
    @State private var locationEnabled = true
    @State private var healthKitEnabled = true
    @State private var calendarEnabled = UserDefaults.standard.bool(forKey: "calendarSyncEnabled")
    @State private var darkModeEnabled = false
    @State private var showingEditProfile = false
    @State private var showingPrivacySettings = false
    @State private var showingEnergyDebug = false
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
                                        
                                        // If disabling calendar sync, remove all existing calendar events
                                        if !newValue {
                                            removeAllFocusBlocksFromCalendar()
                                        }
                                        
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

                        // Energy System Info (no toggle - unified system)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                Image(systemName: "brain.head.profile")
                                    .font(.title3)
                                    .foregroundColor(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Color.primaryRed.opacity(0.2))
                                    .cornerRadius(8)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Energy System")
                                        .font(.headline)
                                    Text("TCM + Neuroscience")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }

                            // Additional info
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.emeraldGreen)
                                    Text("Personalized to your unique rhythm")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.emeraldGreen)
                                    Text("Adapts to your wake/sleep schedule")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.emeraldGreen)
                                    Text("Learns from your activity feedback")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.leading, 44)
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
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
                            title: "Privacy Settings",
                            subtitle: "Manage your privacy preferences"
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                showingPrivacySettings = true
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

                // Developer Tools
                VStack(alignment: .leading, spacing: 16) {
                    Text("Developer")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    VStack(spacing: 8) {
                        SettingsRow(
                            icon: "hammer.fill",
                            title: "Energy Debug",
                            subtitle: "View energy scores and initialization",
                            titleColor: .purple
                        ) {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                showingEnergyDebug = true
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
        .sheet(isPresented: $showingPrivacySettings) {
            PrivacySettingsView()
        }
        .sheet(isPresented: $showingEnergyDebug) {
            NavigationView {
                EnergyDebugView(focusBlockManager: focusBlockManager)
                    .navigationBarItems(trailing: Button("Done") {
                        showingEnergyDebug = false
                    })
            }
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
            let hasPermission = EKEventStore.authorizationStatus(for: .event) == .fullAccess ||
                               EKEventStore.authorizationStatus(for: .event) == .writeOnly
            calendarEnabled = hasPermission
            // Set the user preference to match the initial permission state
            UserDefaults.standard.set(hasPermission, forKey: "calendarSyncEnabled")
            UserDefaults.standard.set(true, forKey: "calendarSyncUserSet")
        } else {
            // User has already set their preference, respect it
            calendarEnabled = UserDefaults.standard.bool(forKey: "calendarSyncEnabled")
        }

        // Sync dark mode state
        darkModeEnabled = isDarkMode || colorScheme == .dark
    }

    private func removeAllFocusBlocksFromCalendar() {
        let eventStore = EKEventStore()
        
        // Check if we have calendar access
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess || 
              EKEventStore.authorizationStatus(for: .event) == .writeOnly else {
            print("📅 No calendar access to remove events")
            return
        }
        
        // Get all events from the last 30 days to the next 30 days
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let endDate = calendar.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        
        let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
        let events = eventStore.events(matching: predicate)
        
        // Find and remove all Circadian Optimizer events
        let focusBlockEvents = events.filter { event in
            event.title?.contains("🎯") == true && 
            event.notes?.contains("Created by Circadian Optimizer") == true
        }
        
        for event in focusBlockEvents {
            do {
                try eventStore.remove(event, span: .thisEvent)
                print("📅 Removed focus block event: \(event.title ?? "Unknown")")
            } catch {
                print("📅 Error removing focus block event: \(error)")
            }
        }
        
        print("📅 Removed \(focusBlockEvents.count) focus block events from calendar")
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
}

// MARK: - Edit Profile View
struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var prefs = UserPreferencesManager.shared
    @State private var name: String
    @State private var wakeTime: Date
    @State private var sleepTime: Date
    @State private var selectedGoals: Set<ProductivityGoal>

    init() {
        let preferences = UserPreferencesManager.shared
        _name = State(initialValue: preferences.userName)
        _wakeTime = State(initialValue: preferences.wakeTime)
        _sleepTime = State(initialValue: preferences.sleepTime)
        _selectedGoals = State(initialValue: preferences.selectedGoals)
    }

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

                        VStack(spacing: 12) {
                            ForEach(ProductivityGoal.allCases, id: \.self) { goal in
                                Button(action: {
                                    if selectedGoals.contains(goal) {
                                        selectedGoals.remove(goal)
                                    } else {
                                        selectedGoals.insert(goal)
                                    }
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: goal.icon)
                                            .font(.title3)
                                            .foregroundColor(selectedGoals.contains(goal) ? .white : .primaryRed)
                                            .frame(width: 32)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(goal.rawValue)
                                                .font(.headline)
                                                .foregroundColor(selectedGoals.contains(goal) ? .white : .primary)

                                            Text(goal.description)
                                                .font(.caption)
                                                .foregroundColor(selectedGoals.contains(goal) ? .white.opacity(0.9) : .secondary)
                                        }

                                        Spacer()

                                        if selectedGoals.contains(goal) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.title3)
                                                .foregroundColor(.white)
                                        }
                                    }
                                    .padding()
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(selectedGoals.contains(goal) ? Color.primaryRed : Color(.systemGray6))
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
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
        prefs.userName = name
        prefs.wakeTime = wakeTime
        prefs.sleepTime = sleepTime
        prefs.selectedGoals = selectedGoals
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
        // Don't automatically request permission on init - let user control when to request
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestLocationPermission() {
        print("📍 Requesting location permission...")
        print("📍 Current authorization status: \(authorizationStatus.rawValue)")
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

        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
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
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            print("📅 Calendar update failed - No event identifier or insufficient permissions")
            print("📅 - Event identifier: \(focusBlock.eventIdentifier ?? "nil")")
            print("📅 - Authorization status: \(authorizationStatus.rawValue)")
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            print("📅 Could not find calendar event with identifier: \(eventIdentifier)")
            return false
        }

        let originalEndDate = event.endDate
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.actualEndTime
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"

        print("📅 Updating calendar event:")
        print("📅 - Event identifier: \(eventIdentifier)")
        print("📅 - Original end time: \(focusBlock.endTime)")
        print("📅 - Actual end time: \(focusBlock.actualEndTime)")
        print("📅 - Was stopped early: \(focusBlock.wasStoppedEarly)")
        print("📅 - Actual duration: \(focusBlock.actualDuration ?? 0)")
        print("📅 - Calendar event original end: \(originalEndDate)")
        print("📅 - Calendar event new end: \(event.endDate)")

        do {
            try eventStore.save(event, span: .thisEvent)
            print("📅 Successfully updated focus block '\(focusBlock.title)' in calendar")
            print("📅 - Event saved with new end time: \(event.endDate)")
            return true
        } catch {
            print("📅 Error updating focus block in calendar: \(error)")
            print("📅 - Error details: \(error.localizedDescription)")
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
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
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
            
            // Skip all-day events from conflict detection
            if event.isAllDay {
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
            
            // Skip all-day events from conflict detection
            if event.isAllDay {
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
        initializeSmartModeBaseline()
    }

    func setCalendarManager(_ calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    // MARK: - Smart Mode Baseline Initialization
    func initializeSmartModeBaseline() {
        // Only initialize once after onboarding
        guard !UserDefaults.standard.bool(forKey: "smartModeInitialized") else { return }

        let prefs = UserPreferencesManager.shared

        // Only initialize if user has completed onboarding with energy data
        guard !prefs.personalEnergyPeaks.isEmpty || !prefs.personalEnergySlugs.isEmpty else { return }

        // Map onboarding activity IDs to FocusBlockType
        let activityMapping: [String: FocusBlockType] = [
            "deepWork": .deepWork,
            "creative": .creative,
            "learning": .learning,
            "meeting": .meeting,
            "admin": .admin,
            "exercise": .exercise
        ]

        // Get user's high-energy activities
        let highEnergyFocusTypes = prefs.highEnergyActivities.compactMap { activityMapping[$0] }

        // Initialize activity-specific energy profiles
        for focusType in highEnergyFocusTypes {
            // Initialize profile dictionary if needed
            if activityEnergyProfiles[focusType] == nil {
                activityEnergyProfiles[focusType] = [:]
            }

            // Set high energy scores for peak hours
            for hour in prefs.personalEnergyPeaks {
                if activityEnergyProfiles[focusType]![hour] == nil {
                    activityEnergyProfiles[focusType]![hour] = EnergyProfile(hour: hour)
                }
                // Initialize with high score (5/6) for peak energy
                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 5)
            }

            // Set low energy scores for sluggish hours
            for hour in prefs.personalEnergySlugs {
                if activityEnergyProfiles[focusType]![hour] == nil {
                    activityEnergyProfiles[focusType]![hour] = EnergyProfile(hour: hour)
                }
                // Initialize with low score (2/6) for sluggish energy
                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 2)
            }
        }

        // Also initialize general energy profiles (not activity-specific)
        for hour in prefs.personalEnergyPeaks {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 5)
        }

        for hour in prefs.personalEnergySlugs {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 2)
        }

        // Save initialized profiles
        saveEnergyProfiles()
        saveActivityEnergyProfiles()

        // Mark as initialized
        UserDefaults.standard.set(true, forKey: "smartModeInitialized")

        print("✅ Smart Mode baseline initialized with user's energy patterns")
        print("   - Peak hours: \(prefs.personalEnergyPeaks)")
        print("   - Sluggish hours: \(prefs.personalEnergySlugs)")
        print("   - High-energy activities: \(prefs.highEnergyActivities)")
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
        
        // Actual duration tracking
        var actualDuration: TimeInterval? // Actual duration when stopped early
        var stoppedAt: Date? // When the block was stopped early

        // Computed properties
        var endTime: Date {
            return startTime.addingTimeInterval(duration)
        }
        
        var actualEndTime: Date {
            if let actualDuration = actualDuration {
                return startTime.addingTimeInterval(actualDuration)
            }
            return endTime
        }
        
        var wasStoppedEarly: Bool {
            return actualDuration != nil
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
        
        // Initializer for updating existing blocks with actual duration
        init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil, actualDuration: TimeInterval? = nil, stoppedAt: Date? = nil) {
            self.id = id
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = createdAt
            self.reportedEnergyLevel = reportedEnergyLevel
            self.contextTags = contextTags
            self.feedbackSubmittedAt = feedbackSubmittedAt
            self.actualDuration = actualDuration
            self.stoppedAt = stoppedAt
        }
        
        // Full initializer for updates (preserving all properties)
        init(id: UUID, title: String, startTime: Date, duration: TimeInterval, tcmPhase: String, type: FocusBlockType, eventIdentifier: String? = nil, reminderOffsetMinutes: Int? = nil, createdAt: Date, reportedEnergyLevel: Int? = nil, contextTags: [ContextTag] = [], feedbackSubmittedAt: Date? = nil) {
            self.id = id
            self.title = title
            self.startTime = startTime
            self.duration = duration
            self.tcmPhase = tcmPhase
            self.type = type
            self.eventIdentifier = eventIdentifier
            self.reminderOffsetMinutes = reminderOffsetMinutes
            self.createdAt = createdAt
            self.reportedEnergyLevel = reportedEnergyLevel
            self.contextTags = contextTags
            self.feedbackSubmittedAt = feedbackSubmittedAt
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
        case recovery = "Recovery"
        case meal = "Meal"

        var icon: String {
            switch self {
            case .deepWork: return "brain.head.profile"
            case .creative: return "paintbrush.fill"
            case .admin: return "doc.text.fill"
            case .learning: return "book.fill"
            case .meeting: return "person.2.fill"
            case .exercise: return "figure.run"
            case .recovery: return "leaf.fill"
            case .meal: return "fork.knife"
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
            case .recovery: return .mint
            case .meal: return .brown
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

    func extendFocusBlock(_ blockId: UUID, byMinutes: Int) {
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]
            let extensionTime = TimeInterval(byMinutes * 60) // Convert minutes to seconds
            
            // Create updated block with extended duration
            let updatedBlock = FocusBlock(
                id: block.id,
                title: block.title,
                startTime: block.startTime,
                duration: block.duration + extensionTime,
                tcmPhase: block.tcmPhase,
                type: block.type,
                eventIdentifier: block.eventIdentifier,
                reminderOffsetMinutes: block.reminderOffsetMinutes,
                createdAt: block.createdAt,
                reportedEnergyLevel: block.reportedEnergyLevel,
                contextTags: block.contextTags,
                feedbackSubmittedAt: block.feedbackSubmittedAt,
                actualDuration: block.actualDuration,
                stoppedAt: block.stoppedAt
            )
            
            // Update the block in the array
            focusBlocks[index] = updatedBlock
            
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            }
            
            // Save the changes
            saveFocusBlocks()
            
            // Force UI update
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }
            
            print("📋 Extended focus block '\(updatedBlock.title)' by \(byMinutes) minutes")
            print("📋 New duration: \(Int(updatedBlock.duration/60)) minutes")
        } else {
            print("📋 Focus block with ID \(blockId) not found for extension")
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
    
    func stopFocusBlock(withId id: UUID) {
        guard let index = focusBlocks.firstIndex(where: { $0.id == id }) else {
            print("📋 Focus block with ID \(id) not found")
            return
        }
        
        let block = focusBlocks[index]
        let now = Date()
        let actualDuration = now.timeIntervalSince(block.startTime)
        
        print("📋 Stopping focus block '\(block.title)' - Duration: \(Int(actualDuration/60)) minutes")
        
        // Create updated block with actual duration
        let updatedBlock = FocusBlock(
            id: block.id,
            title: block.title,
            startTime: block.startTime,
            duration: block.duration,
            tcmPhase: block.tcmPhase,
            type: block.type,
            eventIdentifier: block.eventIdentifier,
            reminderOffsetMinutes: block.reminderOffsetMinutes,
            createdAt: block.createdAt,
            reportedEnergyLevel: block.reportedEnergyLevel,
            contextTags: block.contextTags,
            feedbackSubmittedAt: block.feedbackSubmittedAt,
            actualDuration: actualDuration,
            stoppedAt: now
        )
        
        // Update the block in the array
        focusBlocks[index] = updatedBlock
        
        // Immediately save the changes (don't use debounced save for stop operations)
        performSave()
        
        // Update calendar event if needed
        if let calendarManager = calendarManager {
            let success = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            print("📅 Calendar update result: \(success)")
        }
        
        // Force UI update by triggering objectWillChange after all updates are complete
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }
        
        print("📋 Stopped focus block: \(block.title) - Actual duration: \(Int(actualDuration/60)) minutes")
        print("📋 Original duration: \(Int(block.duration/60)) minutes")
        print("📋 Actual end time: \(updatedBlock.actualEndTime)")
        print("📋 Original end time: \(block.endTime)")
        
        // Debug: Check if the updated block is actually in the array
        if let updatedBlockInArray = focusBlocks.first(where: { $0.id == updatedBlock.id }) {
            print("📋 Updated block in array - Was stopped early: \(updatedBlockInArray.wasStoppedEarly)")
            print("📋 Updated block in array - Actual duration: \(updatedBlockInArray.actualDuration ?? 0)")
        } else {
            print("📋 ERROR: Updated block not found in array!")
        }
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
            let overlapEnd = min(endTime, block.actualEndTime)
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
            // If block was stopped early, it's no longer active
            if block.wasStoppedEarly {
                return false
            }
            // Otherwise, check if current time is within the planned duration
            return now >= block.startTime && now <= block.endTime
        }
    }
    
    func markFocusBlockCompleted(_ block: FocusBlock) {
        // Remove the completed block
        deleteFocusBlock(block)
        
        // Could add analytics or completion tracking here
        print("📋 Focus block '\(block.title)' marked as completed")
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


    private func updateEnergyProfile(for hour: Int, with energyLevel: Int) {
        if energyProfiles[hour] == nil {
            energyProfiles[hour] = EnergyProfile(hour: hour)
        }
        energyProfiles[hour]?.addFeedback(score: energyLevel)
        saveEnergyProfiles()
    }

    func getUserEnergyScore(for hour: Int) -> Double {
        let systemScore = getTCMEnergyScore(for: hour)

        guard let userProfile = energyProfiles[hour], userProfile.samples > 0 else {
            return systemScore
        }

        // Dynamic blending ratio: start with 10% user data, grow to 40% with more samples
        let maxUserWeight = 0.4
        let blendRatio = min(maxUserWeight, Double(userProfile.samples) / 20.0 * maxUserWeight)

        let blendedScore = (1.0 - blendRatio) * systemScore + blendRatio * userProfile.avgReportedScore
        return blendedScore
    }

    func getTCMEnergyScore(for hour: Int) -> Double {
        // TCM + Neuroscience: Energy pattern relative to wake time
        // Based on Huberman Lab research + TCM circadian principles
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }

    func getCompletedBlocksAwaitingFeedback() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { block in
            let blockEndTime = block.actualEndTime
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

    func submitEnergyFeedback(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag]) {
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

    func getUserActivityEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double {
        // Try activity-specific profile first
        if let activityProfile = activityEnergyProfiles[activityType]?[hour], activityProfile.samples > 0 {
            let systemScore = getTCMEnergyScore(for: hour)
            let blendRatio = min(0.6, Double(activityProfile.samples) / 15.0 * 0.6) // Up to 60% for activity-specific
            return (1.0 - blendRatio) * systemScore + blendRatio * activityProfile.avgReportedScore
        }

        // Fall back to general personalized score
        return getUserEnergyScore(for: hour)
    }

    private func analyzeContextPatterns(energyLevel: Int, tags: [ContextTag], activityType: FocusBlockType, hour: Int) {
        // Store context correlation data for future pattern analysis
        let _ = "\(activityType.rawValue)_\(hour)"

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
                let systemScore = getTCMEnergyScore(for: hour)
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

        // Suggest optimal times based on personal energy patterns
        for activityType in FocusBlockType.allCases {
            if let optimalHour = findOptimalTimeForActivity(activityType, around: date) {
                let energyScore = getUserActivityEnergyScore(for: activityType, hour: optimalHour)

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

// MARK: - Enhanced Energy-Schedule Interface
struct EnhancedEnergyScheduleView: View {
    let timeSlots: [EnergyTimeSlot]
    let focusBlocks: [FocusBlockManager.FocusBlock]
    let currentTime: Date
    @State private var selectedHour: Int? = nil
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
                            schedulingMode: false,
                            potentialActivity: .deepWork
                        )
                        .onTapGesture {
                                selectedHour = selectedHour == hour ? nil : hour
                            showPerformanceImpactForHour(hour)
                        }
                    }

                    // Current time indicator with enhanced styling
                    RealTimeClockPointer(currentTime: currentTime, clockRadius: 160)

                }
                .frame(width: 320, height: 320)


                // Performance legend with optimization indicators
                EnhancedPerformanceLegend()

                // Selected hour details with performance impact
                if let selectedHour = selectedHour,
                   let slot = timeSlots.first(where: { $0.hour == selectedHour }) {
                    EnhancedHourDetailView(
                        slot: slot,
                        focusBlocks: focusBlocks,
                        potentialActivity: .deepWork,
                        schedulingMode: false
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
        if score >= 80 { return .red }      // Peak Energy (75-100%)
        if score >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                        // Low Energy (0-25%)
    }

    private func getEnergyColor(for hour: Int) -> Color {
        guard let slot = timeSlots.first(where: { $0.hour == hour }) else { return .gray }
        switch slot.level {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low", "Low", "Very Low": return .blue  // Low Energy (0-25%)
        default: return .gray
        }
    }

    private func getPerformanceScore(for hour: Int, activity: ActivityType) -> Double {
        guard let slot = timeSlots.first(where: { $0.hour == hour }) else { return 0 }

        let energyCompatibility = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: SmartRecommendationEngine.convertEnergyLevelToScore(slot.level),
            activityType: activity
        ) / 100

        return energyCompatibility * 100
    }

    private func calculateEnergyCompatibility(energyLevel: String, activityType: ActivityType) -> Double {
        let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
        let activityRequirement = getActivityEnergyRequirement(activityType)

        // Calculate compatibility (closer match = higher score)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0 // Maximum possible difference
        let compatibility = 1.0 - (difference / maxDifference)

        return max(0.0, compatibility)
    }


    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0  // Requires high energy
        case .physical: return 6.0  // Requires high energy
        case .learning: return 5.0  // Requires medium-high energy
        case .administrative: return 3.5  // Requires medium energy
        case .social: return 4.0  // Requires medium energy
        case .recovery: return 2.0  // Requires low energy
        case .meal: return 3.0  // Requires medium-low energy
        case .creative: return 6.0  // Requires very low energy
        }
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
                PerformanceLegendItem(color: .emeraldGreen, label: "Optimal", score: "80%+")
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
        let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(slot.level)
        let activityRequirement = getActivityEnergyRequirement(potentialActivity)
        let difference = abs(energyScore - activityRequirement)
        let maxDifference = 5.0
        let compatibility = 1.0 - (difference / maxDifference)
        return max(0.0, compatibility) * 100
    }


    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 3.5
        case .social: return 4.0
        case .recovery: return 2.0
        case .meal: return 3.0
        case .creative: return 6.0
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
        if score >= 80 { return .red }      // Peak Energy (75-100%)
        if score >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                        // Low Energy (0-25%)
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
        if performanceScore >= 80 { return .red }      // Peak Energy (75-100%)
        if performanceScore >= 60 { return .orange }   // High Energy (50-75%)
        return .blue                                    // Low Energy (0-25%)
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
        case .creative:
            if energyLevel.contains("High") {
                return "Excellent timing for creative work - your imagination and innovation are at their peak."
            } else {
                return "Creative work during \(energyLevel.lowercased()) energy may limit inspiration and flow."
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
        case .creative:
            return "Try 9:00-11:00 AM when creativity and inspiration peak."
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
        }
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
        case .creative: return "Creative"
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
        focusBlockManager.submitEnergyFeedback(
            for: focusBlock.id,
            energyLevel: energyRating,
            contextTags: Array(selectedTags)
        )
        dismiss()
    }
}


// MARK: - Location and Sun Information Section
struct LocationSunInfoSection: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Location
                HStack {
                    Image(systemName: "location.fill")
                        .foregroundColor(.secondary)
                    Text(locationManager.locationString)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                
                // Sunrise and Sunset
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Sunrise", systemImage: "sunrise.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                            Text(sunrise, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4) {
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
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}


// MARK: - Energy Debug View
struct EnergyDebugView: View {
    let focusBlockManager: FocusBlockManager
    @State private var selectedMode: EnergyMode = .tcm

    enum EnergyMode: String, CaseIterable {
        case tcm = "TCM Mode"
        case smart = "Smart Mode"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Mode Picker
                Picker("Energy Mode", selection: $selectedMode) {
                    ForEach(EnergyMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal)

                // User's Energy Preferences
                VStack(alignment: .leading, spacing: 12) {
                    Text("Your Energy Preferences")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    CardView {
                        VStack(alignment: .leading, spacing: 12) {
                            let prefs = UserPreferencesManager.shared

                            Text("Peak Energy Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergyPeaks.isEmpty ? "Not set" : prefs.personalEnergyPeaks.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.emeraldGreen)

                            Divider()

                            Text("Sluggish Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergySlugs.isEmpty ? "Not set" : prefs.personalEnergySlugs.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.orange)

                            Divider()

                            Text("High Energy Activities:")
                                .font(.headline)
                            Text(prefs.highEnergyActivities.isEmpty ? "Not set" : prefs.highEnergyActivities.joined(separator: ", "))
                                .foregroundColor(.primaryRed)
                        }
                    }
                    .padding(.horizontal)
                }

                // Energy Scores by Hour
                VStack(alignment: .leading, spacing: 12) {
                    Text("Energy Scores (24 Hours)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    ForEach(0..<24, id: \.self) { hour in
                        HourEnergyDebugCard(
                            hour: hour,
                            focusBlockManager: focusBlockManager,
                            showSmartMode: selectedMode == .smart
                        )
                    }
                }

                // Activity-Specific Energy (Smart Mode Only)
                if selectedMode == .smart {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Activity-Specific Energy")
                            .font(.title2)
                            .fontWeight(.bold)
                            .padding(.horizontal)

                        let activityTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .creative, .learning, .meeting, .admin, .exercise]

                        ForEach(activityTypes, id: \.self) { activityType in
                            ActivityEnergyDebugCard(
                                activityType: activityType,
                                focusBlockManager: focusBlockManager
                            )
                        }
                    }
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Energy Debug")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Hour Energy Debug Card
struct HourEnergyDebugCard: View {
    let hour: Int
    let focusBlockManager: FocusBlockManager
    let showSmartMode: Bool

    var body: some View {
        CardView {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(hour):00")
                        .font(.headline)
                        .fontWeight(.bold)

                    if showSmartMode {
                        let smartScore = focusBlockManager.getUserEnergyScore(for: hour)
                        Text("Smart: \(String(format: "%.1f", smartScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(smartScore))
                    } else {
                        let tcmScore = focusBlockManager.getTCMEnergyScore(for: hour)
                        Text("TCM: \(String(format: "%.1f", tcmScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(tcmScore))
                    }
                }

                Spacer()

                // Energy bar
                let score = showSmartMode ?
                    focusBlockManager.getUserEnergyScore(for: hour) :
                    focusBlockManager.getTCMEnergyScore(for: hour)

                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(energyColor(score))
                        .frame(width: geometry.size.width * CGFloat(score / 6.0))
                }
                .frame(height: 20)
            }
        }
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
    }
}

// MARK: - Activity Energy Debug Card
struct ActivityEnergyDebugCard: View {
    let activityType: FocusBlockManager.FocusBlockType
    let focusBlockManager: FocusBlockManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: activityType.icon)
                    .foregroundColor(.primaryRed)
                Text(activityType.rawValue)
                    .font(.headline)
                    .fontWeight(.bold)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<24, id: \.self) { hour in
                        let score = focusBlockManager.getUserActivityEnergyScore(for: activityType, hour: hour)
                        VStack(spacing: 4) {
                            Text("\(hour)")
                                .font(.caption2)
                            Rectangle()
                                .fill(energyColor(score))
                                .frame(width: 30, height: CGFloat(score * 10))
                            Text(String(format: "%.1f", score))
                                .font(.caption2)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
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
// }