import Foundation
import HealthKit
import SwiftUI

// MARK: - Persisted HealthKit Sleep Data
/// Lightweight storage for HealthKit sleep data (hours, quality, and wake times)
struct PersistedHealthKitSleepData: Codable {
    let date: Date
    let durationHours: Double
    let quality: String // "Excellent", "Good", "Fair", "Poor", "Very Poor"
    let wakeTime: Date? // Wake time if available
    let bedtime: Date? // Bedtime if available
    let efficiency: Double? // Sleep continuity (0...1), optional for backward compatibility
    let timestamp: Date // When this data was stored
    
    var dateKey: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

// MARK: - Daily Sleep Record Model
struct DailySleepRecord: Identifiable {
    let id = UUID()
    let date: Date
    let duration: TimeInterval
    let bedtime: Date?
    let wakeTime: Date?
    let efficiency: Double? // Sleep efficiency if available
    let deepSleepPercent: Double? // Fraction (0...1) for this day, nil if unavailable
    let remSleepPercent: Double? // Fraction (0...1) for this day, nil if unavailable
    let source: SleepDataSource

    enum SleepDataSource {
        case healthKit
        case manual
        case estimated
        case none
    }

    var durationHours: Double {
        return duration / 3600.0
    }
}

// MARK: - Daily Time in Daylight Record Model
struct DailyTimeInDaylight: Identifiable, Codable {
    let id = UUID()
    let date: Date
    let timeInDaylight: TimeInterval // Total seconds spent in daylight
    
    var hours: Double {
        return timeInDaylight / 3600.0
    }
    
    var minutes: Int {
        return Int(timeInDaylight / 60.0)
    }
}

// MARK: - HealthKit Manager
// Handles HealthKit integration, permissions, and health data access

class HealthKitManager: ObservableObject {
    static let shared = HealthKitManager()

    private let healthStore = HKHealthStore()
    
    /// Public accessor for healthStore (needed for onboarding preloader)
    var healthStoreAccess: HKHealthStore {
        return healthStore
    }

    @Published var isHealthKitAvailable = false
    @Published var authorizationStatus: HKAuthorizationStatus = .notDetermined

    // Last night's sleep data
    @Published var lastNightSleep: TimeInterval = 0
    @Published var lastNightActualSleep: TimeInterval = 0 // Actual sleep (excluding awake time)
    @Published var sleepQuality: String = "Unknown"
    @Published var sleepEfficiency: Double = 0.0 // Sleep efficiency (0.0 to 1.0): actualSleep / timeInBed
    @Published var lastNightBedtime: Date?
    @Published var todayWakeTime: Date? // Today's actual wake time from HealthKit
    @Published var sleepDebt: TimeInterval = 0
    @Published var deepSleepDuration: TimeInterval = 0 // Deep sleep last night (seconds); 0 = no stage data
    @Published var remSleepDuration: TimeInterval = 0  // REM sleep last night (seconds); 0 = no stage data

    /// Deep sleep as a fraction of total actual sleep.
    /// Returns 0.15 (neutral target) when no stage data is available (iOS 15 fallback).
    var deepSleepPercent: Double {
        guard deepSleepDuration > 0 else { return 0.15 }
        return deepSleepDuration / max(1, lastNightActualSleep)
    }

    /// REM sleep as a fraction of total actual sleep.
    /// Returns 0.20 (neutral target) when no stage data is available (iOS 15 fallback).
    var remSleepPercent: Double {
        guard remSleepDuration > 0 else { return 0.20 }
        return remSleepDuration / max(1, lastNightActualSleep)
    }

    // Internal storage for temporary calculation values (doesn't trigger view updates)
    private var _temporaryLastNightSleep: TimeInterval?
    private var _temporarySleepDebt: TimeInterval?

    // Exercise/Workout data
    @Published var hasRecentWorkout: Bool = false
    @Published var lastWorkoutDate: Date?
    @Published var todayExerciseDuration: TimeInterval = 0 // Total exercise duration today (resets daily)
    @Published var todayWorkoutStartTime: Date? // Today's earliest workout start time (for timeline visualization)
    @Published var todayWorkoutEndTime: Date? // Today's latest workout end time (for timeline visualization)

    // 7-day averages for comparison
    @Published var weekAverageSleep: TimeInterval = 0
    @Published var sleepTrend: SleepTrend = .neutral
    @Published var dailySleepData: [DailySleepRecord] = [] // New: Store daily sleep data for the past 7 days
    
    // Store HealthKit sleep samples for weekly statistics recalculation.
    // `actualSleepSamples` = asleep-only samples.
    // `allSleepCategorySamples` = asleep + inBed + awake samples.
    private var actualSleepSamples: [HKCategorySample] = []
    private var allSleepCategorySamples: [HKCategorySample] = []
    
    // Persisted HealthKit sleep data (hours and quality only)
    private var persistedHealthKitSleepData: [String: PersistedHealthKitSleepData] = [:] // [dateKey: data]
    private let persistedSleepDataKey = "persistedHealthKitSleepData.v1"
    private let persistedSleepDataMaxDays = 90 // Keep 90 days of persisted data
    
    // Persisted flag: true once we've confirmed HealthKit read access at least once
    private let healthKitAccessConfirmedKey = "healthKitAccessConfirmed.v1"

    // Anchored query for incremental sleep data updates
    private let sleepQueryAnchorKey = "sleepQueryAnchor.v1"
    private var sleepQueryAnchor: HKQueryAnchor? {
        get {
            guard let data = UserDefaults.standard.data(forKey: sleepQueryAnchorKey) else { return nil }
            return try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data)
        }
        set {
            if let anchor = newValue,
               let data = try? NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true) {
                UserDefaults.standard.set(data, forKey: sleepQueryAnchorKey)
            } else {
                UserDefaults.standard.removeObject(forKey: sleepQueryAnchorKey)
            }
        }
    }
    
    /// Check if sleep query has been completed (anchor exists)
    var hasSleepQueryAnchor: Bool {
        return sleepQueryAnchor != nil
    }
    
    /// Force trigger sleep data load (bypasses throttling)
    /// Used by onboarding preloader to ensure query is triggered
    func forceLoadSleepData() {
        AppLogger.info("[SLEEP_DATA] 🔄 Force loading sleep data (bypassing throttling)", category: .health)
        lastSleepDataSyncTime = nil
        lastHealthDataLoadTime = nil
        loadSleepData()
    }

    // HRV and recovery
    @Published var heartRateVariability: Double = 0
    @Published var morningHRV: Double = 0 // HRV from first hour after wake
    @Published var hrvBaseline: Double = 0 // 7-day average HRV
    @Published var recoveryScore: RecoveryScore = .unknown
    @Published var restingHeartRate: Double = 0

    // Time in Daylight (Apple Watch sensor data)
    @Published var timeInDaylightToday: TimeInterval = 0 // Total seconds spent in daylight today
    @Published var timeInDaylightThisWeek: [DailyTimeInDaylight] = [] // Daily records for the past 7 days

    // Health data loading throttling to prevent redundant expensive calls
    private var lastHealthDataLoadTime: Date?
    private let minimumHealthDataLoadInterval: TimeInterval = 60 // 1 minute between loads
    
    // Per-data-type sync tracking for incremental updates
    private var lastSleepDataSyncTime: Date?
    private var lastWorkoutDataSyncTime: Date?
    private var lastTimeInDaylightSyncTime: Date?
    private let minimumSleepSyncInterval: TimeInterval = 300 // 5 minutes between sleep syncs
    private let minimumWorkoutSyncInterval: TimeInterval = 180 // 3 minutes between workout syncs
    private let minimumTimeInDaylightSyncInterval: TimeInterval = 600 // 10 minutes between Time in Daylight syncs

    enum SleepTrend {
        case better, neutral, worse
    }

    enum RecoveryScore {
        case excellent, good, fair, poor, unknown

        var color: Color {
            switch self {
            case .excellent: return .green
            case .good: return Color.emeraldGreen
            case .fair: return .orange
            case .poor: return .red
            case .unknown: return .gray
            }
        }

        var description: String {
            switch self {
            case .excellent: return "Excellent Recovery"
            case .good: return "Good Recovery"
            case .fair: return "Fair Recovery"
            case .poor: return "Poor Recovery - Consider Rest"
            case .unknown: return "No Recovery Data"
            }
        }
    }

    private init() {
        isHealthKitAvailable = HKHealthStore.isHealthDataAvailable()
        AppLogger.info("[HEALTHKIT_MANAGER] 🚀 Initialized - HealthKit available: \(isHealthKitAvailable)", category: .health)

        #if targetEnvironment(simulator)
        AppLogger.info("[HEALTHKIT_MANAGER] 📱 Running in iOS Simulator - HealthKit limitations expected", category: .health)
        #endif

        // Load persisted HealthKit sleep data
        loadPersistedHealthKitSleepData()

        // Check initial authorization status
        if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            let initialStatus = healthStore.authorizationStatus(for: sleepType)
            self.authorizationStatus = initialStatus
            AppLogger.info("[HEALTHKIT_MANAGER] 🔑 Initial authorization status: \(initialStatus.rawValue)", category: .health)

            // DISABLED: Unauthorized HealthKit data loading during initialization
            // Phase 1 Security: Automatic data loading constitutes unauthorized access
            // HealthKit data should only be loaded when user explicitly grants permission
            // through authorized entry points (onboarding or profile settings)
            #if DEBUG
            AppLogger.debug("[HEALTHKIT_MANAGER] ⏸️ Skipping unauthorized data loading during init", category: .health)
            #endif
        } else {
            AppLogger.error("[HEALTHKIT_MANAGER] ❌ Failed to create sleep analysis type during init", category: .health)
        }
    }

    // Check if we have today's actual wake time
    var hasTodaysWakeTime: Bool {
        guard let wakeTime = todayWakeTime else { return false }
        return Calendar.current.isDateInToday(wakeTime)
    }

    // Get effective wake time (HealthKit override or manual preference)
    func getEffectiveWakeTime() -> Date {
        if hasTodaysWakeTime, let actualWakeTime = todayWakeTime {
            return actualWakeTime
        }
        return UserPreferencesManager.shared.wakeTime
    }
    
    /// Get wake time for a specific date with priority: HealthKit → Manual → User Preferences
    /// For today: Uses todayWakeTime (already set by statistics methods) or dailySleepData
    /// For historical dates: Uses dailySleepData (last 7 days) or manual entries
    /// For future dates: Uses user preferences
    /// - Parameter date: The date to get wake time for
    /// - Returns: The wake time for that date, aligned to the date's day
    func getWakeTimeForDate(_ date: Date) -> Date {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // Check if target date is today
        let isToday = calendar.isDate(dayStart, inSameDayAs: today)
        
        if isToday {
            // TODAY: Use today's actual wake time (affects all hours in the same day)
            // Priority 1: Manual entry — user explicitly overrode this night's data
            if let manualEntry = ManualSleepManager.shared.getLastNightSleep(for: date) {
                #if DEBUG
                AppLogger.info("[WAKE_TIME] ✅ Using manual entry (getLastNightSleep): \(DateFormatterCache.shortTime.string(from: manualEntry.wakeTime))", category: .health)
                #endif
                return manualEntry.wakeTime
            }
            if let manualEntry = ManualSleepManager.shared.getSleepEntry(for: dayStart) {
                #if DEBUG
                AppLogger.info("[WAKE_TIME] ✅ Using manual entry (getSleepEntry): \(DateFormatterCache.shortTime.string(from: manualEntry.wakeTime))", category: .health)
                #endif
                return manualEntry.wakeTime
            }

            // Priority 2: HealthKit data from dailySleepData
            if let todayRecord = dailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) }),
               let wakeTime = todayRecord.wakeTime {
                #if DEBUG
                AppLogger.info("[WAKE_TIME] ✅ Using HealthKit wake time: \(DateFormatterCache.shortTime.string(from: wakeTime)) (source: \(todayRecord.source))", category: .health)
                #endif
                return wakeTime
            }
            
            // ✅ NEW: Priority 2.5: Check yesterday's sleep data if we're before typical wake time
            // This handles early morning calculations (e.g., 6:33 AM) when sleep ended early (e.g., 4:11 AM)
            // Sleep that ends early morning might be stored with yesterday's date, so we need to check yesterday's data
            let typicalWakeTime = UserPreferencesManager.shared.wakeTime
            let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                      minute: calendar.component(.minute, from: typicalWakeTime),
                                                      second: 0,
                                                      of: today) ?? typicalWakeTime
            let isBeforeTypicalWake = now < typicalWakeTimeToday
            
            if isBeforeTypicalWake {
                // ✅ FIX: First check todayWakeTime (might be set even if record not in dailySleepData yet)
                // This is the most reliable source for early morning calculations
                if hasTodaysWakeTime, let actualWakeTime = todayWakeTime,
                   calendar.isDateInToday(actualWakeTime) {
                    #if DEBUG
                    AppLogger.info("[WAKE_TIME] ✅ Using todayWakeTime for early morning: \(DateFormatterCache.shortTime.string(from: actualWakeTime))", category: .health)
                    #endif
                    return actualWakeTime
                }
                
                // ✅ FIX: Check all records (yesterday and today) for a wake time that's today
                // This handles cases where sleep ended early morning (e.g., 4:11 AM today)
                // but the record might be stored with either yesterday's or today's date
                for record in dailySleepData {
                    // Check if this record has a wake time that's today (early morning wake)
                    if let recordWakeTime = record.wakeTime,
                       calendar.isDateInToday(recordWakeTime) {
                        // Found a wake time from today - use it
                        #if DEBUG
                        AppLogger.info("[WAKE_TIME] ✅ Using sleep data wake time for early morning: \(DateFormatterCache.shortTime.string(from: recordWakeTime)) (from record dated \(DateFormatterCache.shortDate.string(from: record.date)))", category: .health)
                        #endif
                        return recordWakeTime
                    }
                }
                
                // Check all manual entries for a wake time that's today
                // Check yesterday's manual entry
                if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                   let yesterdayManual = ManualSleepManager.shared.getSleepEntry(for: yesterday),
                   calendar.isDateInToday(yesterdayManual.wakeTime) {
                    #if DEBUG
                    AppLogger.info("[WAKE_TIME] ✅ Using yesterday's manual wake time for early morning: \(DateFormatterCache.shortTime.string(from: yesterdayManual.wakeTime))", category: .health)
                    #endif
                    return yesterdayManual.wakeTime
                }
                
                // Check today's manual entry (in case it exists but wasn't found earlier)
                if let todayManual = ManualSleepManager.shared.getSleepEntry(for: dayStart),
                   calendar.isDateInToday(todayManual.wakeTime) {
                    #if DEBUG
                    AppLogger.info("[WAKE_TIME] ✅ Using today's manual wake time for early morning: \(DateFormatterCache.shortTime.string(from: todayManual.wakeTime))", category: .health)
                    #endif
                    return todayManual.wakeTime
                }
            }
            
            // Priority 3: todayWakeTime (fallback - might be from previous calculation)
            // Only use if we don't have data in dailySleepData or manual entry
            if hasTodaysWakeTime, let actualWakeTime = todayWakeTime {
                #if DEBUG
                AppLogger.info("[WAKE_TIME] ⚠️ Using todayWakeTime fallback: \(DateFormatterCache.shortTime.string(from: actualWakeTime))", category: .health)
                #endif
                return actualWakeTime
            }
            
            // Priority 4: User preferences (fallback)
            let userWakeTime = UserPreferencesManager.shared.wakeTime
            let wakeHour = calendar.component(.hour, from: userWakeTime)
            let wakeMinute = calendar.component(.minute, from: userWakeTime)
            let fallbackWakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: dayStart) ?? userWakeTime
            #if DEBUG
            AppLogger.info("[WAKE_TIME] ⚠️ Using user preference fallback: \(DateFormatterCache.shortTime.string(from: fallbackWakeTime))", category: .health)
            #endif
            return fallbackWakeTime
        } else {
            // HISTORICAL or FUTURE DATE: Get wake time for that specific date
            // Priority 1: HealthKit data from dailySleepData (last 7 days)
            if let record = dailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: dayStart) }),
               let wakeTime = record.wakeTime {
                return wakeTime
            }
            
            // Priority 2: Manual entry for that date
            if let manualEntry = ManualSleepManager.shared.getSleepEntry(for: dayStart) {
                return manualEntry.wakeTime
            }
            
            // Priority 3: User preferences (fallback for historical/future dates)
            let userWakeTime = UserPreferencesManager.shared.wakeTime
            let wakeHour = calendar.component(.hour, from: userWakeTime)
            let wakeMinute = calendar.component(.minute, from: userWakeTime)
            return calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: dayStart) ?? userWakeTime
        }
    }

    // Calculate sleep debt in hours (for UI display)
    var sleepDebtHours: Double {
        // Use temporary value if set, otherwise use published value
        if let temp = _temporarySleepDebt {
            return temp / AppConstants.Duration.oneHour
        }
        return sleepDebt / AppConstants.Duration.oneHour
    }
    
    /// Get last night's sleep for calculations (uses temporary value if set)
    var calculationLastNightSleep: TimeInterval {
        return _temporaryLastNightSleep ?? lastNightSleep
    }
    
    /// Temporarily set sleep values for calculation purposes without triggering view updates
    /// This is used for scenario calculations where we need to test different sleep values
    /// The temporary values are stored in non-published properties to avoid SwiftUI view update errors
    /// - Parameters:
    ///   - lastNightSleep: Temporary sleep duration value
    ///   - sleepDebt: Temporary sleep debt value
    ///   - closure: Code block to execute with temporary values
    /// - Returns: Result of the closure execution
    func withTemporarySleepValues<T>(
        lastNightSleep: TimeInterval? = nil,
        sleepDebt: TimeInterval? = nil,
        execute closure: () throws -> T
    ) rethrows -> T {
        // Store original temporary values
        let originalTempSleep = _temporaryLastNightSleep
        let originalTempDebt = _temporarySleepDebt
        
        // Set temporary values (non-published, won't trigger view updates)
        _temporaryLastNightSleep = lastNightSleep
        _temporarySleepDebt = sleepDebt
        
        // Execute closure
        defer {
            // Restore original temporary values
            _temporaryLastNightSleep = originalTempSleep
            _temporarySleepDebt = originalTempDebt
        }
        
        return try closure()
    }
    
    /// Check if user has exercised (workout) in the last 24 hours
    /// - Returns: True if workout found within last 24 hours
    /// - Note: Uses cached data from loadWorkoutData() for performance
    func hasWorkoutInLast24Hours() -> Bool {
        guard isHealthKitAvailable else { return false }

        // First check cached data (faster, updated during health data refresh)
        if let lastWorkoutDate = lastWorkoutDate {
            let twentyFourHoursAgo = Date().addingTimeInterval(-24 * 3600)
            let hasCachedWorkout = lastWorkoutDate > twentyFourHoursAgo
            return hasCachedWorkout
        }

        // Fallback to live query only if no cached data available

        let workoutType = HKObjectType.workoutType()
        let authorizationStatus = healthStore.authorizationStatus(for: workoutType)

        // For read-only access, check if status allows reading
        guard authorizationStatus != .notDetermined && authorizationStatus != .sharingDenied else {
            return false
        }

        let now = Date()
        let yesterday = now.addingTimeInterval(-24 * 3600)
        let predicate = HKQuery.predicateForSamples(withStart: yesterday, end: now, options: .strictStartDate)

        let semaphore = DispatchSemaphore(value: 0)
        var hasWorkout = false

        let query = HKSampleQuery(sampleType: workoutType, predicate: predicate, limit: 1, sortDescriptors: nil) { _, samples, error in
            if let error = error {
                AppLogger.error("[WORKOUT_CHECK] Error querying workouts: \(error)", category: .health)
                semaphore.signal()
                return
            }

            hasWorkout = (samples?.count ?? 0) > 0
            if hasWorkout {
                AppLogger.info("[WORKOUT_CHECK] Found workout in last 24 hours", category: .health)
            }
            semaphore.signal()
        }

        healthStore.execute(query)
        semaphore.wait()

        return hasWorkout
    }
    
    /// Execute a HealthKit query
    /// - Parameter query: The HKQuery to execute
    /// This method allows external services to execute HealthKit queries using the manager's healthStore
    func executeQuery(_ query: HKQuery) {
        healthStore.execute(query)
    }
    
    /// Check authorization status for a specific HealthKit type
    /// - Parameter type: The HKObjectType to check authorization for
    /// - Returns: The current authorization status
    func authorizationStatus(for type: HKObjectType) -> HKAuthorizationStatus {
        return healthStore.authorizationStatus(for: type)
    }

    func requestHealthKitPermissions() {
        AppLogger.info("[HEALTHKIT_PERMISSION] 🔐 Starting HealthKit permission request", category: .health)

        guard isHealthKitAvailable else {
            AppLogger.error("[HEALTHKIT_PERMISSION] ❌ HealthKit is not available on this device", category: .health)
            return
        }

        AppLogger.info("[HEALTHKIT_PERMISSION] ✅ HealthKit is available", category: .health)

        guard let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
              let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
              let stepCount = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            AppLogger.error("[HEALTHKIT_PERMISSION] ❌ Failed to create HealthKit object types", category: .health)
            return
        }

        AppLogger.info("[HEALTHKIT_PERMISSION] ✅ All HealthKit object types created successfully", category: .health)

        let workoutType = HKObjectType.workoutType()
        
        // Time in Daylight (available on iOS 17+ with Apple Watch)
        var timeInDaylight: HKQuantityType? = nil
        if #available(iOS 17.0, *) {
            timeInDaylight = HKQuantityType.quantityType(forIdentifier: .timeInDaylight)
            if timeInDaylight != nil {
                AppLogger.info("[HEALTHKIT_PERMISSION] ✅ Time in Daylight type available", category: .health)
            } else {
                AppLogger.info("[HEALTHKIT_PERMISSION] ⚠️ Time in Daylight type not available (may require Apple Watch)", category: .health)
            }
        }
        
        // Check current status before requesting
        let currentSleepStatus = healthStore.authorizationStatus(for: sleepAnalysis)
        let currentHRVStatus = healthStore.authorizationStatus(for: heartRateVariability)
        let currentRestingHRStatus = healthStore.authorizationStatus(for: restingHeartRate)
        let currentHeartRateStatus = healthStore.authorizationStatus(for: heartRate)
        let currentEnergyStatus = healthStore.authorizationStatus(for: activeEnergyBurned)
        let currentWorkoutStatus = healthStore.authorizationStatus(for: workoutType)
        let currentStepStatus = healthStore.authorizationStatus(for: stepCount)
        let currentTimeInDaylightStatus = timeInDaylight != nil ? healthStore.authorizationStatus(for: timeInDaylight!) : .notDetermined

        AppLogger.info("[HEALTHKIT_PERMISSION] 📊 Current status - Sleep: \(currentSleepStatus.rawValue), HRV: \(currentHRVStatus.rawValue), RestingHR: \(currentRestingHRStatus.rawValue), HeartRate: \(currentHeartRateStatus.rawValue), Energy: \(currentEnergyStatus.rawValue), Workout: \(currentWorkoutStatus.rawValue), StepCount: \(currentStepStatus.rawValue), TimeInDaylight: \(currentTimeInDaylightStatus.rawValue)", category: .health)

        var typesToRead: Set<HKObjectType> = [
            sleepAnalysis,
            heartRateVariability,
            restingHeartRate,
            heartRate,
            activeEnergyBurned,
            workoutType,
            stepCount
        ]
        
        // Add Time in Daylight if available
        if let timeInDaylightType = timeInDaylight {
            typesToRead.insert(timeInDaylightType)
        }

        AppLogger.info("[HEALTHKIT_PERMISSION] 🚀 Requesting authorization for \(typesToRead.count) data types", category: .health)

        healthStore.requestAuthorization(toShare: [], read: typesToRead) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self = self else { return }

                AppLogger.info("[HEALTHKIT_PERMISSION] 📥 Authorization callback received - success: \(success)", category: .health)

                if let error = error {
                    AppLogger.error("[HEALTHKIT_PERMISSION] ❌ Authorization error: \(error.localizedDescription)", category: .health)
                }

                // Always check actual authorization status after request
                let newSleepStatus = self.healthStore.authorizationStatus(for: sleepAnalysis)
                let newHRVStatus = self.healthStore.authorizationStatus(for: heartRateVariability)
                let newRestingHRStatus = self.healthStore.authorizationStatus(for: restingHeartRate)
                let newEnergyStatus = self.healthStore.authorizationStatus(for: activeEnergyBurned)
                let newStepStatus = self.healthStore.authorizationStatus(for: stepCount)
                let newTimeInDaylightStatus = timeInDaylight != nil ? self.healthStore.authorizationStatus(for: timeInDaylight!) : .notDetermined

                AppLogger.info("[HEALTHKIT_PERMISSION] 📊 New status - Sleep: \(newSleepStatus.rawValue), HRV: \(newHRVStatus.rawValue), RestingHR: \(newRestingHRStatus.rawValue), Energy: \(newEnergyStatus.rawValue), StepCount: \(newStepStatus.rawValue), TimeInDaylight: \(newTimeInDaylightStatus.rawValue)", category: .health)

                self.authorizationStatus = newSleepStatus

                // iOS 18 permission handling - test actual data access regardless of reported status
                self.testActualDataAccess(for: sleepAnalysis) { actuallyAuthorized in
                    if actuallyAuthorized {
                        AppLogger.success("[HEALTHKIT_PERMISSION] ✅ Sleep data access confirmed through actual query test!", category: .health)
                        self.loadHealthData()

                        // Sync with PermissionManagerV2
                        PermissionManagerV2.shared.healthKitState = .granted
                        PermissionManagerV2.shared.healthKitEnabled = true
                    } else {
                        let statusMessage = self.authStatusString(newSleepStatus)
                        AppLogger.warning("[HEALTHKIT_PERMISSION] ⚠️ Sleep data access denied - Status: \(statusMessage), Actual access: false", category: .health)

                        if newSleepStatus == .sharingDenied {
                            AppLogger.info("[HEALTHKIT_PERMISSION] 💡 To enable: Open iOS Settings > Health > Data Access & Devices > CircadianOptimizer > Turn on Sleep Analysis", category: .health)
                        }

                        // Sync with PermissionManagerV2
                        PermissionManagerV2.shared.healthKitState = .denied
                    }
                }
            }
        }
    }

    // Test actual data access to work around iOS 18 authorization status issues
    private func testActualDataAccess(for sampleType: HKObjectType, completion: @escaping (Bool) -> Void) {
        AppLogger.info("[HEALTHKIT_ACCESS_TEST] 🧪 Testing actual data access for \(sampleType.identifier)", category: .health)

        guard let sleepType = sampleType as? HKCategoryType else {
            AppLogger.error("[HEALTHKIT_ACCESS_TEST] ❌ Invalid sample type for sleep analysis", category: .health)
            completion(false)
            return
        }

        let now = Date()
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: now) ?? now
        let predicate = HKQuery.predicateForSamples(withStart: sevenDaysAgo, end: now, options: .strictStartDate)

        let query = HKSampleQuery(
            sampleType: sleepType,
            predicate: predicate,
            limit: 1, // Just need to know if we can access any data
            sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
        ) { query, samples, error in

            DispatchQueue.main.async {
                if let error = error {
                    AppLogger.error("[HEALTHKIT_ACCESS_TEST] ❌ Access test failed with error: \(error.localizedDescription)", category: .health)
                    completion(false)
                    return
                }

                // If we get here without error, we have access (even if no samples exist)
                AppLogger.success("[HEALTHKIT_ACCESS_TEST] ✅ Access test successful - found \(samples?.count ?? 0) samples", category: .health)
                completion(true)
            }
        }

        healthStore.execute(query)
    }

    // Simple permission request for onboarding - ensures iOS dialog appears
    func requestHealthKitPermissionsForOnboarding() {
        AppLogger.info("[HEALTHKIT_ONBOARDING] 🔐 Starting onboarding HealthKit permission request", category: .health)

        guard isHealthKitAvailable else {
            AppLogger.error("[HEALTHKIT_ONBOARDING] ❌ HealthKit is not available on this device", category: .health)
            return
        }

        guard let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
              let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
              let stepCount = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            AppLogger.error("[HEALTHKIT_ONBOARDING] ❌ Failed to create HealthKit object types", category: .health)
            return
        }

        let workoutType = HKObjectType.workoutType()

        let typesToRead: Set<HKObjectType> = [
            sleepAnalysis,
            heartRateVariability,
            restingHeartRate,
            heartRate,
            activeEnergyBurned,
            workoutType,
            stepCount
        ]

        AppLogger.info("[HEALTHKIT_ONBOARDING] 🚀 Requesting authorization for \(typesToRead.count) data types", category: .health)

        // Simple request without complex logic - just request permissions
        healthStore.requestAuthorization(toShare: [], read: typesToRead) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self = self else { return }

                AppLogger.info("[HEALTHKIT_ONBOARDING] 📥 Authorization callback received - success: \(success)", category: .health)

                if let error = error {
                    AppLogger.error("[HEALTHKIT_ONBOARDING] ❌ Authorization error: \(error.localizedDescription)", category: .health)
                }

                // Check actual authorization status after request
                let newSleepStatus = self.healthStore.authorizationStatus(for: sleepAnalysis)
                let newWorkoutStatus = self.healthStore.authorizationStatus(for: workoutType)
                AppLogger.info("[HEALTHKIT_ONBOARDING] 📊 New permission status - Sleep: \(newSleepStatus.rawValue), Workout: \(newWorkoutStatus.rawValue)", category: .health)

                self.authorizationStatus = newSleepStatus

                // Always test actual data access to determine real permission status
                self.testActualDataAccess(for: sleepAnalysis) { actuallyAuthorized in
                    if actuallyAuthorized {
                        AppLogger.success("[HEALTHKIT_ONBOARDING] ✅ Onboarding permission successful!", category: .health)
                        
                        // ✅ On first install, force immediate sleep data sync (bypass throttling)
                        // This ensures users see their sleep data right away without needing to tap Sleep FAB
                        AppLogger.info("[HEALTHKIT_ONBOARDING] 🚀 First install detected - forcing immediate sleep data sync", category: .health)
                        
                        // Reset ALL throttles to ensure sync actually runs
                        self.lastSleepDataSyncTime = nil 
                        self.lastHealthDataLoadTime = nil // ✅ ALSO reset main throttle so loadHealthData() doesn't return early
                        
                        self.loadHealthData()

                        // Sync with PermissionManagerV2
                        PermissionManagerV2.shared.healthKitState = .granted
                        PermissionManagerV2.shared.healthKitEnabled = true
                    } else {
                        AppLogger.warning("[HEALTHKIT_ONBOARDING] ⚠️ Onboarding permission not yet granted", category: .health)
                        // Sync with PermissionManagerV2
                        PermissionManagerV2.shared.healthKitState = .denied
                    }
                }
            }
        }
    }

    // Alternative permission request method for iOS 18+ issues
    func requestHealthKitPermissionsAlternative() async {
        AppLogger.info("[HEALTHKIT_ALT] 🔄 Starting alternative HealthKit permission request", category: .health)

        guard isHealthKitAvailable else {
            AppLogger.error("[HEALTHKIT_ALT] ❌ HealthKit is not available on this device", category: .health)
            return
        }

        guard let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            AppLogger.error("[HEALTHKIT_ALT] ❌ Failed to create sleep analysis type", category: .health)
            return
        }

        await MainActor.run {
            AppLogger.info("[HEALTHKIT_ALT] 🧹 Starting fresh permission request", category: .health)

            // Request permissions using continuation-based approach
            let typesToRead: Set<HKObjectType> = [sleepAnalysis]

            self.healthStore.requestAuthorization(toShare: [], read: typesToRead) { [weak self] success, error in
                DispatchQueue.main.async {
                    guard let self = self else { return }

                    AppLogger.info("[HEALTHKIT_ALT] 📥 Alternative authorization callback - success: \(success)", category: .health)

                    if let error = error {
                        AppLogger.error("[HEALTHKIT_ALT] ❌ Alternative authorization error: \(error.localizedDescription)", category: .health)
                    }

                    let status = self.healthStore.authorizationStatus(for: sleepAnalysis)
                    AppLogger.info("[HEALTHKIT_ALT] 📊 Alternative permission status: \(status.rawValue)", category: .health)

                    self.authorizationStatus = status

                    // Always test actual access regardless of reported status
                    self.testActualDataAccess(for: sleepAnalysis) { actuallyAuthorized in
                        if actuallyAuthorized {
                            AppLogger.success("[HEALTHKIT_ALT] ✅ Alternative method succeeded!", category: .health)
                            self.loadHealthData()
                            PermissionManagerV2.shared.healthKitState = .granted
                            PermissionManagerV2.shared.healthKitEnabled = true
                        } else {
                            AppLogger.warning("[HEALTHKIT_ALT] ⚠️ Alternative method failed", category: .health)
                            PermissionManagerV2.shared.healthKitState = .denied
                        }
                    }
                }
            }
        }
    }

    private func authStatusString(_ status: HKAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "Not Determined"
        case .sharingDenied: return "Denied"
        case .sharingAuthorized: return "Authorized"
        @unknown default: return "Unknown (\(status.rawValue))"
        }
    }

    func loadDataIfAuthorized() {
        if authorizationStatus == .sharingAuthorized {
            loadHealthData()
        }
    }

    // Manual refresh method for debugging/testing
    func forceRefresh() {
        AppLogger.info("[HEALTHKIT_MANAGER] 🔄 Force refresh requested", category: .health)

        // Reset all values
        DispatchQueue.main.async {
            self.lastNightSleep = 0
            self.lastNightActualSleep = 0
            self.sleepQuality = "Loading..."
            self.sleepDebt = 0
            self.lastNightBedtime = nil
            self.todayWakeTime = nil
            self.heartRateVariability = 0
            self.morningHRV = 0
            self.restingHeartRate = 0
        }

        // Check authorization and load data
        if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            let currentStatus = healthStore.authorizationStatus(for: sleepType)
            authorizationStatus = currentStatus
            AppLogger.info("[HEALTHKIT_MANAGER] 🔑 Current auth status: \(currentStatus.rawValue)", category: .health)

            if currentStatus == .sharingAuthorized {
                loadHealthData()
            } else {
                AppLogger.warning("[HEALTHKIT_MANAGER] ⚠️ Not authorized for sleep data", category: .health)
            }
        }
    }

    func loadHealthData() {
        // Load health data (debug logging removed for cleaner logs)

        // Prevent redundant health data loading during startup/app lifecycle events
        let now = Date()
        if let lastTime = lastHealthDataLoadTime, now.timeIntervalSince(lastTime) < minimumHealthDataLoadInterval {
            #if DEBUG
            AppLogger.debug("🚫 [HEALTHKIT_MANAGER] Skipping health data load - last loaded \(Int(now.timeIntervalSince(lastTime)))s ago (minimum: \(Int(minimumHealthDataLoadInterval))s)", category: .health)
            #endif
            return
        }
        lastHealthDataLoadTime = now

        AppLogger.info("[HEALTHKIT_MANAGER] 🔄 Starting comprehensive health data load", category: .health)
        AppLogger.info("[HEALTHKIT_MANAGER] Authorization Status: \(authorizationStatus.rawValue)", category: .health)

        loadSleepData()
        loadWeekAverageSleep()
        loadMorningHRV()
        loadHRVBaseline()
        loadRestingHeartRate()
        loadWorkoutData()
        loadTimeInDaylight()

        AppLogger.info("[HEALTHKIT_MANAGER] ✅ Health data load sequence initiated", category: .health)
    }

    /// Force health data reload (reduces throttling but maintains performance protection)
    /// Use this when health data truly needs to be refreshed (e.g., permission changes)
    func forceLoadHealthData() {
        // Still enforce minimal throttling to prevent excessive loads during startup
        let now = Date()
        if let lastTime = lastHealthDataLoadTime, now.timeIntervalSince(lastTime) < 10 { // 10 second minimum
            #if DEBUG
            AppLogger.debug("🚫 [HEALTHKIT_MANAGER] Force load throttled - last loaded \(Int(now.timeIntervalSince(lastTime)))s ago (minimum: 10s)", category: .health)
            #endif
            return
        }

        #if DEBUG
        AppLogger.debug("🔄 [HEALTHKIT_MANAGER] Forcing health data reload (reduced throttle)", category: .health)
        #endif
        lastHealthDataLoadTime = now
        loadHealthData()
    }
    
    /// Immediately update sleep data from manual entry (bypasses HealthKit query)
    /// Called when user manually enters sleep data to ensure instant UI update
    func updateSleepDataFromManualEntry() {
        AppLogger.info("[MANUAL_SLEEP_UPDATE] 🔄 Immediately updating sleep data from manual entry", category: .health)

        // Ensure we're on main thread for immediate UI update
        if Thread.isMainThread {
            updateSleepDataFromManualEntrySync()
            triggerAnalyticsRefresh()
        } else {
            DispatchQueue.main.sync {
                updateSleepDataFromManualEntrySync()
                triggerAnalyticsRefresh()
            }
        }
        
        // ✅ FIX: Invalidate all energy caches since sleep affects all hours
        AppLogger.info("😴 [ENERGY_CACHE] Sleep data updated → Invalidating ALL energy caches (affects all hours)", category: .energy)
        Task { @MainActor in
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: self
            )
            // ✅ PHASE 3: Invalidate only Scientific energy caches (mitochondrial system no longer used)
            energyScoringEngine.invalidateAllCaches() // Sleep affects all hours
            PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
            AppLogger.debug("🔄 [ENERGY_CACHE] Invalidated Scientific energy caches after sleep data update", category: .energy)
        }
    }

    /// Trigger analytics refresh after sleep data update
    /// This ensures insights immediately reflect new manual sleep data
    private func triggerAnalyticsRefresh() {
        // Create notification to trigger analytics refresh
        NotificationCenter.default.post(
            name: Notification.Name("SleepDataUpdated"),
            object: nil,
            userInfo: ["source": "manual"]
        )

        AppLogger.info("[MANUAL_SLEEP_UPDATE] 🔄 Triggered analytics refresh after manual sleep entry", category: .health)
    }
    
    /// Synchronous version of manual sleep data update (must be called on main thread)
    private func updateSleepDataFromManualEntrySync() {
        let calendar = Calendar.current
        let now = Date()
        let sleepManager = ManualSleepManager.shared
        
        // Priority 2: Check for manual sleep entry
        if let manualEntry = sleepManager.getLastNightSleep(for: now) {
            let sleepDuration = manualEntry.sleepDuration
            let targetSleep = AppConstants.Sleep.targetHours
            let sleepDebt = max(0, targetSleep - sleepDuration)
            
            // Determine sleep quality based on manual entry
            let hoursSlept = sleepDuration / AppConstants.Duration.oneHour
            let sleepQuality: String
            if hoursSlept >= 8.0 {
                sleepQuality = "Good (manual)"
            } else if hoursSlept >= 7.0 {
                sleepQuality = "Fair (manual)"
            } else if hoursSlept >= 6.0 {
                sleepQuality = "Fair (manual)"
            } else if hoursSlept >= 4.0 {
                sleepQuality = "Poor (manual)"
            } else {
                sleepQuality = "Very Poor (manual)"
            }
            
            // Update properties immediately on main thread
            self.lastNightSleep = sleepDuration
            self.lastNightActualSleep = sleepDuration
            self.sleepQuality = sleepQuality
            self.sleepDebt = sleepDebt
            self.lastNightBedtime = manualEntry.bedtime
            self.todayWakeTime = manualEntry.wakeTime
            self.sleepEfficiency = 0.85
            
            // Force UI update
            self.objectWillChange.send()
            
            AppLogger.info("[MANUAL_SLEEP_UPDATE] ✅ Updated from manual entry: \(String(format: "%.1f", hoursSlept))h sleep, debt: \(String(format: "%.1f", sleepDebt/3600))h", category: .health)
            
            // Recalculate weekly statistics to include the new manual entry
            recalculateWeeklySleepStatistics()
            return
        }
        
        // ✅ FIX: If no manual entry found, check if HealthKit data exists before falling back
        // Don't overwrite HealthKit data with estimated data
        // Only set "No data" if there's truly no data (no HealthKit, no manual)
        // Check if we have HealthKit data for today in dailySleepData
        let today = calendar.startOfDay(for: now)
        let hasHealthKitDataForToday = dailySleepData.contains { record in
            calendar.isDate(record.date, inSameDayAs: today) && record.source == .healthKit && record.duration > 0
        }
        
        if hasHealthKitDataForToday {
            // HealthKit data exists - don't overwrite it with estimated data
            // The data should already be set by recalculateWeeklySleepStatistics()
            AppLogger.info("[MANUAL_SLEEP_UPDATE] ✅ HealthKit data exists for today - not overwriting with estimated data", category: .health)
            return
        }
        
        // No HealthKit data and no manual entry - show "No data" instead of estimated
        // Estimated data should not be shown in the FAB for "last night's sleep"
        self.lastNightSleep = 0
        self.lastNightActualSleep = 0
        self.sleepQuality = "No data"
        self.sleepDebt = 0
        self.lastNightBedtime = nil
        self.todayWakeTime = nil
        self.sleepEfficiency = 0.0
        
        // Force UI update
        self.objectWillChange.send()
        
        AppLogger.info("[MANUAL_SLEEP_UPDATE] ✅ No actual sleep data - showing 'No data' instead of estimated", category: .health)
    }

    /// Load health data immediately on app restart (bypasses normal throttling)
    /// This ensures fresh data is available immediately when the app becomes active
    func loadHealthDataOnAppRestart() {
        AppLogger.info("🚀 [HEALTHKIT_MANAGER] Loading health data on app restart - bypassing throttle", category: .health)

        // Reset throttle timers to allow immediate refresh
        lastHealthDataLoadTime = nil
        lastSleepDataSyncTime = nil
        lastWorkoutDataSyncTime = nil

        // Load data if we're authorized.
        // NOTE: iOS always returns .notDetermined for HK read types — even after the user
        // grants access — so we cannot rely on authorizationStatus for the fast path.
        // Instead, we persist a flag the first time testActualDataAccess succeeds.
        let confirmedPreviously = UserDefaults.standard.bool(forKey: healthKitAccessConfirmedKey)
        if confirmedPreviously || authorizationStatus == .sharingAuthorized {
            AppLogger.info("[HEALTHKIT_MANAGER] ✅ Fast path: skipping pre-flight HK query (confirmedPreviously=\(confirmedPreviously))", category: .health)
            loadHealthData()
        } else {
            AppLogger.info("[HEALTHKIT_MANAGER] ⚠️ Not authorized for health data - checking actual access", category: .health)
            // Check if we actually have access despite authorization status issues
            if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                testActualDataAccess(for: sleepType) { hasAccess in
                    if hasAccess {
                        AppLogger.success("[HEALTHKIT_MANAGER] ✅ Confirmed health data access on restart — persisting flag", category: .health)
                        UserDefaults.standard.set(true, forKey: self.healthKitAccessConfirmedKey)
                        self.loadHealthData()
                    } else {
                        #if DEBUG
                        AppLogger.debug("[HEALTHKIT_MANAGER] ❌ No health data access on restart", category: .health)
                        #endif
                    }
                }
            }
        }
    }

    /// Load fresh sleep data when user explicitly opens Sleep FAB
    /// Bypasses throttling to ensure current data for user-requested access
    func loadFreshSleepData() {
        AppLogger.info("🌙 [HEALTHKIT_MANAGER] User opened Sleep FAB - loading fresh sleep data", category: .health)

        // Reset sleep data sync timer to allow immediate refresh
        lastSleepDataSyncTime = nil

        // Load fresh sleep data if we're authorized
        if authorizationStatus == .sharingAuthorized {
            loadSleepData()
        } else {
            AppLogger.info("[HEALTHKIT_MANAGER] ⚠️ Not authorized for sleep data - checking actual access", category: .health)
            // Check if we actually have access despite authorization status issues
            if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                testActualDataAccess(for: sleepType) { hasAccess in
                    if hasAccess {
                        AppLogger.success("[HEALTHKIT_MANAGER] ✅ Confirmed sleep data access for Sleep FAB", category: .health)
                        self.loadSleepData()
                    } else {
                        AppLogger.warning("[HEALTHKIT_MANAGER] ❌ No sleep data access for Sleep FAB", category: .health)
                        // Use manual/estimated data as fallback
                        self.updateSleepDataFromManualEntry()
                    }
                }
            }
        }
    }
    
    /// Force recalculation of sleep statistics with fresh HealthKit data
    /// This will re-query HealthKit and recalculate dailySleepData with correct date grouping
    /// Use this when sleep data appears to be grouped incorrectly (e.g., today's sleep stored under yesterday)
    func forceRecalculateSleepStatistics() {
        AppLogger.info("🔄 [HEALTHKIT_MANAGER] ========== FORCE RECALCULATE START ==========", category: .health)
        
        // ✅ DEBUG: Log current state before sync
        let manualEntriesBefore = ManualSleepManager.shared.allSleepEntries
        AppLogger.info("[SLEEP_SYNC] Current dailySleepData count: \(dailySleepData.count)", category: .health)
        AppLogger.info("[SLEEP_SYNC] Manual entries count: \(manualEntriesBefore.count)", category: .health)
        
        // Reset sleep data sync timer to allow immediate refresh
        lastSleepDataSyncTime = nil
        
        // Clear existing dailySleepData to force fresh calculation
        dailySleepData = []
        AppLogger.info("[SLEEP_SYNC] Cleared dailySleepData array", category: .health)
        
        // ✅ FIX: Clear the anchor to force a full query (not just incremental updates)
        // This ensures we get all sleep data for the past 7 days, not just new samples since last query
        // Without clearing the anchor, the anchored query returns 0 samples if there are no new changes,
        // which means no fresh data is fetched even though HealthKit may have updated data
        let hadAnchor = sleepQueryAnchor != nil
        sleepQueryAnchor = nil
        if hadAnchor {
            AppLogger.info("[SLEEP_SYNC] Cleared sleep query anchor - will perform full query (9 days, 200 samples) instead of incremental", category: .health)
        } else {
            AppLogger.info("[SLEEP_SYNC] No anchor to clear - will perform full query", category: .health)
        }
        
        // Load fresh sleep data which will trigger calculateSleepStatistics
        if authorizationStatus == .sharingAuthorized {
            AppLogger.info("[SLEEP_SYNC] ✅ Authorized - starting HealthKit query", category: .health)
            loadSleepData()
        } else {
            AppLogger.warning("[SLEEP_SYNC] ⚠️ Not authorized - cannot force recalculation", category: .health)
        }
    }

    private func loadSleepData() {
        AppLogger.info("[SLEEP_DATA] 🌙 Starting sleep data load", category: .health)

        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            AppLogger.error("[SLEEP_DATA] ❌ Failed to create sleep analysis type", category: .health)
            return
        }

        // Check authorization for this specific type
        let authStatus = healthStore.authorizationStatus(for: sleepType)
        AppLogger.info("[SLEEP_DATA] 📊 Sleep data authorization: \(authStatus.rawValue)", category: .health)

        // iOS bug: Authorization status is unreliable - try to query data regardless
        // If permissions are actually denied, the query will fail with a clear error
        AppLogger.info("[SLEEP_DATA] ⚠️ Authorization shows: \(authStatus.rawValue), but will attempt query (iOS authorization status is often incorrect)", category: .health)

        let calendar = Calendar.current
        let now = Date()

        AppLogger.info("[SLEEP_DATA] 📅 Current time: \(now)", category: .health)

        // Throttle sleep data queries to reduce battery usage
        if let lastSync = lastSleepDataSyncTime, now.timeIntervalSince(lastSync) < minimumSleepSyncInterval {
            let secondsSinceLastSync = Int(now.timeIntervalSince(lastSync))
            #if DEBUG
            AppLogger.debug("[SLEEP_DATA] 🚫 Throttling sleep query - last sync \(secondsSinceLastSync)s ago (minimum: \(Int(minimumSleepSyncInterval))s)", category: .health)
            #endif
            return
        }
        lastSleepDataSyncTime = now
        
        // Check if we have an anchor (incremental update) or need initial full query
        let hasAnchor = sleepQueryAnchor != nil
        let isFirstInstall = !hasAnchor
        
        if isFirstInstall {
            // First install: Use expanded query to get historical data
            AppLogger.info("[SLEEP_DATA] 🆕 First install detected - using expanded query (9 days, 200 samples)", category: .health)
            performInitialSleepQuery(sleepType: sleepType, calendar: calendar, now: now)
        } else {
            // Subsequent queries: Use anchored query for incremental updates
            AppLogger.info("[SLEEP_DATA] 🔄 Using anchored query for incremental updates", category: .health)
            performAnchoredSleepQuery(sleepType: sleepType, calendar: calendar, now: now)
        }
    }
    
    /// Perform initial full query on first install (9 days, 200 samples)
    private func performInitialSleepQuery(sleepType: HKCategoryType, calendar: Calendar, now: Date) {
        // Query last 9 days to ensure we capture all sleep sessions that might belong to the last 7 days
        // This accounts for sleep that starts before the 7-day window but ends within it,
        // and sleep that gets grouped to a day outside the 7-day window due to wake-up day grouping
        guard let nineDaysAgo = calendar.date(byAdding: .day, value: -9, to: now) else {
            AppLogger.error("[SLEEP_DATA] ❌ Failed to calculate nine days ago date", category: .health)
            return
        }

        AppLogger.info("[SLEEP_DATA] 📅 Initial query range: \(nineDaysAgo) to \(now) (9 days, 200 samples)", category: .health)

        // Use no strict options to capture overlapping samples (sleep that starts before range but ends within it)
        // This ensures we don't miss sleep sessions that span the query boundary
        let predicate = HKQuery.predicateForSamples(withStart: nineDaysAgo, end: now, options: [])
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        
        // ✅ Capture query start time for performance measurement
        let queryStartTime = Date()
        
        // First install: Use 200 samples limit to get comprehensive historical data
        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 200, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in
            // ✅ Measure query duration
            let queryDuration = Date().timeIntervalSince(queryStartTime)
            AppLogger.info("[SLEEP_DATA] ⏱️ Query completed in \(String(format: "%.2f", queryDuration)) seconds", category: .health)

            if let error = error {
                AppLogger.error("[SLEEP_DATA] ❌ Query error: \(error.localizedDescription) (took \(String(format: "%.2f", queryDuration))s)", category: .health)

                // Check if this is specifically a permission error
                let errorMessage = error.localizedDescription.lowercased()
                if errorMessage.contains("authorization") || errorMessage.contains("permission") {
                    AppLogger.error("[SLEEP_DATA] 🚨 This is a PERMISSION ERROR - Sleep Analysis is actually not authorized despite Health app settings", category: .health)
                    DispatchQueue.main.async {
                        self?.authorizationStatus = .sharingDenied
                        self?.sleepQuality = "Permission denied"
                        self?.sleepDebt = 0
                    }
                } else {
                    AppLogger.error("[SLEEP_DATA] ⚠️ Non-permission query error", category: .health)
                    DispatchQueue.main.async {
                        self?.sleepQuality = "Query error"
                        self?.sleepDebt = 0
                    }
                }
                return
            }

            guard let samples = samples as? [HKCategorySample] else {
                AppLogger.warning("[SLEEP_DATA] ⚠️ No samples returned from query", category: .health)
                DispatchQueue.main.async {
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
                return
            }

            AppLogger.success("[SLEEP_DATA] ✅ Query succeeded! Total samples received: \(samples.count) (took \(String(format: "%.2f", queryDuration))s)", category: .health)
            
            // Log sample date range for debugging
            if let firstSample = samples.first, let lastSample = samples.last {
                let dateFormatter = DateFormatter()
                dateFormatter.dateStyle = .short
                dateFormatter.timeStyle = .short
                AppLogger.info("[SLEEP_DATA] 📅 Sample date range: \(dateFormatter.string(from: firstSample.startDate)) to \(dateFormatter.string(from: lastSample.endDate))", category: .health)
            }
            
            // ✅ Log warning if query took too long (potential performance issue)
            if queryDuration > 5.0 {
                AppLogger.warning("[SLEEP_DATA] ⚠️ Slow query detected: \(String(format: "%.2f", queryDuration))s - this may indicate HealthKit indexing issues or large data volume", category: .health)
            }

            // If we got here, permissions are actually working despite what the status says
            DispatchQueue.main.async {
                guard let self = self else { return }
                if self.authorizationStatus != .sharingAuthorized {
                    AppLogger.info("[SLEEP_DATA] 🔄 Updating authorization status to authorized (data access confirmed)", category: .health)
                    self.authorizationStatus = .sharingAuthorized
                }
                let processStartTime = Date()
                self.processSleepSamples(samples, calendar: calendar, now: now)
                let processDuration = Date().timeIntervalSince(processStartTime)
                AppLogger.info("[SLEEP_DATA] ⏱️ Sample processing took \(String(format: "%.2f", processDuration))s (total sync time: \(String(format: "%.2f", queryDuration + processDuration))s)", category: .health)
                
                // After initial query, setup anchor for future incremental queries
                AppLogger.info("[SLEEP_DATA] 💾 Initial query completed - setting up anchor for future incremental updates", category: .health)
                self.setupInitialAnchor(sleepType: sleepType)
            }
        }

        AppLogger.info("[SLEEP_DATA] 🚀 Executing initial sleep data query", category: .health)
        healthStore.execute(query)
    }
    
    /// Setup initial anchor after first query completes
    private func setupInitialAnchor(sleepType: HKCategoryType) {
        // Create an anchored query with nil anchor to get the current anchor point
        // This establishes the baseline for future incremental queries
        let anchorQuery = HKAnchoredObjectQuery(
            type: sleepType,
            predicate: nil,
            anchor: nil, // nil anchor means "get current state and return anchor"
            limit: 0 // Don't fetch samples, just get the anchor
        ) { [weak self] _, _, _, newAnchor, error in
            if let error = error {
                AppLogger.error("[SLEEP_DATA] ❌ Failed to setup initial anchor: \(error.localizedDescription)", category: .health)
                return
            }
            
            if let anchor = newAnchor {
                DispatchQueue.main.async {
                    self?.sleepQueryAnchor = anchor
                    AppLogger.info("[SLEEP_DATA] ✅ Initial anchor established for future incremental queries", category: .health)
                }
            } else {
                AppLogger.warning("[SLEEP_DATA] ⚠️ No anchor returned from setup query", category: .health)
            }
        }
        
        healthStore.execute(anchorQuery)
    }
    
    /// Perform anchored query for incremental updates (only new/changed samples since last query)
    private func performAnchoredSleepQuery(sleepType: HKCategoryType, calendar: Calendar, now: Date) {
        // ✅ Capture query start time for performance measurement
        let queryStartTime = Date()
        
        // Use anchored query to only get new/changed samples since last query
        let query = HKAnchoredObjectQuery(
            type: sleepType,
            predicate: nil, // Get all sleep samples (anchor handles filtering)
            anchor: sleepQueryAnchor,
            limit: HKObjectQueryNoLimit // No limit for incremental updates
        ) { [weak self] query, samples, deletedObjects, newAnchor, error in
            // ✅ Measure query duration
            let queryDuration = Date().timeIntervalSince(queryStartTime)
            AppLogger.info("[SLEEP_DATA] ⏱️ Anchored query completed in \(String(format: "%.2f", queryDuration)) seconds", category: .health)
            
            if let error = error {
                AppLogger.error("[SLEEP_DATA] ❌ Anchored query error: \(error.localizedDescription) (took \(String(format: "%.2f", queryDuration))s)", category: .health)
                
                // Check if this is specifically a permission error
                let errorMessage = error.localizedDescription.lowercased()
                if errorMessage.contains("authorization") || errorMessage.contains("permission") {
                    AppLogger.error("[SLEEP_DATA] 🚨 This is a PERMISSION ERROR - Sleep Analysis is actually not authorized", category: .health)
                    DispatchQueue.main.async {
                        self?.authorizationStatus = .sharingDenied
                        self?.sleepQuality = "Permission denied"
                        self?.sleepDebt = 0
                    }
                } else {
                    AppLogger.error("[SLEEP_DATA] ⚠️ Non-permission query error", category: .health)
                    DispatchQueue.main.async {
                        self?.sleepQuality = "Query error"
                        self?.sleepDebt = 0
                    }
                }
                return
            }
            
            guard let samples = samples as? [HKCategorySample] else {
                AppLogger.warning("[SLEEP_DATA] ⚠️ No samples returned from anchored query", category: .health)
                DispatchQueue.main.async {
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
                return
            }
            
            // Log deleted objects if any
            if let deleted = deletedObjects, !deleted.isEmpty {
                AppLogger.info("[SLEEP_DATA] 🗑️ \(deleted.count) sleep samples were deleted", category: .health)
            }
            
            AppLogger.success("[SLEEP_DATA] ✅ Anchored query succeeded! New samples: \(samples.count), Deleted: \(deletedObjects?.count ?? 0) (took \(String(format: "%.2f", queryDuration))s)", category: .health)
            
            // Log sample date range for debugging
            if let firstSample = samples.first, let lastSample = samples.last {
                let dateFormatter = DateFormatter()
                dateFormatter.dateStyle = .short
                dateFormatter.timeStyle = .short
                AppLogger.info("[SLEEP_DATA] 📅 New sample date range: \(dateFormatter.string(from: firstSample.startDate)) to \(dateFormatter.string(from: lastSample.endDate))", category: .health)
            }
            
            // ✅ Log warning if query took too long (potential performance issue)
            if queryDuration > 5.0 {
                AppLogger.warning("[SLEEP_DATA] ⚠️ Slow anchored query detected: \(String(format: "%.2f", queryDuration))s", category: .health)
            }
            
            // Store the new anchor for next query
            if let newAnchor = newAnchor {
                DispatchQueue.main.async {
                    self?.sleepQueryAnchor = newAnchor
                    AppLogger.info("[SLEEP_DATA] 💾 Stored new query anchor for future incremental updates", category: .health)
                }
            }
            
            // If we got here, permissions are actually working despite what the status says
            DispatchQueue.main.async {
                guard let self = self else { return }
                if self.authorizationStatus != .sharingAuthorized {
                    AppLogger.info("[SLEEP_DATA] 🔄 Updating authorization status to authorized (data access confirmed)", category: .health)
                    self.authorizationStatus = .sharingAuthorized
                }

                // Fix B: Detect stale anchor (backup restore / HK reset).
                // If the anchored query returned no new samples AND we have no cached data,
                // the anchor is almost certainly stale. Clear it and run the full initial query.
                if samples.isEmpty && self.allSleepCategorySamples.isEmpty {
                    AppLogger.warning("[SLEEP_DATA] ⚠️ Anchored query returned 0 samples with no existing data — stale anchor detected, falling back to full query", category: .health)
                    self.sleepQueryAnchor = nil
                    self.performInitialSleepQuery(sleepType: sleepType, calendar: calendar, now: now)
                    return
                }

                // Merge new samples with existing samples
                // For incremental updates, we need to merge with existing data
                let existingSamples = self.allSleepCategorySamples
                var mergedSamples = existingSamples
                
                // Add new samples (avoid duplicates by checking UUID)
                let existingUUIDs = Set(existingSamples.map { $0.uuid })
                for sample in samples {
                    if !existingUUIDs.contains(sample.uuid) {
                        mergedSamples.append(sample)
                    }
                }
                
                // Remove deleted samples
                if let deleted = deletedObjects {
                    let deletedUUIDs = Set(deleted.map { $0.uuid })
                    mergedSamples.removeAll { deletedUUIDs.contains($0.uuid) }
                }
                
                // Sort by start date
                mergedSamples.sort { $0.startDate < $1.startDate }
                
                // Update stored samples
                self.allSleepCategorySamples = mergedSamples
                
                let processStartTime = Date()
                self.processSleepSamples(mergedSamples, calendar: calendar, now: now)
                let processDuration = Date().timeIntervalSince(processStartTime)
                AppLogger.info("[SLEEP_DATA] ⏱️ Sample processing took \(String(format: "%.2f", processDuration))s (total sync time: \(String(format: "%.2f", queryDuration + processDuration))s)", category: .health)
            }
        }
        
        // Set update handler for real-time updates (optional - can be used for background updates)
        query.updateHandler = { [weak self] query, samples, deletedObjects, newAnchor, error in
            if let error = error {
                AppLogger.error("[SLEEP_DATA] ❌ Anchored query update error: \(error.localizedDescription)", category: .health)
                return
            }
            
            guard let samples = samples as? [HKCategorySample] else { return }
            
            AppLogger.info("[SLEEP_DATA] 🔄 Real-time update: \(samples.count) new samples, \(deletedObjects?.count ?? 0) deleted", category: .health)
            
            // Store new anchor
            if let newAnchor = newAnchor {
                DispatchQueue.main.async {
                    self?.sleepQueryAnchor = newAnchor
                }
            }
            
            // Process updates in real-time
            DispatchQueue.main.async {
                guard let self = self else { return }
                let existingSamples = self.allSleepCategorySamples
                var mergedSamples = existingSamples
                
                let existingUUIDs = Set(existingSamples.map { $0.uuid })
                for sample in samples {
                    if !existingUUIDs.contains(sample.uuid) {
                        mergedSamples.append(sample)
                    }
                }
                
                if let deleted = deletedObjects {
                    let deletedUUIDs = Set(deleted.map { $0.uuid })
                    mergedSamples.removeAll { deletedUUIDs.contains($0.uuid) }
                }
                
                mergedSamples.sort { $0.startDate < $1.startDate }
                self.allSleepCategorySamples = mergedSamples
                
                let calendar = Calendar.current
                let now = Date()
                self.processSleepSamples(mergedSamples, calendar: calendar, now: now)
            }
        }
        
        AppLogger.info("[SLEEP_DATA] 🚀 Executing anchored sleep data query", category: .health)
        healthStore.execute(query)
    }

    private func processSleepSamples(_ samples: [HKCategorySample], calendar: Calendar, now: Date) {
        #if DEBUG
        AppLogger.info("[SLEEP_PROCESSING] 🔄 Processing \(samples.count) sleep samples", category: .health)
        #endif

        // Preserve full sample set so interruption/in-bed metrics are available for efficiency.
        self.allSleepCategorySamples = samples

        // Separate samples by type and analyze their values
        var actualSleepSamples: [HKCategorySample] = []
        var inBedSamples: [HKCategorySample] = []
        var unknownSamples: [HKCategorySample] = []

        for sample in samples {
            if #available(iOS 16.0, *) {
                switch sample.value {
                case HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                     HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                     HKCategoryValueSleepAnalysis.asleepREM.rawValue,
                     HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
                    actualSleepSamples.append(sample)
                case HKCategoryValueSleepAnalysis.inBed.rawValue:
                    inBedSamples.append(sample)
                case HKCategoryValueSleepAnalysis.awake.rawValue:
                    // Awake period during sleep - ignore
                    break
                default:
                    unknownSamples.append(sample)
                    #if DEBUG
                    AppLogger.warning("[SLEEP_PROCESSING] ❓ Unknown sample value: \(sample.value)", category: .health)
                    #endif
                }
            } else {
                switch sample.value {
                case HKCategoryValueSleepAnalysis.asleep.rawValue:
                    actualSleepSamples.append(sample)
                case HKCategoryValueSleepAnalysis.inBed.rawValue:
                    inBedSamples.append(sample)
                case HKCategoryValueSleepAnalysis.awake.rawValue:
                    // Awake period during sleep - ignore
                    break
                default:
                    unknownSamples.append(sample)
                    #if DEBUG
                    AppLogger.warning("[SLEEP_PROCESSING] ❓ Unknown sample value (iOS 15): \(sample.value)", category: .health)
                    #endif
                }
            }
        }

        AppLogger.info("[SLEEP_PROCESSING] 📈 Sleep breakdown - Actual: \(actualSleepSamples.count), In Bed: \(inBedSamples.count), Unknown: \(unknownSamples.count)", category: .health)

        // Compute deep and REM sleep duration (iOS 16+ only; stays 0 on iOS 15 → neutral fallbacks)
        if #available(iOS 16.0, *) {
            let deepSeconds = samples
                .filter { $0.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue }
                .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
            let remSeconds = samples
                .filter { $0.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue }
                .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
            DispatchQueue.main.async {
                self.deepSleepDuration = deepSeconds
                self.remSleepDuration = remSeconds
            }
        } else {
            DispatchQueue.main.async {
                self.deepSleepDuration = 0
                self.remSleepDuration = 0
            }
        }

        // Log date range of actual sleep samples
        if let firstActual = actualSleepSamples.first, let lastActual = actualSleepSamples.last {
            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .short
            dateFormatter.timeStyle = .short
            AppLogger.info("[SLEEP_PROCESSING] 📅 Actual sleep sample range: \(dateFormatter.string(from: firstActual.startDate)) to \(dateFormatter.string(from: lastActual.endDate))", category: .health)
        }

        // Store actual sleep samples for later use in weekly statistics
        self.actualSleepSamples = actualSleepSamples
        
        // ✅ FIX: Calculate sleep statistics FIRST to populate dailySleepData
        // This ensures dailySleepData is available and lastNightSleep is updated from it
        // before analyzeLastNightSleep() tries to set values
        calculateSleepStatistics(allSamples: samples, actualSleepSamples: actualSleepSamples)
        
        // ✅ FIX: Then analyze last night's sleep, but only if calculateSleepStatistics didn't find today's data
        // This prevents analyzeLastNightSleep from overwriting correct data from calculateSleepStatistics
        let today = calendar.startOfDay(for: now)
        let hasTodayData = dailySleepData.contains { calendar.isDate($0.date, inSameDayAs: today) && $0.duration > 0 }
        
        if !hasTodayData {
            // Only analyze last night if calculateSleepStatistics didn't find today's data
            let allSleepSamples = actualSleepSamples + inBedSamples
            analyzeLastNightSleep(allSleepSamples: allSleepSamples, actualSleepSamples: actualSleepSamples, calendar: calendar, now: now)
        } else {
            // calculateSleepStatistics already updated lastNightSleep from dailySleepData
            AppLogger.info("[SLEEP_DATA] ✅ Today's sleep data already set by calculateSleepStatistics() - skipping analyzeLastNightSleep()", category: .health)
        }
    }

    private func findMainSleepSession(_ sleepSessions: [[HKCategorySample]], now: Date? = nil) -> [HKCategorySample]? {
        guard !sleepSessions.isEmpty else { return nil }

        let currentTime = now ?? Date()
        let calendar = Calendar.current

        // Define "last night" with proper time windows for night sleep
        // Night Start Window: 6 PM yesterday → 6 AM today (night hours)
        // Morning End Window: 4 AM today → 12 PM today (morning wake-up)
        guard let yesterdayStart = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: currentTime)),
              let nightStartWindow = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: yesterdayStart),
              let morningEndWindow = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: currentTime),
              let earlyMorning = calendar.date(bySettingHour: 4, minute: 0, second: 0, of: currentTime),
              let lateNightCutoff = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: currentTime) else {
            AppLogger.error("[SLEEP_SESSION_SCORING] ❌ Failed to calculate last night time windows", category: .health)
            return nil
        }

        #if DEBUG
        AppLogger.info("[SLEEP_SESSION_SCORING] 🌙 Looking for ACTUAL last night's sleep", category: .health)
        AppLogger.info("[SLEEP_SESSION_SCORING] 📅 Night window: \(nightStartWindow) → \(lateNightCutoff)", category: .health)
        AppLogger.info("[SLEEP_SESSION_SCORING] 🌅 Wake window: \(earlyMorning) → \(morningEndWindow)", category: .health)
        #endif

        var lastNightCandidates: [(session: [HKCategorySample], score: Int)] = []

        for session in sleepSessions {
            guard let start = session.first?.startDate, let end = session.last?.endDate else { continue }

            // Only consider sessions that ended before now (not future sessions)
            guard end <= currentTime else {
                AppLogger.info("[SLEEP_SESSION_SCORING] ⏭️ Skipping future session: \(start) to \(end)", category: .health)
                continue
            }

            let duration = end.timeIntervalSince(start)
            let hoursAgo = currentTime.timeIntervalSince(end) / 3600.0
            let durationHours = duration / 3600.0

            #if DEBUG
            AppLogger.info("[SLEEP_SESSION_SCORING] 📊 Evaluating session: \(start) to \(end)", category: .health)
            AppLogger.info("[SLEEP_SESSION_SCORING]    Duration: \(String(format: "%.1f", durationHours))h, ended \(String(format: "%.1f", hoursAgo))h ago", category: .health)
            #endif

            // Score this session based on how well it matches "last night's sleep" criteria
            var score = 0
            var scoreDetails: [String] = []

            // 1. Check if session started in appropriate evening hours (6 PM - 6 AM)
            let startedInNightWindow = start >= nightStartWindow && start <= lateNightCutoff
            if startedInNightWindow {
                score += 10
                scoreDetails.append("+10 (started in night window)")
            } else if start >= calendar.date(bySettingHour: 20, minute: 0, second: 0, of: yesterdayStart) ?? Date.distantPast &&
                      start <= calendar.date(bySettingHour: 2, minute: 0, second: 0, of: currentTime) ?? Date.distantFuture {
                score += 7  // Prime bedtime hours
                scoreDetails.append("+7 (started in prime bedtime)")
            } else {
                score -= 5  // Started outside night hours (likely nap)
                scoreDetails.append("-5 (started outside night hours)")
            }

            // 2. Check if session ended in appropriate morning hours (4 AM - 12 PM)
            let endedInMorningWindow = end >= earlyMorning && end <= morningEndWindow
            if endedInMorningWindow {
                score += 10
                scoreDetails.append("+10 (ended in morning window)")

                if end >= calendar.date(bySettingHour: 5, minute: 0, second: 0, of: currentTime) ?? Date.distantPast &&
                   end <= calendar.date(bySettingHour: 10, minute: 0, second: 0, of: currentTime) ?? Date.distantFuture {
                    score += 3  // Optimal wake time
                    scoreDetails.append("+3 (optimal wake time)")
                }
            } else if end > morningEndWindow {
                score -= 10  // Ended too late (likely not last night)
                scoreDetails.append("-10 (ended too late)")
            }

            // 3. Duration scoring (prefer realistic sleep durations)
            if durationHours >= 3.0 {  // Minimum for actual sleep
                if durationHours >= 6.0 && durationHours <= 9.0 {
                    score += 8  // Optimal sleep duration
                    scoreDetails.append("+8 (optimal duration)")
                } else if durationHours >= 5.0 && durationHours <= 10.0 {
                    score += 5  // Good sleep duration
                    scoreDetails.append("+5 (good duration)")
                } else if durationHours >= 4.0 {
                    score += 2  // Acceptable sleep duration
                    scoreDetails.append("+2 (acceptable duration)")
                }
            } else {
                score -= 10  // Too short (likely nap)
                scoreDetails.append("-10 (too short - likely nap)")
            }

            // 4. Recency scoring with strict limits for "last night"
            if hoursAgo <= 12 {  // Within last 12 hours - ideal
                score += 8
                scoreDetails.append("+8 (very recent)")
            } else if hoursAgo <= 18 {  // Within last 18 hours - good
                score += 5
                scoreDetails.append("+5 (recent)")
            } else if hoursAgo <= 24 {  // Within 24 hours - acceptable but older
                score += 1
                scoreDetails.append("+1 (within 24h)")
            } else if hoursAgo <= 30 {  // Beyond 24 hours - probably not "last night"
                score -= 10
                scoreDetails.append("-10 (beyond 24h - likely not last night)")
            } else {
                score -= 20  // Way too old - definitely not last night
                scoreDetails.append("-20 (too old - definitely not last night)")
            }

            // 5. Exclude sessions that are clearly not "last night"
            let isToday = calendar.isDate(start, inSameDayAs: currentTime)
            let isAfterNoon = start > calendar.date(bySettingHour: 12, minute: 0, second: 0, of: currentTime) ?? Date.distantFuture
            if isToday && isAfterNoon {
                score -= 15  // Started today afternoon (definitely not last night)
                scoreDetails.append("-15 (today afternoon start)")
            }

            // 6. Absolute exclusion for sessions that are clearly too old
            if hoursAgo > 30 {
                score = -100  // Force negative score for anything older than 30 hours
                scoreDetails.append("EXCLUDED (over 30h old)")
            }

            #if DEBUG
            AppLogger.info("[SLEEP_SESSION_SCORING]    Score: \(score) (\(scoreDetails.joined(separator: ", ")))", category: .health)
            #endif

            // Only consider sessions with positive scores AND within reasonable time window
            if score > 0 && hoursAgo <= 30 {
                lastNightCandidates.append((session: session, score: score))
                #if DEBUG
                AppLogger.info("[SLEEP_SESSION_SCORING]    ✅ Added as candidate (Score: \(score))", category: .health)
                #endif
            } else if hoursAgo > 30 {
                AppLogger.warning("[SLEEP_SESSION_SCORING]    ❌ Excluded: Too old (\(String(format: "%.1f", hoursAgo))h ago)", category: .health)
            } else {
                #if DEBUG
                AppLogger.info("[SLEEP_SESSION_SCORING]    ❌ Excluded: Low score (\(score))", category: .health)
                #endif
            }
        }

        // Sort by score (highest first) and return the best candidate
        lastNightCandidates.sort { $0.score > $1.score }

        if let bestCandidate = lastNightCandidates.first {
            let session = bestCandidate.session
            guard let start = session.first?.startDate, let end = session.last?.endDate else { return nil }

            let duration = end.timeIntervalSince(start)
            let hoursAgo = currentTime.timeIntervalSince(end) / 3600.0

            // Quality check: warn if the "best" candidate is still questionable
            if hoursAgo > 24 {
                AppLogger.warning("[SLEEP_SESSION_SCORING] ⚠️ Selected sleep is from \(String(format: "%.1f", hoursAgo))h ago - may not be actual 'last night'", category: .health)
            }

            AppLogger.success("[SLEEP_SESSION_SCORING] 🏆 Selected ACTUAL last night's sleep (Score: \(bestCandidate.score)): \(start) to \(end) (Duration: \(String(format: "%.1f", duration/3600))h, ended \(String(format: "%.1f", hoursAgo))h ago)", category: .health)
            return session
        }

        // Enhanced reporting when no qualifying sessions found
        AppLogger.warning("[SLEEP_SESSION_SCORING] ⚠️ No sleep sessions found that qualify as actual 'last night's sleep'", category: .health)

        // Check if there are any sessions at all (even old ones) for debugging
        let allSessionsCount = sleepSessions.count
        if allSessionsCount > 0 {
            // Find the most recent session regardless of score for debugging
            var mostRecentSession: [HKCategorySample]?
            var mostRecentEnd = Date.distantPast

            for session in sleepSessions {
                if let end = session.last?.endDate, end > mostRecentEnd {
                    mostRecentEnd = end
                    mostRecentSession = session
                }
            }

            if let recent = mostRecentSession, let start = recent.first?.startDate, let end = recent.last?.endDate {
                let hoursAgo = currentTime.timeIntervalSince(end) / 3600.0
                AppLogger.info("[SLEEP_SESSION_SCORING] 💡 Most recent sleep found (not used): \(start) to \(end) (ended \(String(format: "%.1f", hoursAgo))h ago)", category: .health)

                if hoursAgo > 30 {
                    AppLogger.info("[SLEEP_SESSION_SCORING] 📅 This suggests no recent sleep data - user may need to enter manually or sync HealthKit", category: .health)
                }
            }
        } else {
            AppLogger.warning("[SLEEP_SESSION_SCORING] 📭 No sleep sessions found at all in the last 2 days", category: .health)
        }

        return nil
    }
    
    /// Calculate the union of overlapping time intervals
    /// This prevents double-counting when multiple sleep stages overlap (e.g., Core + REM)
    /// - Parameters:
    ///   - samples: Array of sleep samples to merge
    ///   - sessionStart: Start of the session window
    ///   - sessionEnd: End of the session window
    /// - Returns: Total time in seconds (union of all intervals)
    private func calculateUnionOfIntervals(
        samples: [HKCategorySample],
        sessionStart: Date,
        sessionEnd: Date
    ) -> TimeInterval {
        guard !samples.isEmpty else { return 0 }
        
        // Create intervals from samples, clipped to session bounds
        var intervals: [(start: Date, end: Date)] = samples.map { sample in
            let start = max(sample.startDate, sessionStart)
            let end = min(sample.endDate, sessionEnd)
            return (start: start, end: end)
        }
        
        // Sort by start time
        intervals.sort { $0.start < $1.start }
        
        // Merge overlapping intervals
        var merged: [(start: Date, end: Date)] = []
        for interval in intervals {
            if let last = merged.last, interval.start <= last.end {
                // Overlaps with last interval, merge them
                merged[merged.count - 1] = (start: last.start, end: max(last.end, interval.end))
            } else {
                // No overlap, add as new interval
                merged.append(interval)
            }
        }
        
        // Calculate total time from merged intervals
        let totalTime = merged.reduce(0.0) { total, interval in
            total + interval.end.timeIntervalSince(interval.start)
        }
        
        AppLogger.info("[LAST_NIGHT] 🔄 Merged \(samples.count) samples into \(merged.count) non-overlapping intervals, total: \(String(format: "%.2f", totalTime/3600))h", category: .health)
        
        return totalTime
    }
    
    /// Calculate union of intervals (for daily sleep totals)
    /// Merges overlapping intervals and returns total duration
    private func calculateUnionOfIntervals(intervals: [(start: Date, end: Date)]) -> TimeInterval {
        guard !intervals.isEmpty else { return 0 }
        
        // Sort by start time
        let sorted = intervals.sorted { $0.start < $1.start }
        
        // Merge overlapping intervals
        var merged: [(start: Date, end: Date)] = []
        for interval in sorted {
            if let last = merged.last, interval.start <= last.end {
                // Overlaps with last interval, merge them
                merged[merged.count - 1] = (start: last.start, end: max(last.end, interval.end))
            } else {
                // No overlap, add as new interval
                merged.append(interval)
            }
        }
        
        // Calculate total time from merged intervals
        let totalTime = merged.reduce(0.0) { total, interval in
            total + interval.end.timeIntervalSince(interval.start)
        }
        
        return totalTime
    }
    
    private func sampleOverlapsWindow(_ sample: HKCategorySample, start: Date, end: Date) -> Bool {
        sample.endDate > start && sample.startDate < end
    }
    
    private func isInBedSample(_ sample: HKCategorySample) -> Bool {
        sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue
    }
    
    private func isAwakeSample(_ sample: HKCategorySample) -> Bool {
        sample.value == HKCategoryValueSleepAnalysis.awake.rawValue
    }
    
    private func calculateDailySleepEfficiency(
        allSamples: [HKCategorySample],
        sessionStart: Date,
        sessionEnd: Date,
        actualSleepDuration: TimeInterval
    ) -> Double? {
        guard actualSleepDuration > 0 else { return nil }
        
        let overlapping = allSamples.filter { sampleOverlapsWindow($0, start: sessionStart, end: sessionEnd) }
        
        // Preferred path: direct in-bed data from HealthKit.
        let inBedIntervals = overlapping
            .filter { isInBedSample($0) }
            .map { (start: max($0.startDate, sessionStart), end: min($0.endDate, sessionEnd)) }
            .filter { $0.end > $0.start }
        let inBedDuration = calculateUnionOfIntervals(intervals: inBedIntervals)
        if inBedDuration > 0 {
            return min(1.0, max(0.0, actualSleepDuration / inBedDuration))
        }
        
        // Fallback path: derive continuity from interruption windows (awake segments).
        let awakeIntervals = overlapping
            .filter { isAwakeSample($0) }
            .map { (start: max($0.startDate, sessionStart), end: min($0.endDate, sessionEnd)) }
            .filter { $0.end > $0.start }
        let awakeDuration = calculateUnionOfIntervals(intervals: awakeIntervals)
        if awakeDuration > 0 {
            let estimatedInBed = actualSleepDuration + awakeDuration
            return min(1.0, max(0.0, actualSleepDuration / estimatedInBed))
        }
        
        return nil
    }

    /// Calculate per-day deep/REM sleep percentages from staged sleep samples.
    /// Returns nil values when stage data is unavailable (e.g., non-stage sources / older iOS data).
    private func calculateDailySleepStagePercentages(
        samples: [HKCategorySample],
        totalSleepDuration: TimeInterval
    ) -> (deep: Double?, rem: Double?) {
        guard totalSleepDuration > 0 else { return (nil, nil) }

        guard #available(iOS 16.0, *) else {
            return (nil, nil)
        }

        let deepSeconds = samples
            .filter { $0.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue }
            .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }

        let remSeconds = samples
            .filter { $0.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue }
            .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }

        let deepPct = deepSeconds > 0 ? min(1.0, max(0.0, deepSeconds / totalSleepDuration)) : nil
        let remPct = remSeconds > 0 ? min(1.0, max(0.0, remSeconds / totalSleepDuration)) : nil

        return (deepPct, remPct)
    }
    
    /// Detect if sleep is ongoing (user is still sleeping)
    /// Returns true if the sleep session appears to be incomplete/ongoing
    private func isSleepOngoing(todayRecord: DailySleepRecord, now: Date, calendar: Calendar) -> Bool {
        // ✅ FIX: Use actual wake time if available, otherwise fall back to typical wake time
        let isBeforeWakeTime: Bool
        if let wakeTime = todayRecord.wakeTime {
            // If we have an actual wake time, check if current time is before it
            // If now < wakeTime, sleep hasn't ended yet (ongoing)
            // If now >= wakeTime, sleep has ended (complete)
            isBeforeWakeTime = now < wakeTime
        } else {
            // No actual wake time - use typical wake time as fallback
            let typicalWakeTime = UserPreferencesManager.shared.wakeTime
            let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                      minute: calendar.component(.minute, from: typicalWakeTime),
                                                      second: 0,
                                                      of: now) ?? now
            isBeforeWakeTime = now < typicalWakeTimeToday
        }
        
        // ✅ FIX: If we have a wake time and current time is after it, sleep is definitely complete
        if let wakeTime = todayRecord.wakeTime, now >= wakeTime {
            // Sleep has ended - it's complete, not ongoing
            return false
        }
        
        // Check if the sleep session appears incomplete
        // Sleep is ongoing if:
        // 1. We're before wake time (actual or typical) AND
        // 2. The duration is less than typical sleep duration (incomplete)
        let typicalSleepDuration: TimeInterval = 6 * 3600 // 6 hours minimum for complete sleep
        let isShortDuration = todayRecord.duration < typicalSleepDuration
        
        let isOngoing = isBeforeWakeTime && isShortDuration
        
        if isOngoing {
            let wakeTimeStr = todayRecord.wakeTime != nil ? DateFormatterCache.shortTime.string(from: todayRecord.wakeTime!) : "nil"
            AppLogger.info("[SLEEP_DETECTION] 💤 Detected ongoing sleep: beforeWakeTime=\(isBeforeWakeTime), shortDuration=\(isShortDuration), duration=\(String(format: "%.1f", todayRecord.duration/3600))h, wakeTime=\(wakeTimeStr)", category: .health)
        }
        
        return isOngoing
    }
    
    private func analyzeLastNightSleep(allSleepSamples: [HKCategorySample], actualSleepSamples: [HKCategorySample], calendar: Calendar, now: Date) {
        AppLogger.info("[LAST_NIGHT] 🌙 Analyzing last night's sleep", category: .health)
        
        // ✅ FIX: Check if dailySleepData already has today's data (set by calculateSleepStatistics)
        // If so, don't overwrite it - calculateSleepStatistics is the source of truth
        let today = calendar.startOfDay(for: now)
        if let todayRecord = dailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) && $0.duration > 0 }) {
            AppLogger.info("[LAST_NIGHT] ✅ Today's sleep data already exists in dailySleepData (duration: \(String(format: "%.1f", todayRecord.duration/3600))h, source: \(todayRecord.source)) - skipping analysis to avoid overwriting", category: .health)
            return
        }

        if allSleepSamples.isEmpty {
            AppLogger.warning("[LAST_NIGHT] ⚠️ No sleep samples available", category: .health)
            
            // Priority: 1) HealthKit (none), 2) Manual Entry, 3) Profile Settings
            useFallbackSleepData(calendar: calendar, now: now)
            return
        }

        // Group samples by sleep sessions (assume gap of 4+ hours indicates different sessions)
        let sortedSamples = allSleepSamples.sorted { $0.startDate < $1.startDate }
        var sleepSessions: [[HKCategorySample]] = []
        var currentSession: [HKCategorySample] = []

        for sample in sortedSamples {
            if let lastSample = currentSession.last {
                let gap = sample.startDate.timeIntervalSince(lastSample.endDate)
                if gap > 4 * 3600 { // 4 hour gap indicates new session
                    sleepSessions.append(currentSession)
                    currentSession = [sample]
                } else {
                    currentSession.append(sample)
                }
            } else {
                currentSession.append(sample)
            }
        }

        if !currentSession.isEmpty {
            sleepSessions.append(currentSession)
        }

        AppLogger.info("[LAST_NIGHT] 📊 Found \(sleepSessions.count) sleep sessions", category: .health)

        // Find the main sleep session (specifically for "last night's sleep")
        guard let mainSession = findMainSleepSession(sleepSessions, now: now) else {
            AppLogger.warning("[LAST_NIGHT] ⚠️ No sleep session found for last night", category: .health)

            // Priority: 1) HealthKit (none), 2) Manual Entry, 3) Profile Settings
            useFallbackSleepData(calendar: calendar, now: now)
            return
        }

        AppLogger.info("[LAST_NIGHT] 🎯 Analyzing main sleep session with \(mainSession.count) samples", category: .health)

        // Calculate sleep metrics for main session
        let sessionStart = mainSession.first?.startDate ?? Date()
        let sessionEnd = mainSession.last?.endDate ?? Date()

        AppLogger.info("[LAST_NIGHT] 📅 Session: \(sessionStart) to \(sessionEnd)", category: .health)

        // Calculate actual sleep time from actual sleep samples in this session
        // FIX: Use overlap check instead of strict containment to include all relevant samples
        let sessionActualSleepSamples = actualSleepSamples.filter { sample in
            // Check if sample overlaps with session (not strict containment)
            sample.startDate < sessionEnd && sample.endDate > sessionStart
        }
        
        AppLogger.info("[LAST_NIGHT] 📊 Found \(sessionActualSleepSamples.count) actual sleep samples within session window", category: .health)
        for (index, sample) in sessionActualSleepSamples.enumerated() {
            AppLogger.info("[LAST_NIGHT]   Sample \(index + 1): \(sample.startDate) to \(sample.endDate) (duration: \(String(format: "%.1f", sample.endDate.timeIntervalSince(sample.startDate)/60)) min)", category: .health)
        }

        // FIX: Calculate union of overlapping intervals instead of summing them
        // This prevents double-counting when multiple sleep stages overlap (e.g., Core + REM)
        let actualSleepTime = calculateUnionOfIntervals(
            samples: sessionActualSleepSamples,
            sessionStart: sessionStart,
            sessionEnd: sessionEnd
        )

        // Calculate total time for the session (for sleep efficiency calculation only)
        let totalSessionTime = mainSession.reduce(0.0) { total, sample in
            total + sample.endDate.timeIntervalSince(sample.startDate)
        }

        AppLogger.info("[LAST_NIGHT] ⏱️ Actual sleep: \(actualSleepTime/3600)h, Total session: \(totalSessionTime/3600)h", category: .health)

        self.lastNightActualSleep = actualSleepTime
        // FIX: Always use actualSleepTime, never fallback to totalSessionTime (which includes in-bed time)
        self.lastNightSleep = actualSleepTime
        self.lastNightBedtime = sessionStart
        
        AppLogger.info("[LAST_NIGHT] ✅ Final sleep time: \(String(format: "%.2f", actualSleepTime/3600))h (\(Int(actualSleepTime/60)) minutes)", category: .health)
        
        // Calculate sleep efficiency
        if totalSessionTime > 0 {
            self.sleepEfficiency = actualSleepTime / totalSessionTime
            AppLogger.info("[LAST_NIGHT] 💤 Sleep efficiency: \(String(format: "%.1f", self.sleepEfficiency * 100))%", category: .health)
        } else {
            self.sleepEfficiency = 0.0
        }

        // Set wake time if the session ended today
        if calendar.isDateInToday(sessionEnd) {
            self.todayWakeTime = sessionEnd
            AppLogger.success("[LAST_NIGHT] ⏰ Wake time: \(DateFormatterCache.shortTime.string(from: sessionEnd))", category: .health)
        }

        // ✅ FIX: At very early morning (before wake time), don't show sleep from previous days
        // If we're before wake time and the session ended on a previous day, show "No data" instead
        let typicalWakeTime = UserPreferencesManager.shared.wakeTime
        let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                  minute: calendar.component(.minute, from: typicalWakeTime),
                                                  second: 0,
                                                  of: now) ?? now
        let isBeforeWakeTime = now < typicalWakeTimeToday
        let sessionEndedOnPreviousDay = !calendar.isDateInToday(sessionEnd)

        if isBeforeWakeTime && sessionEndedOnPreviousDay {
            // Very early morning and sleep is from a previous day - show "No data"
            AppLogger.info("[LAST_NIGHT] ⚠️ Early morning (before wake time) and sleep session ended on previous day - showing 'No data' (session ended: \(sessionEnd), current time: \(now))", category: .health)
            useFallbackSleepData(calendar: calendar, now: now)
            return
        }

        // Calculate sleep debt
        let targetSleep = AppConstants.Sleep.targetHours
        self.sleepDebt = max(0, targetSleep - self.lastNightSleep)

        // Determine sleep quality
        let hoursSlept = self.lastNightSleep / AppConstants.Duration.oneHour
        if hoursSlept >= 8.0 {
            self.sleepQuality = "Excellent"
        } else if hoursSlept >= 7.0 {
            self.sleepQuality = "Good"
        } else if hoursSlept >= 6.0 {
            self.sleepQuality = "Fair"
        } else if hoursSlept >= 4.0 {
            self.sleepQuality = "Poor"
        } else if hoursSlept > 0 {
            self.sleepQuality = "Very Poor"
        } else {
            self.sleepQuality = "No data"
        }

        AppLogger.success("[LAST_NIGHT] ✅ Sleep quality: \(self.sleepQuality), Duration: \(String(format: "%.1f", hoursSlept))h, Debt: \(String(format: "%.1f", self.sleepDebt/3600))h", category: .health)

        // Trigger analytics refresh for HealthKit data updates
        NotificationCenter.default.post(
            name: Notification.Name("SleepDataUpdated"),
            object: nil,
            userInfo: ["source": "healthkit"]
        )
    }
    
    /// Use fallback sleep data with priority: 1) Manual Entry, 2) Profile Settings
    /// Called when HealthKit has no sleep data
    private func useFallbackSleepData(calendar: Calendar, now: Date) {
        // ✅ FIX: First check if HealthKit data exists in dailySleepData
        // Even if analyzeLastNightSleep() didn't find a session, dailySleepData might have the data
        // This prevents overwriting HealthKit data with "No data" or estimated data
        let today = calendar.startOfDay(for: now)
        if let todayRecord = dailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) }),
           todayRecord.duration > 0 {
            // HealthKit or manual data exists for today - don't overwrite it
            // The data should already be set by recalculateWeeklySleepStatistics() or calculateSleepStatistics()
            AppLogger.info("[LAST_NIGHT] ✅ HealthKit/manual data exists in dailySleepData - not overwriting (duration: \(String(format: "%.1f", todayRecord.duration/3600))h, source: \(todayRecord.source))", category: .health)
            return
        }
        
        let sleepManager = ManualSleepManager.shared
        
        // Priority 2: Check for manual sleep entry
        if let manualEntry = sleepManager.getLastNightSleep(for: now) {
            // ✅ FIX: At very early morning (before wake time), don't show manual entries from previous days
            // If we're before wake time and the manual entry is from yesterday, show "No data" instead
            let typicalWakeTime = UserPreferencesManager.shared.wakeTime
            let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                      minute: calendar.component(.minute, from: typicalWakeTime),
                                                      second: 0,
                                                      of: now) ?? now
            let isBeforeWakeTime = now < typicalWakeTimeToday
            let entryWakeTimeDay = calendar.startOfDay(for: manualEntry.wakeTime)
            let today = calendar.startOfDay(for: now)
            let entryIsFromYesterday = entryWakeTimeDay < today
            
            if isBeforeWakeTime && entryIsFromYesterday {
                // Very early morning and manual entry is from yesterday - show "No data"
                AppLogger.info("[LAST_NIGHT] ⚠️ Early morning (before wake time) and manual entry is from yesterday - showing 'No data' (entry wake time: \(manualEntry.wakeTime), current time: \(now))", category: .health)
                // Continue to the "No data" logic below instead of using this entry
            } else {
                // Use the manual entry (normal case)
                let sleepDuration = manualEntry.sleepDuration
                let targetSleep = AppConstants.Sleep.targetHours
                let sleepDebt = max(0, targetSleep - sleepDuration)
                
                // Determine sleep quality based on manual entry
                let hoursSlept = sleepDuration / AppConstants.Duration.oneHour
                let sleepQuality: String
                if hoursSlept >= 8.0 {
                    sleepQuality = "Good (manual)"
                } else if hoursSlept >= 7.0 {
                    sleepQuality = "Fair (manual)"
                } else if hoursSlept >= 6.0 {
                    sleepQuality = "Fair (manual)"
                } else if hoursSlept >= 4.0 {
                    sleepQuality = "Poor (manual)"
                } else {
                    sleepQuality = "Very Poor (manual)"
                }
                
                DispatchQueue.main.async {
                    self.lastNightSleep = sleepDuration
                    self.lastNightActualSleep = sleepDuration
                    self.sleepQuality = sleepQuality
                    self.sleepDebt = sleepDebt
                    self.lastNightBedtime = manualEntry.bedtime
                    self.todayWakeTime = manualEntry.wakeTime
                    self.sleepEfficiency = 0.85 // Assume reasonable efficiency for manual data
                }
                
                AppLogger.info("[LAST_NIGHT] 💡 Using manual sleep entry: \(String(format: "%.1f", hoursSlept))h sleep, debt: \(String(format: "%.1f", sleepDebt/3600))h", category: .health)
                return
            }
        }
        
        // Priority 3: Always show "No data" if there's no actual sleep data
        // ✅ FIX: Never show estimated data in the FAB for "last night's sleep"
        // Estimated data should only be used for energy calculations, not for displaying actual sleep
        // If there's no HealthKit data and no manual entry, show "No data"
        DispatchQueue.main.async {
            self.lastNightSleep = 0
            self.lastNightActualSleep = 0
            self.sleepQuality = "No data"
            self.sleepDebt = 0
            self.lastNightBedtime = nil
            self.todayWakeTime = nil
            self.sleepEfficiency = 0.0
        }
        
        AppLogger.info("[LAST_NIGHT] 💡 No actual sleep data - showing 'No data' instead of estimated (current time: \(now))", category: .health)
    }

    /// Recalculate weekly sleep statistics using both HealthKit and manual data
    /// This can be called independently when manual entries are added
    func recalculateWeeklySleepStatistics() {
        // #region agent log
        let logData: [String: Any] = [
            "id": "log_\(Int(Date().timeIntervalSince1970 * 1000))_recalc_called",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
            "location": "HealthKitManager.swift:2046",
            "message": "recalculateWeeklySleepStatistics called",
            "data": ["timestamp": Date().timeIntervalSince1970],
            "sessionId": "debug-session",
            "runId": "run1",
            "hypothesisId": "H3"
        ]
        AppLogger.info("🔍 [DEBUG_H3] recalculateWeeklySleepStatistics called", category: .health)
        if let jsonData = try? JSONSerialization.data(withJSONObject: logData),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            let logPath = "/Users/andai/Documents/Healthapp/.cursor/debug.log"
            let fileManager = FileManager.default
            if !fileManager.fileExists(atPath: logPath) {
                // Create directory if it doesn't exist
                let logDir = (logPath as NSString).deletingLastPathComponent
                try? fileManager.createDirectory(atPath: logDir, withIntermediateDirectories: true, attributes: nil)
                // Create empty file
                fileManager.createFile(atPath: logPath, contents: nil, attributes: nil)
            }
            if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                fileHandle.seekToEndOfFile()
                fileHandle.write((jsonString + "\n").data(using: .utf8)!)
                fileHandle.closeFile()
            } else {
                try? jsonString.write(toFile: logPath, atomically: false, encoding: .utf8)
            }
        }
        // #endregion
        
        AppLogger.info("[SLEEP_STATS] 🔄 Recalculating weekly sleep statistics (including manual entries)", category: .health)
        
        let calendar = Calendar.current
        let now = Date()
        
        // Create array for the last 7 days
        var newDailySleepData: [DailySleepRecord] = []
        var dailySleepDurations: [Double] = []
        
        // Group existing HealthKit samples by date (if we have any)
        // Use the same session-based grouping logic as calculateSleepStatistics
        let sortedSamples = actualSleepSamples.sorted { $0.startDate < $1.startDate }
        var sleepSessions: [[HKCategorySample]] = []
        var currentSession: [HKCategorySample] = []
        
        for sample in sortedSamples {
            if let lastSample = currentSession.last {
                let gap = sample.startDate.timeIntervalSince(lastSample.endDate)
                if gap > 4 * 3600 {
                    sleepSessions.append(currentSession)
                    currentSession = [sample]
                } else {
                    currentSession.append(sample)
                }
            } else {
                currentSession.append(sample)
            }
        }
        if !currentSession.isEmpty {
            sleepSessions.append(currentSession)
        }
        
        var groupedByDate: [Date: [HKCategorySample]] = [:]
        
        for session in sleepSessions {
            guard let sessionStart = session.first?.startDate,
                  let sessionEnd = session.last?.endDate else { continue }
            
            let sessionStartDay = calendar.startOfDay(for: sessionStart)
            let sessionEndDay = calendar.startOfDay(for: sessionEnd)
            let startHour = calendar.component(.hour, from: sessionStart)
            let endHour = calendar.component(.hour, from: sessionEnd)
            
            // Group sleep by the day you wake up (standard sleep tracking convention)
            // Sleep that starts Friday night and ends Saturday morning belongs to Saturday
            let targetDay: Date
            if sessionEndDay > sessionStartDay {
                // Sleep crosses midnight - belongs to the day you wake up
                targetDay = sessionEndDay
            } else if startHour >= 18 {
                // Sleep starting after 6 PM on same day - belongs to next day (the day you wake up)
                targetDay = calendar.date(byAdding: .day, value: 1, to: sessionStartDay) ?? sessionStartDay
            } else if startHour < 6 && endHour >= 6 {
                // Sleep starting before 6 AM and ending after 6 AM on same day
                // This is likely sleep that started the previous night - assign to the day it started
                // But if it's a long session (likely main sleep), assign to wake-up day
                let duration = sessionEnd.timeIntervalSince(sessionStart) / 3600.0
                if duration >= 4.0 {
                    // ✅ FIX: Long sleep session - belongs to the day you wake up (current day)
                    targetDay = sessionEndDay  // Fixed: was sessionStartDay
                } else {
                    // Short nap - belongs to the day it started
                    targetDay = sessionStartDay
                }
            } else {
                // Daytime sleep/nap - belongs to the day it started
                targetDay = sessionStartDay
            }
            
            // Log session grouping for debugging with enhanced details
            let sessionDuration = sessionEnd.timeIntervalSince(sessionStart) / 3600.0
            let targetDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: targetDay) - 1]
            let startDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: sessionStartDay) - 1]
            let endDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: sessionEndDay) - 1]
            #if DEBUG
            AppLogger.info("[SLEEP_GROUPING] 📅 Session: \(DateFormatterCache.shortDateTime.string(from: sessionStart)) (\(startDayName)) → \(DateFormatterCache.shortDateTime.string(from: sessionEnd)) (\(endDayName)) (\(String(format: "%.1f", sessionDuration))h) → Assigned to \(targetDayName) (\(DateFormatterCache.shortDate.string(from: targetDay)))", category: .health)
            #endif
            
            if groupedByDate[targetDay] == nil {
                groupedByDate[targetDay] = []
            }
            groupedByDate[targetDay]?.append(contentsOf: session)
        }
        
        // Process each of the last 7 days
        for dayOffset in 0..<7 {
            guard let targetDate = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let dayStart = calendar.startOfDay(for: targetDate)
            
            // Find sleep data for this date
            var dayRecord: DailySleepRecord
            
            let dayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: dayStart) - 1]
            #if DEBUG
            AppLogger.info("[SLEEP_STATS] 🔍 Day \(dayOffset) (\(dayName)): Looking for sleep data for: \(dayStart)", category: .health)
            #endif
            
            // Priority: Manual entry > HealthKit data
            // Manual entry is an explicit user override and always wins.
            let manualEntry = ManualSleepManager.shared.getSleepEntry(for: dayStart)

            // Check persisted HealthKit data (used only when no manual entry exists)
            let dateKey = formatDateKey(dayStart)
            let persistedData = persistedHealthKitSleepData[dateKey]

            if let manual = manualEntry {
                // Manual entry takes priority — user explicitly overrode this day's sleep data
                AppLogger.info("[SLEEP_SYNC] ✏️ Using manual entry for \(dayName) (\(String(format: "%.1f", manual.sleepDuration / 3600))h) — overrides HealthKit", category: .health)

                // Still persist any live HealthKit data we have so it's available if the user removes the override
                if let samplesForDate = groupedByDate[dayStart] {
                    let dailyTotal = calculateUnionOfIntervals(
                        intervals: samplesForDate.map { (start: $0.startDate, end: $0.endDate) }
                    )
                    let sortedSamples = samplesForDate.sorted { $0.startDate < $1.startDate }
                    let dailyEfficiency = calculateDailySleepEfficiency(
                        allSamples: allSleepCategorySamples,
                        sessionStart: sortedSamples.first?.startDate ?? dayStart,
                        sessionEnd: sortedSamples.last?.endDate ?? dayStart,
                        actualSleepDuration: dailyTotal
                    )
                    let hoursSlept = dailyTotal / 3600.0
                    let quality = calculateSleepQualityFromHours(hoursSlept)
                    persistHealthKitSleepData(date: dayStart, durationHours: hoursSlept, quality: quality,
                                             wakeTime: sortedSamples.last?.endDate, bedtime: sortedSamples.first?.startDate, efficiency: dailyEfficiency)
                }

                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: manual.sleepDuration,
                    bedtime: manual.bedtime,
                    wakeTime: manual.wakeTime,
                    efficiency: nil,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .manual
                )

                dailySleepDurations.append(manual.sleepDuration)

            } else if let samplesForDate = groupedByDate[dayStart] {
                // No manual override — use live HealthKit data
                let dailyTotal = calculateUnionOfIntervals(
                    intervals: samplesForDate.map { (start: $0.startDate, end: $0.endDate) }
                )

                let sortedSamples = samplesForDate.sorted { $0.startDate < $1.startDate }
                let bedtime = sortedSamples.first?.startDate
                let wakeTime = sortedSamples.last?.endDate
                let dailyEfficiency = calculateDailySleepEfficiency(
                    allSamples: allSleepCategorySamples,
                    sessionStart: bedtime ?? dayStart,
                    sessionEnd: wakeTime ?? dayStart,
                    actualSleepDuration: dailyTotal
                )

                let hoursSlept = dailyTotal / 3600.0
                let quality = calculateSleepQualityFromHours(hoursSlept)
                let stagePercentages = calculateDailySleepStagePercentages(
                    samples: samplesForDate,
                    totalSleepDuration: dailyTotal
                )

                persistHealthKitSleepData(date: dayStart, durationHours: hoursSlept, quality: quality, wakeTime: wakeTime, bedtime: bedtime, efficiency: dailyEfficiency)

                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: dailyTotal,
                    bedtime: bedtime,
                    wakeTime: wakeTime,
                    efficiency: dailyEfficiency,
                    deepSleepPercent: stagePercentages.deep,
                    remSleepPercent: stagePercentages.rem,
                    source: .healthKit
                )

                dailySleepDurations.append(dailyTotal)

                #if DEBUG
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): \(String(format: "%.1f", hoursSlept))h (HealthKit)", category: .health)
                #endif

            } else if let persisted = persistedData {
                // No manual override, no live data — use persisted HealthKit
                let duration = persisted.durationHours * 3600.0

                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: duration,
                    bedtime: persisted.bedtime,
                    wakeTime: persisted.wakeTime,
                    efficiency: persisted.efficiency,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .healthKit
                )

                dailySleepDurations.append(duration)

                #if DEBUG
                let wakeTimeStr = persisted.wakeTime != nil ? DateFormatterCache.shortTime.string(from: persisted.wakeTime!) : "nil"
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): \(String(format: "%.1f", persisted.durationHours))h (Persisted HealthKit), wakeTime: \(wakeTimeStr)", category: .health)
                #endif
                
            } else {
                // No data for this day
                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: 0,
                    bedtime: nil,
                    wakeTime: nil,
                    efficiency: nil,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .none
                )
                
                #if DEBUG
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): No data", category: .health)
                #endif
            }
            
            newDailySleepData.append(dayRecord)
        }
        
        // Sort by date (oldest first for chart display)
        newDailySleepData.sort { $0.date < $1.date }
        self.dailySleepData = newDailySleepData
        
        // ✅ DEBUG: Log final state after sync
        AppLogger.info("[SLEEP_SYNC] ========== SYNC COMPLETE ==========", category: .health)
        AppLogger.info("[SLEEP_SYNC] Final dailySleepData count: \(newDailySleepData.count)", category: .health)
        
        let healthKitDays = newDailySleepData.filter { $0.source == .healthKit }.count
        let manualDays = newDailySleepData.filter { $0.source == .manual }.count
        let estimatedDays = newDailySleepData.filter { $0.source == .estimated }.count
        let noDataDays = newDailySleepData.filter { $0.source == .none }.count
        
        AppLogger.info("[SLEEP_SYNC] Data sources: HealthKit=\(healthKitDays), Manual=\(manualDays), Estimated=\(estimatedDays), None=\(noDataDays)", category: .health)
        
        // ✅ DEBUG: Log each day's source and duration
        for record in newDailySleepData {
            let dateStr = DateFormatterCache.shortDate.string(from: record.date)
            let sourceStr: String
            switch record.source {
            case .healthKit:
                sourceStr = "HealthKit"
            case .manual:
                sourceStr = "Manual"
            case .estimated:
                sourceStr = "Estimated"
            case .none:
                sourceStr = "None"
            }
            AppLogger.info("[SLEEP_SYNC]   - \(dateStr): \(String(format: "%.1f", record.durationHours))h [\(sourceStr)]", category: .health)
        }
        
        // ✅ DEBUG: Check if manual entries were replaced
        let manualEntriesAfter = ManualSleepManager.shared.allSleepEntries
        for manualEntry in manualEntriesAfter {
            let dateStr = DateFormatterCache.shortDate.string(from: manualEntry.date)
            if let record = newDailySleepData.first(where: { Calendar.current.isDate($0.date, inSameDayAs: manualEntry.date) }) {
                if record.source == .healthKit {
                    AppLogger.warning("[SLEEP_SYNC] ⚠️ Manual entry for \(dateStr) was REPLACED by HealthKit data (\(String(format: "%.1f", record.durationHours))h)", category: .health)
                } else if record.source == .manual {
                    AppLogger.info("[SLEEP_SYNC] ✅ Manual entry for \(dateStr) is still active (no HealthKit data for that day)", category: .health)
                }
            } else {
                AppLogger.warning("[SLEEP_SYNC] ⚠️ Manual entry for \(dateStr) exists but no record found in dailySleepData", category: .health)
            }
        }
        
        AppLogger.info("[SLEEP_SYNC] ========================================", category: .health)
        
        // #region agent log
        let finalLogData: [String: Any] = [
            "id": "log_\(Int(Date().timeIntervalSince1970 * 1000))_final_dailyData",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
            "location": "HealthKitManager.swift:2319",
            "message": "Final dailySleepData state after recalculateWeeklySleepStatistics",
            "data": [
                "totalRecords": newDailySleepData.count,
                "healthKitDays": healthKitDays,
                "manualDays": manualDays,
                "estimatedDays": estimatedDays,
                "noDataDays": noDataDays,
                "records": newDailySleepData.map { [
                    "date": ISO8601DateFormatter().string(from: $0.date),
                    "duration": $0.duration,
                    "durationHours": $0.duration / 3600,
                    "source": String(describing: $0.source)
                ]}
            ],
            "sessionId": "debug-session",
            "runId": "run1",
            "hypothesisId": "H5"
        ]
        if let jsonData = try? JSONSerialization.data(withJSONObject: finalLogData),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            let logPath = "/Users/andai/Documents/Healthapp/.cursor/debug.log"
            let fileManager = FileManager.default
            if !fileManager.fileExists(atPath: logPath) {
                let logDir = (logPath as NSString).deletingLastPathComponent
                try? fileManager.createDirectory(atPath: logDir, withIntermediateDirectories: true, attributes: nil)
                fileManager.createFile(atPath: logPath, contents: nil, attributes: nil)
            }
            if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                fileHandle.seekToEndOfFile()
                fileHandle.write((jsonString + "\n").data(using: .utf8)!)
                fileHandle.closeFile()
            } else {
                try? jsonString.write(toFile: logPath, atomically: false, encoding: .utf8)
            }
        }
        // #endregion
        
        // Calculate weekly average from available data
        if !dailySleepDurations.isEmpty {
            let avgDuration = dailySleepDurations.reduce(0, +) / Double(dailySleepDurations.count)
            let minDuration = dailySleepDurations.min() ?? 0
            let maxDuration = dailySleepDurations.max() ?? 0
            
            AppLogger.info("[SLEEP_STATS] 📈 Stats - Avg: \(String(format: "%.1f", avgDuration/3600))h, Min: \(String(format: "%.1f", minDuration/3600))h, Max: \(String(format: "%.1f", maxDuration/3600))h", category: .health)
            
            self.weekAverageSleep = avgDuration
        }
        
        // ✅ FIX: Update lastNightSleep if today's data exists in dailySleepData
        // This keeps the FAB in sync with the weekly analysis
        let today = calendar.startOfDay(for: now)
        if let todayRecord = newDailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) }),
           todayRecord.duration > 0 {
            
            // ✅ FIX: Check if sleep is ongoing (incomplete data)
            let isOngoing = isSleepOngoing(todayRecord: todayRecord, now: now, calendar: calendar)
            
            if isOngoing {
                // Sleep is ongoing - don't use incomplete data for "last night"
                // Instead, use yesterday's complete sleep data if available
                AppLogger.info("[SLEEP_STATS] ⚠️ Sleep is ongoing - not using incomplete data for 'last night' (duration: \(String(format: "%.1f", todayRecord.duration/3600))h)", category: .health)
                
                // Try to find yesterday's complete sleep data
                if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                   let yesterdayRecord = newDailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: yesterday) && $0.duration > 0 }) {
                    // Use yesterday's complete sleep data
                    let hoursSlept = yesterdayRecord.duration / 3600.0
                    let targetSleep = AppConstants.Sleep.targetHours
                    let sleepDebt = max(0, targetSleep - yesterdayRecord.duration)
                    let sleepQuality: String
                    if yesterdayRecord.source == .healthKit {
                        sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                    } else if yesterdayRecord.source == .manual {
                        if hoursSlept >= 8.0 {
                            sleepQuality = "Good (manual)"
                        } else if hoursSlept >= 7.0 {
                            sleepQuality = "Fair (manual)"
                        } else if hoursSlept >= 6.0 {
                            sleepQuality = "Fair (manual)"
                        } else if hoursSlept >= 4.0 {
                            sleepQuality = "Poor (manual)"
                        } else {
                            sleepQuality = "Very Poor (manual)"
                        }
                    } else {
                        sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                    }
                    
                    self.lastNightSleep = yesterdayRecord.duration
                    self.lastNightActualSleep = yesterdayRecord.duration
                    self.sleepQuality = sleepQuality
                    self.sleepDebt = sleepDebt
                    // ✅ FIX: Only update bedtime/wakeTime if they exist in the record
                    // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                    if let bedtime = yesterdayRecord.bedtime {
                        self.lastNightBedtime = bedtime
                    }
                    if let wakeTime = yesterdayRecord.wakeTime {
                        self.todayWakeTime = wakeTime
                    }
                    if let efficiency = yesterdayRecord.efficiency {
                        self.sleepEfficiency = efficiency
                    } else {
                        self.sleepEfficiency = 0.85
                    }
                    
                    AppLogger.info("[SLEEP_STATS] ✅ Using yesterday's complete sleep data: \(String(format: "%.1f", hoursSlept))h, quality: \(sleepQuality)", category: .health)
                } else {
                    // No yesterday's data - show "Still sleeping" or "No data"
                    self.lastNightSleep = 0
                    self.lastNightActualSleep = 0
                    self.sleepQuality = "Still sleeping"
                    self.sleepDebt = 0
                    // ✅ FIX: Only update bedtime if it exists in the record
                    // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                    if let bedtime = todayRecord.bedtime {
                        self.lastNightBedtime = bedtime // Keep bedtime for potential timeline use
                    }
                    self.todayWakeTime = nil // No wake time yet
                    self.sleepEfficiency = 0.0
                    
                    AppLogger.info("[SLEEP_STATS] 💤 Sleep is ongoing - showing 'Still sleeping' (no yesterday's data available)", category: .health)
                }
            } else {
                // Complete sleep data - use it normally
                let hoursSlept = todayRecord.duration / 3600.0
                let targetSleep = AppConstants.Sleep.targetHours
                let sleepDebt = max(0, targetSleep - todayRecord.duration)
                
                // Determine sleep quality based on source
                let sleepQuality: String
                if todayRecord.source == .healthKit {
                    // HealthKit data - use standard quality calculation
                    sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                } else if todayRecord.source == .manual {
                    // Manual entry - add "(manual)" suffix
                    if hoursSlept >= 8.0 {
                        sleepQuality = "Good (manual)"
                    } else if hoursSlept >= 7.0 {
                        sleepQuality = "Fair (manual)"
                    } else if hoursSlept >= 6.0 {
                        sleepQuality = "Fair (manual)"
                    } else if hoursSlept >= 4.0 {
                        sleepQuality = "Poor (manual)"
                    } else {
                        sleepQuality = "Very Poor (manual)"
                    }
                } else {
                    // Should not happen, but handle gracefully
                    sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                }
                
                // Update properties to keep FAB in sync
                self.lastNightSleep = todayRecord.duration
                self.lastNightActualSleep = todayRecord.duration
                self.sleepQuality = sleepQuality
                self.sleepDebt = sleepDebt
                // ✅ FIX: Only update bedtime/wakeTime if they exist in the record
                // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                if let bedtime = todayRecord.bedtime {
                    self.lastNightBedtime = bedtime
                }
                if let wakeTime = todayRecord.wakeTime {
                    self.todayWakeTime = wakeTime
                }
                
                // Set sleep efficiency if available, otherwise use default
                if let efficiency = todayRecord.efficiency {
                    self.sleepEfficiency = efficiency
                } else {
                    // Default efficiency: 85% for manual entries, calculate for HealthKit if possible
                    if todayRecord.source == .manual {
                        self.sleepEfficiency = 0.85
                    } else {
                        // For HealthKit, we don't have efficiency in DailySleepRecord
                        // Keep existing efficiency or use default
                        if self.sleepEfficiency == 0 {
                            self.sleepEfficiency = 0.85
                        }
                    }
                }
                
                AppLogger.info("[SLEEP_STATS] ✅ Updated lastNightSleep from dailySleepData: \(String(format: "%.1f", hoursSlept))h, source: \(todayRecord.source), quality: \(sleepQuality)", category: .health)
            }
        } else {
            // ✅ FIX: If no today's data exists, check if current lastNightSleep is from yesterday
            // If it's from yesterday and we're looking for today's data, clear it to show "No data"
            if let bedtime = self.lastNightBedtime {
                let bedtimeDay = calendar.startOfDay(for: bedtime)
                let isBedtimeFromYesterday = bedtimeDay < today
                
                // If bedtime is from yesterday and we're still before the wake time set in the profile,
                // clear the sleep data to show "No data" instead of yesterday's data
                let typicalWakeTime = UserPreferencesManager.shared.wakeTime
                let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                          minute: calendar.component(.minute, from: typicalWakeTime),
                                                          second: 0,
                                                          of: now) ?? now
                let isEarlyMorning = now < typicalWakeTimeToday
                
                if isBedtimeFromYesterday && isEarlyMorning {
                    // Clear yesterday's data - no sleep data for today yet
                    self.lastNightSleep = 0
                    self.lastNightActualSleep = 0
                    self.sleepQuality = "No data"
                    self.sleepDebt = 0
                    self.lastNightBedtime = nil
                    self.todayWakeTime = nil
                    self.sleepEfficiency = 0.0
                    
                    AppLogger.info("[SLEEP_STATS] ✅ Cleared yesterday's sleep data - no data for today yet (current time: \(now), bedtime was: \(bedtime))", category: .health)
                }
            }
        }
        
        // Force UI update
        self.objectWillChange.send()
    }
    
    private func calculateSleepStatistics(allSamples: [HKCategorySample], actualSleepSamples: [HKCategorySample]) {
        AppLogger.info("[SLEEP_STATS] 📊 Calculating sleep statistics", category: .health)

        let calendar = Calendar.current
        let now = Date()

        // Create array for the last 7 days
        var newDailySleepData: [DailySleepRecord] = []
        var dailySleepDurations: [Double] = []

        // Group sleep samples by sleep date (the night the sleep started)
        // For cross-midnight sleep, all samples belong to the night they started
        // Strategy: Group samples that are part of the same sleep session together
        // A sleep session is defined as samples that are within 4 hours of each other
        
        // First, identify sleep sessions by grouping samples that are close together
        let sortedSamples = actualSleepSamples.sorted { $0.startDate < $1.startDate }
        var sleepSessions: [[HKCategorySample]] = []
        var currentSession: [HKCategorySample] = []
        
        for sample in sortedSamples {
            if let lastSample = currentSession.last {
                let gap = sample.startDate.timeIntervalSince(lastSample.endDate)
                if gap > 4 * 3600 { // 4 hour gap indicates new session
                    sleepSessions.append(currentSession)
                    currentSession = [sample]
                } else {
                    currentSession.append(sample)
                }
            } else {
                currentSession.append(sample)
            }
        }
        if !currentSession.isEmpty {
            sleepSessions.append(currentSession)
        }
        
        // Now group each session by the date of the night it started
        // For each session, use the earliest start time to determine which day it belongs to
        var groupedByDate: [Date: [HKCategorySample]] = [:]
        
        for session in sleepSessions {
            guard let sessionStart = session.first?.startDate,
                  let sessionEnd = session.last?.endDate else { continue }
            
            let sessionStartDay = calendar.startOfDay(for: sessionStart)
            let sessionEndDay = calendar.startOfDay(for: sessionEnd)
            let startHour = calendar.component(.hour, from: sessionStart)
            let endHour = calendar.component(.hour, from: sessionEnd)
            
            // Group sleep by the day you wake up (standard sleep tracking convention)
            // Sleep that starts Friday night and ends Saturday morning belongs to Saturday
            let targetDay: Date
            if sessionEndDay > sessionStartDay {
                // Sleep crosses midnight - belongs to the day you wake up
                targetDay = sessionEndDay
            } else if startHour >= 18 {
                // Sleep starting after 6 PM on same day - belongs to next day (the day you wake up)
                targetDay = calendar.date(byAdding: .day, value: 1, to: sessionStartDay) ?? sessionStartDay
            } else if startHour < 6 && endHour >= 6 {
                // Sleep starting before 6 AM and ending after 6 AM on same day
                // This is likely sleep that started the previous night - assign to the day it started
                // But if it's a long session (likely main sleep), assign to wake-up day
                let duration = sessionEnd.timeIntervalSince(sessionStart) / 3600.0
                if duration >= 4.0 {
                    // ✅ FIX: Long sleep session - belongs to the day you wake up (current day)
                    targetDay = sessionEndDay  // Fixed: was sessionStartDay
                } else {
                    // Short nap - belongs to the day it started
                    targetDay = sessionStartDay
                }
            } else {
                // Daytime sleep/nap - belongs to the day it started
                targetDay = sessionStartDay
            }
            
            // Log session grouping for debugging with enhanced details
            let sessionDuration = sessionEnd.timeIntervalSince(sessionStart) / 3600.0
            let targetDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: targetDay) - 1]
            let startDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: sessionStartDay) - 1]
            let endDayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: sessionEndDay) - 1]
            #if DEBUG
            AppLogger.info("[SLEEP_GROUPING] 📅 Session: \(DateFormatterCache.shortDateTime.string(from: sessionStart)) (\(startDayName)) → \(DateFormatterCache.shortDateTime.string(from: sessionEnd)) (\(endDayName)) (\(String(format: "%.1f", sessionDuration))h) → Assigned to \(targetDayName) (\(DateFormatterCache.shortDate.string(from: targetDay)))", category: .health)
            #endif
            
            // Add all samples from this session to the target day
            if groupedByDate[targetDay] == nil {
                groupedByDate[targetDay] = []
            }
            groupedByDate[targetDay]?.append(contentsOf: session)
        }

        // Debug: Log what dates we have data for with details
        let availableDates = Array(groupedByDate.keys).sorted()
        AppLogger.info("[SLEEP_STATS] 🔍 Available sleep dates: \(availableDates.count) days with data", category: .health)
        for (date, samples) in groupedByDate.sorted(by: { $0.key < $1.key }) {
            let dayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: date) - 1]
            let totalDuration = calculateUnionOfIntervals(
                intervals: samples.map { (start: $0.startDate, end: $0.endDate) }
            ) / 3600.0
            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .short
            AppLogger.info("[SLEEP_STATS]   📅 \(dayName) \(dateFormatter.string(from: date)): \(samples.count) samples, \(String(format: "%.1f", totalDuration))h", category: .health)
        }

        // Sample grouping logs removed for cleaner output

        // Process each of the last 7 days
        for dayOffset in 0..<7 {
            guard let targetDate = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let dayStart = calendar.startOfDay(for: targetDate)

            // Find sleep data for this date
            var dayRecord: DailySleepRecord

            let dayName = DateFormatter().weekdaySymbols[calendar.component(.weekday, from: dayStart) - 1]
            AppLogger.info("[SLEEP_STATS] 🔍 Day \(dayOffset) (\(dayName)): Looking for sleep data for: \(dayStart)", category: .health)

            // Priority: HealthKit data > Manual entry
            // Check for HealthKit data first (HealthKit takes precedence)
            let manualEntry = ManualSleepManager.shared.getSleepEntry(for: dayStart)
            
            // Check persisted HealthKit data first
            let dateKey = formatDateKey(dayStart)
            let persistedData = persistedHealthKitSleepData[dateKey]
            
            if let samplesForDate = groupedByDate[dayStart] {
                // Use HealthKit data (preferred over manual)
                // ✅ FIX: Delete manual entry if it exists, since HealthKit data takes precedence
                if let manualEntry = manualEntry {
                    let dateStr = DateFormatterCache.shortDate.string(from: dayStart)
                    AppLogger.warning("[SLEEP_SYNC] ⚠️ HealthKit data found for \(dateStr) - REPLACING manual entry (\(String(format: "%.1f", manualEntry.sleepDurationHours))h)", category: .health)
                    
                    // Delete the manual entry to prevent conflicts
                    ManualSleepManager.shared.deleteSleepEntry(manualEntry)
                    AppLogger.info("[SLEEP_SYNC] 🗑️ Deleted manual entry for \(dateStr) (replaced by HealthKit data)", category: .health)
                }
                
                // Calculate union of intervals to avoid double-counting overlapping samples
                let dailyTotal = calculateUnionOfIntervals(
                    intervals: samplesForDate.map { (start: $0.startDate, end: $0.endDate) }
                )

                // Find bedtime and wake time
                let sortedSamples = samplesForDate.sorted { $0.startDate < $1.startDate }
                let bedtime = sortedSamples.first?.startDate
                let wakeTime = sortedSamples.last?.endDate
                let dailyEfficiency = calculateDailySleepEfficiency(
                    allSamples: allSamples,
                    sessionStart: bedtime ?? dayStart,
                    sessionEnd: wakeTime ?? dayStart,
                    actualSleepDuration: dailyTotal
                )
                
                // Calculate sleep quality from duration
                let hoursSlept = dailyTotal / 3600.0
                let quality = calculateSleepQualityFromHours(hoursSlept)
                
                // Persist HealthKit data (hours, quality, and wake times)
                persistHealthKitSleepData(
                    date: dayStart,
                    durationHours: hoursSlept,
                    quality: quality,
                    wakeTime: wakeTime,
                    bedtime: bedtime,
                    efficiency: dailyEfficiency
                )

                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: dailyTotal,
                    bedtime: bedtime,
                    wakeTime: wakeTime,
                    efficiency: dailyEfficiency,
                    deepSleepPercent: calculateDailySleepStagePercentages(samples: samplesForDate, totalSleepDuration: dailyTotal).deep,
                    remSleepPercent: calculateDailySleepStagePercentages(samples: samplesForDate, totalSleepDuration: dailyTotal).rem,
                    source: .healthKit
                )

                dailySleepDurations.append(dailyTotal)

                let hours = dailyTotal / 3600
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): \(String(format: "%.1f", hours))h (HealthKit - preferred)", category: .health)
                
            } else if let persisted = persistedData {
                // ✅ FIX: Use persisted HealthKit data BEFORE manual entries
                // HealthKit data (even persisted) should take precedence over manual entries
                // Manual entries are only used when there's no HealthKit data at all
                let duration = persisted.durationHours * 3600.0
                
                // ✅ NEW: Delete manual entry if persisted HealthKit data exists
                if let manualEntry = manualEntry {
                    let dateStr = DateFormatterCache.shortDate.string(from: dayStart)
                    AppLogger.warning("[SLEEP_SYNC] ⚠️ Persisted HealthKit data found for \(dateStr) - REPLACING manual entry (\(String(format: "%.1f", manualEntry.sleepDurationHours))h)", category: .health)
                    
                    // Delete the manual entry to prevent conflicts
                    ManualSleepManager.shared.deleteSleepEntry(manualEntry)
                    AppLogger.info("[SLEEP_SYNC] 🗑️ Deleted manual entry for \(dateStr) (replaced by persisted HealthKit data)", category: .health)
                }
                
                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: duration,
                    bedtime: persisted.bedtime,
                    wakeTime: persisted.wakeTime,
                    efficiency: persisted.efficiency,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .healthKit
                )
                
                dailySleepDurations.append(duration)
                
                #if DEBUG
                let wakeTimeStr = persisted.wakeTime != nil ? DateFormatterCache.shortTime.string(from: persisted.wakeTime!) : "nil"
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): \(String(format: "%.1f", persisted.durationHours))h (Persisted HealthKit - preferred over manual), wakeTime: \(wakeTimeStr)", category: .health)
                #endif
                
            } else if let manual = manualEntry {
                // ✅ FIX: Manual entries should only be used when there's NO HealthKit data
                // Manual entries are user-provided overrides, but only when HealthKit data doesn't exist
                AppLogger.info("🔍 [DEBUG_H1] Manual entry found, no HealthKit data available for \(dayName)", category: .health)
                
                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: manual.sleepDuration,
                    bedtime: manual.bedtime,
                    wakeTime: manual.wakeTime,
                    efficiency: nil,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .manual
                )
                
                dailySleepDurations.append(manual.sleepDuration)
                
                let hours = manual.sleepDuration / 3600
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): \(String(format: "%.1f", hours))h (Manual - no HealthKit data)", category: .health)

            } else {
                // No data for this day
                dayRecord = DailySleepRecord(
                    date: dayStart,
                    duration: 0,
                    bedtime: nil,
                    wakeTime: nil,
                    efficiency: nil,
                    deepSleepPercent: nil,
                    remSleepPercent: nil,
                    source: .none
                )

                #if DEBUG
                AppLogger.info("[SLEEP_STATS] 📅 \(dayStart): No data", category: .health)
                #endif
            }

            newDailySleepData.append(dayRecord)
        }

        // Sort by date (oldest first for chart display)
        newDailySleepData.sort { $0.date < $1.date }
        self.dailySleepData = newDailySleepData

        // Calculate weekly average from available data
        if !dailySleepDurations.isEmpty {
            let avgDuration = dailySleepDurations.reduce(0, +) / Double(dailySleepDurations.count)
            let minDuration = dailySleepDurations.min() ?? 0
            let maxDuration = dailySleepDurations.max() ?? 0

            AppLogger.info("[SLEEP_STATS] 📈 Stats - Avg: \(String(format: "%.1f", avgDuration/3600))h, Min: \(String(format: "%.1f", minDuration/3600))h, Max: \(String(format: "%.1f", maxDuration/3600))h", category: .health)

            // Store weekly average for trend analysis
            self.weekAverageSleep = avgDuration
        }
        
        // ✅ FIX: Update lastNightSleep if today's data exists in dailySleepData
        // This keeps the FAB in sync with the weekly analysis
        // This is especially important when analyzeLastNightSleep() fails to find a session
        // but calculateSleepStatistics() still has the correct data
        let today = calendar.startOfDay(for: now)
        if let todayRecord = newDailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) }),
           todayRecord.duration > 0 {
            
            // ✅ FIX: Check if sleep is ongoing (incomplete data)
            let isOngoing = isSleepOngoing(todayRecord: todayRecord, now: now, calendar: calendar)
            
            if isOngoing {
                // Sleep is ongoing - don't use incomplete data for "last night"
                // Instead, use yesterday's complete sleep data if available
                AppLogger.info("[SLEEP_STATS] ⚠️ Sleep is ongoing - not using incomplete data for 'last night' (duration: \(String(format: "%.1f", todayRecord.duration/3600))h)", category: .health)
                
                // Try to find yesterday's complete sleep data
                if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                   let yesterdayRecord = newDailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: yesterday) && $0.duration > 0 }) {
                    // Use yesterday's complete sleep data
                    let hoursSlept = yesterdayRecord.duration / 3600.0
                    let targetSleep = AppConstants.Sleep.targetHours
                    let sleepDebt = max(0, targetSleep - yesterdayRecord.duration)
                    let sleepQuality: String
                    if yesterdayRecord.source == .healthKit {
                        sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                    } else if yesterdayRecord.source == .manual {
                        if hoursSlept >= 8.0 {
                            sleepQuality = "Good (manual)"
                        } else if hoursSlept >= 7.0 {
                            sleepQuality = "Fair (manual)"
                        } else if hoursSlept >= 6.0 {
                            sleepQuality = "Fair (manual)"
                        } else if hoursSlept >= 4.0 {
                            sleepQuality = "Poor (manual)"
                        } else {
                            sleepQuality = "Very Poor (manual)"
                        }
                    } else {
                        sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                    }
                    
                    self.lastNightSleep = yesterdayRecord.duration
                    self.lastNightActualSleep = yesterdayRecord.duration
                    self.sleepQuality = sleepQuality
                    self.sleepDebt = sleepDebt
                    // ✅ FIX: Only update bedtime/wakeTime if they exist in the record
                    // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                    if let bedtime = yesterdayRecord.bedtime {
                        self.lastNightBedtime = bedtime
                    }
                    if let wakeTime = yesterdayRecord.wakeTime {
                        self.todayWakeTime = wakeTime
                    }
                    if let efficiency = yesterdayRecord.efficiency {
                        self.sleepEfficiency = efficiency
                    } else {
                        self.sleepEfficiency = 0.85
                    }
                    
                    AppLogger.info("[SLEEP_STATS] ✅ Using yesterday's complete sleep data: \(String(format: "%.1f", hoursSlept))h, quality: \(sleepQuality)", category: .health)
                } else {
                    // No yesterday's data - show "Still sleeping" or "No data"
                    self.lastNightSleep = 0
                    self.lastNightActualSleep = 0
                    self.sleepQuality = "Still sleeping"
                    self.sleepDebt = 0
                    // ✅ FIX: Only update bedtime if it exists in the record
                    // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                    if let bedtime = todayRecord.bedtime {
                        self.lastNightBedtime = bedtime // Keep bedtime for potential timeline use
                    }
                    self.todayWakeTime = nil // No wake time yet
                    self.sleepEfficiency = 0.0
                    
                    AppLogger.info("[SLEEP_STATS] 💤 Sleep is ongoing - showing 'Still sleeping' (no yesterday's data available)", category: .health)
                }
            } else {
                // Complete sleep data - use it normally
                let hoursSlept = todayRecord.duration / 3600.0
                let targetSleep = AppConstants.Sleep.targetHours
                let sleepDebt = max(0, targetSleep - todayRecord.duration)
                
                // Determine sleep quality based on source
                let sleepQuality: String
                if todayRecord.source == .healthKit {
                    // HealthKit data - use standard quality calculation
                    sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                } else if todayRecord.source == .manual {
                    // Manual entry - add "(manual)" suffix
                    if hoursSlept >= 8.0 {
                        sleepQuality = "Good (manual)"
                    } else if hoursSlept >= 7.0 {
                        sleepQuality = "Fair (manual)"
                    } else if hoursSlept >= 6.0 {
                        sleepQuality = "Fair (manual)"
                    } else if hoursSlept >= 4.0 {
                        sleepQuality = "Poor (manual)"
                    } else {
                        sleepQuality = "Very Poor (manual)"
                    }
                } else {
                    // Should not happen, but handle gracefully
                    sleepQuality = calculateSleepQualityFromHours(hoursSlept)
                }
                
                // Update properties to keep FAB in sync
                self.lastNightSleep = todayRecord.duration
                self.lastNightActualSleep = todayRecord.duration
                self.sleepQuality = sleepQuality
                self.sleepDebt = sleepDebt
                // ✅ FIX: Only update bedtime/wakeTime if they exist in the record
                // Don't overwrite with nil if record doesn't have times (e.g., persisted data)
                if let bedtime = todayRecord.bedtime {
                    self.lastNightBedtime = bedtime
                }
                if let wakeTime = todayRecord.wakeTime {
                    self.todayWakeTime = wakeTime
                }
                
                // Set sleep efficiency if available, otherwise use default
                if let efficiency = todayRecord.efficiency {
                    self.sleepEfficiency = efficiency
                } else {
                    // Default efficiency: 85% for manual entries, calculate for HealthKit if possible
                    if todayRecord.source == .manual {
                        self.sleepEfficiency = 0.85
                    } else {
                        // For HealthKit, we don't have efficiency in DailySleepRecord
                        // Keep existing efficiency or use default
                        if self.sleepEfficiency == 0 {
                            self.sleepEfficiency = 0.85
                        }
                    }
                }
                
                AppLogger.info("[SLEEP_STATS] ✅ Updated lastNightSleep from dailySleepData: \(String(format: "%.1f", hoursSlept))h, source: \(todayRecord.source), quality: \(sleepQuality)", category: .health)
            }
        } else {
            // ✅ FIX: If no today's data exists, check if current lastNightSleep is from yesterday
            // If it's from yesterday and we're looking for today's data, clear it to show "No data"
            if let bedtime = self.lastNightBedtime {
                let bedtimeDay = calendar.startOfDay(for: bedtime)
                let isBedtimeFromYesterday = bedtimeDay < today
                
                // If bedtime is from yesterday and we're still before the wake time set in the profile,
                // clear the sleep data to show "No data" instead of yesterday's data
                let typicalWakeTime = UserPreferencesManager.shared.wakeTime
                let typicalWakeTimeToday = calendar.date(bySettingHour: calendar.component(.hour, from: typicalWakeTime),
                                                          minute: calendar.component(.minute, from: typicalWakeTime),
                                                          second: 0,
                                                          of: now) ?? now
                let isEarlyMorning = now < typicalWakeTimeToday
                
                if isBedtimeFromYesterday && isEarlyMorning {
                    // Clear yesterday's data - no sleep data for today yet
                    self.lastNightSleep = 0
                    self.lastNightActualSleep = 0
                    self.sleepQuality = "No data"
                    self.sleepDebt = 0
                    self.lastNightBedtime = nil
                    self.todayWakeTime = nil
                    self.sleepEfficiency = 0.0
                    
                    AppLogger.info("[SLEEP_STATS] ✅ Cleared yesterday's sleep data - no data for today yet (current time: \(now), bedtime was: \(bedtime))", category: .health)
                }
            }
        }
    }

    private func loadWeekAverageSleep() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let calendar = Calendar.current
        let now = Date()
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else {
            AppLogger.error("Failed to calculate week ago date for sleep average", category: .health)
            return
        }

        let predicate = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample], error == nil else { return }

            DispatchQueue.main.async {
                guard let self = self else { return }

                // Filter for actual sleep samples
                let sleepSamples = samples.filter { sample in
                    if #available(iOS 16.0, *) {
                        return sample.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    } else {
                        return sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue
                    }
                }

                if !sleepSamples.isEmpty {
                    let totalSleep = sleepSamples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                    self.weekAverageSleep = totalSleep / 7.0

                    // Determine sleep trend
                    if self.lastNightSleep > self.weekAverageSleep * 1.1 {
                        self.sleepTrend = .better
                    } else if self.lastNightSleep < self.weekAverageSleep * 0.9 {
                        self.sleepTrend = .worse
                    } else {
                        self.sleepTrend = .neutral
                    }

                    AppLogger.info("7-day average sleep: \(self.formatDuration(self.weekAverageSleep)), Trend: \(self.sleepTrend)", category: .health)
                }
            }
        }

        healthStore.execute(query)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(seconds)
    }

    private func loadMorningHRV() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let calendar = Calendar.current
        let now = Date()

        // Get HRV from first 2 hours after wake
        let effectiveWakeTime = getEffectiveWakeTime()
        guard let twoHoursAfterWake = calendar.date(byAdding: .hour, value: 2, to: effectiveWakeTime) else {
            AppLogger.error("Failed to calculate 2 hours after wake time", category: .health)
            return
        }

        let predicate = HKQuery.predicateForSamples(withStart: effectiveWakeTime, end: min(twoHoursAfterWake, now), options: .strictEndDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        let query = HKSampleQuery(sampleType: hrvType, predicate: predicate, limit: 1, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                AppLogger.info("No morning HRV data available", category: .health)
                return
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.morningHRV = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
                self.heartRateVariability = self.morningHRV

                // Calculate recovery score based on HRV baseline
                if self.hrvBaseline > 0 {
                    let hrvRatio = self.morningHRV / self.hrvBaseline

                    if hrvRatio >= 1.1 {
                        self.recoveryScore = .excellent
                    } else if hrvRatio >= 0.95 {
                        self.recoveryScore = .good
                    } else if hrvRatio >= 0.85 {
                        self.recoveryScore = .fair
                    } else {
                        self.recoveryScore = .poor
                    }

                    AppLogger.success("Morning HRV: \(String(format: "%.1f", self.morningHRV))ms, Baseline: \(String(format: "%.1f", self.hrvBaseline))ms, Recovery: \(self.recoveryScore.description)", category: .health)
                }
            }
        }

        healthStore.execute(query)
    }

    private func loadHRVBaseline() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let calendar = Calendar.current
        let now = Date()
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else {
            AppLogger.error("Failed to calculate week ago date for HRV baseline", category: .health)
            return
        }

        let predicate = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictEndDate)

        let query = HKStatisticsQuery(quantityType: hrvType, quantitySamplePredicate: predicate, options: .discreteAverage) { [weak self] _, statistics, error in
            guard let average = statistics?.averageQuantity(), error == nil else {
                AppLogger.info("No HRV baseline data available", category: .health)
                return
            }

            DispatchQueue.main.async {
                self?.hrvBaseline = average.doubleValue(for: HKUnit.secondUnit(with: .milli))
                AppLogger.info("7-day HRV baseline: \(String(format: "%.1f", self?.hrvBaseline ?? 0))ms", category: .health)
            }
        }

        healthStore.execute(query)
    }

    private func loadRestingHeartRate() {
        guard let rhrType = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else { return }

        let now = Date()
        guard let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now) else {
            AppLogger.error("Failed to calculate yesterday's date for resting heart rate", category: .health)
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: rhrType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                AppLogger.warning("Error loading resting heart rate: \(error?.localizedDescription ?? "No data available")", category: .health)
                return
            }

            DispatchQueue.main.async {
                self?.restingHeartRate = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
            }
        }

        healthStore.execute(query)
    }

    /// Bypasses throttling to ensure current data for user-requested access
    /// Loads workout data for the last 7 days
    func loadFreshExerciseData() {
        AppLogger.info("🏃 [HEALTHKIT_MANAGER] User opened Exercise FAB - loading fresh exercise data", category: .health)
        
        // Reset workout data sync timer to allow immediate refresh
        lastWorkoutDataSyncTime = nil
        
        // Load fresh workout data if we're authorized
        if authorizationStatus == .sharingAuthorized {
            loadWorkoutDataForLast7Days()
        } else {
            AppLogger.info("[HEALTHKIT_MANAGER] ⚠️ Not authorized for workout data", category: .health)
        }
    }
    
    /// Load workout data for the last 7 days
    private func loadWorkoutDataForLast7Days() {
        AppLogger.info("[WORKOUT_DATA] 💪 Starting 7-day workout data load", category: .health)
        
        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.error("[WORKOUT_DATA] ❌ Failed to create workout type", category: .health)
            return
        }
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        guard let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) else {
            return
        }
        
        // Query workouts from the last 7 days
        let predicate = HKQuery.predicateForSamples(withStart: sixDaysAgo, end: now, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        
        // Query up to 100 workouts (enough for 7 days)
        let query = HKSampleQuery(sampleType: workoutType, predicate: predicate, limit: 100, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in
            
            if let error = error {
                AppLogger.error("[WORKOUT_DATA] ❌ Failed to load 7-day workout data: \(error.localizedDescription)", category: .health)
                return
            }
            
            guard let self = self else { return }
            
            guard let workouts = samples as? [HKWorkout] else {
                AppLogger.info("[WORKOUT_DATA] 📭 No workouts found in last 7 days", category: .health)
                return
            }
            
            AppLogger.info("[WORKOUT_DATA] ✅ Found \(workouts.count) workouts in last 7 days", category: .health)
            
            // Process workouts to classify intensity and store in ExerciseTrackingManager
            Task {
                await self.processWorkoutsForIntensityTracking(workouts: workouts)
            }
        }
        
        AppLogger.info("[WORKOUT_DATA] 🚀 Executing 7-day workout data query", category: .health)
        healthStore.execute(query)
    }
    
    private func loadWorkoutData() {
        AppLogger.info("[WORKOUT_DATA] 💪 Starting workout data load", category: .health)

        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.error("[WORKOUT_DATA] ❌ Failed to create workout type", category: .health)
            return
        }

        // Throttle workout data queries to reduce battery usage
        let now = Date()
        if let lastSync = lastWorkoutDataSyncTime, now.timeIntervalSince(lastSync) < minimumWorkoutSyncInterval {
            let secondsSinceLastSync = Int(now.timeIntervalSince(lastSync))
            #if DEBUG
            AppLogger.debug("[WORKOUT_DATA] 🚫 Throttling workout query - last sync \(secondsSinceLastSync)s ago (minimum: \(Int(minimumWorkoutSyncInterval))s)", category: .health)
            #endif
            return
        }
        lastWorkoutDataSyncTime = now

        // Check authorization for workout data
        let authStatus = healthStore.authorizationStatus(for: workoutType)
        AppLogger.info("[WORKOUT_DATA] 📊 Workout data authorization: \(authStatus.rawValue)", category: .health)

        // Optimize: Only query today's workouts (not last 24 hours)
        // This reduces query size and processing time
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: today, end: now, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        
        // Limit query to 20 workouts max (more than enough for a single day)
        // This significantly reduces CPU and memory usage
        let query = HKSampleQuery(sampleType: workoutType, predicate: predicate, limit: 20, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in

            if let error = error {
                AppLogger.error("[WORKOUT_DATA] ❌ Query error: \(error.localizedDescription)", category: .health)
                DispatchQueue.main.async {
                    self?.hasRecentWorkout = false
                    self?.lastWorkoutDate = nil
                    self?.todayExerciseDuration = 0
                    self?.todayWorkoutStartTime = nil
                    self?.todayWorkoutEndTime = nil
                }
                return
            }

            guard let self = self else { return }
            
            guard let workouts = samples as? [HKWorkout] else {
                DispatchQueue.main.async {
                    self.hasRecentWorkout = false
                    self.lastWorkoutDate = nil
                    self.todayExerciseDuration = 0
                    self.todayWorkoutStartTime = nil
                    self.todayWorkoutEndTime = nil
                    AppLogger.info("[WORKOUT_DATA] ℹ️ No workouts found today", category: .health)
                }
                return
            }
            
            // All workouts are already from today (query is filtered)
            let totalDuration = workouts.reduce(0.0) { total, workout in
                total + workout.duration
            }
            
            DispatchQueue.main.async {
                self.todayExerciseDuration = totalDuration
                
                if let lastWorkout = workouts.first {
                    self.hasRecentWorkout = true
                    self.lastWorkoutDate = lastWorkout.endDate
                    // ✅ FIX: Store workout start/end times for timeline visualization
                    // Use earliest start time and latest end time to cover all workouts
                    self.todayWorkoutStartTime = workouts.map { $0.startDate }.min()
                    self.todayWorkoutEndTime = workouts.map { $0.endDate }.max()
                    AppLogger.success("[WORKOUT_DATA] ✅ Found \(workouts.count) workouts today, total duration: \(Int(totalDuration/60))min", category: .health)
                } else {
                    self.hasRecentWorkout = false
                    self.lastWorkoutDate = nil
                    self.todayWorkoutStartTime = nil
                    self.todayWorkoutEndTime = nil
                }
            }
            
            // Process workouts to classify intensity and store in ExerciseTrackingManager
            Task {
                await self.processWorkoutsForIntensityTracking(workouts: workouts)
            }
        }

        AppLogger.info("[WORKOUT_DATA] 🚀 Executing workout data query", category: .health)
        healthStore.execute(query)
    }
    
    /// Process workouts to classify intensity and store in ExerciseTrackingManager
    private func processWorkoutsForIntensityTracking(workouts: [HKWorkout]) async {
        var userAge = UserPreferencesManager.shared.userAge
        
        // Try to get age from HealthKit if not set
        if userAge == nil {
            AppLogger.info("[WORKOUT_INTENSITY] 🔍 User age not set - attempting to fetch from HealthKit", category: .health)
            if let ageFromHealthKit = await getAgeFromHealthKit() {
                await MainActor.run {
                    UserPreferencesManager.shared.userAge = ageFromHealthKit
                }
                userAge = ageFromHealthKit
                AppLogger.success("[WORKOUT_INTENSITY] ✅ Retrieved age from HealthKit: \(ageFromHealthKit) years", category: .health)
            }
        }
        
        guard let finalUserAge = userAge else {
            AppLogger.warning("[WORKOUT_INTENSITY] ⚠️ User age not set and could not be retrieved from HealthKit - cannot classify workout intensity", category: .health)
            return
        }
        
        let calculator = HeartRateZoneCalculator.shared
        let trackingManager = ExerciseTrackingManager.shared
        
        for workout in workouts {
            // Check if we already have this workout stored
            let workoutId = workout.uuid.uuidString
            let existingSessions = trackingManager.getAllSessions()
            if let existingSession = existingSessions.first(where: { $0.healthKitWorkoutId == workoutId }) {
                // ✅ FIX: Skip re-processing if existing session already has valid intensity durations
                // This prevents data loss when workouts are re-synced but heart rate data is unavailable
                if existingSession.moderateDuration > 0 || existingSession.vigorousDuration > 0 {
                    AppLogger.debug("[WORKOUT_INTENSITY] ⏭️ Skipping workout \(workoutId) - already processed with valid intensity data (M=\(existingSession.moderateDurationMinutes)m, V=\(existingSession.vigorousDurationMinutes)m)", category: .health)
                    continue
                } else {
                    // Existing session has no intensity data, re-process to try to get it
                    AppLogger.info("[WORKOUT_INTENSITY] 🔄 Re-processing workout \(workoutId) - existing session has no intensity data", category: .health)
                }
            }
            
            // ✅ FIX: Get heart rate samples (not just average)
            let heartRateSamples = await getHeartRateSamplesDuringWorkout(workout: workout)
            
            // Calculate intensity durations from samples
            let (moderateDuration, vigorousDuration) = calculateIntensityDurations(
                from: heartRateSamples,
                age: finalUserAge
            )
            
            // Calculate average heart rate for display
            let averageHeartRate: Double?
            if !heartRateSamples.isEmpty {
                let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
                let totalHeartRate = heartRateSamples.reduce(0.0) { sum, sample in
                    sum + sample.quantity.doubleValue(for: heartRateUnit)
                }
                averageHeartRate = totalHeartRate / Double(heartRateSamples.count)
            } else {
                averageHeartRate = nil
            }
            
            // Determine dominant intensity (for backward compatibility)
            let intensity: ExerciseIntensity
            if let heartRate = averageHeartRate {
                intensity = calculator.classifyIntensity(averageHeartRate: heartRate, age: finalUserAge)
            } else {
                intensity = .unknown
            }
            
            AppLogger.info("[WORKOUT_INTENSITY] 📊 Workout \(workoutId): Moderate=\(Int(moderateDuration/60))m, Vigorous=\(Int(vigorousDuration/60))m, Avg HR=\(averageHeartRate != nil ? String(format: "%.1f", averageHeartRate!) : "nil") bpm", category: .health)
            
            // Get activity type name
            let activityTypeName = getWorkoutActivityTypeName(workout.workoutActivityType)
            
            // Create exercise session with intensity durations
            let session = ExerciseSession(
                startDate: workout.startDate,
                duration: workout.duration,
                intensity: intensity,
                averageHeartRate: averageHeartRate,
                activityType: activityTypeName,
                source: .healthKit,
                healthKitWorkoutId: workoutId,
                moderateDuration: moderateDuration,
                vigorousDuration: vigorousDuration
            )
            
            // Store in ExerciseTrackingManager
            await MainActor.run {
                trackingManager.addExerciseSession(session)
            }
        }
        
        AppLogger.success("[WORKOUT_INTENSITY] ✅ Processed \(workouts.count) workouts for intensity tracking", category: .health)
    }
    
    /// Convert HKWorkoutActivityType to display name string
    private func getWorkoutActivityTypeName(_ activityType: HKWorkoutActivityType) -> String {
        switch activityType {
        case .running: return "Running"
        case .walking: return "Walking"
        case .cycling: return "Cycling"
        case .swimming: return "Swimming"
        case .yoga: return "Yoga"
        case .functionalStrengthTraining: return "Strength Training"
        case .coreTraining: return "Core Training"
        case .flexibility: return "Stretching"
        case .mindAndBody: return "Mind & Body"
        case .dance: return "Dance"
        case .other: return "Workout"
        default: return "Exercise"
        }
    }
    
    /// Get heart rate samples during a workout (returns all samples for zone analysis)
    /// - Parameter workout: The HKWorkout to get heart rate data for
    /// - Returns: Array of heart rate samples, or empty array if no data available
    func getHeartRateSamplesDuringWorkout(workout: HKWorkout) async -> [HKQuantitySample] {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            AppLogger.warning("[HEART_RATE] ❌ Heart rate type not available", category: .health)
            return []
        }
        
        // Check authorization (for logging only - iOS 18 bug makes this unreliable)
        let authStatus = healthStore.authorizationStatus(for: heartRateType)
        AppLogger.info("[HEART_RATE] 📊 Heart rate authorization status: \(authStatus.rawValue)", category: .health)
        
        // Query heart rate samples during workout time window
        let predicate = HKQuery.predicateForSamples(
            withStart: workout.startDate,
            end: workout.endDate,
            options: [] // Include samples that overlap with workout period
        )
        
        return await withCheckedContinuation { continuation in
            // Using HKSampleQuery (correct approach per HealthKit docs)
            let query = HKSampleQuery(
                sampleType: heartRateType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error = error {
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") {
                        AppLogger.error("[HEART_RATE] 🚨 Permission error - Heart rate access denied", category: .health)
                    } else {
                        AppLogger.error("[HEART_RATE] ❌ Error querying heart rate: \(error.localizedDescription)", category: .health)
                    }
                    continuation.resume(returning: [])
                    return
                }
                
                guard let heartRateSamples = samples as? [HKQuantitySample], !heartRateSamples.isEmpty else {
                    AppLogger.warning("[HEART_RATE] ⚠️ No heart rate data found for workout", category: .health)
                    continuation.resume(returning: [])
                    return
                }
                
                AppLogger.info("[HEART_RATE] ✅ Found \(heartRateSamples.count) heart rate samples", category: .health)
                continuation.resume(returning: heartRateSamples)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Calculate time spent in each intensity zone from heart rate samples
    /// - Parameters:
    ///   - heartRateSamples: Array of heart rate samples from the workout
    ///   - age: User's age in years
    /// - Returns: Tuple of (moderateDuration, vigorousDuration) in seconds
    func calculateIntensityDurations(
        from heartRateSamples: [HKQuantitySample],
        age: Int
    ) -> (moderate: TimeInterval, vigorous: TimeInterval) {
        guard !heartRateSamples.isEmpty else {
            return (0, 0)
        }
        
        let calculator = HeartRateZoneCalculator.shared
        let maxHR = Double(calculator.calculateMaxHeartRate(age: age))
        let moderateMin = maxHR * 0.50
        let moderateMax = maxHR * 0.70
        let vigorousMin = maxHR * 0.70
        let vigorousMax = maxHR * 0.85
        
        let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
        var moderateDuration: TimeInterval = 0
        var vigorousDuration: TimeInterval = 0
        
        // Process each heart rate sample
        for (index, sample) in heartRateSamples.enumerated() {
            let heartRate = sample.quantity.doubleValue(for: heartRateUnit)
            
            // Determine intensity zone for this sample
            let intensity: ExerciseIntensity
            if heartRate < moderateMin {
                intensity = .light
            } else if heartRate >= moderateMin && heartRate < vigorousMin {
                intensity = .moderate
            } else if heartRate >= vigorousMin && heartRate <= vigorousMax {
                intensity = .vigorous
            } else {
                // Above 85% - classify as vigorous
                intensity = .vigorous
            }
            
            // Calculate duration for this sample
            // Use time difference to next sample, or sample's own duration
            let sampleDuration: TimeInterval
            if index < heartRateSamples.count - 1 {
                // Time until next sample
                let nextSample = heartRateSamples[index + 1]
                sampleDuration = nextSample.startDate.timeIntervalSince(sample.startDate)
            } else {
                // Last sample: use sample's own duration
                let calculatedDuration = sample.endDate.timeIntervalSince(sample.startDate)
                // If sample has no duration, use a default interval
                sampleDuration = calculatedDuration > 0 ? calculatedDuration : 1.0
            }
            
            // Add to appropriate duration bucket
            switch intensity {
            case .moderate:
                moderateDuration += sampleDuration
            case .vigorous:
                vigorousDuration += sampleDuration
            case .light, .unknown:
                break
            }
        }
        
        AppLogger.info("[INTENSITY_CALC] 📊 Calculated durations - Moderate: \(Int(moderateDuration/60))m, Vigorous: \(Int(vigorousDuration/60))m", category: .health)
        return (moderateDuration, vigorousDuration)
    }
    
    /// Get average heart rate during a workout
    /// - Parameter workout: The HKWorkout to get heart rate data for
    /// - Returns: Average heart rate in bpm, or nil if no data available
    func getHeartRateDuringWorkout(workout: HKWorkout) async -> Double? {
        // Critical print statement that can't be filtered
        print("🔍 [HEART_RATE] METHOD CALLED - Starting heart rate query for workout: \(workout.uuid.uuidString)")
        AppLogger.info("[HEART_RATE] 🔍 Starting heart rate query for workout: \(workout.uuid.uuidString)", category: .health)
        AppLogger.info("[HEART_RATE]    - Workout start: \(DateFormatterCache.shortDateTime.string(from: workout.startDate))", category: .health)
        AppLogger.info("[HEART_RATE]    - Workout end: \(DateFormatterCache.shortDateTime.string(from: workout.endDate))", category: .health)
        AppLogger.info("[HEART_RATE]    - Duration: \(Int(workout.duration/60))min", category: .health)
        
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            AppLogger.warning("[HEART_RATE] ❌ Heart rate type not available", category: .health)
            return nil
        }
        AppLogger.info("[HEART_RATE] ✅ Heart rate type created", category: .health)
        
        // Check authorization (for logging only - iOS 18 bug makes this unreliable)
        let authStatus = healthStore.authorizationStatus(for: heartRateType)
        AppLogger.info("[HEART_RATE] 📊 Heart rate authorization status: \(authStatus.rawValue) (\(authStatus == .notDetermined ? "notDetermined" : authStatus == .sharingDenied ? "denied" : authStatus == .sharingAuthorized ? "authorized" : "unknown"))", category: .health)
        
        // iOS 18 bug: Authorization status is unreliable - attempt query regardless
        // If permissions are truly denied, the query will fail with a clear error
        if authStatus == .sharingDenied {
            AppLogger.warning("[HEART_RATE] ⚠️ Authorization shows denied, but will attempt query anyway (iOS 18 bug - status is unreliable)", category: .health)
            // Don't return - continue to attempt the query
        }
        
        // Query heart rate samples during workout time window
        // Use no strict option to include samples that overlap with workout period
        let predicate = HKQuery.predicateForSamples(
            withStart: workout.startDate,
            end: workout.endDate,
            options: [] // No strict option - include samples that overlap with workout period
        )
        
        AppLogger.info("[HEART_RATE] 📅 Query predicate: start=\(DateFormatterCache.shortDateTime.string(from: workout.startDate)), end=\(DateFormatterCache.shortDateTime.string(from: workout.endDate)), options=[]", category: .health)
        
        return await withCheckedContinuation { continuation in
            AppLogger.info("[HEART_RATE] 🔄 Creating HKSampleQuery for heart rate...", category: .health)
            
            let query = HKSampleQuery(
                sampleType: heartRateType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                AppLogger.info("[HEART_RATE] 📥 Heart rate query callback received", category: .health)
                AppLogger.info("[HEART_RATE]    - Samples: \(samples?.count ?? 0) items", category: .health)
                AppLogger.info("[HEART_RATE]    - Error: \(error?.localizedDescription ?? "none")", category: .health)
                
                if let error = error {
                    let nsError = error as NSError
                    AppLogger.error("[HEART_RATE] ❌ Error querying heart rate: \(error.localizedDescription)", category: .health)
                    AppLogger.error("[HEART_RATE]    - Domain: \(nsError.domain)", category: .health)
                    AppLogger.error("[HEART_RATE]    - Code: \(nsError.code)", category: .health)
                    AppLogger.error("[HEART_RATE]    - UserInfo: \(nsError.userInfo)", category: .health)
                    
                    // Check if this is a permission error
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") {
                        AppLogger.error("[HEART_RATE] 🚨 Permission error - Heart rate access truly denied", category: .health)
                    }
                    
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let heartRateSamples = samples as? [HKQuantitySample], !heartRateSamples.isEmpty else {
                    AppLogger.warning("[HEART_RATE] ⚠️ No heart rate data found for workout \(workout.uuid.uuidString)", category: .health)
                    AppLogger.warning("[HEART_RATE]    - Received \(samples?.count ?? 0) samples", category: .health)
                    
                    // Additional debugging: Check if samples exist but aren't heart rate
                    if let firstSample = samples?.first {
                        AppLogger.warning("[HEART_RATE]    - First sample type: \(type(of: firstSample))", category: .health)
                        AppLogger.warning("[HEART_RATE]    - Is HKQuantitySample? \(firstSample is HKQuantitySample)", category: .health)
                    }
                    
                    continuation.resume(returning: nil)
                    return
                }
                
                AppLogger.info("[HEART_RATE] ✅ Found \(heartRateSamples.count) heart rate samples", category: .health)
                
                // Log first few samples for debugging
                for (index, sample) in heartRateSamples.prefix(3).enumerated() {
                    let hrValue = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
                    AppLogger.info("[HEART_RATE]    [\(index)] HR: \(String(format: "%.1f", hrValue)) bpm at \(DateFormatterCache.shortDateTime.string(from: sample.startDate))", category: .health)
                }
                
                // Calculate average heart rate
                let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
                let totalHeartRate = heartRateSamples.reduce(0.0) { sum, sample in
                    sum + sample.quantity.doubleValue(for: heartRateUnit)
                }
                let averageHeartRate = totalHeartRate / Double(heartRateSamples.count)
                
                AppLogger.info("[HEART_RATE] ✅ Calculated average: \(String(format: "%.1f", averageHeartRate)) bpm from \(heartRateSamples.count) samples", category: .health)
                continuation.resume(returning: averageHeartRate)
            }
            
            AppLogger.info("[HEART_RATE] 🚀 Executing heart rate query...", category: .health)
            healthStore.execute(query)
            AppLogger.debug("[HEART_RATE] ✅ Heart rate query execution initiated", category: .health)
        }
    }
    
    /// Get average heart rate for a specific time range (for exercise feedback)
    /// - Parameters:
    ///   - startDate: Start of the time range
    ///   - endDate: End of the time range
    /// - Returns: Average heart rate in bpm, or nil if no data available
    func getHeartRateForTimeRange(startDate: Date, endDate: Date) async -> Double? {
        AppLogger.info("[HEART_RATE] 🔍 Starting heart rate query for time range", category: .health)
        AppLogger.info("[HEART_RATE]    - Start: \(DateFormatterCache.shortDateTime.string(from: startDate))", category: .health)
        AppLogger.info("[HEART_RATE]    - End: \(DateFormatterCache.shortDateTime.string(from: endDate))", category: .health)
        
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            AppLogger.warning("[HEART_RATE] ❌ Heart rate type not available", category: .health)
            return nil
        }
        
        // Check authorization (for logging only - iOS 18 bug makes this unreliable)
        let authStatus = healthStore.authorizationStatus(for: heartRateType)
        AppLogger.info("[HEART_RATE] 📊 Heart rate authorization status: \(authStatus.rawValue) (\(authStatus == .notDetermined ? "notDetermined" : authStatus == .sharingDenied ? "denied" : authStatus == .sharingAuthorized ? "authorized" : "unknown"))", category: .health)
        
        // iOS 18 bug: Authorization status is unreliable - attempt query regardless
        if authStatus == .sharingDenied {
            AppLogger.warning("[HEART_RATE] ⚠️ Authorization shows denied, but will attempt query anyway (iOS 18 bug - status is unreliable)", category: .health)
            // Don't return - continue to attempt the query
        }
        
        // Query heart rate samples during the time range
        // Use no strict option to include samples that overlap with the time range
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: [] // No strict option - include samples that overlap
        )
        
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: heartRateType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, samples, error in
                if let error = error {
                    let nsError = error as NSError
                    AppLogger.error("[HEART_RATE] ❌ Error querying heart rate: \(error.localizedDescription)", category: .health)
                    AppLogger.error("[HEART_RATE]    - Domain: \(nsError.domain)", category: .health)
                    AppLogger.error("[HEART_RATE]    - Code: \(nsError.code)", category: .health)
                    
                    // Check if this is a permission error
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") {
                        AppLogger.error("[HEART_RATE] 🚨 Permission error - Heart rate access truly denied", category: .health)
                    }
                    
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let heartRateSamples = samples as? [HKQuantitySample], !heartRateSamples.isEmpty else {
                    AppLogger.warning("[HEART_RATE] ⚠️ No heart rate data found for time range", category: .health)
                    AppLogger.warning("[HEART_RATE]    - Received \(samples?.count ?? 0) samples", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                // Calculate average heart rate
                let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
                let totalHeartRate = heartRateSamples.reduce(0.0) { sum, sample in
                    sum + sample.quantity.doubleValue(for: heartRateUnit)
                }
                let averageHeartRate = totalHeartRate / Double(heartRateSamples.count)
                
                AppLogger.info("[HEART_RATE] ✅ Found \(heartRateSamples.count) heart rate samples, average: \(String(format: "%.1f", averageHeartRate)) bpm", category: .health)
                continuation.resume(returning: averageHeartRate)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Get user's age from HealthKit date of birth
    /// - Returns: User's age in years, or nil if not available
    func getAgeFromHealthKit() async -> Int? {
        do {
            let dateOfBirth = try healthStore.dateOfBirthComponents()
            
            guard let birthDate = Calendar.current.date(from: dateOfBirth) else {
                AppLogger.warning("[AGE] ⚠️ Failed to convert date of birth components to date", category: .health)
                return nil
            }
            
            let ageComponents = Calendar.current.dateComponents([.year], from: birthDate, to: Date())
            guard let age = ageComponents.year, age > 0 else {
                AppLogger.warning("[AGE] ⚠️ Invalid age calculated from date of birth", category: .health)
                return nil
            }
            
            AppLogger.info("[AGE] ✅ Retrieved age from HealthKit: \(age) years", category: .health)
            return age
        } catch {
            AppLogger.warning("[AGE] ⚠️ Failed to get date of birth from HealthKit: \(error.localizedDescription)", category: .health)
            return nil
        }
    }

    private func loadTimeInDaylight() {
        AppLogger.info("[TIME_IN_DAYLIGHT] ☀️ Starting Time in Daylight data load", category: .health)

        // Check iOS version - Time in Daylight requires iOS 17+
        guard #available(iOS 17.0, *) else {
            AppLogger.info("[TIME_IN_DAYLIGHT] ⚠️ Time in Daylight requires iOS 17+", category: .health)
            return
        }

        guard let timeInDaylightType = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) else {
            AppLogger.warning("[TIME_IN_DAYLIGHT] ⚠️ Time in Daylight type not available (may require Apple Watch)", category: .health)
            return
        }

        // Throttle Time in Daylight queries
        let now = Date()
        if let lastSync = lastTimeInDaylightSyncTime, now.timeIntervalSince(lastSync) < minimumTimeInDaylightSyncInterval {
            let secondsSinceLastSync = Int(now.timeIntervalSince(lastSync))
            #if DEBUG
            AppLogger.debug("[TIME_IN_DAYLIGHT] 🚫 Throttling query - last sync \(secondsSinceLastSync)s ago (minimum: \(Int(minimumTimeInDaylightSyncInterval))s)", category: .health)
            #endif
            return
        }
        lastTimeInDaylightSyncTime = now

        // Check authorization
        let authStatus = healthStore.authorizationStatus(for: timeInDaylightType)
        AppLogger.info("[TIME_IN_DAYLIGHT] 📊 Authorization status: \(authStatus.rawValue)", category: .health)

        // Query today's Time in Daylight data
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let predicate = HKQuery.predicateForSamples(withStart: today, end: now, options: .strictStartDate)

        let todayQuery = HKStatisticsQuery(
            quantityType: timeInDaylightType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { [weak self] _, statistics, error in
            DispatchQueue.main.async {
                guard let self = self else { return }

                if let error = error {
                    AppLogger.error("[TIME_IN_DAYLIGHT] ❌ Error querying today's data: \(error.localizedDescription)", category: .health)
                    self.timeInDaylightToday = 0
                    return
                }

                if let sumQuantity = statistics?.sumQuantity() {
                    // Time in Daylight is stored in seconds
                    let seconds = sumQuantity.doubleValue(for: HKUnit.second())
                    self.timeInDaylightToday = seconds
                    let minutes = Int(seconds / 60.0)
                    AppLogger.success("[TIME_IN_DAYLIGHT] ✅ Today's Time in Daylight: \(minutes) minutes (\(String(format: "%.1f", seconds/3600.0)) hours)", category: .health)
                } else {
                    self.timeInDaylightToday = 0
                    AppLogger.info("[TIME_IN_DAYLIGHT] ℹ️ No Time in Daylight data for today", category: .health)
                }
            }
        }

        // Query past 7 days for weekly summary
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) else {
            AppLogger.error("[TIME_IN_DAYLIGHT] ❌ Failed to calculate week ago date", category: .health)
            healthStore.execute(todayQuery)
            return
        }

        let weekPredicate = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictEndDate)
        
        // Use HKStatisticsCollectionQuery to get daily breakdown
        let anchorDate = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: now) ?? now
        let interval = DateComponents(day: 1)
        
        let weekQuery = HKStatisticsCollectionQuery(
            quantityType: timeInDaylightType,
            quantitySamplePredicate: weekPredicate,
            options: .cumulativeSum,
            anchorDate: anchorDate,
            intervalComponents: interval
        )

        weekQuery.initialResultsHandler = { [weak self] _, results, error in
            DispatchQueue.main.async {
                guard let self = self else { return }

                if let error = error {
                    AppLogger.error("[TIME_IN_DAYLIGHT] ❌ Error querying weekly data: \(error.localizedDescription)", category: .health)
                    return
                }

                var dailyRecords: [DailyTimeInDaylight] = []
                
                results?.enumerateStatistics(from: weekAgo, to: now) { statistics, _ in
                    if let sumQuantity = statistics.sumQuantity() {
                        let seconds = sumQuantity.doubleValue(for: HKUnit.second())
                        if seconds > 0 {
                            let record = DailyTimeInDaylight(
                                date: statistics.startDate,
                                timeInDaylight: seconds
                            )
                            dailyRecords.append(record)
                        }
                    }
                }

                self.timeInDaylightThisWeek = dailyRecords.sorted { $0.date > $1.date }
                AppLogger.success("[TIME_IN_DAYLIGHT] ✅ Loaded \(dailyRecords.count) days of Time in Daylight data", category: .health)
            }
        }

        AppLogger.info("[TIME_IN_DAYLIGHT] 🚀 Executing Time in Daylight queries", category: .health)
        healthStore.execute(todayQuery)
        healthStore.execute(weekQuery)
    }

    /// Query Time in Daylight for a specific window (e.g. wake to wake+2h).
    /// Returns actual minutes in that window instead of daily aggregates.
    /// Use this for accurate morning light estimation (aligns with PermissionDataAnalyzer).
    @available(iOS 17.0, *)
    func queryTimeInDaylightForWindow(from startTime: Date, to endTime: Date) async -> TimeInterval {
        guard let type = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) else {
            AppLogger.debug("[TIME_IN_DAYLIGHT] Type not available", category: .health)
            return 0
        }
        let predicate = HKQuery.predicateForSamples(withStart: startTime, end: endTime, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    AppLogger.debug("[TIME_IN_DAYLIGHT] Window query error: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: 0)
                    return
                }
                let seconds = result?.sumQuantity()?.doubleValue(for: HKUnit.second()) ?? 0
                continuation.resume(returning: seconds)
            }
            healthStore.execute(query)
        }
    }

    // MARK: - Data Quality Assessment
    
    /// Assesses the quality and reliability of HealthKit sleep data
    func assessDataQuality() -> HealthKitDataQuality {
        AppLogger.info("[HEALTHKIT_DATA_QUALITY] 🔍 Assessing HealthKit data quality", category: .health)
        
        // Check if we have any recent data
        let hasRecentData = hasTodaysWakeTime || lastNightSleep > 0
        
        if !hasRecentData {
            AppLogger.info("[HEALTHKIT_DATA_QUALITY] ❌ No recent data available", category: .health)
            return .noData
        }
        
        // Check data consistency over the past week
        let weekDataPoints = calculateWeeklyDataConsistency()
        
        if weekDataPoints >= 5 {
            AppLogger.info("[HEALTHKIT_DATA_QUALITY] ✅ Excellent data quality - \(weekDataPoints) days of data", category: .health)
            return .excellent
        } else if weekDataPoints >= 3 {
            AppLogger.info("[HEALTHKIT_DATA_QUALITY] ⚠️ Good data quality - \(weekDataPoints) days of data", category: .health)
            return .good
        } else if weekDataPoints >= 1 {
            AppLogger.info("[HEALTHKIT_DATA_QUALITY] ⚠️ Limited data quality - \(weekDataPoints) days of data", category: .health)
            return .limited
        } else {
            AppLogger.info("[HEALTHKIT_DATA_QUALITY] ❌ Poor data quality - \(weekDataPoints) days of data", category: .health)
            return .poor
        }
    }
    
    /// Calculates how many days in the past week have meaningful sleep data
    private func calculateWeeklyDataConsistency() -> Int {
        // This would ideally query the actual HealthKit data
        // For now, we'll use the existing weekAverageSleep as a proxy
        if weekAverageSleep > 0 {
            // If we have a weekly average, assume we have some data
            // In a real implementation, this would count actual data points
            return weekAverageSleep > 4 * 3600 ? 5 : 2 // 4+ hours = good data
        }
        return 0
    }
    
    /// Determines if we should use automatic or manual tracking based on data quality
    func shouldUseAutomaticTracking() -> Bool {
        let quality = assessDataQuality()
        
        switch quality {
        case .excellent, .good:
            AppLogger.info("[HEALTHKIT_TRACKING] ✅ Using automatic tracking - data quality: \(quality)", category: .health)
            return true
        case .limited, .poor, .noData:
            AppLogger.info("[HEALTHKIT_TRACKING] ⚠️ Using manual tracking - data quality: \(quality)", category: .health)
            return false
        }
    }
    
    enum HealthKitDataQuality {
        case excellent  // 5+ days of consistent data
        case good       // 3-4 days of data
        case limited    // 1-2 days of data
        case poor       // Inconsistent or minimal data
        case noData     // No recent data available
        
        var description: String {
            switch self {
            case .excellent: return "Excellent - Consistent sleep tracking"
            case .good: return "Good - Regular sleep tracking"
            case .limited: return "Limited - Some sleep data available"
            case .poor: return "Poor - Inconsistent sleep data"
            case .noData: return "No recent sleep data"
            }
        }
        
        var shouldShowManualOption: Bool {
            switch self {
            case .excellent, .good: return false
            case .limited, .poor, .noData: return true
            }
        }
    }
    
    // MARK: - Robust HealthKit Detection
    
    /// More reliable method to detect if HealthKit sleep data is actually accessible
    /// This bypasses the unreliable authorizationStatus and tests actual data access
    func hasActualSleepDataAccess() async -> Bool {
        AppLogger.info("[HEALTHKIT_DETECTION] 🔍 Testing actual sleep data access (bypassing unreliable authorizationStatus)", category: .health)
        
        // Test with a simple query to see if we can actually access sleep data
        let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let predicate = HKQuery.predicateForSamples(withStart: Calendar.current.date(byAdding: .day, value: -1, to: Date()), end: Date(), options: .strictEndDate)
        
        return await withCheckedContinuation { continuation in
            var isResumed = false
            let lock = NSLock()
            
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 1, sortDescriptors: nil) { _, samples, error in
                lock.lock()
                defer { lock.unlock() }
                
                guard !isResumed else { return }
                isResumed = true
                
                let hasAccess: Bool
                if let error = error {
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") || errorMessage.contains("not authorized") {
                        AppLogger.info("[HEALTHKIT_DETECTION] ❌ Permission error detected: \(error.localizedDescription)", category: .health)
                        hasAccess = false
                    } else {
                        AppLogger.info("[HEALTHKIT_DETECTION] ⚠️ Non-permission error: \(error.localizedDescription)", category: .health)
                        hasAccess = true // If it's not a permission error, we likely have access
                    }
                } else {
                    AppLogger.info("[HEALTHKIT_DETECTION] ✅ Query succeeded - we have sleep data access", category: .health)
                    hasAccess = true
                }
                continuation.resume(returning: hasAccess)
            }
            
            healthStore.execute(query)
            
            // Add timeout using Task.sleep
            Task {
                try? await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
                
                lock.lock()
                defer { lock.unlock() }
                
                guard !isResumed else { return }
                isResumed = true
                
                    AppLogger.info("[HEALTHKIT_DETECTION] ⏰ Query timeout - assuming no access", category: .health)
                    continuation.resume(returning: false)
            }
        }
    }
    
    /// Enhanced method to determine if we should show "Active" or "Setup Required" (async version)
    func getHealthKitDisplayStatus() async -> HealthKitDisplayStatus {
        AppLogger.info("[HEALTHKIT_STATUS] 🔍 Determining HealthKit display status", category: .health)
        
        // First check if we have actual data (most reliable)
        if hasTodaysWakeTime {
            AppLogger.info("[HEALTHKIT_STATUS] ✅ Has today's wake time - showing AUTOMATIC", category: .health)
            return .automatic
        }

        // If no data, test actual access capability
        if await hasActualSleepDataAccess() {
            AppLogger.info("[HEALTHKIT_STATUS] ✅ Has data access but no recent data - showing AUTOMATIC", category: .health)
            return .automatic
        }

        AppLogger.info("[HEALTHKIT_STATUS] ❌ No data access - showing MANUAL", category: .health)
        return .manual
    }
    
    // Throttling for status checks to reduce log spam
    private var lastStatusCheck: Date = Date.distantPast
    private var lastStatus: HealthKitDisplayStatus?

    /// Synchronous version for UI use (checks both permissions and actual data)
    func getHealthKitDisplayStatusSync() -> HealthKitDisplayStatus {
        let now = Date()

        // Only log if it's been more than 1 second since last check or if status changed
        let shouldLog = now.timeIntervalSince(lastStatusCheck) > 1.0

        if shouldLog {
            AppLogger.info("[HEALTHKIT_STATUS] 🔍 Determining HealthKit display status", category: .health)
        }

        // First check if we have actual sleep data (most reliable indicator)
        // Check for today's wake time OR recent sleep data (within last 7 days)
        let hasActualData = hasTodaysWakeTime || lastNightSleep > 0
        
        if hasActualData {
            let currentStatus: HealthKitDisplayStatus = .automatic
            if shouldLog || lastStatus != currentStatus {
                AppLogger.info("[HEALTHKIT_STATUS] ✅ Has actual sleep data (wakeTime: \(hasTodaysWakeTime), lastNightSleep: \(String(format: "%.1f", lastNightSleep/3600))h) - showing AUTOMATIC", category: .health)
                lastStatusCheck = now
                lastStatus = currentStatus
            }
            return currentStatus
        }

        // If no actual data, check permissions as fallback
        // Use PermissionManagerV2's data-based detection to determine mode
        let hasHealthKitPermission = PermissionManagerV2.shared.healthKitState == .granted

        let currentStatus: HealthKitDisplayStatus = hasHealthKitPermission ? .automatic : .manual

        // Only log if status changed or if we should log this cycle
        if shouldLog || lastStatus != currentStatus {
            AppLogger.info("[HEALTHKIT_STATUS] No actual data, using permission status: \(PermissionManagerV2.shared.healthKitState) → Mode: \(currentStatus.description)", category: .health)
            lastStatusCheck = now
            lastStatus = currentStatus
        }

        return currentStatus
    }

    /// Get current sleep schedule (from HealthKit data or manual preferences)
    func getCurrentSleepSchedule() -> (wakeTime: Date, sleepTime: Date) {
        let status = getHealthKitDisplayStatusSync()

        switch status {
        case .automatic:
            // Use HealthKit data if available, fallback to manual if needed
            if hasTodaysWakeTime, let healthKitWakeTime = todayWakeTime {
                let healthKitSleepTime = lastNightBedtime ?? UserPreferencesManager.shared.sleepTime
                return (wakeTime: healthKitWakeTime, sleepTime: healthKitSleepTime)
            } else {
                // Fallback to manual preferences
                return (wakeTime: UserPreferencesManager.shared.wakeTime,
                       sleepTime: UserPreferencesManager.shared.sleepTime)
            }
        case .manual:
            // Use manual preferences
            return (wakeTime: UserPreferencesManager.shared.wakeTime,
                   sleepTime: UserPreferencesManager.shared.sleepTime)
        }
    }

    /// Async method to check if we have actual sleep data in HealthKit
    func hasSleepData() async -> Bool {
        guard isHealthKitAvailable else {
            #if DEBUG
            AppLogger.debug("[HEALTHKIT_DATA_CHECK] HealthKit not available", category: .health)
            #endif
            return false
        }

        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            AppLogger.error("[HEALTHKIT_DATA_CHECK] Failed to create sleep analysis type", category: .health)
            return false
        }

        return await withCheckedContinuation { continuation in
            // Check for sleep data in the last 7 days
            let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            let predicate = HKQuery.predicateForSamples(withStart: sevenDaysAgo, end: Date(), options: .strictEndDate)

            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: 1, // Just need to know if data exists
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            ) { query, samples, error in

                if let error = error {
                    AppLogger.error("[HEALTHKIT_DATA_CHECK] Error checking sleep data: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: false)
                    return
                }

                let hasData = (samples?.count ?? 0) > 0
                AppLogger.info("[HEALTHKIT_DATA_CHECK] Sleep data check result: \(hasData ? "Found data" : "No data found")", category: .health)
                continuation.resume(returning: hasData)
            }

            healthStore.execute(query)
        }
    }
    
    /// Check if user has activity/workout data in HealthKit
    /// - Returns: True if workout data exists in the last 7 days
    func hasActivityData() async -> Bool {
        guard isHealthKitAvailable else {
            #if DEBUG
            AppLogger.debug("[HEALTHKIT_DATA_CHECK] HealthKit not available", category: .health)
            #endif
            return false
        }

        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.error("[HEALTHKIT_DATA_CHECK] Failed to create workout type", category: .health)
            return false
        }

        return await withCheckedContinuation { continuation in
            // Check for workout data in the last 7 days
            let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            let predicate = HKQuery.predicateForSamples(withStart: sevenDaysAgo, end: Date(), options: .strictEndDate)

            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: 1, // Just need to know if data exists
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            ) { query, samples, error in

                if let error = error {
                    AppLogger.error("[HEALTHKIT_DATA_CHECK] Error checking activity data: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: false)
                    return
                }

                let hasData = (samples?.count ?? 0) > 0
                AppLogger.info("[HEALTHKIT_DATA_CHECK] Activity data check result: \(hasData ? "Found data" : "No data found")", category: .health)
                continuation.resume(returning: hasData)
            }

            healthStore.execute(query)
        }
    }
    
    /// Get activity display status (similar to getHealthKitDisplayStatusSync for sleep)
    /// Checks for actual workout data availability, not just permissions
    func getActivityDisplayStatusSync() -> HealthKitDisplayStatus {
        // First check if we have actual workout data (most reliable indicator)
        // Check for recent workout data (hasRecentWorkout or lastWorkoutDate within last 7 days)
        let sevenDaysAgo = Date().addingTimeInterval(-7 * 24 * 3600)
        let hasActualData = hasRecentWorkout || (lastWorkoutDate != nil && lastWorkoutDate! > sevenDaysAgo)
        
        if hasActualData {
            AppLogger.info("[HEALTHKIT_STATUS] ✅ Has actual activity data (hasRecentWorkout: \(hasRecentWorkout), lastWorkoutDate: \(lastWorkoutDate?.description ?? "nil")) - showing AUTOMATIC", category: .health)
            return .automatic
        }
        
        // If no actual data, check permissions as fallback
        let hasHealthKitPermission = PermissionManagerV2.shared.healthKitState == .granted
        
        let currentStatus: HealthKitDisplayStatus = hasHealthKitPermission ? .automatic : .manual
        AppLogger.info("[HEALTHKIT_STATUS] Activity status: \(currentStatus == .automatic ? "AUTOMATIC" : "MANUAL") (permission: \(hasHealthKitPermission ? "granted" : "not granted"), data: \(hasActualData ? "found" : "not found"))", category: .health)
        
        return currentStatus
    }

    enum HealthKitDisplayStatus {
        case automatic
        case manual

        var description: String {
            switch self {
            case .automatic: return "Automatic (HealthKit)"
            case .manual: return "Manual Schedule"
            }
        }

        var subtitle: String {
            switch self {
            case .automatic: return "Based on your Apple Health data"
            case .manual: return "Set by you"
            }
        }

        var iconName: String {
            switch self {
            case .automatic: return "brain.head.profile"
            case .manual: return "clock.fill"
            }
        }

        var iconColor: Color {
            switch self {
            case .automatic: return .blue
            case .manual: return .orange
            }
        }

        var backgroundColor: Color {
            switch self {
            case .automatic: return .blue.opacity(0.1)
            case .manual: return .orange.opacity(0.1)
            }
        }
    }
    
    // MARK: - HealthKit Sleep Data Persistence
    
    /// Format date as key for persistence
    private func formatDateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    /// Calculate sleep quality from hours slept
    private func calculateSleepQualityFromHours(_ hours: Double) -> String {
        if hours >= 8.0 {
            return "Excellent"
        } else if hours >= 7.0 {
            return "Good"
        } else if hours >= 6.0 {
            return "Fair"
        } else if hours >= 4.0 {
            return "Poor"
        } else if hours > 0 {
            return "Very Poor"
        } else {
            return "No data"
        }
    }
    
    /// Persist HealthKit sleep data (hours and quality only)
    /// - Parameter skipCloudKitStorage: If true, skip storing to CloudKit (used during reconstruction from CloudKit)
    private func persistHealthKitSleepData(date: Date, durationHours: Double, quality: String, wakeTime: Date? = nil, bedtime: Date? = nil, efficiency: Double? = nil, skipCloudKitStorage: Bool = false) {
        let dateKey = formatDateKey(date)
        let persistedData = PersistedHealthKitSleepData(
            date: date,
            durationHours: durationHours,
            quality: quality,
            wakeTime: wakeTime,
            bedtime: bedtime,
            efficiency: efficiency,
            timestamp: Date()
        )
        
        persistedHealthKitSleepData[dateKey] = persistedData
        
        // Cleanup old data (keep only last 90 days)
        cleanupOldPersistedSleepData()
        
        // Save to UserDefaults
        savePersistedHealthKitSleepData()
        
        // ✅ NEW: Store HealthKit sleep as health actions in CloudKit
        // This ensures HealthKit sleep data is preserved on reinstall
        // Skip if we're reconstructing from CloudKit (to avoid duplicates)
        if !skipCloudKitStorage, let bedtime = bedtime, let wakeTime = wakeTime {
            // Store as sleep actions (same format as manual entries)
            // Use source parameter to distinguish from manual entries
            HistoricalHealthDataManager.shared.storeSleepAction(date: bedtime, isStart: true, source: .healthKit)
            HistoricalHealthDataManager.shared.storeSleepAction(date: wakeTime, isStart: false, source: .healthKit, duration: durationHours)
            
            AppLogger.info("[SLEEP_PERSISTENCE] ✅ Stored HealthKit sleep to CloudKit: \(dateKey) - \(String(format: "%.1f", durationHours))h (bedtime: \(DateFormatterCache.shortTime.string(from: bedtime)), wake: \(DateFormatterCache.shortTime.string(from: wakeTime)))", category: .health)
        }
        
        let wakeTimeStr = wakeTime != nil ? DateFormatterCache.shortTime.string(from: wakeTime!) : "nil"
        let bedtimeStr = bedtime != nil ? DateFormatterCache.shortTime.string(from: bedtime!) : "nil"
        let efficiencyStr = efficiency != nil ? "\(Int((efficiency! * 100).rounded()))%" : "nil"
        AppLogger.debug("[SLEEP_PERSISTENCE] 💾 Persisted HealthKit sleep: \(dateKey) - \(String(format: "%.1f", durationHours))h, \(quality), wakeTime: \(wakeTimeStr), bedtime: \(bedtimeStr), efficiency: \(efficiencyStr)", category: .health)
    }
    
    /// Load persisted HealthKit sleep data from UserDefaults
    private func loadPersistedHealthKitSleepData() {
        guard let data = UserDefaults.standard.data(forKey: persistedSleepDataKey) else {
            AppLogger.debug("[SLEEP_PERSISTENCE] No persisted HealthKit sleep data found", category: .health)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            // ✅ Backward compatibility: Old data without wakeTime/bedtime will decode with nil values
            let array = try decoder.decode([PersistedHealthKitSleepData].self, from: data)
            
            // Convert array to dictionary for quick lookup
            persistedHealthKitSleepData = Dictionary(uniqueKeysWithValues: array.map { ($0.dateKey, $0) })
            
            let recordsWithWakeTime = persistedHealthKitSleepData.values.filter { $0.wakeTime != nil }.count
            AppLogger.info("[SLEEP_PERSISTENCE] ✅ Loaded \(persistedHealthKitSleepData.count) persisted HealthKit sleep records (\(recordsWithWakeTime) with wake times)", category: .health)
        } catch {
            AppLogger.error("[SLEEP_PERSISTENCE] ❌ Failed to load persisted sleep data: \(error). Clearing old data.", category: .health)
            // Clear corrupted/incompatible data
            persistedHealthKitSleepData = [:]
            UserDefaults.standard.removeObject(forKey: persistedSleepDataKey)
        }
    }
    
    /// Save persisted HealthKit sleep data to UserDefaults
    private func savePersistedHealthKitSleepData() {
        // Convert dictionary to array for encoding
        let array = Array(persistedHealthKitSleepData.values)
        
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(array)
            
            UserDefaults.standard.set(data, forKey: persistedSleepDataKey)
            AppLogger.debug("[SLEEP_PERSISTENCE] 💾 Saved \(array.count) persisted HealthKit sleep records", category: .health)
        } catch {
            AppLogger.error("[SLEEP_PERSISTENCE] ❌ Failed to save persisted sleep data: \(error)", category: .health)
        }
    }
    
    /// Cleanup old persisted sleep data (keep only last 90 days)
    private func cleanupOldPersistedSleepData() {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -persistedSleepDataMaxDays, to: Date()) ?? Date()
        let cutoffKey = formatDateKey(cutoffDate)
        
        let initialCount = persistedHealthKitSleepData.count
        persistedHealthKitSleepData = persistedHealthKitSleepData.filter { key, _ in
            key >= cutoffKey
        }
        
        if persistedHealthKitSleepData.count < initialCount {
            AppLogger.info("[SLEEP_PERSISTENCE] 🗑️ Cleaned up \(initialCount - persistedHealthKitSleepData.count) old persisted records", category: .health)
        }
    }
    
    /// Reconstruct persisted HealthKit sleep data from CloudKit actions
    /// This restores HealthKit sleep data that was lost on app reinstall
    /// Called after CloudKit sync completes
    func reconstructHealthKitSleepFromCloudKit() {
        AppLogger.info("[SLEEP_PERSISTENCE] 🔄 Reconstructing HealthKit sleep data from CloudKit actions...", category: .health)
        
        let historicalManager = HistoricalHealthDataManager.shared
        let calendar = Calendar.current
        
        // Get all sleep actions from the last 90 days
        var allSleepActions: [HistoricalHealthAction] = []
        for dayOffset in 0..<persistedSleepDataMaxDays {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
            let dayStart = calendar.startOfDay(for: date)
            
            let actions = historicalManager.getActions(for: dayStart)
            let sleepActionsForDate = actions.filter { 
                $0.type == .sleep && $0.metadata?["source"] == "healthKit"
            }
            allSleepActions.append(contentsOf: sleepActionsForDate)
        }
        
        guard !allSleepActions.isEmpty else {
            AppLogger.debug("[SLEEP_PERSISTENCE] No HealthKit sleep actions found in CloudKit", category: .health)
            return
        }
        
        // Separate bedtime and wake time actions
        let bedtimeActions = allSleepActions.filter { 
            $0.metadata?["isStart"] == "true" && $0.metadata?["source"] == "healthKit"
        }
        let wakeTimeActions = allSleepActions.filter { 
            $0.metadata?["isStart"] == "false" && $0.metadata?["source"] == "healthKit"
        }
        
        // Pair bedtime and wake time actions
        var reconstructedCount = 0
        var skippedCount = 0
        var unmatchedCount = 0
        
        for bedtimeAction in bedtimeActions {
            // Find matching wake time action (closest after bedtime)
            let matchingWakeAction = wakeTimeActions
                .filter { $0.timestamp > bedtimeAction.timestamp }
                .sorted { $0.timestamp < $1.timestamp }
                .first
            
            guard let wakeAction = matchingWakeAction else {
                AppLogger.debug("[SLEEP_PERSISTENCE] ⚠️ Found bedtime action but no matching wake time action (bedtime: \(DateFormatterCache.shortTime.string(from: bedtimeAction.timestamp)))", category: .health)
                unmatchedCount += 1
                continue
            }
            
            let bedtime = bedtimeAction.timestamp
            let wakeTime = wakeAction.timestamp
            let duration = wakeTime.timeIntervalSince(bedtime)
            let durationHours = duration / 3600.0
            
            // Validate duration
            if durationHours < 1 || durationHours > 24 {
                AppLogger.warning("[SLEEP_PERSISTENCE] ⚠️ Skipping invalid HealthKit sleep: duration=\(String(format: "%.1f", durationHours))h", category: .health)
                continue
            }
            
            // Calculate sleep quality from duration
            let quality = calculateSleepQualityFromHours(durationHours)
            
            // Use wake-up date convention (sleep belongs to the day you wake up)
            let wakeDay = calendar.startOfDay(for: wakeTime)
            let dateKey = formatDateKey(wakeDay)
            
            // Check if data already exists
            if persistedHealthKitSleepData[dateKey] != nil {
                AppLogger.debug("[SLEEP_PERSISTENCE] ⏭️ Skipping reconstruction for \(dateKey) - data already exists", category: .health)
                skippedCount += 1
                continue
            }
            
            // Reconstruct persisted data
            // Skip CloudKit storage since we're reconstructing FROM CloudKit (avoid duplicates)
            persistHealthKitSleepData(
                date: wakeDay,
                durationHours: durationHours,
                quality: quality,
                wakeTime: wakeTime,
                bedtime: bedtime,
                skipCloudKitStorage: true  // ✅ Skip CloudKit storage during reconstruction
            )
            
            reconstructedCount += 1
        }
        
        if reconstructedCount > 0 {
            AppLogger.info("[SLEEP_PERSISTENCE] ✅ Reconstructed \(reconstructedCount) HealthKit sleep records from CloudKit (\(skippedCount) skipped - already exist, \(unmatchedCount) unmatched)", category: .health)
        } else {
            AppLogger.debug("[SLEEP_PERSISTENCE] No new HealthKit sleep records reconstructed (\(skippedCount) already exist, \(unmatchedCount) unmatched)", category: .health)
        }
    }
}
