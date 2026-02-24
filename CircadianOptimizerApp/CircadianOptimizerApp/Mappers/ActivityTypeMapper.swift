import Foundation

// MARK: - Activity Type Mapper
/// Maps between FocusBlockType and ActivityType for energy scoring
/// Extracted from SmartFocusBlockCreator.swift for reusability

enum ActivityTypeMapper {
    /// Convert FocusBlockType to ActivityType for energy calculations
    static func activityType(for focusType: FocusBlockType) -> ActivityType {
        switch focusType {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .admin: return .administrative
        case .learning: return .learning
        case .meeting: return .social
        case .exercise: return .physical
        case .recovery: return .recovery
        }
    }

    /// Convert ActivityType back to FocusBlockType
    static func focusType(for activityType: ActivityType) -> FocusBlockType {
        switch activityType {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .administrative: return .admin
        case .physical: return .exercise
        case .social: return .meeting
        case .learning: return .learning
        case .recovery: return .recovery
        }
    }
    
    /// Alias for focusType (for clarity in different contexts)
    static func focusBlockType(for activityType: ActivityType) -> FocusBlockType {
        return focusType(for: activityType)
    }
}
