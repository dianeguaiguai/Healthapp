import Foundation
import HealthKit
import SwiftUI

// MARK: - Onboarding Data Preloader
/// Preloads and analyzes all relevant HealthKit data during onboarding
/// Ensures HomeView is ready with calculated energy scores upon first display

enum OnboardingPreloadError: LocalizedError {
    case healthKitNotAvailable
    case invalidHealthKitType
    case invalidDateRange
    case sleepDataQueryFailed
    case stepDataQueryFailed
    case timeInDaylightQueryFailed
    case lightExposureEstimationFailed
    case workoutDataQueryFailed
    
    var errorDescription: String? {
        switch self {
        case .healthKitNotAvailable:
            return "HealthKit is not available on this device"
        case .invalidHealthKitType:
            return "Invalid HealthKit type"
        case .invalidDateRange:
            return "Invalid date range for query"
        case .sleepDataQueryFailed:
            return "Failed to query sleep data"
        case .stepDataQueryFailed:
            return "Failed to query step data"
        case .timeInDaylightQueryFailed:
            return "Failed to query Time in Daylight data"
        case .lightExposureEstimationFailed:
            return "Failed to estimate light exposure"
        case .workoutDataQueryFailed:
            return "Failed to query workout data"
        }
    }
}

class OnboardingDataPreloader: ObservableObject {
    static let shared = OnboardingDataPreloader()
    
    // MARK: - Published Properties
    @Published var isPreloading: Bool = false
    @Published var preloadProgress: Double = 0.0
    @Published var currentStep: String = ""
    @Published var hasLocation: Bool = false
    
    // MARK: - Private Properties
    private let calendar = Calendar.current // Device time zone
    private let healthKitManager = HealthKitManager.shared
    private let lightExposureEstimator = LightExposureEstimator()
    private let lightExposureStorage = LightExposureStorageManager.shared
    
    // MARK: - UserDefaults Keys
    private struct Keys {
        static let onboardingWakeTimeMap = "onboardingWakeTimeMap"
        static let onboardingStepData = "onboardingStepData"
        static let onboardingTimeInDaylightData = "onboardingTimeInDaylightData"
        static let onboardingPostMealAnalysis = "onboardingPostMealAnalysis"
        static let onboardingDataPreloaded = "onboardingDataPreloaded"
        static let onboardingPreloadTimestamp = "onboardingPreloadTimestamp"
        static let onboardingLocationAvailable = "onboardingLocationAvailable"
    }
    
    private init() {}
    
    // MARK: - Main Entry Point
    func preloadAllData() async throws {
        await MainActor.run {
            isPreloading = true
            preloadProgress = 0.0
            currentStep = "Initializing..."
        }
        
        AppLogger.info("[ONBOARDING_PRELOAD] 🚀 Starting onboarding data preload", category: .health)
        
        // Step 0: Check location availability
        await MainActor.run {
            currentStep = "Checking location..."
            preloadProgress = 0.05
        }
        
        let (hasLocation, shouldRequest) = checkLocationAvailability()
        await MainActor.run {
            self.hasLocation = hasLocation
        }
        
        if shouldRequest {
            // Wait a bit for location to be retrieved
            try await Task.sleep(nanoseconds: 3_000_000_000) // 3 seconds
            let updatedLocation = LocationManager.shared.location != nil
            await MainActor.run {
                self.hasLocation = updatedLocation
            }
        }
        
        AppLogger.info("[ONBOARDING_PRELOAD] 📍 Location available: \(hasLocation)", category: .health)
        
        // Step 1: Query sleep data (wait for existing query)
        await MainActor.run {
            currentStep = "Loading sleep data..."
            preloadProgress = 0.15
        }
        
        let sleepData = try await querySleepDataForOnboarding()
        AppLogger.info("[ONBOARDING_PRELOAD] 😴 Loaded \(sleepData.count) days of sleep data", category: .health)
        
        // Step 2: Build wake time map
        await MainActor.run {
            currentStep = "Building wake time map..."
            preloadProgress = 0.30
        }
        
        let manualWakeTime = UserPreferencesManager.shared.wakeTime
        let manualSleepTime = UserPreferencesManager.shared.sleepTime
        let wakeTimeMap = buildDailyWakeTimeMap(
            sleepData: sleepData,
            manualWakeTime: manualWakeTime,
            manualSleepTime: manualSleepTime
        )
        
        storeWakeTimeMap(wakeTimeMap)
        AppLogger.info("[ONBOARDING_PRELOAD] ⏰ Built wake time map for \(wakeTimeMap.count) days", category: .health)
        
        // Step 3: Query step data
        await MainActor.run {
            currentStep = "Loading step data..."
            preloadProgress = 0.45
        }
        
        let stepDataMap = try await queryAllStepData(wakeTimeMap: wakeTimeMap)
        storeStepData(stepDataMap)
        AppLogger.info("[ONBOARDING_PRELOAD] 👣 Loaded step data for \(stepDataMap.count) days", category: .health)
        
        // Step 3.5: Query Time in Daylight data
        await MainActor.run {
            currentStep = "Loading Time in Daylight data..."
            preloadProgress = 0.60
        }
        
        let timeInDaylightData = try await queryTimeInDaylightDataForOnboarding()
        storeTimeInDaylightData(timeInDaylightData)
        AppLogger.info("[ONBOARDING_PRELOAD] ☀️ Loaded Time in Daylight data for \(timeInDaylightData.count) days", category: .health)
        
        // Step 3.6: Query and process workout data
        await MainActor.run {
            currentStep = "Loading workout data..."
            preloadProgress = 0.65
        }
        
        try await queryWorkoutDataForOnboarding()
        AppLogger.info("[ONBOARDING_PRELOAD] 💪 Loaded and processed workout data", category: .health)
        
        // Step 4: Estimate light exposure
        await MainActor.run {
            currentStep = "Estimating light exposure..."
            preloadProgress = 0.70
        }
        
        try await estimateLightExposureForAllDays(wakeTimeMap: wakeTimeMap)
        AppLogger.info("[ONBOARDING_PRELOAD] ☀️ Estimated light exposure for all days", category: .health)
        
        // Step 4.5: Analyze post-meal behavior
        await MainActor.run {
            currentStep = "Analyzing post-meal activity..."
            preloadProgress = 0.75
        }
        
        let postMealAnalysis = try await analyzePostMealBehavior(wakeTimeMap: wakeTimeMap)
        storePostMealAnalysis(postMealAnalysis)
        AppLogger.info("[ONBOARDING_PRELOAD] 🍽️ Analyzed post-meal behavior for \(postMealAnalysis.count) days", category: .health)
        
        // Step 5: Calculate initial energy score
        await MainActor.run {
            currentStep = "Calculating energy profile..."
            preloadProgress = 0.85
        }
        
        do {
            // Use PerformanceOptimizedUnifiedEnergyService to calculate initial energy
            let energyService = PerformanceOptimizedUnifiedEnergyService.shared
            let initialEnergyScore = await energyService.getCurrentEnergyScore(
                at: Date(),
                energyDisplayMode: true
            )
            AppLogger.info("[ONBOARDING_PRELOAD] ⚡ Initial energy score calculated: \(String(format: "%.2f", initialEnergyScore))", category: .health)
        } catch {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Energy calculation failed: \(error.localizedDescription)", category: .health)
            // Continue even if energy calculation fails
        }
        
        // Step 6: Mark as complete
        await MainActor.run {
            currentStep = "Completing..."
            preloadProgress = 0.95
        }
        
        markPreloadComplete(hasLocation: hasLocation)
        
        await MainActor.run {
            isPreloading = false
            preloadProgress = 1.0
            currentStep = "Complete!"
        }
        
        AppLogger.success("[ONBOARDING_PRELOAD] ✅ Onboarding data preload complete", category: .health)
    }
    
    // MARK: - Location Availability Check
    private func checkLocationAvailability() -> (hasLocation: Bool, shouldRequest: Bool) {
        let locationManager = LocationManager.shared
        let hasPermission = locationManager.authorizationStatus == .authorizedWhenInUse || 
                           locationManager.authorizationStatus == .authorizedAlways
        let hasLocation = locationManager.location != nil
        
        if hasPermission && !hasLocation {
            // Permission granted but no location yet - request it
            locationManager.forceLocationUpdate()
            return (false, true)
        }
        
        return (hasLocation, false)
    }
    
    // MARK: - Sleep Data Query
    private func querySleepDataForOnboarding() async throws -> [DailySleepRecord] {
        // Check if sleep query has been triggered and completed
        let hasAnchor = healthKitManager.hasSleepQueryAnchor
        
        if !hasAnchor {
            // Query hasn't been triggered or completed yet - trigger it ourselves
            AppLogger.info("[ONBOARDING_PRELOAD] 🚀 Sleep query not yet triggered - triggering now...", category: .health)
            healthKitManager.forceLoadSleepData()
        } else {
            AppLogger.info("[ONBOARDING_PRELOAD] ✅ Sleep query anchor exists - query was already triggered", category: .health)
        }
        
        // Wait for both: query completion (anchor set) and data processing (dailySleepData populated)
        AppLogger.info("[ONBOARDING_PRELOAD] ⏳ Waiting for sleep query to complete and data to be processed...", category: .health)
        
        var queryAttempts = 0
        var dataAttempts = 0
        let maxQueryAttempts = 30 // 30 seconds for query to complete
        let maxDataAttempts = 60 // 60 seconds for data processing
        
        // Step 1: Wait for query completion (anchor is set)
        while !healthKitManager.hasSleepQueryAnchor && queryAttempts < maxQueryAttempts {
            try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
            queryAttempts += 1
            
            if queryAttempts % 5 == 0 {
                AppLogger.info("[ONBOARDING_PRELOAD] ⏳ Waiting for sleep query to complete... (\(queryAttempts)s elapsed)", category: .health)
            }
        }
        
        if !healthKitManager.hasSleepQueryAnchor {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Sleep query did not complete after \(queryAttempts)s - query may have failed", category: .health)
            // Continue anyway - data might still be processing
        } else {
            AppLogger.success("[ONBOARDING_PRELOAD] ✅ Sleep query completed (anchor set)", category: .health)
        }
        
        // Step 2: Wait for data processing (dailySleepData populated)
        while healthKitManager.dailySleepData.isEmpty && dataAttempts < maxDataAttempts {
            try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
            dataAttempts += 1
            
            if dataAttempts % 10 == 0 {
                AppLogger.info("[ONBOARDING_PRELOAD] ⏳ Waiting for sleep data processing... (\(dataAttempts)s elapsed)", category: .health)
            }
        }
        
        if healthKitManager.dailySleepData.isEmpty {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ No sleep data available after processing wait (\(dataAttempts)s) - query may have failed or no data exists", category: .health)
            return []
        }
        
        // The query used the correct approach:
        // - First install: 9 days, 200 samples (via performInitialSleepQuery)
        // - Subsequent: Incremental updates (via performAnchoredSleepQuery)
        // We just use the results
        let sleepData = Array(healthKitManager.dailySleepData.prefix(9))
        
        AppLogger.success("[ONBOARDING_PRELOAD] ✅ Retrieved \(sleepData.count) days of sleep data", category: .health)
        
        return sleepData
    }
    
    // MARK: - Wake Time Map Building
    private func buildDailyWakeTimeMap(
        sleepData: [DailySleepRecord],
        manualWakeTime: Date,
        manualSleepTime: Date
    ) -> [String: Date] {
        var wakeTimeMap: [String: Date] = [:]
        
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        
        // For each of last 9 days, but exclude today if current time is early morning
        // (before wake time, meaning the day hasn't really started yet)
        for dayOffset in 0..<9 {
            guard let targetDate = calendar.date(byAdding: .day, value: -dayOffset, to: now) else { continue }
            let dayStart = calendar.startOfDay(for: targetDate)
            
            // Skip today if we're still in early morning (before typical wake time)
            // This prevents estimating future data for the current day
            if calendar.isDate(dayStart, inSameDayAs: todayStart) {
                // Check if current time is before 6 AM (typical wake time)
                let currentHour = calendar.component(.hour, from: now)
                if currentHour < 6 {
                    AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping today (\(formatDateKey(dayStart))) - current time is \(currentHour):00 (before wake time)", category: .health)
                    continue
                }
            }
            
            let dateKey = formatDateKey(dayStart)
            
            // Check if sleep data exists for this day
            if let sleepRecord = sleepData.first(where: { 
                calendar.isDate($0.date, inSameDayAs: dayStart) 
            }), let wakeTime = sleepRecord.wakeTime {
                // Use actual wake time from HealthKit (device local time)
                wakeTimeMap[dateKey] = wakeTime
                AppLogger.debug("[ONBOARDING_PRELOAD] 📅 \(dateKey): Using HealthKit wake time \(wakeTime)", category: .health)
            } else {
                // Use manual wake time (device local time)
                let wakeHour = calendar.component(.hour, from: manualWakeTime)
                let wakeMinute = calendar.component(.minute, from: manualWakeTime)
                let wakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: dayStart) ?? dayStart
                wakeTimeMap[dateKey] = wakeTime
                AppLogger.debug("[ONBOARDING_PRELOAD] 📅 \(dateKey): Using manual wake time \(wakeTime)", category: .health)
            }
        }
        
        return wakeTimeMap
    }
    
    private func formatDateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = calendar.timeZone // Device time zone
        return formatter.string(from: date)
    }
    
    private func parseDateKey(_ dateKey: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = calendar.timeZone
        return formatter.date(from: dateKey)
    }
    
    // MARK: - Step Data Query
    private func queryStepDataForDay(
        date: Date,
        wakeTime: Date,
        healthStore: HKHealthStore
    ) async throws -> Int {
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            throw OnboardingPreloadError.invalidHealthKitType
        }
        
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        
        // Query step count from wake time to end of day
        let predicate = HKQuery.predicateForSamples(
            withStart: wakeTime, // Device local time
            end: dayEnd,         // Device local time
            options: .strictStartDate
        )
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                let stepCount = Int(statistics?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0)
                continuation.resume(returning: stepCount)
            }
            
            healthKitManager.healthStoreAccess.execute(query)
        }
    }
    
    private func queryAllStepData(
        wakeTimeMap: [String: Date]
    ) async throws -> [String: Int] {
        let healthStore = healthKitManager.healthStoreAccess
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        
        var stepDataMap: [String: Int] = [:]
        
        for (dateKey, wakeTime) in wakeTimeMap {
            guard let date = parseDateKey(dateKey) else { continue }
            
            // Skip today if current time is early morning (before wake time)
            if calendar.isDate(date, inSameDayAs: todayStart) {
                let currentHour = calendar.component(.hour, from: now)
                if currentHour < 6 {
                    AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping step query for today (\(dateKey)) - current time is \(currentHour):00 (before wake time)", category: .health)
                    continue
                }
            }
            
            do {
                let stepCount = try await queryStepDataForDay(
                    date: date,
                    wakeTime: wakeTime,
                    healthStore: healthStore
                )
                stepDataMap[dateKey] = stepCount
                AppLogger.debug("[ONBOARDING_PRELOAD] 👣 \(dateKey): \(stepCount) steps", category: .health)
            } catch {
                AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Failed to query steps for \(dateKey): \(error.localizedDescription)", category: .health)
                stepDataMap[dateKey] = 0 // Default to 0 on error
            }
        }
        
        return stepDataMap
    }
    
    // MARK: - Time in Daylight Query
    private func queryTimeInDaylightDataForOnboarding() async throws -> [DailyTimeInDaylight] {
        // Check iOS version - Time in Daylight requires iOS 17+
        guard #available(iOS 17.0, *) else {
            AppLogger.info("[ONBOARDING_PRELOAD] ⚠️ Time in Daylight requires iOS 17+ - skipping", category: .health)
            return []
        }
        
        let healthStore = healthKitManager.healthStoreAccess
        
        guard let timeInDaylightType = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) else {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Time in Daylight type not available (may require Apple Watch)", category: .health)
            return []
        }
        
        // Check authorization
        let authStatus = healthStore.authorizationStatus(for: timeInDaylightType)
        if authStatus != .sharingAuthorized {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Time in Daylight not authorized - skipping", category: .health)
            return []
        }
        
        // Query past 9 days (matching sleep query range)
        let calendar = Calendar.current
        let now = Date()
        guard let nineDaysAgo = calendar.date(byAdding: .day, value: -9, to: now) else {
            throw OnboardingPreloadError.invalidDateRange
        }
        
        let predicate = HKQuery.predicateForSamples(
            withStart: nineDaysAgo,
            end: now,
            options: .strictEndDate
        )
        
        // Use HKStatisticsCollectionQuery to get daily breakdown
        let anchorDate = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: now) ?? now
        let interval = DateComponents(day: 1)
        
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: timeInDaylightType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: anchorDate,
                intervalComponents: interval
            )
            
            query.initialResultsHandler = { _, results, error in
                if let error = error {
                    AppLogger.error("[ONBOARDING_PRELOAD] ❌ Error querying Time in Daylight: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: []) // Return empty array on error (graceful fallback)
                    return
                }
                
                var dailyRecords: [DailyTimeInDaylight] = []
                
                results?.enumerateStatistics(from: nineDaysAgo, to: now) { statistics, _ in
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
                
                let sortedRecords = dailyRecords.sorted { $0.date > $1.date }
                AppLogger.success("[ONBOARDING_PRELOAD] ☀️ Loaded \(sortedRecords.count) days of Time in Daylight data", category: .health)
                continuation.resume(returning: sortedRecords)
            }
            
            healthKitManager.healthStoreAccess.execute(query)
        }
    }
    
    // MARK: - Workout Data Query
    private func queryWorkoutDataForOnboarding() async throws {
        AppLogger.info("[ONBOARDING_PRELOAD] 🚀 STARTING workout data query for onboarding", category: .health)
        
        // Check 1: User age
        guard let userAge = UserPreferencesManager.shared.userAge else {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ User age not set - skipping workout intensity classification", category: .health)
            return
        }
        AppLogger.info("[ONBOARDING_PRELOAD] ✅ User age: \(userAge) years", category: .health)
        
        // Check 2: Workout type creation
        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ Failed to create workout type", category: .health)
            return
        }
        AppLogger.info("[ONBOARDING_PRELOAD] ✅ Workout type created successfully", category: .health)
        
        // Check 3: HealthKit availability
        guard HKHealthStore.isHealthDataAvailable() else {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ HealthKit is not available on this device", category: .health)
            return
        }
        AppLogger.info("[ONBOARDING_PRELOAD] ✅ HealthKit is available", category: .health)
        
        // Check 4: Authorization status (for logging only - iOS 18 bug workaround)
        let authStatus = healthKitManager.healthStoreAccess.authorizationStatus(for: workoutType)
        AppLogger.info("[ONBOARDING_PRELOAD] 📊 Workout authorization status: \(authStatus.rawValue) (\(authStatus == .notDetermined ? "notDetermined" : authStatus == .sharingDenied ? "denied" : authStatus == .sharingAuthorized ? "authorized" : "unknown"))", category: .health)
        
        // iOS 18 bug: Authorization status can be completely unreliable during onboarding
        // Even .sharingDenied can be incorrect - the Exercise FAB works, proving permissions are granted
        // We'll attempt the query regardless and let the actual query error tell us if permissions are denied
        if authStatus == .sharingDenied {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Authorization shows denied, but will attempt query anyway (iOS 18 bug - status is unreliable during onboarding)", category: .health)
            AppLogger.info("[ONBOARDING_PRELOAD] 💡 If query fails with permission error, permissions are truly denied. Otherwise, status check was incorrect.", category: .health)
            // Don't return - continue to attempt the query
        }
        
        // Attempt query even if status says "notDetermined" (iOS 18 bug workaround)
        if authStatus == .notDetermined {
            AppLogger.info("[ONBOARDING_PRELOAD] ⚠️ Authorization shows notDetermined, but will attempt query (iOS authorization status is often incorrect)", category: .health)
        }
        
        // Continue with query regardless of status (unless we get a permission error from the actual query)
        
        // Check 5: HealthKitManager instance
        AppLogger.info("[ONBOARDING_PRELOAD] 📋 HealthKitManager instance: \(String(describing: healthKitManager))", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD] 📋 HealthKitManager healthStoreAccess: \(String(describing: healthKitManager.healthStoreAccess))", category: .health)
        
        // Query workouts from past 7 days
        let now = Date()
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let predicate = HKQuery.predicateForSamples(withStart: sevenDaysAgo, end: now, options: .strictStartDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        
        AppLogger.info("[ONBOARDING_PRELOAD] 📅 Query parameters:", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD]    - Start date: \(DateFormatterCache.shortDateTime.string(from: sevenDaysAgo))", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD]    - End date: \(DateFormatterCache.shortDateTime.string(from: now))", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD]    - Options: .strictStartDate", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD]    - Sort: EndDate descending", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD]    - Limit: HKObjectQueryNoLimit", category: .health)
        
        return try await withCheckedThrowingContinuation { continuation in
            AppLogger.info("[ONBOARDING_PRELOAD] 🔄 Creating HKSampleQuery...", category: .health)
            
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { [weak self] query, samples, error in
                AppLogger.info("[ONBOARDING_PRELOAD] 📥 Query callback received", category: .health)
                AppLogger.info("[ONBOARDING_PRELOAD]    - Query: \(String(describing: query))", category: .health)
                AppLogger.info("[ONBOARDING_PRELOAD]    - Samples: \(samples?.count ?? 0) items", category: .health)
                AppLogger.info("[ONBOARDING_PRELOAD]    - Error: \(error?.localizedDescription ?? "none")", category: .health)
                
                guard let self = self else {
                    AppLogger.error("[ONBOARDING_PRELOAD] ❌ Self is nil in workout query callback", category: .health)
                    continuation.resume(throwing: OnboardingPreloadError.workoutDataQueryFailed)
                    return
                }
                
                if let error = error {
                    AppLogger.error("[ONBOARDING_PRELOAD] ❌ Error querying workouts: \(error.localizedDescription)", category: .health)
                    let nsError = error as NSError
                    AppLogger.error("[ONBOARDING_PRELOAD]    - Error domain: \(nsError.domain)", category: .health)
                    AppLogger.error("[ONBOARDING_PRELOAD]    - Error code: \(nsError.code)", category: .health)
                    AppLogger.error("[ONBOARDING_PRELOAD]    - Error userInfo: \(nsError.userInfo)", category: .health)
                    
                    // Check if this is a permission error
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") || errorMessage.contains("not determined") {
                        AppLogger.error("[ONBOARDING_PRELOAD] 🚨 Permission error - Workout data access denied or not granted. Error: \(error.localizedDescription)", category: .health)
                        AppLogger.info("[ONBOARDING_PRELOAD] 💡 To enable: Ensure HealthKit permissions are granted in iOS Settings > Health > Data Access & Devices > CircadianOptimizer", category: .health)
                    } else {
                        AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Non-permission error (may indicate other issues): \(error.localizedDescription)", category: .health)
                    }
                    
                    continuation.resume(throwing: OnboardingPreloadError.workoutDataQueryFailed)
                    return
                }
                
                // Log what we received
                let sampleCount = samples?.count ?? 0
                AppLogger.info("[ONBOARDING_PRELOAD] 📦 Received \(sampleCount) samples from HealthKit", category: .health)
                
                if sampleCount > 0 {
                    AppLogger.info("[ONBOARDING_PRELOAD] 📋 Sample types received:", category: .health)
                    for (index, sample) in (samples ?? []).enumerated().prefix(5) {
                        AppLogger.info("[ONBOARDING_PRELOAD]    [\(index)] Type: \(type(of: sample)), UUID: \(sample.uuid)", category: .health)
                        if let workout = sample as? HKWorkout {
                            AppLogger.info("[ONBOARDING_PRELOAD]       - Activity: \(workout.workoutActivityType.rawValue)", category: .health)
                            AppLogger.info("[ONBOARDING_PRELOAD]       - Start: \(DateFormatterCache.shortDateTime.string(from: workout.startDate))", category: .health)
                            AppLogger.info("[ONBOARDING_PRELOAD]       - End: \(DateFormatterCache.shortDateTime.string(from: workout.endDate))", category: .health)
                            AppLogger.info("[ONBOARDING_PRELOAD]       - Duration: \(Int(workout.duration/60))min", category: .health)
                        } else {
                            AppLogger.warning("[ONBOARDING_PRELOAD]       - NOT a HKWorkout! Type: \(type(of: sample))", category: .health)
                        }
                    }
                }
                
                // Try to cast to workouts
                let workouts = samples as? [HKWorkout] ?? []
                AppLogger.info("[ONBOARDING_PRELOAD] 🔄 Casting samples to [HKWorkout]: \(workouts.count) successful", category: .health)
                
                guard !workouts.isEmpty else {
                    AppLogger.info("[ONBOARDING_PRELOAD] ℹ️ No workouts found in past 7 days (received \(sampleCount) samples, \(workouts.count) are workouts)", category: .health)
                    
                    // Additional debugging: Check if samples exist but aren't workouts
                    if sampleCount > 0 {
                        AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Received \(sampleCount) samples but none are HKWorkout type!", category: .health)
                        if let firstSample = samples?.first {
                            AppLogger.warning("[ONBOARDING_PRELOAD]    - First sample type: \(type(of: firstSample))", category: .health)
                            AppLogger.warning("[ONBOARDING_PRELOAD]    - Is HKWorkout? \(firstSample is HKWorkout)", category: .health)
                        }
                    }
                    
                    // This is not an error - just no data
                    continuation.resume()
                    return
                }
                
                AppLogger.info("[ONBOARDING_PRELOAD] 💪 Found \(workouts.count) workouts in past 7 days", category: .health)
                
                // Log workout details for debugging
                for (index, workout) in workouts.prefix(5).enumerated() {
                    AppLogger.info("[ONBOARDING_PRELOAD] 📋 Workout [\(index)]:", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - Activity: \(workout.workoutActivityType.rawValue)", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - UUID: \(workout.uuid.uuidString)", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - Start: \(DateFormatterCache.shortDateTime.string(from: workout.startDate))", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - End: \(DateFormatterCache.shortDateTime.string(from: workout.endDate))", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - Duration: \(Int(workout.duration/60))min", category: .health)
                    AppLogger.info("[ONBOARDING_PRELOAD]    - Source: \(workout.sourceRevision.source.name)", category: .health)
                }
                
                // Process workouts asynchronously
                AppLogger.info("[ONBOARDING_PRELOAD] 🔄 Starting async processing of \(workouts.count) workouts...", category: .health)
                Task {
                    await self.processWorkoutsForOnboarding(workouts: workouts, userAge: userAge)
                    AppLogger.info("[ONBOARDING_PRELOAD] ✅ Finished processing workouts", category: .health)
                    continuation.resume() // Success
                }
            }
            
            AppLogger.info("[ONBOARDING_PRELOAD] 🚀 Executing workout query...", category: .health)
            AppLogger.info("[ONBOARDING_PRELOAD]    - Query type: \(type(of: query))", category: .health)
            AppLogger.info("[ONBOARDING_PRELOAD]    - Sample type: \(workoutType)", category: .health)
            
            healthKitManager.healthStoreAccess.execute(query)
            
            AppLogger.info("[ONBOARDING_PRELOAD] ✅ Query execution initiated (execute() called)", category: .health)
            AppLogger.info("[ONBOARDING_PRELOAD] ⏳ Waiting for query callback...", category: .health)
        }
    }
    
    /// Process workouts to classify intensity and store in ExerciseTrackingManager
    private func processWorkoutsForOnboarding(workouts: [HKWorkout], userAge: Int) async {
        AppLogger.info("[ONBOARDING_PRELOAD] 🔄 Processing \(workouts.count) workouts for onboarding", category: .health)
        
        let calculator = HeartRateZoneCalculator.shared
        let trackingManager = ExerciseTrackingManager.shared
        let healthKitManager = HealthKitManager.shared
        
        var processedCount = 0
        var skippedCount = 0
        
        for (index, workout) in workouts.enumerated() {
            AppLogger.info("[ONBOARDING_PRELOAD] 🔄 Processing workout [\(index + 1)/\(workouts.count)]: \(workout.uuid.uuidString)", category: .health)
            
            // Check if we already have this workout stored
            let workoutId = workout.uuid.uuidString
            let existingSessions = trackingManager.getAllSessions()
            let alreadyExists = existingSessions.contains(where: { $0.healthKitWorkoutId == workoutId })
            
            if alreadyExists {
                AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping workout \(workoutId) - already processed", category: .health)
                skippedCount += 1
                continue
            }
            
            AppLogger.info("[ONBOARDING_PRELOAD] 🔍 Fetching heart rate samples for workout \(workoutId)...", category: .health)
            
            // ✅ FIX: Get heart rate samples (not just average)
            let heartRateSamples = await healthKitManager.getHeartRateSamplesDuringWorkout(workout: workout)
            
            // Calculate intensity durations from samples
            let (moderateDuration, vigorousDuration) = healthKitManager.calculateIntensityDurations(
                from: heartRateSamples,
                age: userAge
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
            
            AppLogger.info("[ONBOARDING_PRELOAD] 💓 Heart rate result: \(averageHeartRate != nil ? String(format: "%.1f bpm", averageHeartRate!) : "nil")", category: .health)
            
            // Determine dominant intensity (for backward compatibility)
            let intensity: ExerciseIntensity
            if let heartRate = averageHeartRate {
                intensity = calculator.classifyIntensity(averageHeartRate: heartRate, age: userAge)
            } else {
                intensity = .unknown
            }
            
            AppLogger.info("[ONBOARDING_PRELOAD] 📊 Workout \(workoutId): Moderate=\(Int(moderateDuration/60))m, Vigorous=\(Int(vigorousDuration/60))m, Intensity: \(intensity.displayName) (HR: \(averageHeartRate != nil ? String(format: "%.1f", averageHeartRate!) : "nil") bpm)", category: .health)
            
            // Get activity type name
            let activityTypeName = getWorkoutActivityTypeName(workout.workoutActivityType)
            AppLogger.info("[ONBOARDING_PRELOAD] 🏃 Activity type: \(activityTypeName ?? "unknown")", category: .health)
            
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
            
            AppLogger.info("[ONBOARDING_PRELOAD] 💾 Storing exercise session...", category: .health)
            
            // Store in ExerciseTrackingManager
            await MainActor.run {
                trackingManager.addExerciseSession(session)
                AppLogger.info("[ONBOARDING_PRELOAD] ✅ Stored session: \(session.id)", category: .health)
            }
            
            processedCount += 1
        }
        
        AppLogger.success("[ONBOARDING_PRELOAD] ✅ Processed \(processedCount) workouts, skipped \(skippedCount) (already stored)", category: .health)
        
        // Verify storage
        let allSessions = trackingManager.getAllSessions()
        AppLogger.info("[ONBOARDING_PRELOAD] 📊 Total sessions in ExerciseTrackingManager: \(allSessions.count)", category: .health)
        let healthKitSessions = allSessions.filter { $0.source == .healthKit }
        AppLogger.info("[ONBOARDING_PRELOAD] 📊 HealthKit sessions: \(healthKitSessions.count)", category: .health)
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
    
    // MARK: - Light Exposure Estimation
    private func estimateLightExposureForAllDays(
        wakeTimeMap: [String: Date]
    ) async throws {
        // LightExposureEstimator already handles:
        // - Location availability check
        // - Sunrise/sunset fallback
        // - Weather data (if location available)
        // - All date operations in device local time
        
        AppLogger.info("[ONBOARDING_PRELOAD] ☀️ Starting light exposure estimation for \(wakeTimeMap.count) days...", category: .health)
        
        // ✅ VERIFY: Ensure wake time map is stored before estimation
        // This ensures getUserWakeTime() can find actual wake times from onboarding
        storeWakeTimeMap(wakeTimeMap)
        
        // Verify stored wake time map is available
        let storedWakeTimeMap = getWakeTimeMap()
        if storedWakeTimeMap.isEmpty {
            AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Wake time map is empty after storage - light estimation may use fallback wake times", category: .health)
        } else {
            AppLogger.info("[ONBOARDING_PRELOAD] ✅ Wake time map stored with \(storedWakeTimeMap.count) entries", category: .health)
            // Log sample wake times to verify they're actual times, not defaults
            let sampleEntries = Array(storedWakeTimeMap.prefix(3))
            for (dateKey, wakeTime) in sampleEntries {
                let wakeHour = calendar.component(.hour, from: wakeTime)
                let wakeMinute = calendar.component(.minute, from: wakeTime)
                AppLogger.info("[ONBOARDING_PRELOAD] 📅 Sample wake time: \(dateKey) = \(String(format: "%02d:%02d", wakeHour, wakeMinute))", category: .health)
            }
        }
        
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        
        var successCount = 0
        var failureCount = 0
        var totalMorningLight = 0
        var qualityBreakdown: [String: Int] = [:]
        
        for (dateKey, wakeTime) in wakeTimeMap {
            guard let date = parseDateKey(dateKey) else { 
                AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Failed to parse date key: \(dateKey)", category: .health)
                continue 
            }
            
            // ✅ FIX: More robust check - skip today if current time is early morning (before wake time)
            let isToday = calendar.isDate(date, inSameDayAs: todayStart)
            if isToday {
                let currentHour = calendar.component(.hour, from: now)
                let currentMinute = calendar.component(.minute, from: now)
                
                // Skip if current time is before 6 AM
                if currentHour < 6 {
                    AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping light exposure estimation for today (\(dateKey)) - current time is \(currentHour):\(String(format: "%02d", currentMinute)) (before wake time)", category: .health)
                    failureCount += 1 // Count as skipped, not failed
                    continue
                }
                
                // ✅ FIX: Also check if wake time is in the future
                if wakeTime > now {
                    AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping light exposure estimation for today (\(dateKey)) - wake time (\(DateFormatterCache.shortTime.string(from: wakeTime))) is in the future", category: .health)
                    failureCount += 1 // Count as skipped, not failed
                    continue
                }
            }
            
            do {
                // ✅ VERIFY: Log which wake time should be used for this date
                let expectedWakeTime = wakeTime
                let expectedWakeHour = calendar.component(.hour, from: expectedWakeTime)
                let expectedWakeMinute = calendar.component(.minute, from: expectedWakeTime)
                AppLogger.info("[ONBOARDING_PRELOAD] 🔍 Estimating light for \(dateKey) with expected wake time: \(String(format: "%02d:%02d", expectedWakeHour, expectedWakeMinute)) (from HealthKit sleep data)", category: .health)
                
                // This will automatically:
                // 1. Check location availability
                // 2. Get sunrise/sunset (with fallback if no location)
                // 3. Query step data (using wakeTime from onboarding map via getUserWakeTime)
                // 4. Get weather data (if location available)
                // 5. Check Time in Daylight data (from our persisted data)
                // 6. Store result in LightExposureStorageManager
                // Note: getUserWakeTime() will check the onboarding wake time map first (Priority 0)
                let exposure = try await lightExposureEstimator.estimateLightExposure(for: date)
                
                successCount += 1
                totalMorningLight += exposure.morningLightMinutes
                let quality = exposure.qualityRating.rawValue
                qualityBreakdown[quality, default: 0] += 1
                
                AppLogger.info("[ONBOARDING_PRELOAD] ☀️ \(dateKey): \(exposure.morningLightMinutes) min morning light, Quality: \(quality), Confidence: \(String(format: "%.2f", exposure.confidence))", category: .health)
            } catch {
                failureCount += 1
                AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Failed to estimate light for \(dateKey): \(error.localizedDescription)", category: .health)
                // Continue with other days even if one fails
            }
        }
        
        // Summary log
        let avgMorningLight = successCount > 0 ? Double(totalMorningLight) / Double(successCount) : 0.0
        AppLogger.success("[ONBOARDING_PRELOAD] ✅ Light exposure estimation complete: \(successCount) succeeded, \(failureCount) failed", category: .health)
        AppLogger.info("[ONBOARDING_PRELOAD] 📊 Average morning light: \(String(format: "%.1f", avgMorningLight)) min/day", category: .health)
        
        if !qualityBreakdown.isEmpty {
            let qualitySummary = qualityBreakdown.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
            AppLogger.info("[ONBOARDING_PRELOAD] 📊 Quality breakdown: \(qualitySummary)", category: .health)
        }
        
        // Verify records were stored (wait a bit for async storage to complete)
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        // ✅ FIX: Filter out today if current hour < 6 when querying stored records
        let currentHour = calendar.component(.hour, from: now)
        let queryEndDate: Date
        if currentHour < 6 {
            // Exclude today from verification query
            queryEndDate = calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart
            AppLogger.info("[ONBOARDING_PRELOAD] 💾 Verification query excludes today (current hour: \(currentHour) < 6)", category: .health)
        } else {
            queryEndDate = now
        }
        
        let nineDaysAgo = calendar.date(byAdding: .day, value: -9, to: queryEndDate) ?? queryEndDate
        let storedRecords = await lightExposureStorage.getRecords(from: nineDaysAgo, to: queryEndDate)
        AppLogger.info("[ONBOARDING_PRELOAD] 💾 Verification: \(storedRecords.count) light exposure records stored in LightExposureStorageManager", category: .health)
        
        if storedRecords.count > 0 {
            let avgStored = storedRecords.map { Double($0.exposure.morningLightMinutes) }.reduce(0.0, +) / Double(storedRecords.count)
            AppLogger.info("[ONBOARDING_PRELOAD] 💾 Average stored morning light: \(String(format: "%.1f", avgStored)) min/day", category: .health)
        }
    }
    
    // MARK: - Post-Meal Behavior Analysis
    private func analyzePostMealBehavior(
        wakeTimeMap: [String: Date]
    ) async throws -> [String: PostMealAnalysis] {
        let healthStore = healthKitManager.healthStoreAccess
        let mealTimingManager = MealTimingManager.shared
        let userPreferences = UserPreferencesManager.shared
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        
        var analysisMap: [String: PostMealAnalysis] = [:]
        
        AppLogger.info("[ONBOARDING_PRELOAD] 🍽️ Starting post-meal behavior analysis for \(wakeTimeMap.count) days...", category: .health)
        
        for (dateKey, wakeTime) in wakeTimeMap {
            guard let date = parseDateKey(dateKey) else {
                AppLogger.warning("[ONBOARDING_PRELOAD] ⚠️ Failed to parse date key: \(dateKey)", category: .health)
                continue
            }
            
            // Skip today if current time is early morning (before wake time)
            if calendar.isDate(date, inSameDayAs: todayStart) {
                let currentHour = calendar.component(.hour, from: now)
                if currentHour < 6 {
                    AppLogger.info("[ONBOARDING_PRELOAD] ⏭️ Skipping post-meal analysis for today (\(dateKey)) - current time is \(currentHour):00 (before wake time)", category: .health)
                    continue
                }
            }
            
            // Calculate meal times for this day
            let dayStart = calendar.startOfDay(for: date)
            let sleepTime = userPreferences.sleepTime
            let sleepHour = calendar.component(.hour, from: sleepTime)
            let sleepMinute = calendar.component(.minute, from: sleepTime)
            let daySleepTime = calendar.date(bySettingHour: sleepHour, minute: sleepMinute, second: 0, of: dayStart) ?? dayStart
            
            let mealTimes = mealTimingManager.calculateMealTimes(wakeTime: wakeTime, sleepTime: daySleepTime)
            
            // Analyze each meal
            var breakfastAnalysis: MealActivityAnalysis?
            var lunchAnalysis: MealActivityAnalysis?
            var dinnerAnalysis: MealActivityAnalysis?
            
            // Breakfast analysis
            if let breakfastAnalysisResult = try await analyzeMealActivity(
                mealTime: mealTimes.breakfastStart,
                date: date,
                healthStore: healthStore
            ) {
                breakfastAnalysis = breakfastAnalysisResult
                AppLogger.debug("[ONBOARDING_PRELOAD] 🍽️ \(dateKey) Breakfast: pre=\(breakfastAnalysisResult.preMealSteps), post=\(breakfastAnalysisResult.postMealSteps), ratio=\(String(format: "%.2f", breakfastAnalysisResult.stepRatio))", category: .health)
            }
            
            // Lunch analysis
            if let lunchAnalysisResult = try await analyzeMealActivity(
                mealTime: mealTimes.lunchStart,
                date: date,
                healthStore: healthStore
            ) {
                lunchAnalysis = lunchAnalysisResult
                AppLogger.debug("[ONBOARDING_PRELOAD] 🍽️ \(dateKey) Lunch: pre=\(lunchAnalysisResult.preMealSteps), post=\(lunchAnalysisResult.postMealSteps), ratio=\(String(format: "%.2f", lunchAnalysisResult.stepRatio))", category: .health)
            }
            
            // Dinner analysis
            if let dinnerAnalysisResult = try await analyzeMealActivity(
                mealTime: mealTimes.dinnerStart,
                date: date,
                healthStore: healthStore
            ) {
                dinnerAnalysis = dinnerAnalysisResult
                AppLogger.debug("[ONBOARDING_PRELOAD] 🍽️ \(dateKey) Dinner: pre=\(dinnerAnalysisResult.preMealSteps), post=\(dinnerAnalysisResult.postMealSteps), ratio=\(String(format: "%.2f", dinnerAnalysisResult.stepRatio))", category: .health)
            }
            
            // Create analysis for this day
            let analysis = PostMealAnalysis(
                date: date,
                breakfast: breakfastAnalysis,
                lunch: lunchAnalysis,
                dinner: dinnerAnalysis
            )
            
            analysisMap[dateKey] = analysis
        }
        
        // Summary log
        let totalDays = analysisMap.count
        let daysWithData = analysisMap.values.filter { $0.breakfast != nil || $0.lunch != nil || $0.dinner != nil }.count
        let avgRatio = analysisMap.values.compactMap { analysis in
            let ratios = [analysis.breakfast, analysis.lunch, analysis.dinner]
                .compactMap { $0?.stepRatio }
            return ratios.isEmpty ? nil : ratios.reduce(0.0, +) / Double(ratios.count)
        }
        let overallAvgRatio = avgRatio.isEmpty ? 0.0 : avgRatio.reduce(0.0, +) / Double(avgRatio.count)
        
        AppLogger.success("[ONBOARDING_PRELOAD] ✅ Post-meal analysis complete: \(daysWithData)/\(totalDays) days with data, avg ratio: \(String(format: "%.2f", overallAvgRatio))", category: .health)
        
        return analysisMap
    }
    
    private func analyzeMealActivity(
        mealTime: Date,
        date: Date,
        healthStore: HKHealthStore
    ) async throws -> MealActivityAnalysis? {
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            throw OnboardingPreloadError.invalidHealthKitType
        }
        
        // Define 30-minute windows before and after meal
        let preMealStart = mealTime.addingTimeInterval(-30 * 60) // 30 min before
        let preMealEnd = mealTime
        let postMealStart = mealTime
        let postMealEnd = mealTime.addingTimeInterval(30 * 60) // 30 min after
        
        // Query pre-meal steps
        let preMealPredicate = HKQuery.predicateForSamples(
            withStart: preMealStart,
            end: preMealEnd,
            options: .strictStartDate
        )
        
        let preMealSteps = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: preMealPredicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                let steps = Int(statistics?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0)
                continuation.resume(returning: steps)
            }
            healthStore.execute(query)
        }
        
        // Query post-meal steps
        let postMealPredicate = HKQuery.predicateForSamples(
            withStart: postMealStart,
            end: postMealEnd,
            options: .strictStartDate
        )
        
        let postMealSteps = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: postMealPredicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                let steps = Int(statistics?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0)
                continuation.resume(returning: steps)
            }
            healthStore.execute(query)
        }
        
        // Only return analysis if we have meaningful data (at least some steps)
        if preMealSteps > 0 || postMealSteps > 0 {
            return MealActivityAnalysis(
                mealTime: mealTime,
                preMealSteps: preMealSteps,
                postMealSteps: postMealSteps
            )
        }
        
        return nil
    }
    
    // MARK: - Storage Methods
    private func storeWakeTimeMap(_ map: [String: Date]) {
        // Convert dates to timestamps for storage
        let timestampMap = map.mapValues { $0.timeIntervalSince1970 }
        UserDefaults.standard.set(timestampMap, forKey: Keys.onboardingWakeTimeMap)
    }
    
    func getWakeTimeMap() -> [String: Date] {
        guard let timestampMap = UserDefaults.standard.dictionary(forKey: Keys.onboardingWakeTimeMap) as? [String: TimeInterval] else {
            return [:]
        }
        
        return timestampMap.mapValues { Date(timeIntervalSince1970: $0) }
    }
    
    private func storeStepData(_ data: [String: Int]) {
        UserDefaults.standard.set(data, forKey: Keys.onboardingStepData)
    }
    
    func getStepData() -> [String: Int] {
        return UserDefaults.standard.dictionary(forKey: Keys.onboardingStepData) as? [String: Int] ?? [:]
    }
    
    private func storeTimeInDaylightData(_ data: [DailyTimeInDaylight]) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encoded = try encoder.encode(data)
            UserDefaults.standard.set(encoded, forKey: Keys.onboardingTimeInDaylightData)
            AppLogger.info("[ONBOARDING_PRELOAD] 💾 Stored \(data.count) Time in Daylight records", category: .health)
        } catch {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ Failed to store Time in Daylight data: \(error.localizedDescription)", category: .health)
        }
    }
    
    func getTimeInDaylightData() -> [DailyTimeInDaylight] {
        guard let data = UserDefaults.standard.data(forKey: Keys.onboardingTimeInDaylightData) else {
            return []
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([DailyTimeInDaylight].self, from: data)
        } catch {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ Failed to load Time in Daylight data: \(error.localizedDescription)", category: .health)
            return []
        }
    }
    
    private func storePostMealAnalysis(_ analysis: [String: PostMealAnalysis]) {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let encoded = try encoder.encode(analysis)
            UserDefaults.standard.set(encoded, forKey: Keys.onboardingPostMealAnalysis)
            AppLogger.info("[ONBOARDING_PRELOAD] 💾 Stored post-meal analysis for \(analysis.count) days", category: .health)
        } catch {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ Failed to store post-meal analysis: \(error.localizedDescription)", category: .health)
        }
    }
    
    func getPostMealAnalysis() -> [String: PostMealAnalysis] {
        guard let data = UserDefaults.standard.data(forKey: Keys.onboardingPostMealAnalysis) else {
            return [:]
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode([String: PostMealAnalysis].self, from: data)
        } catch {
            AppLogger.error("[ONBOARDING_PRELOAD] ❌ Failed to load post-meal analysis: \(error.localizedDescription)", category: .health)
            return [:]
        }
    }
    
    private func markPreloadComplete(hasLocation: Bool) {
        UserDefaults.standard.set(true, forKey: Keys.onboardingDataPreloaded)
        UserDefaults.standard.set(Date(), forKey: Keys.onboardingPreloadTimestamp)
        UserDefaults.standard.set(hasLocation, forKey: Keys.onboardingLocationAvailable)
    }
}

