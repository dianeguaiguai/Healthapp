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

    // MARK: - Onboarding Flow State
    @Published var isFirstTime: Bool {
        didSet { UserDefaults.standard.set(isFirstTime, forKey: Keys.isFirstTime) }
    }
    
    @Published var currentStep: Int = 0 {
        didSet { UserDefaults.standard.set(currentStep, forKey: Keys.currentStep) }
    }
    
    @Published var hasCompletedOnboarding: Bool = false {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }
    
    @Published var performanceProfile: UserPerformanceProfile = UserPerformanceProfile() {
        didSet { savePerformanceProfile() }
    }
    
    // Magic Moment specific
    @Published var hasGeneratedMagicMoment: Bool = false {
        didSet { UserDefaults.standard.set(hasGeneratedMagicMoment, forKey: Keys.hasGeneratedMagicMoment) }
    }
    
    @Published var magicMomentResult: EnergyPrediction? {
        didSet { saveMagicMomentResult() }
    }
    
    @Published var hasCreatedFirstFocusBlock: Bool = false {
        didSet { UserDefaults.standard.set(hasCreatedFirstFocusBlock, forKey: Keys.hasCreatedFirstFocusBlock) }
    }

    // MARK: - UserDefaults Keys
    enum Keys {
        // User Profile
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
        
        // Onboarding flow keys
        static let isFirstTime = "isFirstTime"
        static let currentStep = "currentStep"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let performanceProfile = "performanceProfile"
        static let hasGeneratedMagicMoment = "hasGeneratedMagicMoment"
        static let magicMomentResult = "magicMomentResult"
        static let hasCreatedFirstFocusBlock = "hasCreatedFirstFocusBlock"
        
        // Permission Preferences
        static let notificationsEnabled = "notificationsEnabled"
        static let locationEnabled = "locationEnabled"
        static let calendarEnabled = "calendarEnabled"
        static let healthKitEnabled = "healthKitEnabled"
        
        // Notification Sub-categories
        static let energyDipNotifications = "energyDipNotifications"
        static let mealTimeNotifications = "mealTimeNotifications"
        static let focusBlockReminders = "focusBlockReminders"
        static let streakReminders = "streakReminders"
        static let sleepDebtAlerts = "sleepDebtAlerts"
        
        // Legacy keys for migration
        static let calendarSyncEnabled = "calendarSyncEnabled"
        static let calendarSyncUserSet = "calendarSyncUserSet"
        static let smartModeInitialized = "smartModeInitialized"
    }

    // MARK: - Computed Properties
    var primaryGoal: ProductivityGoal {
        return selectedGoals.first ?? .clarity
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
    
    // MARK: - Onboarding Computed Properties
    var currentStepEnum: OnboardingStep {
        return OnboardingStep(rawValue: currentStep) ?? .videoDemo
    }
    
    var progress: Double {
        return Double(currentStep) / Double(OnboardingStep.allCases.count - 1)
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

        // Load onboarding state
        self.isFirstTime = !UserDefaults.standard.bool(forKey: Keys.hasCompletedOnboarding)
        self.currentStep = UserDefaults.standard.integer(forKey: Keys.currentStep)
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Keys.hasCompletedOnboarding)
        self.hasGeneratedMagicMoment = UserDefaults.standard.bool(forKey: Keys.hasGeneratedMagicMoment)
        self.hasCreatedFirstFocusBlock = UserDefaults.standard.bool(forKey: Keys.hasCreatedFirstFocusBlock)
        
        // Load performance profile
        self.performanceProfile = Self.loadPerformanceProfile()
        
        // Load magic moment result
        self.magicMomentResult = Self.loadMagicMomentResult()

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
                case "sleep", "rest", "better sleep":
                    migratedGoals.insert(.sleep)
                case "clarity", "mental clarity", "focus", "deep work", "concentration":
                    migratedGoals.insert(.clarity)
                case "performance", "peak performance", "productivity":
                    migratedGoals.insert(.performance)
                case "stress", "stress management", "balance", "wellness", "harmony":
                    migratedGoals.insert(.stress)
                case "energy", "vitality", "stamina":
                    migratedGoals.insert(.performance) // Map energy to performance
                default:
                    break
                }
            }

            // Save migrated goals
            if !migratedGoals.isEmpty {
                selectedGoals = migratedGoals
                AppLogger.success("Migrated \(legacyGoals.count) legacy goals to \(migratedGoals.count) ProductivityGoals", category: .preferences)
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
    
    // MARK: - Essential Data Management
    func saveEssentialData() {
        // This method is called from onboarding steps to save essential data
        // The data is already automatically saved via didSet observers
        // This method exists for compatibility with existing onboarding code
    }
    
    func generateMagicMoment() {
        guard !userName.isEmpty else { return }

        // Generate energy prediction based on current time and wake schedule
        // Use first selected goal, or default to clarity if none selected
        let primaryGoal = selectedGoals.first ?? .clarity
        let prediction = TCMEnergyCalculator.generateEnergyPrediction(
            wakeTime: wakeTime,
            goal: primaryGoal,
            currentTime: Date()
        )

        magicMomentResult = prediction
        hasGeneratedMagicMoment = true
    }
    
    // MARK: - Onboarding Flow Management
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
    
    func completeOnboarding() {
        // Save performance profile
        savePerformanceProfile()
        hasCompletedOnboarding = true
        isFirstTime = false
    }
    
    func savePerformanceProfile() {
        if let encoded = try? JSONEncoder().encode(performanceProfile) {
            UserDefaults.standard.set(encoded, forKey: Keys.performanceProfile)
        }
    }
    
    private static func loadPerformanceProfile() -> UserPerformanceProfile {
        if let data = UserDefaults.standard.data(forKey: Keys.performanceProfile),
           let decoded = try? JSONDecoder().decode(UserPerformanceProfile.self, from: data) {
            return decoded
        }
        return UserPerformanceProfile()
    }
    
    private func saveMagicMomentResult() {
        if let result = magicMomentResult,
           let encoded = try? JSONEncoder().encode(result) {
            UserDefaults.standard.set(encoded, forKey: Keys.magicMomentResult)
        } else {
            UserDefaults.standard.removeObject(forKey: Keys.magicMomentResult)
        }
    }
    
    private static func loadMagicMomentResult() -> EnergyPrediction? {
        if let data = UserDefaults.standard.data(forKey: Keys.magicMomentResult),
           let decoded = try? JSONDecoder().decode(EnergyPrediction.self, from: data) {
            return decoded
        }
        return nil
    }
}

// MARK: - ProductivityGoal Extension
extension ProductivityGoal {
    var displayDescription: String {
        switch self {
        case .sleep:
            return "Improve sleep quality, duration, and consistency for better rest"
        case .clarity:
            return "Maximize mental focus, concentration, and cognitive performance"
        case .performance:
            return "Achieve peak productivity and maximize task accomplishment"
        case .stress:
            return "Reduce stress levels and maintain emotional well-being"
        }
    }

    var coachingFocus: String {
        switch self {
        case .sleep:
            return "sleep schedule optimization, bedtime routines, and rest quality"
        case .clarity:
            return "deep work blocks, distraction management, and mental focus"
        case .performance:
            return "energy patterns, strategic breaks, and peak performance timing"
        case .stress:
            return "stress management, work-life balance, and mindful breaks"
        }
    }
}
