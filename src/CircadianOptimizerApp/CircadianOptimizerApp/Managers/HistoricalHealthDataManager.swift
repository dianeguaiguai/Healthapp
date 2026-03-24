import Foundation

private let _healthActionDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = TimeZone.current
    return f
}()

// MARK: - Sleep Action Source
/// Enum to distinguish sleep action sources (for CloudKit storage and reconstruction)
enum SleepActionSource: String {
    case manual = "manual"
    case healthKit = "healthKit"
}

// MARK: - Historical Health Action Storage
/// Stores individual health actions with timestamps for historical reconstruction
struct HistoricalHealthAction: Codable {
    let date: Date
    let hour: Int
    let minute: Int
    let type: HealthActionType
    let icon: String
    let timestamp: Date
    let metadata: [String: String]? // Additional metadata (e.g., meal quality, water amount)
    
    var dateKey: String { _healthActionDateFormatter.string(from: date) }
    
    init(date: Date, hour: Int, minute: Int, type: HealthActionType, icon: String, timestamp: Date, metadata: [String: String]? = nil) {
        self.date = date
        self.hour = hour
        self.minute = minute
        self.type = type
        self.icon = icon
        self.timestamp = timestamp
        self.metadata = metadata
    }
}

// MARK: - Historical Health Data Manager
/// Comprehensive storage for energy scores and all health actions
/// Used for reconstructing historical charts and AI insights
class HistoricalHealthDataManager {
    static let shared = HistoricalHealthDataManager()
    
    private let actionsStorageKey = "historicalHealthActions.v1"
    private let cloudKitSyncKey = "historicalHealthActionsCloudKitSynced.v1"
    private var actions: [String: [HistoricalHealthAction]] = [:] // [dateKey: [actions]]
    private let queue = DispatchQueue(label: "com.circadianoptimizer.historicalHealthData", attributes: .concurrent)
    private let cloudKitService = CloudKitService.shared

    // ✅ Cleanup suppression flag to prevent data loss during recovery operations
    private var cleanupSuppressed = false

    /// Temporarily suppress cleanup during data recovery operations
    private func suppressCleanup() {
        cleanupSuppressed = true
        AppLogger.info("🔍 [HISTORICAL] Health actions cleanup suppressed during data recovery", category: .energy)
    }

    /// Re-enable cleanup after data recovery operations complete
    private func resumeCleanup() {
        cleanupSuppressed = false
        AppLogger.info("🔍 [HISTORICAL] Health actions cleanup resumed after data recovery", category: .energy)
    }

    private init() {
        loadActions()
        // Delay CloudKit sync until app is fully active to avoid TCC privacy violations
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            Task {
                await self.syncWithCloudKit()
            }
        }
    }
    
    // MARK: - Action Storage Operations
    
    /// Store a health action with timestamp
    func storeAction(_ action: HistoricalHealthAction) {
        queue.async(flags: .barrier) {
            let dateKey = action.dateKey
            if self.actions[dateKey] == nil {
                self.actions[dateKey] = []
            }
            
            // Add new action (allow multiple actions per hour)
            self.actions[dateKey]?.append(action)

            // Keep only last 90 days (longer than energy scores for AI insights)
            if !self.cleanupSuppressed {
                self.cleanupOldActions()
            } else {
                AppLogger.debug("🔍 [HISTORICAL] Skipping cleanup for storeAction - suppressed during recovery", category: .energy)
            }

            // Save to persistence
            self.saveActions()
            
            // Sync to CloudKit in background
            Task {
                do {
                    try await self.cloudKitService.saveHistoricalHealthAction(action)
                } catch {
                    AppLogger.error("Failed to sync health action to CloudKit: \(error)", category: .energy)
                }
            }

            // DEBUG: confirm action was stored — did anything trigger a UI refresh?
            let totalForDate = self.actions[dateKey]?.count ?? 0
            AppLogger.debug("🔴 [LOGBOOK_DEBUG] storeAction: type=\(action.type.rawValue) dateKey=\(dateKey) totalStoredToday=\(totalForDate) — waiting to see if SoloModeViewModel picks this up", category: .energy)

            // Notify UI for user-logged actions (water/coffee/meals) — skip sleep/focus/recovery
            // to avoid triggering 70+ reloads during CloudKit background sync
            let userInitiatedTypes: Set<HealthActionType> = [.water, .coffee, .meals]
            if userInitiatedTypes.contains(action.type) {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .healthActionsUpdated, object: action.date)
                }
            }
        }
    }
    
    /// Store multiple actions for a date (e.g., when reconstructing from managers)
    func storeActions(_ actions: [HistoricalHealthAction], for date: Date) {
        queue.async(flags: .barrier) {
            let dateKey = HistoricalHealthAction(
                date: date,
                hour: 0,
                minute: 0,
                type: .water,
                icon: "",
                timestamp: date
            ).dateKey
            
            // Replace all actions for this date
            self.actions[dateKey] = actions

            // Keep only last 90 days
            if !self.cleanupSuppressed {
                self.cleanupOldActions()
            } else {
                AppLogger.debug("🔍 [HISTORICAL] Skipping cleanup for storeActions - suppressed during recovery", category: .energy)
            }

            // Save to persistence
            self.saveActions()
            
            // Sync to CloudKit in background (batch upload)
            Task {
                do {
                    try await self.cloudKitService.saveHistoricalHealthActions(actions)
                } catch {
                    AppLogger.error("Failed to sync health actions to CloudKit: \(error)", category: .energy)
                }
            }
        }
    }
    
    /// Get all actions for a specific date
    func getActions(for date: Date) -> [HistoricalHealthAction] {
        let dateKey = HistoricalHealthAction(
            date: date,
            hour: 0,
            minute: 0,
            type: .water,
            icon: "",
            timestamp: date
        ).dateKey
        
        let targetDate = Calendar.current.startOfDay(for: date)
        return queue.sync {
            guard let actionList = actions[dateKey] else {
                return []
            }
            // Validate that all actions' dates match the requested date
            let filtered = actionList.filter { action in
                let actionDate = Calendar.current.startOfDay(for: action.date)
                return actionDate == targetDate
            }
            // ✅ FIX: Deduplicate actions of same type within 2 seconds (O(n) via Set).
            // CloudKit timestamp round-trip can shift sub-second values across a .5-second
            // boundary, causing the same action to be stored twice (local + CloudKit sync).
            // Bucketing by 2-second window (floor(t/2)) gives identical results to the old
            // abs(...) < 2.0 check while reducing complexity from O(n²) to O(n).
            var seen = Set<String>()
            var deduped: [HistoricalHealthAction] = []
            for action in filtered {
                let bucket = Int(action.timestamp.timeIntervalSince1970 / 2)
                let key = "\(action.type.rawValue)_\(bucket)"
                if seen.insert(key).inserted {
                    deduped.append(action)
                }
            }
            return deduped
        }
    }
    
    /// Get actions for a specific date and hour
    func getActions(for date: Date, hour: Int) -> [HistoricalHealthAction] {
        return getActions(for: date).filter { $0.hour == hour }
    }
    
    /// Get actions for a date range (for weekly/monthly views)
    func getActions(from startDate: Date, to endDate: Date) -> [HistoricalHealthAction] {
        let calendar = Calendar.current
        var allActions: [HistoricalHealthAction] = []
        
        var currentDate = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)
        
        while currentDate <= end {
            allActions.append(contentsOf: getActions(for: currentDate))
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? end
        }
        
        return allActions
    }
    
    /// Convert stored actions to HealthAction array for chart display
    /// ✅ FIX: Ensure precise time reconstruction to match original values
    func getHealthActions(for date: Date) -> [HealthAction] {
        let storedActions = getActions(for: date)
        return storedActions.map { stored in
            // ✅ FIX: Use precise time calculation to avoid rounding errors
            // Reconstruct time from hour and minute exactly as stored
            let time = Double(stored.hour) + (Double(stored.minute) / 60.0)
            return HealthAction(
                type: stored.type,
                time: time,
                icon: stored.icon,
                timestamp: stored.timestamp
            )
        }
    }
    
    // MARK: - Convenience Methods for Storing Actions
    
    /// Store a water action
    func storeWaterAction(date: Date, amount: Int? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = nil
        if let amount = amount {
            metadata = ["amount": "\(amount)"]
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .water,
            icon: "💧",
            timestamp: date,
            metadata: metadata
        )
        storeAction(action)
    }
    
    /// Store a meal action
    func storeMealAction(date: Date, quality: String? = nil, emoji: String? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = nil
        if let quality = quality {
            metadata = ["quality": quality]
        }
        
        // Get meal emoji based on quality or use default
        let mealEmoji = emoji ?? "🍽️"
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .meals,
            icon: mealEmoji,
            timestamp: date,
            metadata: metadata
        )
        storeAction(action)
    }
    
    /// Store a coffee action
    func storeCoffeeAction(date: Date) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .coffee,
            icon: "☕",
            timestamp: date
        )
        storeAction(action)
    }
    
    /// Store an exercise action
    /// - Parameters:
    ///   - date: The date/time of the exercise session start
    ///   - duration: Total duration in minutes
    ///   - moderateDuration: Duration in moderate intensity zone (minutes). Optional.
    ///   - vigorousDuration: Duration in vigorous intensity zone (minutes). Optional.
    func storeExerciseAction(
        date: Date, 
        duration: Int? = nil,
        moderateDuration: Int? = nil,
        vigorousDuration: Int? = nil
    ) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = [:]
        if let duration = duration {
            metadata?["duration"] = "\(duration)"
        }
        if let moderate = moderateDuration {
            metadata?["moderateDuration"] = "\(moderate)"  // ✅ NEW: Store moderate duration
        }
        if let vigorous = vigorousDuration {
            metadata?["vigorousDuration"] = "\(vigorous)"  // ✅ NEW: Store vigorous duration
        }
        
        // Only create metadata if at least one value exists
        if metadata?.isEmpty == true {
            metadata = nil
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .exercise,
            icon: "💪",
            timestamp: date,
            metadata: metadata
        )
        storeAction(action)
    }
    
    /// Store a sleep action
    /// - Parameters:
    ///   - date: The date/time of the sleep action (bedtime or wake time)
    ///   - isStart: true for bedtime, false for wake time
    ///   - source: Source of the sleep data (manual or healthKit). Defaults to .manual for backward compatibility.
    ///   - duration: Optional duration in hours. Should be provided for wake time actions to store duration in metadata.
    func storeSleepAction(date: Date, isStart: Bool, source: SleepActionSource = .manual, duration: Double? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String] = ["isStart": isStart ? "true" : "false"]
        metadata["source"] = source.rawValue  // ✅ NEW: Store source in metadata
        
        // ✅ FIX: Store duration in metadata (for wake time actions)
        if let duration = duration {
            let durationMinutes = Int(duration * 60)
            metadata["duration"] = "\(durationMinutes)"  // Store in minutes for consistency with other actions
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .sleep,
            icon: "😴",
            timestamp: date,
            metadata: metadata
        )
        storeAction(action)
    }
    
    /// Store a light exposure action
    /// ✅ FIX: Check for existing light action for this date/hour/minute to prevent duplicates
    func storeLightAction(date: Date, duration: Int? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = nil
        if let duration = duration {
            metadata = ["duration": "\(duration)"]
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .light,
            icon: "☀️",
            timestamp: date,
            metadata: metadata
        )
        
        // ✅ FIX: Remove any existing light actions for this date/hour/minute before storing
        // This prevents duplicates when storeRecord is called multiple times
        // Use sync to ensure removal happens before storeAction is called
        queue.sync(flags: .barrier) {
            let dateKey = action.dateKey
            if let existingActions = self.actions[dateKey] {
                let beforeCount = existingActions.count
                self.actions[dateKey] = existingActions.filter { existingAction in
                    !(existingAction.type == .light &&
                      existingAction.hour == hour &&
                      existingAction.minute == minute &&
                      calendar.isDate(existingAction.date, inSameDayAs: dayStart))
                }
                let removedCount = beforeCount - (self.actions[dateKey]?.count ?? 0)
                if removedCount > 0 {
                    AppLogger.debug("[HISTORICAL] Removed \(removedCount) duplicate light action(s) for \(dayStart) at \(hour):\(minute) before storing new one", category: .energy)
                }
            }
        }
        
        // Now store the action (will reuse existing storeAction logic)
        storeAction(action)
    }
    
    /// Store a recovery action
    /// ✅ FIX: Check for existing recovery action for this date/hour/minute to prevent duplicates
    /// - Parameters:
    ///   - date: The date/time when the recovery session started
    ///   - duration: Duration of the recovery session in minutes. Optional.
    func storeRecoveryAction(date: Date, duration: Int? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = nil
        if let duration = duration {
            metadata = ["duration": "\(duration)"]  // ✅ NEW: Store duration in metadata
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .recovery,
            icon: "☘️",
            timestamp: date,
            metadata: metadata
        )
        
        // ✅ FIX: Remove any existing recovery actions for this date/hour/minute before storing
        // This prevents duplicates when storeRecoveryAction is called multiple times (start + completion)
        // Use sync to ensure removal happens before storeAction is called
        queue.sync(flags: .barrier) {
            let dateKey = action.dateKey
            if let existingActions = self.actions[dateKey] {
                let beforeCount = existingActions.count
                self.actions[dateKey] = existingActions.filter { existingAction in
                    !(existingAction.type == .recovery &&
                      existingAction.hour == hour &&
                      existingAction.minute == minute &&
                      calendar.isDate(existingAction.date, inSameDayAs: dayStart))
                }
                let removedCount = beforeCount - (self.actions[dateKey]?.count ?? 0)
                if removedCount > 0 {
                    AppLogger.debug("[HISTORICAL] Removed \(removedCount) duplicate recovery action(s) for \(dayStart) at \(hour):\(minute) before storing new one", category: .energy)
                }
            }
        }
        
        // Now store the action (will reuse existing storeAction logic)
        storeAction(action)
    }
    
    /// Store a focus action
    func storeFocusAction(date: Date, duration: Int? = nil) {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let dayStart = calendar.startOfDay(for: date)
        
        var metadata: [String: String]? = nil
        if let duration = duration {
            metadata = ["duration": "\(duration)"]
        }
        
        let action = HistoricalHealthAction(
            date: dayStart,
            hour: hour,
            minute: minute,
            type: .focus,
            icon: "🎯",
            timestamp: date,
            metadata: metadata
        )
        storeAction(action)
    }
    
    // MARK: - Private Methods
    
    private func cleanupOldActions() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        let cutoffKey = _healthActionDateFormatter.string(from: cutoffDate)

        let beforeCount = actions.count
        let affectedKeys = actions.keys.filter { $0 < cutoffKey }
        AppLogger.debug("🔍 [HISTORICAL] Health Actions Cleanup: cutoff=\(cutoffKey), removing \(affectedKeys.count) old keys: \(affectedKeys.sorted())", category: .energy)

        actions = actions.filter { key, _ in key >= cutoffKey }

        let afterCount = actions.count
        AppLogger.debug("🔍 [HISTORICAL] Health Actions Cleanup: \(beforeCount) -> \(afterCount) keys remaining", category: .energy)
    }
    
    private func loadActions() {
        guard let data = UserDefaults.standard.data(forKey: actionsStorageKey) else {
            AppLogger.debug("No stored historical health actions found", category: .energy)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            actions = try decoder.decode([String: [HistoricalHealthAction]].self, from: data)
            AppLogger.info("✅ Loaded historical health actions for \(actions.count) days", category: .energy)
        } catch {
            AppLogger.error("Failed to load historical health actions: \(error)", category: .energy)
            actions = [:]
        }
    }
    
    private func saveActions() {
        // ✅ FIX: Capture a snapshot of actions before encoding
        // Since saveActions() is called from within queue.async(flags: .barrier) blocks,
        // we're already on the queue with exclusive access, so we can safely capture self.actions
        let actionsSnapshot = self.actions
        
        DispatchQueue.global(qos: .utility).async {
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(actionsSnapshot)
                
                DispatchQueue.main.async {
                    UserDefaults.standard.set(data, forKey: self.actionsStorageKey)
                    AppLogger.debug("💾 Saved historical health actions", category: .energy)
                }
            } catch {
                AppLogger.error("Failed to save historical health actions: \(error)", category: .energy)
            }
        }
    }
    
    /// Clear all stored actions (for debugging/testing)
    func clearAllActions() {
        queue.async(flags: .barrier) {
            self.actions = [:]
            DispatchQueue.main.async {
                UserDefaults.standard.removeObject(forKey: self.actionsStorageKey)
                AppLogger.info("✅ Cleared all historical health actions", category: .energy)
            }
        }
    }
    
    // MARK: - CloudKit Sync
    
    /// Sync with CloudKit: download from iCloud and merge with local data
    private func syncWithCloudKit() async {
        // ✅ Suppress cleanup during entire sync operation to preserve historical data
        suppressCleanup()
        // Check if CloudKit is available
        do {
            let accountStatus = try await cloudKitService.checkAccountStatus()
            guard accountStatus == .available else {
                AppLogger.debug("CloudKit not available, skipping sync", category: .energy)
                return
            }
        } catch {
            AppLogger.error("Failed to check CloudKit account status: \(error)", category: .energy)
            return
        }
        
        // Check if we've already synced (migration)
        let hasSynced = UserDefaults.standard.bool(forKey: cloudKitSyncKey)
        
        if !hasSynced {
            // First time: upload existing local data to CloudKit
            await uploadLocalDataToCloudKit()
            UserDefaults.standard.set(true, forKey: cloudKitSyncKey)
        }
        
        // Download from CloudKit and merge
        await downloadFromCloudKit()

        // ✅ Resume cleanup after sync operation completes
        resumeCleanup()
    }
    
    /// Upload existing local data to CloudKit (one-time migration)
    private func uploadLocalDataToCloudKit() async {
        AppLogger.info("📤 Uploading local historical health actions to iCloud...", category: .energy)
        
        let allActions = queue.sync {
            return actions.values.flatMap { $0 }
        }
        
        guard !allActions.isEmpty else {
            AppLogger.debug("No local health actions to upload", category: .energy)
            return
        }
        
        do {
            // Upload in batches for efficiency
            try await cloudKitService.saveHistoricalHealthActions(allActions)
            AppLogger.info("✅ Uploaded \(allActions.count) historical health actions to iCloud", category: .energy)
        } catch {
            AppLogger.error("Failed to upload health actions: \(error)", category: .energy)
        }
    }
    
    /// Download from CloudKit and merge with local data
    private func downloadFromCloudKit() async {
        AppLogger.info("📥 Downloading historical health actions from iCloud...", category: .energy)

        do {
            var totalMerged = 0
            try await cloudKitService.fetchAllHistoricalHealthActions { [weak self] batchActions in
                guard let self = self, !batchActions.isEmpty else { return }

                // Merge this batch into local store under barrier lock
                self.queue.async(flags: .barrier) {
                    // Group by dateKey
                    var cloudActionsByDate: [String: [HistoricalHealthAction]] = [:]
                    for action in batchActions {
                        let dateKey = action.dateKey
                        if cloudActionsByDate[dateKey] == nil {
                            cloudActionsByDate[dateKey] = []
                        }
                        cloudActionsByDate[dateKey]?.append(action)
                    }

                    // Merge: union of local + CloudKit actions, deduplicated with 2-second tolerance.
                    // Using a tolerance window (not exact-second equality) prevents CloudKit
                    // timestamp truncation from creating near-duplicate entries when the same
                    // action's sub-second component rounds differently locally vs in CloudKit.
                    for (dateKey, cloudActionsForDate) in cloudActionsByDate {
                        let existing = self.actions[dateKey] ?? []
                        var merged = existing
                        for cloudAction in cloudActionsForDate {
                            let isDuplicate = merged.contains { existingAction in
                                existingAction.type == cloudAction.type &&
                                abs(existingAction.timestamp.timeIntervalSince(cloudAction.timestamp)) < 2.0
                            }
                            if !isDuplicate {
                                merged.append(cloudAction)
                            }
                        }
                        self.actions[dateKey] = merged
                    }

                    totalMerged += batchActions.count
                    AppLogger.info("✅ Merged batch of \(batchActions.count) health actions from iCloud (total: \(totalMerged))", category: .energy)

                    // Save after each batch
                    self.saveActions()
                }
            }

            // Run post-sync work on main queue after all batches complete
            queue.async(flags: .barrier) {
                // ✅ SKIP CLEANUP during CloudKit sync to preserve ALL historical data
                AppLogger.info("🔍 [HISTORICAL] Skipping cleanup during CloudKit sync to preserve all historical data", category: .energy)
                AppLogger.info("✅ Merged \(totalMerged) health actions from iCloud", category: .energy)

                // ✅ VALIDATION: Log final state after merge (no cleanup)
                DispatchQueue.main.async {
                    self.validateDataIntegrity()

                    // ✅ FIX: Reconstruct manual sleep entries from CloudKit sleep actions
                    // This restores manual entries that were lost on app reinstall
                    ManualSleepManager.shared.reconstructEntriesFromCloudKit()

                    // ✅ NEW: Reconstruct HealthKit sleep data from CloudKit actions
                    // This restores HealthKit sleep data that was lost on app reinstall
                    HealthKitManager.shared.reconstructHealthKitSleepFromCloudKit()

                    // Refresh UI after CloudKit merge so charts and health bar show correct data
                    NotificationCenter.default.post(name: .healthActionsUpdated, object: nil)
                }
            }
        } catch {
            AppLogger.error("Failed to download health actions from CloudKit: \(error)", category: .energy)
        }
    }
    
    /// Manually trigger CloudKit sync (for testing or user-initiated sync)
    func manualSyncWithCloudKit() async {
        await syncWithCloudKit()
    }

    /// Force full re-sync from CloudKit (clears local data first)
    func forceResyncFromCloudKit() async {
        AppLogger.info("🔄 [HISTORICAL] Force re-sync: Clearing local health actions and re-downloading from CloudKit", category: .energy)

        // Clear local data
        queue.async(flags: .barrier) {
            self.actions = [:]
            self.saveActions()
        }

        // Reset sync flag to force re-download
        UserDefaults.standard.set(false, forKey: cloudKitSyncKey)

        // Re-sync everything
        await syncWithCloudKit()

        AppLogger.info("✅ [HISTORICAL] Force re-sync of health actions completed", category: .energy)
    }

    /// Validate data integrity and log current state (for debugging)
    func validateDataIntegrity() {
        queue.sync {
            let totalActions = actions.values.reduce(0) { $0 + $1.count }
            let dateKeys = Array(actions.keys).sorted()
            let today = Date()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.timeZone = TimeZone.current
            let todayKey = formatter.string(from: today)

            AppLogger.info("🔍 [VALIDATION] Historical Health Actions State:", category: .energy)
            AppLogger.info("🔍 [VALIDATION] - Total dates: \(actions.count)", category: .energy)
            AppLogger.info("🔍 [VALIDATION] - Total actions: \(totalActions)", category: .energy)
            AppLogger.info("🔍 [VALIDATION] - Today's key: \(todayKey)", category: .energy)
            AppLogger.info("🔍 [VALIDATION] - Available date keys: \(dateKeys)", category: .energy)
            AppLogger.info("🔍 [VALIDATION] - Has today's data: \(actions[todayKey] != nil)", category: .energy)

            if let todaysActions = actions[todayKey] {
                AppLogger.info("🔍 [VALIDATION] - Today's action count: \(todaysActions.count)", category: .energy)
            }

            // Log action types for each date to verify diversity
            for dateKey in dateKeys.prefix(5) { // Show first 5 dates
                if let dayActions = actions[dateKey] {
                    let actionTypes = Set(dayActions.map { $0.type.rawValue })
                    let typeCounts = Dictionary(grouping: dayActions, by: { $0.type.rawValue }).mapValues { $0.count }
                    AppLogger.info("🔍 [VALIDATION] - \(dateKey): \(dayActions.count) actions", category: .energy)
                    AppLogger.info("🔍 [VALIDATION]   - Types present: \(actionTypes.sorted())", category: .energy)
                    AppLogger.info("🔍 [VALIDATION]   - Type counts: \(typeCounts)", category: .energy)
                }
            }

            // ✅ NEW: Check for missing action types across all dates
            let allActionTypes: Set<String> = ["water", "meals", "coffee", "exercise", "sleep", "light", "recovery", "focus", "movement"]
            let presentTypes = Set(actions.values.flatMap { $0 }.map { $0.type.rawValue })
            let missingTypes = allActionTypes.subtracting(presentTypes)

            if !missingTypes.isEmpty {
                AppLogger.warning("🔍 [VALIDATION] Missing action types in historical data: \(missingTypes.sorted())", category: .energy)
            } else {
                AppLogger.info("🔍 [VALIDATION] All action types present in historical data ✅", category: .energy)
            }
        }
    }
}

