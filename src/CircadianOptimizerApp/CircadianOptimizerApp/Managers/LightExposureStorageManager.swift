import Foundation

// Import DateFormatterCache for date formatting

// MARK: - Light Exposure Storage Manager

/// Manages historical light exposure data storage and retrieval
/// Handles persistence, caching, and data lifecycle management
class LightExposureStorageManager: ObservableObject {
    static let shared = LightExposureStorageManager()
    
    // MARK: - Published Properties
    
    @Published var cachedRecords: [DailyLightRecord] = []
    @Published var lastSyncDate: Date?
    
    // MARK: - Configuration
    
    private struct StorageConstants {
        static let maxCacheDays: Int = 90  // Keep 90 days in memory
        static let cacheKey = "lightExposureRecords"
        static let syncDateKey = "lightExposureLastSync"
    }
    
    // MARK: - Dependencies
    
    private let lightExposureEstimator: LightExposureEstimator
    
    // MARK: - Concurrent Estimation Prevention
    
    private var estimatingDates: Set<Date> = []
    private let estimationLock = NSLock()
    
    // MARK: - Initialization
    
    private init() {
        self.lightExposureEstimator = LightExposureEstimator()
        loadCachedRecords()
    }
    
    // MARK: - Public API
    
    /// Store a daily light record
    func storeRecord(_ record: DailyLightRecord) async throws {
        // ✅ FIX: Don't overwrite good records with bad ones (0 minutes)
        let shouldSkip = await MainActor.run {
            let calendar = Calendar.current
            let existing = cachedRecords.first { calendar.isDate($0.date, inSameDayAs: record.date) }
            
            // If we have an existing record with data and the new one has 0 minutes, don't overwrite
            if let existing = existing,
               existing.exposure.morningLightMinutes > 0,
               record.exposure.morningLightMinutes == 0 {
                let now = Date()
                let currentHour = calendar.component(.hour, from: now)
                // Only skip if it's past morning (after 10 AM) - otherwise allow updates during morning
                if currentHour >= 10 {
                    AppLogger.warning("[LIGHT_STORAGE] ⚠️ Skipping storage - would overwrite \(existing.exposure.morningLightMinutes) min record with 0 min (current hour: \(currentHour))", category: .energy)
                    return true
                }
            }
            
            // Remove existing record for same date if present
            cachedRecords.removeAll { $0.date.isSameDay(as: record.date) }
            cachedRecords.append(record)
            
            // Sort by date (most recent first)
            cachedRecords.sort { $0.date > $1.date }
            
            // Trim cache if too large
            if cachedRecords.count > StorageConstants.maxCacheDays {
                cachedRecords = Array(cachedRecords.prefix(StorageConstants.maxCacheDays))
            }
            
            return false
        }
        
        // Skip persistence if we're not storing
        if shouldSkip {
            return
        }
        
        // Persist to storage
        try await persistRecords()

        // ✅ NEW: Store light actions in HistoricalHealthDataManager for CloudKit sync
        // Only log if there was meaningful light exposure (> 0 minutes)
        if record.exposure.morningLightMinutes > 0 {
            let lightTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: record.date) ?? record.date
            HistoricalHealthDataManager.shared.storeLightAction(date: lightTime, duration: record.exposure.morningLightMinutes)
            AppLogger.debug("[LIGHT_STORAGE] Logged \(record.exposure.morningLightMinutes) min light exposure to HistoricalHealthDataManager", category: .energy)
        }

        AppLogger.info("[LIGHT_STORAGE] Stored record for \(record.date)", category: .energy)
    }
    
    /// Get records for a specific date range
    func getRecords(from startDate: Date, to endDate: Date) async -> [DailyLightRecord] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        
        // Return cached records in range
        return await MainActor.run {
            return cachedRecords.filter { record in
                let recordDate = calendar.startOfDay(for: record.date)
                return recordDate >= start && recordDate <= end
            }
        }
    }
    
    /// Get records for a specific week
    func getWeeklyRecords(for weekStartDate: Date) async -> [DailyLightRecord] {
        let calendar = Calendar.current
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: weekStartDate)) else {
            return []
        }
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else {
            return []
        }
        
        return await getRecords(from: weekStart, to: weekEnd)
    }
    
    /// Get the most recent record
    func getMostRecentRecord() async -> DailyLightRecord? {
        return await MainActor.run {
            return cachedRecords.first
        }
    }
    
    /// Get or estimate record for a specific date
    func getOrEstimateRecord(for date: Date) async throws -> DailyLightRecord {
        let calendar = Calendar.current
        let targetDate = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: Date())
        let isToday = calendar.isDate(targetDate, inSameDayAs: today)
        
        AppLogger.info("[LIGHT_STORAGE] 🔍 Getting or estimating record for date: \(targetDate) (isToday: \(isToday))", category: .energy)
        
        // ✅ FIX: Check if today and before wake time - don't estimate
        if isToday {
            // ✅ FIX: Check cache first for today - don't overwrite good records
            let existing = await MainActor.run {
                cachedRecords.first { calendar.isDate($0.date, inSameDayAs: targetDate) }
            }
            
            // If we have an existing record with actual data (not 0 minutes), use it
            // Only re-estimate if:
            // 1. No record exists, OR
            // 2. Record has 0 minutes and it's past the morning window (after 10 AM)
            if let existing = existing, existing.exposure.morningLightMinutes > 0 {
                let now = Date()
                let currentHour = calendar.component(.hour, from: now)
                
                // If it's still morning (before 10 AM), the record might be incomplete
                // Otherwise, use the existing record to prevent overwriting with bad data
                if currentHour >= 10 {
                    AppLogger.info("[LIGHT_STORAGE] ✅ Using existing record for today - morning light: \(existing.exposure.morningLightMinutes) min (current hour: \(currentHour))", category: .energy)
                    return existing
                } else {
                    AppLogger.info("[LIGHT_STORAGE] 📅 Today's date - existing record found but it's still morning (hour: \(currentHour)), will re-estimate", category: .energy)
                }
            }
            
            let now = Date()
            let currentHour = calendar.component(.hour, from: now)
            
            // If current hour < 6, return 0 minutes (don't estimate future data)
            if currentHour < 6 {
                AppLogger.info("[LIGHT_STORAGE] ⏭️ Skipping estimation for today - current time is \(currentHour):00 (before wake time)", category: .energy)
                let wakeTime = getUserWakeTime(for: date)
                // Return record with 0 minutes
                let zeroExposure = LightExposure(
                    morningLightMinutes: 0,
                    morningLightIntensity: .moderate,
                    morningLightTimestamp: nil,
                    eveningLightCutoff: nil,
                    eveningScreenTime: 0,
                    naturalLightHours: 0.0,
                    artificialBrightLightMinutes: 0,
                    dataSource: .inferred,
                    confidence: 0.0,
                    calculatedAt: now
                )
                let record = DailyLightRecord(
                    id: UUID(),
                    date: targetDate,
                    wakeTime: wakeTime,
                    exposure: zeroExposure,
                    inferenceInputs: LightInferenceInputs(
                        morningStepCount: 0,
                        morningWorkoutDetected: false,
                        morningWorkoutType: nil,
                        outdoorLocationMinutes: 0,
                        screenBrightnessData: nil,
                        weatherData: nil,
                        sunriseTime: nil,
                        sunsetTime: nil,
                        timeOfDay: .night
                    )
                )
                return record
            }
            
            // Also check if wake time is in the future
            let wakeTime = getUserWakeTime(for: date)
            if wakeTime > now {
                AppLogger.info("[LIGHT_STORAGE] ⏭️ Skipping estimation for today - wake time (\(DateFormatterCache.shortTime.string(from: wakeTime))) is in the future", category: .energy)
                // Return record with 0 minutes
                let zeroExposure = LightExposure(
                    morningLightMinutes: 0,
                    morningLightIntensity: .moderate,
                    morningLightTimestamp: nil,
                    eveningLightCutoff: nil,
                    eveningScreenTime: 0,
                    naturalLightHours: 0.0,
                    artificialBrightLightMinutes: 0,
                    dataSource: .inferred,
                    confidence: 0.0,
                    calculatedAt: now
                )
                let record = DailyLightRecord(
                    id: UUID(),
                    date: targetDate,
                    wakeTime: wakeTime,
                    exposure: zeroExposure,
                    inferenceInputs: LightInferenceInputs(
                        morningStepCount: 0,
                        morningWorkoutDetected: false,
                        morningWorkoutType: nil,
                        outdoorLocationMinutes: 0,
                        screenBrightnessData: nil,
                        weatherData: nil,
                        sunriseTime: nil,
                        sunsetTime: nil,
                        timeOfDay: .night
                    )
                )
                return record
            }
            
            AppLogger.info("[LIGHT_STORAGE] 📅 Today's date - will re-estimate (data can change)", category: .energy)
        } else {
            // For past dates, check cache first
            let existing = await MainActor.run {
                cachedRecords.first { calendar.isDate($0.date, inSameDayAs: targetDate) }
            }
            
            if let existing = existing {
                AppLogger.info("[LIGHT_STORAGE] ✅ Found cached record for \(targetDate) - morning light: \(existing.exposure.morningLightMinutes) min", category: .energy)
                return existing
            }
        }
        
        // ✅ FIX: Prevent concurrent estimations for the same date
        estimationLock.lock()
        let isCurrentlyEstimating = estimatingDates.contains(targetDate)
        if isCurrentlyEstimating {
            estimationLock.unlock()
            AppLogger.info("[LIGHT_STORAGE] ⏳ Another estimation in progress for \(targetDate), waiting...", category: .energy)
            // Wait a bit and check cache again
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
            let existing = await MainActor.run {
                cachedRecords.first { calendar.isDate($0.date, inSameDayAs: targetDate) }
            }
            if let existing = existing {
                AppLogger.info("[LIGHT_STORAGE] ✅ Found record after waiting (concurrent estimation completed) - morning light: \(existing.exposure.morningLightMinutes) min", category: .energy)
                return existing
            }
            // If still not found, continue with estimation
            AppLogger.info("[LIGHT_STORAGE] ⚠️ No record found after waiting, proceeding with estimation", category: .energy)
        }
        estimatingDates.insert(targetDate)
        estimationLock.unlock()
        
        // Ensure we remove from set when done
        defer {
            estimationLock.lock()
            estimatingDates.remove(targetDate)
            estimationLock.unlock()
        }
        
        AppLogger.info("[LIGHT_STORAGE] 📊 Estimating light exposure for \(targetDate)", category: .energy)
        
        // Estimate if not in cache
        let exposure = try await lightExposureEstimator.estimateLightExposure(for: date)
        let wakeTime = getUserWakeTime(for: date)
        
        // Create record with minimal inference inputs (since we're estimating)
        let record = DailyLightRecord(
            id: UUID(),
            date: targetDate,
            wakeTime: wakeTime,
            exposure: exposure,
            inferenceInputs: LightInferenceInputs(
                morningStepCount: exposure.morningLightMinutes * 100, // Rough estimate
                morningWorkoutDetected: exposure.morningLightIntensity == .natural,
                morningWorkoutType: exposure.morningLightIntensity == .natural ? "outdoor" : nil,
                outdoorLocationMinutes: Int(exposure.naturalLightHours * 60),
                        screenBrightnessData: nil,
                        weatherData: nil,
                        sunriseTime: nil,
                        sunsetTime: nil,
                        timeOfDay: .daytime
            )
        )
        
        // Store the estimated record (will replace existing if today)
        try await storeRecord(record)
        
        AppLogger.info("[LIGHT_STORAGE] ✅ Estimated and stored record for \(targetDate) - morning light: \(exposure.morningLightMinutes) min, quality: \(exposure.qualityRating.rawValue)", category: .energy)
        
        return record
    }
    
    /// Load fresh light exposure data for the last 7 days (similar to sleep FAB)
    /// Called when user opens Light Exposure FAB
    func loadFreshLightData() async throws {
        AppLogger.info("☀️ [LIGHT_STORAGE] User opened Light FAB - loading fresh light data", category: .energy)
        
        // ✅ FIX: First ensure we have wake time data for the last 7 days
        // This ensures we use actual wake times instead of falling back to user preferences (7 AM default)
        let healthKitManager = HealthKitManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) else {
            return
        }
        
        // Check if we already have sleep data for the dates we need
        var needsSleepData = false
        for dayOffset in 0..<7 {
            guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: sixDaysAgo) else { continue }
            let hasSleepData = healthKitManager.dailySleepData.contains { calendar.isDate($0.date, inSameDayAs: dayDate) && $0.wakeTime != nil }
            if !hasSleepData {
                needsSleepData = true
                break
            }
        }
        
        // Load sleep data if we don't have it for all dates
        if needsSleepData {
            healthKitManager.loadFreshSleepData() // Load sleep data to get wake times
            
            // Wait for sleep data to load (HealthKit queries are async)
            // Poll for up to 2 seconds to see if sleep data becomes available
            for _ in 0..<10 {
                try await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds
                
                // Check if we now have sleep data for all dates
                var allDatesHaveData = true
                for dayOffset in 0..<7 {
                    guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: sixDaysAgo) else { continue }
                    let hasSleepData = healthKitManager.dailySleepData.contains { calendar.isDate($0.date, inSameDayAs: dayDate) && $0.wakeTime != nil }
                    if !hasSleepData {
                        allDatesHaveData = false
                        break
                    }
                }
                
                if allDatesHaveData {
                    AppLogger.info("☀️ [LIGHT_STORAGE] ✅ Sleep data loaded, proceeding with light estimation", category: .energy)
                    break
                }
            }
        }
        
        // Query and store records for the last 7 days
        // Now getOrEstimateRecord will use actual wake times from HealthKit if available
        for dayOffset in 0..<7 {
            guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: sixDaysAgo) else { continue }
            
            // Get or estimate record for this day (will use actual wake time from HealthKit if available)
            do {
                _ = try await getOrEstimateRecord(for: dayDate)
            } catch {
                AppLogger.error("[LIGHT_STORAGE] Failed to load record for \(dayDate): \(error)", category: .energy)
            }
        }
        
        AppLogger.info("☀️ [LIGHT_STORAGE] ✅ Finished loading fresh light data for last 7 days", category: .energy)
    }
    
    /// Sync records for a date range (fetch from estimator if missing)
    func syncRecords(from startDate: Date, to endDate: Date) async throws {
        AppLogger.info("[LIGHT_STORAGE] 🔄 Syncing records from \(startDate) to \(endDate)", category: .energy)
        let calendar = Calendar.current
        var currentDate = calendar.startOfDay(for: startDate)
        let endDate = calendar.startOfDay(for: endDate)
        
        var recordsFound = 0
        var recordsEstimated = 0
        
        while currentDate <= endDate {
            // Check if we already have this date
            let hasRecord = await MainActor.run {
                cachedRecords.contains { calendar.isDate($0.date, inSameDayAs: currentDate) }
            }
            
            if !hasRecord {
                // Estimate and store
                AppLogger.info("[LIGHT_STORAGE] 📊 Missing record for \(currentDate), estimating...", category: .energy)
                _ = try await getOrEstimateRecord(for: currentDate)
                recordsEstimated += 1
            } else {
                recordsFound += 1
            }
            
            // Move to next day
            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else {
                break
            }
            currentDate = nextDate
        }
        
        await MainActor.run {
            lastSyncDate = Date()
        }
        
        // Persist after sync
        try await persistRecords()
        
        AppLogger.info("[LIGHT_STORAGE] ✅ Sync complete - Found: \(recordsFound), Estimated: \(recordsEstimated)", category: .energy)
    }
    
    /// Force re-estimation for a specific date (clears cache and re-estimates)
    func forceReEstimate(for date: Date) async throws -> DailyLightRecord {
        AppLogger.info("[LIGHT_STORAGE] 🔄 Force re-estimating record for \(date)", category: .energy)
        
        // Remove existing record from cache
        let calendar = Calendar.current
        let targetDate = calendar.startOfDay(for: date)
        
        await MainActor.run {
            cachedRecords.removeAll { calendar.isDate($0.date, inSameDayAs: targetDate) }
        }
        
        // Re-estimate
        return try await getOrEstimateRecord(for: date)
    }
    
    /// Clear old records (older than maxCacheDays)
    func clearOldRecords() async {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -StorageConstants.maxCacheDays, to: Date()) ?? Date()
        
        await MainActor.run {
            cachedRecords.removeAll { $0.date < cutoffDate }
        }
        
        try? await persistRecords()
        
        AppLogger.info("[LIGHT_STORAGE] Cleared records older than \(StorageConstants.maxCacheDays) days", category: .energy)
    }
    
    // MARK: - Private Methods
    
    /// Load cached records from persistent storage
    private func loadCachedRecords() {
        guard let data = UserDefaults.standard.data(forKey: StorageConstants.cacheKey) else {
            AppLogger.info("[LIGHT_STORAGE] No cached records found", category: .energy)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let records = try decoder.decode([DailyLightRecord].self, from: data)
            
            cachedRecords = records.sorted { $0.date > $1.date }
            lastSyncDate = UserDefaults.standard.object(forKey: StorageConstants.syncDateKey) as? Date
            
            AppLogger.info("[LIGHT_STORAGE] Loaded \(records.count) cached records", category: .energy)
        } catch {
            AppLogger.error("[LIGHT_STORAGE] Failed to load cached records: \(error)", category: .energy)
        }
    }
    
    /// Persist records to storage
    private func persistRecords() async throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        let data = try encoder.encode(cachedRecords)
        UserDefaults.standard.set(data, forKey: StorageConstants.cacheKey)
        
        if let syncDate = lastSyncDate {
            UserDefaults.standard.set(syncDate, forKey: StorageConstants.syncDateKey)
        }
    }
    
    /// Get user wake time for a specific date
    private func getUserWakeTime(for date: Date) -> Date {
        let calendar = Calendar.current
        let userWakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: userWakeTime)
        let wakeMinute = calendar.component(.minute, from: userWakeTime)
        
        return calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: date) ?? date
    }
}

// MARK: - Date Extension

extension Date {
    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }
}

