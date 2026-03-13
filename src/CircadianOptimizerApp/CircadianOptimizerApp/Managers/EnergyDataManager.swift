import Foundation
import SwiftUI

// MARK: - Energy Data Manager

/// Manages energy profile data storage (general and activity-specific)
///
/// Responsibilities:
/// - Store and retrieve energy profiles by hour
/// - Manage activity-specific energy profiles
/// - Handle profile updates with feedback data
/// - Persist profiles to UserDefaults
/// - Smart mode baseline initialization
class EnergyDataManager: ObservableObject {

    // MARK: - Singleton
    static let shared = EnergyDataManager()

    // MARK: - Published Properties

    @Published var energyProfiles: [Int: EnergyProfile] = [:]
    @Published var activityEnergyProfiles: [FocusBlockType: [Int: EnergyProfile]] = [:]

    // MARK: - Private Properties

    private let energyProfilesKey = "energyProfiles.v1"
    private let activityEnergyProfilesKey = "activityEnergyProfiles.v1"

    // Loading state to prevent multiple concurrent loads
    private var isLoadingEnergyProfiles = false
    private var isLoadingActivityProfiles = false

    // MARK: - Initialization

    private init() {
        loadEnergyProfilesOnce()
        loadActivityEnergyProfilesOnce()
    }

    // MARK: - Profile Updates

    /// Update general energy profile with legacy energy level
    func updateEnergyProfile(for hour: Int, with energyLevel: Int) {
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateEnergyProfile(for: hour, with: dataPoint)
    }

    /// Update general energy profile with full feedback metadata
    func updateEnergyProfile(for hour: Int, with dataPoint: FeedbackDataPoint) {
        if energyProfiles[hour] == nil {
            energyProfiles[hour] = EnergyProfile(hour: hour)
        }
        energyProfiles[hour]?.addFeedback(dataPoint)
        saveEnergyProfiles()
    }

    /// Update activity-specific energy profile with legacy energy level
    func updateActivityEnergyProfile(for activityType: FocusBlockType, hour: Int, energyLevel: Int) {
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateActivityEnergyProfile(for: activityType, hour: hour, dataPoint: dataPoint)
    }

    /// Update activity-specific energy profile with full feedback metadata
    func updateActivityEnergyProfile(for activityType: FocusBlockType, hour: Int, dataPoint: FeedbackDataPoint) {
        if activityEnergyProfiles[activityType] == nil {
            activityEnergyProfiles[activityType] = [:]
        }

        var profiles = activityEnergyProfiles[activityType] ?? [:]
        if profiles[hour] == nil {
            profiles[hour] = EnergyProfile(hour: hour)
        }
        profiles[hour]?.addFeedback(dataPoint)
        activityEnergyProfiles[activityType] = profiles
        saveActivityEnergyProfiles()
    }

    // MARK: - Smart Mode Baseline Initialization

    /// Initialize smart mode baseline from user's onboarding preferences
    func initializeSmartModeBaseline() {
        let prefs = UserPreferencesManager.shared

        // Check if already initialized
        guard !UserDefaults.standard.bool(forKey: UserPreferencesManager.Keys.smartModeInitialized) else {
            AppLogger.debug("Smart Mode already initialized", category: .energy)
            return
        }

        AppLogger.info("Initializing Smart Mode baseline from onboarding data", category: .energy)

        // Initialize activity-specific profiles based on onboarding data
        for focusType in FocusBlockType.allCases {
            if activityEnergyProfiles[focusType] == nil {
                activityEnergyProfiles[focusType] = [:]
            }

            // Set high energy scores for peak hours
            for hour in prefs.personalEnergyPeaks {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 5)
            }

            // Set low energy scores for sluggish hours
            for hour in prefs.personalEnergySlugs {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 2)
            }
        }

        // Initialize general energy profiles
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
        UserDefaults.standard.set(true, forKey: UserPreferencesManager.Keys.smartModeInitialized)

        AppLogger.success("Smart Mode baseline initialized with user's energy patterns", category: .energy)
    }

    // MARK: - Persistence

    private func loadEnergyProfilesOnce() {
        guard !isLoadingEnergyProfiles else {
            AppLogger.debug("EnergyProfiles already loading, skipping duplicate load", category: .energy)
            return
        }
        isLoadingEnergyProfiles = true

        guard let data = UserDefaults.standard.data(forKey: energyProfilesKey) else {
            AppLogger.debug("No stored energy profiles found", category: .energy)
            isLoadingEnergyProfiles = false
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            energyProfiles = try decoder.decode([Int: EnergyProfile].self, from: data)
            AppLogger.info("✅ Loaded \(energyProfiles.count) energy profiles (singleton)", category: .energy)
        } catch {
            AppLogger.error("Error loading energy profiles: \(error)", category: .energy)
            energyProfiles = [:]
        }
        isLoadingEnergyProfiles = false
    }

    private func loadEnergyProfiles() {
        loadEnergyProfilesOnce()
    }

    private func saveEnergyProfiles() {
        // Capture the current profiles to avoid race conditions
        let profilesToSave = energyProfiles

        // Perform JSON encoding on a background queue to avoid blocking the main thread
        DispatchQueue.global(qos: .utility).async {
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(profilesToSave)

                // UserDefaults access must be on the main queue
                DispatchQueue.main.async {
                    UserDefaults.standard.set(data, forKey: self.energyProfilesKey)
                    AppLogger.debug("Saved \(profilesToSave.count) energy profiles", category: .energy)
                }
            } catch {
                DispatchQueue.main.async {
                    AppLogger.error("Error saving energy profiles: \(error)", category: .energy)
                }
            }
        }
    }

    private func loadActivityEnergyProfilesOnce() {
        guard !isLoadingActivityProfiles else {
            AppLogger.debug("ActivityEnergyProfiles already loading, skipping duplicate load", category: .energy)
            return
        }
        isLoadingActivityProfiles = true

        guard let data = UserDefaults.standard.data(forKey: activityEnergyProfilesKey) else {
            AppLogger.debug("No stored activity energy profiles found", category: .energy)
            isLoadingActivityProfiles = false
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            activityEnergyProfiles = try decoder.decode([FocusBlockType: [Int: EnergyProfile]].self, from: data)
            AppLogger.info("✅ Loaded activity profiles for \(activityEnergyProfiles.count) activity types (singleton)", category: .energy)
        } catch {
            AppLogger.error("Error loading activity energy profiles: \(error)", category: .energy)
            activityEnergyProfiles = [:]
        }
        isLoadingActivityProfiles = false
    }

    private func loadActivityEnergyProfiles() {
        loadActivityEnergyProfilesOnce()
    }

    private func saveActivityEnergyProfiles() {
        // Capture the current profiles to avoid race conditions
        let profilesToSave = activityEnergyProfiles

        // Perform JSON encoding on a background queue to avoid blocking the main thread
        DispatchQueue.global(qos: .utility).async {
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(profilesToSave)

                // UserDefaults access must be on the main queue
                DispatchQueue.main.async {
                    UserDefaults.standard.set(data, forKey: self.activityEnergyProfilesKey)
                    AppLogger.debug("Saved activity profiles for \(profilesToSave.count) activity types", category: .energy)
                }
            } catch {
                DispatchQueue.main.async {
                    AppLogger.error("Error saving activity energy profiles: \(error)", category: .energy)
                }
            }
        }
    }

    // MARK: - Feedback Submission

    /// Submit energy feedback for a focus block
    func submitEnergyFeedback(
        for blockId: UUID,
        energyLevel: Int,
        contextTags: [ContextTag],
        focusBlock: FocusBlock
    ) {
        let hour = Calendar.current.component(.hour, from: focusBlock.startTime)

        // Create comprehensive FeedbackDataPoint with all metadata
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: focusBlock.actualDuration ?? focusBlock.duration,
            contextTags: contextTags,
            performanceScore: nil,  // TODO: Add performance when collected
            source: .focusBlock
        )

        // Update general energy profile with full metadata
        updateEnergyProfile(for: hour, with: dataPoint)

        // Update activity-specific energy profile
        updateActivityEnergyProfile(for: focusBlock.type, hour: hour, dataPoint: dataPoint)

        AppLogger.info("Energy feedback processed: \(energyLevel)/5 for \(focusBlock.type.rawValue) at \(hour):00", category: .feedback)
    }

    /// Submit quick energy check-in (from QuickEnergyCheckSection)
    ///
    /// This method allows users to log their current energy without a focus block.
    /// Check-ins feed into the adaptive learning system with lower confidence weight.
    func submitQuickCheckIn(energyLevel: Int) {
        let hour = Calendar.current.component(.hour, from: Date())

        // Create FeedbackDataPoint for check-in
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,  // No duration for check-ins
            contextTags: [],
            performanceScore: nil,
            source: .quickCheckIn  // Mark as check-in
        )

        // Update energy profile (only general, not activity-specific)
        updateEnergyProfile(for: hour, with: dataPoint)

        // Log check-in
        AppLogger.info("Quick check-in submitted: \(energyLevel)/5 at \(hour):00", category: .feedback)
    }

    // MARK: - Energy Scoring (Convenience)

    /// Get TCM energy score for a specific hour
    /// - Parameters:
    ///   - hour: The hour of day (0-23)
    ///   - targetDate: Optional target date to get actual wake/bed times for that date. If nil, uses user preferences.
    func getTCMEnergyScore(for hour: Int, targetDate: Date? = nil, anchoringShift: Double = 0.0) -> Double {
        // TCM + Neuroscience: Energy pattern relative to wake time
        // Based on Huberman Lab research + TCM circadian principles
        // ✅ TIMEZONE FIX: Explicitly use current timezone
        let calendar = Calendar.current
        let timezone = TimeZone.current
        
        #if DEBUG
        if EnergyLogConfig.shared.logTimezoneDetails {
            AppLogger.debug("🌍 [TIMEZONE] getTCMEnergyScore - Timezone: \(timezone.identifier), UTC offset: \(timezone.secondsFromGMT() / 3600)h, Hour: \(hour), Target date: \(targetDate?.description ?? "nil")", category: .energy)
        }
        #endif
        
        // ✅ FIX: Use actual wake/bed times when available, fallback to user preferences
        let wakeTime: Date
        let sleepTime: Date
        
        if let targetDate = targetDate {
            // Try to get actual wake time for the target date
            let actualWakeTime = HealthKitManager.shared.getWakeTimeForDate(targetDate)
            wakeTime = actualWakeTime
            
            // Try to get actual bedtime from dailySleepData
            if let sleepRecord = HealthKitManager.shared.dailySleepData.first(where: {
                calendar.isDate($0.date, inSameDayAs: targetDate)
            }), let actualBedtime = sleepRecord.bedtime {
                sleepTime = actualBedtime
            } else if let manualEntry = ManualSleepManager.shared.getSleepEntry(for: targetDate) {
                sleepTime = manualEntry.bedtime
            } else {
                // Fallback to user preferences
                sleepTime = UserPreferencesManager.shared.sleepTime
            }
        } else {
            // No target date provided - use user preferences (backward compatibility)
            wakeTime = UserPreferencesManager.shared.wakeTime
            sleepTime = UserPreferencesManager.shared.sleepTime
        }
        
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        
        #if DEBUG
        if EnergyLogConfig.shared.logTimezoneDetails {
            AppLogger.debug("🌍 [TIMEZONE] getTCMEnergyScore - Wake hour: \(wakeHour), Sleep hour: \(sleepHour) in timezone \(timezone.identifier)", category: .energy)
        }
        #endif

        // Check if this hour is during sleep window
        if isHourDuringSleep(hour: hour, sleepHour: sleepHour, wakeHour: wakeHour) {
            return 0.0  // No active energy during sleep
        }

        // Calculate hours since waking
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Hybrid Borbély two-process + Jewett-Czeisler circadian model.
        // References: Borbély 1982, Dijk & Czeisler 1995, Jewett & Czeisler 1999
        let chronotype = EnergyAnalyticsManager.shared.circadianMetrics?.chronotype ?? .intermediate
        return calculateTwoProcessAlertness(hoursAfterWake: Double(hoursAfterWake), wakeHour: wakeHour, chronotype: chronotype, anchoringShift: anchoringShift)
    }

    /// Hybrid Borbély two-process + Jewett-Czeisler circadian alertness model.
    ///
    /// Energy(t) = Clamp₀.₅⁵·⁵ { C(t) + CAR(h) − 1.5·S(h) + offset }
    ///
    /// Process C — circadian drive (two independent harmonics):
    ///   C(t) = A₁·cos(ω(t−φ₁)) + A₂·cos(2ω(t−φ₂))
    ///   φ₁ = circadian alerting peak (~4 PM intermediate, chronotype-shifted)
    ///   φ₂ = wakeHour  →  second harmonic peaks at wake (+morning boost) and
    ///                      wake+12h (+second wind), troughs at wake+6h (−afternoon dip)
    ///
    /// Process CAR — Cortisol Awakening Response (morning pulse):
    ///   CAR(h) = β·h·exp(1 − h/τ)   peaks at h=τ ≈ 2h after wake
    ///
    /// Process S — homeostatic sleep pressure (adenosine rise):
    ///   S(h) = 1 − exp(−h/τ_s)      τ_s = 18h (Borbély standard)
    private func calculateTwoProcessAlertness(hoursAfterWake h: Double, wakeHour: Int, chronotype: Chronotype, anchoringShift: Double = 0.0) -> Double {
        let t   = Double(wakeHour) + h
        let ω   = 2.0 * Double.pi / 24.0

        // --- Process C: circadian alerting drive ---
        // φ₁: fundamental peaks at 4 PM for intermediate; shifts with chronotype.
        // anchoringShift pulls the peak earlier (positive value = earlier peak) to simulate
        // stronger circadian anchoring from optimal light/sleep habits.
        let φ1  = 16.0 + chronotype.circadianPhaseOffset - anchoringShift
        // φ₂: second harmonic locked to wake time — creates dip at h=6, wind at h=12
        let φ2  = Double(wakeHour) + chronotype.circadianPhaseOffset
        let C   = 1.40 * cos(ω * (t - φ1)) + 0.22 * cos(2.0 * ω * (t - φ2))

        // --- Process CAR: Cortisol Awakening Response ---
        // Gamma function h·exp(1−h/τ) peaks at h=τ, naturally zero at h=0
        let τCar = 2.0
        let β    = 1.40
        let CAR  = β * h * exp(1.0 - h / τCar)

        // --- Process S: homeostatic sleep pressure ---
        let S    = 1.0 - exp(-h / 18.0)

        let alertness = C + CAR - 1.5 * S + 3.27

        return min(5.5, max(0.5, alertness))
    }
    
    /// Returns the circadian peak hour (φ₁) for the current user.
    /// Intermediate = 16.0h (4 PM); owls later, larks earlier.
    func getCircadianPeakHour() -> Double {
        let chronotype = EnergyAnalyticsManager.shared.circadianMetrics?.chronotype ?? .intermediate
        return 16.0 + chronotype.circadianPhaseOffset
    }

    /// Homeostatic sleep pressure S(h) = 1 − exp(−h/18).
    /// S(0) = 0.0, S(12.5) ≈ 0.50, S(18) ≈ 0.63.
    func getSleepPressure(hoursAfterWake h: Double) -> Double {
        return 1.0 - exp(-h / 18.0)
    }

    /// Current chronotype for the user (defaults to intermediate).
    var currentChronotype: Chronotype {
        EnergyAnalyticsManager.shared.circadianMetrics?.chronotype ?? .intermediate
    }

    /// Check if an hour falls within the sleep window
    private func isHourDuringSleep(hour: Int, sleepHour: Int, wakeHour: Int) -> Bool {
        // Edge case: if sleep and wake hours are the same, no sleep window defined
        // Without this check, the else branch would mark ALL hours as sleep (bug fix)
        if sleepHour == wakeHour {
            return false
        }
        
        if sleepHour < wakeHour {
            // Sleep window doesn't cross midnight (e.g., sleep 22:00, wake 6:00)
            return hour >= sleepHour && hour < wakeHour
        } else {
            // Sleep window crosses midnight (e.g., sleep 23:00, wake 7:00)
            // Sleep hours: 23:00-23:59, 0:00-6:59
            return hour >= sleepHour || hour < wakeHour
        }
    }

    /// Get user activity energy score for a specific activity type and hour
    func getUserActivityEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double {
        // Try activity-specific user feedback (grows with more samples)
        if let activityProfile = activityEnergyProfiles[activityType]?[hour], activityProfile.samples > 0 {
            return applySleepModulation(to: activityProfile.avgReportedScore, hour: hour)
        }

        // Fall back to general energy profile if no activity-specific data
        if let generalProfile = energyProfiles[hour], generalProfile.samples > 0 {
            return applySleepModulation(to: generalProfile.avgReportedScore, hour: hour)
        }

        // Fall back to TCM baseline with sleep modulation
        let baseScore = getTCMEnergyScore(for: hour)
        return applySleepModulation(to: baseScore, hour: hour)
    }

    /// Apply sleep quality modulation to energy scores
    /// This integrates both HealthKit and manual sleep data into energy predictions
    private func applySleepModulation(to baseScore: Double, hour: Int) -> Double {
        let healthKitManager = HealthKitManager.shared
        let sleepManager = ManualSleepManager.shared

        // Get current sleep data (priority: HealthKit → Manual → None)
        var sleepDuration: TimeInterval = 0
        var sleepEfficiency: Double = 0.85 // Default efficiency
        var hasActualSleepData = false

        // Priority 1: HealthKit data
        if healthKitManager.lastNightSleep > 0 {
            sleepDuration = healthKitManager.lastNightSleep
            sleepEfficiency = healthKitManager.sleepEfficiency > 0 ? healthKitManager.sleepEfficiency : 0.85
            hasActualSleepData = true
            AppLogger.debug("[SLEEP_MODULATION] Using HealthKit sleep data: \(sleepDuration/3600)h", category: .energy)
        }
        // Priority 2: Manual entry
        else if let manualEntry = sleepManager.getLastNightSleep() {
            sleepDuration = manualEntry.sleepDuration
            sleepEfficiency = 0.85 // Assume good efficiency for manual entry
            hasActualSleepData = true
            AppLogger.debug("[SLEEP_MODULATION] Using manual sleep data: \(sleepDuration/3600)h", category: .energy)
        }

        // Apply sleep modulation only if we have actual sleep data
        guard hasActualSleepData else {
            return baseScore // No sleep data available, return unmodulated score
        }

        // Calculate sleep modulation factor
        let sleepHours = sleepDuration / 3600.0
        let idealSleep: Double = 8.0 // Ideal sleep duration in hours
        let minimumSleep: Double = 4.0 // Below this, significant energy impact

        var sleepFactor: Double = 1.0 // Neutral modulation

        // Sleep duration impact
        if sleepHours >= idealSleep {
            // Good sleep boosts energy slightly
            sleepFactor += min(0.15, (sleepHours - idealSleep) * 0.05)
        } else if sleepHours < minimumSleep {
            // Very poor sleep significantly reduces energy
            sleepFactor -= 0.5
        } else {
            // Linear scaling between minimum and ideal
            let sleepDeficit = idealSleep - sleepHours
            sleepFactor -= (sleepDeficit / idealSleep) * 0.3 // Max 30% reduction
        }

        // Sleep efficiency impact (only if we have efficiency data)
        if sleepEfficiency > 0 && sleepEfficiency < 1.0 {
            let efficiencyImpact = (sleepEfficiency - 0.75) * 0.2 // ±15% based on efficiency
            sleepFactor += efficiencyImpact
        }

        // Time-of-day specific modulation
        let hoursAfterWake = getHoursAfterWake(hour: hour)
        if sleepHours < 6.0 { // Poor sleep affects different times differently
            if hoursAfterWake < 4 {
                // Sleep debt hits harder in early hours after waking
                sleepFactor *= 0.9
            } else if hoursAfterWake > 12 {
                // Sleep debt compounds by evening
                sleepFactor *= 0.8
            }
        }

        // Clamp sleep factor to reasonable bounds
        sleepFactor = max(0.4, min(1.3, sleepFactor))

        let modulatedScore = baseScore * sleepFactor
        AppLogger.debug("[SLEEP_MODULATION] Hour \(hour): Base \(String(format: "%.1f", baseScore)) → \(String(format: "%.1f", modulatedScore)) (factor: \(String(format: "%.2f", sleepFactor)))", category: .energy)

        return max(0.5, min(5.0, modulatedScore)) // Clamp to valid energy range
    }

    /// Calculate hours after wake for time-of-day modulation
    private func getHoursAfterWake(hour: Int) -> Int {
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }
        return hoursAfterWake
    }

    // MARK: - Feedback History Access

    /// Get all feedback history from all energy profiles
    /// Used by context insights and pattern analysis
    func getAllFeedbackHistory() -> [FeedbackDataPoint] {
        var allFeedback: [FeedbackDataPoint] = []

        // Collect from general energy profiles
        for profile in energyProfiles.values {
            allFeedback.append(contentsOf: profile.feedbackHistory)
        }

        // Collect from activity-specific profiles
        for activityProfiles in activityEnergyProfiles.values {
            for profile in activityProfiles.values {
                allFeedback.append(contentsOf: profile.feedbackHistory)
            }
        }

        // Remove duplicates by ID and sort by timestamp
        let uniqueFeedback = Array(Set(allFeedback))
            .sorted { $0.timestamp > $1.timestamp }

        return uniqueFeedback
    }

    // MARK: - Morning & Evening Reflection Integration

    /// Submit morning reflection data to energy analytics
    func submitMorningReflection(_ morningData: MorningReflectionData) {
        let hour = Calendar.current.component(.hour, from: morningData.date)

        // Create FeedbackDataPoint from morning reflection
        let dataPoint = FeedbackDataPoint(
            timestamp: morningData.submittedAt,
            energyScore: morningData.currentEnergyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .morningReflection
        )

        // Update general energy profile with morning energy level
        updateEnergyProfile(for: hour, with: dataPoint)

        // Store morning reflection for cross-correlation analysis
        saveMorningReflection(morningData)

        AppLogger.info("Morning reflection integrated: Energy \(morningData.currentEnergyLevel)/5, Intention: \(morningData.energyIntention.rawValue)", category: .feedback)
    }

    /// Submit enhanced evening reflection data with daily summary metrics
    func submitEveningReflection(_ eveningData: EveningReflectionData) {
        let hour = Calendar.current.component(.hour, from: eveningData.date)

        // Create FeedbackDataPoint from evening reflection
        let dataPoint = FeedbackDataPoint(
            timestamp: eveningData.submittedAt,
            energyScore: eveningData.energyRating,
            duration: nil,
            contextTags: [],
            performanceScore: eveningData.accomplishedGoal ? 5 : 3, // Simple performance scoring
            source: .eveningReflection
        )

        // Update energy profile with evening energy
        updateEnergyProfile(for: hour, with: dataPoint)

        // Store evening reflection for pattern analysis
        saveEveningReflection(eveningData)

        AppLogger.info("Evening reflection integrated: Energy \(eveningData.energyRating)/5, Goal accomplished: \(eveningData.accomplishedGoal)", category: .feedback)
    }

    // MARK: - Reflection Data Persistence

    private func saveMorningReflection(_ data: MorningReflectionData) {
        let key = "morningReflections.v1"
        var reflections = loadMorningReflections()

        // Add new reflection (keep last 30 days)
        reflections.append(data)
        reflections = Array(reflections.suffix(30))

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encodedData = try encoder.encode(reflections)
            UserDefaults.standard.set(encodedData, forKey: key)
        } catch {
            AppLogger.error("Failed to save morning reflections: \(error)", category: .energy)
        }
    }

    private func saveEveningReflection(_ data: EveningReflectionData) {
        let key = "eveningReflections.v1"
        var reflections = loadEveningReflections()

        // Add new reflection (keep last 30 days)
        reflections.append(data)
        reflections = Array(reflections.suffix(30))

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encodedData = try encoder.encode(reflections)
            UserDefaults.standard.set(encodedData, forKey: key)
        } catch {
            AppLogger.error("Failed to save evening reflections: \(error)", category: .energy)
        }
    }

    private func loadMorningReflections() -> [MorningReflectionData] {
        let key = "morningReflections.v1"
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([MorningReflectionData].self, from: data)
        } catch {
            AppLogger.error("Failed to load morning reflections: \(error)", category: .energy)
            return []
        }
    }

    private func loadEveningReflections() -> [EveningReflectionData] {
        let key = "eveningReflections.v1"
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([EveningReflectionData].self, from: data)
        } catch {
            AppLogger.error("Failed to load evening reflections: \(error)", category: .energy)
            return []
        }
    }

    // MARK: - Reflection Data Access

    /// Get morning reflections for pattern analysis
    func getMorningReflections() -> [MorningReflectionData] {
        return loadMorningReflections()
    }

    /// Get evening reflections for pattern analysis
    func getEveningReflections() -> [EveningReflectionData] {
        return loadEveningReflections()
    }

    /// Get today's morning reflection if available
    func getTodayMorningReflection() -> MorningReflectionData? {
        let calendar = Calendar.current
        return getMorningReflections().first { reflection in
            calendar.isDate(reflection.date, inSameDayAs: Date())
        }
    }

    /// Get today's evening reflection if available
    func getTodayEveningReflection() -> EveningReflectionData? {
        let calendar = Calendar.current
        return getEveningReflections().first { reflection in
            calendar.isDate(reflection.date, inSameDayAs: Date())
        }
    }

    // MARK: - Debug / Reset

    /// Reset all energy profiles (for testing or simulator resets)
    /// WARNING: This will clear all user feedback data
    func resetAllProfiles() {
        energyProfiles = [:]
        activityEnergyProfiles = [:]
        UserDefaults.standard.removeObject(forKey: energyProfilesKey)
        UserDefaults.standard.removeObject(forKey: activityEnergyProfilesKey)
        UserDefaults.standard.removeObject(forKey: "morningReflections.v1")
        UserDefaults.standard.removeObject(forKey: "eveningReflections.v1")
        UserDefaults.standard.set(false, forKey: UserPreferencesManager.Keys.smartModeInitialized)
        AppLogger.info("All energy profiles and reflection data cleared", category: .energy)
    }
}
