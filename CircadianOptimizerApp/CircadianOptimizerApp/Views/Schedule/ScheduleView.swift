import Foundation
import SwiftUI
import EventKit

struct ScheduleView: View {
    @ObservedObject var calendarManager: CalendarManager
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var currentTime = Date()
    @State private var showingSmartCreator = false
    @State private var creatorConfig: SmartFocusBlockCreatorConfig = SmartFocusBlockCreatorConfig(
        preselectedType: nil,
        preferredStartTime: nil,
        source: .user,
        context: .noActiveBlock
    )
    @State private var pendingCreatorConfig: SmartFocusBlockCreatorConfig?
    @State private var selectedDay = 0 // 0 = Today, 1 = Tomorrow
    @State private var showingClockView = false
    @State private var dismissedConflicts: Set<UUID> = [] // Track dismissed conflicts
    @State private var lastLoadedDay: Date? = nil // Track when dismissed conflicts were last loaded
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Schedule")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Spacer()

                        Button(action: {
                            HapticManager.shared.impact(style: .medium)
                            let config = createContextAwareConfig()
                            print("🔍 [ScheduleView] Button pressed, setting config context: \(config.context)")
                            pendingCreatorConfig = config
                            creatorConfig = config
                            print("🔍 [ScheduleView] creatorConfig set to: \(creatorConfig.context)")
                            showingSmartCreator = true
                        }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(.primaryRed)
                        }
                    }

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
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Schedule Conflicts (if any)
                let conflicts = detectScheduleConflicts()
                if !conflicts.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Schedule Optimizations")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        LazyVStack(spacing: 8) {
                            ForEach(conflicts, id: \.id) { conflict in
                                ConflictAlertView(conflict: conflict) { action, conflictId in
                                    handleConflictResolution(action, conflictId: conflictId)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Dynamic Schedule Section (Today or Tomorrow based on selection)
                VStack(alignment: .leading, spacing: 16) {
                    Text("\(selectedDay == 0 ? "Today's" : "Tomorrow's") Schedule")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    if selectedDay == 0 && !PermissionManager.shared.calendarEnabled && calendarManager.authorizationStatus != .fullAccess && calendarManager.authorizationStatus != .writeOnly {
                        CardView {
                            VStack(spacing: 12) {
                                Image(systemName: "calendar.badge.minus")
                                    .font(.title)
                                    .foregroundColor(.secondary)
                                Text("Calendar Sync Disabled")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text("Focus blocks won't sync to your calendar. Enable in Profile > Preferences > Calendar Sync")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding()
                        }
                        .padding(.horizontal, 24)
                    } else if selectedDay == 0 && calendarManager.authorizationStatus == .denied {
                        CardView {
                            VStack(spacing: 12) {
                                Image(systemName: "calendar.badge.exclamationmark")
                                    .font(.title)
                                    .foregroundColor(.orange)
                                Text("Calendar Access Denied")
                                    .font(.headline)
                                Text("Enable calendar access in Settings to view events and sync focus blocks")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)

                                Button("Open Settings") {
                                    if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(settingsUrl)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                        }
                        .padding(.horizontal, 24)
                    } else {
                        let schedule = selectedDay == 0 ? getUnifiedSchedule() : getTomorrowSchedule()
                        if schedule.isEmpty {
                            CardView {
                                VStack(spacing: 12) {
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
                                    // Phase 4: Uses @EnvironmentObject for focusBlockManager
                                    ScheduleItemView(
                                        item: item,
                                        currentTime: currentTime,
                                        energyDisplayMode: energyDisplayMode
                                    )
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                }

                // Available Suggestions Section
                VStack(alignment: .leading, spacing: 16) {
                    Text("Available Suggestions")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    let availableSuggestions = getAvailableSuggestions(for: selectedDay)

                    if availableSuggestions.isEmpty {
                        // Empty state
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.emeraldGreen)

                            Text("No Available Suggestions")
                                .font(.headline)
                                .foregroundColor(.primary)

                            Text("All optimal time slots are either occupied or have passed. Check back later or view tomorrow's suggestions.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 32)
                        .padding(.horizontal, 24)
                        .frame(maxWidth: .infinity)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(availableSuggestions, id: \.id) { block in
                                // Phase 4: Uses @EnvironmentObject for focusBlockManager
                                FocusBlockSuggestionCard(
                                    block: block,
                                    currentTime: currentTime,
                                    energyDisplayMode: energyDisplayMode,
                                    onAdd: { suggestion in
                                        HapticManager.shared.impact(style: .medium)
                                        let config = SmartFocusBlockCreatorConfig(
                                            preselectedType: ActivityTypeMapper.focusType(for: suggestion.activityType),
                                            preferredStartTime: suggestion.startTime,
                                            source: .suggestion(suggestion),
                                            context: .quickCreate
                                        )
                                        pendingCreatorConfig = config
                                        creatorConfig = config
                                        showingSmartCreator = true
                                    }
                                )
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }




                // Caffeine Timing Alert
                if let caffeineWarning = getCaffeineTimingWarning() {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Caffeine Timing")
                            .font(.headline)
                            .padding(.horizontal, 24)

                        CardView {
                            HStack(spacing: 16) {
                                Image(systemName: "cup.and.saucer.fill")
                                    .font(.title2)
                                    .foregroundColor(.orange)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(caffeineWarning)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)

                                    Text(getOptimalCaffeineWindow())
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                            .padding()
                        }
                        .padding(.horizontal, 24)
                    }
                }
            }
            .padding(.bottom, 100)
        }
        .onReceive(timer) { _ in
            currentTime = Date()
            loadDismissedConflicts() // Check for day changes
        }
        .onChange(of: focusBlockManager.feedbackTrigger) { _ in
            // Update currentTime immediately when focus blocks change
            // This ensures completed blocks are greyed out immediately
            currentTime = Date()
        }
        .onAppear {
            calendarManager.requestCalendarAccess()
            loadDismissedConflicts()
        }
        .sheet(isPresented: $showingSmartCreator) {
            // Phase 4: Uses @EnvironmentObject for focusBlockManager
            SmartFocusBlockCreator(
                calendarManager: calendarManager,
                config: pendingCreatorConfig ?? creatorConfig,
                energyDisplayMode: energyDisplayMode,
                now: currentTime
            )
            .onAppear {
                print("🔍 [ScheduleView] Sheet appeared with config context: \(pendingCreatorConfig?.context ?? creatorConfig.context)")
                // Clear pending config after use
                pendingCreatorConfig = nil
            }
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
        case .meal: return 3.0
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
            focusBlockManager: focusBlockManager
        )
    }

    private func estimateSuggestionPerformance(_ suggestion: SuggestedFocusBlock) -> Double {
        let hour = Calendar.current.component(.hour, from: suggestion.startTime)
        // Use personalized energy score if available, otherwise fall back to system score
        let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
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
        if !allDayEvents.isEmpty {
            AppLogger.debug("Found \(allDayEvents.count) all-day events (excluded from conflicts): \(allDayEvents.map { $0.title ?? "Unknown" })", category: .calendar)
        }
        if !timeSpecificEvents.isEmpty {
            AppLogger.debug("Found \(timeSpecificEvents.count) time-specific events (included in conflicts): \(timeSpecificEvents.map { $0.title ?? "Unknown" })", category: .calendar)
        }
        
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

    // Conflict Detection System
    private func detectScheduleConflicts() -> [ScheduleConflict] {
        var conflicts: [ScheduleConflict] = []
        
        // Get only time-specific items for conflict detection (exclude all-day events)
        let todaysItems = getTimeSpecificScheduleItems()

        // Check for time overlaps
        for i in 0..<todaysItems.count {
            for j in (i+1)..<todaysItems.count {
                let item1 = todaysItems[i]
                let item2 = todaysItems[j]

                if isOverlapping(item1.startTime, item1.endTime, item2.startTime, item2.endTime) {
                    // Create stable UUID based on the two overlapping items
                    let overlapContent = "\(item1.title)_\(item2.title)_\(DateFormatterCache.shortTime.string(from: item1.startTime))_overlap"
                    let overlapHash = overlapContent.hashValue
                    let overlapUuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                                                 overlapHash & 0xFFFFFFFF, 
                                                 (overlapHash >> 32) & 0xFFFF, 
                                                 (overlapHash >> 48) & 0xFFFF, 
                                                 (overlapHash >> 64) & 0xFFFF, 
                                                 overlapHash & 0xFFFFFFFFFFFF)
                    let stableId = UUID(uuidString: overlapUuidString) ?? UUID()
                    
                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .timeOverlap,
                        severity: .high,
                        items: [item1, item2],
                        suggestion: "You have overlapping events at \(DateFormatterCache.shortTime.string(from: item1.startTime))",
                        actions: [
                            ConflictAction(
                                id: UUID(),
                                title: "Reschedule",
                                type: .reschedule(item: item2),
                                impact: 80
                            ),
                            ConflictAction(
                                id: UUID(),
                                title: "Keep Both",
                                type: .ignore,
                                impact: -20
                            )
                        ]
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // Check energy mismatches ONLY for scheduled user focus blocks (not suggestions)
        // Filter out past blocks - no optimizations for completed blocks
        let userFocusBlocks = todaysItems.filter { $0.type == .focusBlock && $0.endTime > currentTime }
        for item in userFocusBlocks {
            let hour = Calendar.current.component(.hour, from: item.startTime)
            let activityType = getActivityTypeFromTitle(item.title)
            
            // Use the same energy calculation as UI display for consistency
            let focusBlockType = ActivityTypeMapper.focusType(for: activityType)
            let currentEnergyScore = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: focusBlockType, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
            
            // Calculate match score using the same method as UI
            let matchScore = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)

            // Use 50% threshold for optimization triggers (same as UI logic)
            if matchScore <= 50 {
                let severity: ConflictSeverity = matchScore <= 30 ? .high : .medium

                // Only show medium/high severity mismatches to reduce noise
                if severity != .low {
                    // Create stable UUID based on conflict content
                    let stableId = createStableConflictId(for: item, type: .energyMismatch)

                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .energyMismatch,
                        severity: severity,
                        items: [item],
                        suggestion: getSpecificEnergyMismatchSuggestion(for: item, activityType: activityType, currentTime: hour, allItems: todaysItems),
                        actions: getAvailableTimeActions(for: item, activityType: activityType, allItems: todaysItems)
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // One-time caffeine timing notification (limit to once per session)
        let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
        if !UserDefaults.standard.bool(forKey: todayKey) {
            if let caffeineWarning = getCaffeineTimingWarning() {
                // Create stable UUID for caffeine warning (same every day)
                let caffeineContent = "caffeine_warning_\(Calendar.current.startOfDay(for: currentTime).timeIntervalSince1970)"
                let caffeineHash = caffeineContent.hashValue
                let caffeineUuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                                               caffeineHash & 0xFFFFFFFF, 
                                               (caffeineHash >> 32) & 0xFFFF, 
                                               (caffeineHash >> 48) & 0xFFFF, 
                                               (caffeineHash >> 64) & 0xFFFF, 
                                               caffeineHash & 0xFFFFFFFFFFFF)
                let stableId = UUID(uuidString: caffeineUuidString) ?? UUID()
                
                let conflict = ScheduleConflict(
                    id: stableId,
                    type: .energyMismatch,
                    severity: .low,
                    items: [],
                    suggestion: caffeineWarning,
                    actions: [
                        ConflictAction(
                            id: UUID(),
                            title: "Got it",
                            type: .ignore,
                            impact: 0
                        )
                    ]
                )
                conflicts.append(conflict)
            }
        }

        // Filter out dismissed conflicts
        let filteredConflicts = conflicts.filter { !dismissedConflicts.contains($0.id) }
        if conflicts.count != filteredConflicts.count {
            AppLogger.debug("Filtered out \(conflicts.count - filteredConflicts.count) dismissed conflicts", category: .schedule)
            for conflict in conflicts {
                if dismissedConflicts.contains(conflict.id) {
                    AppLogger.debug("Dismissed conflict: \(conflict.id) - \(conflict.suggestion)", category: .schedule)
                }
            }
        }
        
        // Limit total conflicts to top 3 most important
        let sortedConflicts = filteredConflicts.sorted { (a, b) in
            if a.severity != b.severity {
                let severityOrder: [ConflictSeverity] = [.high, .medium, .low]
                let aIndex = severityOrder.firstIndex(of: a.severity) ?? severityOrder.count
                let bIndex = severityOrder.firstIndex(of: b.severity) ?? severityOrder.count
                return aIndex < bIndex
            }
            return a.type == .timeOverlap // Prioritize overlaps
        }

        return Array(sortedConflicts.prefix(3))
    }

    // Helper functions for enhanced conflict detection
    
    private func createStableConflictId(for item: ScheduleItem, type: ConflictType) -> UUID {
        // Create a stable UUID based on the conflict content
        let content = "\(item.title)_\(DateFormatterCache.shortTime.string(from: item.startTime))_\(type)"
        let hash = content.hashValue
        let uuidString = String(format: "%08X-%04X-%04X-%04X-%012X", 
                               hash & 0xFFFFFFFF, 
                               (hash >> 32) & 0xFFFF, 
                               (hash >> 48) & 0xFFFF, 
                               (hash >> 64) & 0xFFFF, 
                               hash & 0xFFFFFFFFFFFF)
        return UUID(uuidString: uuidString) ?? UUID()
    }
    
    

    private func getEnergyMismatchSuggestion(for activityType: ActivityType, currentTime: Int, optimalTimes: [Int]) -> String {
        let optimalTimeStrings = optimalTimes.map { String(format: "%02d:00", $0) }.joined(separator: " or ")

        switch activityType {
        case .deepWork:
            return "🧠 Deep Work performs best during peak energy hours (\(optimalTimeStrings)) for maximum cognitive performance"
        case .physical:
            return "💪 Physical training is most effective during afternoon energy peak (\(optimalTimeStrings)) when coordination and power are optimal"
        case .learning:
            return "📚 Learning and skill development benefit from enhanced memory function (\(optimalTimeStrings))"
        case .recovery:
            return "🌿 Recovery activities align perfectly with natural energy dips (\(optimalTimeStrings))"
        default:
            return "⚡ Consider timing this activity during optimal energy windows (\(optimalTimeStrings))"
        }
    }

    private func getEnergyMismatchActions(for suggestion: SuggestedFocusBlock, optimalTimes: [Int]) -> [ConflictAction] {
        var actions: [ConflictAction] = []

        // Add specific time suggestions
        for optimalTime in optimalTimes.prefix(2) { // Limit to first 2 suggestions
            actions.append(ConflictAction(
                id: UUID(),
                title: "Move to \(String(format: "%02d:00", optimalTime))",
                type: .reschedule(item: ScheduleItem(
                    id: suggestion.id.uuidString,
                    title: suggestion.title,
                    startTime: suggestion.startTime,
                    endTime: suggestion.startTime.addingTimeInterval(suggestion.duration),
                    type: .focusBlock,
                    icon: suggestion.activityType.icon,
                    isActive: false
                )),
                impact: 70
            ))
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    private func getEnergyMismatchActionsForItem(for item: ScheduleItem, optimalTimes: [Int]) -> [ConflictAction] {
        var actions: [ConflictAction] = []

        // Add specific time suggestions
        for optimalTime in optimalTimes.prefix(2) { // Limit to first 2 suggestions
            actions.append(ConflictAction(
                id: UUID(),
                title: "Move to \(String(format: "%02d:00", optimalTime))",
                type: .reschedule(item: item),
                impact: 70
            ))
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    private func getSpecificEnergyMismatchSuggestion(for item: ScheduleItem, activityType: ActivityType, currentTime: Int, allItems: [ScheduleItem]) -> String {
        let itemTime = DateFormatterCache.shortTime.string(from: item.startTime)
        let hoursAfterWake = TimeHelpers.hoursAfterWake(at: item.startTime)
        let isLateHour = hoursAfterWake >= AppConstants.RelativeTime.lateHourThreshold
        let whenSuffix = isLateHour ? " to tomorrow" : ""

        switch activityType {
        case .deepWork:
            return "🧠 Deep Work at \(itemTime) is during low energy time. Move\(whenSuffix) to peak energy hours for maximum cognitive performance."
        case .physical:
            return "💪 Physical training at \(itemTime) is during suboptimal energy time. Move\(whenSuffix) to afternoon energy peak for better performance."
        case .learning:
            return "📚 Learning at \(itemTime) doesn't align with memory enhancement windows. Consider moving\(whenSuffix) for better retention."
        default:
            return "⚡ Activity at \(itemTime) could be optimized by moving\(whenSuffix) to a better energy window."
        }
    }

    private func getAvailableTimeActions(for item: ScheduleItem, activityType: ActivityType, allItems: [ScheduleItem]) -> [ConflictAction] {
        var actions: [ConflictAction] = []
        let optimalTimes = getOptimalTimeForActivity(activityType)
        let calendar = Calendar.current
        let hoursAfterWake = TimeHelpers.hoursAfterWake(at: item.startTime)

        // For late hours (11+ hours after wake), suggest moving to tomorrow instead
        let isLateHour = hoursAfterWake >= AppConstants.RelativeTime.lateHourThreshold

        if isLateHour {
            // Suggest tomorrow's optimal times
            for optimalHour in optimalTimes.prefix(2) {
                actions.append(ConflictAction(
                    id: UUID(),
                    title: "Move to Tomorrow \(String(format: "%02d:00", optimalHour))",
                    type: .reschedule(item: item),
                    impact: 70
                ))
            }
        } else {
            // For recovery activities, prioritize energy compatibility over schedule availability
            if activityType == .recovery {
                // Always suggest the optimal energy times for recovery, even if they have conflicts
                for optimalHour in optimalTimes.prefix(2) {
                    let hasConflict = checkTimeConflict(hour: optimalHour, item: item, allItems: allItems, calendar: calendar)
                    let energyImpact = calculateEnergyImpact(from: item.startTime, to: optimalHour, activityType: activityType)
                    let conflictIndicator = hasConflict ? " (has conflict)" : ""
                    
                    actions.append(ConflictAction(
                        id: UUID(),
                        title: "Move to \(String(format: "%02d:00", optimalHour))\(conflictIndicator)",
                        type: .reschedule(item: item),
                        impact: energyImpact
                    ))
                }
            } else {
                // For other activities, use the original conflict-aware logic
                let availableTimes = optimalTimes.filter { hour in
                    guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return false }
                    let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

                    // Check if this time conflicts with other items (excluding the current item)
                    for otherItem in allItems {
                        if otherItem.id != item.id {
                            if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                                return false
                            }
                        }
                    }
                    return true
                }

                // Add specific time suggestions for available slots
                for availableTime in availableTimes.prefix(2) {
                    let energyImpact = calculateEnergyImpact(from: item.startTime, to: availableTime, activityType: activityType)
                    actions.append(ConflictAction(
                        id: UUID(),
                        title: "Move to \(String(format: "%02d:00", availableTime))",
                        type: .reschedule(item: item),
                        impact: energyImpact
                    ))
                }
            }
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    // MARK: - Energy Impact Calculation
    
    /// Calculate the energy impact of moving an activity from one time to another
    private func calculateEnergyImpact(from currentTime: Date, to targetHour: Int, activityType: ActivityType) -> Double {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        
        // Get current energy compatibility
        let currentEnergyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: currentHour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour))
        
        let currentCompatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)
        
        // Get target energy compatibility
        let targetEnergyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: targetHour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: targetHour))
        
        let targetCompatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: targetEnergyScore, activityType: activityType)
        
        // Calculate improvement (target - current)
        let improvement = targetCompatibility - currentCompatibility
        
        // Convert to impact score (0-100 scale)
        // Positive improvement = higher impact score
        // Negative improvement = lower impact score
        let baseImpact = 50.0 // Neutral impact
        let impactAdjustment = improvement * 2.0 // Scale improvement to impact
        let finalImpact = max(0.0, min(100.0, baseImpact + impactAdjustment))
        
        return finalImpact
    }
    
    // Helper function to check if a specific hour has conflicts
    private func checkTimeConflict(hour: Int, item: ScheduleItem, allItems: [ScheduleItem], calendar: Calendar) -> Bool {
        guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return true }
        let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

        // Check if this time conflicts with other items (excluding the current item)
        for otherItem in allItems {
            if otherItem.id != item.id {
                if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                    return true
                }
            }
        }
        return false
    }

    private func getActivityTypeFromTitle(_ title: String) -> ActivityType {
        let titleLower = title.lowercased()

        if titleLower.contains("deep work") || titleLower.contains("creative") || titleLower.contains("focus") {
            return .deepWork
        } else if titleLower.contains("exercise") || titleLower.contains("workout") || titleLower.contains("physical") {
            return .physical
        } else if titleLower.contains("learn") || titleLower.contains("study") || titleLower.contains("skill") {
            return .learning
        } else if titleLower.contains("meeting") || titleLower.contains("social") || titleLower.contains("family") {
            return .social
        } else if titleLower.contains("admin") || titleLower.contains("planning") || titleLower.contains("email") {
            return .administrative
        } else if titleLower.contains("meal") || titleLower.contains("breakfast") || titleLower.contains("lunch") || titleLower.contains("dinner") {
            return .meal
        } else if titleLower.contains("rest") || titleLower.contains("recover") || titleLower.contains("meditation") {
            return .recovery
        } else {
            return .administrative // Default fallback
        }
    }

    private func isOverlapping(_ start1: Date, _ end1: Date, _ start2: Date, _ end2: Date) -> Bool {
        return max(start1, start2) < min(end1, end2)
    }

    private func handleConflictResolution(_ action: ConflictAction, conflictId: UUID) {
        switch action.type {
        case .reschedule(let item):
            // Actually reschedule the focus block if it exists
            if item.type == .focusBlock, let uuid = UUID(uuidString: item.id) {
                // Extract target hour from action title (e.g., "Move to 15:00")
                if let targetHour = extractTargetHour(from: action.title) {
                    rescheduleUserFocusBlock(uuid: uuid, to: targetHour)
                    HapticManager.shared.notification(type: .success)

                    // Mark caffeine warning as shown to avoid re-showing
                    let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
                    UserDefaults.standard.set(true, forKey: todayKey)
                } else {
                    HapticManager.shared.impact(style: .light)
                }
            } else {
                HapticManager.shared.impact(style: .light)
            }
        case .changeType:
            HapticManager.shared.notification(type: .success)
        case .ignore:
            HapticManager.shared.impact(style: .light)
            AppLogger.debug("Ignore action triggered: \(action.title)", category: .schedule)

            // Mark caffeine warning as shown if user dismissed it
            if action.title == "Got it" {
                let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
                UserDefaults.standard.set(true, forKey: todayKey)
            }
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

        AppLogger.debug("Dismissed conflict: \(conflictId) for action: \(action.title)", category: .schedule)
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
                AppLogger.debug("Loaded \(dismissedConflicts.count) dismissed conflicts for today", category: .schedule)
            } else {
                AppLogger.debug("No dismissed conflicts found for today", category: .schedule)
            }
        }
    }

    private func extractTargetHour(from actionTitle: String) -> Int? {
        let pattern = "Move to (\\d{2}):"
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: actionTitle, range: NSRange(actionTitle.startIndex..., in: actionTitle)),
           let hourRange = Range(match.range(at: 1), in: actionTitle) {
            return Int(actionTitle[hourRange])
        }
        return nil
    }

    private func rescheduleUserFocusBlock(uuid: UUID, to targetHour: Int) {
        // Find the focus block and update its time
        if let existingBlock = focusBlockManager.focusBlocks.first(where: { $0.id == uuid }) {
            let calendar = Calendar.current

            // Create new start time for today at target hour
            if let newStartTime = calendar.date(bySettingHour: targetHour, minute: 0, second: 0, of: currentTime) {

                // Create updated block with same ID but new start time
                let updatedBlock = FocusBlockManager.FocusBlock(copying: existingBlock, newStartTime: newStartTime)

                // Use the existing update method
                focusBlockManager.updateFocusBlock(updatedBlock)
            }
        }
    }

    private func getIconForFocusBlockType(_ type: FocusBlockManager.FocusBlockType) -> String {
        switch type {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .admin: return "doc.text.fill"
        case .meeting: return "person.2.fill"
        case .learning: return "book.fill"
        case .exercise: return "figure.run"
        case .recovery: return "leaf.fill"
        case .meal: return "fork.knife"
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
        return EnergyManager.getOptimalTimeForActivity(activityType)
    }

    private func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        return EnergyManager.isActivityOptimalForTime(activityType, hour: hour)
    }

    private func getEnergyMismatchWarning(for activityType: ActivityType, at hour: Int) -> String? {
        return EnergyManager.getEnergyMismatchWarning(for: activityType, at: hour, focusBlockManager: focusBlockManager)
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
                activityType: .meal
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
                activityType: .meal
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
                activityType: .meal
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
                if focusBlock.activityType == .meal {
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
        let calendarManager = CalendarManager()
        let targetDate = selectedDay == 0 ? currentTime : Calendar.current.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime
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
            context: context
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
}
