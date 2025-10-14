import SwiftUI

// MARK: - Achievement Progress Banner
/// Shows the next closest achievement the user is working towards
/// Displays prominently in the Home tab to motivate continued engagement
struct AchievementProgressBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    @State private var showingAchievementGallery = false
    
    var body: some View {
        if let nextAchievement = getNextAchievement() {
            CardView {
                VStack(spacing: 12) {
                    // Header with celebration icon
                    HStack {
                        Image(systemName: "trophy.fill")
                            .foregroundColor(.orange)
                            .font(.title3)
                        
                        Text("Next Achievement")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                        
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            showingAchievementGallery = true
                        }) {
                            Text("View All")
                                .font(.caption)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    // Achievement Preview
                    HStack(spacing: 16) {
                        // Achievement Icon
                        ZStack {
                            Circle()
                                .fill(nextAchievement.color.opacity(0.2))
                                .frame(width: 50, height: 50)
                            
                            Image(systemName: nextAchievement.icon)
                                .font(.title2)
                                .foregroundColor(nextAchievement.color)
                        }
                        
                        // Achievement Info
                        VStack(alignment: .leading, spacing: 4) {
                            Text(nextAchievement.title)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Text("\(Int(nextAchievement.progressToNext)) more needed")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            // Progress Bar
                            ProgressView(value: nextAchievement.progress, total: nextAchievement.target)
                                .progressViewStyle(LinearProgressViewStyle(tint: nextAchievement.color))
                                .scaleEffect(x: 1, y: 0.8, anchor: .center)
                        }
                        
                        Spacer()
                        
                        // Progress Percentage
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(Int((nextAchievement.progress / nextAchievement.target) * 100))%")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(nextAchievement.color)
                            
                            Text("Complete")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Motivational Message
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundColor(.orange)
                            .font(.caption)
                        
                        Text(getMotivationalMessage(for: nextAchievement))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                        
                        Spacer()
                    }
                }
                .padding(16)
            }
            .frame(height: 120) // Consistent card height
            .sheet(isPresented: $showingAchievementGallery) {
                AchievementGalleryView()
                    .environmentObject(focusBlockManager)
            }
        }
    }
    
    private func getNextAchievement() -> AchievementPreview? {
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
        
        // Return the closest achievement
        return achievements.sorted { $0.progressToNext < $1.progressToNext }.first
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
    
    private func getMotivationalMessage(for achievement: AchievementPreview) -> String {
        let progressPercentage = (achievement.progress / achievement.target) * 100
        
        if progressPercentage >= 80 {
            return "You're almost there! Keep going!"
        } else if progressPercentage >= 50 {
            return "Great progress! You're halfway there!"
        } else if progressPercentage >= 25 {
            return "Good start! Every step counts!"
        } else {
            return "Every journey begins with a single step!"
        }
    }
}

// MARK: - Achievement Gallery View
/// Full achievement gallery showing all available achievements
struct AchievementGalleryView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Primary Achievements Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "target")
                                .foregroundColor(.blue)
                                .font(.title2)
                            
                            Text("Primary Achievements")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Spacer()
                        }
                        
                        Text("Your main goals and milestones")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        // Goal Achievements
                        ForEach(Array(goalManager.selectedGoals).sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) { goal in
                            GoalAchievementSection(goal: goal)
                        }
                    }
                    
                    // Supporting Achievements Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "wrench.and.screwdriver")
                                .foregroundColor(.orange)
                                .font(.title2)
                            
                            Text("Supporting Achievements")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Spacer()
                        }
                        
                        Text("Tools that help you achieve your goals")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        // Supporting Achievement Cards
                        SupportingAchievementSection()
                    }
                }
                .padding()
            }
            .navigationTitle("Achievement Gallery")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Goal Achievement Section
struct GoalAchievementSection: View {
    let goal: UserGoal
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Goal Header
            HStack {
                Image(systemName: goal.icon)
                    .foregroundColor(goal.color)
                    .font(.title3)
                
                Text(goal.rawValue)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                if let progress = goalManager.goalProgresses[goal],
                   progress.baselineEstablished {
                    Text("\(progress.calculateProgressPercentage())%")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(goal.color)
                }
            }
            
            // Milestone Progress
            VStack(spacing: 8) {
                let milestones = [10, 25, 50, 100]
                ForEach(milestones, id: \.self) { milestone in
                    GoalMilestoneRow(goal: goal, milestone: milestone)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Goal Milestone Row
struct GoalMilestoneRow: View {
    let goal: UserGoal
    let milestone: Int
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    
    var body: some View {
        let achievementId = "\(goal.rawValue)_\(milestone)percent"
        let isUnlocked = achievementManager.primaryAchievements.contains { $0.id == achievementId }
        let _ = goalManager.goalProgresses[goal]?.calculateProgressPercentage() ?? 0
        
        HStack {
            // Milestone Icon
            Image(systemName: isUnlocked ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isUnlocked ? .green : .gray)
                .font(.title3)
            
            // Milestone Title
            Text(getMilestoneTitle(milestone: milestone))
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(isUnlocked ? .primary : .secondary)
            
            Spacer()
            
            // Progress or Unlocked Status
            if isUnlocked {
                Text("Unlocked")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.green)
            } else {
                Text("\(milestone)% needed")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private func getMilestoneTitle(milestone: Int) -> String {
        switch milestone {
        case 10: return "Starter"
        case 25: return "Achiever"
        case 50: return "Master"
        case 100: return "Legend"
        default: return "Milestone"
        }
    }
}

// MARK: - Supporting Achievement Section
struct SupportingAchievementSection: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    
    var body: some View {
        VStack(spacing: 12) {
            // Data Quality Master
            SupportingAchievementCard(
                title: "Data Quality Master",
                icon: "chart.bar.fill",
                color: .blue,
                description: "Complete quality focus blocks",
                milestones: [10, 50, 100, 500],
                currentValue: getQualityBlocksCount()
            )
            
            // Consistency Builder
            SupportingAchievementCard(
                title: "Consistency Builder",
                icon: "flame.fill",
                color: .orange,
                description: "Maintain daily streaks",
                milestones: [3, 7, 30, 100],
                currentValue: StreakManager.shared.currentStreak
            )
            
            // Energy Optimizer
            SupportingAchievementCard(
                title: "Energy Optimizer",
                icon: "bolt.fill",
                color: .green,
                description: "Align activities with energy levels",
                milestones: [60, 70, 80, 90],
                currentValue: getEnergyAlignmentScore()
            )
        }
    }
    
    private func getQualityBlocksCount() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        return qualityAssessment.qualityBlocks
    }
    
    private func getEnergyAlignmentScore() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        guard !completedBlocks.isEmpty else { return 0 }
        
        var totalAlignment = 0.0
        for block in completedBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = focusBlockManager.getTCMEnergyScore(for: hour)
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)
            
            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0))
            totalAlignment += alignment
        }
        
        return Int((totalAlignment / Double(completedBlocks.count)) * 100.0)
    }
}

// MARK: - Supporting Achievement Card
struct SupportingAchievementCard: View {
    let title: String
    let icon: String
    let color: Color
    let description: String
    let milestones: [Int]
    let currentValue: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.title3)
                
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
            }
            
            Text(description)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            // Milestone Progress
            VStack(spacing: 8) {
                ForEach(milestones, id: \.self) { milestone in
                    SupportingMilestoneRow(
                        milestone: milestone,
                        currentValue: currentValue,
                        color: color
                    )
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Supporting Milestone Row
struct SupportingMilestoneRow: View {
    let milestone: Int
    let currentValue: Int
    let color: Color
    
    var isUnlocked: Bool {
        currentValue >= milestone
    }
    
    var body: some View {
        HStack {
            // Milestone Icon
            Image(systemName: isUnlocked ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isUnlocked ? .green : .gray)
                .font(.title3)
            
            // Milestone Description
            Text(getMilestoneDescription(milestone: milestone))
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(isUnlocked ? .primary : .secondary)
            
            Spacer()
            
            // Progress or Unlocked Status
            if isUnlocked {
                Text("Unlocked")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.green)
            } else {
                Text("\(milestone - currentValue) more needed")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private func getMilestoneDescription(milestone: Int) -> String {
        if milestone >= 100 {
            return "\(milestone) milestone"
        } else if milestone >= 10 {
            return "\(milestone) threshold"
        } else {
            return "\(milestone) level"
        }
    }
}
