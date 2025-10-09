import Foundation
import SwiftUI
import Combine

// MARK: - Goal Manager
/// Manages user goals, baselines, and progress tracking
class GoalManager: ObservableObject {
    static let shared = GoalManager()

    @Published var selectedGoals: Set<UserGoal> = []
    @Published var goalProgresses: [UserGoal: GoalProgress] = [:]

    private weak var focusBlockManager: FocusBlockManager?
    private let streakManager = StreakManager.shared
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Constants

    private enum Keys {
        static let selectedGoals = "userSelectedGoals_v2"
        static let goalProgresses = "goalProgresses_v2"
        static let lastWeeklyUpdate = "lastWeeklyGoalUpdate"
    }

    private let minimumBlocksForBaseline = 5

    // MARK: - Initialization

    private init() {
        loadGoals()
        loadProgresses()
    }

    // MARK: - Setup

    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
        setupObservers()
    }

    // MARK: - Goal Selection

    func selectGoal(_ goal: UserGoal) {
        selectedGoals.insert(goal)

        // Initialize progress tracking if not exists
        if goalProgresses[goal] == nil {
            goalProgresses[goal] = GoalProgress(goal: goal)
        }

        saveGoals()
        saveProgresses()

        // Check if we can establish baseline
        checkAndEstablishBaseline(for: goal)
    }

    func deselectGoal(_ goal: UserGoal) {
        selectedGoals.remove(goal)
        saveGoals()
    }

    func toggleGoal(_ goal: UserGoal) {
        if selectedGoals.contains(goal) {
            deselectGoal(goal)
        } else {
            selectGoal(goal)
        }
    }

    func hasGoal(_ goal: UserGoal) -> Bool {
        return selectedGoals.contains(goal)
    }

    // MARK: - Baseline Establishment

    /// Check if baseline can be established for a goal (requires quality focus blocks)
    func canEstablishBaseline(for goal: UserGoal) -> Bool {
        guard let focusBlockManager = focusBlockManager else { return false }
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        // Use quality assessment to ensure meaningful baseline
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        return qualityAssessment.tier1Eligible // Requires 3+ quality blocks with 2+ hours
    }

    /// Establish baseline metrics for a goal
    func checkAndEstablishBaseline(for goal: UserGoal) {
        guard var progress = goalProgresses[goal], !progress.baselineEstablished else { return }
        guard canEstablishBaseline(for: goal) else { return }

        let baseline = calculateBaselineMetrics()
        progress.baselineEstablished = true
        progress.baselineDate = Date()
        progress.baselineMetrics = baseline
        progress.currentMetrics = calculateCurrentMetrics()

        goalProgresses[goal] = progress
        saveProgresses()

        AppLogger.success("Baseline established for goal: \(goal.rawValue)", category: .general)
    }

    /// Get baseline progress for display
    func getBaselineProgress(for goal: UserGoal) -> (current: Int, required: Int) {
        guard let focusBlockManager = focusBlockManager else {
            return (current: 0, required: 3) // Minimum 3 quality blocks
        }
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        // Use quality assessment for progress tracking
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        let required = qualityAssessment.tier1Eligible ? 3 : 3 // Always require 3 quality blocks minimum
        
        return (current: min(qualityAssessment.qualityBlocks, required), required: required)
    }

    // MARK: - Metrics Calculation

    private func calculateBaselineMetrics() -> BaselineMetrics {
        guard let focusBlockManager = focusBlockManager else {
            return BaselineMetrics(
                captureDate: Date(),
                focusBlockCount: 0,
                energyOptimizationScore: 0,
                energyCrashFrequency: 0,
                peakHourUtilization: 0,
                peakHourPerformanceQuality: 0,
                completionRate: 0,
                currentStreak: 0,
                balanceScore: 50,
                workEnergyRatio: 0.5
            )
        }

        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }

        return BaselineMetrics(
            captureDate: Date(),
            focusBlockCount: completedBlocks.count,
            energyOptimizationScore: calculateEnergyOptimizationScore(blocks: completedBlocks),
            energyCrashFrequency: calculateEnergyCrashFrequency(blocks: completedBlocks),
            peakHourUtilization: calculatePeakHourUtilization(blocks: completedBlocks),
            peakHourPerformanceQuality: calculatePeakHourPerformanceQuality(blocks: completedBlocks),
            completionRate: calculateCompletionRate(),
            currentStreak: streakManager.currentStreak,
            balanceScore: calculateBalanceScore(blocks: completedBlocks),
            workEnergyRatio: calculateWorkEnergyRatio(blocks: completedBlocks)
        )
    }

    private func calculateCurrentMetrics() -> CurrentMetrics {
        guard let focusBlockManager = focusBlockManager else {
            return CurrentMetrics(
                updateDate: Date(),
                focusBlockCount: 0,
                energyOptimizationScore: 0,
                energyCrashFrequency: 0,
                peakHourUtilization: 0,
                peakHourPerformanceQuality: 0,
                completionRate: 0,
                currentStreak: 0,
                balanceScore: 50,
                workEnergyRatio: 0.5
            )
        }

        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }

        return CurrentMetrics(
            updateDate: Date(),
            focusBlockCount: completedBlocks.count,
            energyOptimizationScore: calculateEnergyOptimizationScore(blocks: completedBlocks),
            energyCrashFrequency: calculateEnergyCrashFrequency(blocks: completedBlocks),
            peakHourUtilization: calculatePeakHourUtilization(blocks: completedBlocks),
            peakHourPerformanceQuality: calculatePeakHourPerformanceQuality(blocks: completedBlocks),
            completionRate: calculateCompletionRate(),
            currentStreak: streakManager.currentStreak,
            balanceScore: calculateBalanceScore(blocks: completedBlocks),
            workEnergyRatio: calculateWorkEnergyRatio(blocks: completedBlocks)
        )
    }

    // MARK: - Individual Metric Calculations

    private func calculateEnergyOptimizationScore(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        guard !blocks.isEmpty, let focusBlockManager = focusBlockManager else { return 0.0 }

        var totalAlignment = 0.0

        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = focusBlockManager.getTCMEnergyScore(for: hour)
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)

            // Calculate alignment (0-1 scale)
            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0))

            totalAlignment += alignment
        }

        return (totalAlignment / Double(blocks.count)) * 100.0
    }

    private func calculateEnergyCrashFrequency(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        guard blocks.count >= 2 else { return 0.0 }

        let sortedBlocks = blocks.sorted { $0.startTime < $1.startTime }
        var crashes = 0

        for i in 1..<sortedBlocks.count {
            let previousEnergy = Double(sortedBlocks[i-1].reportedEnergyLevel ?? 0)
            let currentEnergy = Double(sortedBlocks[i].reportedEnergyLevel ?? 0)

            // Crash = energy drop of 2+ levels
            if previousEnergy - currentEnergy >= 2.0 {
                crashes += 1
            }
        }

        return Double(crashes) / Double(blocks.count) * 100.0
    }

    private func calculatePeakHourUtilization(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        let peakHours = identifyPeakHours(blocks: blocks)
        guard !peakHours.isEmpty else { return 0.0 }

        let blocksInPeakHours = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return peakHours.contains(hour)
        }

        return Double(blocksInPeakHours.count) / Double(blocks.count) * 100.0
    }

    private func calculatePeakHourPerformanceQuality(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        let peakHours = identifyPeakHours(blocks: blocks)
        guard !peakHours.isEmpty else { return 0.0 }

        let peakBlocks = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return peakHours.contains(hour)
        }

        guard !peakBlocks.isEmpty else { return 0.0 }

        let averageEnergyInPeak = peakBlocks.reduce(0.0) { sum, block in
            sum + Double(block.reportedEnergyLevel ?? 0)
        } / Double(peakBlocks.count)

        return (averageEnergyInPeak / 6.0) * 100.0
    }

    private func identifyPeakHours(blocks: [FocusBlockManager.FocusBlock]) -> Set<Int> {
        var hourEnergies: [Int: (total: Double, count: Int)] = [:]

        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energy = Double(block.reportedEnergyLevel ?? 0)

            if let existing = hourEnergies[hour] {
                hourEnergies[hour] = (existing.total + energy, existing.count + 1)
            } else {
                hourEnergies[hour] = (energy, 1)
            }
        }

        let hourAverages = hourEnergies.mapValues { $0.total / Double($0.count) }
        let sortedHours = hourAverages.sorted { $0.value > $1.value }

        // Top 3 hours are considered "peak"
        return Set(sortedHours.prefix(3).map { $0.key })
    }

    private func calculateCompletionRate() -> Double {
        guard let focusBlockManager = focusBlockManager else { return 0.0 }
        let allBlocks = focusBlockManager.focusBlocks
        guard !allBlocks.isEmpty else { return 0.0 }

        let completed = allBlocks.filter { $0.status == .completed }.count
        return Double(completed) / Double(allBlocks.count) * 100.0
    }

    private func calculateBalanceScore(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        // Simplified balance score based on energy distribution
        // In a real implementation, this would consider work vs. personal categorization
        guard !blocks.isEmpty else { return 50.0 }

        let morningBlocks = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return hour >= 6 && hour < 12
        }.count

        let afternoonBlocks = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return hour >= 12 && hour < 18
        }.count

        let eveningBlocks = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return hour >= 18 && hour < 22
        }.count

        let total = morningBlocks + afternoonBlocks + eveningBlocks
        guard total > 0 else { return 50.0 }

        // Balance = how evenly distributed across time periods
        let idealDistribution = Double(total) / 3.0
        let variance = [
            abs(Double(morningBlocks) - idealDistribution),
            abs(Double(afternoonBlocks) - idealDistribution),
            abs(Double(eveningBlocks) - idealDistribution)
        ].reduce(0, +) / 3.0

        let normalizedVariance = variance / idealDistribution
        return max(0, min(100, (1.0 - normalizedVariance) * 100.0))
    }

    private func calculateWorkEnergyRatio(blocks: [FocusBlockManager.FocusBlock]) -> Double {
        // Simplified ratio assuming work blocks are during typical work hours
        let workHourBlocks = blocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return hour >= 9 && hour < 17
        }.count

        guard !blocks.isEmpty else { return 0.5 }
        return Double(workHourBlocks) / Double(blocks.count)
    }

    // MARK: - Progress Updates

    func updateProgress(for goal: UserGoal) {
        guard var progress = goalProgresses[goal], progress.baselineEstablished else { return }

        progress.currentMetrics = calculateCurrentMetrics()
        goalProgresses[goal] = progress
        saveProgresses()
    }

    func updateAllGoalProgress() {
        for goal in selectedGoals {
            updateProgress(for: goal)
        }
    }

    // MARK: - Weekly Updates

    func checkAndPerformWeeklyUpdate() {
        let lastUpdate = UserDefaults.standard.object(forKey: Keys.lastWeeklyUpdate) as? Date ?? Date.distantPast
        let daysSinceUpdate = Calendar.current.dateComponents([.day], from: lastUpdate, to: Date()).day ?? 0

        guard daysSinceUpdate >= 7 else { return }

        performWeeklyUpdate()
        UserDefaults.standard.set(Date(), forKey: Keys.lastWeeklyUpdate)
    }

    private func performWeeklyUpdate() {
        for goal in selectedGoals {
            guard var progress = goalProgresses[goal], progress.baselineEstablished else { continue }

            // Update current metrics
            progress.currentMetrics = calculateCurrentMetrics()

            // Create weekly snapshot
            let calendar = Calendar.current
            let now = Date()
            guard let weekStart = calendar.date(byAdding: .day, value: -7, to: now) else {
                AppLogger.error("Failed to calculate week start date", category: .general)
                return
            }
            let progressPercentage = progress.calculateProgressPercentage()

            let snapshot = WeeklyProgressSnapshot(
                weekStartDate: weekStart,
                weekEndDate: now,
                progressPercentage: progressPercentage,
                keyAchievements: generateKeyAchievements(for: goal, progress: progress),
                improvementAreas: generateImprovementAreas(for: goal, progress: progress)
            )

            progress.weeklyProgress.append(snapshot)

            // Keep only last 12 weeks
            if progress.weeklyProgress.count > 12 {
                progress.weeklyProgress = Array(progress.weeklyProgress.suffix(12))
            }

            goalProgresses[goal] = progress
        }

        saveProgresses()
        AppLogger.success("Weekly goal progress updated for \(selectedGoals.count) goals", category: .general)
    }

    private func generateKeyAchievements(for goal: UserGoal, progress: GoalProgress) -> [String] {
        var achievements: [String] = []

        guard let current = progress.currentMetrics, let baseline = progress.baselineMetrics else {
            return achievements
        }

        switch goal {
        case .energyOptimization:
            if current.energyOptimizationScore > baseline.energyOptimizationScore {
                achievements.append("Improved energy alignment by \(Int(current.energyOptimizationScore - baseline.energyOptimizationScore))%")
            }
        case .peakPerformance:
            if current.peakHourUtilization > baseline.peakHourUtilization {
                achievements.append("Increased peak hour usage by \(Int(current.peakHourUtilization - baseline.peakHourUtilization))%")
            }
        case .focusConsistency:
            if current.currentStreak > baseline.currentStreak {
                achievements.append("Grew streak from \(baseline.currentStreak) to \(current.currentStreak) days")
            }
        case .workLifeBalance:
            if current.balanceScore > baseline.balanceScore {
                achievements.append("Improved balance score by \(Int(current.balanceScore - baseline.balanceScore))%")
            }
        }

        return achievements
    }

    private func generateImprovementAreas(for goal: UserGoal, progress: GoalProgress) -> [String] {
        var areas: [String] = []

        guard let current = progress.currentMetrics else {
            return areas
        }

        switch goal {
        case .energyOptimization:
            if current.energyCrashFrequency > 20 {
                areas.append("Reduce energy crashes with better scheduling")
            }
        case .peakPerformance:
            if current.peakHourUtilization < 50 {
                areas.append("Schedule more important tasks during peak hours")
            }
        case .focusConsistency:
            if current.completionRate < 70 {
                areas.append("Aim for 80%+ focus block completion rate")
            }
        case .workLifeBalance:
            if abs(current.workEnergyRatio - 0.6) > 0.2 {
                areas.append("Rebalance work and personal time")
            }
        }

        return areas
    }

    // MARK: - Persistence

    private func saveGoals() {
        let goalStrings = selectedGoals.map { $0.rawValue }
        if let data = try? JSONEncoder().encode(goalStrings) {
            UserDefaults.standard.set(data, forKey: Keys.selectedGoals)
        }
    }

    private func loadGoals() {
        guard let data = UserDefaults.standard.data(forKey: Keys.selectedGoals),
              let goalStrings = try? JSONDecoder().decode([String].self, from: data) else {
            return
        }

        selectedGoals = Set(goalStrings.compactMap { UserGoal(rawValue: $0) })
    }

    private func saveProgresses() {
        if let data = try? JSONEncoder().encode(goalProgresses) {
            UserDefaults.standard.set(data, forKey: Keys.goalProgresses)
        }
    }

    private func loadProgresses() {
        guard let data = UserDefaults.standard.data(forKey: Keys.goalProgresses),
              let progresses = try? JSONDecoder().decode([UserGoal: GoalProgress].self, from: data) else {
            return
        }

        goalProgresses = progresses
    }

    // MARK: - Observers

    private func setupObservers() {
        // Update progress when focus blocks change
        NotificationCenter.default.publisher(for: NSNotification.Name("FocusBlocksChanged"))
            .sink { [weak self] _ in
                self?.updateAllGoalProgress()
                self?.checkAndEstablishBaselinesForAllGoals()
            }
            .store(in: &cancellables)
    }

    private func checkAndEstablishBaselinesForAllGoals() {
        for goal in selectedGoals {
            checkAndEstablishBaseline(for: goal)
        }
    }

    // MARK: - Reset

    func resetAllGoals() {
        selectedGoals.removeAll()
        goalProgresses.removeAll()
        saveGoals()
        saveProgresses()
    }
}
