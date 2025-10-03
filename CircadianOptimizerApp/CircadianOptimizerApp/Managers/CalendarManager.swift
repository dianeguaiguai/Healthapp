import Foundation
import EventKit
import SwiftUI

// MARK: - Calendar Manager
// Handles EventKit integration, calendar permissions, and focus block synchronization

class CalendarManager: ObservableObject {
    private let eventStore = EKEventStore()

    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined
    @Published var todayEvents: [EKEvent] = []

    init() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        print("📅 Initial calendar authorization status: \(authorizationStatus.rawValue)")
        print("📅 Status meanings: 0=notDetermined, 1=restricted, 2=denied, 3=authorized, 4=fullAccess")
    }

    func requestCalendarAccess() {
        if #available(iOS 17.0, *) {
            eventStore.requestFullAccessToEvents { [weak self] granted, error in
                DispatchQueue.main.async {
                    self?.authorizationStatus = granted ? .fullAccess : .denied
                    if granted {
                        self?.loadTodayEvents()
                    }
                }
            }
        } else {
            eventStore.requestAccess(to: .event) { [weak self] granted, error in
                DispatchQueue.main.async {
                    self?.authorizationStatus = granted ? .authorized : .denied
                    if granted {
                        self?.loadTodayEvents()
                    }
                }
            }
        }
    }

    private func loadTodayEvents() {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

        let predicate = eventStore.predicateForEvents(withStart: startOfDay, end: endOfDay, calendars: nil)
        let events = eventStore.events(matching: predicate)

        DispatchQueue.main.async {
            self.todayEvents = events
        }
    }

    // MARK: - Focus Block Calendar Sync

    func addFocusBlockToCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> String? {
        // Check if user has enabled calendar sync
        guard UserDefaults.standard.bool(forKey: "calendarSyncEnabled") else {
            print("📅 Calendar sync disabled by user")
            return nil
        }

        guard authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            print("📅 Calendar access not authorized")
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
            print("📅 Added focus block '\(focusBlock.title)' to calendar")
            return event.eventIdentifier
        } catch {
            print("📅 Error adding focus block to calendar: \(error)")
            return nil
        }
    }

    func updateFocusBlockInCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            print("📅 Calendar update failed - No event identifier or insufficient permissions")
            print("📅 - Event identifier: \(focusBlock.eventIdentifier ?? "nil")")
            print("📅 - Authorization status: \(authorizationStatus.rawValue)")
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            print("📅 Could not find calendar event with identifier: \(eventIdentifier)")
            return false
        }

        let originalEndDate = event.endDate
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.actualEndTime
        event.notes = "Focus Block - \(focusBlock.tcmPhase)\n\nCreated by Circadian Optimizer"

        print("📅 Updating calendar event:")
        print("📅 - Event identifier: \(eventIdentifier)")
        print("📅 - Original end time: \(focusBlock.endTime)")
        print("📅 - Actual end time: \(focusBlock.actualEndTime)")
        print("📅 - Was stopped early: \(focusBlock.wasStoppedEarly)")
        print("📅 - Actual duration: \(focusBlock.actualDuration ?? 0)")
        print("📅 - Calendar event original end: \(originalEndDate)")
        print("📅 - Calendar event new end: \(event.endDate)")

        do {
            try eventStore.save(event, span: .thisEvent)
            print("📅 Successfully updated focus block '\(focusBlock.title)' in calendar")
            print("📅 - Event saved with new end time: \(event.endDate)")
            return true
        } catch {
            print("📅 Error updating focus block in calendar: \(error)")
            print("📅 - Error details: \(error.localizedDescription)")
            return false
        }
    }

    func removeFocusBlockFromCalendar(_ focusBlock: FocusBlockManager.FocusBlock) -> Bool {
        // Check if user has enabled calendar sync
        guard UserDefaults.standard.bool(forKey: "calendarSyncEnabled") else {
            print("📅 Calendar sync disabled by user")
            return true // Return true since deletion "succeeded" (no action needed)
        }

        guard let eventIdentifier = focusBlock.eventIdentifier,
              authorizationStatus == .fullAccess || authorizationStatus == .writeOnly else {
            return false
        }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            print("📅 Could not find calendar event with identifier: \(eventIdentifier)")
            return false
        }

        do {
            try eventStore.remove(event, span: .thisEvent)
            print("📅 Removed focus block '\(focusBlock.title)' from calendar")
            return true
        } catch {
            print("📅 Error removing focus block from calendar: \(error)")
            return false
        }
    }

    func hasCalendarConflict(startTime: Date, duration: TimeInterval, excludingEventId: String? = nil) -> Bool {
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
            let eventStart = event.startDate!
            let eventEnd = event.endDate!
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }

    func hasCalendarConflictExcluding(startTime: Date, duration: TimeInterval, excludingEventIds: Set<String>) -> Bool {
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
            let eventStart = event.startDate!
            let eventEnd = event.endDate!
            return max(startTime, eventStart) < min(endTime, eventEnd)
        }
    }
}
