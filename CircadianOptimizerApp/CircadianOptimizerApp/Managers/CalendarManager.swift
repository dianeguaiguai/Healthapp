import Foundation
import EventKit
import SwiftUI
import Combine

// MARK: - Calendar Manager
// Handles EventKit integration, calendar permissions, and focus block synchronization

class CalendarManager: ObservableObject {
    private let eventStore = EKEventStore()
    private let permissionManager = PermissionManager.shared

    @Published var todayEvents: [EKEvent] = []

    init() {
        // Use PermissionManager as the single source of truth for calendar status
        // No need to maintain separate authorizationStatus
        
        // Load events if permission is already granted
        if authorizationStatus == .fullAccess || authorizationStatus == .authorized {
            loadTodayEvents()
        }
        
        // Observe permission changes to reload events when permission is granted
        permissionManager.$calendarStatus
            .sink { [weak self] status in
                if status == .fullAccess || status == .authorized {
                    self?.loadTodayEvents()
                } else {
                    self?.todayEvents = []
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
        // Verify we have permission before attempting to fetch
        guard authorizationStatus == .fullAccess || authorizationStatus == .authorized else {
            AppLogger.warning("Cannot load calendar events - permission not granted (status: \(authorizationStatus.rawValue))", category: .calendar)
            DispatchQueue.main.async {
                self.todayEvents = []
            }
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            AppLogger.error("Failed to calculate end of day", category: .calendar)
            return
        }

        // Fetch events (permission already verified above)
        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        AppLogger.info("Loaded \(events.count) calendar events for today", category: .calendar)

        DispatchQueue.main.async {
            self.todayEvents = events
        }
    }

    // MARK: - Focus Block Calendar Sync

    func addFocusBlockToCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> String? {
        // Check if user has enabled calendar sync
        guard PermissionManager.shared.calendarEnabled else {
            AppLogger.debug("Calendar sync disabled by user", category: .calendar)
            return nil
        }

        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            AppLogger.warning("Calendar access not authorized", category: .calendar)
            return nil
        }

        let event = EKEvent(eventStore: eventStore)
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.endTime
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"
        event.calendar = eventStore.defaultCalendarForNewEvents

        // Add alert 5 minutes before
        let alarm = EKAlarm(relativeOffset: -300) // 5 minutes
        event.addAlarm(alarm)

        do {
            try eventStore.save(event, span: .thisEvent)
            AppLogger.success("Added focus block '\(focusBlock.title)' to calendar", category: .calendar)
            return event.eventIdentifier
        } catch {
            ErrorHandler.handle(.calendarSyncFailed(error), category: .calendar)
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

        return conflictingEvents.contains { event in
            // Skip any events in our exclusion list (focus block events)
            if let eventId = event.eventIdentifier, excludingEventIds.contains(eventId) {
                return false
            }
            
            // Skip all-day events from conflict detection
            if event.isAllDay {
                return false
            }

            // Check for overlap with non-focus-block events only
            guard let eventStart = event.startDate, let eventEnd = event.endDate else {
                AppLogger.warning("Calendar event missing start or end date", category: .calendar)
                return false
            }
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }
}
