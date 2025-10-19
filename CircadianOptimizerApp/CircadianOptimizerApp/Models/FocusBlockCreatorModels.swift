import SwiftUI
import EventKit

// MARK: - Configuration & Models

struct SmartFocusBlockCreatorConfig {
    let preselectedType: FocusBlockManager.FocusBlockType?
    let preferredStartTime: Date?
    let source: CreationSource
    let context: CreationContext
    let flow: CreationFlow

    enum CreationSource {
        case user
        case suggestion(SuggestedFocusBlock)
        case energyClock(hour: Int)
    }

    enum CreationContext {
        case noActiveBlock
        case hasActiveBlock(FocusBlockManager.FocusBlock)
        case hasConflicts([EKEvent])
        case planningMode
        case quickCreate

        // Custom Equatable implementation
        static func == (lhs: CreationContext, rhs: CreationContext) -> Bool {
            switch (lhs, rhs) {
            case (.noActiveBlock, .noActiveBlock),
                 (.planningMode, .planningMode),
                 (.quickCreate, .quickCreate):
                return true
            case (.hasActiveBlock(let lhsBlock), .hasActiveBlock(let rhsBlock)):
                return lhsBlock.id == rhsBlock.id
            case (.hasConflicts(let lhsEvents), .hasConflicts(let rhsEvents)):
                return lhsEvents.count == rhsEvents.count &&
                       lhsEvents.map(\.eventIdentifier) == rhsEvents.map(\.eventIdentifier)
            default:
                return false
            }
        }
    }

    enum CreationFlow {
        case adaptiveInterface  // "Suggest My Next Focus"
        case findTime          // "Find Time for My Activity"
    }

    static let `default` = SmartFocusBlockCreatorConfig(
        preselectedType: nil,
        preferredStartTime: nil,
        source: .user,
        context: .noActiveBlock,
        flow: .adaptiveInterface
    )
}

struct TimeRecommendation: Identifiable, Equatable {
    let id = UUID()
    let startTime: Date
    let score: Double
    let energyLevel: String
    let reason: RecommendationReason
    let conflict: ConflictEvaluation
    let alternativeSlots: [AlternativeSlot]
    let contextLabel: String? // "After Session Ends", "Tomorrow Morning", "Next Available", etc.

    struct RecommendationReason {
        let summary: String
        let details: [String]
    }

    struct AlternativeSlot: Identifiable {
        let id = UUID()
        let label: String
        let startTime: Date
        let score: Double
    }
}

extension TimeRecommendation {
    static func == (lhs: TimeRecommendation, rhs: TimeRecommendation) -> Bool {
        lhs.id == rhs.id
    }
}

struct ConflictEvaluation: Equatable {
    let hasFocusBlockConflict: Bool
    let hasCalendarConflict: Bool

    var isBlocking: Bool { hasFocusBlockConflict || hasCalendarConflict }

    var description: String {
        switch (hasFocusBlockConflict, hasCalendarConflict) {
        case (false, false):
            return "No conflicts"
        case (true, false):
            return "Overlaps an existing focus block"
        case (false, true):
            return "Conflicts with a calendar event"
        case (true, true):
            return "Conflicts with schedule and calendar"
        }
    }
}

// MARK: - Smart Suggestion Models

struct SmartSuggestion: Identifiable, Equatable {
    let id = UUID()
    let activity: FocusBlockManager.FocusBlockType
    let energyScore: Double // 0-100
    let timeScore: Double   // 0-100
    let confidence: Double  // 0-100
    let startTime: Date
    let duration: TimeInterval
    let reason: String
    let detailedReasons: [String] // Rich details like Find Time view
    let action: SuggestionAction
    let isQuickAction: Bool
    let isActiveBlock: Bool

    enum SuggestionAction {
        case startNow
        case startAtTime(Date)
        case scheduleAfter(Date)
        case scheduleBefore(Date)
        case complete
        case schedule
    }

    var overallScore: Double {
        return (energyScore * 0.6) + (timeScore * 0.4)
    }

    var energyLevel: String {
        switch energyScore {
        case 90...100: return "Excellent"
        case 80..<90: return "Very Good"
        case 70..<80: return "Good"
        case 60..<70: return "Fair"
        default: return "Poor"
        }
    }

    static func == (lhs: SmartSuggestion, rhs: SmartSuggestion) -> Bool {
        lhs.id == rhs.id
    }
}
