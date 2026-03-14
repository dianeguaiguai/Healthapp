import Foundation
import SwiftUI
import EventKit
import Combine

// MARK: - Focus Block Manager
// Handles focus block management and CRUD operations

class FocusBlockManager: ObservableObject {
    @Published var focusBlocks: [FocusBlock] = []
    private let saveKey = "focusBlocks.v1"
    private var saveTimer: Timer?
    var calendarManager: CalendarManager?
    var healthKitManager: HealthKitManager? // For sleep-adjusted energy predictions
    var feedbackManager: FeedbackManager? // For triggering feedback checks
    var notificationManager: NotificationManager? // For progress nudges and reminders

    // Feedback trigger - increments when a block is stopped to trigger feedback check
    @Published var feedbackTrigger: Int = 0

    // MARK: - Dependencies
    private weak var energyProfileManager: EnergyDataManager?
    private weak var energyScoringEngine: EnergyScoringEngine?
    private weak var energyAnalyticsManager: EnergyAnalyticsManager?

    // Enhanced Energy Component Managers
    private var attentionFatigueManager: AttentionFatigueManager?
    private var dopamineManager: DopamineManager?
    private var recoveryManager: RecoveryManager?

    // Widget Integration
    private var lastActiveBlockId: UUID?
    private var lastWidgetHash: Int = 0
    private var cancellables = Set<AnyCancellable>()

    func setEnergyDataManager(_ manager: EnergyDataManager) {
        self.energyProfileManager = manager
    }

    func setEnergyScoringEngine(_ engine: EnergyScoringEngine) {
        self.energyScoringEngine = engine
    }

    func setEnergyAnalyticsManager(_ manager: EnergyAnalyticsManager) {
        self.energyAnalyticsManager = manager
    }

    // Enhanced Energy Component Manager Setters
    func setAttentionFatigueManager(_ manager: AttentionFatigueManager) {
        self.attentionFatigueManager = manager
    }

    func setDopamineManager(_ manager: DopamineManager) {
        self.dopamineManager = manager
    }

    func setRecoveryManager(_ manager: RecoveryManager) {
        self.recoveryManager = manager
    }

    init(calendarManager: CalendarManager? = nil, healthKitManager: HealthKitManager? = nil) {
        self.calendarManager = calendarManager
        self.healthKitManager = healthKitManager
        loadFocusBlocks()
        setupWidgetMinuteRefresh()
    }

    private func setupWidgetMinuteRefresh() {
        TimeUpdateService.shared.minutePublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, self.getActiveBlock() != nil else { return }
                self.updateWidgetData()
            }
            .store(in: &cancellables)
    }

    func setCalendarManager(_ calendarManager: CalendarManager) {
        self.calendarManager = calendarManager
    }

    func setHealthKitManager(_ healthKitManager: HealthKitManager) {
        self.healthKitManager = healthKitManager
    }
    
    func setNotificationManager(_ notificationManager: NotificationManager) {
        self.notificationManager = notificationManager
    }

    /// Trigger bidirectional calendar sync to handle external changes
    /// Call this when the app becomes active or periodically
    func syncWithExternalCalendarChanges() {
        guard let calendarManager = calendarManager else {
            #if DEBUG
            AppLogger.debug("[FOCUS_BLOCK_SYNC] No calendar manager available for sync", category: .focusBlock)
            #endif
            return
        }

        AppLogger.info("[FOCUS_BLOCK_SYNC] Triggering bidirectional calendar sync", category: .focusBlock)
        calendarManager.syncExternalCalendarChanges(with: self)

        // Refresh today's events to ensure conflict detection has latest data
        calendarManager.refreshTodayEvents()
    }

    // MARK: - Persistence Methods

    private func loadFocusBlocks() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            #if DEBUG
            AppLogger.debug("No saved focus blocks found", category: .focusBlock)
            #endif
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            focusBlocks = try decoder.decode([FocusBlock].self, from: data)
            AppLogger.info("Loaded \(focusBlocks.count) focus blocks", category: .focusBlock)

            // Clean up old blocks (older than 7 days)
            self.cleanupOldBlocks()
            
            // ✅ FIX: Update CloudKit for blocks that completed naturally (reached end time)
            self.updateCompletedBlocksInCloudKit()
        } catch {
            AppLogger.error("Error loading focus blocks: \(error)", category: .focusBlock)
            focusBlocks = []
        }
    }

    private func saveFocusBlocks() {
        // Debounce saves to avoid excessive writes
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            self.performSave()
        }
    }
    
    // Public method to trigger save from external managers
    func triggerSave() {
        saveFocusBlocks()
    }

    private func performSave() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601

            let data = try encoder.encode(focusBlocks)
            UserDefaults.standard.set(data, forKey: saveKey)
            #if DEBUG
            AppLogger.debug("Saved \(focusBlocks.count) focus blocks", category: .focusBlock)
            #endif

            // Post notification once per save operation to prevent duplicates
            NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)
        } catch {
            AppLogger.error("Error saving focus blocks: \(error)", category: .focusBlock)
        }
    }

    private func cleanupOldBlocks() {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let initialCount = focusBlocks.count
        focusBlocks.removeAll { block in
            block.endTime < sevenDaysAgo
        }

        if focusBlocks.count != initialCount {
            AppLogger.info("Cleaned up \(initialCount - focusBlocks.count) old focus blocks", category: .focusBlock)
            saveFocusBlocks()
        }
    }
    
    /// Update CloudKit for blocks that completed naturally (reached their end time without being manually stopped)
    /// This ensures CloudKit has the actual duration instead of just the planned duration
    private func updateCompletedBlocksInCloudKit() {
        let now = Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        
        // Check all blocks that have completed but haven't been updated in CloudKit
        for block in focusBlocks {
            // Block is completed (past its end time) but has no actualDuration (completed naturally)
            // Only check blocks from today or recent days (within last 7 days)
            let blockDay = calendar.startOfDay(for: block.startTime)
            let daysSinceBlock = calendar.dateComponents([.day], from: blockDay, to: today).day ?? 0
            
            if daysSinceBlock <= 7 &&
               now > block.endTime && 
               block.actualDuration == nil {
                
                // Calculate actual duration (from start to end time)
                let actualDuration = block.endTime.timeIntervalSince(block.startTime)
                let actualDurationMinutes = Int(actualDuration / 60)
                
                // Update CloudKit with actual duration
                if block.type == .recovery {
                    HistoricalHealthDataManager.shared.storeRecoveryAction(
                        date: block.startTime,
                        duration: actualDurationMinutes
                    )
                    AppLogger.debug("[FocusBlockManager] ✅ Updated naturally completed recovery block in CloudKit: \(actualDurationMinutes)min", category: .focusBlock)
                } else if block.type != .exercise {
                    HistoricalHealthDataManager.shared.storeFocusAction(
                        date: block.startTime,
                        duration: actualDurationMinutes
                    )
                    AppLogger.debug("[FocusBlockManager] ✅ Updated naturally completed focus block in CloudKit: \(actualDurationMinutes)min", category: .focusBlock)
                }
            }
        }
    }

    // MARK: - CRUD Operations

    func addFocusBlock(_ block: FocusBlock) throws {
        // Start loading state
        Task { @MainActor in
            LoadingStateManager.shared.startLoading(operation: .focusBlockCreation)
        }
        
        defer {
            Task { @MainActor in
                LoadingStateManager.shared.completeLoading(operation: .focusBlockCreation)
            }
        }
        
        // Validate the focus block before adding
        let validationResult = FocusBlockValidator.validateFocusBlock(
            block,
            existingBlocks: focusBlocks,
            calendarManager: calendarManager
        )
        
        switch validationResult {
        case .valid:
            break // Continue with adding the block
        case .invalid(let error):
            AppLogger.error("Focus block validation failed: \(error.localizedDescription)", category: .focusBlock)
            throw error
        }
        
        var newBlock = block

        // Add to calendar if calendar manager is available
        if let calendarManager = calendarManager {
            AppLogger.info("[FOCUS_BLOCK_MANAGER] Calendar manager available, starting calendar sync for: \(block.title)", category: .focusBlock)

            Task { @MainActor in
                LoadingStateManager.shared.startLoading(operation: .calendarSync)
            }

            let calendarValidation = FocusBlockValidator.validateCalendarSync(
                block: block,
                calendarManager: calendarManager
            )

            switch calendarValidation {
            case .valid:
                AppLogger.info("[FOCUS_BLOCK_MANAGER] Calendar validation passed, creating event", category: .focusBlock)
                if let eventIdentifier = calendarManager.addFocusBlockToCalendar(block) {
                    AppLogger.success("[FOCUS_BLOCK_MANAGER] Calendar event created with ID: \(eventIdentifier)", category: .focusBlock)
                    // Refresh calendar events to update conflict detection
                    calendarManager.refreshTodayEvents()

                    // Create new block with calendar event identifier (preserve ALL existing data)
                    newBlock = FocusBlock(
                        title: block.title,
                        startTime: block.startTime,
                        duration: block.duration,
                        tcmPhase: block.tcmPhase,
                        type: block.type,
                        eventIdentifier: eventIdentifier,
                        reminderOffsetMinutes: block.reminderOffsetMinutes,
                        taskName: block.taskName,
                        projectName: block.projectName,
                        userNoveltyRating: block.userNoveltyRating
                    )
                } else {
                    AppLogger.error("[FOCUS_BLOCK_MANAGER] Calendar event creation failed - no identifier returned", category: .focusBlock)
                }
            case .invalid(let error):
                // Log calendar sync failure but don't prevent block creation
                AppLogger.warning("[FOCUS_BLOCK_MANAGER] Calendar sync failed: \(error.localizedDescription)", category: .focusBlock)
            }

            Task { @MainActor in
                LoadingStateManager.shared.completeLoading(operation: .calendarSync)
            }
        } else {
            AppLogger.warning("[FOCUS_BLOCK_MANAGER] No calendar manager available for block: \(block.title)", category: .focusBlock)
        }

        // Check for duplicate IDs before adding (safeguard)
        if focusBlocks.contains(where: { $0.id == newBlock.id }) {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] [DUPLICATE_PREVENTION] Block with ID \(newBlock.id) already exists, updating instead of adding", category: .focusBlock)
            updateFocusBlock(newBlock)
            return
        }
        
        // ✅ DEBUG: Check for duplicate recovery blocks by title and time
        if newBlock.type == .recovery {
            let duplicateByTitle = focusBlocks.first { block in
                block.type == .recovery &&
                block.title == newBlock.title &&
                abs(block.startTime.timeIntervalSince(newBlock.startTime)) < 5.0
            }
            if let duplicate = duplicateByTitle {
                AppLogger.warning("🔍 [RECOVERY_DEBUG] [DUPLICATE_PREVENTION] Duplicate recovery block detected by title/time!", category: .focusBlock)
                AppLogger.warning("🔍 [RECOVERY_DEBUG] - New block: ID=\(newBlock.id), Title=\(newBlock.title), Start=\(newBlock.startTime)", category: .focusBlock)
                AppLogger.warning("🔍 [RECOVERY_DEBUG] - Existing: ID=\(duplicate.id), Title=\(duplicate.title), Start=\(duplicate.startTime)", category: .focusBlock)
                AppLogger.warning("🔍 [RECOVERY_DEBUG] - Time diff: \(abs(duplicate.startTime.timeIntervalSince(newBlock.startTime)))s", category: .focusBlock)
                // Don't add the duplicate
                return
            }
        }

        AppLogger.info("🔍 [RECOVERY_DEBUG] [FOCUS_BLOCK_MANAGER] Adding focus block: \(newBlock.title) (ID: \(newBlock.id), Type: \(newBlock.type))", category: .focusBlock)
        focusBlocks.append(newBlock)
        focusBlocks.sort { $0.startTime < $1.startTime }

        saveFocusBlocks()

        // ✅ FIX: Don't store recovery/focus actions when block is created (only store when completed)
        // This prevents duplicate records (planned duration vs actual duration)
        // Recovery blocks will be stored when completed with actual duration
        // Focus blocks will be stored when stopped/completed/extended with actual duration
        // Exercise blocks are stored by ExerciseTrackingManager as .exercise actions

        // Record activity for streak tracking
        StreakManager.shared.recordActivity()
        
        // Schedule progress nudges and session notifications
        if let notificationManager = notificationManager {
            notificationManager.scheduleProgressNudges(for: newBlock)
            notificationManager.scheduleFocusBlockStartNotification(for: newBlock)
            notificationManager.scheduleFocusBlockCompletionNotification(for: newBlock)
        }

        AppLogger.info("Added focus block: \(newBlock.title) at \(newBlock.startTime)", category: .focusBlock)

        // Update shared focus block status for Shortcuts Extension
        self.updateSharedFocusBlockStatus()

        // Update widget to reflect new focus block (especially if it's active)
        self.updateWidgetData()
    }

    func updateFocusBlock(_ block: FocusBlock) {
        if let index = focusBlocks.firstIndex(where: { $0.id == block.id }) {
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(block)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }

            focusBlocks[index] = block
            focusBlocks.sort { $0.startTime < $1.startTime }
            saveFocusBlocks()
            
            // Reschedule progress nudges if notification manager is available
            if let notificationManager = notificationManager {
                notificationManager.scheduleProgressNudges(for: block)
            }

            AppLogger.info("Updated focus block: \(block.title)", category: .focusBlock)

            // Update widget to reflect changes
            self.updateWidgetData()
        }
    }

    func extendFocusBlock(_ blockId: UUID, byMinutes: Int) {
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]
            let extensionTime = TimeInterval(byMinutes * 60) // Convert minutes to seconds
            
            // Create updated block with extended duration
            let updatedBlock = FocusBlock(
                id: block.id,
                title: block.title,
                startTime: block.startTime,
                duration: block.duration + extensionTime,
                tcmPhase: block.tcmPhase,
                type: block.type,
                eventIdentifier: block.eventIdentifier,
                reminderOffsetMinutes: block.reminderOffsetMinutes,
                taskName: block.taskName,
                projectName: block.projectName,
                userNoveltyRating: block.userNoveltyRating,
                createdAt: block.createdAt,
                reportedEnergyLevel: block.reportedEnergyLevel,
                contextTags: block.contextTags,
                feedbackSubmittedAt: block.feedbackSubmittedAt,
                actualDuration: block.actualDuration,
                stoppedAt: block.stoppedAt
            )
            
            // Update the block in the array
            focusBlocks[index] = updatedBlock
            
            // ✅ FIX: Update CloudKit with extended duration
            let extendedDurationMinutes = Int(updatedBlock.duration / 60)
            if updatedBlock.type == .recovery {
                HistoricalHealthDataManager.shared.storeRecoveryAction(
                    date: updatedBlock.startTime,
                    duration: extendedDurationMinutes
                )
                AppLogger.debug("[FocusBlockManager] ✅ Updated extended recovery block in CloudKit: \(extendedDurationMinutes)min", category: .focusBlock)
            } else if updatedBlock.type != .exercise {
                HistoricalHealthDataManager.shared.storeFocusAction(
                    date: updatedBlock.startTime,
                    duration: extendedDurationMinutes
                )
                AppLogger.debug("[FocusBlockManager] ✅ Updated extended focus block in CloudKit: \(extendedDurationMinutes)min", category: .focusBlock)
            }
            
            // Update calendar event if calendar manager is available
            if let calendarManager = calendarManager {
                _ = calendarManager.updateFocusBlockInCalendar(updatedBlock)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }

            // Save the changes
            saveFocusBlocks()

            // Force UI update
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }

            AppLogger.info("Extended focus block '\(updatedBlock.title)' by \(byMinutes) minutes", category: .focusBlock)
            #if DEBUG
            AppLogger.debug("New duration: \(Int(updatedBlock.duration/60)) minutes", category: .focusBlock)
            #endif

            // Update widget to reflect extension
            self.updateWidgetData()
        } else {
            AppLogger.warning("Focus block with ID \(blockId) not found for extension", category: .focusBlock)
        }
    }

    func deleteFocusBlock(_ block: FocusBlock) {
        // Remove from calendar if calendar manager is available
        if let calendarManager = calendarManager {
            _ = calendarManager.removeFocusBlockFromCalendar(block)
            // Refresh calendar events to update conflict detection
            calendarManager.refreshTodayEvents()
        }
        
        // Cancel progress nudges if notification manager is available
        if let notificationManager = notificationManager {
            notificationManager.cancelProgressNudges(for: block.id)
        }

        focusBlocks.removeAll { $0.id == block.id }
        saveFocusBlocks()

        AppLogger.info("Deleted focus block: \(block.title)", category: .focusBlock)

        // Update widget to reflect deletion
        self.updateWidgetData()
    }

    func deleteFocusBlock(withId id: UUID) {
        // Find the block first to remove from calendar
        if let block = focusBlocks.first(where: { $0.id == id }) {
            if let calendarManager = calendarManager {
                _ = calendarManager.removeFocusBlockFromCalendar(block)
                // Refresh calendar events to update conflict detection
                calendarManager.refreshTodayEvents()
            }
        }
        
        // Cancel progress nudges if notification manager is available
        if let notificationManager = notificationManager {
            notificationManager.cancelProgressNudges(for: id)
        }

        focusBlocks.removeAll { $0.id == id }
        saveFocusBlocks()

        AppLogger.info("Deleted focus block with ID: \(id)", category: .focusBlock)

        // Update widget to reflect deletion
        self.updateWidgetData()
    }
    
    func stopFocusBlock(withId id: UUID) {
        guard let index = focusBlocks.firstIndex(where: { $0.id == id }) else {
            AppLogger.warning("Focus block with ID \(id) not found", category: .focusBlock)
            return
        }
        
        let block = focusBlocks[index]
        let now = Date()
        let actualDuration = now.timeIntervalSince(block.startTime)
        
        AppLogger.info("Stopping focus block '\(block.title)' - Duration: \(Int(actualDuration/60)) minutes", category: .focusBlock)
        
        // Create updated block with actual duration
        let updatedBlock = FocusBlock(
            id: block.id,
            title: block.title,
            startTime: block.startTime,
            duration: block.duration,
            tcmPhase: block.tcmPhase,
            type: block.type,
            eventIdentifier: block.eventIdentifier,
            reminderOffsetMinutes: block.reminderOffsetMinutes,
            taskName: block.taskName,
            projectName: block.projectName,
            userNoveltyRating: block.userNoveltyRating,
            createdAt: block.createdAt,
            reportedEnergyLevel: block.reportedEnergyLevel,
            contextTags: block.contextTags,
            feedbackSubmittedAt: block.feedbackSubmittedAt,
            actualDuration: actualDuration,
            stoppedAt: now
        )
        
        // Update the block in the array
        focusBlocks[index] = updatedBlock

        // ✅ FIX: Update CloudKit with actual duration when block is completed
        let actualDurationMinutes = Int(actualDuration / 60)
        if updatedBlock.type == .recovery {
            HistoricalHealthDataManager.shared.storeRecoveryAction(
                date: updatedBlock.startTime,
                duration: actualDurationMinutes
            )
            AppLogger.debug("[FocusBlockManager] ✅ Updated recovery block in CloudKit: \(actualDurationMinutes)min (was: \(Int(updatedBlock.duration/60))min planned)", category: .focusBlock)
        } else if updatedBlock.type != .exercise {
            HistoricalHealthDataManager.shared.storeFocusAction(
                date: updatedBlock.startTime,
                duration: actualDurationMinutes
            )
            AppLogger.debug("[FocusBlockManager] ✅ Updated focus block in CloudKit: \(actualDurationMinutes)min (was: \(Int(updatedBlock.duration/60))min planned)", category: .focusBlock)
        }

        // Record activity completion for dopamine tracking (Phase 2.5)
        if let energyEngine = energyScoringEngine {
            let energyRating: Double? = updatedBlock.reportedEnergyLevel.map { Double($0) }
            energyEngine.recordActivityCompletion(
                activityType: updatedBlock.type,
                taskName: updatedBlock.taskName,
                projectName: updatedBlock.projectName,
                energyRating: energyRating
            )
            #if DEBUG
            AppLogger.debug(
                "🧠 Recorded activity completion for dopamine tracking: \(updatedBlock.type.displayName)",
                category: .energy
            )
            #endif
        }

        // Immediately save the changes (don't use debounced save for stop operations)
        performSave()
        
        // Cancel scheduled completion notification and fire "stopped" notification
        if let notificationManager = notificationManager {
            notificationManager.cancelBlockCompletionNotification(for: id)
            notificationManager.sendFocusBlockStoppedNotification(for: updatedBlock, actualDuration: actualDuration)
        }

        // Update calendar event if needed
        if let calendarManager = calendarManager {
            AppLogger.info("Updating calendar event for stopped focus block '\(updatedBlock.title)'", category: .calendar)
            #if DEBUG
            AppLogger.debug("Focus block actualEndTime: \(updatedBlock.actualEndTime)", category: .calendar)
            AppLogger.debug("Focus block was stopped early: \(updatedBlock.wasStoppedEarly)", category: .calendar)
            #endif

            let success = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            AppLogger.info("Calendar update result for stopped block: \(success)", category: .calendar)

            if !success {
                AppLogger.error("Failed to update calendar event for stopped focus block", category: .calendar)
            }
            // Note: refreshTodayEvents() is now called automatically in updateFocusBlockInCalendar
        }

        // ✅ FIX: Record completed focus block as focus session for neural pillar calculation
        // This ensures focus blocks affect cognitive load, focus capacity, and passive recovery
        Task {
            do {
                // Calculate completion rate (1.0 if completed fully, less if stopped early)
                let completionRate = updatedBlock.wasStoppedEarly ? 
                    min(1.0, actualDuration / updatedBlock.duration) : 1.0
                
                try await FocusSessionService.shared.recordCompletedFocusBlock(
                    updatedBlock,
                    actualDuration: actualDuration,
                    completionRate: completionRate
                )
                
                AppLogger.info("📝 [ENERGY_CACHE] Focus block '\(updatedBlock.title)' recorded as focus session → Will affect neural pillar (cognitive load, focus capacity)", category: .energy)
                
                // ✅ PHASE 3: Invalidate only Scientific energy cache (mitochondrial system no longer used)
                Task { @MainActor in
                    PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
                    AppLogger.debug("🔄 [ENERGY_CACHE] Invalidated Scientific energy cache after focus block completion", category: .energy)
                }
            } catch {
                AppLogger.error("❌ [ENERGY_CACHE] Failed to record focus block as session: \(error.localizedDescription)", category: .energy)
            }
        }
        
        // ✅ FIX: Invalidate energy cache for exercise/recovery blocks when completed
        // Exercise and recovery blocks affect energy immediately when completed (before feedback)
        if updatedBlock.type == .exercise || updatedBlock.type == .recovery {
            let hour = Calendar.current.component(.hour, from: now)
            AppLogger.info("🏃 [ENERGY_CACHE] \(updatedBlock.type.displayName) block completed → Invalidating energy cache for hour \(hour)", category: .energy)
            if let energyEngine = energyScoringEngine {
                energyEngine.invalidateCache(for: hour)
                energyEngine.invalidateActivityCache(for: updatedBlock.type, hour: hour)
            }
            
            // ✅ PHASE 3: Invalidate only Scientific energy cache (mitochondrial system no longer used)
            Task { @MainActor in
                PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
                AppLogger.debug("🔄 [ENERGY_CACHE] Invalidated Scientific energy cache after \(updatedBlock.type.displayName) block completion", category: .energy)
            }
        }

        // Update shared focus block status for Shortcuts Extension
        self.updateSharedFocusBlockStatus()

        // Force UI update by triggering objectWillChange after all updates are complete
        DispatchQueue.main.async {
            self.objectWillChange.send()
            // Trigger feedback check in MainAppView
            #if DEBUG
            AppLogger.debug("🔄 [FEEDBACK] Triggering feedback check for stopped block: '\(updatedBlock.title)'", category: .feedback)
            #endif
            self.feedbackTrigger += 1

            // Also trigger feedback manager if available
            if let feedbackManager = self.feedbackManager {
                feedbackManager.triggerFeedbackCheck()
            }

            // Notification already posted via saveFocusBlocks() to prevent duplicates
        }

        AppLogger.info("Stopped focus block: \(block.title) - Actual duration: \(Int(actualDuration/60)) minutes", category: .focusBlock)
        #if DEBUG
        AppLogger.debug("Original duration: \(Int(block.duration/60)) minutes", category: .focusBlock)
        AppLogger.debug("Actual end time: \(updatedBlock.actualEndTime)", category: .focusBlock)
        AppLogger.debug("Original end time: \(block.endTime)", category: .focusBlock)
        
        // Debug: Check if the updated block is actually in the array
        if let updatedBlockInArray = focusBlocks.first(where: { $0.id == updatedBlock.id }) {
            AppLogger.debug("Updated block in array - Was stopped early: \(updatedBlockInArray.wasStoppedEarly)", category: .focusBlock)
            AppLogger.debug("Updated block in array - Actual duration: \(updatedBlockInArray.actualDuration ?? 0)", category: .focusBlock)
        }
        #endif
        
        // Check if the updated block is actually in the array (error check always runs)
        if focusBlocks.first(where: { $0.id == updatedBlock.id }) == nil {
            AppLogger.error("Updated block not found in array!", category: .focusBlock)
        }

        // Update widget to reflect stopped focus block
        self.updateWidgetData()
    }

    // MARK: - Conflict Detection

    func hasConflict(startTime: Date, duration: TimeInterval, excludingId: UUID? = nil) -> Bool {
        let endTime = startTime.addingTimeInterval(duration)

        // Debug logging
        #if DEBUG
        if let excludingId = excludingId {
            AppLogger.debug("[CONFLICT_CHECK] Checking conflicts for \(startTime) - \(endTime), excluding \(excludingId)", category: .focusBlock)
            AppLogger.debug("[CONFLICT_CHECK] Total blocks in array: \(focusBlocks.count)", category: .focusBlock)
        }
        #endif

        // Check conflicts with existing focus blocks
        let conflictingBlock = focusBlocks.first { block in
            // Skip the block we're editing
            if let excludingId = excludingId, block.id == excludingId {
                #if DEBUG
                AppLogger.debug("[CONFLICT_CHECK] Skipping block with ID \(block.id) (matches excludingId)", category: .focusBlock)
                #endif
                return false
            }

            // Check conflicts on the same day OR if they span across days
            let calendar = Calendar.current
            let isSameDay = calendar.isDate(startTime, inSameDayAs: block.startTime)
            let spansDays = !calendar.isDate(startTime, inSameDayAs: block.actualEndTime) || 
                           !calendar.isDate(block.startTime, inSameDayAs: endTime)
            
            // Only check conflicts if they're on the same day or span across days
            guard isSameDay || spansDays else {
                return false
            }

            // Check for time overlap: two intervals overlap if max(start1, start2) < min(end1, end2)
            let overlapStart = max(startTime, block.startTime)
            let overlapEnd = min(endTime, block.actualEndTime)
            let hasOverlap = overlapStart < overlapEnd

            if hasOverlap {
                let conflictType = spansDays ? "cross-day" : "same-day"
                AppLogger.warning("[CONFLICT_CHECK] Found \(conflictType) conflict with block ID \(block.id): \(block.title) at \(block.startTime) - \(block.actualEndTime)", category: .focusBlock)
            }

            return hasOverlap
        }

        let focusBlockConflict = conflictingBlock != nil

        // Only check calendar conflicts if we have a calendar manager and we're scheduling for today
        // AND we don't already have a focus block conflict (to avoid double-counting)
        let calendarConflict: Bool
        if !focusBlockConflict, // Only check calendar if no focus block conflict
           let calendarManager = calendarManager,
           Calendar.current.isDateInToday(startTime) {

            // Get list of focus block event IDs to exclude (avoid conflicts with our own events)
            let focusBlockEventIds = focusBlocks.compactMap { $0.eventIdentifier }



            // Use improved calendar conflict detection that excludes focus block events
            calendarConflict = calendarManager.hasCalendarConflictExcluding(
                startTime: startTime,
                duration: duration,
                excludingEventIds: Set(focusBlockEventIds)
            )
        } else {
            calendarConflict = false
        }

        let hasConflict = focusBlockConflict || calendarConflict

        // Enhanced debug logging with more detailed information
        if hasConflict {
            let conflictDetails = buildConflictDetails(
                startTime: startTime,
                endTime: endTime,
                focusBlockConflict: focusBlockConflict,
                calendarConflict: calendarConflict,
                conflictingBlock: conflictingBlock
            )
            AppLogger.warning("Conflict detected: \(conflictDetails)", category: .schedule)
            
            // Generate conflict resolution suggestions
            let conflictingEvents = calendarManager?.todayEvents.filter { event in
                guard let eventStart = event.startDate, let eventEnd = event.endDate else { return false }
                return max(startTime, eventStart) < min(endTime, eventEnd)
            } ?? []
            
            let resolution = ConflictResolutionEngine.analyzeConflicts(
                startTime: startTime,
                duration: duration,
                conflictingBlocks: conflictingBlock.map { [$0] } ?? [],
                conflictingEvents: conflictingEvents,
                focusBlockManager: self,
                calendarManager: calendarManager ?? CalendarManager.shared
            )
            
            AppLogger.info("Conflict resolution suggestions: \(resolution.suggestions.count) options available", category: .schedule)
            #if DEBUG
            for (index, suggestion) in resolution.suggestions.prefix(3).enumerated() {
                AppLogger.debug("Suggestion \(index + 1): \(suggestion.title) (Impact: \(suggestion.impact)%)", category: .schedule)
            }
            #endif
        }

        return hasConflict
    }
    
    /// Build detailed conflict information for logging
    private func buildConflictDetails(
        startTime: Date,
        endTime: Date,
        focusBlockConflict: Bool,
        calendarConflict: Bool,
        conflictingBlock: FocusBlock?
    ) -> String {
        let timeRange = "\(DateFormatterCache.shortTime.string(from: startTime))-\(DateFormatterCache.shortTime.string(from: endTime))"
        let conflictTypes = [focusBlockConflict ? "FB" : nil, calendarConflict ? "CAL" : nil].compactMap { $0 }.joined(separator: "+")
        
        var details = "\(timeRange) (\(conflictTypes))"
        
        if let block = conflictingBlock {
            let blockTimeRange = "\(DateFormatterCache.shortTime.string(from: block.startTime))-\(DateFormatterCache.shortTime.string(from: block.actualEndTime))"
            details += " | Conflicting block: '\(block.title)' \(blockTimeRange)"
        }
        
        // Add cross-day detection
        let calendar = Calendar.current
        let isCrossDay = !calendar.isDate(startTime, inSameDayAs: endTime)
        if isCrossDay {
            details += " | Cross-day conflict"
        }
        
        return details
    }

    func getUpcomingBlocks() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { $0.endTime > now }
    }

    func getActiveBlock() -> FocusBlock? {
        let now = Date()
        let activeBlock = focusBlocks.first { block in
            // If block was stopped (has stoppedAt or actualDuration), it's no longer active
            if block.stoppedAt != nil || block.actualDuration != nil {
                #if DEBUG
                AppLogger.debug("Block '\(block.title)' excluded from active: stoppedAt=\(block.stoppedAt != nil), actualDuration=\(block.actualDuration != nil)", category: .focusBlock)
                #endif
                return false
            }
            // Otherwise, check if current time is within the actual duration (handles extensions)
            let isActive = now >= block.startTime && now <= block.actualEndTime
            #if DEBUG
            if isActive {
                AppLogger.debug("Active block found: '\(block.title)' (start: \(block.startTime), end: \(block.actualEndTime))", category: .focusBlock)
            }
            #endif
            return isActive
        }

        return activeBlock
    }

    /// Get the most recently completed focus block before a given time
    /// Used for dopamine winner effect calculation
    func getLastCompletedBlock(before targetTime: Date) -> FocusBlock? {
        let completedBlocks = focusBlocks.filter { block in
            // Block must be completed (ended before target time)
            block.actualEndTime < targetTime
        }

        // Return the most recently completed block
        return completedBlocks.max(by: { $0.actualEndTime < $1.actualEndTime })
    }

    /// Helper method to check if a block is currently active
    private func isBlockCurrentlyActive(_ block: FocusBlock) -> Bool {
        let now = Date()
        return !block.wasStoppedEarly && now >= block.startTime && now <= block.actualEndTime
    }
    
    func markFocusBlockCompleted(_ block: FocusBlock) {
        // Update Enhanced Energy Component Managers
        updateEnergyComponentManagers(for: block)

        // Remove the completed block
        deleteFocusBlock(block)

        // Could add analytics or completion tracking here
        AppLogger.info("Focus block '\(block.title)' marked as completed", category: .focusBlock)

        // Update shared focus block status for Shortcuts Extension
        self.updateSharedFocusBlockStatus()

        // Update widget to reflect completion
        self.updateWidgetData()
    }

    /// Update all enhanced energy component managers after session completion
    private func updateEnergyComponentManagers(for block: FocusBlock) {
        // Update attention fatigue based on session completion
        attentionFatigueManager?.updateFatigueAfterSession(focusBlock: block)

        // Update dopamine state based on session success/novelty
        dopamineManager?.updateAfterSession(focusBlock: block)

        // Note: RecoveryManager automatically tracks via RecoveryTrackingService
        // No explicit update needed here

        #if DEBUG
        AppLogger.debug("📊 Updated enhanced energy components after focus block completion", category: .energy)
        #endif
    }
    
    /// Extends an existing focus block by adding additional time to its duration
    ///
    /// This method allows users to extend their current focus session without losing progress.
    /// The block's duration is increased by the specified number of minutes, and the calendar
    /// event is automatically updated if calendar sync is enabled.
    ///
    /// Use Cases:
    /// - User is in a productive flow state and wants to continue working
    /// - Task is taking longer than initially estimated
    /// - User wants to adjust their schedule in real-time
    ///
    /// - Parameters:
    ///   - id: The unique identifier of the focus block to extend
    ///   - additionalMinutes: Number of minutes to add to the current duration (default: 30)
    ///
    /// - Note: The extension preserves all existing block data including energy feedback,
    ///         context tags, and actual duration tracking.
    ///
    /// - Warning: This does not check for conflicts with subsequent blocks or calendar events.
    ///            Consider implementing conflict detection in future versions.
    func extendFocusBlock(withId id: UUID, additionalMinutes: Int = 30) {
        guard let index = focusBlocks.firstIndex(where: { $0.id == id }) else {
            AppLogger.warning("Focus block with ID \(id) not found", category: .focusBlock)
            return
        }
        
        let block = focusBlocks[index]
        let newDuration = block.duration + TimeInterval(additionalMinutes * 60)
        
        AppLogger.info("Extending focus block '\(block.title)' by \(additionalMinutes) minutes", category: .focusBlock)
        
        // Create updated block with extended duration
        let updatedBlock = FocusBlock(
            id: block.id,
            title: block.title,
            startTime: block.startTime,
            duration: newDuration,
            tcmPhase: block.tcmPhase,
            type: block.type,
            eventIdentifier: block.eventIdentifier,
            reminderOffsetMinutes: block.reminderOffsetMinutes,
            taskName: block.taskName,
            projectName: block.projectName,
            userNoveltyRating: block.userNoveltyRating,
            createdAt: block.createdAt,
            reportedEnergyLevel: block.reportedEnergyLevel,
            contextTags: block.contextTags,
            feedbackSubmittedAt: block.feedbackSubmittedAt,
            actualDuration: block.actualDuration,
            stoppedAt: block.stoppedAt
        )
        
        // Update the block in the array
        focusBlocks[index] = updatedBlock
        
        // ✅ FIX: Update CloudKit with extended duration
        let extendedDurationMinutes = Int(newDuration / 60)
        if updatedBlock.type == .recovery {
            HistoricalHealthDataManager.shared.storeRecoveryAction(
                date: updatedBlock.startTime,
                duration: extendedDurationMinutes
            )
            AppLogger.debug("[FocusBlockManager] ✅ Updated extended recovery block in CloudKit: \(extendedDurationMinutes)min", category: .focusBlock)
        } else if updatedBlock.type != .exercise {
            HistoricalHealthDataManager.shared.storeFocusAction(
                date: updatedBlock.startTime,
                duration: extendedDurationMinutes
            )
            AppLogger.debug("[FocusBlockManager] ✅ Updated extended focus block in CloudKit: \(extendedDurationMinutes)min", category: .focusBlock)
        }
        
        // Immediately save the changes
        performSave()
        
        // Update calendar event if needed
        if let calendarManager = calendarManager {
            let success = calendarManager.updateFocusBlockInCalendar(updatedBlock)
            #if DEBUG
            AppLogger.debug("Calendar update result: \(success)", category: .calendar)
            #endif
            // Note: refreshTodayEvents() is now called automatically in updateFocusBlockInCalendar
        }
        
        // Force UI update
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }

        AppLogger.success("Extended focus block: \(block.title) - New duration: \(Int(newDuration/60)) minutes", category: .focusBlock)

        // Update widget to reflect extension
        self.updateWidgetData()
    }

    // MARK: - Smart Suggestions

    func getNextAvailableSlot(duration: TimeInterval = 90 * 60, preferredTimes: [Int] = [9, 15, 19]) -> Date {
        let now = Date()
        let calendar = Calendar.current

        // Try today first
        for hour in preferredTimes {
            if let slot = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) {
                if slot > now && !hasConflict(startTime: slot, duration: duration) {
                    return slot
                }
            }
        }

        // Try tomorrow at 9 AM
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           let slot = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) {
            return slot
        }

        // Fallback to now + 1 hour
        return now.addingTimeInterval(AppConstants.Duration.oneHour)
    }

    func getTCMRecommendation(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)
        switch hour {
        case 9..<11: return "Spleen Time - Peak mental clarity"
        case 11..<13: return "Heart Time - Social interactions"
        case 13..<15: return "Small Intestine Time - Processing work"
        case 15..<17: return "Bladder Time - Deep focus"
        case 17..<19: return "Kidney Time - Creative work"
        case 19..<21: return "Pericardium Time - Reflection"
        default: return "Energy transition period"
        }
    }

    func getCompletedBlocksAwaitingFeedback() -> [FocusBlock] {
        let now = Date()
        return focusBlocks.filter { block in
            let blockEndTime = block.actualEndTime
            return blockEndTime <= now && // Block has ended (includes blocks stopped at current second)
                   now.timeIntervalSince(blockEndTime) < AppConstants.Duration.oneHour && // Within 1 hour of completion
                   block.reportedEnergyLevel == nil // No feedback yet
        }
    }

    func submitEnergyFeedback(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag]) {
        // Find and update the focus block
        if let index = focusBlocks.firstIndex(where: { $0.id == blockId }) {
            let block = focusBlocks[index]

            // Update focus block
            focusBlocks[index].reportedEnergyLevel = energyLevel
            focusBlocks[index].contextTags = contextTags
            focusBlocks[index].feedbackSubmittedAt = Date()
            saveFocusBlocks()

            // Notification already posted via saveFocusBlocks() to prevent duplicates

            // Delegate to EnergyDataManager and EnergyAnalyticsManager
            if let energyProfileManager = energyProfileManager {
                energyProfileManager.submitEnergyFeedback(
                    for: blockId,
                    energyLevel: energyLevel,
                    contextTags: contextTags,
                    focusBlock: block
                )
            }

            // Trigger analytics regeneration
            if let energyAnalyticsManager = energyAnalyticsManager {
                energyAnalyticsManager.regenerateInsights()
            }
        }
    }

    /// Submit quick energy check-in (from QuickEnergyCheckSection)
    ///
    /// This method allows users to log their current energy without a focus block.
    /// Check-ins feed into the adaptive learning system with lower confidence weight.
    func submitQuickCheckIn(energyLevel: Int) {
        // Delegate to EnergyDataManager
        if let energyProfileManager = energyProfileManager {
            energyProfileManager.submitQuickCheckIn(energyLevel: energyLevel)
        }
    }

    // MARK: - Recovery Intelligence Helper Methods

    /// Get focus blocks that occurred since a specific date
    func getRecentFocusBlocks(since: Date) -> [FocusBlock] {
        return focusBlocks.filter { block in
            // Include blocks that ended after the 'since' date
            block.actualEndTime >= since
        }
    }

    /// Get focus blocks that will occur in the future within a time window
    func getUpcomingFocusBlocks(from startTime: Date, duration: TimeInterval) -> [FocusBlock] {
        let endTime = startTime.addingTimeInterval(duration)
        return focusBlocks.filter { block in
            // Include blocks that start within the time window
            block.startTime >= startTime && block.startTime <= endTime
        }
    }

    /// Updates the shared focus block status
    /// Note: Previously used for communication with Shortcuts Extension (now archived)
    /// Call this method whenever focus block status changes
    func updateSharedFocusBlockStatus() {
        let isActive = !focusBlocks.filter { $0.status == .active }.isEmpty
        AppLogger.info("🔧 [FOCUS_MANAGER] updateSharedFocusBlockStatus called. Active blocks: \(focusBlocks.filter { $0.status == .active }.count), isActive: \(isActive)", category: .general)

        // Update additional info if there's an active block (kept for potential future use)
        if let activeBlock = focusBlocks.first(where: { $0.status == .active }) {
            let userDefaults = UserDefaults(suiteName: "group.com.CircadianOptimizerApp.shared") ?? UserDefaults.standard
            userDefaults.set(activeBlock.title, forKey: "com.circadianoptimizer.focusblock.type")
            userDefaults.set(activeBlock.endTime, forKey: "com.circadianoptimizer.focusblock.endtime")
        }

        AppLogger.info("📡 Updated shared focus block status: \(isActive ? "ACTIVE" : "INACTIVE")", category: .general)
    }

    // MARK: - Widget Integration

    /// Update widget with current focus block status and energy data
    private func updateWidgetData() {
        let activeBlock = getActiveBlock()
        let currentHour = Calendar.current.component(.hour, from: Date())
        let fallbackTimingScore = SharedWidgetDataManager.shared.calculateTimingScore(for: currentHour)

        // Get current energy score (fallback to default if services unavailable)
        let energyScore = getCurrentEnergyScore()

        // Calculate energy trend (simplified)
        let sparkTrend = calculateEnergyTrend()

        // Get real pillar percentages from AppStateStore scientific breakdown
        let timingScore: Double
        let batteryDepletion: Double
        let sparkPercentage: Double
        if let breakdown = MainActor.assumeIsolated({ AppStateStore.shared.energyState.cachedScientificBreakdown }) {
            let pillars = EnergyScientificLogic.calculatePillarPercentages(breakdown: breakdown)
            timingScore = pillars.timingPercentage / 100.0  // Convert 0-100 to 0-1
            batteryDepletion = pillars.batteryDepletion
            sparkPercentage = pillars.sparkPercentage
        } else {
            timingScore = fallbackTimingScore
            batteryDepletion = 50.0
            sparkPercentage = max(0, min(100, (sparkTrend + 1.0) / 2.0 * 100.0))
        }

        // Skip write if widget data is identical to last write
        let newHash = energyScore.hashValue ^ currentHour.hashValue ^ (activeBlock?.id.hashValue ?? 0) ^ Int(timingScore * 100) ^ Int(batteryDepletion) ^ Int(sparkPercentage)
        guard newHash != lastWidgetHash else { return }
        lastWidgetHash = newHash

        AppLogger.info("📡 [WIDGET_DATA] FocusBlockManager.updateWidgetData() — energyScore: \(String(format: "%.2f", energyScore)), timing: \(String(format: "%.2f", timingScore)), batteryDep: \(String(format: "%.0f", batteryDepletion))%, sparkPct: \(String(format: "%.0f", sparkPercentage))%, activeBlock: \(activeBlock?.title ?? "none"), hour: \(currentHour)", category: .energy)

        SharedWidgetDataManager.shared.updateWidgetWithFocusBlock(
            activeBlock,
            energyScore: energyScore,
            timingScore: timingScore,
            batteryDepletion: batteryDepletion,
            sparkTrend: sparkTrend,
            sparkPercentage: sparkPercentage
        )

        // Manage periodic updates for active blocks
        if activeBlock != nil {
            startWidgetUpdateTimer()
        } else {
            stopWidgetUpdateTimer()
        }

        lastActiveBlockId = activeBlock?.id
    }

    /// Get current energy score from available services
    private func getCurrentEnergyScore() -> Double {
        let currentHour = Calendar.current.component(.hour, from: Date())

        // Try to get from energy scoring engine
        if let energyEngine = energyScoringEngine {
            let score = energyEngine.getUserEnergyScore(for: currentHour)
            AppLogger.info("📡 [WIDGET_DATA] getCurrentEnergyScore() — from EnergyScoringEngine: \(String(format: "%.2f", score)) (hour: \(currentHour))", category: .energy)
            return score
        }

        // Fallback to data manager if available
        if let energyManager = energyProfileManager {
            let score = energyManager.getTCMEnergyScore(for: currentHour)
            AppLogger.info("📡 [WIDGET_DATA] getCurrentEnergyScore() — from EnergyDataManager (TCM fallback): \(String(format: "%.2f", score)) (hour: \(currentHour))", category: .energy)
            return score
        }

        // Default fallback
        AppLogger.warning("📡 [WIDGET_DATA] getCurrentEnergyScore() — ⚠️ Both energyScoringEngine and energyProfileManager are nil! Using default 3.0", category: .energy)
        return 3.0
    }

    /// Calculate energy trend (simplified version)
    private func calculateEnergyTrend() -> Double {
        // This is a simplified implementation
        // In a full implementation, you'd analyze recent energy history
        let currentHour = Calendar.current.component(.hour, from: Date())

        // Simple trend based on time of day patterns
        switch currentHour {
        case 6...9: return 0.3      // Morning energy rising
        case 10...12: return 0.1    // Morning plateau
        case 13...15: return -0.4   // Post-lunch dip
        case 16...18: return 0.2    // Afternoon recovery
        case 19...21: return -0.2   // Evening decline
        default: return -0.1        // Night/early morning
        }
    }

    // Widget updates are now driven by TimeUpdateService.minutePublisher (setupWidgetMinuteRefresh).
    // These stubs retain call-site compatibility.
    private func startWidgetUpdateTimer() {}
    private func stopWidgetUpdateTimer() {}

    /// Public method to manually refresh widget data
    func refreshWidgetData() {
        updateWidgetData()
    }
}

// MARK: - ActivityTypeButton (moved from ContentView.swift)
struct ActivityTypeButton: View {
    let activityType: ActivityType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: activityType.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : .primaryRed)

                Text(activityType.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.primaryRed : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.primaryRed, lineWidth: 1)
            )
            .cornerRadius(8)
        }
    }
}

// MARK: - ActivityType Extension (moved from ContentView.swift)
extension ActivityType {
    var displayName: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .administrative: return "Admin Tasks"
        case .physical: return "Exercise"
        case .social: return "Social"
        case .learning: return "Learning"
        case .recovery: return "Recovery"
        case .creative: return "Creative"
        }
    }
}

// MARK: - Location and Sun Information Section (moved from ContentView.swift)
struct LocationSunInfoSection: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Location
                HStack {
                    Image(systemName: "location.fill")
                        .foregroundColor(.secondary)
                    Text(locationManager.locationString)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                
                // Sunrise and Sunset
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Sunrise", systemImage: "sunrise.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                            Text(sunrise, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                        
                        Spacer()
                        
                        VStack(alignment: .trailing, spacing: 4) {
                            Label("Sunset", systemImage: "sunset.fill")
                                .font(.caption)
                                .foregroundColor(.purple)
                            Text(sunset, style: .time)
                                .font(.title3)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Energy Debug View (moved from ContentView.swift)
struct EnergyDebugView: View {
    let focusBlockManager: FocusBlockManager
    let energyScoringEngine: EnergyScoringEngine
    let energyProfileManager: EnergyDataManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // User's Energy Preferences
                VStack(alignment: .leading, spacing: 12) {
                    Text("Your Energy Preferences")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    CardView {
                        VStack(alignment: .leading, spacing: 12) {
                            let prefs = UserPreferencesManager.shared

                            Text("Peak Energy Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergyPeaks.isEmpty ? "Not set" : prefs.personalEnergyPeaks.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.emeraldGreen)

                            Divider()

                            Text("Sluggish Hours:")
                                .font(.headline)
                            Text(prefs.personalEnergySlugs.isEmpty ? "Not set" : prefs.personalEnergySlugs.map { "\($0):00" }.joined(separator: ", "))
                                .foregroundColor(.orange)

                            Divider()

                            Text("High Energy Activities:")
                                .font(.headline)
                            Text(prefs.highEnergyActivities.isEmpty ? "Not set" : prefs.highEnergyActivities.joined(separator: ", "))
                                .foregroundColor(.primaryRed)
                        }
                    }
                    .padding(.horizontal)
                }

                // Energy Scores by Hour
                VStack(alignment: .leading, spacing: 12) {
                    Text("Energy Scores (24 Hours)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    ForEach(0..<24, id: \.self) { hour in
                        HourEnergyDebugCard(
                            hour: hour,
                            energyScoringEngine: energyScoringEngine,
                            energyProfileManager: energyProfileManager,
                            showSmartMode: true
                        )
                    }
                }

                // Activity Match Scores
                VStack(alignment: .leading, spacing: 12) {
                    Text("Activity Match Scores")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    let activityTypes: [FocusBlockType] = [.deepWork, .creative, .learning, .meeting, .admin, .exercise]

                    ForEach(activityTypes, id: \.self) { activityType in
                        ActivityEnergyDebugCard(
                            activityType: activityType,
                            energyScoringEngine: energyScoringEngine
                        )
                    }
                }
            }
            .padding(.vertical)
        }
        .navigationTitle("Energy Profile")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Hour Energy Debug Card (moved from ContentView.swift)
struct HourEnergyDebugCard: View {
    let hour: Int
    let energyScoringEngine: EnergyScoringEngine
    let energyProfileManager: EnergyDataManager
    let showSmartMode: Bool

    var body: some View {
        CardView {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(hour):00")
                        .font(.headline)
                        .fontWeight(.bold)

                    if showSmartMode {
                        let smartScore = energyScoringEngine.getUserEnergyScore(for: hour)
                        Text("Smart: \(String(format: "%.1f", smartScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(smartScore))
                    } else {
                        let tcmScore = energyProfileManager.getTCMEnergyScore(for: hour)
                        Text("TCM: \(String(format: "%.1f", tcmScore))/6")
                            .font(.subheadline)
                            .foregroundColor(energyColor(tcmScore))
                    }
                }

                Spacer()

                // Energy bar
                let score = showSmartMode ?
                    energyScoringEngine.getUserEnergyScore(for: hour) :
                    energyProfileManager.getTCMEnergyScore(for: hour)

                GeometryReader { geometry in
                    RoundedRectangle(cornerRadius: 4)
                        .fill(energyColor(score))
                        .frame(width: geometry.size.width * CGFloat(score / 6.0))
                }
                .frame(height: 20)
            }
        }
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
    }
}

// MARK: - Activity Energy Debug Card (moved from ContentView.swift)
struct ActivityEnergyDebugCard: View {
    let activityType: FocusBlockType
    let energyScoringEngine: EnergyScoringEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: activityType.icon)
                    .foregroundColor(.primaryRed)
                Text(activityType.rawValue)
                    .font(.headline)
                    .fontWeight(.bold)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(0..<24, id: \.self) { hour in
                        let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: activityType, hour: hour)
                        let activityDemand = SmartRecommendationEngine.getBaseActivityDemand(for: ActivityTypeMapper.activityType(for: activityType))
                        let matchScore = activityDemand > 0 ? (energyScore / activityDemand) * 100 : 0
                        
                        // Ensure matchScore is valid (finite, non-negative)
                        let validMatchScore = matchScore.isFinite && matchScore >= 0 ? matchScore : 0
                        let barHeight = max(2.0, min(validMatchScore / 10, 20)) // Minimum 2pt, maximum 20pt

                        VStack(spacing: 4) {
                            Text("\(hour)")
                                .font(.caption2)
                            Rectangle()
                                .fill(matchScoreColor(validMatchScore))
                                .frame(width: 30, height: CGFloat(barHeight))
                            Text(String(format: "%.0f%%", validMatchScore))
                                .font(.caption2)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }

    func energyColor(_ score: Double) -> Color {
        switch score {
        case 5...6: return .red
        case 4..<5: return .orange
        case 3..<4: return .yellow
        case 2..<3: return .cyan
        case 1..<2: return .blue
        default: return .blue.opacity(0.7)
        }
    }

    func matchScoreColor(_ matchScore: Double) -> Color {
        switch matchScore {
        case 100...: return .green          // Great match (100%+ = more energy than needed)
        case 80..<100: return .yellow       // Good match (80-100% = close to needed energy)
        case 60..<80: return .orange        // OK match (60-80% = somewhat less energy)
        default: return .red                // Poor match (<60% = significantly less energy)
        }
    }

}
