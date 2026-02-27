import Foundation
import Combine

// MARK: - Suggestion Coordinator
/// Prevents duplicate suggestions from appearing across multiple tabs
/// Tracks currently displayed suggestions and provides deduplication logic
class SuggestionCoordinator: ObservableObject {
    static let shared = SuggestionCoordinator()

    @Published private var activeSuggestions: Set<String> = []

    private init() {}

    // MARK: - Public Methods

    /// Register a suggestion as currently displayed
    /// - Parameter id: Unique identifier for the suggestion
    func registerSuggestion(id: String) {
        activeSuggestions.insert(id)
    }

    /// Unregister a suggestion when it's dismissed or hidden
    /// - Parameter id: Unique identifier for the suggestion
    func unregisterSuggestion(id: String) {
        activeSuggestions.remove(id)
    }

    /// Check if a suggestion should be shown (not already displayed elsewhere)
    /// - Parameter id: Unique identifier for the suggestion
    /// - Returns: True if suggestion can be shown, false if already displayed
    func shouldShowSuggestion(id: String) -> Bool {
        return !activeSuggestions.contains(id)
    }

    /// Get all currently active suggestion IDs
    /// - Returns: Set of active suggestion IDs
    func getActiveSuggestions() -> Set<String> {
        return activeSuggestions
    }

    /// Clear all registered suggestions (use when user changes tabs or context significantly changes)
    func clearAll() {
        activeSuggestions.removeAll()
    }

    // MARK: - Semantic Deduplication

    /// Check if a low-energy block suggestion should be shown
    /// Coordinates between Home (AIEnhancedSuggestionCard) and Schedule (conflict detection)
    /// - Parameters:
    ///   - context: Which tab is requesting (home/schedule)
    ///   - blockCount: Number of low-energy blocks detected
    /// - Returns: True if this context should show the suggestion
    func shouldShowLowEnergyBlockSuggestion(context: SuggestionContext, blockCount: Int) -> Bool {
        let suggestionId = "low-energy-blocks-\(blockCount)"

        // Check if already shown
        guard shouldShowSuggestion(id: suggestionId) else {
            return false
        }

        // Priority logic:
        // 1. Schedule tab gets priority if user is actively on Schedule
        // 2. Home tab shows as proactive suggestion otherwise

        switch context {
        case .home:
            // Home shows only if Schedule isn't showing it
            // Check if Schedule has active conflict warnings
            let hasScheduleConflict = activeSuggestions.contains { $0.starts(with: "schedule-conflict-") }
            return !hasScheduleConflict

        case .schedule:
            // Schedule always shows conflicts (reactive mode)
            return true

        case .logbook:
            // Logbook never shows actionable suggestions
            return false
        }
    }

    /// Check if a peak hour suggestion should be shown
    /// - Parameters:
    ///   - context: Which tab is requesting
    ///   - hour: The peak hour in question
    /// - Returns: True if this context should show the suggestion
    func shouldShowPeakHourSuggestion(context: SuggestionContext, hour: Int) -> Bool {
        let suggestionId = "peak-hour-\(hour)"

        // Only Home tab shows peak hour suggestions
        guard context == .home else { return false }

        return shouldShowSuggestion(id: suggestionId)
    }
}

// MARK: - Suggestion Context
enum SuggestionContext {
    case home
    case schedule
    case logbook
}
