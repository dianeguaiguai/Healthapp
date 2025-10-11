import Foundation
import EventKit
import SwiftUI
import Combine

// MARK: - Calendar Manager
// Handles EventKit integration, calendar permissions, and focus block synchronization

class CalendarManager: ObservableObject {
    static let shared = CalendarManager()

    private let eventStore = EKEventStore()
    private let permissionManager = PermissionManager.shared

    @Published var todayEvents: [EKEvent] = []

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
                AppLogger.debug("[CALENDAR_LOAD] Permission status changed to: \(status.rawValue)", category: .calendar)
                if status == .fullAccess || status == .authorized {
                    AppLogger.info("[CALENDAR_LOAD] Loading events due to permission grant", category: .calendar)
                    self?.loadTodayEvents()
                } else {
                    AppLogger.debug("[CALENDAR_LOAD] Clearing events due to permission revoked", category: .calendar)
                    DispatchQueue.main.async {
                        self?.todayEvents = []
                    }
                }
            }
            .store(in: &cancellables)
    }

    private var cancellables = Set<AnyCancellable>()
    
    // Computed property that gets status from PermissionManager
    var authorizationStatus: EKAuthorizationStatus {
        return permissionManager.calendarStatus
    }

    func requestCalendarAccess() {
        AppLogger.info("Requesting calendar access. Current status: \(authorizationStatus.rawValue)", category: .calendar)
        AppLogger.debug("Status meanings: 0=notDetermined, 1=restricted, 2=denied, 3=authorized, 4=fullAccess", category: .calendar)
        
        // Delegate to PermissionManager for consistent permission handling
        permissionManager.requestCalendarPermission()
        
        // Load events if permission is already granted
        if authorizationStatus == .fullAccess || authorizationStatus == .authorized {
            loadTodayEvents()
        }
    }

    private func loadTodayEvents() {
        AppLogger.debug("[CALENDAR_LOAD] loadTodayEvents() called", category: .calendar)

        // Verify we have permission before attempting to fetch
        guard authorizationStatus == .fullAccess || authorizationStatus == .authorized else {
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

        AppLogger.debug("[CALENDAR_LOAD] Fetching events from \(startOfDay) to \(endOfDay)", category: .calendar)

        // Fetch events (permission already verified above)
        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        AppLogger.info("[CALENDAR_LOAD] Successfully loaded \(events.count) calendar events", category: .calendar)

        DispatchQueue.main.async {
            self.todayEvents = events
        }
    }

    /// Refresh today's calendar events (PUBLIC - called after focus block CRUD operations)
    /// This ensures conflict detection uses fresh calendar data
    func refreshTodayEvents() {
        AppLogger.debug("[CALENDAR_REFRESH] Refreshing today's events after focus block change", category: .calendar)
        loadTodayEvents()
    }

    /// Fetch tomorrow's events for planning mode
    /// Returns events for the next calendar day
    func fetchTomorrowEvents() -> [EKEvent] {
        AppLogger.debug("[CALENDAR_FETCH] Fetching tomorrow's events for planning", category: .calendar)

        // Verify we have permission before attempting to fetch
        guard authorizationStatus == .fullAccess || authorizationStatus == .authorized else {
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

        AppLogger.debug("[CALENDAR_FETCH] Fetching tomorrow's events from \(startOfTomorrow) to \(endOfTomorrow)", category: .calendar)

        let predicate = eventStore.predicateForEvents(withStart: startOfTomorrow, end: endOfTomorrow, calendars: nil)
        let events = eventStore.events(matching: predicate)

        AppLogger.info("[CALENDAR_FETCH] Successfully fetched \(events.count) events for tomorrow", category: .calendar)

        return events
    }

    // MARK: - Focus Block Calendar Sync

    func addFocusBlockToCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> String? {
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

    func updateFocusBlockInCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            AppLogger.warning("Calendar update failed - No event identifier or insufficient permissions", category: .calendar)
            AppLogger.debug("Event identifier: \(focusBlock.eventIdentifier ?? "nil")", category: .calendar)
            AppLogger.debug("Authorization status: \(authorizationStatus.rawValue)", category: .calendar)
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
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"

        AppLogger.debug("Updating calendar event:", category: .calendar)
        AppLogger.debug("Event identifier: \(eventIdentifier)", category: .calendar)
        AppLogger.debug("Original end time: \(focusBlock.endTime)", category: .calendar)
        AppLogger.debug("Actual end time: \(focusBlock.actualEndTime)", category: .calendar)
        AppLogger.debug("Was stopped early: \(focusBlock.wasStoppedEarly)", category: .calendar)
        AppLogger.debug("Actual duration: \(focusBlock.actualDuration ?? 0)", category: .calendar)
        AppLogger.debug("Calendar event original end: \(originalEndDate)", category: .calendar)
        AppLogger.debug("Calendar event new end: \(event.endDate)", category: .calendar)

        do {
            try eventStore.save(event, span: .thisEvent)
            AppLogger.success("Successfully updated focus block '\(focusBlock.title)' in calendar", category: .calendar)
            AppLogger.debug("Event saved with new end time: \(event.endDate)", category: .calendar)
            return true
        } catch {
            ErrorHandler.handle(.calendarSyncFailed(error), category: .calendar)
            return false
        }
    }

    func removeFocusBlockFromCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        // Check if user has enabled calendar sync
        guard PermissionManager.shared.calendarEnabled else {
            AppLogger.debug("Calendar sync disabled by user", category: .calendar)
            return true // Return true since deletion "succeeded" (no action needed)
        }

        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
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
        guard authorizationStatus == .fullAccess || authorizationStatus == .authorized else {
            AppLogger.debug("Cannot check calendar conflicts - permission not granted", category: .calendar)
            return false // No conflicts if we can't access calendar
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
        guard authorizationStatus == .fullAccess || authorizationStatus == .authorized else {
            AppLogger.debug("Cannot check calendar conflicts - permission not granted", category: .calendar)
            return false // No conflicts if we can't access calendar
        }

        let endTime = startTime.addingTimeInterval(duration)
        let predicate = eventStore.predicateForEvents(withStart: startTime, end: endTime, calendars: nil)
        let conflictingEvents = eventStore.events(matching: predicate)

        // Enhanced logging for debugging
        AppLogger.debug("Checking calendar conflicts for \(DateFormatterCache.shortTime.string(from: startTime))-\(DateFormatterCache.shortTime.string(from: endTime))", category: .calendar)
        AppLogger.debug("Found \(conflictingEvents.count) potential conflicting events, excluding \(excludingEventIds.count) focus block events", category: .calendar)
        
        // Log excluded events for debugging
        if !excludingEventIds.isEmpty {
            AppLogger.debug("Excluding focus block events: \(excludingEventIds.joined(separator: ", "))", category: .calendar)
        }

        let hasConflict = conflictingEvents.contains { event in
            // Skip any events in our exclusion list (focus block events)
            if let eventId = event.eventIdentifier, excludingEventIds.contains(eventId) {
                AppLogger.debug("Skipping excluded focus block event: \(event.title ?? "Unknown")", category: .calendar)
                return false
            }
            
            // Skip all-day events from conflict detection
            if event.isAllDay {
                AppLogger.debug("Skipping all-day event: \(event.title ?? "Unknown")", category: .calendar)
                return false
            }

            // Check for overlap with non-focus-block events only
            guard let eventStart = event.startDate, let eventEnd = event.endDate else {
                AppLogger.warning("Calendar event missing start or end date: \(event.title ?? "Unknown")", category: .calendar)
                return false
            }
            
            let hasOverlap = max(startTime, eventStart) < min(endTime, eventEnd)
            if hasOverlap {
                AppLogger.warning("Found calendar conflict with event: \(event.title ?? "Unknown") at \(DateFormatterCache.shortTime.string(from: eventStart))-\(DateFormatterCache.shortTime.string(from: eventEnd))", category: .calendar)
            }
            
            return hasOverlap
        }
        
        if hasConflict {
            let actualConflicts = conflictingEvents.filter { event in
                guard let eventId = event.eventIdentifier else { return true }
                return !excludingEventIds.contains(eventId) && !event.isAllDay
            }
            AppLogger.warning("Calendar conflict detected for \(DateFormatterCache.shortTime.string(from: startTime))-\(DateFormatterCache.shortTime.string(from: endTime)) with \(actualConflicts.count) event(s)", category: .calendar)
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
        AppLogger.debug("Calendar error details: \(error.localizedDescription)", category: .calendar)
        if let recoverySuggestion = error.recoverySuggestion {
            AppLogger.debug("Recovery suggestion: \(recoverySuggestion)", category: .calendar)
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let calendarSyncError = Notification.Name("calendarSyncError")
}
