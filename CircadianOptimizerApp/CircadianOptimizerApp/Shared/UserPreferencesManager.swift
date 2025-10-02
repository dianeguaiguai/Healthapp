import Foundation
import SwiftUI

// MARK: - Unified User Preferences Manager
class UserPreferencesManager: ObservableObject {
    static let shared = UserPreferencesManager()

    // MARK: - Published Properties
    @Published var userName: String {
        didSet { UserDefaults.standard.set(userName, forKey: Keys.userName) }
    }

    @Published var wakeTime: Date {
        didSet { UserDefaults.standard.set(wakeTime, forKey: Keys.wakeTime) }
    }

    @Published var sleepTime: Date {
        didSet { UserDefaults.standard.set(sleepTime, forKey: Keys.sleepTime) }
    }

    @Published var selectedGoals: Set<ProductivityGoal> {
        didSet { saveGoals() }
    }

    @Published var workStartTime: Date {
        didSet { UserDefaults.standard.set(workStartTime, forKey: Keys.workStartTime) }
    }

    @Published var workEndTime: Date {
        didSet { UserDefaults.standard.set(workEndTime, forKey: Keys.workEndTime) }
    }

    @Published var hasFlexibleWorkHours: Bool {
        didSet { UserDefaults.standard.set(hasFlexibleWorkHours, forKey: Keys.hasFlexibleWorkHours) }
    }

    @Published var personalEnergyPeaks: [Int] {
        didSet { saveIntArray(personalEnergyPeaks, forKey: Keys.personalEnergyPeaks) }
    }

    @Published var personalEnergySlugs: [Int] {
        didSet { saveIntArray(personalEnergySlugs, forKey: Keys.personalEnergySlugs) }
    }

    @Published var highEnergyActivities: [String] {
        didSet { UserDefaults.standard.set(highEnergyActivities, forKey: Keys.highEnergyActivities) }
    }

    // MARK: - UserDefaults Keys
    private enum Keys {
        static let userName = "userName"
        static let wakeTime = "wakeTime"
        static let sleepTime = "sleepTime"
        static let selectedGoals = "selectedGoals"
        static let workStartTime = "workStartTime"
        static let workEndTime = "workEndTime"
        static let hasFlexibleWorkHours = "hasFlexibleWorkHours"
        static let personalEnergyPeaks = "personalEnergyPeaks"
        static let personalEnergySlugs = "personalEnergySlugs"
        static let highEnergyActivities = "highEnergyActivities"
        static let legacyUserGoals = "userGoals" // For migration
        static let hasMigratedGoals = "hasMigratedGoals"
    }

    // MARK: - Computed Properties
    var primaryGoal: ProductivityGoal {
        return selectedGoals.first ?? .focus
    }

    var hoursOfSleep: Double {
        let calendar = Calendar.current
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let sleepMinute = calendar.component(.minute, from: sleepTime)
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 } // Handle crossing midnight

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        return hours + minutes
    }

    var workHours: Double {
        let calendar = Calendar.current
        let startHour = calendar.component(.hour, from: workStartTime)
        let startMinute = calendar.component(.minute, from: workStartTime)
        let endHour = calendar.component(.hour, from: workEndTime)
        let endMinute = calendar.component(.minute, from: workEndTime)

        let hours = Double(endHour - startHour)
        let minutes = Double(endMinute - startMinute) / 60.0
        return hours + minutes
    }

    // Calculate dynamic peak energy hours based on wake time
    var peakEnergyHours: [Int] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: wakeTime)

        // Peak energy typically occurs 2-4 hours and 6-8 hours after waking
        let earlyPeak = (wakeHour + 2) % 24
        let midPeak = (wakeHour + 3) % 24
        let latePeak = (wakeHour + 7) % 24

        return [earlyPeak, midPeak, latePeak]
    }

    var peakEnergyWindow: String {
        let hours = peakEnergyHours
        if hours.count >= 2 {
            return "\(hours[0])-\(hours[1] + 1)"
        }
        return "9-11" // Fallback
    }

    // MARK: - Initialization
    private init() {
        // Load existing data or set defaults
        self.userName = UserDefaults.standard.string(forKey: Keys.userName) ?? ""

        self.wakeTime = UserDefaults.standard.object(forKey: Keys.wakeTime) as? Date
            ?? Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()

        self.sleepTime = UserDefaults.standard.object(forKey: Keys.sleepTime) as? Date
            ?? Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()

        self.workStartTime = UserDefaults.standard.object(forKey: Keys.workStartTime) as? Date
            ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()

        self.workEndTime = UserDefaults.standard.object(forKey: Keys.workEndTime) as? Date
            ?? Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()

        self.hasFlexibleWorkHours = UserDefaults.standard.bool(forKey: Keys.hasFlexibleWorkHours)

        // Load onboarding preferences
        self.personalEnergyPeaks = UserDefaults.standard.array(forKey: Keys.personalEnergyPeaks) as? [Int] ?? []
        self.personalEnergySlugs = UserDefaults.standard.array(forKey: Keys.personalEnergySlugs) as? [Int] ?? []
        self.highEnergyActivities = UserDefaults.standard.stringArray(forKey: Keys.highEnergyActivities) ?? []

        // Load goals
        self.selectedGoals = Self.loadGoals()

        // Migrate legacy goals if needed
        migrateGoalsIfNeeded()
    }

    // MARK: - Goal Management
    private static func loadGoals() -> Set<ProductivityGoal> {
        if let goalsData = UserDefaults.standard.data(forKey: Keys.selectedGoals),
           let goalStrings = try? JSONDecoder().decode([String].self, from: goalsData) {
            return Set(goalStrings.compactMap { ProductivityGoal(rawValue: $0) })
        }
        return []
    }

    private func saveGoals() {
        let goalStrings = selectedGoals.map { $0.rawValue }
        if let goalsData = try? JSONEncoder().encode(goalStrings) {
            UserDefaults.standard.set(goalsData, forKey: Keys.selectedGoals)
        }
    }

    // MARK: - Migration
    private func migrateGoalsIfNeeded() {
        // Check if we've already migrated
        guard !UserDefaults.standard.bool(forKey: Keys.hasMigratedGoals) else { return }

        // Check if legacy goals exist
        if let legacyGoals = UserDefaults.standard.stringArray(forKey: Keys.legacyUserGoals),
           !legacyGoals.isEmpty {

            // Map legacy string goals to ProductivityGoal enum
            var migratedGoals = Set<ProductivityGoal>()

            for legacyGoal in legacyGoals {
                switch legacyGoal.lowercased() {
                case "focus", "deep work", "concentration":
                    migratedGoals.insert(.focus)
                case "energy", "vitality", "stamina":
                    migratedGoals.insert(.energy)
                case "balance", "wellness", "harmony":
                    migratedGoals.insert(.balance)
                case "sleep", "rest":
                    migratedGoals.insert(.balance) // Map sleep to balance
                case "clarity", "mental clarity":
                    migratedGoals.insert(.focus) // Map clarity to focus
                default:
                    break
                }
            }

            // Save migrated goals
            if !migratedGoals.isEmpty {
                selectedGoals = migratedGoals
                print("✅ Migrated \(legacyGoals.count) legacy goals to \(migratedGoals.count) ProductivityGoals")
            }
        }

        // Mark migration as complete
        UserDefaults.standard.set(true, forKey: Keys.hasMigratedGoals)
    }

    // MARK: - Helper Methods
    func hasGoal(_ goal: ProductivityGoal) -> Bool {
        return selectedGoals.contains(goal)
    }

    func toggleGoal(_ goal: ProductivityGoal) {
        if selectedGoals.contains(goal) {
            selectedGoals.remove(goal)
        } else {
            selectedGoals.insert(goal)
        }
    }

    func resetToDefaults() {
        userName = ""
        wakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
        sleepTime = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()
        workStartTime = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        workEndTime = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        hasFlexibleWorkHours = false
        selectedGoals = []
        personalEnergyPeaks = []
        personalEnergySlugs = []
        highEnergyActivities = []
    }

    // MARK: - Int Array Persistence
    private func saveIntArray(_ array: [Int], forKey key: String) {
        UserDefaults.standard.set(array, forKey: key)
    }

    private func loadIntArray(forKey key: String) -> [Int] {
        return UserDefaults.standard.array(forKey: key) as? [Int] ?? []
    }

    // Get user initials for display
    func getUserInitials() -> String {
        let components = userName.components(separatedBy: " ")
        if components.count >= 2 {
            return String(components[0].prefix(1) + components[1].prefix(1)).uppercased()
        } else {
            return String(userName.prefix(2)).uppercased()
        }
    }

    // Get formatted goal names for display
    func getGoalNames() -> [String] {
        return selectedGoals.map { $0.rawValue }
    }
}

// MARK: - ProductivityGoal Extension
extension ProductivityGoal {
    var displayDescription: String {
        switch self {
        case .focus:
            return "Maximize deep work sessions and maintain high concentration"
        case .energy:
            return "Optimize energy levels and maintain vitality throughout the day"
        case .balance:
            return "Balance productivity with rest, recovery, and well-being"
        }
    }

    var coachingFocus: String {
        switch self {
        case .focus:
            return "deep work blocks, distraction management, and peak performance timing"
        case .energy:
            return "energy patterns, strategic breaks, and circadian rhythm optimization"
        case .balance:
            return "work-life harmony, stress management, and sustainable productivity"
        }
    }
}
