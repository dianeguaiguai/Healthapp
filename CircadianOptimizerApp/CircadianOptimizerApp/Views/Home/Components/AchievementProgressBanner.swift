import SwiftUI

// MARK: - Achievement Progress Banner
/// Shows the next closest achievement the user is working towards
/// Displays prominently in the Home tab to motivate continued engagement
struct AchievementProgressBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    // Goals feature removed
    @State private var showingAchievementGallery = false
    
    var body: some View {
        if let nextAchievement = getNextAchievement() {
            CardView {
                VStack(spacing: 14) {
                    // Header with celebration icon
                    HStack(alignment: .center) {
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
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    // Achievement Preview - Compact horizontal layout
                    HStack(spacing: 14) {
                        // Achievement Icon - Slightly larger
                        ZStack {
                            Circle()
                                .fill(nextAchievement.color.opacity(0.15))
                                .frame(width: 56, height: 56)
                            
                            Image(systemName: nextAchievement.icon)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundColor(nextAchievement.color)
                        }
                        
                        // Achievement Info - More compact
                        VStack(alignment: .leading, spacing: 6) {
                            Text(nextAchievement.title)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            
                            Text("\(Int(nextAchievement.progressToNext)) more needed")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            // Progress Bar - More prominent
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    // Background
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color(.systemGray5))
                                    
                                    // Progress Fill
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(
                                            LinearGradient(
                                                gradient: Gradient(colors: [
                                                    nextAchievement.color,
                                                    nextAchievement.color.opacity(0.8)
                                                ]),
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: geometry.size.width * (nextAchievement.progress / nextAchievement.target))
                                        .animation(.spring(response: 0.5), value: nextAchievement.progress)
                                }
                            }
                            .frame(height: 6)
                        }
                        
                        Spacer(minLength: 8)
                        
                        // Progress Percentage - More prominent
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
                    
                    // Motivational Message - Compact
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .foregroundColor(.orange)
                            .font(.caption)
                        
                        Text(getMotivationalMessage(for: nextAchievement))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .sheet(isPresented: $showingAchievementGallery) {
                // Use the enhanced gallery view from Shared folder
                AchievementGalleryView()
                    .environmentObject(focusBlockManager)
                    .environmentObject(energyProfileManager)
            }
        }
    }
    
    private func getNextAchievement() -> AchievementPreview? {
        var achievements: [AchievementPreview] = []
        
        // Goals feature removed - no primary achievements from goals
        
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
    
    // Goals feature removed - method removed
    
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
