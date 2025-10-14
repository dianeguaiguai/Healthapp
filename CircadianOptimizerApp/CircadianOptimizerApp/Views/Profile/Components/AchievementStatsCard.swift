import SwiftUI

// MARK: - Achievement Stats Card
/// Displays key achievement statistics for the user
struct AchievementStatsCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @State private var showingStatsDetail = false

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "chart.bar.fill")
                        .foregroundColor(.emeraldGreen)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Achievement Stats")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Your progress at a glance")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // View Details button
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showingStatsDetail = true
                    }) {
                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                            .font(.caption)
                    }
                }

                // Stats Grid
                HStack(spacing: 12) {
                    // Focus Blocks
                    StatColumn(
                        icon: "checkmark.circle.fill",
                        value: "\(getCompletedBlocksCount())",
                        label: "Focus Blocks",
                        color: .emeraldGreen
                    )

                    Divider()

                    // Current Streak
                    StatColumn(
                        icon: "flame.fill",
                        value: "\(streakManager.currentStreak)",
                        label: "Day Streak",
                        color: .orange
                    )

                    Divider()

                    // Energy Score
                    StatColumn(
                        icon: "bolt.fill",
                        value: "\(getEnergyOptimizationScore())%",
                        label: "Energy Score",
                        color: .blue
                    )
                }
                .frame(height: 70)
                
                // Achievement Progress Section
                AchievementProgressSection()
                
                // Quality Requirements Info
                QualityRequirementsBanner()
            }
            .padding(20)
        }
        .sheet(isPresented: $showingStatsDetail) {
            AchievementStatsDetailModal()
                .environmentObject(focusBlockManager)
        }
    }

    // MARK: - Helper Functions

    private func getCompletedBlocksCount() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        return qualityAssessment.qualityBlocks
    }

    private func getEnergyOptimizationScore() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        // Use quality assessment to get only quality blocks for energy score
        let qualityBlocks = completedBlocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return Int(duration / 60) >= QualityConfiguration.shared.minimumDurationMinutes
        }

        guard !qualityBlocks.isEmpty else { return 0 }

        // Calculate alignment score: how well activities match energy levels
        var totalAlignmentScore = 0.0
        var scoredBlocks = 0

        for block in qualityBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = focusBlockManager.getTCMEnergyScore(for: hour)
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
}

// MARK: - Stat Column Component

struct StatColumn: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.title3)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.primary)

            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Achievement Stats Detail Modal

struct AchievementStatsDetailModal: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Focus Blocks Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.emeraldGreen)
                                .font(.title2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Focus Blocks")
                                    .font(.title3)
                                    .fontWeight(.bold)

                                Text("Your productivity journey")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()
                        }

                        // Focus Blocks Stats Grid
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            DetailStatBox(
                                label: "Completed",
                                value: "\(getCompletedBlocksCount())",
                                icon: "checkmark.circle.fill",
                                color: .emeraldGreen
                            )

                            DetailStatBox(
                                label: "In Progress",
                                value: "\(getInProgressBlocksCount())",
                                icon: "clock.fill",
                                color: .blue
                            )

                            DetailStatBox(
                                label: "Total Hours",
                                value: "\(getTotalFocusHours())",
                                icon: "timer",
                                color: .orange
                            )

                            DetailStatBox(
                                label: "This Week",
                                value: "\(getThisWeekBlocksCount())",
                                icon: "calendar",
                                color: .purple
                            )
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Streak Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "flame.fill")
                                .foregroundColor(.orange)
                                .font(.title2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Streak Progress")
                                    .font(.title3)
                                    .fontWeight(.bold)

                                Text("Consistency is key")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()
                        }

                        // Streak Stats Grid
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                            DetailStatBox(
                                label: "Current Streak",
                                value: "\(streakManager.currentStreak)",
                                icon: "flame.fill",
                                color: .orange
                            )

                            DetailStatBox(
                                label: "Longest Streak",
                                value: "\(streakManager.longestStreak)",
                                icon: "trophy.fill",
                                color: .yellow
                            )

                            DetailStatBox(
                                label: "Total Active Days",
                                value: "\(getTotalActiveDays())",
                                icon: "calendar.badge.checkmark",
                                color: .green
                            )

                            DetailStatBox(
                                label: "Freeze Available",
                                value: streakManager.streakFreezeAvailable ? "Yes" : "No",
                                icon: "shield.fill",
                                color: streakManager.streakFreezeAvailable ? .emeraldGreen : .gray
                            )
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Energy Optimization Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "bolt.fill")
                                .foregroundColor(.blue)
                                .font(.title2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Energy Optimization")
                                    .font(.title3)
                                    .fontWeight(.bold)

                                Text("How well you align with your energy")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()
                        }

                        // Energy Score Display
                        VStack(spacing: 12) {
                            let score = getEnergyOptimizationScore()

                            ZStack {
                                Circle()
                                    .stroke(Color.gray.opacity(0.2), lineWidth: 12)

                                Circle()
                                    .trim(from: 0, to: Double(score) / 100.0)
                                    .stroke(
                                        getScoreColor(score: score),
                                        style: StrokeStyle(lineWidth: 12, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .animation(.easeInOut(duration: 0.5), value: score)

                                VStack(spacing: 4) {
                                    Text("\(score)%")
                                        .font(.system(size: 42, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)

                                    Text(getScoreLabel(score: score))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .frame(width: 140, height: 140)

                            Text(getScoreDescription(score: score))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                .padding()
            }
            .navigationTitle("Achievement Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    // MARK: - Helper Functions

    private func getCompletedBlocksCount() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        return qualityAssessment.qualityBlocks
    }

    private func getInProgressBlocksCount() -> Int {
        return focusBlockManager.focusBlocks.filter { $0.status == .active }.count
    }

    private func getTotalFocusHours() -> Int {
        let totalMinutes = focusBlockManager.focusBlocks
            .filter { $0.status == .completed }
            .reduce(0) { sum, block in
                let duration = Int(block.endTime.timeIntervalSince(block.startTime) / 60)
                return sum + duration
            }
        return totalMinutes / 60
    }

    private func getThisWeekBlocksCount() -> Int {
        let calendar = Calendar.current
        let now = Date()
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) else {
            return 0
        }

        return focusBlockManager.focusBlocks.filter { block in
            block.status == .completed && block.startTime >= weekStart
        }.count
    }

    private func getTotalActiveDays() -> Int {
        let activeDates = Set(
            focusBlockManager.focusBlocks
                .filter { $0.status == .completed }
                .map { Calendar.current.startOfDay(for: $0.startTime) }
        )
        return activeDates.count
    }

    private func getEnergyOptimizationScore() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }

        guard !completedBlocks.isEmpty else { return 0 }

        var totalAlignmentScore = 0.0
        var scoredBlocks = 0

        for block in completedBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = focusBlockManager.getTCMEnergyScore(for: hour)
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)

            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0))

            totalAlignmentScore += alignment
            scoredBlocks += 1
        }

        let averageAlignment = totalAlignmentScore / Double(scoredBlocks)
        return Int(averageAlignment * 100)
    }

    private func getScoreColor(score: Int) -> Color {
        if score >= 80 {
            return .emeraldGreen
        } else if score >= 60 {
            return .blue
        } else if score >= 40 {
            return .orange
        } else {
            return .red
        }
    }

    private func getScoreLabel(score: Int) -> String {
        if score >= 80 {
            return "Excellent"
        } else if score >= 60 {
            return "Good"
        } else if score >= 40 {
            return "Fair"
        } else {
            return "Needs Work"
        }
    }

    private func getScoreDescription(score: Int) -> String {
        if score >= 80 {
            return "You're excellent at aligning activities with your energy levels!"
        } else if score >= 60 {
            return "You're doing well! Keep tracking to optimize further."
        } else if score >= 40 {
            return "You're making progress. Try scheduling demanding tasks during peak energy."
        } else {
            return "Complete more focus blocks with feedback to improve your score."
        }
    }
}

// MARK: - Detail Stat Box Component

struct DetailStatBox: View {
    let label: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.title2)

            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)

            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

// MARK: - Achievement Progress Section
struct AchievementProgressSection: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "trophy.fill")
                    .foregroundColor(.orange)
                    .font(.caption)
                
                Text("Achievement Progress")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            
            // Next Achievements Preview
            VStack(spacing: 8) {
                ForEach(getNextAchievements(), id: \.id) { achievement in
                    AchievementProgressRow(achievement: achievement)
                }
            }
        }
        .padding(.top, 8)
    }
    
    private func getNextAchievements() -> [AchievementPreview] {
        var achievements: [AchievementPreview] = []
        
        // Get primary achievements (goals)
        for goal in goalManager.selectedGoals {
            if let progress = goalManager.goalProgresses[goal],
               progress.baselineEstablished {
                let improvementPercentage = progress.calculateProgressPercentage()
                let milestones = [10, 25, 50, 100]
                
                for milestone in milestones {
                    if improvementPercentage < milestone {
                        let achievementId = "\(goal.rawValue)_\(milestone)percent"
                        
                        // Check if not already achieved
                        if !achievementManager.primaryAchievements.contains(where: { $0.id == achievementId }) {
                            let progressToNext = milestone - improvementPercentage
                            achievements.append(AchievementPreview(
                                id: achievementId,
                                title: getGoalMilestoneTitle(goal: goal, milestone: milestone),
                                progress: Double(improvementPercentage),
                                target: Double(milestone),
                                progressToNext: Double(progressToNext),
                                type: .primary,
                                icon: goal.icon,
                                color: goal.color
                            ))
                            break // Only show next milestone for each goal
                        }
                    }
                }
            }
        }
        
        // Get supporting achievements
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        
        // Data Quality Master
        let dataQualityMilestones = [10, 50, 100, 500]
        for milestone in dataQualityMilestones {
            if qualityAssessment.qualityBlocks < milestone {
                let achievementId = "data_quality_\(milestone)"
                if !achievementManager.supportingAchievements.contains(where: { $0.id == achievementId }) {
                    let progressToNext = milestone - qualityAssessment.qualityBlocks
                    achievements.append(AchievementPreview(
                        id: achievementId,
                        title: "Data Quality Master",
                        progress: Double(qualityAssessment.qualityBlocks),
                        target: Double(milestone),
                        progressToNext: Double(progressToNext),
                        type: .supporting,
                        icon: "chart.bar.fill",
                        color: .blue
                    ))
                    break
                }
            }
        }
        
        // Consistency Builder
        let streakManager = StreakManager.shared
        let consistencyMilestones = [3, 7, 30, 100]
        for milestone in consistencyMilestones {
            if streakManager.currentStreak < milestone {
                let achievementId = "consistency_\(milestone)"
                if !achievementManager.supportingAchievements.contains(where: { $0.id == achievementId }) {
                    let progressToNext = milestone - streakManager.currentStreak
                    achievements.append(AchievementPreview(
                        id: achievementId,
                        title: "Consistency Builder",
                        progress: Double(streakManager.currentStreak),
                        target: Double(milestone),
                        progressToNext: Double(progressToNext),
                        type: .supporting,
                        icon: "flame.fill",
                        color: .orange
                    ))
                    break
                }
            }
        }
        
        // Return top 3 closest achievements
        return Array(achievements.sorted { $0.progressToNext < $1.progressToNext }.prefix(3))
    }
    
    private func getGoalMilestoneTitle(goal: UserGoal, milestone: Int) -> String {
        switch milestone {
        case 10: return "\(goal.rawValue) Starter"
        case 25: return "\(goal.rawValue) Achiever"
        case 50: return "\(goal.rawValue) Master"
        case 100: return "\(goal.rawValue) Legend"
        default: return "\(goal.rawValue) Milestone"
        }
    }
}

// MARK: - Achievement Progress Row
struct AchievementProgressRow: View {
    let achievement: AchievementPreview
    
    var body: some View {
        HStack(spacing: 12) {
            // Achievement Icon
            ZStack {
                Circle()
                    .fill(achievement.color.opacity(0.2))
                    .frame(width: 32, height: 32)
                
                Image(systemName: achievement.icon)
                    .font(.caption)
                    .foregroundColor(achievement.color)
            }
            
            // Achievement Info
            VStack(alignment: .leading, spacing: 2) {
                Text(achievement.title)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text("\(Int(achievement.progressToNext)) more needed")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Progress Bar
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(achievement.progress))/\(Int(achievement.target))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                ProgressView(value: achievement.progress, total: achievement.target)
                    .progressViewStyle(LinearProgressViewStyle(tint: achievement.color))
                    .frame(width: 60, height: 4)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Achievement Preview Model
struct AchievementPreview: Identifiable {
    let id: String
    let title: String
    let progress: Double
    let target: Double
    let progressToNext: Double
    let type: AchievementType
    let icon: String
    let color: Color
}

enum AchievementType {
    case primary
    case supporting
}
