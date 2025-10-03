import SwiftUI
import Foundation

// MARK: - Schedule Models

// Suggestion status for focus block recommendations
enum SuggestionStatus {
    case available
    case scheduled
    case finished        // scheduled block that has finished
    case notAvailable    // conflicts or currently occupied by something else
    case finishedUnscheduled // past suggestion that was never scheduled
}

// Activity types for focus blocks and scheduling
enum ActivityType {
    case deepWork        // Cognitive challenges, creative work, important decisions
    case creative        // Creative work, artistic activities
    case administrative  // Email, planning, organizational tasks
    case physical        // Exercise, movement, sports activities
    case social          // Meetings, collaboration, family time
    case learning        // Skill practice, study, knowledge consolidation
    case recovery        // NSDR, meditation, light activities
    case meal            // Eating periods

    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .administrative: return "folder.fill"
        case .physical: return "figure.run"
        case .social: return "person.3.fill"
        case .learning: return "book.fill"
        case .recovery: return "bed.double.fill"
        case .meal: return "fork.knife"
        }
    }

    var optimalEnergyLevel: String {
        switch self {
        case .deepWork, .learning: return "High"
        case .creative, .social: return "Medium-High"
        case .administrative: return "Medium"
        case .physical: return "Medium-High"
        case .recovery, .meal: return "Low"
        }
    }
}

// Suggested focus block with timing and energy information
struct SuggestedFocusBlock {
    let id: UUID
    let title: String
    let startTime: Date
    let duration: TimeInterval
    let tcmPhase: String
    let reason: String
    let status: SuggestionStatus
    let activityType: ActivityType
}

// Schedule item (can be calendar event or focus block)
struct ScheduleItem {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let type: ScheduleItemType
    let icon: String
    let isActive: Bool
}

enum ScheduleItemType {
    case calendarEvent
    case focusBlock
}

// Schedule conflict with suggested resolutions
struct ScheduleConflict {
    let id: UUID
    let type: ConflictType
    let severity: ConflictSeverity
    let items: [ScheduleItem]
    let suggestion: String
    let actions: [ConflictAction]
}

enum ConflictType {
    case timeOverlap
    case energyMismatch
    case focusFragmentation

    var icon: String {
        switch self {
        case .timeOverlap: return "exclamationmark.triangle.fill"
        case .energyMismatch: return "battery.25"
        case .focusFragmentation: return "shuffle"
        }
    }

    var title: String {
        switch self {
        case .timeOverlap: return "Schedule Conflict"
        case .energyMismatch: return "Energy Mismatch"
        case .focusFragmentation: return "Too Many Switches"
        }
    }
}

enum ConflictSeverity {
    case low, medium, high

    var color: Color {
        switch self {
        case .low: return .blue
        case .medium: return .orange
        case .high: return .red
        }
    }
}

struct ConflictAction {
    let id: UUID
    let title: String
    let type: ConflictActionType
    let impact: Double // -100 to 100 (energy benefit)
}

enum ConflictActionType {
    case reschedule(item: ScheduleItem)
    case changeType
    case ignore
}
