import SwiftUI

// MARK: - Unified Progress Card
/// Single card that displays all user progression in a clear, hierarchical manner
/// Replaces multiple overlapping cards with one cohesive view
struct UnifiedProgressCard: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    @State private var showingDetailView = false
    
    var body: some View {
        CardView {
            VStack(spacing: 20) {
                // Header with Level and XP
                LevelHeaderSection()

                // Next Milestone
                NextMilestoneSection()
            }
            .padding(24)
        }
        .frame(minHeight: 200) // Minimum height, allows content to expand
        .onTapGesture {
            HapticManager.shared.impact(style: .light)
            showingDetailView = true
        }
        .sheet(isPresented: $showingDetailView) {
            UnifiedProgressDetailView()
        }
    }
}

// MARK: - Level Header Section
struct LevelHeaderSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        HStack(spacing: 20) {
            // Duolingo-style Level Badge with Progress Ring
            DuolingoStyleBadge(
                primaryColor: progressManager.userProgress.levelColor,
                number: progressManager.userProgress.currentLevel,
                progress: progressManager.userProgress.progressToNextLevel,
                size: 70
            )
            
            // Level Info
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Level \(progressManager.userProgress.currentLevel)")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text(progressManager.userProgress.levelName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Text("\(progressManager.userProgress.xpToNextLevel) XP to go")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(8)
                }
                
                // XP Progress Bar (keep for reference, but badge shows main progress)
                VStack(spacing: 4) {
                    ProgressView(value: progressManager.userProgress.progressToNextLevel, total: 1.0)
                        .progressViewStyle(LinearProgressViewStyle(tint: progressManager.userProgress.levelColor))
                        .frame(height: 6)
                        .cornerRadius(3)
                    
                    HStack {
                        Text("\(progressManager.userProgress.currentXP) XP")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(progressManager.userProgress.levelColor)
                        
                        Spacer()
                        
                        Text("\(Int(progressManager.userProgress.progressToNextLevel * 100))%")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(progressManager.userProgress.levelColor)
                    }
                }
            }
        }
    }
}

// MARK: - Next Milestone Section
struct NextMilestoneSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        HStack {
            Image(systemName: "star.fill")
                .foregroundColor(.yellow)
                .font(.caption)
            
            Text(progressManager.getNextMilestone())
                .font(.caption)
                .foregroundColor(.secondary)
                .italic()
            
            Spacer()
            
            Text("Tap for details")
                .font(.caption)
                .foregroundColor(.blue)
        }
        .padding(.top, 4)
    }
}



// MARK: - Unified Progress Detail View
struct UnifiedProgressDetailView: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showCelebration = false
    @State private var celebrationAchievement: (any Achievement)?
    
    var body: some View {
        NavigationView {
            ZStack {
                ScrollView {
                    VStack(spacing: 20) {
                        // Level Details
                        LevelDetailSection()

                        // Your Goals Details (integrated)
                        // Goals feature removed
                    }
                    .padding()
                }
                .navigationTitle("Progress Details")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            dismiss()
                        }
                    }
                }
                
                // Celebration Overlay
                if showCelebration, let achievement = celebrationAchievement {
                    AchievementCelebrationView(
                        achievement: achievement,
                        onDismiss: {
                            showCelebration = false
                            celebrationAchievement = nil
                        }
                    )
                    .zIndex(1000)
                }
            }
        }
        .onAppear {
            checkForNewAchievements()
        }
        .onChange(of: progressManager.userProgress.currentLevel) {
            checkForLevelUpAchievements()
        }
        .onChange(of: progressManager.userProgress.activePrimaryGoals) {
            checkForGoalAchievements()
        }
    }
    
    private func checkForNewAchievements() {
        // Check for any newly unlocked achievements
        if let latestAchievement = progressManager.getLatestUnlockedAchievement() {
            celebrationAchievement = latestAchievement
            showCelebration = true
        }
    }
    
    private func checkForLevelUpAchievements() {
        // Check if user just leveled up
        if progressManager.userProgress.currentLevel > 1 {
            // Show level up celebration
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                // This would trigger a level up celebration
                // For now, we'll just check for regular achievements
                checkForNewAchievements()
            }
        }
    }
    
    private func checkForGoalAchievements() {
        // Check for goal completion achievements
        checkForNewAchievements()
    }
}

// MARK: - Detail Sections (Simplified for now)
struct LevelDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(spacing: 20) {
                Text("Level Progress")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                // Duolingo-style Level Badge with Progress Ring
                VStack(spacing: 16) {
                    DuolingoStyleBadge(
                        primaryColor: progressManager.userProgress.levelColor,
                        number: progressManager.userProgress.currentLevel,
                        progress: progressManager.userProgress.progressToNextLevel,
                        size: 100
                    )
                    
                    // Level Info
                    VStack(spacing: 8) {
                        Text("Level \(progressManager.userProgress.currentLevel)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text(progressManager.userProgress.levelName)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    // XP Details
                    HStack(spacing: 24) {
                        VStack(spacing: 4) {
                            Text("\(progressManager.userProgress.currentXP)")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.primary) // Use primary color for better visibility
                            
                            Text("Current XP")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        VStack(spacing: 4) {
                            Text("\(progressManager.userProgress.xpToNextLevel)")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.orange)
                            
                            Text("To Next Level")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding()
        }
    }
}

// Goals feature removed - IntegratedGoalsDetailSection removed

#Preview {
    UnifiedProgressCard()
        .padding()
}