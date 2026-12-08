import Foundation
import SwiftUI
import Combine
import UIKit

// MARK: - Celebration Coordinator
/// Unified manager for all celebration types across the app
/// Centralizes celebration queue, state management, and analytics
class CelebrationCoordinator: ObservableObject {
    static let shared = CelebrationCoordinator()
    
    // MARK: - Published Properties
    @Published var currentCelebration: CelebrationEvent?
    @Published var isShowingCelebration = false
    @Published var celebrationQueue: [CelebrationEvent] = []
    @Published var celebrationHistory: [CelebrationRecord] = []
    
    // MARK: - Private Properties
    private var cancellables = Set<AnyCancellable>()
    private let persistenceManager = CelebrationPersistenceManager()
    private let analyticsManager = CelebrationAnalyticsManager()
    
    // MARK: - Initialization
    private init() {
        loadCelebrationState()
        setupObservers()
        setupSessionManagement()
    }
    
    // MARK: - Public Methods
    
    /// Queue a new celebration
    func queueCelebration(_ celebration: CelebrationEvent) {
        // Coach redesign: no XP / level-up / achievement celebrations.
        guard CoachRedesignFlags.gamificationVisible else { return }
        celebrationQueue.append(celebration)
        
        // If no celebration is currently showing, show the next one
        if !isShowingCelebration {
            showNextCelebration()
        }
        
        // Persist the updated queue
        persistenceManager.saveCelebrationQueue(celebrationQueue)
    }
    
    /// Show the next celebration in the queue
    func showNextCelebration() {
        guard !celebrationQueue.isEmpty else {
            isShowingCelebration = false
            currentCelebration = nil
            return
        }
        
        let celebration = celebrationQueue.removeFirst()
        currentCelebration = celebration
        isShowingCelebration = true
        
        // Track celebration display
        analyticsManager.trackCelebrationDisplayed(celebration)
        
        // Persist updated queue
        persistenceManager.saveCelebrationQueue(celebrationQueue)
    }
    
    /// Dismiss the current celebration
    func dismissCurrentCelebration() {
        guard let celebration = currentCelebration else { return }

        // No milestone marking needed (milestones removed)

        // Track dismissal
        analyticsManager.trackCelebrationDismissed(celebration)

        // Add to history
        let record = CelebrationRecord(
            celebration: celebration,
            displayedAt: Date(),
            dismissedAt: Date(),
            wasCompleted: true
        )
        celebrationHistory.append(record)

        // Clear current celebration
        currentCelebration = nil
        isShowingCelebration = false

        // Show next celebration after a brief delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.showNextCelebration()
        }

        // Persist state
        persistenceManager.saveCelebrationHistory(celebrationHistory)
    }
    
    /// Clear all celebrations
    func clearAllCelebrations() {
        celebrationQueue.removeAll()
        currentCelebration = nil
        isShowingCelebration = false
        persistenceManager.saveCelebrationQueue([])
    }
    
    /// Get missed celebrations (not shown in the last session)
    func getMissedCelebrations() -> [CelebrationEvent] {
        return persistenceManager.getMissedCelebrations()
    }
    
    /// Mark celebration as seen
    func markCelebrationAsSeen(_ celebration: CelebrationEvent) {
        persistenceManager.markCelebrationAsSeen(celebration)
    }
    
    // MARK: - Private Methods
    
    private func setupObservers() {
        // Listen for achievement unlocks
        NotificationCenter.default.publisher(for: NSNotification.Name("AchievementUnlocked"))
            .sink { [weak self] notification in
                if let achievement = notification.object as? any Achievement {
                    let celebration = CelebrationEvent.achievement(achievement)
                    self?.queueCelebration(celebration)
                }
            }
            .store(in: &cancellables)
        
        // Milestone notifications removed (milestones feature removed)
        
        // Listen for level ups
        NotificationCenter.default.publisher(for: NSNotification.Name("LevelUp"))
            .sink { [weak self] notification in
                if let userInfo = notification.userInfo,
                   let newLevel = userInfo["newLevel"] as? Int,
                   let oldLevel = userInfo["oldLevel"] as? Int {
                    let celebration = CelebrationEvent.levelUp(newLevel: newLevel, oldLevel: oldLevel)
                    self?.queueCelebration(celebration)
                }
            }
            .store(in: &cancellables)
    }
    
    private func loadCelebrationState() {
        celebrationQueue = persistenceManager.loadCelebrationQueue()
        celebrationHistory = persistenceManager.loadCelebrationHistory()
        
        // Check for missed celebrations
        let missedCelebrations = getMissedCelebrations()
        if !missedCelebrations.isEmpty {
            celebrationQueue.insert(contentsOf: missedCelebrations, at: 0)
        }
    }
    
    private func setupSessionManagement() {
        // Save session end when app goes to background
        NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.persistenceManager.saveSessionEnd()
        }
        
        // Save session end when app terminates
        NotificationCenter.default.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.persistenceManager.saveSessionEnd()
        }
    }
}

// MARK: - Celebration Event
enum CelebrationEvent: Identifiable {
    case achievement(any Achievement)
    case levelUp(newLevel: Int, oldLevel: Int)
    
    var id: String {
        switch self {
        case .achievement(let achievement):
            return "achievement_\(achievement.id)"
        case .levelUp(let newLevel, _):
            return "levelup_\(newLevel)"
        }
    }
    
    var title: String {
        switch self {
        case .achievement(let achievement):
            return achievement.title
        case .levelUp(let newLevel, _):
            return "Level \(newLevel)!"
        }
    }
    
    var subtitle: String {
        switch self {
        case .achievement(let achievement):
            return achievement.description
        case .levelUp(_, _):
            return "You've leveled up!"
        }
    }
    
    var primaryColor: Color {
        switch self {
        case .achievement(let achievement):
            if let primaryAchievement = achievement as? PrimaryAchievement {
                // Goals feature removed - use default color for primary achievements
                return .blue
            } else if let supportingAchievement = achievement as? SupportingAchievement {
                switch supportingAchievement.type {
                case .dataQuality: return .blue
                case .consistency: return .orange
                case .energyOptimizer: return .green
                case .systemMaster: return .purple
                }
            }
            return .blue
        case .levelUp(_, _):
            return .green
        }
    }
}

// MARK: - Celebration Record
struct CelebrationRecord: Identifiable {
    let id = UUID()
    let celebration: CelebrationEvent
    let displayedAt: Date
    let dismissedAt: Date
    let wasCompleted: Bool
}

// MARK: - Celebration Persistence Manager
class CelebrationPersistenceManager {
    private let userDefaults = UserDefaults.standard
    private enum Keys {
        static let celebrationQueue = "celebrationQueue"
        static let celebrationHistory = "celebrationHistory"
        static let lastSessionEnd = "lastSessionEnd"
    }
    
    func saveCelebrationQueue(_ queue: [CelebrationEvent]) {
        // Store simplified queue data with type information
        let queueData = queue.map { item in
            var data: [String: Any] = [
                "id": item.id,
                "title": item.title,
                "subtitle": item.subtitle
            ]
            
            // Add type-specific data
            switch item {
            case .achievement(let achievement):
                data["type"] = "achievement"
                data["achievementId"] = achievement.id
            case .levelUp(let newLevel, let oldLevel):
                data["type"] = "levelUp"
                data["newLevel"] = newLevel
                data["oldLevel"] = oldLevel
            }
            
            return data
        }
        userDefaults.set(queueData, forKey: Keys.celebrationQueue)
    }
    
    func loadCelebrationQueue() -> [CelebrationEvent] {
        guard let queueData = userDefaults.array(forKey: Keys.celebrationQueue) as? [[String: Any]] else {
            return []
        }
        
        var celebrations: [CelebrationEvent] = []
        
        for data in queueData {
            guard let type = data["type"] as? String else { continue }
            
            switch type {
            case "achievement":
                // For achievements, we'd need to reconstruct from AchievementProgressManager
                // For now, skip as we can't easily reconstruct Achievement objects
                continue
            case "levelUp":
                if let newLevel = data["newLevel"] as? Int,
                   let oldLevel = data["oldLevel"] as? Int {
                    celebrations.append(.levelUp(newLevel: newLevel, oldLevel: oldLevel))
                }
            default:
                continue
            }
        }
        
        return celebrations
    }
    
    func saveCelebrationHistory(_ history: [CelebrationRecord]) {
        // Store simplified history data
        let historyData = history.map { record in
            [
                "id": record.id.uuidString,
                "displayedAt": record.displayedAt.timeIntervalSince1970,
                "dismissedAt": record.dismissedAt.timeIntervalSince1970,
                "wasCompleted": record.wasCompleted
            ]
        }
        userDefaults.set(historyData, forKey: Keys.celebrationHistory)
    }
    
    func loadCelebrationHistory() -> [CelebrationRecord] {
        // Simplified loading
        return []
    }
    
    func getMissedCelebrations() -> [CelebrationEvent] {
        // Check for celebrations that weren't shown in the last session
        let lastSessionEnd = userDefaults.double(forKey: Keys.lastSessionEnd)
        let currentTime = Date().timeIntervalSince1970
        
        // If this is the first session or it's been more than 24 hours, don't show missed celebrations
        if lastSessionEnd == 0 || (currentTime - lastSessionEnd) > 86400 {
            return []
        }
        
        // For now, return empty array - in a full implementation, you'd check
        // what celebrations were queued but not shown in the previous session
        return []
    }
    
    func markCelebrationAsSeen(_ celebration: CelebrationEvent) {
        // Mark celebration as seen - could be used for analytics
        print("Celebration marked as seen: \(celebration.title)")
    }
    
    func saveSessionEnd() {
        userDefaults.set(Date().timeIntervalSince1970, forKey: Keys.lastSessionEnd)
    }
}

// MARK: - Celebration Analytics Manager
class CelebrationAnalyticsManager {
    private let userDefaults = UserDefaults.standard
    private enum Keys {
        static let celebrationAnalytics = "celebrationAnalytics"
    }
    
    func trackCelebrationDisplayed(_ celebration: CelebrationEvent) {
        let analytics = CelebrationAnalytics(
            celebrationId: celebration.id,
            displayedAt: Date(),
            dismissedAt: nil,
            displayDuration: nil,
            wasCompleted: false,
            userInteractions: []
        )
        
        var existingAnalytics = loadAnalytics()
        existingAnalytics.append(analytics)
        saveAnalytics(existingAnalytics)
        print("Celebration displayed: \(celebration.title)")
    }
    
    func trackCelebrationDismissed(_ celebration: CelebrationEvent) {
        // Update existing analytics record
        var analytics = loadAnalytics()
        if let index = analytics.firstIndex(where: { $0.celebrationId == celebration.id && $0.dismissedAt == nil }) {
            let displayDuration = Date().timeIntervalSince(analytics[index].displayedAt)
            analytics[index] = CelebrationAnalytics(
                celebrationId: celebration.id,
                displayedAt: analytics[index].displayedAt,
                dismissedAt: Date(),
                displayDuration: displayDuration,
                wasCompleted: true,
                userInteractions: analytics[index].userInteractions
            )
            saveAnalytics(analytics)
        }
        
        print("Celebration dismissed: \(celebration.title)")
    }
    
    func trackCelebrationInteraction(_ celebration: CelebrationEvent, action: String) {
        // Update existing analytics record with interaction
        var analytics = loadAnalytics()
        if let index = analytics.firstIndex(where: { $0.celebrationId == celebration.id && $0.dismissedAt == nil }) {
            var interactions = analytics[index].userInteractions
            interactions.append(action)
            analytics[index] = CelebrationAnalytics(
                celebrationId: celebration.id,
                displayedAt: analytics[index].displayedAt,
                dismissedAt: analytics[index].dismissedAt,
                displayDuration: analytics[index].displayDuration,
                wasCompleted: analytics[index].wasCompleted,
                userInteractions: interactions
            )
            saveAnalytics(analytics)
        }
        
        print("Celebration interaction: \(celebration.title) - \(action)")
    }
    
    private func saveAnalytics(_ analytics: [CelebrationAnalytics]) {
        let data = analytics.map { analytics in
            [
                "celebrationId": analytics.celebrationId,
                "displayedAt": analytics.displayedAt.timeIntervalSince1970,
                "dismissedAt": analytics.dismissedAt?.timeIntervalSince1970 ?? 0,
                "displayDuration": analytics.displayDuration ?? 0,
                "wasCompleted": analytics.wasCompleted,
                "userInteractions": analytics.userInteractions
            ]
        }
        userDefaults.set(data, forKey: Keys.celebrationAnalytics)
    }
    
    private func loadAnalytics() -> [CelebrationAnalytics] {
        guard let data = userDefaults.array(forKey: Keys.celebrationAnalytics) as? [[String: Any]] else {
            return []
        }
        
        return data.compactMap { dict in
            guard let celebrationId = dict["celebrationId"] as? String,
                  let displayedAt = dict["displayedAt"] as? TimeInterval,
                  let wasCompleted = dict["wasCompleted"] as? Bool,
                  let userInteractions = dict["userInteractions"] as? [String] else {
                return nil
            }
            
            let dismissedAt = (dict["dismissedAt"] as? TimeInterval).map { Date(timeIntervalSince1970: $0) }
            let displayDuration = (dict["displayDuration"] as? TimeInterval).map { $0 > 0 ? $0 : nil } ?? nil
            
            return CelebrationAnalytics(
                celebrationId: celebrationId,
                displayedAt: Date(timeIntervalSince1970: displayedAt),
                dismissedAt: dismissedAt,
                displayDuration: displayDuration,
                wasCompleted: wasCompleted,
                userInteractions: userInteractions
            )
        }
    }
    
    func getAnalyticsSummary() -> CelebrationAnalyticsSummary {
        let analytics = loadAnalytics()
        
        let totalCelebrations = analytics.count
        let completedCelebrations = analytics.filter { $0.wasCompleted }.count
        let averageDisplayTime = analytics.compactMap { $0.displayDuration }.reduce(0, +) / Double(analytics.count)
        let totalInteractions = analytics.reduce(0) { $0 + $1.userInteractions.count }
        
        return CelebrationAnalyticsSummary(
            totalCelebrations: totalCelebrations,
            completedCelebrations: completedCelebrations,
            averageDisplayTime: averageDisplayTime,
            totalInteractions: totalInteractions,
            completionRate: totalCelebrations > 0 ? Double(completedCelebrations) / Double(totalCelebrations) : 0.0
        )
    }
}

// MARK: - Celebration Analytics
struct CelebrationAnalytics {
    let celebrationId: String
    let displayedAt: Date
    let dismissedAt: Date?
    let displayDuration: TimeInterval?
    let wasCompleted: Bool
    let userInteractions: [String]
    
    var engagementScore: Double {
        guard let duration = displayDuration else { return 0.0 }
        
        let baseScore = min(duration / 2.0, 1.0) // 2 seconds minimum
        let interactionBonus = Double(userInteractions.count) * 0.1
        
        return min(baseScore + interactionBonus, 1.0)
    }
}

// MARK: - Celebration Analytics Summary
struct CelebrationAnalyticsSummary {
    let totalCelebrations: Int
    let completedCelebrations: Int
    let averageDisplayTime: TimeInterval
    let totalInteractions: Int
    let completionRate: Double
}
