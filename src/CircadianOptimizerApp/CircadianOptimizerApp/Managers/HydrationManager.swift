import Foundation
import Combine

// MARK: - Hydration Manager
// Handles hydration tracking and reminder scheduling

class HydrationManager: ObservableObject {
    // MARK: - Singleton
    static let shared = HydrationManager()
    
    // MARK: - Published Properties
    @Published private(set) var hydrationLogs: [HydrationLog] = []
    @Published private(set) var dailyTotal: Int = 0 // Current day's total in ml
    
    // MARK: - Constants
    private let saveKey = "hydrationLogs.v1"
    private let lastResetDateKey = "hydrationLastResetDate.v1"
    private let maxStorageDays = 30 // Keep 30 days of hydration logs
    private let reminderIdentifierPrefix = "hydration_reminder_"
    
    // MARK: - Dependencies
    private var notificationManager: NotificationManager?
    private var userPreferencesManager: UserPreferencesManager
    private var minuteSubscriptionCancellable: AnyCancellable?
    private weak var focusBlockManager: FocusBlockManager? // For context-aware reminders
    private var focusBlockCancellable: AnyCancellable? // Observer for focus block changes

    // Scheduling state to prevent redundant scheduling during startup
    private var lastSchedulingTime: Date?
    private let minimumSchedulingInterval: TimeInterval = 300 // 5 minutes between scheduling attempts
    
    // Smart reminder configuration (optimized for performance)
    private let recentIntakeThreshold: TimeInterval = 45 * 60 // Skip if user drank in last 45 minutes
    private let preFocusBlockReminderOffset: TimeInterval = 10 * 60 // 10 minutes before focus block
    private let minimumFocusBlockDurationForReminder: TimeInterval = 60 * 60 // Only for blocks 60+ minutes
    
    // MARK: - Initialization
    private init() {
        self.userPreferencesManager = UserPreferencesManager.shared
        loadHydrationLogs()
        cleanupOldLogs()
        updateDailyTotal() // Always recalculate daily total after loading logs
        checkAndResetIfNeeded()
        setupMidnightResetTimer()
    }
    
    func setNotificationManager(_ manager: NotificationManager) {
        self.notificationManager = manager
    }
    
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
        
        // Observe focus block changes to reschedule reminders when blocks are added/removed
        focusBlockCancellable?.cancel()
        focusBlockCancellable = manager.$focusBlocks
            .debounce(for: .milliseconds(500), scheduler: DispatchQueue.main) // Debounce to avoid excessive rescheduling
            .sink { [weak self] _ in
                guard let self = self,
                      self.userPreferencesManager.hydrationRemindersEnabled else { return }
                
                // Reschedule reminders when focus blocks change (new conflicts or pre-block reminders)
                AppLogger.debug("🔄 [HYDRATION] Focus blocks changed, rescheduling reminders", category: .health)
                self.forceScheduleHydrationReminders()
            }
    }
    
    // MARK: - Persistence Methods
    
    private func loadHydrationLogs() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.debug("No saved hydration logs found", category: .health)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            hydrationLogs = try decoder.decode([HydrationLog].self, from: data)
            AppLogger.info("Loaded \(hydrationLogs.count) hydration logs", category: .health)
        } catch {
            AppLogger.error("Error loading hydration logs: \(error)", category: .health)
            hydrationLogs = []
        }
    }
    
    private func saveHydrationLogs() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(hydrationLogs)
            UserDefaults.standard.set(data, forKey: saveKey)
            AppLogger.debug("Saved \(hydrationLogs.count) hydration logs", category: .health)
        } catch {
            AppLogger.error("Error saving hydration logs: \(error)", category: .health)
        }
    }
    
    private func cleanupOldLogs() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -maxStorageDays, to: Date()) ?? Date()
        let initialCount = hydrationLogs.count
        hydrationLogs.removeAll { log in
            log.timestamp < cutoffDate
        }
        
        if hydrationLogs.count != initialCount {
            AppLogger.info("Cleaned up \(initialCount - hydrationLogs.count) old hydration logs", category: .health)
            saveHydrationLogs()
        }
    }
    
    private func updateDailyTotal() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let newTotal = hydrationLogs
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .reduce(0) { $0 + $1.amount }
        
        // Only update @Published property if value actually changed to prevent unnecessary view updates
        if newTotal != dailyTotal {
            dailyTotal = newTotal
        }
    }
    
    /// Check if we've crossed into a new day and reset if needed
    /// This ensures the daily total resets at midnight (0:00)
    /// - Parameter async: If true, performs the update asynchronously to avoid SwiftUI warnings
    private func checkAndResetIfNeeded(async: Bool = false) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Get the last reset date from UserDefaults
        let lastResetDate: Date
        if let savedDate = UserDefaults.standard.object(forKey: lastResetDateKey) as? Date {
            lastResetDate = calendar.startOfDay(for: savedDate)
        } else {
            // First time - set to today
            lastResetDate = today
            UserDefaults.standard.set(today, forKey: lastResetDateKey)
        }
        
        // Check if day actually changed - if not, no update needed
        let dayChanged = !calendar.isDate(lastResetDate, inSameDayAs: today)
        
        if !dayChanged {
            // Same day - no update needed, just return
            return
        }
        
        // Day changed - need to update
        if async {
            // Defer update to avoid SwiftUI warnings about publishing during view updates
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                AppLogger.info("🔄 [HYDRATION] Day changed - resetting daily hydration total at midnight", category: .health)
                UserDefaults.standard.set(today, forKey: self.lastResetDateKey)
                self.updateDailyTotal()
            }
        } else {
            // Synchronous update (safe when not in view update cycle)
            AppLogger.info("🔄 [HYDRATION] Day changed - resetting daily hydration total at midnight", category: .health)
            UserDefaults.standard.set(today, forKey: lastResetDateKey)
            updateDailyTotal()
        }
    }
    
    /// Set up a timer that checks for midnight reset
    /// Set up a subscription to TimeUpdateService for minute-level checks
    /// OPTIMIZED: Only checks if day changed, doesn't update dailyTotal unnecessarily
    private func setupMidnightResetTimer() {
        // Cancel any existing subscription
        minuteSubscriptionCancellable?.cancel()

        // Subscribe to minute updates from centralized TimeUpdateService
        // Only check for day change, don't update dailyTotal unless day actually changed
        minuteSubscriptionCancellable = TimeUpdateService.shared.minutePublisher
            .sink { [weak self] _ in
                guard let self = self else { return }
                // Only check if day changed - don't recalculate dailyTotal every minute
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                
                let lastResetDate: Date
                if let savedDate = UserDefaults.standard.object(forKey: self.lastResetDateKey) as? Date {
                    lastResetDate = calendar.startOfDay(for: savedDate)
                } else {
                    lastResetDate = today
                    UserDefaults.standard.set(today, forKey: self.lastResetDateKey)
                }
                
                // Only update if day actually changed
                if !calendar.isDate(lastResetDate, inSameDayAs: today) {
                    AppLogger.info("🔄 [HYDRATION] Day changed - resetting daily hydration total at midnight", category: .health)
                    UserDefaults.standard.set(today, forKey: self.lastResetDateKey)
                    self.updateDailyTotal() // Only update when day changes
                }
            }

        AppLogger.debug("Set up midnight reset subscription to TimeUpdateService for hydration (optimized: only updates on day change)", category: .health)
    }
    
    /// Public method to manually check and reset if needed
    /// Call this when app becomes active to ensure reset happens even if timer missed it
    func checkForDayChange() {
        checkAndResetIfNeeded()
    }
    
    // MARK: - Public Methods
    
    /// Log hydration intake
    /// - Parameters:
    ///   - amount: Amount in ml
    ///   - blockId: Optional focus block ID if logged during a focus block
    func logHydration(amount: Int, timestamp: Date = Date(), blockId: UUID? = nil) {
        let duringFocusBlock = blockId != nil
        
        let log = HydrationLog(
            timestamp: timestamp,
            amount: amount,
            duringFocusBlock: duringFocusBlock,
            blockId: blockId
        )
        
        // ✅ OPTIMISTIC UI: Update immediately
        hydrationLogs.append(log)
        updateDailyTotal()
        
        AppLogger.info("Logged \(amount)ml of hydration (total today: \(dailyTotal)ml)", category: .health)
        
        // Store in historical database
        HistoricalHealthDataManager.shared.storeWaterAction(date: timestamp, amount: amount)
        
        // ✅ Invalidate energy cache immediately
        invalidateEnergyCache()
        
        // ✅ Save asynchronously in background (non-blocking)
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            self.saveHydrationLogs()
        }
        
        // Provide haptic feedback
        HapticManager.shared.playSuccess()
        
        // OPTIMIZATION: Smart rescheduling when user drinks
        // 1. If goal is met, cancel all remaining reminders
        // 2. If goal not met, reschedule to cancel reminders within 45min window
        if userPreferencesManager.hydrationRemindersEnabled {
            let progress = getHydrationProgress()
            if progress >= 1.0 {
                // Goal met - cancel all remaining reminders
                AppLogger.debug("✅ [HYDRATION] Goal met after logging, canceling all reminders", category: .health)
                cancelHydrationReminders()
            } else {
                // Reschedule to cancel reminders that are now unnecessary (within 45min window)
                // Use debounced rescheduling to avoid excessive work
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                    guard let self = self else { return }
                    AppLogger.debug("🔄 [HYDRATION] Rescheduling reminders after intake (to cancel unnecessary ones)", category: .health)
                    self.forceScheduleHydrationReminders()
                }
            }
        }
    }
    
    /// Invalidate energy cache when hydration is logged
    private func invalidateEnergyCache() {
        Task { @MainActor in
            // ✅ PHASE 3: Invalidate only Scientific energy caches (mitochondrial system no longer used)
            PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()

            // ✅ FIX: Also invalidate EnergyScoringEngine cache to trigger UI updates
            let hour = Calendar.current.component(.hour, from: Date())
            AppLogger.info("💧 [ENERGY_CACHE] Hydration logged → Invalidating Scientific energy cache for hour \(hour)", category: .energy)
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            energyScoringEngine.invalidateCache(for: hour)
            
            // Trigger energy score refresh (non-blocking)
            let _ = await PerformanceOptimizedUnifiedEnergyService.shared.getCurrentEnergyScore(energyDisplayMode: true)
        }
    }
    
    /// Get daily hydration goal in ml
    /// - Returns: Daily hydration goal
    func getHydrationGoal() -> Int {
        // For now, use a default. Could be made configurable later
        return HydrationConstants.defaultDailyGoal
    }
    
    /// Get daily hydration total
    /// - Returns: Total hydration for today in ml
    /// OPTIMIZED: Removed automatic checkAndResetIfNeeded to prevent unnecessary updates
    /// Day change is now handled by the minute timer subscription
    func getDailyHydrationTotal() -> Int {
        return dailyTotal
    }
    
    /// Get hydration progress (0.0 to 1.0+)
    /// - Returns: Progress towards daily goal
    /// OPTIMIZED: Removed automatic checkAndResetIfNeeded to prevent unnecessary updates
    func getHydrationProgress() -> Double {
        let goal = Double(getHydrationGoal())
        guard goal > 0 else { return 0 }
        return Double(dailyTotal) / goal
    }
    
    /// Check if user is under-hydrated (below 50% of goal)
    /// - Returns: True if under-hydrated
    func isUnderHydrated() -> Bool {
        return getHydrationProgress() < 0.5
    }
    
    /// Get hydration logs for a specific date
    /// - Parameter date: The date to query
    /// - Returns: Array of hydration logs for that date
    func getHydrationLogs(for date: Date) -> [HydrationLog] {
        let calendar = Calendar.current
        return hydrationLogs.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }
    
    /// Schedule hydration reminders for the day
    /// OPTIMIZED: Includes smart skipping, goal-based scheduling, context awareness, and memory/CPU efficiency
    func scheduleHydrationReminders() {
        guard let notificationManager = notificationManager else {
            AppLogger.warning("NotificationManager not set, cannot schedule hydration reminders", category: .health)
            return
        }

        // Check if hydration reminders are enabled
        guard userPreferencesManager.hydrationRemindersEnabled else {
            AppLogger.debug("Hydration reminders disabled by user", category: .health)
            return
        }

        // OPTIMIZATION #2: Goal-based scheduling - stop if goal is met (early exit)
        let progress = getHydrationProgress()
        if progress >= 1.0 {
            AppLogger.debug("✅ [HYDRATION] Goal met (\(Int(progress * 100))%), skipping reminders", category: .health)
            cancelHydrationReminders() // Cancel any remaining reminders
            return
        }

        // Prevent redundant scheduling during startup/app lifecycle events
        let now = Date()
        let nowTimeInterval = now.timeIntervalSinceReferenceDate // Cache for efficient comparisons
        if let lastTime = lastSchedulingTime, now.timeIntervalSince(lastTime) < minimumSchedulingInterval {
            AppLogger.debug("🚫 [HYDRATION] Skipping hydration reminder scheduling - last scheduled \(Int(now.timeIntervalSince(lastTime)))s ago (minimum: \(Int(minimumSchedulingInterval))s)", category: .health)
            return
        }
        lastSchedulingTime = now

        // Cancel existing hydration reminders
        cancelHydrationReminders()

        // Cache calendar instance (avoid repeated Calendar.current calls)
        let calendar = Calendar.current

        // Get wake and sleep times (cache once)
        let wakeTime = userPreferencesManager.wakeTime
        let sleepTime = userPreferencesManager.sleepTime

        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let sleepMinute = calendar.component(.minute, from: sleepTime)

        let baseReminderInterval = HydrationConstants.reminderInterval
        var totalScheduled = 0

        // OPTIMIZATION: Pre-compute recent hydration logs once (avoid filtering multiple times)
        // Store as array of TimeIntervals for efficient range checking
        let recentThresholdTime = now.addingTimeInterval(-recentIntakeThreshold)
        let recentLogTimestamps = hydrationLogs
            .filter { $0.timestamp >= recentThresholdTime }
            .map { $0.timestamp.timeIntervalSinceReferenceDate }

        // OPTIMIZATION: Pre-compute focus block time ranges once (avoid repeated filtering)
        var focusBlockRanges: [(start: TimeInterval, end: TimeInterval)] = []
        if let focusBlockManager = focusBlockManager {
            // Only compute ranges for blocks that could conflict (future or active blocks)
            focusBlockRanges = focusBlockManager.focusBlocks.compactMap { block in
                let blockStart = block.startTime.timeIntervalSinceReferenceDate
                let blockEnd = block.actualEndTime.timeIntervalSinceReferenceDate
                // Only include blocks that could overlap with reminder times (within next 24 hours)
                if blockEnd >= nowTimeInterval && blockStart <= nowTimeInterval + 86400 {
                    return (start: blockStart, end: blockEnd)
                }
                return nil
            }
        }

        // OPTIMIZATION: Pre-compute upcoming focus blocks for pre-block reminders (only if needed)
        var upcomingBlocksForReminders: [(startTime: Date, type: FocusBlockType)] = []
        if let focusBlockManager = focusBlockManager, progress < 0.7 {
            upcomingBlocksForReminders = focusBlockManager.focusBlocks.compactMap { block in
                guard block.status == .scheduled,
                      block.startTime > now,
                      block.duration >= minimumFocusBlockDurationForReminder else {
                    return nil
                }
                return (startTime: block.startTime, type: block.type)
            }
        }

        // Schedule for today only to reduce startup load
        for dayOffset in 0..<1 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }

            // Create wake time for this day
            guard let dayWakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: day) else { continue }

            // Create sleep time for this day (handling cases where sleep time is past midnight)
            var daySleepTime: Date
            if sleepHour < wakeHour {
                // Sleep time is past midnight (e.g., wake at 7 AM, sleep at 2 AM next day)
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day),
                      let sleepTimeNextDay = calendar.date(bySettingHour: sleepHour, minute: sleepMinute, second: 0, of: nextDay) else { continue }
                daySleepTime = sleepTimeNextDay
            } else {
                // Sleep time is same day (e.g., wake at 7 AM, sleep at 11 PM)
                guard let sleepTimeSameDay = calendar.date(bySettingHour: sleepHour, minute: sleepMinute, second: 0, of: day) else { continue }
                daySleepTime = sleepTimeSameDay
            }

            // OPTIMIZATION: Use Set<TimeInterval> for O(1) lookup instead of array contains
            var scheduledTimeIntervals = Set<TimeInterval>()

            // Schedule reminders every 90 minutes during wake hours for this day
            var reminderTime = dayWakeTime
            var dayReminderCount = 0

            while reminderTime < daySleepTime && dayReminderCount < 6 { // Max 6 reminders per day
                // Only schedule if reminder time is in the future
                guard reminderTime > now else {
                    reminderTime = reminderTime.addingTimeInterval(baseReminderInterval)
                    dayReminderCount += 1
                    continue
                }

                let reminderTimeInterval = reminderTime.timeIntervalSinceReferenceDate

                // OPTIMIZATION #1: Smart reminder skipping - check if user drank within threshold
                // Check if reminder time is within threshold of any recent log (typically very few logs)
                let hasRecentIntake = recentLogTimestamps.contains { logTime in
                    abs(logTime - reminderTimeInterval) < recentIntakeThreshold
                }
                if hasRecentIntake {
                    AppLogger.debug("⏭️ [HYDRATION] Skipping reminder at \(reminderTime) - user drank recently", category: .health)
                    reminderTime = reminderTime.addingTimeInterval(baseReminderInterval)
                    dayReminderCount += 1
                    continue
                }

                // OPTIMIZATION #3: Context-aware reminders - efficient range check
                let hasConflict = focusBlockRanges.contains { range in
                    reminderTimeInterval >= range.start && reminderTimeInterval <= range.end
                }
                if hasConflict {
                    AppLogger.debug("⏭️ [HYDRATION] Skipping reminder at \(reminderTime) - conflicts with focus block", category: .health)
                    reminderTime = reminderTime.addingTimeInterval(baseReminderInterval)
                    dayReminderCount += 1
                    continue
                }

                // Schedule the reminder
                notificationManager.scheduleHydrationReminder(at: reminderTime)
                scheduledTimeIntervals.insert(reminderTimeInterval)
                AppLogger.debug("✅ Scheduled hydration reminder at \(reminderTime)", category: .health)
                totalScheduled += 1

                reminderTime = reminderTime.addingTimeInterval(baseReminderInterval)
                dayReminderCount += 1
            }

            // OPTIMIZATION #4: Pre-focus-block hydration reminders (only if hydration is low)
            if progress < 0.7 {
                for blockInfo in upcomingBlocksForReminders {
                    // Only process blocks within this day's sleep time
                    guard blockInfo.startTime <= daySleepTime else { continue }
                    
                    let preBlockReminderTime = blockInfo.startTime.addingTimeInterval(-preFocusBlockReminderOffset)
                    
                    // Only schedule if reminder is in the future
                    guard preBlockReminderTime > now else { continue }
                    
                    let preBlockReminderInterval = preBlockReminderTime.timeIntervalSinceReferenceDate
                    
                    // Skip if already scheduled (within 5 minutes)
                    let isNearScheduled = scheduledTimeIntervals.contains { abs($0 - preBlockReminderInterval) < 5 * 60 }
                    guard !isNearScheduled else { continue }
                    
                    // Skip if user just drank (check if reminder is within threshold of any recent log)
                    let hasRecentIntake = recentLogTimestamps.contains { logTime in
                        abs(logTime - preBlockReminderInterval) < recentIntakeThreshold
                    }
                    if hasRecentIntake {
                        continue
                    }
                    
                    // Schedule pre-focus-block reminder
                    notificationManager.scheduleHydrationReminder(
                        at: preBlockReminderTime,
                        customBody: "Hydrate before your \(blockInfo.type.rawValue) session for better focus!"
                    )
                    scheduledTimeIntervals.insert(preBlockReminderInterval)
                    AppLogger.debug("✅ Scheduled pre-focus-block hydration reminder at \(preBlockReminderTime) for block starting at \(blockInfo.startTime)", category: .health)
                    totalScheduled += 1
                }
            }

            AppLogger.debug("Scheduled \(dayReminderCount) hydration reminders for day +\(dayOffset)", category: .health)
        }

        AppLogger.success("✅ Scheduled \(totalScheduled) hydration reminders (wake: \(wakeHour):\(String(format: "%02d", wakeMinute)) → sleep: \(sleepHour):\(String(format: "%02d", sleepMinute)))", category: .health)
    }

    /// Force rescheduling of hydration reminders (bypasses throttling)
    /// Use this when user changes settings or when rescheduling is explicitly required
    func forceScheduleHydrationReminders() {
        AppLogger.debug("🔄 [HYDRATION] Forcing hydration reminder rescheduling (bypassing throttle)", category: .health)
        lastSchedulingTime = nil // Reset throttle
        scheduleHydrationReminders()
    }
    
    /// Cancel all hydration reminders
    func cancelHydrationReminders() {
        guard let notificationManager = notificationManager else { return }
        
        // Get all pending notifications and cancel hydration reminders
        notificationManager.cancelNotifications(withPrefix: reminderIdentifierPrefix)
        AppLogger.debug("Cancelled all hydration reminders", category: .health)
    }
}



