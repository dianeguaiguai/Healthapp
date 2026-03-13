import Foundation
import EventKit
import SwiftUI
import Combine
import UIKit

// MARK: - Calendar Manager
// Handles EventKit integration, calendar permissions, and focus block synchronization

class CalendarManager: ObservableObject {
    static let shared = CalendarManager()

    private let eventStore = EKEventStore()
    private let permissionManager = PermissionManager.shared

    @Published var todayEvents: [EKEvent] = []

    // Calendar event loading throttling to prevent redundant expensive calls
    private var lastCalendarLoadTime: Date?
    private let minimumCalendarLoadInterval: TimeInterval = 30 // 30 seconds between loads

    private init() {
        // Use PermissionManager as the single source of truth for calendar status
        // No need to maintain separate authorizationStatus

        // Don't load on init - wait for permission status to be confirmed
        // This prevents race conditions and unnecessary loads

        // Observe permission changes to reload events when permission is granted
        // Debounce aggressively to prevent spam (1 second)
        permissionManager.$calendarStatus
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] status in
                #if DEBUG
                AppLogger.debug("[CALENDAR_LOAD] Permission status changed to: \(status.rawValue)", category: .calendar)
                #endif
                if status == .fullAccess || status == .writeOnly {
                    AppLogger.info("[CALENDAR_LOAD] Loading events due to permission grant", category: .calendar)
                    self?.forceLoadTodayEvents()
                } else {
                    #if DEBUG
                    AppLogger.debug("[CALENDAR_LOAD] Clearing events due to permission revoked", category: .calendar)
                    #endif
                    DispatchQueue.main.async {
                        self?.todayEvents = []
                    }
                }
            }
            .store(in: &cancellables)
        
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                guard let self = self else { return }
                guard self.authorizationStatus == .fullAccess || self.authorizationStatus == .writeOnly else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.forceLoadTodayEvents()
                }
            }
            .store(in: &cancellables)

        // Fix C: Eagerly trigger load if EventKit already authorized.
        // EKEventStore.authorizationStatus is synchronous and doesn't suffer from the
        // same privacy restriction as HealthKit, so we can read it directly here
        // without waiting for the PermissionManager notification (which can be missed
        // if the manager initializes after UIApplication.didBecomeActiveNotification fires).
        let currentStatus = EKEventStore.authorizationStatus(for: .event)
        if currentStatus == .fullAccess || currentStatus == .writeOnly {
            AppLogger.info("[CALENDAR_LOAD] Eagerly loading events on init (status already authorized)", category: .calendar)
            forceLoadTodayEvents()
        }
    }
    
    private var cancellables = Set<AnyCancellable>()
    
    // Computed property that gets status from PermissionManager
    var authorizationStatus: EKAuthorizationStatus {
        return EKEventStore.authorizationStatus(for: .event)
    }
    
    func requestCalendarAccess() {
        AppLogger.info("Requesting calendar access. Current status: \(authorizationStatus.rawValue)", category: .calendar)
        #if DEBUG
        AppLogger.debug("Status meanings: 0=notDetermined, 1=restricted, 2=denied, 3=authorized, 4=fullAccess", category: .calendar)
        #endif
        
        // 🔐 [SECURITY] CalendarManager cannot directly request permissions
        // Only authorized entry points (onboarding, profile settings) may request permissions
        AppLogger.warning("[CALENDAR_MANAGER] Unauthorized permission request blocked - use PermissionGate from authorized entry points only", category: .permissions)

        // For backwards compatibility during transition, still delegate to PermissionManager for status checking only
        // permissionManager.requestCalendarPermission() // REMOVED - unauthorized
        
        // Load events if permission is already granted
        if authorizationStatus == .fullAccess || authorizationStatus == .writeOnly {
            loadTodayEvents()
        }
    }

    private func loadTodayEvents() {
        #if DEBUG
        AppLogger.debug("[CALENDAR_LOAD] loadTodayEvents() called", category: .calendar)
        #endif

        // Prevent redundant calendar event loading during startup/app lifecycle events
        let now = Date()
        if let lastTime = lastCalendarLoadTime, now.timeIntervalSince(lastTime) < minimumCalendarLoadInterval {
            #if DEBUG
            AppLogger.debug("🚫 [CALENDAR_LOAD] Skipping calendar load - last loaded \(Int(now.timeIntervalSince(lastTime)))s ago (minimum: \(Int(minimumCalendarLoadInterval))s)", category: .calendar)
            #endif
            return
        }

        // Verify we have permission before attempting to fetch
        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            AppLogger.warning("[CALENDAR_LOAD] Skipping load - permission not granted (status: \(authorizationStatus.rawValue))", category: .calendar)
            DispatchQueue.main.async {
                self.todayEvents = []
            }
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            AppLogger.error("[CALENDAR_LOAD] Failed to calculate end of day", category: .calendar)
            return
        }

        #if DEBUG
        AppLogger.debug("[CALENDAR_LOAD] Fetching events from \(startOfDay) to \(endOfDay)", category: .calendar)
        #endif

        // Fetch events (permission already verified above)
        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        AppLogger.info("[CALENDAR_LOAD] Successfully loaded \(events.count) calendar events", category: .calendar)
        lastCalendarLoadTime = now

        DispatchQueue.main.async {
            self.todayEvents = events
        }
    }

    /// Force calendar events reload (bypasses throttling)
    /// Use this when calendar events truly need to be refreshed (e.g., user manually refreshes)
    func forceLoadTodayEvents() {
        #if DEBUG
        AppLogger.debug("🔄 [CALENDAR_LOAD] Forcing calendar events reload (bypassing throttle)", category: .calendar)
        #endif
        lastCalendarLoadTime = nil // Reset throttle
        loadTodayEvents()
    }

    /// Refresh today's calendar events (PUBLIC - called after focus block CRUD operations)
    /// This ensures conflict detection uses fresh calendar data
    func refreshTodayEvents() {
        #if DEBUG
        AppLogger.debug("[CALENDAR_REFRESH] Refreshing today's events after focus block change", category: .calendar)
        #endif
        forceLoadTodayEvents() // Force refresh to bypass throttling for focus block operations
    }

    /// Check for external changes to focus block events and sync with local data
    /// This enables bidirectional sync when users edit/delete events in external calendar apps
    func syncExternalCalendarChanges(with focusBlockManager: FocusBlockManager) {
        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            #if DEBUG
            AppLogger.debug("[CALENDAR_SYNC] Skipping external sync - insufficient permissions", category: .calendar)
            #endif
            return
        }

        AppLogger.info("[CALENDAR_SYNC] Starting bidirectional calendar sync check", category: .calendar)

        // Get all focus blocks with calendar event identifiers
        let focusBlocksWithEvents = focusBlockManager.focusBlocks.filter { $0.eventIdentifier != nil }

        for focusBlock in focusBlocksWithEvents {
            guard let eventIdentifier = focusBlock.eventIdentifier else { continue }

            if let calendarEvent = eventStore.event(withIdentifier: eventIdentifier) {
                // Event exists - check for modifications
                checkForEventModifications(focusBlock: focusBlock, calendarEvent: calendarEvent, focusBlockManager: focusBlockManager)
            } else {
                // Event was deleted externally
                handleExternalEventDeletion(focusBlock: focusBlock, focusBlockManager: focusBlockManager)
            }
        }

        AppLogger.info("[CALENDAR_SYNC] Bidirectional calendar sync completed", category: .calendar)
    }

    /// Check if a calendar event has been modified externally and update the focus block accordingly
    private func checkForEventModifications(focusBlock: FocusBlock, calendarEvent: EKEvent, focusBlockManager: FocusBlockManager) {
        var needsUpdate = false
        var updatedBlock = focusBlock

        // Check if start time was changed
        if let eventStartDate = calendarEvent.startDate, eventStartDate != focusBlock.startTime {
            AppLogger.info("[CALENDAR_SYNC] External start time change detected for '\(focusBlock.title)': \(focusBlock.startTime) -> \(eventStartDate)", category: .calendar)
            updatedBlock = FocusBlock(
                id: updatedBlock.id,
                title: updatedBlock.title,
                startTime: eventStartDate,
                duration: updatedBlock.duration,
                tcmPhase: updatedBlock.tcmPhase,
                type: updatedBlock.type,
                eventIdentifier: updatedBlock.eventIdentifier,
                reminderOffsetMinutes: updatedBlock.reminderOffsetMinutes,
                createdAt: updatedBlock.createdAt,
                reportedEnergyLevel: updatedBlock.reportedEnergyLevel,
                contextTags: updatedBlock.contextTags,
                feedbackSubmittedAt: updatedBlock.feedbackSubmittedAt,
                actualDuration: updatedBlock.actualDuration,
                stoppedAt: updatedBlock.stoppedAt
            )
            needsUpdate = true
        }

        // Check if duration was changed
        if let eventStartDate = calendarEvent.startDate,
           let eventEndDate = calendarEvent.endDate {
            let eventDuration = eventEndDate.timeIntervalSince(eventStartDate)
            if abs(eventDuration - focusBlock.duration) > 60 { // Allow 1 minute tolerance
                AppLogger.info("[CALENDAR_SYNC] External duration change detected for '\(focusBlock.title)': \(Int(focusBlock.duration/60))min -> \(Int(eventDuration/60))min", category: .calendar)
                updatedBlock = FocusBlock(
                    id: updatedBlock.id,
                    title: updatedBlock.title,
                    startTime: updatedBlock.startTime,
                    duration: eventDuration,
                    tcmPhase: updatedBlock.tcmPhase,
                    type: updatedBlock.type,
                    eventIdentifier: updatedBlock.eventIdentifier,
                    reminderOffsetMinutes: updatedBlock.reminderOffsetMinutes,
                    createdAt: updatedBlock.createdAt,
                    reportedEnergyLevel: updatedBlock.reportedEnergyLevel,
                    contextTags: updatedBlock.contextTags,
                    feedbackSubmittedAt: updatedBlock.feedbackSubmittedAt,
                    actualDuration: updatedBlock.actualDuration,
                    stoppedAt: updatedBlock.stoppedAt
                )
                needsUpdate = true
            }
        }

        // Update the focus block if changes were detected
        if needsUpdate {
            focusBlockManager.updateFocusBlock(updatedBlock)
            AppLogger.success("[CALENDAR_SYNC] Focus block '\(focusBlock.title)' updated from external calendar changes", category: .calendar)
        }
    }

    /// Handle when a focus block's calendar event was deleted externally
    private func handleExternalEventDeletion(focusBlock: FocusBlock, focusBlockManager: FocusBlockManager) {
        AppLogger.warning("[CALENDAR_SYNC] Calendar event for focus block '\(focusBlock.title)' was deleted externally", category: .calendar)

        // Option 1: Remove the calendar event identifier but keep the focus block
        let updatedBlock = FocusBlock(
            id: focusBlock.id,
            title: focusBlock.title,
            startTime: focusBlock.startTime,
            duration: focusBlock.duration,
            tcmPhase: focusBlock.tcmPhase,
            type: focusBlock.type,
            eventIdentifier: nil, // Remove calendar link
            reminderOffsetMinutes: focusBlock.reminderOffsetMinutes,
            createdAt: focusBlock.createdAt,
            reportedEnergyLevel: focusBlock.reportedEnergyLevel,
            contextTags: focusBlock.contextTags,
            feedbackSubmittedAt: focusBlock.feedbackSubmittedAt,
            actualDuration: focusBlock.actualDuration,
            stoppedAt: focusBlock.stoppedAt
        )

        focusBlockManager.updateFocusBlock(updatedBlock)
        AppLogger.info("[CALENDAR_SYNC] Focus block '\(focusBlock.title)' unlinked from deleted calendar event", category: .calendar)

        // Option 2 (alternative): Delete the focus block entirely
        // Uncomment if you prefer to delete focus blocks when calendar events are deleted
        // focusBlockManager.deleteFocusBlock(focusBlock)
        // AppLogger.info("[CALENDAR_SYNC] Focus block '\(focusBlock.title)' deleted due to external calendar deletion", category: .calendar)
    }

    /// Fetch tomorrow's events for planning mode
    /// Returns events for the next calendar day
    func fetchTomorrowEvents() -> [EKEvent] {
        #if DEBUG
        AppLogger.debug("[CALENDAR_FETCH] Fetching tomorrow's events for planning", category: .calendar)
        #endif

        // Verify we have permission before attempting to fetch
        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            AppLogger.warning("[CALENDAR_FETCH] Skipping fetch - permission not granted", category: .calendar)
            return []
        }

        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let startOfTomorrow = calendar.startOfDay(for: tomorrow)
        guard let endOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfTomorrow) else {
            AppLogger.error("[CALENDAR_FETCH] Failed to calculate end of tomorrow", category: .calendar)
            return []
        }

        #if DEBUG
        AppLogger.debug("[CALENDAR_FETCH] Fetching tomorrow's events from \(startOfTomorrow) to \(endOfTomorrow)", category: .calendar)
        #endif

        let predicate = eventStore.predicateForEvents(withStart: startOfTomorrow, end: endOfTomorrow, calendars: nil)
        let events = eventStore.events(matching: predicate)

        AppLogger.info("[CALENDAR_FETCH] Successfully fetched \(events.count) events for tomorrow", category: .calendar)

        return events
    }

    // MARK: - Focus Block Calendar Sync

    func addFocusBlockToCalendar(_ focusBlock: FocusBlock) -> String? {
        let result = CalendarIntegrationHelper.createEvent(for: focusBlock, eventStore: eventStore)
        
        switch result {
        case .success(let eventIdentifier):
            return eventIdentifier
        case .failure(let error):
            // Log the error with appropriate severity
            switch error.severity {
            case .warning:
                AppLogger.warning("Calendar sync warning: \(error.localizedDescription)", category: .calendar)
            case .error:
                AppLogger.error("Calendar sync error: \(error.localizedDescription)", category: .calendar)
            case .critical:
                AppLogger.error("Calendar sync critical error: \(error.localizedDescription)", category: .calendar)
            }
            
            // Handle specific error types
            handleCalendarError(error)
            return nil
        }
    }

    func updateFocusBlockInCalendar(_ focusBlock: FocusBlock) -> Bool {
        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            AppLogger.warning("Calendar update failed - No event identifier or insufficient permissions", category: .calendar)
            #if DEBUG
            AppLogger.debug("Event identifier: \(focusBlock.eventIdentifier ?? "nil")", category: .calendar)
            AppLogger.debug("Authorization status: \(authorizationStatus.rawValue)", category: .calendar)
            #endif
            return false
        }
        
        // With writeOnly access, we cannot update existing events
        if authorizationStatus == .writeOnly {
            AppLogger.warning("Cannot update calendar event - writeOnly access cannot modify existing events", category: .calendar)
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            // Event was deleted from calendar (manually or permission changed)
            let notFoundError = NSError(
                domain: "CalendarManager",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Calendar event was deleted or is no longer accessible"]
            )
            ErrorHandler.handle(.calendarSyncFailed(notFoundError), category: .calendar)
            return false
        }

        let originalEndDate = event.endDate
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.actualEndTime
        event.notes = buildEventNotes(for: focusBlock)

        #if DEBUG
        AppLogger.debug("Updating calendar event:", category: .calendar)
        AppLogger.debug("Event identifier: \(eventIdentifier)", category: .calendar)
        AppLogger.debug("Original end time: \(focusBlock.endTime)", category: .calendar)
        AppLogger.debug("Actual end time: \(focusBlock.actualEndTime)", category: .calendar)
        AppLogger.debug("Was stopped early: \(focusBlock.wasStoppedEarly)", category: .calendar)
        AppLogger.debug("Actual duration: \(focusBlock.actualDuration ?? 0)", category: .calendar)
        AppLogger.debug("Calendar event original end: \(originalEndDate ?? Date())", category: .calendar)
        AppLogger.debug("Calendar event new end: \(event.endDate ?? Date())", category: .calendar)
        #endif

        do {
            try eventStore.save(event, span: .thisEvent)
            AppLogger.success("Successfully updated focus block '\(focusBlock.title)' in calendar", category: .calendar)
            #if DEBUG
            AppLogger.debug("Event saved with new end time: \(event.endDate ?? Date())", category: .calendar)
            #endif

            // Verify the save was successful by re-fetching the event
            if let verificationEvent = eventStore.event(withIdentifier: event.eventIdentifier ?? "") {
                AppLogger.info("Verification: Calendar event end time is now: \(verificationEvent.endDate ?? Date())", category: .calendar)
                AppLogger.info("Verification: Expected end time was: \(focusBlock.actualEndTime)", category: .calendar)

                if let savedEnd = verificationEvent.endDate {
                    let timeDifference = abs(savedEnd.timeIntervalSince(focusBlock.actualEndTime))
                    if timeDifference > 60 { // More than 1 minute difference
                        AppLogger.error("Calendar update verification failed - time mismatch: \(timeDifference) seconds", category: .calendar)
                    } else {
                        AppLogger.success("Calendar update verification passed", category: .calendar)
                    }
                }
            } else {
                AppLogger.error("Calendar update verification failed - couldn't re-fetch event", category: .calendar)
            }

            // Force immediate calendar refresh to ensure conflict detection uses updated data
            DispatchQueue.main.async {
                self.refreshTodayEvents()
            }

            return true
        } catch {
            AppLogger.error("Failed to save calendar event: \(error.localizedDescription)", category: .calendar)
            ErrorHandler.handle(.calendarSyncFailed(error), category: .calendar)
            return false
        }
    }

    // MARK: - Helper Methods

    private func buildEventNotes(for focusBlock: FocusBlock) -> String {
        var notes = "Focus Block\n\n"
        notes += "Activity: \(focusBlock.type.rawValue)\n"
        notes += "Duration: \(Int(focusBlock.duration / 60)) minutes\n"

        if focusBlock.wasStoppedEarly {
            let actualMinutes = Int((focusBlock.actualDuration ?? 0) / 60)
            notes += "Stopped early at \(actualMinutes) minutes\n"
        }

        notes += "Created by Circadian Optimizer"
        return notes
    }

    func removeFocusBlockFromCalendar(_ focusBlock: FocusBlock) -> Bool {
        // Check if user has enabled calendar sync
        guard PermissionManager.shared.calendarEnabled else {
            #if DEBUG
            AppLogger.debug("Calendar sync disabled by user", category: .calendar)
            #endif
            return true // Return true since deletion "succeeded" (no action needed)
        }

        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            return false
        }
        
        // With writeOnly access, we cannot delete existing events
        if authorizationStatus == .writeOnly {
            AppLogger.warning("Cannot delete calendar event - writeOnly access cannot remove existing events", category: .calendar)
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            // Event already deleted from calendar or not accessible - this is actually OK
            AppLogger.info("Calendar event already removed or not found: \(eventIdentifier)", category: .calendar)
            return true // Return true since the goal (remove from calendar) is achieved
        }

        do {
            try eventStore.remove(event, span: .thisEvent)
            AppLogger.success("Removed focus block '\(focusBlock.title)' from calendar", category: .calendar)
            return true
        } catch {
            ErrorHandler.handle(.calendarSyncFailed(error), category: .calendar)
            return false
        }
    }

    func hasCalendarConflict(startTime: Date, duration: TimeInterval, excludingEventId: String? = nil) -> Bool {
        // Check permission before fetching events
        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            #if DEBUG
            AppLogger.debug("Cannot check calendar conflicts - permission not granted", category: .calendar)
            #endif
            return false // No conflicts if we can't access calendar
        }
        
        // With writeOnly access, we cannot read existing events to check for conflicts
        if authorizationStatus == .writeOnly {
            AppLogger.warning("Cannot check calendar conflicts - writeOnly access cannot read existing events", category: .calendar)
            return false // Assume no conflicts since we can't check
        }

        let endTime = startTime.addingTimeInterval(duration)
        let predicate = eventStore.predicateForEvents(withStart: startTime, end: endTime, calendars: nil)
        let conflictingEvents = eventStore.events(matching: predicate)

        return conflictingEvents.contains { event in
            // Skip the event we're editing
            if let excludingEventId = excludingEventId, event.eventIdentifier == excludingEventId {
                return false
            }
            
            // Skip all-day events from conflict detection
            if event.isAllDay {
                return false
            }

            // Check for overlap
            guard let eventStart = event.startDate, let eventEnd = event.endDate else {
                AppLogger.warning("Calendar event missing start or end date", category: .calendar)
                return false
            }
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }

    func hasCalendarConflictExcluding(startTime: Date, duration: TimeInterval, excludingEventIds: Set<String>) -> Bool {
        // Check permission before fetching events
        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            #if DEBUG
            AppLogger.debug("Cannot check calendar conflicts - permission not granted", category: .calendar)
            #endif
            return false // No conflicts if we can't access calendar
        }
        
        // With writeOnly access, we cannot read existing events to check for conflicts
        if authorizationStatus == .writeOnly {
            AppLogger.warning("Cannot check calendar conflicts - writeOnly access cannot read existing events", category: .calendar)
            return false // Assume no conflicts since we can't check
        }

        let endTime = startTime.addingTimeInterval(duration)
        let predicate = eventStore.predicateForEvents(withStart: startTime, end: endTime, calendars: nil)
        let conflictingEvents = eventStore.events(matching: predicate)

        let hasConflict = conflictingEvents.contains { event in
            // Skip any events in our exclusion list (focus block events)
            if let eventId = event.eventIdentifier, excludingEventIds.contains(eventId) {
                return false
            }

            // Also check if event title starts with 🎯 (focus block indicator) as backup exclusion
            if let title = event.title, title.hasPrefix("🎯") {
                return false
            }

            // Skip all-day events from conflict detection
            if event.isAllDay {
                return false
            }

            // Check for overlap with non-focus-block events only
            guard let eventStart = event.startDate, let eventEnd = event.endDate else {
                AppLogger.warning("Calendar event missing start or end date: \(event.title ?? "Unknown")", category: .calendar)
                return false
            }

            let hasOverlap = max(startTime, eventStart) < min(endTime, eventEnd)

            return hasOverlap
        }

        if hasConflict {
            let actualConflicts = conflictingEvents.filter { event in
                // Don't count focus block events as conflicts
                if let eventId = event.eventIdentifier, excludingEventIds.contains(eventId) {
                    return false
                }
                if let title = event.title, title.hasPrefix("🎯") {
                    return false
                }
                return !event.isAllDay
            }
            AppLogger.warning("Calendar conflict detected for \(DateFormatterCache.shortTime.string(from: startTime))-\(DateFormatterCache.shortTime.string(from: endTime)) with \(actualConflicts.count) non-focus-block event(s)", category: .calendar)
        }

        return hasConflict
    }
    
    // MARK: - Error Handling
    
    private func handleCalendarError(_ error: CalendarIntegrationError) {
        // Post notification for UI to handle
        NotificationCenter.default.post(
            name: .calendarSyncError,
            object: nil,
            userInfo: ["error": error]
        )
        
        // Log additional context
        #if DEBUG
        AppLogger.debug("Calendar error details: \(error.localizedDescription)", category: .calendar)
        #endif
        if let recoverySuggestion = error.recoverySuggestion {
            #if DEBUG
            AppLogger.debug("Recovery suggestion: \(recoverySuggestion)", category: .calendar)
            #endif
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let calendarSyncError = Notification.Name("calendarSyncError")
}
