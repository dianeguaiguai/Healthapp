import Foundation
import EventKit

// MARK: - Conflict Resolution Models

struct ConflictResolutionSuggestion: Identifiable {
    let id = UUID()
    let title: String
    let description: String
    let impact: Int // 0-100, higher is better
    let action: ConflictResolutionAction
    let newStartTime: Date?
    let newEndTime: Date?
    
    enum ConflictResolutionAction {
        case scheduleAfter
        case scheduleBefore
        case postpone(minutes: Int)
        case cancelAndReschedule
        case adjustDuration(minutes: Int)
    }
}

struct ConflictResolutionResult {
    let hasConflicts: Bool
    let suggestions: [ConflictResolutionSuggestion]
    let conflictingEvents: [EKEvent]
    let conflictingBlocks: [FocusBlockManager.FocusBlock]
}

// MARK: - Conflict Resolution Engine

struct ConflictResolutionEngine {
    
    /// Analyzes conflicts and generates actionable suggestions
    static func analyzeConflicts(
        startTime: Date,
        duration: TimeInterval,
        conflictingBlocks: [FocusBlockManager.FocusBlock],
        conflictingEvents: [EKEvent],
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager
    ) -> ConflictResolutionResult {
        
        var suggestions: [ConflictResolutionSuggestion] = []
        
        // Analyze focus block conflicts
        for block in conflictingBlocks {
            let blockSuggestions = generateBlockConflictSuggestions(
                startTime: startTime,
                duration: duration,
                conflictingBlock: block
            )
            suggestions.append(contentsOf: blockSuggestions)
        }
        
        // Analyze calendar event conflicts
        for event in conflictingEvents {
            let eventSuggestions = generateEventConflictSuggestions(
                startTime: startTime,
                duration: duration,
                conflictingEvent: event
            )
            suggestions.append(contentsOf: eventSuggestions)
        }
        
        // Sort suggestions by impact (highest first)
        suggestions.sort { $0.impact > $1.impact }
        
        // Limit to top 5 suggestions
        let topSuggestions = Array(suggestions.prefix(5))
        
        return ConflictResolutionResult(
            hasConflicts: !conflictingBlocks.isEmpty || !conflictingEvents.isEmpty,
            suggestions: topSuggestions,
            conflictingEvents: conflictingEvents,
            conflictingBlocks: conflictingBlocks
        )
    }
    
    // MARK: - Private Methods
    
    private static func generateBlockConflictSuggestions(
        startTime: Date,
        duration: TimeInterval,
        conflictingBlock: FocusBlockManager.FocusBlock
    ) -> [ConflictResolutionSuggestion] {
        var suggestions: [ConflictResolutionSuggestion] = []
        
        let endTime = startTime.addingTimeInterval(duration)
        let blockEndTime = conflictingBlock.actualEndTime
        
        // Suggestion 1: Schedule after the conflicting block
        if blockEndTime < Date().addingTimeInterval(24 * 60 * 60) { // Only if within 24 hours
            let newStartTime = blockEndTime.addingTimeInterval(5 * 60) // 5 minutes buffer
            let newEndTime = newStartTime.addingTimeInterval(duration)
            
            suggestions.append(ConflictResolutionSuggestion(
                title: "Schedule After '\(conflictingBlock.title)'",
                description: "Start at \(DateFormatterCache.shortTime.string(from: newStartTime))",
                impact: 90,
                action: .scheduleAfter,
                newStartTime: newStartTime,
                newEndTime: newEndTime
            ))
        }
        
        // Suggestion 2: Schedule before the conflicting block
        let blockStartTime = conflictingBlock.startTime
        if blockStartTime > Date().addingTimeInterval(30 * 60) { // Only if at least 30 minutes from now
            let newEndTime = blockStartTime.addingTimeInterval(-5 * 60) // 5 minutes buffer
            let newStartTime = newEndTime.addingTimeInterval(-duration)
            
            if newStartTime > Date() {
                suggestions.append(ConflictResolutionSuggestion(
                    title: "Schedule Before '\(conflictingBlock.title)'",
                    description: "Start at \(DateFormatterCache.shortTime.string(from: newStartTime))",
                    impact: 85,
                    action: .scheduleBefore,
                    newStartTime: newStartTime,
                    newEndTime: newEndTime
                ))
            }
        }
        
        // Suggestion 3: Postpone by 30 minutes
        let postponedStartTime = startTime.addingTimeInterval(30 * 60)
        let postponedEndTime = postponedStartTime.addingTimeInterval(duration)
        
        suggestions.append(ConflictResolutionSuggestion(
            title: "Postpone 30 Minutes",
            description: "Start at \(DateFormatterCache.shortTime.string(from: postponedStartTime))",
            impact: 50,
            action: .postpone(minutes: 30),
            newStartTime: postponedStartTime,
            newEndTime: postponedEndTime
        ))
        
        // Suggestion 4: Cancel and reschedule
        suggestions.append(ConflictResolutionSuggestion(
            title: "Cancel and Reschedule",
            description: "Find a better time slot",
            impact: 30,
            action: .cancelAndReschedule,
            newStartTime: nil,
            newEndTime: nil
        ))
        
        return suggestions
    }
    
    private static func generateEventConflictSuggestions(
        startTime: Date,
        duration: TimeInterval,
        conflictingEvent: EKEvent
    ) -> [ConflictResolutionSuggestion] {
        var suggestions: [ConflictResolutionSuggestion] = []
        
        let endTime = startTime.addingTimeInterval(duration)
        guard let eventStart = conflictingEvent.startDate,
              let eventEnd = conflictingEvent.endDate else {
            return suggestions
        }
        
        let eventTitle = conflictingEvent.title ?? "Unknown Event"
        
        // Suggestion 1: Schedule after the conflicting event
        let newStartTime = eventEnd.addingTimeInterval(5 * 60) // 5 minutes buffer
        let newEndTime = newStartTime.addingTimeInterval(duration)
        
        suggestions.append(ConflictResolutionSuggestion(
            title: "Schedule After '\(eventTitle)'",
            description: "Start at \(DateFormatterCache.shortTime.string(from: newStartTime))",
            impact: 90,
            action: .scheduleAfter,
            newStartTime: newStartTime,
            newEndTime: newEndTime
        ))
        
        // Suggestion 2: Schedule before the conflicting event
        if eventStart > Date().addingTimeInterval(30 * 60) { // Only if at least 30 minutes from now
            let newEndTime = eventStart.addingTimeInterval(-5 * 60) // 5 minutes buffer
            let newStartTime = newEndTime.addingTimeInterval(-duration)
            
            if newStartTime > Date() {
                suggestions.append(ConflictResolutionSuggestion(
                    title: "Schedule Before '\(eventTitle)'",
                    description: "Start at \(DateFormatterCache.shortTime.string(from: newStartTime))",
                    impact: 85,
                    action: .scheduleBefore,
                    newStartTime: newStartTime,
                    newEndTime: newEndTime
                ))
            }
        }
        
        // Suggestion 3: Postpone by 30 minutes
        let postponedStartTime = startTime.addingTimeInterval(30 * 60)
        let postponedEndTime = postponedStartTime.addingTimeInterval(duration)
        
        suggestions.append(ConflictResolutionSuggestion(
            title: "Postpone 30 Minutes",
            description: "Start at \(DateFormatterCache.shortTime.string(from: postponedStartTime))",
            impact: 50,
            action: .postpone(minutes: 30),
            newStartTime: postponedStartTime,
            newEndTime: postponedEndTime
        ))
        
        return suggestions
    }
}

// MARK: - Extensions

extension ConflictResolutionSuggestion {
    var impactColor: String {
        switch impact {
        case 80...100:
            return "High"
        case 60...79:
            return "Medium"
        case 40...59:
            return "Low"
        default:
            return "Very Low"
        }
    }
    
    var impactIcon: String {
        switch impact {
        case 80...100:
            return "✅"
        case 60...79:
            return "⚠️"
        case 40...59:
            return "🔄"
        default:
            return "❌"
        }
    }
}