import Foundation
import SwiftUI

// MARK: - Unified User Preferences Manager
class UserPreferencesManager: ObservableObject {
    static let shared = UserPreferencesManager()

    // MARK: - Published Properties
    @Published var userName: String {
        didSet {
            UserDefaults.standard.set(userName, forKey: Keys.userName)
            syncToCloudKit()
        }
    }
    
    @Published var userEmail: String? {
        didSet {
            if let email = userEmail {
                UserDefaults.standard.set(email, forKey: Keys.userEmail)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.userEmail)
            }
        }
    }

    /// Preferred start time for the first meal of the day (used when IF is off)
    /// Stored as a time-of-day and applied to "today" when calculating meal windows.
    @Published var preferredMealStartTime: Date? {
        didSet {
            if let date = preferredMealStartTime {
                UserDefaults.standard.set(date, forKey: Keys.preferredMealStartTime)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.preferredMealStartTime)
            }
        }
    }

    @Published var wakeTime: Date {
        didSet {
            UserDefaults.standard.set(wakeTime, forKey: Keys.wakeTime)
            NotificationCenter.default.post(name: .userWakeSleepTimeChanged, object: nil)
            syncToCloudKit()
        }
    }

    @Published var sleepTime: Date {
        didSet {
            UserDefaults.standard.set(sleepTime, forKey: Keys.sleepTime)
            NotificationCenter.default.post(name: .userWakeSleepTimeChanged, object: nil)
            syncToCloudKit()
        }
    }

    @Published var workStartTime: Date {
        didSet {
            UserDefaults.standard.set(workStartTime, forKey: Keys.workStartTime)
            syncToCloudKit()
        }
    }

    @Published var workEndTime: Date {
        didSet {
            UserDefaults.standard.set(workEndTime, forKey: Keys.workEndTime)
            syncToCloudKit()
        }
    }

    @Published var idealWorkEnergy: Double {
        didSet {
            UserDefaults.standard.set(idealWorkEnergy, forKey: Keys.idealWorkEnergy)
            // No CloudKit sync needed — recomputed on device
        }
    }

    @Published var personalEnergyPeaks: [Int] {
        didSet { saveIntArray(personalEnergyPeaks, forKey: Keys.personalEnergyPeaks) }
    }

    @Published var personalEnergySlugs: [Int] {
        didSet { saveIntArray(personalEnergySlugs, forKey: Keys.personalEnergySlugs) }
    }
    
    @Published var primaryEnergyProblem: OnboardingEnergyProblem? {
        didSet {
            if let problem = primaryEnergyProblem {
                if let encoded = try? JSONEncoder().encode(problem) {
                    UserDefaults.standard.set(encoded, forKey: Keys.primaryEnergyProblem)
                }
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.primaryEnergyProblem)
            }
        }
    }

    @Published var highEnergyActivities: [String] {
        didSet { UserDefaults.standard.set(highEnergyActivities, forKey: Keys.highEnergyActivities) }
    }

    @Published var userAge: Int? {
        didSet {
            if let age = userAge {
                UserDefaults.standard.set(age, forKey: Keys.userAge)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.userAge)
            }
        }
    }

    @Published var biologicalSex: String {   // "male" | "female" | "preferNotToSay"
        didSet { UserDefaults.standard.set(biologicalSex, forKey: Keys.biologicalSex) }
    }

    // MARK: - Onboarding Flow State
    @Published var isFirstTime: Bool {
        didSet { UserDefaults.standard.set(isFirstTime, forKey: Keys.isFirstTime) }
    }
    
    @Published var currentStep: Int = 0 {
        didSet { UserDefaults.standard.set(currentStep, forKey: Keys.currentStep) }
    }
    
    @Published var hasCompletedOnboarding: Bool = false {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding)
            syncToCloudKit()
        }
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
    
    // New: Onboarding completion date tracking
    @Published var onboardingCompletionDate: Date? {
        didSet { 
            if let date = onboardingCompletionDate {
                UserDefaults.standard.set(date, forKey: Keys.onboardingCompletionDate)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.onboardingCompletionDate)
            }
        }
    }
    
    
    // MARK: - Focus Enhancement Features
    @Published var hydrationRemindersEnabled: Bool {
        didSet { UserDefaults.standard.set(hydrationRemindersEnabled, forKey: Keys.hydrationRemindersEnabled) }
    }
    
    @Published var progressNudgesEnabled: Bool {
        didSet { UserDefaults.standard.set(progressNudgesEnabled, forKey: Keys.progressNudgesEnabled) }
    }

    // MARK: - Family Privacy Controls

    /// Whether user has consented to family data sharing
    @Published var familyDataSharingConsent: Bool {
        didSet { UserDefaults.standard.set(familyDataSharingConsent, forKey: Keys.familyDataSharingConsent) }
    }

    /// Date when user gave privacy consent for family data sharing
    @Published var familyPrivacyConsentDate: Date? {
        didSet {
            if let date = familyPrivacyConsentDate {
                UserDefaults.standard.set(date, forKey: Keys.familyPrivacyConsentDate)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.familyPrivacyConsentDate)
            }
        }
    }

    // MARK: - Cycle Tracking
    @Published var cycleTrackingEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(cycleTrackingEnabled, forKey: Keys.cycleTrackingEnabled)
            syncToCloudKit()
        }
    }

    @Published var lastPeriodStartDate: Date? = nil {
        didSet {
            if let date = lastPeriodStartDate {
                UserDefaults.standard.set(date, forKey: Keys.lastPeriodStartDate)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastPeriodStartDate)
            }
            syncToCloudKit()
        }
    }

    @Published var cycleLengthDays: Int = 28 {
        didSet {
            UserDefaults.standard.set(cycleLengthDays, forKey: Keys.cycleLengthDays)
            syncToCloudKit()
        }
    }

    // MARK: - UserDefaults Keys
    enum Keys {
        // User Profile
        static let userName = "userName"
        static let userEmail = "userEmail"
        static let wakeTime = "wakeTime"
        static let sleepTime = "sleepTime"
        static let workStartTime = "workStartTime"
        static let workEndTime = "workEndTime"
        static let idealWorkEnergy = "idealWorkEnergy"
        static let preferredMealStartTime = "preferredMealStartTime"
        static let personalEnergyPeaks = "personalEnergyPeaks"
        static let personalEnergySlugs = "personalEnergySlugs"
        static let primaryEnergyProblem = "primaryEnergyProblem"
        static let highEnergyActivities = "highEnergyActivities"
        static let userAge = "userAge"
        static let biologicalSex = "biologicalSex"

        // Onboarding flow keys
        static let isFirstTime = "isFirstTime"
        static let currentStep = "currentStep"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let performanceProfile = "performanceProfile"
        static let hasGeneratedMagicMoment = "hasGeneratedMagicMoment"
        static let magicMomentResult = "magicMomentResult"
        static let hasCreatedFirstFocusBlock = "hasCreatedFirstFocusBlock"
        static let onboardingCompletionDate = "onboardingCompletionDate"
        
        // Focus Enhancement Features
        static let hydrationRemindersEnabled = "hydrationRemindersEnabled"
        static let progressNudgesEnabled = "progressNudgesEnabled"
        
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
        static let morningProtocolNotifications = "morningProtocolNotifications"
        static let eveningWindDownNotifications = "eveningWindDownNotifications"
        
        // Legacy keys for migration
        static let calendarSyncEnabled = "calendarSyncEnabled"
        static let calendarSyncUserSet = "calendarSyncUserSet"
        static let smartModeInitialized = "smartModeInitialized"

        // Family Privacy Controls
        static let familyDataSharingConsent = "familyDataSharingConsent"
        static let familyDataSharingPreferences = "familyDataSharingPreferences"
        static let familyPrivacyConsentDate = "familyPrivacyConsentDate"

        // Cycle Tracking
        static let cycleTrackingEnabled = "cycleTrackingEnabled"
        static let lastPeriodStartDate  = "lastPeriodStartDate"
        static let cycleLengthDays      = "cycleLengthDays"

    }

    // MARK: - Computed Properties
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
        // Default to authentication if step is invalid or videoDemo
        let step = OnboardingStep(rawValue: currentStep) ?? .authentication
        // Auto-advance if on videoDemo
        if step == .videoDemo {
            return .authentication
        }
        return step
    }
    
    // Visible steps that users actually see (excluding auto-skipped steps)
    // Flow: Intro → Preview → PersonalIntro → Name → MapYourDay → DailyRhythm → GoalsIntro → Energy Profile → ScheduleIntro → Stay on Track → Completion
    var visibleSteps: [OnboardingStep] {
        return [
            .healthHabitsIntro,
            .homePreview,
            .personalIntro,     // Guide: "Let's make this yours" — before QuickSetup
            .name,
            .mapYourDay,        // Bridge screen: context for DailyRhythmView
            .hydration,         // DailyRhythmView (HealthKit in Sleep card, Location in Daylight card)
            .goalsIntro,        // Guide: "You're doing great" — before EnergyAndActivitySetupView
            .energyPatterns,    // EnergyAndActivitySetupView
            .scheduleIntro,     // Guide: "Now let's build your schedule" — before TypicalDayView
            .typicalDay,        // User fills their typical weekday schedule
            .stayOnTrack,       // Combined Calendar + Notification permissions
            .completion
        ]
    }
    
    // Get the current visible step index (1-based for display)
    var currentVisibleStepIndex: Int {
        let current = currentStepEnum
        if let index = visibleSteps.firstIndex(of: current) {
            return index + 1  // 1-based for display
        }
        return 1
    }
    
    // Get total number of visible steps
    var totalVisibleSteps: Int {
        return visibleSteps.count
    }
    
    // Calculate progress based on visible steps only
    var progress: Double {
        let current = currentStepEnum
        guard let currentIndex = visibleSteps.firstIndex(of: current) else {
            return 0.0
        }
        // Progress is based on position in visible steps (0.0 to 1.0)
        return Double(currentIndex) / Double(max(visibleSteps.count - 1, 1))
    }
    
    // Find the previous visible step
    func getPreviousVisibleStep() -> OnboardingStep? {
        let current = currentStepEnum
        guard let currentIndex = visibleSteps.firstIndex(of: current),
              currentIndex > 0 else {
            return nil
        }
        return visibleSteps[currentIndex - 1]
    }
    
    // Find the next visible step
    func getNextVisibleStep() -> OnboardingStep? {
        let current = currentStepEnum
        guard let currentIndex = visibleSteps.firstIndex(of: current),
              currentIndex < visibleSteps.count - 1 else {
            return nil
        }
        return visibleSteps[currentIndex + 1]
    }

    // MARK: - Cycle Tracking Helper

    /// Returns the current cycle day (1-based) for a given date, or nil if tracking is off.
    func currentCycleDay(for date: Date = Date()) -> Int? {
        guard cycleTrackingEnabled, let start = lastPeriodStartDate else { return nil }
        let cal = Calendar.current
        let days = cal.dateComponents([.day],
                                      from: cal.startOfDay(for: start),
                                      to: cal.startOfDay(for: date)).day ?? 0
        guard days >= 0 else { return nil }
        return (days % cycleLengthDays) + 1
    }

    // MARK: - Initialization
    private init() {
        // Load existing data or set defaults
        self.userName = UserDefaults.standard.string(forKey: Keys.userName) ?? ""
        self.userEmail = UserDefaults.standard.string(forKey: Keys.userEmail)

        self.wakeTime = UserDefaults.standard.object(forKey: Keys.wakeTime) as? Date
            ?? Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()

        self.sleepTime = UserDefaults.standard.object(forKey: Keys.sleepTime) as? Date
            ?? Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()

        self.workStartTime = UserDefaults.standard.object(forKey: Keys.workStartTime) as? Date
            ?? Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()

        self.workEndTime = UserDefaults.standard.object(forKey: Keys.workEndTime) as? Date
            ?? Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()

        let savedIdeal = UserDefaults.standard.double(forKey: Keys.idealWorkEnergy)
        self.idealWorkEnergy = savedIdeal > 0 ? savedIdeal : 6.0 // fallback keeps old behavior

        // Load preferred meal start (optional)
        self.preferredMealStartTime = UserDefaults.standard.object(forKey: Keys.preferredMealStartTime) as? Date

        // Load onboarding preferences
        self.personalEnergyPeaks = UserDefaults.standard.array(forKey: Keys.personalEnergyPeaks) as? [Int] ?? []
        self.personalEnergySlugs = UserDefaults.standard.array(forKey: Keys.personalEnergySlugs) as? [Int] ?? []
        
        // Load primary energy problem
        if let data = UserDefaults.standard.data(forKey: Keys.primaryEnergyProblem),
           let problem = try? JSONDecoder().decode(OnboardingEnergyProblem.self, from: data) {
            self.primaryEnergyProblem = problem
        } else {
            self.primaryEnergyProblem = nil
        }
        
        self.highEnergyActivities = UserDefaults.standard.stringArray(forKey: Keys.highEnergyActivities) ?? []
        
        // Load user age (if set)
        if UserDefaults.standard.object(forKey: Keys.userAge) != nil {
            let age = UserDefaults.standard.integer(forKey: Keys.userAge)
            self.userAge = age > 0 ? age : nil
        } else {
            self.userAge = nil
        }

        self.biologicalSex = UserDefaults.standard.string(forKey: Keys.biologicalSex) ?? ""

        // Load onboarding state
        let hasCompletedOnboardingValue = UserDefaults.standard.bool(forKey: Keys.hasCompletedOnboarding)
        self.isFirstTime = !hasCompletedOnboardingValue
        let savedStep = UserDefaults.standard.integer(forKey: Keys.currentStep)
        self.hasCompletedOnboarding = hasCompletedOnboardingValue
        
        // ✅ Fix: If onboarding hasn't been completed, always start at authentication (step 1)
        // This prevents jumping to a saved step (like step 8) when the app is reinstalled
        // Read email directly from UserDefaults to avoid accessing self before all properties are initialized
        let loadedEmail = UserDefaults.standard.string(forKey: Keys.userEmail)
        
        if !hasCompletedOnboardingValue {
            // Fresh install or reinstall - always start at authentication
            self.currentStep = OnboardingStep.authentication.rawValue
            AppLogger.info("[ONBOARDING] Onboarding not completed - starting at authentication step", category: .general)
        } else if loadedEmail == nil && savedStep < OnboardingStep.authentication.rawValue {
            // User completed onboarding but no email - reset to authentication
            self.currentStep = OnboardingStep.authentication.rawValue
        } else {
            // User completed onboarding - use saved step or default to authentication
            self.currentStep = (savedStep == 0) ? OnboardingStep.authentication.rawValue : savedStep
        }
        self.hasGeneratedMagicMoment = UserDefaults.standard.bool(forKey: Keys.hasGeneratedMagicMoment)
        self.hasCreatedFirstFocusBlock = UserDefaults.standard.bool(forKey: Keys.hasCreatedFirstFocusBlock)
        self.onboardingCompletionDate = UserDefaults.standard.object(forKey: Keys.onboardingCompletionDate) as? Date
        
        // Load focus enhancement features (default to enabled)
        self.hydrationRemindersEnabled = UserDefaults.standard.object(forKey: Keys.hydrationRemindersEnabled) as? Bool ?? true
        self.progressNudgesEnabled = UserDefaults.standard.object(forKey: Keys.progressNudgesEnabled) as? Bool ?? true

        // Load family privacy settings (default to no consent)
        self.familyDataSharingConsent = UserDefaults.standard.bool(forKey: Keys.familyDataSharingConsent)
        self.familyPrivacyConsentDate = UserDefaults.standard.object(forKey: Keys.familyPrivacyConsentDate) as? Date

        // Load cycle tracking settings (default to off)
        self.cycleTrackingEnabled = UserDefaults.standard.bool(forKey: Keys.cycleTrackingEnabled)
        self.lastPeriodStartDate = UserDefaults.standard.object(forKey: Keys.lastPeriodStartDate) as? Date
        let savedCycleLength = UserDefaults.standard.integer(forKey: Keys.cycleLengthDays)
        self.cycleLengthDays = savedCycleLength > 0 ? savedCycleLength : 28

        // Load performance profile
        self.performanceProfile = Self.loadPerformanceProfile()

        // Load magic moment result
        self.magicMomentResult = Self.loadMagicMomentResult()
        
        // Mark initialization as complete after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.isInitializing = false
        }
        
        // Load from CloudKit after a delay to allow app to initialize
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            Task {
                await self.loadFromCloudKit()
            }
        }
    }
    
    // MARK: - CloudKit Sync
    
    private let cloudKitService = CloudKitService.shared
    private var syncTask: Task<Void, Never>?
    private var isInitializing = true
    
    /// Create UserPreferencesData from current state
    private func createPreferencesData() -> UserPreferencesData {
        return UserPreferencesData(
            userName: userName,
            userEmail: userEmail,
            wakeTime: wakeTime,
            sleepTime: sleepTime,
            workStartTime: workStartTime,
            workEndTime: workEndTime,
            preferredMealStartTime: preferredMealStartTime,
            userAge: userAge,
            personalEnergyPeaks: personalEnergyPeaks,
            personalEnergySlugs: personalEnergySlugs,
            highEnergyActivities: highEnergyActivities,
            primaryEnergyProblem: primaryEnergyProblem,
            hasCompletedOnboarding: hasCompletedOnboarding,
            currentStep: currentStep,
            hydrationRemindersEnabled: hydrationRemindersEnabled,
            progressNudgesEnabled: progressNudgesEnabled,
            familyDataSharingConsent: familyDataSharingConsent,
            familyPrivacyConsentDate: familyPrivacyConsentDate,
            hasGeneratedMagicMoment: hasGeneratedMagicMoment,
            hasCreatedFirstFocusBlock: hasCreatedFirstFocusBlock,
            onboardingCompletionDate: onboardingCompletionDate,
            performanceProfile: performanceProfile,
            magicMomentResult: magicMomentResult,
            typicalDay: UserDefaults.standard.userTypicalDay,  // ✅ NEW: Include typical day schedule
            lastUpdated: Date()
        )
    }
    
    /// Sync preferences to CloudKit (debounced)
    private func syncToCloudKit() {
        // Don't sync during initialization
        guard !isInitializing else { return }
        
        // Cancel previous sync task
        syncTask?.cancel()
        
        // Create new sync task with delay (debounce)
        syncTask = Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay
            
            guard !Task.isCancelled else { return }
            
            do {
                // Check CloudKit availability
                let accountStatus = try await cloudKitService.checkAccountStatus()
                guard accountStatus == .available else {
                    AppLogger.debug("[UserPreferences] CloudKit not available, skipping sync", category: .general)
                    return
                }
                
                let preferencesData = createPreferencesData()
                try await cloudKitService.saveUserPreferences(preferencesData)
                UserDefaults.standard.set(Date(), forKey: "userPreferencesLastUpdated")
                AppLogger.info("[UserPreferences] Successfully synced to CloudKit", category: .general)
            } catch {
                AppLogger.error("[UserPreferences] Failed to sync to CloudKit: \(error)", category: .general)
            }
        }
    }
    
    /// Load preferences from CloudKit
    private func loadFromCloudKit() async {
        do {
            // Check CloudKit availability
            let accountStatus = try await cloudKitService.checkAccountStatus()
            guard accountStatus == .available else {
                AppLogger.debug("[UserPreferences] CloudKit not available, skipping load", category: .general)
                return
            }
            
            guard let cloudPreferences = try await cloudKitService.fetchUserPreferences() else {
                AppLogger.debug("[UserPreferences] No preferences found in CloudKit", category: .general)
                // First time - upload current preferences
                await uploadToCloudKit()
                return
            }
            
            // Check if CloudKit has newer data (by comparing lastUpdated)
            let localLastUpdated = UserDefaults.standard.object(forKey: "userPreferencesLastUpdated") as? Date
            if let cloudLastUpdated = cloudPreferences.lastUpdated,
               let localUpdated = localLastUpdated,
               cloudLastUpdated <= localUpdated {
                // Local is newer or same, skip
                AppLogger.debug("[UserPreferences] Local preferences are up to date", category: .general)
                return
            }
            
            // Load from CloudKit (CloudKit wins for preferences)
            await MainActor.run {
                self.userName = cloudPreferences.userName
                self.userEmail = cloudPreferences.userEmail
                self.wakeTime = cloudPreferences.wakeTime
                self.sleepTime = cloudPreferences.sleepTime
                self.workStartTime = cloudPreferences.workStartTime
                self.workEndTime = cloudPreferences.workEndTime
                self.preferredMealStartTime = cloudPreferences.preferredMealStartTime
                self.userAge = cloudPreferences.userAge
                self.personalEnergyPeaks = cloudPreferences.personalEnergyPeaks
                self.personalEnergySlugs = cloudPreferences.personalEnergySlugs
                self.highEnergyActivities = cloudPreferences.highEnergyActivities
                self.primaryEnergyProblem = cloudPreferences.primaryEnergyProblem
                
                // ✅ Fix: Don't let CloudKit mark onboarding as complete if we're currently in onboarding
                // This prevents old CloudKit data from marking onboarding complete and jumping to wrong step
                let wasInOnboarding = !self.hasCompletedOnboarding
                if wasInOnboarding && cloudPreferences.hasCompletedOnboarding {
                    // We're in onboarding, but CloudKit says it's complete - don't trust CloudKit
                    // Keep local state (onboarding not complete)
                    AppLogger.warning("[UserPreferences] CloudKit says onboarding complete but local state says in progress - keeping local state", category: .general)
                } else {
                    // Safe to sync onboarding state
                    self.hasCompletedOnboarding = cloudPreferences.hasCompletedOnboarding
                }
                
                // ✅ Fix: Don't sync currentStep from CloudKit if onboarding hasn't been completed
                // This prevents CloudKit from overwriting the current step with an old value
                // during onboarding, which was causing jumps to step 8
                if self.hasCompletedOnboarding {
                    // Only sync step if onboarding is complete
                    self.currentStep = cloudPreferences.currentStep
                } else {
                    // If onboarding not completed, ensure we're at the right step
                    // Don't let CloudKit overwrite with an old step (like step 8)
                    let currentStepEnum = OnboardingStep(rawValue: self.currentStep) ?? .authentication
                    if currentStepEnum == .authentication || currentStepEnum == .videoDemo {
                        // Already at authentication, keep it
                        // Or if somehow at videoDemo, go to authentication
                        if currentStepEnum == .videoDemo {
                            self.currentStep = OnboardingStep.authentication.rawValue
                        }
                    } else if self.currentStep < OnboardingStep.authentication.rawValue || 
                              self.currentStep > OnboardingStep.healthHabitsIntro.rawValue {
                        // Step is out of valid range, reset to authentication
                        self.currentStep = OnboardingStep.authentication.rawValue
                        AppLogger.warning("[UserPreferences] CloudKit had invalid step during onboarding, reset to authentication", category: .general)
                    }
                    // Otherwise, keep the current step (user is progressing through onboarding)
                }
                
                self.hydrationRemindersEnabled = cloudPreferences.hydrationRemindersEnabled
                self.progressNudgesEnabled = cloudPreferences.progressNudgesEnabled
                self.familyDataSharingConsent = cloudPreferences.familyDataSharingConsent
                self.familyPrivacyConsentDate = cloudPreferences.familyPrivacyConsentDate
                self.hasGeneratedMagicMoment = cloudPreferences.hasGeneratedMagicMoment
                self.hasCreatedFirstFocusBlock = cloudPreferences.hasCreatedFirstFocusBlock
                self.onboardingCompletionDate = cloudPreferences.onboardingCompletionDate
                
                if let profile = cloudPreferences.performanceProfile {
                    self.performanceProfile = profile
                }
                if let magicMoment = cloudPreferences.magicMomentResult {
                    self.magicMomentResult = magicMoment
                }
                
                // ✅ NEW: Restore typical day schedule from CloudKit
                if let typicalDay = cloudPreferences.typicalDay {
                    UserDefaults.standard.userTypicalDay = typicalDay
                    AppLogger.info("[UserPreferences] Restored typical day schedule from CloudKit", category: .general)
                }
                
                UserDefaults.standard.set(cloudPreferences.lastUpdated, forKey: "userPreferencesLastUpdated")
                AppLogger.info("[UserPreferences] Loaded preferences from CloudKit", category: .general)
            }
        } catch {
            AppLogger.error("[UserPreferences] Failed to load from CloudKit: \(error)", category: .general)
        }
    }
    
    /// Upload current preferences to CloudKit (first time sync)
    private func uploadToCloudKit() async {
        do {
            let preferencesData = createPreferencesData()
            try await cloudKitService.saveUserPreferences(preferencesData)
            UserDefaults.standard.set(Date(), forKey: "userPreferencesLastUpdated")
            AppLogger.info("[UserPreferences] Uploaded preferences to CloudKit", category: .general)
        } catch {
            AppLogger.error("[UserPreferences] Failed to upload to CloudKit: \(error)", category: .general)
        }
    }

    // MARK: - Helper Methods
    
    /// Trigger a CloudKit sync (call this after saving data that needs to be synced)
    func triggerCloudSync() {
        syncToCloudKit()
    }
    
    /// Validate if age is in acceptable range (13-120 years)
    func isValidAge(_ age: Int) -> Bool {
        return age >= 13 && age <= 120
    }
    
    func resetToDefaults() {
        userName = ""
        wakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
        sleepTime = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()
        preferredMealStartTime = nil
        personalEnergyPeaks = []
        personalEnergySlugs = []
        highEnergyActivities = []
        userAge = nil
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

    // MARK: - Essential Data Management
    func saveEssentialData() {
        // This method is called from onboarding steps to save essential data
        // The data is already automatically saved via didSet observers
        // This method exists for compatibility with existing onboarding code
    }
    
    func generateMagicMoment() {
        guard !userName.isEmpty else { return }

        // Generate energy prediction based on current time and wake schedule
        // Default to clarity goal for magic moment prediction
        let prediction = TCMEnergyCalculator.generateEnergyPrediction(
            wakeTime: wakeTime,
            goal: ProductivityGoal.clarity,
            currentTime: Date()
        )

        magicMomentResult = prediction
        hasGeneratedMagicMoment = true
    }
    
    // MARK: - Onboarding Flow Management
    func nextStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            // Try to find next visible step first
            if let nextVisible = getNextVisibleStep() {
                currentStep = nextVisible.rawValue
            } else if currentStep < OnboardingStep.allCases.count - 1 {
                // Fallback: increment by 1
                currentStep += 1
            } else {
                completeOnboarding()
            }
        }
    }
    
    func previousStep() {
        withAnimation(.easeInOut(duration: 0.3)) {
            // Try to find previous visible step first
            if let previousVisible = getPreviousVisibleStep() {
                currentStep = previousVisible.rawValue
            } else if currentStep > 0 {
                // Fallback: decrement by 1
                currentStep -= 1
            }
        }
    }
    
    func completeOnboarding() {
        // Save performance profile
        savePerformanceProfile()
        
        // Mark onboarding as complete
        // Note: Data preloading is now handled by OnboardingDataProcessingView
        hasCompletedOnboarding = true
        isFirstTime = false
        onboardingCompletionDate = Date() // Track completion date for sample data timing
        
        AppLogger.success("[ONBOARDING] ✅ Onboarding completed", category: .general)
        
        // ✅ NEW: Generate baseline energy profile as fallback (in case report view didn't trigger it)
        Task {
            // Try to get existing report, or generate a new one
            let report = await OnboardingHealthReportGenerator.shared.generateReport()
            if let report = report {
            // Try to load health habits data from UserDefaults
            let onboardingData = OnboardingHealthData.loadFromUserDefaults(report: report)
            await OnboardingBaselineEnergyGenerator.shared.generateBaselineEnergyProfile(
                from: report,
                onboardingData: onboardingData,
                progressCallback: nil // No progress tracking needed in fallback
            )
            } else {
                // If report generation fails, generate baseline from available data
                AppLogger.warning("[ONBOARDING] ⚠️ Health report unavailable, generating minimal baseline", category: .energy)
                await OnboardingBaselineEnergyGenerator.shared.generateBaselineEnergyProfileFromAvailableData()
            }
        }
        
        // Refresh all permission states after onboarding completion
        // This ensures the profile settings show accurate permission status
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            AppLogger.info("🎯 Onboarding completed - refreshing all permission states", category: .permissions)
            PermissionManagerV2.shared.refreshAllPermissionStates()
        }

        // Additional refresh with longer delay to catch any permission state updates
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            AppLogger.info("🎯 Final permission state refresh after onboarding completion", category: .permissions)
            PermissionManagerV2.shared.refreshAllPermissionStates()
        }
    }
    
    // MARK: - Helper computed properties for sample data
    var daysSinceOnboarding: Int {
        guard let completionDate = onboardingCompletionDate else { return 0 }
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: completionDate, to: Date())
        return components.day ?? 0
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

// MARK: - Activity Energy Baseline Extensions

extension UserPreferencesManager {
    // MARK: - Activity Fatigue Baselines

    /// Save baseline for a specific activity
    func saveActivityFatigueBaseline(activityId: String, baseline: ActivityFatigueBaseline) {
        let key = "activityFatigueBaseline_\(activityId)"
        if let encoded = try? JSONEncoder().encode(baseline) {
            UserDefaults.standard.set(encoded, forKey: key)
            AppLogger.debug(
                "💾 Saved baseline for \(activityId): \(baseline.maxBlocksBeforeFatigue) blocks",
                category: .energy
            )
        }
    }

    /// Retrieve baseline for a specific activity
    func getActivityFatigueBaseline(_ activityId: String) -> ActivityFatigueBaseline? {
        let key = "activityFatigueBaseline_\(activityId)"
        guard let data = UserDefaults.standard.data(forKey: key),
              let baseline = try? JSONDecoder().decode(ActivityFatigueBaseline.self, from: data) else {
            return nil
        }
        return baseline
    }

    /// Get max capacity for activity (converts "2-3" → 3, "4-5" → 5, "6+" → 8)
    func getMaxBlocksCapacity(for activityId: String) -> Int {
        guard let baseline = getActivityFatigueBaseline(activityId) else {
            return 5  // Default fallback
        }

        switch baseline.maxBlocksBeforeFatigue {
        case "1-2": return 2  // ~30-90 minutes = 1-2 blocks
        case "3-4": return 3  // ~1.5-3 hours = 3-4 blocks
        case "5+": return 5   // ~3+ hours = 5+ blocks
        // Legacy support for old values
        case "2-3": return 3
        case "4-5": return 5
        case "6+": return 8
        default: return 3     // Default to middle option
        }
    }

    /// Get fatigue multiplier based on activity type (for energy calculation)
    func getFatigueMultiplier(for activityId: String) -> Double {
        guard let baseline = getActivityFatigueBaseline(activityId) else {
            return 1.0
        }

        // Different activities have different fatigue profiles
        // These multiply the base fatigue per block
        switch activityId {
        case FocusBlockType.admin.rawValue:
            // Admin is unusually tiring in some cases
            if baseline.customAnswer == "Very tiring" {
                return 1.5  // 50% more fatiguing
            } else if baseline.customAnswer == "Easy & refreshing" {
                return 0.3  // Much less fatiguing
            }
            return 1.0

        case FocusBlockType.learning.rawValue:
            // Learning typically more tiring than base
            if baseline.customAnswer == "More tiring" {
                return 1.3
            } else if baseline.customAnswer == "Less tiring" {
                return 0.8
            }
            return 1.0

        case FocusBlockType.creative.rawValue:
            // Creative with variety helps = less fatigue
            if baseline.customAnswer == "Yes, definitely" {
                return 0.7  // Variety reduces fatigue
            }
            return 1.0

        default:
            return 1.0
        }
    }

    /// Get dopamine profile for activity (returns weights for dopamine factors)
    func getDopamineProfile(for activityId: String) -> DopamineProfile {
        guard let baseline = getActivityFatigueBaseline(activityId) else {
            return DopamineProfile(activityType: FocusBlockType(rawValue: activityId) ?? .recovery)
        }

        let activityType = FocusBlockType(rawValue: activityId) ?? .recovery
        var profile = DopamineProfile(activityType: activityType)

        // Adjust weights based on custom answer
        switch activityId {
        case FocusBlockType.deepWork.rawValue:
            profile.noveltyHelpsFocus = false  // Deep work needs focus, not novelty
            profile.noveltyWeight = 0.1
            profile.successWeight = 0.7  // Success drives engagement
            profile.taskSwitchingCostMultiplier = 1.5  // Switching hurts deep work heavily

        case FocusBlockType.creative.rawValue:
            if baseline.customAnswer == "Yes, definitely" {
                profile.noveltyHelpsFocus = true
                profile.noveltyWeight = 0.6  // High weight on novelty
                profile.successWeight = 0.2
                profile.taskSwitchingCostMultiplier = 0.5  // Switching actually helps creative
            }

        case FocusBlockType.learning.rawValue:
            profile.noveltyHelpsFocus = true  // New material is dopamine
            profile.noveltyWeight = 0.5
            profile.successWeight = 0.4  // Mastery matters
            profile.taskSwitchingCostMultiplier = 1.3

        case FocusBlockType.meeting.rawValue:
            profile.successWeight = 0.2  // Success less relevant
            profile.taskSwitchingCostMultiplier = 0.5  // Different brain system

        default:
            break
        }

        return profile
    }

    /// Retrieve all activity baselines (for dashboard/review)
    func getAllActivityBaselines() -> [String: ActivityFatigueBaseline] {
        var baselines: [String: ActivityFatigueBaseline] = [:]

        for activity in FocusBlockType.userSelectableTypes {
            if let baseline = getActivityFatigueBaseline(activity.rawValue) {
                baselines[activity.rawValue] = baseline
            }
        }

        return baselines
    }

    /// Delete all activity baselines (for reset/re-onboarding)
    func resetActivityBaselines() {
        for activity in FocusBlockType.userSelectableTypes {
            let key = "activityFatigueBaseline_\(activity.rawValue)"
            UserDefaults.standard.removeObject(forKey: key)
        }
        AppLogger.info("🔄 Reset all activity baselines", category: .energy)
    }

    // MARK: - Dopamine Baseline Methods

    /// Save user's dopamine response patterns
    func saveDopamineBaseline(_ baseline: DopamineBaseline) {
        if let encoded = try? JSONEncoder().encode(baseline) {
            UserDefaults.standard.set(encoded, forKey: "dopamineBaseline")
            AppLogger.debug(
                "💾 Saved dopamine baseline: exerciseSensitivity=\(baseline.exerciseSensitivity), winnerEffectSensitivity=\(baseline.winnerEffectSensitivity), noveltySeeking=\(baseline.noveltySeeking)",
                category: .energy
            )
        }
    }

    /// Retrieve user's dopamine baseline
    func getDopamineBaseline() -> DopamineBaseline? {
        guard let data = UserDefaults.standard.data(forKey: "dopamineBaseline"),
              let baseline = try? JSONDecoder().decode(DopamineBaseline.self, from: data) else {
            return nil
        }
        return baseline
    }

    /// Generate activity-specific dopamine profile based on baseline
    func getDopamineProfile(for activityType: FocusBlockType) -> DopamineProfile? {
        guard let baseline = getDopamineBaseline() else { return nil }

        var profile = DopamineProfile(activityType: activityType)

        // Adjust weights based on user responses (mapped from new fields)
        // Map noveltySeeking to novelty weight and helps focus
        switch baseline.noveltySeeking {
        case "excited":
            profile.noveltyWeight = 0.5
            profile.noveltyHelpsFocus = true
        case "neutral":
            profile.noveltyWeight = 0.3
            profile.noveltyHelpsFocus = activityType == .creative  // Only creative benefits
        case "anxious":
            profile.noveltyWeight = 0.1
            profile.noveltyHelpsFocus = false
        default:
            profile.noveltyWeight = 0.3  // Default
        }

        // Map winnerEffectSensitivity to success weight
        switch baseline.winnerEffectSensitivity {
        case "keep_going":
            profile.successWeight = 0.6
        case "satisfaction":
            profile.successWeight = 0.4
        case "relief":
            profile.successWeight = 0.2
        default:
            profile.successWeight = 0.4  // Default
        }

        // Task switching: derive from novelty seeking (anxious = switching hurts more)
        switch baseline.noveltySeeking {
        case "anxious":
            profile.taskSwitchingWeight = 0.5
            profile.taskSwitchingCostMultiplier = 1.5  // High penalty
        case "neutral":
            profile.taskSwitchingWeight = 0.3
            profile.taskSwitchingCostMultiplier = 1.0  // Standard penalty
        case "excited":
            profile.taskSwitchingWeight = 0.1
            profile.taskSwitchingCostMultiplier = 0.5  // Low penalty (novelty seekers handle switching better)
        default:
            profile.taskSwitchingWeight = 0.3  // Default
        }

        return profile
    }

    /// Reset dopamine baseline (for re-onboarding)
    func resetDopamineBaseline() {
        UserDefaults.standard.removeObject(forKey: "dopamineBaseline")
        AppLogger.info("🔄 Reset dopamine baseline", category: .energy)
    }

    // MARK: - Family Privacy Methods

    /// Grant consent for family data sharing
    func grantFamilyDataSharingConsent() {
        familyDataSharingConsent = true
        familyPrivacyConsentDate = Date()
        AppLogger.info("✅ User granted family data sharing consent", category: .permissions)
    }

    /// Revoke consent for family data sharing
    func revokeFamilyDataSharingConsent() {
        familyDataSharingConsent = false
        familyPrivacyConsentDate = nil
        AppLogger.info("❌ User revoked family data sharing consent", category: .permissions)
    }

    /// Check if user has granted valid family data sharing consent
    var hasFamilyDataSharingConsent: Bool {
        return familyDataSharingConsent && familyPrivacyConsentDate != nil
    }

    /// Get readable consent date string
    var familyConsentDateString: String? {
        guard let date = familyPrivacyConsentDate else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Notification Names Extension

extension Notification.Name {
    static let userWakeSleepTimeChanged = Notification.Name("userWakeSleepTimeChanged")
    static let energyStateUpdated = Notification.Name("energyStateUpdated")
    static let showEnergyPlayback = Notification.Name("showEnergyPlayback")
    static let dismissEnergyPlayback = Notification.Name("dismissEnergyPlayback")
    
    // Family Mode Notifications
    static let nudgeReceived = Notification.Name("nudgeReceived")
    static let familyInviteReceived = Notification.Name("familyInviteReceived")
    static let familyMemberUpdated = Notification.Name("familyMemberUpdated")
    static let familyMemberActivityUpdated = Notification.Name("familyMemberActivityUpdated")
    static let challengeUpdated = Notification.Name("challengeUpdated")
    static let familyDataSyncNeeded = Notification.Name("familyDataSyncNeeded")
    static let familyDataSyncCompleted = Notification.Name("familyDataSyncCompleted")
    static let healthActionsUpdated = Notification.Name("healthActionsUpdated")
}
