import Foundation
import SwiftUI

// MARK: - XP Level System
/// Duolingo-inspired XP and leveling system for user progression
/// Provides clear progression milestones and rewards

// MARK: - XP Level Model
struct XPLevel: Codable, Identifiable {
    let id: Int
    let name: String
    let xpRequired: Int
    let xpToNext: Int
    let color: String
    let icon: String
    let description: String
    let rewards: [LevelReward]
    
    var colorValue: Color {
        Color(color)
    }
    
    var iconValue: String {
        icon
    }
}

// MARK: - Level Reward
struct LevelReward: Codable, Identifiable {
    let id: String
    let type: RewardType
    let title: String
    let description: String
    let value: String
    let icon: String
    
    enum RewardType: String, Codable, CaseIterable {
        case feature = "feature"
        case insight = "insight"
        case customization = "customization"
        case badge = "badge"
        case title = "title"
    }
}

// MARK: - User XP Progress
struct UserXPProgress: Codable {
    var currentXP: Int
    var currentLevel: Int
    var totalXP: Int
    var streakBonus: Int
    var qualityBonus: Int
    var lastUpdated: Date
    
    init() {
        self.currentXP = 0
        self.currentLevel = 1
        self.totalXP = 0
        self.streakBonus = 0
        self.qualityBonus = 0
        self.lastUpdated = Date()
    }
    
    var currentLevelInfo: XPLevel {
        XPLevelSystem.shared.getLevel(currentLevel)
    }
    
    var nextLevelInfo: XPLevel? {
        let nextLevel = currentLevel + 1
        return XPLevelSystem.shared.getLevel(nextLevel)
    }
    
    var progressToNextLevel: Double {
        guard let nextLevel = nextLevelInfo else { return 1.0 }
        let currentLevelXP = XPLevelSystem.shared.getLevel(currentLevel).xpRequired
        let progress = Double(currentXP - currentLevelXP) / Double(nextLevel.xpToNext)
        return max(0, min(1, progress))
    }
    
    var xpToNextLevel: Int {
        guard let nextLevel = nextLevelInfo else { return 0 }
        let currentLevelXP = XPLevelSystem.shared.getLevel(currentLevel).xpRequired
        return nextLevel.xpRequired - currentXP
    }
}

// MARK: - XP Level System Manager
class XPLevelSystem: ObservableObject {
    static let shared = XPLevelSystem()
    
    @Published var userProgress: UserXPProgress
    @Published var recentXPEvents: [XPEvent] = []
    
    private let userDefaults = UserDefaults.standard
    private let xpProgressKey = "userXPProgress"
    private let xpEventsKey = "recentXPEvents"
    
    // MARK: - XP Levels Configuration
    private let levels: [XPLevel] = [
        XPLevel(
            id: 1,
            name: "Newcomer",
            xpRequired: 0,
            xpToNext: 100,
            color: "gray",
            icon: "person.fill",
            description: "Just getting started on your energy optimization journey",
            rewards: [
                LevelReward(id: "welcome", type: .badge, title: "Welcome Badge", description: "Your first step", value: "Newcomer", icon: "star.fill")
            ]
        ),
        XPLevel(
            id: 2,
            name: "Explorer",
            xpRequired: 100,
            xpToNext: 200,
            color: "blue",
            icon: "magnifyingglass",
            description: "Discovering your energy patterns",
            rewards: [
                LevelReward(id: "energy_insights", type: .insight, title: "Energy Insights", description: "Unlock basic energy analysis", value: "Basic", icon: "chart.line.uptrend.xyaxis")
            ]
        ),
        XPLevel(
            id: 3,
            name: "Builder",
            xpRequired: 300,
            xpToNext: 300,
            color: "green",
            icon: "hammer.fill",
            description: "Building consistent habits",
            rewards: [
                LevelReward(id: "habit_tracking", type: .feature, title: "Habit Tracking", description: "Track your daily routines", value: "Enabled", icon: "checkmark.circle.fill")
            ]
        ),
        XPLevel(
            id: 4,
            name: "Optimizer",
            xpRequired: 600,
            xpToNext: 400,
            color: "orange",
            icon: "gearshape.fill",
            description: "Fine-tuning your energy system",
            rewards: [
                LevelReward(id: "advanced_insights", type: .insight, title: "Advanced Insights", description: "Deep energy pattern analysis", value: "Advanced", icon: "brain.head.profile")
            ]
        ),
        XPLevel(
            id: 5,
            name: "Master",
            xpRequired: 1000,
            xpToNext: 500,
            color: "purple",
            icon: "crown.fill",
            description: "Mastering your circadian rhythm",
            rewards: [
                LevelReward(id: "master_badge", type: .badge, title: "Master Badge", description: "Energy optimization master", value: "Master", icon: "crown.fill"),
                LevelReward(id: "custom_themes", type: .customization, title: "Custom Themes", description: "Personalize your app", value: "Unlocked", icon: "paintbrush.fill")
            ]
        ),
        XPLevel(
            id: 6,
            name: "Legend",
            xpRequired: 1500,
            xpToNext: 1000,
            color: "red",
            icon: "flame.fill",
            description: "Legendary energy optimization",
            rewards: [
                LevelReward(id: "legend_badge", type: .badge, title: "Legend Badge", description: "Legendary status", value: "Legend", icon: "flame.fill"),
                LevelReward(id: "expert_mode", type: .feature, title: "Expert Mode", description: "Advanced customization options", value: "Expert", icon: "slider.horizontal.3")
            ]
        ),
        XPLevel(
            id: 7,
            name: "Sage",
            xpRequired: 2500,
            xpToNext: 1500,
            color: "indigo",
            icon: "brain.head.profile",
            description: "Wisdom in energy mastery",
            rewards: [
                LevelReward(id: "sage_badge", type: .badge, title: "Sage Badge", description: "Energy wisdom", value: "Sage", icon: "brain.head.profile"),
                LevelReward(id: "mentor_mode", type: .feature, title: "Mentor Mode", description: "Help others optimize", value: "Mentor", icon: "person.2.fill")
            ]
        ),
        XPLevel(
            id: 8,
            name: "Transcendent",
            xpRequired: 4000,
            xpToNext: 0,
            color: "yellow",
            icon: "sparkles",
            description: "Transcending energy optimization",
            rewards: [
                LevelReward(id: "transcendent_badge", type: .badge, title: "Transcendent Badge", description: "Ultimate achievement", value: "Transcendent", icon: "sparkles"),
                LevelReward(id: "all_features", type: .feature, title: "All Features", description: "Access to everything", value: "Complete", icon: "checkmark.seal.fill")
            ]
        )
    ]
    
    private init() {
        self.userProgress = UserXPProgress()
        self.recentXPEvents = []
        
        // Load saved data after initialization
        self.userProgress = loadUserProgress()
        self.recentXPEvents = loadRecentXPEvents()
    }
    
    // MARK: - Level Management
    
    func getLevel(_ levelNumber: Int) -> XPLevel {
        return levels.first { $0.id == levelNumber } ?? levels[0]
    }
    
    func getCurrentLevel() -> XPLevel {
        return getLevel(userProgress.currentLevel)
    }
    
    func getNextLevel() -> XPLevel? {
        let nextLevelNumber = userProgress.currentLevel + 1
        return levels.first { $0.id == nextLevelNumber }
    }
    
    // MARK: - XP Management
    
    func addXP(_ amount: Int, source: XPSource, description: String) {
        let bonusXP = calculateBonusXP(amount, source: source)
        let totalXP = amount + bonusXP
        
        userProgress.currentXP += totalXP
        userProgress.totalXP += totalXP
        userProgress.lastUpdated = Date()
        
        // Check for level up
        let oldLevel = userProgress.currentLevel
        updateCurrentLevel()
        
        // Record XP event
        let event = XPEvent(
            id: UUID().uuidString,
            timestamp: Date(),
            xpGained: totalXP,
            baseXP: amount,
            bonusXP: bonusXP,
            source: source,
            description: description,
            levelUp: userProgress.currentLevel > oldLevel
        )
        
        recentXPEvents.insert(event, at: 0)
        if recentXPEvents.count > 50 {
            recentXPEvents = Array(recentXPEvents.prefix(50))
        }
        
        saveUserProgress()
        saveRecentXPEvents()
        
        // Trigger level up celebration if needed
        if userProgress.currentLevel > oldLevel {
            NotificationCenter.default.post(
                name: NSNotification.Name("LevelUp"),
                object: nil,
                userInfo: ["newLevel": userProgress.currentLevel, "oldLevel": oldLevel]
            )
        }
    }
    
    private func calculateBonusXP(_ baseXP: Int, source: XPSource) -> Int {
        var bonus = 0
        
        // Streak bonus (like Duolingo's streak multiplier)
        let streakManager = StreakManager.shared
        if streakManager.currentStreak >= 7 {
            bonus += Int(Double(baseXP) * 0.5) // 50% bonus for 7+ day streak
        } else if streakManager.currentStreak >= 3 {
            bonus += Int(Double(baseXP) * 0.25) // 25% bonus for 3+ day streak
        }
        
        // Quality bonus
        if source == .qualityFocusBlock {
            bonus += Int(Double(baseXP) * 0.3) // 30% bonus for quality blocks
        }
        
        return bonus
    }
    
    private func updateCurrentLevel() {
        for level in levels.reversed() {
            if userProgress.currentXP >= level.xpRequired {
                userProgress.currentLevel = level.id
                break
            }
        }
    }
    
    // MARK: - XP Sources
    
    enum XPSource: String, Codable, CaseIterable {
        case focusBlock = "focus_block"
        case qualityFocusBlock = "quality_focus_block"
        case streak = "streak"
        case goalMilestone = "goal_milestone"
        case energyOptimization = "energy_optimization"
        case consistency = "consistency"
        case learning = "learning"
        case dailyCheckIn = "daily_check_in"
        
        var xpValue: Int {
            switch self {
            case .focusBlock: return 10
            case .qualityFocusBlock: return 25
            case .streak: return 5
            case .goalMilestone: return 50
            case .energyOptimization: return 15
            case .consistency: return 20
            case .learning: return 30
            case .dailyCheckIn: return 5
            }
        }
        
        var icon: String {
            switch self {
            case .focusBlock: return "target"
            case .qualityFocusBlock: return "star.fill"
            case .streak: return "flame.fill"
            case .goalMilestone: return "trophy.fill"
            case .energyOptimization: return "bolt.fill"
            case .consistency: return "checkmark.circle.fill"
            case .learning: return "brain.head.profile"
            case .dailyCheckIn: return "calendar"
            }
        }
        
        var color: Color {
            switch self {
            case .focusBlock: return .blue
            case .qualityFocusBlock: return .yellow
            case .streak: return .orange
            case .goalMilestone: return .purple
            case .energyOptimization: return .green
            case .consistency: return .blue
            case .learning: return .purple
            case .dailyCheckIn: return .gray
            }
        }
    }
    
    // MARK: - Persistence
    
    private func loadUserProgress() -> UserXPProgress {
        if let data = userDefaults.data(forKey: xpProgressKey),
           let progress = try? JSONDecoder().decode(UserXPProgress.self, from: data) {
            return progress
        }
        return UserXPProgress()
    }
    
    private func saveUserProgress() {
        if let data = try? JSONEncoder().encode(userProgress) {
            userDefaults.set(data, forKey: xpProgressKey)
        }
    }
    
    private func loadRecentXPEvents() -> [XPEvent] {
        if let data = userDefaults.data(forKey: xpEventsKey),
           let events = try? JSONDecoder().decode([XPEvent].self, from: data) {
            return events
        }
        return []
    }
    
    private func saveRecentXPEvents() {
        if let data = try? JSONEncoder().encode(recentXPEvents) {
            userDefaults.set(data, forKey: xpEventsKey)
        }
    }
    
    // MARK: - Public Methods
    
    func resetProgress() {
        userProgress = UserXPProgress()
        recentXPEvents = []
        saveUserProgress()
        saveRecentXPEvents()
    }
    
    func getXPHistory(for days: Int = 7) -> [XPEvent] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return recentXPEvents.filter { $0.timestamp >= cutoffDate }
    }
    
    func getTotalXPForPeriod(_ days: Int) -> Int {
        return getXPHistory(for: days).reduce(0) { $0 + $1.xpGained }
    }
}

// MARK: - XP Event
struct XPEvent: Codable, Identifiable {
    let id: String
    let timestamp: Date
    let xpGained: Int
    let baseXP: Int
    let bonusXP: Int
    let source: XPLevelSystem.XPSource
    let description: String
    let levelUp: Bool
}
