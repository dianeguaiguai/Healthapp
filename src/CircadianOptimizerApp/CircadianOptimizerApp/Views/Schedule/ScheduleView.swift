import Foundation
import SwiftUI
import EventKit
import Combine

struct ScheduleView: View {
    @ObservedObject var calendarManager: CalendarManager
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @ObservedObject var coachActionHandler: CoachActionHandler
    @ObservedObject var workoutSyncService: WorkoutSyncService
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    let onShowRecoverySession: () -> Void

    // Trigger from MainAppView for smart suggestions
    @Binding var triggerBlockCreator: Bool
    @Binding var blockCreatorFlow: SmartFocusBlockCreatorConfig.CreationFlow?
    @State private var currentTime = Date()
    @State private var selectedDay = 0 // 0 = Today, 1 = Tomorrow
    @State private var showingClockView = false
    @State private var activeSheet: ActiveScheduleSheet? = nil
    @State private var dismissedConflicts: Set<UUID> = [] // Track dismissed conflicts
    @State private var lastLoadedDay: Date? = nil // Track when dismissed conflicts were last loaded
    // For optimization suggestions popup
    @State private var detectedConflicts: [ScheduleConflict] = [] // Store conflicts for popup

    // Create FAB state
    @State private var selectedCreateFlow: SmartFocusBlockCreatorConfig.CreationFlow = .findTime

    @StateObject private var timeUpdateService = TimeUpdateService.shared

    private enum ActiveScheduleSheet: Identifiable {
        case tomorrowPlanner
        case optimization
        case focusCreator(flow: SmartFocusBlockCreatorConfig.CreationFlow, token: UUID)
        
        var id: String {
            switch self {
            case .tomorrowPlanner:
                return "tomorrowPlanner"
            case .optimization:
                return "optimization"
            case .focusCreator(let flow, let token):
                return "focusCreator-\(flow)-\(token.uuidString)"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack {
                        Text("Schedule")
                            .font(.h1)

                        Spacer()
                    }

                    Text("Plan and optimize your focus blocks")
                        .font(.bodySecondary)
                        .foregroundColor(.textSecondary)

                    // Day Navigation
                    Picker("Select Day", selection: $selectedDay) {
                        Text("Today").tag(0)
                        Text("Tomorrow").tag(1)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal, 24)

                    Text(formatDate(selectedDay == 0 ? currentTime : Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 4)
                .background(.ultraThinMaterial.opacity(0.3))

                // Check for schedule conflicts (stored for popup)
                let conflictDetector = ScheduleConflictDetector(
                    focusBlockManager: focusBlockManager,
                    calendarManager: calendarManager,
                    energyScoringEngine: energyScoringEngine,
                    energyDisplayMode: energyDisplayMode,
                    currentTime: currentTime
                )
                let conflicts = conflictDetector.detectScheduleConflicts(
                    todaysItems: getTimeSpecificScheduleItems(),
                    dismissedConflicts: dismissedConflicts
                )

                // Update detected conflicts for popup
                let _ = updateDetectedConflicts(conflicts)

                // Optimal Day Card (collapsible template reference)
                if selectedDay == 0 {  // Only show on Today tab
                    OptimalDayCard(focusBlockManager: focusBlockManager)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                }

                // Dynamic Schedule Section (Today or Tomorrow based on selection)
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("\(selectedDay == 0 ? "Today's" : "Tomorrow's") Schedule")
                            .font(.headline)

                        Spacer()

                        // Create FAB - positioned next to "Today's Schedule"
                        Button(action: {
                            // Directly trigger Find Time flow (replaced Smart Suggestions with Find Time)
                            print("🔍 [ScheduleView] Create FAB clicked")
                            selectedCreateFlow = .findTime
                            presentScheduleSheet(.focusCreator(flow: .findTime, token: UUID()))
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            VStack(spacing: 4) {
                                ZStack {
                                    // Background circle - smaller size to fit inline
                                    Circle()
                                        .fill(Color.accentColor.opacity(0.15))
                                        .frame(width: 44, height: 44)

                                    // Plus icon
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.accentColor)
                                }

                                // Label
                                Text("Create")
                                    .font(.system(size: 8, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 24)

                    // Info banner: Calendar sync status (non-blocking)
                    if selectedDay == 0 && !PermissionManager.shared.calendarEnabled {
                        HStack(spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Calendar Sync Off")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                Text("Focus blocks won't appear in Calendar.app")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color.accentColor.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal, 24)
                    } else if selectedDay == 0 && calendarManager.authorizationStatus == .denied {
                        HStack(spacing: 12) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Calendar Access Denied")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                Text("Can't show calendar events. Focus blocks still work!")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("Settings") {
                                // Use centralized permission management for consistency
                                PermissionManager.shared.openCalendarSettings()
                            }
                            .font(.caption)
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(8)
                        .padding(.horizontal, 24)
                    }

                    // Always show schedule (focus blocks + calendar events if available)
                    let schedule = selectedDay == 0 ? getUnifiedSchedule() : getTomorrowSchedule()

                    // Start Focus Block Now Button (when no active block and viewing today)
                    if selectedDay == 0 && focusBlockManager.getActiveBlock() == nil {
                        Button(action: {
                            print("🔍 [ScheduleView] Start Focus Block Now clicked")
                            selectedCreateFlow = .startNow
                            presentScheduleSheet(.focusCreator(flow: .startNow, token: UUID()))
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack {
                                Image(systemName: "play.circle.fill")
                                Text("Start Focus Block Now")
                            }
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primaryRed)
                            .cornerRadius(10)
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                    }

                    // ✅ BUG FIX: Show "Add More" button for tomorrow even when blocks exist
                    if selectedDay == 1 {
                        Button(action: {
                            presentScheduleSheet(.tomorrowPlanner)
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack {
                                Image(systemName: "sparkles")
                                Text(schedule.isEmpty ? "Show Optimal Schedule" : "Add More Blocks")
                            }
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.accentColor)
                            .cornerRadius(10)
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                    }

                    if schedule.isEmpty {
                        CardView {
                            VStack(spacing: 16) {
                                Image(systemName: selectedDay == 0 ? "calendar" : "calendar.badge.plus")
                                    .font(.title)
                                    .foregroundColor(.secondary)
                                Text(selectedDay == 0 ? "No events today" : "Plan your tomorrow")
                                    .font(.headline)
                                Text(selectedDay == 0 ? "Your schedule is clear!" : "Add focus blocks for better preparation")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                        .padding(.horizontal, 24)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(schedule, id: \.id) { item in
                                // Check if this is an active focus block - show ActiveFocusBlockCard instead
                                if item.isActive && item.type == .focusBlock,
                                   let activeBlock = focusBlockManager.getActiveBlock(),
                                   activeBlock.id.uuidString == item.id {
                                    // Show active focus block card instead of regular schedule item
                                    ActiveFocusBlockCard(activeBlock: activeBlock)
                                } else {
                                    // Show regular schedule item view
                                    ScheduleItemView(
                                        item: item,
                                        currentTime: currentTime,
                                        energyDisplayMode: energyDisplayMode,
                                        needsOptimization: isBlockPendingOptimization(item.id)
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .overlay(
            // Floating action buttons at bottom
            VStack {
                Spacer()

                HStack {
                    Spacer()

                    // Optimization Button (if conflicts exist)
                    if !detectedConflicts.isEmpty {
                        Button(action: {
                            // Don't show if feedback sheet is pending
                            let completedBlocksAwaitingFeedback = focusBlockManager.getCompletedBlocksAwaitingFeedback()
                            if !completedBlocksAwaitingFeedback.isEmpty {
                                #if DEBUG
                                AppLogger.debug("Skipping optimization popup - feedback sheet is pending", category: .feedback)
                                #endif
                                return
                            }
                            presentScheduleSheet(.optimization)
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "lightbulb.fill")
                                    .font(.title3)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Optimize")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)

                                    Text("\(detectedConflicts.count) suggestion\(detectedConflicts.count == 1 ? "" : "s")")
                                        .font(.caption2)
                                        .opacity(0.8)
                                }
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(Color.orange)
                            .cornerRadius(24)
                            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                        }
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: detectedConflicts.isEmpty)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 120) // Above tab bar
            }
        )
        .sheet(item: $activeSheet, content: sheetContent)
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
            loadDismissedConflicts() // Check for day changes
        }
        .timeUpdates(.minutes)
        .onChange(of: triggerBlockCreator) { _, shouldTrigger in
            if shouldTrigger {
                // Set the flow if provided from smart suggestion
                if let flow = blockCreatorFlow {
                    selectedCreateFlow = flow
                }
                presentScheduleSheet(.focusCreator(flow: selectedCreateFlow, token: UUID()))
                // Reset the trigger
                triggerBlockCreator = false
                blockCreatorFlow = nil
            }
        }
        .onChange(of: focusBlockManager.feedbackTrigger) {
            // Update currentTime immediately when focus blocks change
            // This ensures completed blocks are greyed out immediately
            currentTime = Date()
            // Immediately re-check conflicts and dismiss popup if block ended
            checkAndDismissOptimizationIfNeeded()
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            // Update currentTime immediately when focus blocks change (add, edit, extend, delete)
            // This ensures active block status and conflict suggestions update immediately
            // Update synchronously since we're already on main thread
            // The @State update will automatically trigger view refresh
            currentTime = Date()
            // Immediately re-check conflicts when focus blocks change (after currentTime update)
            // This ensures optimization popup dismisses when conflicting block ends
            // Use async to ensure checkAndDismissOptimizationIfNeeded uses the updated currentTime
            DispatchQueue.main.async {
                self.checkAndDismissOptimizationIfNeeded()
            }
        }
        .onAppear {
            loadDismissedConflicts()

            // Clear optimization context after a short delay (user has seen the highlights)
            if coachActionHandler.pendingOptimization != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    coachActionHandler.clearPendingContext()
                }
            }
        }
    }

    // MARK: - Optimization Highlighting

    /// Check if a schedule item needs optimization (from coach action)
    private func isBlockPendingOptimization(_ itemId: String) -> Bool {
        guard let pendingBlocks = coachActionHandler.pendingOptimization else { return false }
        guard let uuid = UUID(uuidString: itemId) else { return false }
        return pendingBlocks.contains(uuid)
    }

    /// Check if optimization popup should be dismissed (when conflicting blocks end)
    private func checkAndDismissOptimizationIfNeeded() {
        // Re-detect conflicts immediately
        // Use shared energyScoringEngine instance
        let conflictDetector = ScheduleConflictDetector(
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager,
            energyScoringEngine: energyScoringEngine,
            energyDisplayMode: energyDisplayMode,
            currentTime: currentTime
        )
        let newConflicts = conflictDetector.detectScheduleConflicts(
            todaysItems: getTimeSpecificScheduleItems(),
            dismissedConflicts: dismissedConflicts
        )
        
        // Check if conflicts have been resolved (block ended)
        let currentConflictIds = Set(detectedConflicts.map { $0.id })
        let newConflictIds = Set(newConflicts.map { $0.id })
        
        // If popup is showing and conflicts are resolved (no longer exist or different), dismiss immediately
        if isOptimizationPopupPresented {
            // Check if all current conflicts are resolved (not in new conflicts)
            let resolvedConflicts = currentConflictIds.subtracting(newConflictIds)
            if !resolvedConflicts.isEmpty || newConflicts.isEmpty {
                // Some or all conflicts were resolved - dismiss popup immediately
                #if DEBUG
                AppLogger.debug("Dismissing optimization popup - conflicting block ended (resolved: \(resolvedConflicts.count), new: \(newConflicts.count))", category: .schedule)
                #endif
                DispatchQueue.main.async {
                    if case .optimization = self.activeSheet {
                        self.activeSheet = nil
                    }
                }
            }
        }
        
        // Update conflicts (this will handle showing popup for new conflicts)
        updateDetectedConflicts(newConflicts)
    }
    
    /// Update detected conflicts for popup display
    private func updateDetectedConflicts(_ conflicts: [ScheduleConflict]) -> Void {
        // Only update if conflicts have actually changed to avoid unnecessary UI updates
        let oldConflictIds = Set(detectedConflicts.map(\.id))
        let newConflictIds = Set(conflicts.map(\.id))

        if oldConflictIds != newConflictIds {
            DispatchQueue.main.async {
                let wasEmpty = detectedConflicts.isEmpty
                detectedConflicts = conflicts

                // Show popup automatically if new high-priority conflicts are detected
                // BUT: Don't show if feedback sheet is being presented (check for completed blocks)
                if wasEmpty && !conflicts.isEmpty {
                    let hasHighPriority = conflicts.contains { $0.severity == .high }
                    if hasHighPriority {
                        // Check if there are completed blocks awaiting feedback
                        // If so, delay the optimization popup to avoid conflicting with feedback sheet
                        let completedBlocksAwaitingFeedback = focusBlockManager.getCompletedBlocksAwaitingFeedback()
                        let hasPendingFeedback = !completedBlocksAwaitingFeedback.isEmpty
                        
                        if hasPendingFeedback {
                            // Delay longer to let feedback sheet appear first, then show optimization popup after
                            #if DEBUG
                            AppLogger.debug("Delaying optimization popup - feedback sheet is pending", category: .feedback)
                            #endif
                            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                                // Check again if feedback is still pending before showing
                                let stillPending = !focusBlockManager.getCompletedBlocksAwaitingFeedback().isEmpty
                                if !stillPending && !isOptimizationPopupPresented {
                                    presentScheduleSheet(.optimization)
                                    HapticManager.shared.notification(type: .warning)
                                }
                            }
                        } else {
                            // No feedback pending, show optimization popup normally
                            // Delay slightly to let the UI settle
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                presentScheduleSheet(.optimization)
                                HapticManager.shared.notification(type: .warning)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Check if a conflict action type is an ignore action
    private func isIgnoreAction(_ actionType: ConflictActionType) -> Bool {
        switch actionType {
        case .ignore:
            return true
        case .reschedule, .changeType:
            return false
        }
    }

    // MARK: - Tomorrow Planning Config

    private func createTomorrowPlanningConfig() -> SmartFocusBlockCreatorConfig {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
        let tomorrowMorning = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)

        return SmartFocusBlockCreatorConfig(
            preselectedType: nil,
            preferredStartTime: tomorrowMorning,
            source: .user,
            context: .planningMode,
            flow: .findTime
        )
    }

    private var isOptimizationPopupPresented: Bool {
        if case .optimization = activeSheet {
            return true
        }
        return false
    }

    private func presentScheduleSheet(_ sheet: ActiveScheduleSheet) {
        // Enforce one schedule sheet at a time to avoid UIKit "single sheet" conflicts.
        if activeSheet != nil {
            AppLogger.debug("Ignoring sheet presentation while another sheet is active", category: .general)
        } else {
            activeSheet = sheet
        }
    }

    @ViewBuilder
    private func sheetContent(_ activeSheet: ActiveScheduleSheet) -> some View {
        switch activeSheet {
        case .tomorrowPlanner:
            SmartFocusBlockCreator(
                calendarManager: calendarManager,
                config: createTomorrowPlanningConfig(),
                energyDisplayMode: energyDisplayMode
            )
            .environmentObject(focusBlockManager)
        case .optimization:
            ScheduleOptimizationPopup(
                conflicts: detectedConflicts,
                onAction: { action, conflictId in
                    handleConflictResolution(action, conflictId: conflictId)
                    // If action was taken, hide popup
                    if !isIgnoreAction(action.type) {
                        self.activeSheet = nil
                    }
                },
                isPresented: Binding(
                    get: {
                        if case .optimization = self.activeSheet { return true }
                        return false
                    },
                    set: { newValue in
                        if !newValue {
                            self.activeSheet = nil
                        }
                    }
                )
            )
        case .focusCreator(let flow, let token):
            let config = createFocusBlockCreatorConfig(flow: flow)
            SmartFocusBlockCreator(
                calendarManager: calendarManager,
                config: config,
                energyDisplayMode: energyDisplayMode
            )
            .environmentObject(focusBlockManager)
            .id(token)
        }
    }

    // Static taps into existing instance-level helpers (minimal duplication)


    static func getActivityEnergyRequirementStatic(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .creative: return 6.0
        case .physical: return 6.0
        case .learning: return 5.0
        case .administrative: return 3.5
        case .social: return 4.0
        case .recovery: return 2.0
        }
    }

    private static func _getEnergyTimeSlotsStatic() -> [EnergyTimeSlot] {
        // Reuse getEnergyTimeSlots() by reconstructing slots for the current day
        // We will call the existing global helper via a new lightweight builder
        let hours = Array(0..<24)
        return hours.map { hour in
            EnergyTimeSlot(
                hour: hour,
                level: SmartRecommendationEngine.getTCMEnergyLevel(for: hour),
                activity: "",
                icon: "bolt.fill",
                tcmPhase: "",
                description: ""
            )
        }
    }


    private func formatDate(_ date: Date) -> String {
        return DateFormatterCache.longDate.string(from: date)
    }
    // FIXED: Now uses ScheduleManager with wake-relative timing (not hardcoded 9:00, 13:00, 17:00)
    private func getSuggestedFocusBlocks() -> [SuggestedFocusBlock] {
        return ScheduleManager.getSuggestedFocusBlocks(
            currentTime: currentTime,
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager,
            calendarEvents: getTimeSpecificEvents()
        )
    }

    // REMOVED: Legacy function - now using ScheduleManager

    // Filter suggestions to only show unscheduled ones
    private func getAvailableSuggestions(for day: Int = 0) -> [SuggestedFocusBlock] {
        let allSuggestions = getSuggestedFocusBlocks()
        return ScheduleManager.getAvailableSuggestions(
            allSuggestions: allSuggestions,
            for: day,
            currentTime: currentTime
        )
    }

    // Helper for choosing a near-term good suggestion (used by Advanced too)
    private func getBestNowSuggestion() -> SuggestedFocusBlock? {
        let availableSuggestions = getAvailableSuggestions(for: 0)
        return ScheduleManager.getBestNowSuggestion(
            availableSuggestions: availableSuggestions,
            currentTime: currentTime,
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager
        )
    }

    private func estimateSuggestionPerformance(_ suggestion: SuggestedFocusBlock) -> Double {
        let hour = Calendar.current.component(.hour, from: suggestion.startTime)
        // Use personalized energy score if available, otherwise fall back to system score
        let energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: suggestion.activityType)
    }

    // Filter out calendar events that are actually focus blocks created by our app
    private func getNonFocusBlockEvents() -> [EKEvent] {
        return calendarManager.todayEvents.filter { event in
            // Focus blocks created by our app have titles starting with "🎯"
            !event.title.hasPrefix("🎯")
        }
    }
    
    // Filter out all-day events from conflict detection
    private func getTimeSpecificEvents() -> [EKEvent] {
        let allEvents = getNonFocusBlockEvents()
        let timeSpecificEvents = allEvents.filter { event in
            // Exclude all-day events from conflict detection
            !event.isAllDay
        }
        
        // Debug logging
        let allDayEvents = allEvents.filter { $0.isAllDay }
        #if DEBUG
        if !allDayEvents.isEmpty {
            AppLogger.debug("Found \(allDayEvents.count) all-day events (excluded from conflicts): \(allDayEvents.map { $0.title ?? "Unknown" })", category: .calendar)
        }
        if !timeSpecificEvents.isEmpty {
            AppLogger.debug("Found \(timeSpecificEvents.count) time-specific events (included in conflicts): \(timeSpecificEvents.map { $0.title ?? "Unknown" })", category: .calendar)
        }
        #endif
        
        return timeSpecificEvents
    }

    // Unified schedule combining calendar events and focus blocks
    private func getUnifiedSchedule() -> [ScheduleItem] {
        var items: [ScheduleItem] = []

        // Add calendar events (excluding focus blocks and all-day events for conflict detection)
        for event in getTimeSpecificEvents() {
            items.append(ScheduleItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title,
                startTime: event.startDate,
                endTime: event.endDate,
                type: .calendarEvent,
                icon: "calendar",
                isActive: currentTime >= event.startDate && currentTime <= event.endDate
            ))
        }
        
        // Add all-day events separately (for display only, not conflict detection)
        for event in getNonFocusBlockEvents().filter({ $0.isAllDay }) {
            items.append(ScheduleItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title,
                startTime: event.startDate,
                endTime: event.endDate,
                type: .calendarEvent,
                icon: "calendar",
                isActive: false // All-day events are never "active" in the traditional sense
            ))
        }

        // Add today's scheduled focus blocks
        let todaysFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, inSameDayAs: currentTime)
        }

        for block in todaysFocusBlocks {
            let endTime = block.actualEndTime
            let isActive = currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly

            items.append(ScheduleItem(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: endTime,
                type: .focusBlock,
                icon: getIconForFocusBlockType(block.type),
                isActive: isActive
            ))
        }

        // Sort by start time
        return items.sorted { $0.startTime < $1.startTime }
    }

    // Tomorrow's schedule combining calendar events and focus blocks
    private func getTomorrowSchedule() -> [ScheduleItem] {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
        var items: [ScheduleItem] = []

        // Add tomorrow's focus blocks
        let tomorrowsFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, inSameDayAs: tomorrow)
        }

        for block in tomorrowsFocusBlocks {
            let endTime = block.actualEndTime
            let isActive = false // Tomorrow's blocks are never active today

            items.append(ScheduleItem(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: endTime,
                type: .focusBlock,
                icon: getIconForFocusBlockType(block.type),
                isActive: isActive
            ))
        }

        // TODO: Add tomorrow's calendar events when we have access to future calendar data

        // Sort by start time
        return items.sorted { $0.startTime < $1.startTime }
    }
    // Get time-specific schedule items for conflict detection (excludes all-day events)
    private func getTimeSpecificScheduleItems() -> [ScheduleItem] {
        var items: [ScheduleItem] = []

        // Add only time-specific calendar events (exclude all-day events)
        for event in getTimeSpecificEvents() {
            items.append(ScheduleItem(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title,
                startTime: event.startDate,
                endTime: event.endDate,
                type: .calendarEvent,
                icon: "calendar",
                isActive: currentTime >= event.startDate && currentTime <= event.endDate
            ))
        }

        // Add today's scheduled focus blocks (exclude past/completed blocks from conflict detection)
        let todaysFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            let isSameDay = Calendar.current.isDate(block.startTime, inSameDayAs: currentTime)
            let endTime = block.actualEndTime
            let isNotPast = currentTime <= endTime
            return isSameDay && isNotPast
        }

        for block in todaysFocusBlocks {
            let endTime = block.actualEndTime
            let isActive = currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly

            items.append(ScheduleItem(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: endTime,
                type: .focusBlock,
                icon: getIconForFocusBlockType(block.type),
                isActive: isActive
            ))
        }

        // Sort by start time
        return items.sorted { $0.startTime < $1.startTime }
    }


    private func getIconForFocusBlockType(_ type: FocusBlockType) -> String {
        switch type {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .admin: return "doc.text.fill"
        case .meeting: return "person.2.fill"
        case .learning: return "book.fill"
        case .exercise: return "figure.run"
        case .recovery: return "leaf.fill"
        }
    }

    private func getEnergyTimeSlots() -> [EnergyTimeSlot] {
        return [
            // Complete 24-hour coverage
            EnergyTimeSlot(
                hour: 0,
                level: "Very Low",
                activity: "Deep Sleep",
                icon: "bed.double.fill",
                tcmPhase: "Gallbladder",
                description: "Deep sleep regeneration and repair"
            ),
            EnergyTimeSlot(
                hour: 1,
                level: "Very Low",
                activity: "Liver Detox",
                icon: "drop.fill",
                tcmPhase: "Liver",
                description: "Primary detoxification and emotional processing"
            ),
            EnergyTimeSlot(
                hour: 2,
                level: "Very Low",
                activity: "Deep Rest",
                icon: "moon.zzz.fill",
                tcmPhase: "Liver",
                description: "Continued liver detoxification"
            ),
            EnergyTimeSlot(
                hour: 3,
                level: "Low",
                activity: "Lung Function",
                icon: "lungs.fill",
                tcmPhase: "Lung",
                description: "Immune function and respiratory regulation"
            ),
            EnergyTimeSlot(
                hour: 4,
                level: "Low",
                activity: "Early Rest",
                icon: "moon.fill",
                tcmPhase: "Lung",
                description: "Final restoration cycles before temperature minimum"
            ),
            EnergyTimeSlot(
                hour: 5,
                level: "Low",
                activity: "Pre-Dawn",
                icon: "sunrise.fill",
                tcmPhase: "Large Intestine",
                description: "Body temperature minimum, pre-awakening"
            ),
            EnergyTimeSlot(
                hour: 6,
                level: "Medium-Low",
                activity: "Wake & Morning Light",
                icon: "sun.and.horizon.fill",
                tcmPhase: "Large Intestine",
                description: "10-30 min outdoor light exposure immediately"
            ),
            EnergyTimeSlot(
                hour: 7,
                level: "Medium",
                activity: "Morning Movement",
                icon: "figure.walk",
                tcmPhase: "Large Intestine",
                description: "Gentle movement, stretching, breathing exercises"
            ),
            EnergyTimeSlot(
                hour: 8,
                level: "Medium",
                activity: "Substantial Breakfast",
                icon: "fork.knife",
                tcmPhase: "Stomach",
                description: "Largest meal (30-40% calories) + first caffeine"
            ),
            EnergyTimeSlot(
                hour: 9,
                level: "High",
                activity: "Deep Work Block 1",
                icon: "brain.head.profile",
                tcmPhase: "Spleen",
                description: "Most challenging cognitive tasks"
            ),
            EnergyTimeSlot(
                hour: 10,
                level: "High",
                activity: "Deep Work Block 2",
                icon: "brain.head.profile",
                tcmPhase: "Spleen",
                description: "Continued peak cognitive performance"
            ),
            EnergyTimeSlot(
                hour: 11,
                level: "High",
                activity: "Secondary Work",
                icon: "doc.text",
                tcmPhase: "Spleen",
                description: "Administrative tasks and planning"
            ),
            EnergyTimeSlot(
                hour: 12,
                level: "Medium-High",
                activity: "Lunch & Social",
                icon: "heart.fill",
                tcmPhase: "Heart",
                description: "Moderate meal (20-30% calories) + social connection"
            ),
            EnergyTimeSlot(
                hour: 13,
                level: "Medium-Low",
                activity: "NSDR & Rest",
                icon: "leaf",
                tcmPhase: "Small Intestine",
                description: "10-20 min Non-Sleep Deep Rest"
            ),
            EnergyTimeSlot(
                hour: 14,
                level: "Medium",
                activity: "Light Tasks",
                icon: "envelope",
                tcmPhase: "Small Intestine",
                description: "Email, communication, pre-exercise prep"
            ),
            EnergyTimeSlot(
                hour: 15,
                level: "High",
                activity: "Exercise Peak",
                icon: "figure.run",
                tcmPhase: "Bladder",
                description: "Most intense physical activity"
            ),
            EnergyTimeSlot(
                hour: 16,
                level: "High",
                activity: "Physical Training",
                icon: "dumbbell.fill",
                tcmPhase: "Bladder",
                description: "Continued exercise and physical activities"
            ),
            EnergyTimeSlot(
                hour: 17,
                level: "Medium-High",
                activity: "Learning & Skills",
                icon: "graduationcap.fill",
                tcmPhase: "Kidney",
                description: "Skill practice and knowledge consolidation"
            ),
            EnergyTimeSlot(
                hour: 18,
                level: "Medium",
                activity: "Light Dinner",
                icon: "fork.knife",
                tcmPhase: "Kidney",
                description: "Lightest meal (20-25% calories) - optimal dinner timing"
            ),
            EnergyTimeSlot(
                hour: 19,
                level: "Medium-Low",
                activity: "Family & Relaxation",
                icon: "person.2",
                tcmPhase: "Pericardium",
                description: "Social connection and light activities begin"
            ),
            EnergyTimeSlot(
                hour: 20,
                level: "Medium-Low",
                activity: "Light Activities",
                icon: "book",
                tcmPhase: "Pericardium",
                description: "Reading, gentle conversation, avoid work tasks"
            ),
            EnergyTimeSlot(
                hour: 21,
                level: "Low",
                activity: "Sleep Preparation",
                icon: "moon.fill",
                tcmPhase: "Triple Heater",
                description: "Dim lights, avoid screens, wind-down routine"
            ),
            EnergyTimeSlot(
                hour: 22,
                level: "Very Low",
                activity: "Final Wind-Down",
                icon: "bed.double",
                tcmPhase: "Triple Heater",
                description: "Complete darkness prep, no stimulation, in bed by 23:00"
            ),
            EnergyTimeSlot(
                hour: 23,
                level: "Very Low",
                activity: "Sleep Time",
                icon: "zzz",
                tcmPhase: "Gallbladder",
                description: "In bed, entering deep sleep cycles"
            )
        ]
    }

    private func isCurrentHour(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }

    private func isCurrentMealTime(_ startHour: Int, _ startMinute: Int, _ endHour: Int, _ endMinute: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    // MARK: - Activity Optimization Functions

    // FIXED: Now uses EnergyManager with wake-relative timing
    private func getOptimalTimeForActivity(_ activityType: ActivityType) -> [Int] {
        return EnergyScoringEngine.getOptimalTimeForActivity(activityType)
    }

    private func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        return EnergyScoringEngine.isActivityOptimalForTime(activityType, hour: hour)
    }

    private func getEnergyMismatchWarning(for activityType: ActivityType, at hour: Int) -> String? {
        return EnergyScoringEngine.getEnergyMismatchWarning(for: activityType, at: hour, energyProfileManager: energyProfileManager)
    }

    // MARK: - Meal Timing Functions

    private func getMealTimingSuggestions() -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        var mealSuggestions: [SuggestedFocusBlock] = []

        // Generate for today and tomorrow
        for (dayIndex, day) in [currentTime, calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime].enumerated() {
            let dayName = dayIndex == 0 ? "Today" : "Tomorrow"
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            
            // Calculate meal times using the new research-based approach
            let mealTimes = calculateMealTimesForDay(day: day, wakeTime: wakeTime, sleepTime: sleepTime)

            // Breakfast: 1 hour after wake
            let breakfast = SuggestedFocusBlock(
                id: UUID(),
                title: "Substantial Breakfast",
                startTime: mealTimes.breakfastStart,
                duration: AppConstants.Duration.oneHour,
                tcmPhase: "1 hour after waking",
                reason: "Peak digestive fire - largest meal (30-40% calories) - \(dayName)",
                status: .available,
                activityType: .recovery
            )

            // Lunch: 4.5 hours after breakfast
            let lunch = SuggestedFocusBlock(
                id: UUID(),
                title: "Moderate Lunch",
                startTime: mealTimes.lunchStart,
                duration: AppConstants.Duration.oneHour,
                tcmPhase: "4.5 hours after breakfast",
                reason: "Social connection optimal - moderate meal (20-30% calories) - \(dayName)",
                status: .available,
                activityType: .recovery
            )

            // Dinner: 4 hours before sleep
            let dinner = SuggestedFocusBlock(
                id: UUID(),
                title: "Light Dinner",
                startTime: mealTimes.dinnerStart,
                duration: AppConstants.Duration.oneHour,
                tcmPhase: "4 hours before sleep",
                reason: "Early evening transition - lightest meal (20-25% calories) - \(dayName)",
                status: .available,
                activityType: .recovery
            )

            mealSuggestions.append(contentsOf: [breakfast, lunch, dinner])
        }

        return mealSuggestions
    }
    
    private func calculateMealTimesForDay(day: Date, wakeTime: Date, sleepTime: Date) -> (breakfastStart: Date, lunchStart: Date, dinnerStart: Date) {
        let calendar = Calendar.current
        
        // Set wake and sleep times for the specific day
        let dayWakeTime = calendar.date(bySettingHour: calendar.component(.hour, from: wakeTime), 
                                       minute: calendar.component(.minute, from: wakeTime), 
                                       second: 0, of: day) ?? day
        
        let daySleepTime = calendar.date(bySettingHour: calendar.component(.hour, from: sleepTime), 
                                        minute: calendar.component(.minute, from: sleepTime), 
                                        second: 0, of: day) ?? day
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.breakfastHoursAfterWake), to: dayWakeTime) ?? dayWakeTime
        
        // Lunch: 4.5 hours after breakfast
        let lunchStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.lunchHoursAfterBreakfast), to: breakfastStart) ?? breakfastStart
        
        // Dinner: 4 hours before sleep time
        let dinnerStart = calendar.date(byAdding: .hour, value: -Int(MealTimingManager.dinnerHoursBeforeSleep), to: daySleepTime) ?? daySleepTime
        
        return (breakfastStart: breakfastStart, lunchStart: lunchStart, dinnerStart: dinnerStart)
    }

    private func getCaffeineTimingWarning() -> String? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime

        // Calculate optimal caffeine time: 1.5 hours after wake
        let optimalCaffeineTime = calendar.date(byAdding: .hour, value: 1, to: wakeTime) ?? wakeTime
        let optimalCaffeineHour = calendar.component(.hour, from: optimalCaffeineTime)
        let optimalCaffeineMinute = calendar.component(.minute, from: optimalCaffeineTime)
        
        let currentTotalMinutes = currentHour * 60 + currentMinute
        let optimalCaffeineTotalMinutes = optimalCaffeineHour * 60 + optimalCaffeineMinute

        // Check if we're before optimal caffeine time
        if currentTotalMinutes < optimalCaffeineTotalMinutes {
            if let optimalTime = calendar.date(bySettingHour: optimalCaffeineHour, minute: optimalCaffeineMinute, second: 0, of: currentTime) {
                return "☕ Wait until \(DateFormatterCache.hourMinute.string(from: optimalTime)) for optimal caffeine timing"
            }
        }

        // Check if we're too close to sleep (6+ hours before sleep)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let sleepMinute = calendar.component(.minute, from: sleepTime)
        let sleepTotalMinutes = sleepHour * 60 + sleepMinute
        let cutoffTime = sleepTotalMinutes - (6 * 60) // 6 hours before sleep
        
        if currentTotalMinutes >= cutoffTime {
            return "⚠️ Avoid caffeine this late to protect sleep quality"
        }

        return nil
    }

    private func getOptimalCaffeineWindow() -> String {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime

        // Optimal window: 1.5 hours after wake to 6 hours before sleep
        let startTime = calendar.date(byAdding: .hour, value: 1, to: wakeTime) ?? wakeTime
        let endTime = calendar.date(byAdding: .hour, value: -6, to: sleepTime) ?? sleepTime

        return "Optimal window: \(DateFormatterCache.hourMinute.string(from: startTime)) - \(DateFormatterCache.hourMinute.string(from: endTime))"
    }

    private func getMealConflictWarning(for focusBlock: SuggestedFocusBlock) -> String? {
        let calendar = Calendar.current
        let blockHour = calendar.component(.hour, from: focusBlock.startTime)
        let blockEnd = focusBlock.startTime.addingTimeInterval(focusBlock.duration)
        let blockEndHour = calendar.component(.hour, from: blockEnd)

        // Check for conflicts with optimal meal times
        let mealTimes = MealTimingManager.shared.getMealTimesForConflicts()

        for (mealStart, mealEnd, mealName) in mealTimes {
            // Check if focus block overlaps with meal time
            if (blockHour >= mealStart && blockHour < mealEnd) ||
               (blockEndHour > mealStart && blockEndHour <= mealEnd) ||
               (blockHour < mealStart && blockEndHour > mealEnd) {

                // Allow meal activities during meal times
                if false { // Meal removed from focus blocks
                    return nil
                }

                return "🍽️ This overlaps with optimal \(mealName) time (\(mealStart):00-\(mealEnd):00). Consider meal timing."
            }
        }

        return nil
    }
    // MARK: - Circadian Rhythm Alerts & Proactive Suggestions

    private func getCircadianAlerts() -> [CircadianAlert] {
        var alerts: [CircadianAlert] = []
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        // Morning Light Alert (5:30-7:00 AM)
        if currentHour >= 5 && currentHour < 7 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .morningLight,
                priority: .high,
                title: "☀️ Morning Light Exposure",
                message: "Get 10-30 minutes of outdoor light to optimize your circadian rhythm",
                actionTitle: "Got it",
                timeWindow: "5:30-7:00 AM",
                tcmContext: "Large Intestine time - natural awakening and elimination"
            ))
        }

        // Caffeine Delay Warning (Before 1.5 hours after wake)
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = Calendar.current.component(.hour, from: wakeTime)
        let wakeMinute = Calendar.current.component(.minute, from: wakeTime)
        let optimalCaffeineHour = (wakeHour + 1) % 24  // 1.5 hours after wake
        let optimalCaffeineMinute = wakeMinute + 30
        
        let currentTotalMinutes = currentHour * 60 + currentMinute
        let optimalCaffeineTotalMinutes = optimalCaffeineHour * 60 + optimalCaffeineMinute
        
        if currentTotalMinutes < optimalCaffeineTotalMinutes {
            let optimalCaffeineTime = FormattingHelpers.formatTimeRange(
                startHour: optimalCaffeineHour, 
                startMinute: optimalCaffeineMinute, 
                endHour: optimalCaffeineHour, 
                endMinute: optimalCaffeineMinute
            )
            
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .caffeineDelay,
                priority: .medium,
                title: "☕ Hold off on Caffeine",
                message: "Wait until \(optimalCaffeineTime) for optimal caffeine timing to avoid cortisol interference",
                actionTitle: "Remind me later",
                timeWindow: "Wait until \(optimalCaffeineTime)",
                tcmContext: "Allow natural cortisol peak to occur uninterrupted"
            ))
        }

        // NSDR Suggestion (1:00-2:00 PM)
        if currentHour == 13 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .nsdr,
                priority: .medium,
                title: "🧘‍♂️ NSDR Time",
                message: "Perfect time for 10-20 minutes of Non-Sleep Deep Rest to recharge",
                actionTitle: "Start NSDR",
                timeWindow: "1:00-2:00 PM",
                tcmContext: "Small Intestine time - natural energy dip for restoration"
            ))
        }

        // Exercise Peak Alert (3:00-5:00 PM)
        if currentHour >= 15 && currentHour < 17 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .exercisePeak,
                priority: .high,
                title: "💪 Peak Exercise Window",
                message: "Your body temperature and coordination are at their peak for physical activity",
                actionTitle: "Schedule workout",
                timeWindow: "3:00-5:00 PM",
                tcmContext: "Bladder time - peak metabolic activity and power output"
            ))
        }

        // Light Reduction Warning (After 7:00 PM)
        if currentHour >= 19 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .lightReduction,
                priority: .medium,
                title: "🔅 Reduce Light Exposure",
                message: "Begin dimming lights and reducing screen time to prepare for quality sleep",
                actionTitle: "Dim lights",
                timeWindow: "After 7:00 PM",
                tcmContext: "Pericardium time - emotional regulation and protection begins"
            ))
        }

        // Sleep Preparation Alert (9:00-10:00 PM)
        if currentHour >= 21 && currentHour < 22 {
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .sleepPrep,
                priority: .high,
                title: "💤 Sleep Preparation Time",
                message: "Create complete darkness, avoid stimulating activities, and begin wind-down routine",
                actionTitle: "Start wind-down",
                timeWindow: "9:00-10:00 PM",
                tcmContext: "Triple Heater time - system regulation for restorative sleep"
            ))
        }

        // Late Eating Warning (After 9 hours after wake)
        let lateEatingHour = (wakeHour + 9) % 24  // 9 hours after wake
        let lateEatingMinute = wakeMinute
        let lateEatingTotalMinutes = lateEatingHour * 60 + lateEatingMinute
        
        if currentTotalMinutes >= lateEatingTotalMinutes {
            let lateEatingTime = FormattingHelpers.formatTimeRange(
                startHour: lateEatingHour, 
                startMinute: lateEatingMinute, 
                endHour: lateEatingHour, 
                endMinute: lateEatingMinute
            )
            
            alerts.append(CircadianAlert(
                id: UUID(),
                type: .lateEating,
                priority: .low,
                title: "🍽️ Late Eating Alert",
                message: "Avoid eating after \(lateEatingTime) to optimize digestion and sleep quality",
                actionTitle: "Understood",
                timeWindow: "Complete eating by \(lateEatingTime)",
                tcmContext: "Allow digestive system to rest and prepare for sleep"
            ))
        }

        return alerts
    }

    private func getProactiveScheduleSuggestions() -> [String] {
        var suggestions: [String] = []
        let currentHour = Calendar.current.component(.hour, from: currentTime)

        switch currentHour {
        case 6...8:
            suggestions.append("🌅 Perfect time for your substantial breakfast (30-40% of daily calories)")
            suggestions.append("💧 Hydrate with 16-32oz of warm water")
        case 9...10:
            suggestions.append("🧠 Peak mental clarity window - tackle your most challenging cognitive tasks")
            suggestions.append("🎯 Schedule important decisions and strategic thinking")
        case 11...12:
            suggestions.append("🤝 Ideal for collaborative work and meetings")
            suggestions.append("📊 Administrative tasks and project planning")
        case 12...13:
            suggestions.append("🍽️ Social lunch time - moderate meal (20-30% of daily calories)")
            suggestions.append("💬 Great for networking and team building")
        case 13...14:
            suggestions.append("🧘‍♂️ Natural energy dip - perfect for NSDR or light meditation")
            suggestions.append("📚 Light reading or quiet activities")
        case 15...16:
            suggestions.append("🏃‍♂️ Peak exercise window - your coordination and power are at their highest")
            suggestions.append("💪 Ideal for cardio, strength training, or sports")
        case 17...18:
            suggestions.append("📖 Enhanced memory and willpower - great for learning new skills")
            suggestions.append("🎓 Study sessions or training programs")
        case 19...20:
            suggestions.append("👨‍👩‍👧‍👦 Family time and social connection")
            suggestions.append("🍽️ Light dinner (20-25% of daily calories)")
        case 21...22:
            suggestions.append("📱 Time to put away screens and dim all lights")
            suggestions.append("📖 Light reading, meditation, or journaling")
        default:
            break
        }

        return suggestions
    }
    
    // MARK: - Context-Aware Configuration
    
    private func createContextAwareConfig() -> SmartFocusBlockCreatorConfig {
        let activeBlock = focusBlockManager.getActiveBlock()
        let calendarManager = CalendarManager.shared
        _ = selectedDay == 0 ? currentTime : Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
        let targetEvents = selectedDay == 0 ? calendarManager.todayEvents.filter { !$0.isAllDay } : []
        
        // Debug logging
        print("🔍 [ScheduleView] Creating context-aware config")
        print("🔍 [ScheduleView] Selected day: \(selectedDay)")
        print("🔍 [ScheduleView] Active block: \(activeBlock?.type.rawValue ?? "none")")
        print("🔍 [ScheduleView] Target events: \(targetEvents.count)")
        
        // Detect context based on selected day and current state
        let context: SmartFocusBlockCreatorConfig.CreationContext
        if selectedDay == 1 { // Tomorrow
            context = .planningMode
            print("🔍 [ScheduleView] Context: planningMode")
        } else if let activeBlock = activeBlock {
            context = .hasActiveBlock(activeBlock)
            print("🔍 [ScheduleView] Context: hasActiveBlock")
        } else if !targetEvents.isEmpty {
            context = .hasConflicts(targetEvents)
            print("🔍 [ScheduleView] Context: hasConflicts")
        } else {
            context = .noActiveBlock
            print("🔍 [ScheduleView] Context: noActiveBlock")
        }
        
        // Set preferred start time based on context
        let preferredStartTime: Date?
        if selectedDay == 1 { // Tomorrow
            // Default to morning for tomorrow planning
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
            let calendar = Calendar.current
            preferredStartTime = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)
        } else {
            // For today, suggest next available slot
            preferredStartTime = getNextAvailableTimeSlot()
        }
        
        return SmartFocusBlockCreatorConfig(
            preselectedType: nil,
            preferredStartTime: preferredStartTime,
            source: .user,
            context: context,
            flow: .findTime
        )
    }
    
    private func getNextAvailableTimeSlot() -> Date? {
        let now = currentTime
        let calendar = Calendar.current

        // Check next 2 hours for available slots
        for hourOffset in 1...2 {
            if let nextHour = calendar.date(byAdding: .hour, value: hourOffset, to: now) {
                let hour = calendar.component(.hour, from: nextHour)
                if hour >= 6 && hour <= 22 { // Reasonable working hours
                    return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: nextHour)
                }
            }
        }

        // Default to next hour if no good slot found
        return calendar.date(byAdding: .hour, value: 1, to: now)
    }

    private func createFocusBlockCreatorConfig(flow: SmartFocusBlockCreatorConfig.CreationFlow = .findTime) -> SmartFocusBlockCreatorConfig {
        print("🔍 [ScheduleView] Creating config with flow: \(flow)")
        let activeBlock = focusBlockManager.getActiveBlock()
        let todayEvents = calendarManager.todayEvents.filter { !$0.isAllDay }

        let context: SmartFocusBlockCreatorConfig.CreationContext
        if let active = activeBlock {
            context = .hasActiveBlock(active)
        } else if !todayEvents.isEmpty {
            context = .hasConflicts(todayEvents)
        } else {
            context = .noActiveBlock
        }

        // Check for pending coach action context
        let preselectedType = coachActionHandler.pendingBlockCreation?.activity
        let preferredStartTime = coachActionHandler.pendingBlockCreation?.time

        // Determine source based on whether we have pending context
        let source: SmartFocusBlockCreatorConfig.CreationSource
        if coachActionHandler.pendingBlockCreation != nil {
            print("🔍 [ScheduleView] Detected pendingBlockCreation: \(coachActionHandler.pendingBlockCreation!) -> source = .smartSuggestion")
            source = .smartSuggestion // Coming from home card smart suggestion
        } else {
            print("🔍 [ScheduleView] No pendingBlockCreation -> source = .user")
            source = .user // Coming from create FAB
        }

        // Clear the pending context after consuming it
        if coachActionHandler.pendingBlockCreation != nil {
            // Defer clearing to allow sheet to read values
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                coachActionHandler.clearPendingContext()
            }
        }

        return SmartFocusBlockCreatorConfig(
            preselectedType: preselectedType,
            preferredStartTime: preferredStartTime,
            source: source,
            context: context,
            flow: flow
        )
    }
    private func handleConflictResolution(_ action: ConflictAction, conflictId: UUID) {
        print("🔄 Handling conflict resolution for action: \(action.title)")

        switch action.type {
        case .reschedule(let item):
            print("📅 Reschedule action - Item: \(item.title), Type: \(item.type), ID: \(item.id)")

            // Actually reschedule the focus block if it exists
            if item.type == .focusBlock, let uuid = UUID(uuidString: item.id) {
                print("✅ Valid focus block UUID: \(uuid)")

                // Extract target hour from action title (e.g., "Move to 15:00" or "Move to Tomorrow 15:00")
                if let targetHour = extractTargetHour(from: action.title) {
                    if isNextDayAction(action.title) {
                        print("🌅 Rescheduling to tomorrow at \(targetHour):00")
                        rescheduleUserFocusBlockToTomorrow(uuid: uuid, to: targetHour)
                    } else {
                        print("📍 Rescheduling to today at \(targetHour):00")
                        rescheduleUserFocusBlock(uuid: uuid, to: targetHour)
                    }
                    HapticManager.shared.notification(type: .success)

                } else {
                    print("⚠️ Failed to extract target hour from action: \(action.title)")
                    HapticManager.shared.impact(style: .light)
                }
            } else {
                print("❌ Invalid focus block - Type: \(item.type), UUID parse failed")
                HapticManager.shared.impact(style: .light)
            }
        case .changeType:
            HapticManager.shared.notification(type: .success)
        case .ignore:
            HapticManager.shared.impact(style: .light)
            #if DEBUG
            AppLogger.debug("Ignore action triggered: \(action.title)", category: .schedule)
            #endif
        }
        
        // Dismiss the conflict notification by marking it as dismissed
        dismissConflictForAction(action, conflictId: conflictId)
    }
    
    private func dismissConflictForAction(_ action: ConflictAction, conflictId: UUID) {
        // Mark the specific conflict as dismissed
        dismissedConflicts.insert(conflictId)
        
        // Persist dismissed conflicts to UserDefaults for the current day
        let today = Calendar.current.startOfDay(for: currentTime)
        let todayKey = "dismissedConflicts_\(today.timeIntervalSince1970)"
        let dismissedIds = dismissedConflicts.map { $0.uuidString }
        UserDefaults.standard.set(dismissedIds, forKey: todayKey)

        #if DEBUG
        AppLogger.debug("Dismissed conflict: \(conflictId) for action: \(action.title)", category: .schedule)
        #endif
    }
    
    private func loadDismissedConflicts() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        // Check if we need to reload dismissed conflicts (new day)
        if lastLoadedDay != today {
            dismissedConflicts.removeAll()
            lastLoadedDay = today
            
            // Load dismissed conflicts for the current day
            let todayKey = "dismissedConflicts_\(today.timeIntervalSince1970)"
            if let dismissedIds = UserDefaults.standard.array(forKey: todayKey) as? [String] {
                dismissedConflicts = Set(dismissedIds.compactMap { UUID(uuidString: $0) })
                #if DEBUG
                AppLogger.debug("Loaded \(dismissedConflicts.count) dismissed conflicts for today", category: .schedule)
                #endif
            } else {
                #if DEBUG
                AppLogger.debug("No dismissed conflicts found for today", category: .schedule)
                #endif
            }
        }
    }

    private func extractTargetHour(from actionTitle: String) -> Int? {
        print("🔍 Extracting target hour from: '\(actionTitle)'")

        // Handle both "Move to HH:MM" and "Move to Tomorrow HH:MM" patterns
        let patterns = [
            "Move to Tomorrow (\\d{1,2}):",  // "Move to Tomorrow 15:00"
            "Move to (\\d{1,2}):"           // "Move to 15:00"
        ]

        for (index, pattern) in patterns.enumerated() {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: actionTitle, range: NSRange(actionTitle.startIndex..., in: actionTitle)),
               let hourRange = Range(match.range(at: 1), in: actionTitle) {
                let hour = Int(actionTitle[hourRange])
                print("✅ Pattern \(index + 1) matched: extracted hour = \(hour ?? -1)")
                return hour
            }
        }
        print("❌ No pattern matched for action title")
        return nil
    }

    private func isNextDayAction(_ actionTitle: String) -> Bool {
        return actionTitle.contains("Tomorrow")
    }

    private func rescheduleUserFocusBlock(uuid: UUID, to targetHour: Int) {
        // Find the focus block and update its time
        if let existingBlock = focusBlockManager.focusBlocks.first(where: { $0.id == uuid }) {
            let calendar = Calendar.current

            // Create new start time for today at target hour
            if let newStartTime = calendar.date(bySettingHour: targetHour, minute: 0, second: 0, of: currentTime) {

                // Create updated block with same ID but new start time
                let updatedBlock = FocusBlock(copying: existingBlock, newStartTime: newStartTime)

                // Use the existing update method
                focusBlockManager.updateFocusBlock(updatedBlock)

                print("✅ Rescheduled focus block to today \(targetHour):00")
            }
        }
    }

    private func rescheduleUserFocusBlockToTomorrow(uuid: UUID, to targetHour: Int) {
        // Find the focus block and update its time
        if let existingBlock = focusBlockManager.focusBlocks.first(where: { $0.id == uuid }) {
            let calendar = Calendar.current

            // Create new start time for tomorrow at target hour
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: currentTime) else {
                print("❌ Failed to calculate tomorrow's date")
                return
            }

            if let newStartTime = calendar.date(bySettingHour: targetHour, minute: 0, second: 0, of: tomorrow) {

                // Create updated block with same ID but new start time for tomorrow
                let updatedBlock = FocusBlock(copying: existingBlock, newStartTime: newStartTime)

                // Use the existing update method
                focusBlockManager.updateFocusBlock(updatedBlock)

                print("✅ Rescheduled focus block to tomorrow \(targetHour):00")
            } else {
                print("❌ Failed to create tomorrow's start time for hour \(targetHour)")
            }
        } else {
            print("❌ Focus block not found for UUID: \(uuid)")
        }
    }
}
