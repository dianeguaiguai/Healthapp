import Foundation
import EventKit

// MARK: - Calendar Integration Error Types

/// Comprehensive error types for calendar integration
enum CalendarIntegrationError: Error, LocalizedError {
    case permissionDenied
    case permissionRestricted
    case calendarDisabled
    case eventCreationFailed(underlyingError: Error)
    case eventUpdateFailed(underlyingError: Error)
    case eventDeletionFailed(underlyingError: Error)
    case eventNotFound
    case calendarNotFound
    case invalidEventData
    case networkUnavailable
    case quotaExceeded
    case unknown(underlyingError: Error)
    
    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Calendar access denied"
        case .permissionRestricted:
            return "Calendar access restricted"
        case .calendarDisabled:
            return "Calendar sync is disabled"
        case .eventCreationFailed(let error):
            return "Failed to create calendar event: \(error.localizedDescription)"
        case .eventUpdateFailed(let error):
            return "Failed to update calendar event: \(error.localizedDescription)"
        case .eventDeletionFailed(let error):
            return "Failed to delete calendar event: \(error.localizedDescription)"
        case .eventNotFound:
            return "Calendar event not found"
        case .calendarNotFound:
            return "Default calendar not found"
        case .invalidEventData:
            return "Invalid event data provided"
        case .networkUnavailable:
            return "Network unavailable for calendar sync"
        case .quotaExceeded:
            return "Calendar quota exceeded"
        case .unknown(let error):
            return "Unknown calendar error: \(error.localizedDescription)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .permissionDenied:
            return "Please grant calendar access in Settings > Privacy & Security > Calendars"
        case .permissionRestricted:
            return "Calendar access is restricted by device policies"
        case .calendarDisabled:
            return "Enable calendar sync in app settings"
        case .eventCreationFailed, .eventUpdateFailed, .eventDeletionFailed:
            return "Try again or check your calendar app"
        case .eventNotFound:
            return "The event may have been deleted from your calendar"
        case .calendarNotFound:
            return "Please set a default calendar in your calendar app"
        case .invalidEventData:
            return "Please check the focus block details"
        case .networkUnavailable:
            return "Check your internet connection"
        case .quotaExceeded:
            return "You have reached your calendar event limit"
        case .unknown:
            return "Please try again or contact support"
        }
    }
    
    var isRetryable: Bool {
        switch self {
        case .permissionDenied, .permissionRestricted, .calendarDisabled, .calendarNotFound:
            return false
        case .eventCreationFailed, .eventUpdateFailed, .eventDeletionFailed, .networkUnavailable, .unknown:
            return true
        case .eventNotFound, .invalidEventData, .quotaExceeded:
            return false
        }
    }
    
    var severity: ErrorSeverity {
        switch self {
        case .permissionDenied, .permissionRestricted, .calendarDisabled:
            return .warning
        case .eventCreationFailed, .eventUpdateFailed, .eventDeletionFailed:
            return .error
        case .eventNotFound, .calendarNotFound, .invalidEventData:
            return .warning
        case .networkUnavailable, .quotaExceeded:
            return .error
        case .unknown:
            return .error
        }
    }
}

enum ErrorSeverity {
    case warning
    case error
    case critical
}

// MARK: - Calendar Integration Result

enum CalendarIntegrationResult {
    case success(String?) // eventIdentifier
    case failure(CalendarIntegrationError)
    
    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
    
    var eventIdentifier: String? {
        if case .success(let identifier) = self { return identifier }
        return nil
    }
    
    var error: CalendarIntegrationError? {
        if case .failure(let error) = self { return error }
        return nil
    }
}

// MARK: - Calendar Integration Helper

struct CalendarIntegrationHelper {
    
    /// Enhanced calendar event creation with comprehensive error handling
    static func createEvent(
        for focusBlock: FocusBlock,
        eventStore: EKEventStore
    ) -> CalendarIntegrationResult {
        
        // 1. Check permissions
        let authStatus = EKEventStore.authorizationStatus(for: .event)
        switch authStatus {
        case .denied:
            return .failure(.permissionDenied)
        case .restricted:
            return .failure(.permissionRestricted)
        case .notDetermined:
            return .failure(.permissionDenied)
        case .fullAccess, .writeOnly:
            break
        @unknown default:
            return .failure(.unknown(underlyingError: NSError(domain: "CalendarManager", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unknown authorization status"])))
        }
        
        // 2. Check if calendar sync is enabled
        guard PermissionManager.shared.calendarEnabled else {
            return .failure(.calendarDisabled)
        }
        
        // 3. Validate event data
        guard !focusBlock.title.isEmpty,
              focusBlock.startTime < focusBlock.endTime else {
            return .failure(.invalidEventData)
        }
        
        // 4. Get default calendar
        guard let defaultCalendar = eventStore.defaultCalendarForNewEvents else {
            return .failure(.calendarNotFound)
        }
        
        // 5. Create event
        let event = EKEvent(eventStore: eventStore)
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.endTime
        event.notes = buildEventNotes(for: focusBlock)
        event.calendar = defaultCalendar
        
        // 6. Add reminder
        if let reminderOffset = focusBlock.reminderOffsetMinutes {
            let alarm = EKAlarm(relativeOffset: TimeInterval(-reminderOffset * 60))
            event.addAlarm(alarm)
        } else {
            // Default 5-minute reminder
            let alarm = EKAlarm(relativeOffset: -300)
            event.addAlarm(alarm)
        }
        
        // 7. Save event
        do {
            try eventStore.save(event, span: .thisEvent)
            AppLogger.success("Successfully created calendar event for focus block: \(focusBlock.title)", category: .calendar)
            return .success(event.eventIdentifier)
        } catch {
            let calendarError = mapEventKitError(error)
            AppLogger.error("Failed to create calendar event: \(calendarError.localizedDescription)", category: .calendar)
            return .failure(.eventCreationFailed(underlyingError: calendarError))
        }
    }
    
    /// Enhanced calendar event update with comprehensive error handling
    static func updateEvent(
        for focusBlock: FocusBlock,
        eventStore: EKEventStore
    ) -> CalendarIntegrationResult {
        
        // 1. Check permissions
        let authStatus = EKEventStore.authorizationStatus(for: .event)
        guard authStatus == .fullAccess || authStatus == .writeOnly else {
            return .failure(.permissionDenied)
        }
        
        // 2. Check if we have sufficient permissions for updates
        guard authStatus == .fullAccess else {
            return .failure(.permissionDenied) // writeOnly cannot update existing events
        }
        
        // 3. Get existing event
        guard let eventIdentifier = focusBlock.eventIdentifier,
              let event = eventStore.event(withIdentifier: eventIdentifier) else {
            return .failure(.eventNotFound)
        }
        
        // 4. Update event properties
        event.title = "🎯 \(focusBlock.title)"
        event.startDate = focusBlock.startTime
        event.endDate = focusBlock.endTime
        event.notes = buildEventNotes(for: focusBlock)
        
        // 5. Update reminder
        event.alarms?.forEach { event.removeAlarm($0) }
        if let reminderOffset = focusBlock.reminderOffsetMinutes {
            let alarm = EKAlarm(relativeOffset: TimeInterval(-reminderOffset * 60))
            event.addAlarm(alarm)
        } else {
            let alarm = EKAlarm(relativeOffset: -300)
            event.addAlarm(alarm)
        }
        
        // 6. Save updated event
        do {
            try eventStore.save(event, span: .thisEvent)
            AppLogger.success("Successfully updated calendar event for focus block: \(focusBlock.title)", category: .calendar)
            return .success(event.eventIdentifier)
        } catch {
            let calendarError = mapEventKitError(error)
            AppLogger.error("Failed to update calendar event: \(calendarError.localizedDescription)", category: .calendar)
            return .failure(.eventUpdateFailed(underlyingError: calendarError))
        }
    }
    
    /// Enhanced calendar event deletion with comprehensive error handling
    static func deleteEvent(
        withIdentifier eventIdentifier: String,
        eventStore: EKEventStore
    ) -> CalendarIntegrationResult {
        
        // 1. Check permissions
        let authStatus = EKEventStore.authorizationStatus(for: .event)
        guard authStatus == .fullAccess || authStatus == .writeOnly else {
            return .failure(.permissionDenied)
        }
        
        // 2. Check if we have sufficient permissions for deletion
        guard authStatus == .fullAccess else {
            return .failure(.permissionDenied) // writeOnly cannot delete existing events
        }
        
        // 3. Get existing event
        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            return .failure(.eventNotFound)
        }
        
        // 4. Delete event
        do {
            try eventStore.remove(event, span: .thisEvent)
            AppLogger.success("Successfully deleted calendar event: \(eventIdentifier)", category: .calendar)
            return .success(nil)
        } catch {
            let calendarError = mapEventKitError(error)
            AppLogger.error("Failed to delete calendar event: \(calendarError.localizedDescription)", category: .calendar)
            return .failure(.eventDeletionFailed(underlyingError: calendarError))
        }
    }
    
    // MARK: - Helper Methods
    
    private static func buildEventNotes(for focusBlock: FocusBlock) -> String {
        var notes = "Focus Block - \(focusBlock.tcmPhase)\n\n"
        notes += "Activity: \(focusBlock.type.rawValue)\n"
        notes += "Duration: \(Int(focusBlock.duration / 60)) minutes\n"
        notes += "Created by Circadian Optimizer"
        return notes
    }
    
    private static func mapEventKitError(_ error: Error) -> CalendarIntegrationError {
        if let eventKitError = error as? EKError {
            switch eventKitError.code {
            case .calendarIsImmutable, .calendarReadOnly:
                return .permissionRestricted
            case .eventNotMutable:
                return .eventNotFound
            default:
                return .unknown(underlyingError: error)
            }
        }
        return .unknown(underlyingError: error)
    }
}
