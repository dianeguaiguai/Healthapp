import Foundation
import EventKit

// MARK: - Focus Block Validation

/// Validation errors for focus block operations
enum FocusBlockValidationError: Error, LocalizedError {
    case overlappingBlocks
    case pastTimeSlot
    case invalidDuration(minimum: Int, maximum: Int)
    case emptyTitle
    case calendarSyncFailed(String)
    case maximumBlocksReached(limit: Int)
    
    var errorDescription: String? {
        switch self {
        case .overlappingBlocks:
            return "This time slot conflicts with an existing focus block"
        case .pastTimeSlot:
            return "Cannot schedule focus blocks in the past"
        case .invalidDuration(let minimum, let maximum):
            return "Duration must be between \(minimum) and \(maximum) minutes"
        case .emptyTitle:
            return "Focus block title cannot be empty"
        case .calendarSyncFailed(let reason):
            return "Failed to sync with calendar: \(reason)"
        case .maximumBlocksReached(let limit):
            return "Maximum of \(limit) focus blocks per day reached"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .overlappingBlocks:
            return "Choose a different time slot or modify the existing block"
        case .pastTimeSlot:
            return "Select a future time for your focus block"
        case .invalidDuration:
            return "Adjust the duration to be within the allowed range"
        case .emptyTitle:
            return "Enter a descriptive title for your focus block"
        case .calendarSyncFailed:
            return "Check your calendar permissions and try again"
        case .maximumBlocksReached:
            return "Complete or remove existing blocks to create new ones"
        }
    }
}

/// Validation result for focus block operations
enum FocusBlockValidationResult {
    case valid
    case invalid(FocusBlockValidationError)
}

/// Focus block validation engine
struct FocusBlockValidator {
    
    // MARK: - Configuration
    
    static let minimumDurationMinutes = 15
    static let maximumDurationMinutes = 240 // 4 hours
    static let maximumBlocksPerDay = 50
    static let minimumTimeAdvanceMinutes = -1 // Allow up to 1 minute in the past
    
    // MARK: - Validation Methods
    
    /// Validate a focus block before adding it
    static func validateFocusBlock(
        _ block: FocusBlock,
        existingBlocks: [FocusBlock],
        calendarManager: CalendarManager? = nil
    ) -> FocusBlockValidationResult {
        
        // 1. Validate title
        if block.title.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
            return .invalid(.emptyTitle)
        }
        
        // 2. Validate duration
        let durationMinutes = Int(block.duration / 60)
        if durationMinutes < minimumDurationMinutes || durationMinutes > maximumDurationMinutes {
            return .invalid(.invalidDuration(minimum: minimumDurationMinutes, maximum: maximumDurationMinutes))
        }
        
        // 3. Validate time slot (not in the past)
        let now = Date()
        let minimumStartTime = now.addingTimeInterval(TimeInterval(minimumTimeAdvanceMinutes * 60))
        if block.startTime < minimumStartTime {
            return .invalid(.pastTimeSlot)
        }
        
        // 4. Validate no overlapping blocks
        let blockEndTime = block.startTime.addingTimeInterval(block.duration)
        let hasOverlap = existingBlocks.contains { existingBlock in
            // Skip completed blocks (they don't occupy time slots anymore)
            guard existingBlock.status != .completed else { return false }
            
            // Use actualEndTime for blocks that were stopped early, otherwise use planned end time
            let existingEndTime = existingBlock.actualEndTime
            
            // Check if blocks overlap
            return (block.startTime < existingEndTime && blockEndTime > existingBlock.startTime)
        }
        
        if hasOverlap {
            return .invalid(.overlappingBlocks)
        }
        
        // 5. Validate daily block limit
        let calendar = Calendar.current
        let blockDate = calendar.startOfDay(for: block.startTime)
        let blocksOnSameDay = existingBlocks.filter { existingBlock in
            calendar.isDate(existingBlock.startTime, inSameDayAs: blockDate)
        }
        
        if blocksOnSameDay.count >= maximumBlocksPerDay {
            return .invalid(.maximumBlocksReached(limit: maximumBlocksPerDay))
        }
        
        // 6. Validate calendar conflicts (if calendar manager available)
        if let calendarManager = calendarManager {
            let hasCalendarConflict = calendarManager.todayEvents.contains { event in
                !event.isAllDay && event.startDate < blockEndTime && event.endDate > block.startTime
            }
            
            if hasCalendarConflict {
                // This is a warning, not an error - user can still proceed
                AppLogger.warning("Focus block conflicts with calendar event", category: .focusBlock)
            }
        }
        
        return .valid
    }
    
    /// Validate calendar sync operation (checks permissions and settings only)
    static func validateCalendarSync(
        block: FocusBlock,
        calendarManager: CalendarManager
    ) -> FocusBlockValidationResult {

        // Only validate calendar permissions and settings, don't create the event yet
        // Event creation will happen in FocusBlockManager.addFocusBlock()

        // Enhanced logging for debugging calendar sync issues
        let calendarEnabled = PermissionManager.shared.calendarEnabled
        let authStatus = calendarManager.authorizationStatus
        let isAuthorized = PermissionManager.shared.isCalendarAuthorized

        AppLogger.info("[CALENDAR_VALIDATION] Block: \(block.title), Enabled: \(calendarEnabled), AuthStatus: \(authStatus.rawValue), IsAuthorized: \(isAuthorized)", category: .focusBlock)

        // Check if calendar sync is enabled
        guard calendarEnabled else {
            AppLogger.warning("[CALENDAR_VALIDATION] Calendar sync is disabled in permissions", category: .focusBlock)
            return .invalid(.calendarSyncFailed("Calendar sync is disabled"))
        }

        // Check calendar permissions
        guard authStatus == .fullAccess || authStatus == .writeOnly else {
            AppLogger.warning("[CALENDAR_VALIDATION] Calendar access not granted. Status: \(authStatus.rawValue)", category: .focusBlock)
            return .invalid(.calendarSyncFailed("Calendar access not granted"))
        }

        AppLogger.success("[CALENDAR_VALIDATION] Calendar sync validation passed for focus block: \(block.title)", category: .focusBlock)
        return .valid
    }
    
    /// Get validation summary for UI display
    static func getValidationSummary(for result: FocusBlockValidationResult) -> (title: String, message: String, isError: Bool) {
        switch result {
        case .valid:
            return (title: "Valid", message: "Focus block is ready to be created", isError: false)
        case .invalid(let error):
            return (
                title: "Validation Error",
                message: error.errorDescription ?? "Unknown validation error",
                isError: true
            )
        }
    }
}
