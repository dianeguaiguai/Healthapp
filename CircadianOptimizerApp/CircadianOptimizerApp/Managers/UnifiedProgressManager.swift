import Foundation
import SwiftUI
import Combine

// MARK: - Unified Progress Manager
/// Coordinates all existing progression systems into a single, cohesive framework
/// Leverages existing XP, Achievement, Learning, Streak, and Goal systems
class UnifiedProgressManager: ObservableObject {
    static let shared = UnifiedProgressManager()
    
    // MARK: - Published Properties
    @Published var userProgress: UnifiedUserProgress
    
    // MARK: - Existing System Dependencies
    private let xpSystem = XPLevelSystem.shared
    private let achievementManager = UnifiedAchievementManager.shared
    private let streakManager = StreakManager.shared
    private let goalManager = GoalManager.shared
    
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Initialization
    private init() {
        self.userProgress = UnifiedUserProgress()
        setupObservers()
        updateUnifiedProgress()
    }
    
    // MARK: - Setup
    private func setupObservers() {
        // Listen for changes in all systems
        xpSystem.$userProgress
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
        
        achievementManager.$primaryAchievements
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
        
        achievementManager.$supportingAchievements
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
        
        streakManager.$currentStreak
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
        
        goalManager.$selectedGoals
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Unified Progress Update
    private func updateUnifiedProgress() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            // Update XP and Level info
            self.userProgress.currentLevel = self.xpSystem.userProgress.currentLevel
            self.userProgress.currentXP = self.xpSystem.userProgress.currentXP
            self.userProgress.xpToNextLevel = self.xpSystem.userProgress.xpToNextLevel
            self.userProgress.progressToNextLevel = self.xpSystem.userProgress.progressToNextLevel
            self.userProgress.levelName = self.xpSystem.getCurrentLevel().name
            self.userProgress.levelColor = self.xpSystem.getCurrentLevel().colorValue
            
            // Update Achievement info
            self.userProgress.primaryAchievements = self.achievementManager.primaryAchievements
            self.userProgress.supportingAchievements = self.achievementManager.supportingAchievements
            self.userProgress.activePrimaryGoals = self.getActivePrimaryGoals()
            self.userProgress.activeSupportingTools = self.getActiveSupportingTools()
            
            // Update Streak info
            self.userProgress.currentStreak = self.streakManager.currentStreak
            self.userProgress.streakBonus = self.getStreakBonus()
            
            // Update Learning Journey info
            self.userProgress.learningStage = self.achievementManager.learningStage
            self.userProgress.learningProgress = self.getLearningProgress()
            
            // Update overall progress summary
            self.userProgress.overallProgress = self.calculateOverallProgress()
        }
    }
    
    // MARK: - Helper Methods
    private func getActivePrimaryGoals() -> [UnifiedGoalProgress] {
        return goalManager.selectedGoals.compactMap { goal in
            guard let progress = goalManager.goalProgresses[goal] else { return nil }
            
            let improvementPercentage = progress.calculateProgressPercentage()
            let isBaselineEstablished = progress.baselineEstablished
            
            return UnifiedGoalProgress(
                goal: goal,
                progress: Double(improvementPercentage),
                isBaselineEstablished: isBaselineEstablished,
                currentValue: progress.currentMetrics?.energyOptimizationScore ?? 0,
                baselineValue: progress.baselineMetrics?.energyOptimizationScore ?? 0
            )
        }
    }
    
    private func getActiveSupportingTools() -> [UnifiedToolProgress] {
        var tools: [UnifiedToolProgress] = []
        
        // Data Quality Master - simplified calculation
        tools.append(UnifiedToolProgress(
            tool: .dataQuality,
            progress: 50.0, // Placeholder - will be calculated properly when integrated
            currentValue: 5,
            targetValue: 10
        ))
        
        // Consistency Builder (Streak)
        tools.append(UnifiedToolProgress(
            tool: .consistency,
            progress: min(100.0, Double(streakManager.currentStreak) / 7.0 * 100.0),
            currentValue: streakManager.currentStreak,
            targetValue: 7
        ))
        
        // Energy Optimizer - simplified calculation
        tools.append(UnifiedToolProgress(
            tool: .energyOptimizer,
            progress: 60.0, // Placeholder - will be calculated properly when integrated
            currentValue: 60,
            targetValue: 80
        ))
        
        // System Master (Learning stage)
        let learningProgress = getLearningProgress()
        tools.append(UnifiedToolProgress(
            tool: .systemMaster,
            progress: learningProgress,
            currentValue: Int(learningProgress),
            targetValue: 100
        ))
        
        return tools
    }
    
    private func getStreakBonus() -> Double {
        // Streak bonus: 1.0x base, +0.1x per day, max 2.0x
        return min(2.0, 1.0 + Double(streakManager.currentStreak) * 0.1)
    }
    
    private func getLearningProgress() -> Double {
        // Calculate learning progress based on current stage
        switch achievementManager.learningStage {
        case .newcomer: return 0.0
        case .beginner: return 20.0
        case .intermediate: return 40.0
        case .advanced: return 70.0
        case .expert: return 100.0
        }
    }
    
    private func calculateOverallProgress() -> Double {
        // Weighted average of all progress components
        let xpProgress = userProgress.progressToNextLevel * 0.3
        let goalProgress = userProgress.activePrimaryGoals.isEmpty ? 0.0 : 
            userProgress.activePrimaryGoals.map { $0.progress }.reduce(0, +) / Double(userProgress.activePrimaryGoals.count) * 0.4
        let toolProgress = userProgress.activeSupportingTools.isEmpty ? 0.0 :
            userProgress.activeSupportingTools.map { $0.progress }.reduce(0, +) / Double(userProgress.activeSupportingTools.count) * 0.2
        let learningProgress = userProgress.learningProgress * 0.1
        
        return xpProgress + goalProgress + toolProgress + learningProgress
    }
    
    // MARK: - Public Methods
    func refreshProgress() {
        updateUnifiedProgress()
    }
    
    func getNextMilestone() -> String {
        // Return the next closest milestone across all systems
        if userProgress.xpToNextLevel <= 50 {
            return "\(userProgress.xpToNextLevel) XP to Level \(userProgress.currentLevel + 1)"
        } else if let nextGoal = userProgress.activePrimaryGoals.first(where: { $0.progress < 100 }) {
            return "\(Int(100 - nextGoal.progress))% to complete \(nextGoal.goal.rawValue)"
        } else if let nextTool = userProgress.activeSupportingTools.first(where: { $0.progress < 100 }) {
            return "\(nextTool.targetValue - nextTool.currentValue) more for \(nextTool.tool.displayName)"
        } else {
            return "Continue your journey!"
        }
    }
}

// MARK: - Unified User Progress Model
struct UnifiedUserProgress {
    // XP and Level
    var currentLevel: Int = 1
    var currentXP: Int = 0
    var xpToNextLevel: Int = 100
    var progressToNextLevel: Double = 0.0
    var levelName: String = "Newcomer"
    var levelColor: Color = .gray
    
    // Achievements
    var primaryAchievements: [PrimaryAchievement] = []
    var supportingAchievements: [SupportingAchievement] = []
    var activePrimaryGoals: [UnifiedGoalProgress] = []
    var activeSupportingTools: [UnifiedToolProgress] = []
    
    // Streak
    var currentStreak: Int = 0
    var streakBonus: Double = 1.0
    
    // Learning Journey
    var learningStage: LearningJourneyStage = .newcomer
    var learningProgress: Double = 0.0
    
    // Overall Progress
    var overallProgress: Double = 0.0
}

// MARK: - Unified Goal Progress
struct UnifiedGoalProgress {
    let goal: UserGoal
    let progress: Double
    let isBaselineEstablished: Bool
    let currentValue: Double
    let baselineValue: Double
}

// MARK: - Unified Tool Progress
struct UnifiedToolProgress {
    let tool: SupportingAchievementType
    let progress: Double
    let currentValue: Int
    let targetValue: Int
}

// MARK: - Supporting Achievement Type Extension
extension SupportingAchievementType {
    var displayName: String {
        switch self {
        case .dataQuality: return "Data Quality Master"
        case .consistency: return "Consistency Builder"
        case .energyOptimizer: return "Energy Optimizer"
        case .systemMaster: return "System Master"
        }
    }
}