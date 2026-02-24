import Foundation
import SwiftUI
import Combine

// MARK: - Achievement Progress Manager
/// Consolidates all achievement and progress systems into a single, cohesive framework
/// Implements the goal-centric achievement hierarchy with supporting achievements
/// Manages XP, levels, achievements, streaks, and unified progress tracking
class AchievementProgressManager: ObservableObject {
    static let shared = AchievementProgressManager()

    // MARK: - Published Properties
    @Published var primaryAchievements: [PrimaryAchievement] = []
    @Published var supportingAchievements: [SupportingAchievement] = []
    @Published var learningStage: LearningJourneyStage = .newcomer
    @Published var showCelebration: Bool = false
    @Published var currentCelebration: AchievementCelebration?
    
    // Celebration Coordinator
    private let celebrationCoordinator = CelebrationCoordinator.shared

    // Unified Progress (merged from UnifiedProgressManager)
    @Published var userProgress: UnifiedUserProgress

    // MARK: - Dependencies
    private weak var focusBlockManager: FocusBlockManager?
    private weak var energyProfileManager: EnergyDataManager?
    private let streakManager = StreakManager.shared
    private let xpSystem = XPLevelSystem.shared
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
        self.userProgress = UnifiedUserProgress()
        loadAchievements()
        setupObservers()
        updateUnifiedProgress()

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
    
    func setEnergyDataManager(_ manager: EnergyDataManager) {
        self.energyProfileManager = manager
    }

    private func setupObservers() {
        // Listen for focus block changes
        NotificationCenter.default.publisher(for: NSNotification.Name("FocusBlocksChanged"))
            .sink { [weak self] _ in
                self?.checkAllAchievements()
            }
            .store(in: &cancellables)

        // Goals feature removed - no goal change listener needed

        // Listen for streak changes
        streakManager.$currentStreak
            .sink { [weak self] _ in
                self?.checkAllAchievements()
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)

        // Listen for XP system changes (unified progress)
        xpSystem.$userProgress
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)

        // Listen for achievement changes (unified progress)
        $primaryAchievements
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)

        $supportingAchievements
            .sink { [weak self] _ in
                self?.updateUnifiedProgress()
            }
            .store(in: &cancellables)
    }

    // MARK: - Achievement Checking
    func checkAllAchievements() {
        checkPrimaryAchievements()
        checkSupportingAchievements()
        checkLearningProgression()
    }

    // MARK: - Primary Achievements (Goals feature removed)
    private func checkPrimaryAchievements() {
        // Goals feature removed - no primary achievements to check
    }

    private func checkGoalAchievements(for goal: Any, focusBlockManager: FocusBlockManager) {
        // Goals feature removed - method kept for compatibility but does nothing
        return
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

    private func checkEnergyOptimizerAchievements(blocks: [FocusBlock]) {
        guard !blocks.isEmpty, let _ = focusBlockManager else { return }

        // Calculate energy alignment score
        var totalAlignment = 0.0
        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyProfileManager?.getTCMEnergyScore(for: hour) ?? 3.0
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

        // For backward compatibility, also set current celebration
        currentCelebration = celebration
        showCelebration = true
        
        // Queue celebration through coordinator
        celebrationCoordinator.queueCelebration(.achievement(achievement))
        
        // Post notification for other systems
        NotificationCenter.default.post(
            name: NSNotification.Name("AchievementUnlocked"),
            object: achievement
        )
    }

    // MARK: - Helper Methods (Goals feature removed)
    private func getGoalMilestoneTitle(goal: Any, milestone: Int) -> String {
        // Goals feature removed
        return "Milestone \(milestone)%"
    }

    private func getGoalMilestoneDescription(goal: Any, milestone: Int) -> String {
        // Goals feature removed
        return "Milestone achieved"
    }

    private func getGoalMilestoneFeature(goal: Any, milestone: Int) -> String? {
        // Goals feature removed
        return nil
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

    // MARK: - Unified Progress Methods (merged from UnifiedProgressManager)

    /// Update unified progress by aggregating all system data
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
            self.userProgress.primaryAchievements = self.primaryAchievements
            self.userProgress.supportingAchievements = self.supportingAchievements
            self.userProgress.activePrimaryGoals = self.getActivePrimaryGoals()
            self.userProgress.activeSupportingTools = self.getActiveSupportingTools()

            // Update Streak info
            self.userProgress.currentStreak = self.streakManager.currentStreak
            self.userProgress.streakBonus = self.getStreakBonus()

            // Update Learning Journey info
            self.userProgress.learningStage = self.learningStage
            self.userProgress.learningProgress = self.getLearningProgress()

            // Update overall progress summary
            self.userProgress.overallProgress = self.calculateOverallProgress()
        }
    }

    private func getActivePrimaryGoals() -> [UnifiedGoalProgress] {
        // Goals feature removed - return empty array
        return []
    }

    private func getActiveSupportingTools() -> [UnifiedToolProgress] {
        var tools: [UnifiedToolProgress] = []

        // Get completed blocks for calculations
        let completedBlocks = focusBlockManager?.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        } ?? []

        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)

        // Data Quality Master - based on actual quality blocks
        let dataQualityTarget = 10 // First milestone
        let dataQualityProgress = min(100.0, Double(qualityAssessment.qualityBlocks) / Double(dataQualityTarget) * 100.0)
        tools.append(UnifiedToolProgress(
            tool: .dataQuality,
            progress: dataQualityProgress,
            currentValue: qualityAssessment.qualityBlocks,
            targetValue: dataQualityTarget
        ))

        // Consistency Builder (Streak)
        tools.append(UnifiedToolProgress(
            tool: .consistency,
            progress: min(100.0, Double(streakManager.currentStreak) / 7.0 * 100.0),
            currentValue: streakManager.currentStreak,
            targetValue: 7
        ))

        // Energy Optimizer - based on energy optimization score
        let energyOptimizationScore = getEnergyOptimizationScore(blocks: completedBlocks)
        let energyTarget = 80
        let energyProgress = min(100.0, Double(energyOptimizationScore) / Double(energyTarget) * 100.0)
        tools.append(UnifiedToolProgress(
            tool: .energyOptimizer,
            progress: energyProgress,
            currentValue: energyOptimizationScore,
            targetValue: energyTarget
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

    private func getEnergyOptimizationScore(blocks: [FocusBlock]) -> Int {
        // Use quality assessment to get only quality blocks for energy score
        let qualityBlocks = blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return Int(duration / 60) >= 15 // Minimum duration in minutes
        }

        guard !qualityBlocks.isEmpty else { return 0 }

        // Calculate alignment score: how well activities match energy levels
        var totalAlignmentScore = 0.0
        var scoredBlocks = 0

        for block in qualityBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyProfileManager?.getTCMEnergyScore(for: hour) ?? 0.0
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)

            // Calculate alignment (0-1 scale)
            // Perfect alignment: reported energy matches TCM energy
            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0)) // 6.0 is max energy level

            totalAlignmentScore += alignment
            scoredBlocks += 1
        }

        let averageAlignment = totalAlignmentScore / Double(scoredBlocks)
        return Int(averageAlignment * 100)
    }

    private func getStreakBonus() -> Double {
        // Streak bonus: 1.0x base, +0.1x per day, max 2.0x
        return min(2.0, 1.0 + Double(streakManager.currentStreak) * 0.1)
    }

    private func getLearningProgress() -> Double {
        // Calculate learning progress based on current stage
        switch learningStage {
        case .newcomer: return 0.0
        case .beginner: return 20.0
        case .intermediate: return 40.0
        case .advanced: return 70.0
        case .expert: return 100.0
        }
    }

    private func calculateOverallProgress() -> Double {
        // Weighted average of all progress components
        let xpProgress = self.userProgress.progressToNextLevel * 0.3
        let goalProgress = self.userProgress.activePrimaryGoals.isEmpty ? 0.0 :
            self.userProgress.activePrimaryGoals.map { $0.progress }.reduce(0, +) / Double(self.userProgress.activePrimaryGoals.count) * 0.4
        let toolProgress = self.userProgress.activeSupportingTools.isEmpty ? 0.0 :
            self.userProgress.activeSupportingTools.map { $0.progress }.reduce(0, +) / Double(self.userProgress.activeSupportingTools.count) * 0.2
        let learningProgress = self.userProgress.learningProgress * 0.1

        return xpProgress + goalProgress + toolProgress + learningProgress
    }

    func refreshProgress() {
        updateUnifiedProgress()
    }

    func getNextMilestone() -> String {
        // Return the next closest milestone across all systems
        if self.userProgress.xpToNextLevel <= 50 {
            return "\(self.userProgress.xpToNextLevel) XP to Level \(self.userProgress.currentLevel + 1)"
        } else if let nextTool = self.userProgress.activeSupportingTools.first(where: { $0.progress < 100 }) {
            return "\(nextTool.targetValue - nextTool.currentValue) more for \(nextTool.tool.displayName)"
        } else {
            return "Continue your journey!"
        }
    }
    
    func getLatestUnlockedAchievement() -> (any Achievement)? {
        // Get the most recently unlocked achievement
        let allAchievements: [any Achievement] = primaryAchievements.map { $0 as any Achievement } + supportingAchievements.map { $0 as any Achievement }
        let unlockedAchievements = allAchievements.filter { $0.isUnlocked }
        
        return unlockedAchievements.max { $0.unlockedAt < $1.unlockedAt }
    }
    
    func dismissCelebration() {
        showCelebration = false
        currentCelebration = nil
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

// MARK: - Unified Goal Progress (Goals feature removed)

struct UnifiedGoalProgress: Equatable {
    // Goals feature removed - keeping struct for compatibility but all fields removed
    let progress: Double = 0.0
    let isBaselineEstablished: Bool = false
    let currentValue: Double = 0.0
    let baselineValue: Double = 0.0
}

// MARK: - Unified Tool Progress

struct UnifiedToolProgress: Equatable {
    let tool: SupportingAchievementType
    let progress: Double
    let currentValue: Int
    let targetValue: Int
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
    // Goals feature removed - keeping struct for compatibility
    let goalId: String

    init(goal: Any) {
        // Goals feature removed
        self.goalId = ""
    }
}

enum SupportingAchievementType: String, Codable {
    case dataQuality = "data_quality"
    case consistency = "consistency"
    case energyOptimizer = "energy_optimizer"
    case systemMaster = "system_master"
}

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
