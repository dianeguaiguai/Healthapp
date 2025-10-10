import Foundation
import SwiftUI
import Combine

// MARK: - Unified Achievement Manager
/// Consolidates all achievement systems into a single, cohesive framework
/// Implements the goal-centric achievement hierarchy with supporting achievements
class UnifiedAchievementManager: ObservableObject {
    static let shared = UnifiedAchievementManager()
    
    // MARK: - Published Properties
    @Published var primaryAchievements: [PrimaryAchievement] = []
    @Published var supportingAchievements: [SupportingAchievement] = []
    @Published var learningStage: LearningJourneyStage = .newcomer
    @Published var showCelebration: Bool = false
    @Published var currentCelebration: AchievementCelebration?
    
    // MARK: - Dependencies
    private weak var focusBlockManager: FocusBlockManager?
    private let goalManager = GoalManager.shared
    private let streakManager = StreakManager.shared
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - UserDefaults Keys
    private enum Keys {
        static let primaryAchievements = "unifiedPrimaryAchievements"
        static let supportingAchievements = "unifiedSupportingAchievements"
        static let learningStage = "unifiedLearningStage"
        static let lastAchievementCheck = "lastAchievementCheck"
    }
    
    // MARK: - Initialization
    private init() {
        loadAchievements()
        setupObservers()
        
        // Check for new achievements on init
        DispatchQueue.main.async {
            self.checkAllAchievements()
        }
    }
    
    // MARK: - Setup
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
        setupObservers()
    }
    
    private func setupObservers() {
        // Listen for focus block changes
        NotificationCenter.default.publisher(for: NSNotification.Name("FocusBlocksChanged"))
            .sink { [weak self] _ in
                self?.checkAllAchievements()
            }
            .store(in: &cancellables)
        
        // Listen for goal changes
        goalManager.$selectedGoals
            .sink { [weak self] _ in
                self?.checkAllAchievements()
            }
            .store(in: &cancellables)
        
        // Listen for streak changes
        streakManager.$currentStreak
            .sink { [weak self] _ in
                self?.checkAllAchievements()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Achievement Checking
    func checkAllAchievements() {
        checkPrimaryAchievements()
        checkSupportingAchievements()
        checkLearningProgression()
    }
    
    // MARK: - Primary Achievements (Goals)
    private func checkPrimaryAchievements() {
        guard let focusBlockManager = focusBlockManager else { return }
        
        for goal in goalManager.selectedGoals {
            checkGoalAchievements(for: goal, focusBlockManager: focusBlockManager)
        }
    }
    
    private func checkGoalAchievements(for goal: UserGoal, focusBlockManager: FocusBlockManager) {
        guard let progress = goalManager.goalProgresses[goal],
              progress.baselineEstablished,
              progress.currentMetrics != nil,
              progress.baselineMetrics != nil else { return }
        
        let improvementPercentage = progress.calculateProgressPercentage()
        
        // Check for milestone achievements
        let milestones = [10, 25, 50, 100]
        
        for milestone in milestones {
            if improvementPercentage >= milestone {
                let achievementId = "\(goal.rawValue)_\(milestone)percent"
                
                // Check if already achieved
                if !primaryAchievements.contains(where: { $0.id == achievementId }) {
                    let achievement = PrimaryAchievement(
                        id: achievementId,
                        type: PrimaryAchievementType(goal: goal),
                        title: getGoalMilestoneTitle(goal: goal, milestone: milestone),
                        description: getGoalMilestoneDescription(goal: goal, milestone: milestone),
                        progress: Double(improvementPercentage),
                        isUnlocked: true,
                        unlockedAt: Date(),
                        unlocksFeature: getGoalMilestoneFeature(goal: goal, milestone: milestone)
                    )
                    
                    primaryAchievements.append(achievement)
                    triggerCelebration(achievement)

                    // Award XP for goal milestone
                    let xpSystem = XPLevelSystem.shared
                    xpSystem.addXP(
                        XPLevelSystem.XPSource.goalMilestone.xpValue,
                        source: .goalMilestone,
                        description: "\(achievement.title): \(milestone)% improvement"
                    )
                    AppLogger.debug("Awarded \(XPLevelSystem.XPSource.goalMilestone.xpValue) XP for goal milestone: \(milestone)%", category: .goals)

                    AppLogger.success("🎯 Primary Achievement Unlocked: \(achievement.title)", category: .goals)
                }
            }
        }
        
        saveAchievements()
    }
    
    // MARK: - Supporting Achievements (Tools)
    private func checkSupportingAchievements() {
        guard let focusBlockManager = focusBlockManager else { return }
        
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        
        // Check Data Quality Master achievements
        checkDataQualityAchievements(qualityAssessment: qualityAssessment)
        
        // Check Consistency Builder achievements
        checkConsistencyAchievements()
        
        // Check Energy Optimizer achievements
        checkEnergyOptimizerAchievements(blocks: completedBlocks)
        
        // Check System Master achievements
        checkSystemMasterAchievements(qualityAssessment: qualityAssessment)
    }
    
    private func checkDataQualityAchievements(qualityAssessment: QualityAssessment) {
        let milestones = [10, 50, 100, 500]
        
        for milestone in milestones {
            if qualityAssessment.qualityBlocks >= milestone {
                let achievementId = "data_quality_\(milestone)"
                
                if !supportingAchievements.contains(where: { $0.id == achievementId }) {
                    let achievement = SupportingAchievement(
                        id: achievementId,
                        type: .dataQuality,
                        title: "Data Quality Master",
                        description: "Completed \(milestone) quality focus blocks",
                        progress: Double(qualityAssessment.qualityBlocks),
                        isUnlocked: true,
                        unlockedAt: Date(),
                        unlocksFeature: getDataQualityFeature(milestone: milestone)
                    )
                    
                    supportingAchievements.append(achievement)
                    triggerCelebration(achievement)
                    
                    AppLogger.success("🛠️ Supporting Achievement Unlocked: \(achievement.title)", category: .goals)
                }
            }
        }
    }
    
    private func checkConsistencyAchievements() {
        let milestones = [3, 7, 30, 100]
        
        for milestone in milestones {
            if streakManager.currentStreak >= milestone {
                let achievementId = "consistency_\(milestone)"
                
                if !supportingAchievements.contains(where: { $0.id == achievementId }) {
                    let achievement = SupportingAchievement(
                        id: achievementId,
                        type: .consistency,
                        title: "Consistency Builder",
                        description: "Maintained \(milestone) day streak",
                        progress: Double(streakManager.currentStreak),
                        isUnlocked: true,
                        unlockedAt: Date(),
                        unlocksFeature: getConsistencyFeature(milestone: milestone)
                    )
                    
                    supportingAchievements.append(achievement)
                    triggerCelebration(achievement)
                    
                    AppLogger.success("🛠️ Supporting Achievement Unlocked: \(achievement.title)", category: .goals)
                }
            }
        }
    }
    
    private func checkEnergyOptimizerAchievements(blocks: [FocusBlockManager.FocusBlock]) {
        guard !blocks.isEmpty, let focusBlockManager = focusBlockManager else { return }
        
        // Calculate energy alignment score
        var totalAlignment = 0.0
        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = focusBlockManager.getTCMEnergyScore(for: hour)
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)
            
            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0))
            totalAlignment += alignment
        }
        
        let alignmentScore = (totalAlignment / Double(blocks.count)) * 100.0
        let milestones = [60, 70, 80, 90]
        
        for milestone in milestones {
            if alignmentScore >= Double(milestone) {
                let achievementId = "energy_optimizer_\(milestone)"
                
                if !supportingAchievements.contains(where: { $0.id == achievementId }) {
                    let achievement = SupportingAchievement(
                        id: achievementId,
                        type: .energyOptimizer,
                        title: "Energy Optimizer",
                        description: "Achieved \(milestone)% energy alignment",
                        progress: alignmentScore,
                        isUnlocked: true,
                        unlockedAt: Date(),
                        unlocksFeature: getEnergyOptimizerFeature(milestone: milestone)
                    )
                    
                    supportingAchievements.append(achievement)
                    triggerCelebration(achievement)
                    
                    AppLogger.success("🛠️ Supporting Achievement Unlocked: \(achievement.title)", category: .goals)
                }
            }
        }
    }
    
    private func checkSystemMasterAchievements(qualityAssessment: QualityAssessment) {
        let newStage = QualityAssessmentEngine.determineLearningStage(assessment: qualityAssessment)
        
        if newStage != learningStage {
            learningStage = newStage
            
            let achievementId = "system_master_\(newStage.rawValue)"
            
            if !supportingAchievements.contains(where: { $0.id == achievementId }) {
                let achievement = SupportingAchievement(
                    id: achievementId,
                    type: .systemMaster,
                    title: "System Master",
                    description: "Reached \(newStage.rawValue) learning stage",
                    progress: Double(QualityAssessmentEngine.calculateStageProgress(stage: newStage, assessment: qualityAssessment)),
                    isUnlocked: true,
                    unlockedAt: Date(),
                    unlocksFeature: getSystemMasterFeature(stage: newStage)
                )
                
                supportingAchievements.append(achievement)
                triggerCelebration(achievement)
                
                AppLogger.success("🛠️ Supporting Achievement Unlocked: \(achievement.title)", category: .goals)
            }
        }
    }
    
    // MARK: - Learning Progression
    private func checkLearningProgression() {
        guard let focusBlockManager = focusBlockManager else { return }
        
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        let newStage = QualityAssessmentEngine.determineLearningStage(assessment: qualityAssessment)
        
        if newStage != learningStage {
            learningStage = newStage
            saveAchievements()
            
            AppLogger.info("🎓 Learning Stage Updated: \(newStage.rawValue)", category: .goals)
        }
    }
    
    // MARK: - Celebration System
    private func triggerCelebration(_ achievement: any Achievement) {
        let celebration = AchievementCelebration(
            achievement: achievement,
            timestamp: Date()
        )
        
        currentCelebration = celebration
        showCelebration = true
        
        // Auto-dismiss after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.dismissCelebration()
        }
    }
    
    func dismissCelebration() {
        showCelebration = false
        currentCelebration = nil
    }
    
    // MARK: - Helper Methods
    private func getGoalMilestoneTitle(goal: UserGoal, milestone: Int) -> String {
        switch milestone {
        case 10: return "\(goal.rawValue) Starter"
        case 25: return "\(goal.rawValue) Achiever"
        case 50: return "\(goal.rawValue) Master"
        case 100: return "\(goal.rawValue) Legend"
        default: return "\(goal.rawValue) Milestone"
        }
    }
    
    private func getGoalMilestoneDescription(goal: UserGoal, milestone: Int) -> String {
        switch milestone {
        case 10: return "Great start! You're making progress toward \(goal.rawValue)"
        case 25: return "Excellent progress! You're on track with \(goal.rawValue)"
        case 50: return "Outstanding! You've mastered \(goal.rawValue)"
        case 100: return "Legendary! You've achieved \(goal.rawValue) perfection"
        default: return "Milestone achieved in \(goal.rawValue)"
        }
    }
    
    private func getGoalMilestoneFeature(goal: UserGoal, milestone: Int) -> String? {
        switch milestone {
        case 25: return "Advanced \(goal.rawValue) Insights"
        case 50: return "Predictive \(goal.rawValue) Analytics"
        case 100: return "\(goal.rawValue) Hall of Fame"
        default: return nil
        }
    }
    
    private func getDataQualityFeature(milestone: Int) -> String? {
        switch milestone {
        case 50: return "Advanced Data Analytics"
        case 100: return "Predictive Insights"
        case 500: return "Data Science Mode"
        default: return nil
        }
    }
    
    private func getConsistencyFeature(milestone: Int) -> String? {
        switch milestone {
        case 7: return "Streak Freeze"
        case 30: return "Advanced Streak Analytics"
        case 100: return "Streak Hall of Fame"
        default: return nil
        }
    }
    
    private func getEnergyOptimizerFeature(milestone: Int) -> String? {
        switch milestone {
        case 70: return "Energy Prediction"
        case 80: return "Smart Energy Scheduling"
        case 90: return "Energy Master Mode"
        default: return nil
        }
    }
    
    private func getSystemMasterFeature(stage: LearningJourneyStage) -> String? {
        switch stage {
        case .beginner: return "Basic Insights"
        case .intermediate: return "Advanced Analytics"
        case .advanced: return "Predictive Features"
        case .expert: return "All Features Unlocked"
        default: return nil
        }
    }
    
    // MARK: - Persistence
    private func saveAchievements() {
        // Save primary achievements
        if let data = try? JSONEncoder().encode(primaryAchievements) {
            UserDefaults.standard.set(data, forKey: Keys.primaryAchievements)
        }
        
        // Save supporting achievements
        if let data = try? JSONEncoder().encode(supportingAchievements) {
            UserDefaults.standard.set(data, forKey: Keys.supportingAchievements)
        }
        
        // Save learning stage
        UserDefaults.standard.set(learningStage.rawValue, forKey: Keys.learningStage)
    }
    
    private func loadAchievements() {
        // Load primary achievements
        if let data = UserDefaults.standard.data(forKey: Keys.primaryAchievements),
           let achievements = try? JSONDecoder().decode([PrimaryAchievement].self, from: data) {
            primaryAchievements = achievements
        }
        
        // Load supporting achievements
        if let data = UserDefaults.standard.data(forKey: Keys.supportingAchievements),
           let achievements = try? JSONDecoder().decode([SupportingAchievement].self, from: data) {
            supportingAchievements = achievements
        }
        
        // Load learning stage
        if let stageString = UserDefaults.standard.string(forKey: Keys.learningStage),
           let stage = LearningJourneyStage(rawValue: stageString) {
            learningStage = stage
        }
    }
    
    // MARK: - Public Methods
    func getUnlockedFeatures() -> [String] {
        var features: [String] = []
        
        // Add features from primary achievements
        for achievement in primaryAchievements {
            if let feature = achievement.unlocksFeature {
                features.append(feature)
            }
        }
        
        // Add features from supporting achievements
        for achievement in supportingAchievements {
            if let feature = achievement.unlocksFeature {
                features.append(feature)
            }
        }
        
        return features
    }
    
    func isFeatureUnlocked(_ feature: String) -> Bool {
        return getUnlockedFeatures().contains(feature)
    }
    
    func getAchievementSummary() -> AchievementSummary {
        return AchievementSummary(
            primaryAchievements: primaryAchievements.count,
            supportingAchievements: supportingAchievements.count,
            learningStage: learningStage,
            unlockedFeatures: getUnlockedFeatures().count
        )
    }
}

// MARK: - Achievement Models

protocol Achievement: Identifiable, Codable {
    var id: String { get }
    var title: String { get }
    var description: String { get }
    var progress: Double { get }
    var isUnlocked: Bool { get }
    var unlockedAt: Date { get }
    var unlocksFeature: String? { get }
}

struct PrimaryAchievement: Achievement {
    let id: String
    let type: PrimaryAchievementType
    let title: String
    let description: String
    let progress: Double
    let isUnlocked: Bool
    let unlockedAt: Date
    let unlocksFeature: String?
}

struct SupportingAchievement: Achievement {
    let id: String
    let type: SupportingAchievementType
    let title: String
    let description: String
    let progress: Double
    let isUnlocked: Bool
    let unlockedAt: Date
    let unlocksFeature: String?
}

struct PrimaryAchievementType: Codable {
    let goal: UserGoal
    
    init(goal: UserGoal) {
        self.goal = goal
    }
}

enum SupportingAchievementType: String, Codable {
    case dataQuality = "data_quality"
    case consistency = "consistency"
    case energyOptimizer = "energy_optimizer"
    case systemMaster = "system_master"
}

struct AchievementCelebration {
    let achievement: any Achievement
    let timestamp: Date
}

struct AchievementSummary {
    let primaryAchievements: Int
    let supportingAchievements: Int
    let learningStage: LearningJourneyStage
    let unlockedFeatures: Int
}
