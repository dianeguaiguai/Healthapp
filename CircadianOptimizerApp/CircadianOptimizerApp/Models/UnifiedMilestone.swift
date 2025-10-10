import Foundation

// MARK: - Unified Milestone Model
/// Single milestone model that works for both simplified and detailed views
struct UnifiedMilestone {
    let title: String
    let description: String?
    
    // MARK: - Initializers
    
    /// Full milestone with title and description
    init(title: String, description: String) {
        self.title = title
        self.description = description
    }
    
    /// Simplified milestone with title only (for compact views)
    init(title: String) {
        self.title = title
        self.description = nil
    }
    
    // MARK: - Convenience Properties
    
    /// Returns true if this milestone has a description
    var hasDescription: Bool {
        return description != nil
    }
    
    /// Returns the description or empty string if none
    var displayDescription: String {
        return description ?? ""
    }
}

// MARK: - Legacy Compatibility Extensions
/// These extensions provide compatibility with existing code during migration

extension UnifiedMilestone {
    /// Convert to SimplifiedMilestone for backward compatibility
    var simplified: SimplifiedMilestone {
        return SimplifiedMilestone(title: title)
    }
    
    /// Convert to Milestone for backward compatibility
    var detailed: LegacyMilestone {
        return LegacyMilestone(title: title, description: description ?? "")
    }
}

// MARK: - Legacy Models (to be removed after migration)
/// These are kept temporarily for backward compatibility

struct SimplifiedMilestone {
    let title: String
}

struct LegacyMilestone {
    let title: String
    let description: String
}
