import Foundation
import SwiftUI

// MARK: - Manual Sleep Manager
// Handles storage and retrieval of manually entered sleep data

class ManualSleepManager: ObservableObject {
    // MARK: - Singleton
    static let shared = ManualSleepManager()
    
    // MARK: - Published Properties
    @Published private(set) var sleepEntries: [ManualSleepEntry] = []
    
    // Expose sleepEntries for debugging (read-only)
    var allSleepEntries: [ManualSleepEntry] {
        return sleepEntries
    }
    
    // MARK: - Constants
    private let saveKey = "manualSleepEntries.v1"
    private let maxStorageDays = 90 // Keep 90 days of sleep entries
    
    // MARK: - Initialization
    private init() {
        loadSleepEntries()
        migrateEntryDates() // Migrate old entries to use wake-up date
        cleanupOldEntries()
    }
    
    /// Migrate existing entries to use wake-up date instead of bedtime date
    private func migrateEntryDates() {
        let calendar = Calendar.current
        var needsSave = false
        
        for (index, entry) in sleepEntries.enumerated() {
            let wakeDay = calendar.startOfDay(for: entry.wakeTime)
            let entryDay = calendar.startOfDay(for: entry.date)
            
            // If entry date doesn't match wake day, it was saved with old logic - migrate it
            if !calendar.isDate(wakeDay, inSameDayAs: entryDay) {
                AppLogger.info("[MANUAL_SLEEP_MANAGER] 🔄 Migrating entry: old date=\(entryDay), wake day=\(wakeDay), wakeTime=\(entry.wakeTime)", category: .health)
                
                // Create new entry with correct date (wake-up day), keeping the same ID
                let migratedEntry = ManualSleepEntry(
                    id: entry.id, // Keep same ID
                    date: wakeDay, // Use wake-up date
                    bedtime: entry.bedtime,
                    wakeTime: entry.wakeTime,
                    notes: entry.notes,
                    createdAt: entry.createdAt
                )
                
                sleepEntries[index] = migratedEntry
                needsSave = true
            }
        }
        
        if needsSave {
            saveSleepEntries()
            AppLogger.info("[MANUAL_SLEEP_MANAGER] ✅ Migrated \(sleepEntries.count) entries to use wake-up date", category: .health)
        }
    }
    
    // MARK: - Public Methods
    
    /// Get the most recent sleep entry for a specific date (last night's sleep)
    /// - Parameter date: The date to check (typically today, for last night's sleep)
    /// - Returns: The most recent sleep entry whose wake time has passed, or the most recent entry if none have passed
    func getLastNightSleep(for date: Date = Date()) -> ManualSleepEntry? {
        let calendar = Calendar.current
        let now = date
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        
        // Find entries from yesterday or today (for last night's sleep)
        // Sleep entries are stored with the date they started (the night)
        let candidateEntries = sleepEntries
            .filter { entry in
                let entryDate = calendar.startOfDay(for: entry.date)
                return entryDate == yesterday || entryDate == today
            }
        
        guard !candidateEntries.isEmpty else { return nil }
        
        // ✅ FIX: Sort by wake time (not bedtime) to find the most recent completed sleep
        // "Last night's sleep" is the sleep that ended most recently
        let sortedByWakeTime = candidateEntries.sorted { $0.wakeTime > $1.wakeTime }
        
        // ✅ FIX: Prefer entries whose wake time has already passed (completed sleep)
        // If it's early morning and no wake time has passed, prefer yesterday's sleep
        let completedEntries = sortedByWakeTime.filter { $0.wakeTime <= now }
        
        if let completedEntry = completedEntries.first {
            // Found a completed sleep entry - this is "last night's sleep"
            return completedEntry
        } else {
            // No completed entries yet (very early morning, sleep still ongoing)
            // Return the most recent entry (likely yesterday's sleep that ended this morning)
            return sortedByWakeTime.first
        }
    }
    
    /// Add a new manual sleep entry
    func addSleepEntry(
        date: Date,
        bedtime: Date,
        wakeTime: Date,
        notes: String? = nil
    ) {
        let calendar = Calendar.current
        let entry = ManualSleepEntry(
            date: date,
            bedtime: bedtime,
            wakeTime: wakeTime,
            notes: notes
        )
        
        // Debug logging removed for cleaner output
        
        // Remove any existing entry for the same date to avoid duplicates
        // Use wake-up date for matching (since entries are now stored with wake-up date)
        sleepEntries.removeAll { existingEntry in
            calendar.isDate(existingEntry.date, inSameDayAs: date)
        }
        
        sleepEntries.append(entry)
        saveSleepEntries()
        
        // Store in historical database (store both bedtime and wake time)
        // ✅ Explicitly specify source as .manual to distinguish from HealthKit sleep
        let durationHours = entry.sleepDurationHours
        HistoricalHealthDataManager.shared.storeSleepAction(date: bedtime, isStart: true, source: .manual)
        HistoricalHealthDataManager.shared.storeSleepAction(date: wakeTime, isStart: false, source: .manual, duration: durationHours)
        
        #if DEBUG
        AppLogger.info("[MANUAL_SLEEP_MANAGER] ✅ Entry saved. Total entries: \(sleepEntries.count)", category: .health)
        #endif
        
        AppLogger.info("[MANUAL_SLEEP] ✅ Added manual sleep entry: \(String(format: "%.1f", entry.sleepDurationHours))h", category: .health)
        
        // ✅ FIX: Invalidate all energy caches since sleep affects all hours
        AppLogger.info("😴 [ENERGY_CACHE] Sleep logged → Invalidating ALL Scientific energy caches (affects all hours)", category: .energy)
        Task { @MainActor in
            // ✅ PHASE 3: Invalidate only Scientific energy caches (Scientific system is the only method)
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            energyScoringEngine.invalidateAllCaches() // Sleep affects all hours, so invalidate all
            PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
        }
    }
    
    /// Delete a sleep entry
    func deleteSleepEntry(_ entry: ManualSleepEntry) {
        sleepEntries.removeAll { $0.id == entry.id }
        saveSleepEntries()
        AppLogger.info("[MANUAL_SLEEP] 🗑️ Deleted manual sleep entry", category: .health)
    }
    
    /// Check if there's a manual sleep entry for last night
    func hasLastNightSleep() -> Bool {
        return getLastNightSleep() != nil
    }
    
    /// Reconstruct manual sleep entries from CloudKit sleep actions
    /// This is called after CloudKit sync to restore manual entries that were lost on reinstall
    func reconstructEntriesFromCloudKit() {
        AppLogger.info("[MANUAL_SLEEP] 🔄 Reconstructing manual sleep entries from CloudKit actions...", category: .health)
        
        let calendar = Calendar.current
        let historicalManager = HistoricalHealthDataManager.shared
        
        // Get all sleep actions from the last 90 days
        var allSleepActions: [HistoricalHealthAction] = []
        
        // Collect sleep actions from all dates
        for dayOffset in 0..<maxStorageDays {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
            let dayStart = calendar.startOfDay(for: date)
            
            let actions = historicalManager.getActions(for: dayStart)
            let sleepActionsForDate = actions.filter { $0.type == .sleep }
            allSleepActions.append(contentsOf: sleepActionsForDate)
        }
        
        guard !allSleepActions.isEmpty else {
            AppLogger.debug("[MANUAL_SLEEP] No sleep actions found in CloudKit", category: .health)
            return
        }
        
        // Separate bedtime and wake time actions
        // ✅ NEW: Only process manual sleep actions (skip HealthKit sleep actions)
        let bedtimeActions = allSleepActions.filter { action in
            action.type == .sleep && 
            action.metadata?["isStart"] == "true" &&
            action.metadata?["source"] != "healthKit"  // ✅ Skip HealthKit sleep actions
        }
        let wakeTimeActions = allSleepActions.filter { action in
            action.type == .sleep && 
            action.metadata?["isStart"] == "false" &&
            action.metadata?["source"] != "healthKit"  // ✅ Skip HealthKit sleep actions
        }
        
        // Pair bedtime and wake time actions
        // Match by finding the closest wake time action after each bedtime action
        var reconstructedCount = 0
        var skippedCount = 0
        var unmatchedCount = 0
        var healthKitSkippedCount = 0
        
        // ✅ NEW: Count HealthKit sleep actions that were skipped
        let healthKitActions = allSleepActions.filter { 
            $0.type == .sleep && $0.metadata?["source"] == "healthKit"
        }
        healthKitSkippedCount = healthKitActions.count / 2 // Divide by 2 since each sleep has 2 actions
        
        for bedtimeAction in bedtimeActions {
            // Find the closest wake time action after this bedtime
            // Wake time should be after bedtime (can be same day or next day)
            let bedtimeTimestamp = bedtimeAction.timestamp
            
            let matchingWakeAction = wakeTimeActions
                .filter { $0.timestamp > bedtimeTimestamp } // Wake time must be after bedtime
                .sorted { $0.timestamp < $1.timestamp } // Sort by time, closest first
                .first // Take the closest one
            
            guard let wakeAction = matchingWakeAction else {
                AppLogger.debug("[MANUAL_SLEEP] ⚠️ Found bedtime action but no matching wake time action (bedtime: \(DateFormatterCache.shortTime.string(from: bedtimeTimestamp)))", category: .health)
                unmatchedCount += 1
                continue
            }
            
            // Use timestamps directly (more accurate than reconstructing from hour/minute)
            let bedtime = bedtimeAction.timestamp
            let wakeTime = wakeAction.timestamp
            
            // Use wake-up date convention (sleep belongs to the day you wake up)
            let wakeDay = calendar.startOfDay(for: wakeTime)
            
            // Check if entry already exists for this date (by wake time)
            if let existingEntry = getSleepEntry(for: wakeDay) {
                // Check if the existing entry matches this one (within 1 hour tolerance)
                let timeDiff = abs(existingEntry.bedtime.timeIntervalSince(bedtime))
                if timeDiff < 3600 { // Within 1 hour
                    AppLogger.debug("[MANUAL_SLEEP] ⏭️ Skipping reconstruction for \(formatDateKey(wakeDay)) - entry already exists (duration: \(String(format: "%.1f", existingEntry.sleepDurationHours))h)", category: .health)
                    skippedCount += 1
                    continue
                }
            }
            
            // Create new manual sleep entry
            let entry = ManualSleepEntry(
                date: wakeDay, // Use wake-up date convention
                bedtime: bedtime,
                wakeTime: wakeTime,
                notes: nil // Notes are not stored in CloudKit
            )
            
            // Validate entry (duration should be reasonable)
            if entry.sleepDurationHours < 1 || entry.sleepDurationHours > 24 {
                AppLogger.warning("[MANUAL_SLEEP] ⚠️ Skipping invalid reconstructed entry: duration=\(String(format: "%.1f", entry.sleepDurationHours))h (bedtime: \(DateFormatterCache.shortTime.string(from: bedtime)), wake: \(DateFormatterCache.shortTime.string(from: wakeTime)))", category: .health)
                continue
            }
            
            sleepEntries.append(entry)
            reconstructedCount += 1
            
            AppLogger.info("[MANUAL_SLEEP] ✅ Reconstructed entry: \(formatDateKey(wakeDay)) - \(String(format: "%.1f", entry.sleepDurationHours))h (bedtime: \(DateFormatterCache.shortTime.string(from: bedtime)), wake: \(DateFormatterCache.shortTime.string(from: wakeTime)))", category: .health)
        }
        
        if reconstructedCount > 0 {
            saveSleepEntries()
            AppLogger.info("[MANUAL_SLEEP] ✅ Reconstructed \(reconstructedCount) manual sleep entries from CloudKit (\(skippedCount) skipped - already exist, \(unmatchedCount) unmatched, \(healthKitSkippedCount) HealthKit actions skipped)", category: .health)
        } else {
            AppLogger.debug("[MANUAL_SLEEP] No new entries reconstructed (\(skippedCount) already exist, \(unmatchedCount) unmatched, \(healthKitSkippedCount) HealthKit actions skipped)", category: .health)
        }
    }
    
    /// Format date key (same as HistoricalHealthAction.dateKey)
    private func formatDateKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: date)
    }

    /// Get sleep entry for a specific date
    /// - Parameter date: The date to check for sleep entries (the day you wake up)
    /// - Returns: The sleep entry for that specific date, if any
    func getSleepEntry(for date: Date) -> ManualSleepEntry? {
        let calendar = Calendar.current

        // #region agent log
        let logData: [String: Any] = [
            "id": "log_\(Int(Date().timeIntervalSince1970 * 1000))_getSleepEntry",
            "timestamp": Int(Date().timeIntervalSince1970 * 1000),
            "location": "ManualSleepManager.swift:167",
            "message": "getSleepEntry called",
            "data": [
                "searchDate": ISO8601DateFormatter().string(from: date),
                "totalEntries": sleepEntries.count,
                "entryDates": sleepEntries.map { ISO8601DateFormatter().string(from: $0.date) },
                "entryWakeTimes": sleepEntries.map { ISO8601DateFormatter().string(from: $0.wakeTime) }
            ],
            "sessionId": "debug-session",
            "runId": "run1",
            "hypothesisId": "H2"
        ]
        if let jsonData = try? JSONSerialization.data(withJSONObject: logData),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            if let fileHandle = FileHandle(forWritingAtPath: "/Users/andai/Documents/Healthapp/.cursor/debug.log") {
                fileHandle.seekToEndOfFile()
                fileHandle.write((jsonString + "\n").data(using: .utf8)!)
                fileHandle.closeFile()
            } else {
                try? jsonString.write(toFile: "/Users/andai/Documents/Healthapp/.cursor/debug.log", atomically: false, encoding: .utf8)
            }
        }
        // #endregion

        // Manual entries are stored with the date the sleep started (bedtime date)
        // But we want to find entries by the wake-up date (standard sleep tracking convention)
        // Sleep that starts Friday night and ends Saturday morning belongs to Saturday
        let result = sleepEntries.first { entry in
            // Use isDate(_:inSameDayAs:) for timezone-aware date comparison
            // This correctly handles cases where wake time is in UTC but we're comparing to local dates
            let matchesWakeTime = calendar.isDate(entry.wakeTime, inSameDayAs: date)

            // #region agent log
            if matchesWakeTime {
                let matchLog: [String: Any] = [
                    "id": "log_\(Int(Date().timeIntervalSince1970 * 1000))_match_found",
                    "timestamp": Int(Date().timeIntervalSince1970 * 1000),
                    "location": "ManualSleepManager.swift:182",
                    "message": "Manual entry match found",
                    "data": [
                        "searchDate": ISO8601DateFormatter().string(from: date),
                        "entryDate": ISO8601DateFormatter().string(from: entry.date),
                        "entryWakeTime": ISO8601DateFormatter().string(from: entry.wakeTime),
                        "entryDuration": entry.sleepDuration
                    ],
                    "sessionId": "debug-session",
                    "runId": "run1",
                    "hypothesisId": "H2"
                ]
                if let jsonData = try? JSONSerialization.data(withJSONObject: matchLog),
                   let jsonString = String(data: jsonData, encoding: .utf8) {
                    if let fileHandle = FileHandle(forWritingAtPath: "/Users/andai/Documents/Healthapp/.cursor/debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write((jsonString + "\n").data(using: .utf8)!)
                        fileHandle.closeFile()
                    }
                }
            }
            // #endregion

            // ONLY match by wake time (the day you wake up)
            // This ensures sleep that starts Friday night and ends Saturday morning is matched to Saturday, not Friday
            return matchesWakeTime
        }
        
        // #region agent log
        if result == nil {
            let noMatchLog: [String: Any] = [
                "id": "log_\(Int(Date().timeIntervalSince1970 * 1000))_no_match",
                "timestamp": Int(Date().timeIntervalSince1970 * 1000),
                "location": "ManualSleepManager.swift:184",
                "message": "No manual entry match found",
                "data": [
                    "searchDate": ISO8601DateFormatter().string(from: date),
                    "totalEntries": sleepEntries.count
                ],
                "sessionId": "debug-session",
                "runId": "run1",
                "hypothesisId": "H2"
            ]
            if let jsonData = try? JSONSerialization.data(withJSONObject: noMatchLog),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                if let fileHandle = FileHandle(forWritingAtPath: "/Users/andai/Documents/Healthapp/.cursor/debug.log") {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write((jsonString + "\n").data(using: .utf8)!)
                    fileHandle.closeFile()
                }
            }
        }
        // #endregion
        
        return result
    }
    
    // MARK: - Private Methods
    
    private func loadSleepEntries() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.debug("[MANUAL_SLEEP] No saved sleep entries found", category: .health)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            sleepEntries = try decoder.decode([ManualSleepEntry].self, from: data)
            AppLogger.info("[MANUAL_SLEEP] Loaded \(sleepEntries.count) sleep entries", category: .health)
        } catch {
            AppLogger.error("[MANUAL_SLEEP] Error loading sleep entries: \(error)", category: .health)
            sleepEntries = []
        }
    }
    
    private func saveSleepEntries() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(sleepEntries)
            UserDefaults.standard.set(data, forKey: saveKey)
        } catch {
            AppLogger.error("[MANUAL_SLEEP] Error saving sleep entries: \(error)", category: .health)
        }
    }
    
    private func cleanupOldEntries() {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -maxStorageDays, to: Date()) ?? Date()
        
        let initialCount = sleepEntries.count
        sleepEntries.removeAll { $0.date < cutoffDate }
        
        if sleepEntries.count < initialCount {
            saveSleepEntries()
            AppLogger.info("[MANUAL_SLEEP] Cleaned up \(initialCount - sleepEntries.count) old entries", category: .health)
        }
    }
}

