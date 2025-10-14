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
                
                // Primary Goals Section
                if !progressManager.userProgress.activePrimaryGoals.isEmpty {
                    PrimaryGoalsSection()
                }
                
                // Supporting Tools Section
                if !progressManager.userProgress.activeSupportingTools.isEmpty {
                    SupportingToolsSection()
                }
                
                // Streak and Learning Section
                StreakAndLearningSection()
                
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
            // Level Badge
            ZStack {
                Circle()
                    .fill(progressManager.userProgress.levelColor.opacity(0.15))
                    .frame(width: 60, height: 60)
                
                Text("\(progressManager.userProgress.currentLevel)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(progressManager.userProgress.levelColor)
            }
            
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
                
                // XP Progress Bar
                VStack(spacing: 4) {
                    ProgressView(value: progressManager.userProgress.progressToNextLevel, total: 1.0)
                        .progressViewStyle(LinearProgressViewStyle(tint: progressManager.userProgress.levelColor))
                        .frame(height: 8)
                        .cornerRadius(4)
                    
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

// MARK: - Primary Goals Section
struct PrimaryGoalsSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "target")
                    .foregroundColor(.blue)
                    .font(.title3)
                
                Text("Primary Goals")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("\(progressManager.userProgress.activePrimaryGoals.count)/4")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
            }
            
            // Goal Progress Rows
            ForEach(progressManager.userProgress.activePrimaryGoals.prefix(2), id: \.goal) { goalProgress in
                UnifiedGoalProgressRow(goalProgress: goalProgress)
            }
            
            if progressManager.userProgress.activePrimaryGoals.count > 2 {
                Text("+\(progressManager.userProgress.activePrimaryGoals.count - 2) more goals")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
                    .padding(.top, 4)
            }
        }
    }
}

// MARK: - Supporting Tools Section
struct SupportingToolsSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "wrench.and.screwdriver")
                    .foregroundColor(.orange)
                    .font(.title3)
                
                Text("Supporting Tools")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("\(progressManager.userProgress.activeSupportingTools.count)/4")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
            }
            
            // Tool Progress Rows
            ForEach(progressManager.userProgress.activeSupportingTools.prefix(2), id: \.tool) { toolProgress in
                UnifiedToolProgressRow(toolProgress: toolProgress)
            }
            
            if progressManager.userProgress.activeSupportingTools.count > 2 {
                Text("+\(progressManager.userProgress.activeSupportingTools.count - 2) more tools")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
                    .padding(.top, 4)
            }
        }
    }
}

// MARK: - Streak Section
struct StreakAndLearningSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        HStack {
            // Streak
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: "flame.fill")
                        .foregroundColor(.orange)
                        .font(.title3)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(progressManager.userProgress.currentStreak)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                    
                    Text("Day Streak")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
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

// MARK: - Unified Goal Progress Row
struct UnifiedGoalProgressRow: View {
    let goalProgress: UnifiedGoalProgress

    var body: some View {
        VStack(spacing: 6) {
            // Top Row: Icon, Name, Percentage
            HStack(spacing: 8) {
                // Goal Icon
                Image(systemName: goalProgress.goal.icon)
                    .foregroundColor(goalProgress.goal.color)
                    .font(.subheadline)
                    .frame(width: 20)

                // Goal Name (no truncation)
                Text(goalProgress.goal.rawValue)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                // Percentage
                Text("\(Int(goalProgress.progress))%")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(goalProgress.goal.color)
            }

            // Bottom Row: Progress Bar (full width)
            ProgressView(value: goalProgress.progress, total: 100.0)
                .progressViewStyle(LinearProgressViewStyle(tint: goalProgress.goal.color))
                .frame(height: 6)
                .cornerRadius(3)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Unified Tool Progress Row
struct UnifiedToolProgressRow: View {
    let toolProgress: UnifiedToolProgress

    var body: some View {
        VStack(spacing: 6) {
            // Top Row: Icon, Name, Percentage
            HStack(spacing: 8) {
                // Tool Icon
                Image(systemName: toolProgress.tool.icon)
                    .foregroundColor(toolProgress.tool.color)
                    .font(.subheadline)
                    .frame(width: 20)

                // Tool Name (no truncation)
                Text(toolProgress.tool.displayName)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                // Percentage
                Text("\(Int(toolProgress.progress))%")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(toolProgress.tool.color)
            }

            // Bottom Row: Progress Bar (full width)
            ProgressView(value: toolProgress.progress, total: 100.0)
                .progressViewStyle(LinearProgressViewStyle(tint: toolProgress.tool.color))
                .frame(height: 6)
                .cornerRadius(3)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Supporting Achievement Type Extensions
extension SupportingAchievementType {
    var icon: String {
        switch self {
        case .dataQuality: return "chart.bar.fill"
        case .consistency: return "flame.fill"
        case .energyOptimizer: return "bolt.fill"
        case .systemMaster: return "brain.head.profile"
        }
    }
    
    var color: Color {
        switch self {
        case .dataQuality: return .blue
        case .consistency: return .orange
        case .energyOptimizer: return .green
        case .systemMaster: return .purple
        }
    }
}

// MARK: - Learning Journey Stage Extension
extension LearningJourneyStage {
    var displayName: String {
        switch self {
        case .newcomer: return "Newcomer"
        case .beginner: return "Beginner"
        case .intermediate: return "Intermediate"
        case .advanced: return "Advanced"
        case .expert: return "Expert"
        }
    }
}

// MARK: - Unified Progress Detail View
struct UnifiedProgressDetailView: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Level Details
                    LevelDetailSection()
                    
                    // All Primary Goals
                    if !progressManager.userProgress.activePrimaryGoals.isEmpty {
                        PrimaryGoalsDetailSection()
                    }
                    
                    // All Supporting Tools
                    if !progressManager.userProgress.activeSupportingTools.isEmpty {
                        SupportingToolsDetailSection()
                    }
                    
                    // Streak Details
                    StreakDetailSection()
                    
                    // Learning Journey Details
                    LearningJourneyDetailSection()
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
        }
    }
}

// MARK: - Detail Sections (Simplified for now)
struct LevelDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Level Progress")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                HStack {
                    Text("Current Level: \(progressManager.userProgress.currentLevel)")
                    Spacer()
                    Text("\(progressManager.userProgress.currentXP) XP")
                }
                
                HStack {
                    Text("Next Level: \(progressManager.userProgress.currentLevel + 1)")
                    Spacer()
                    Text("\(progressManager.userProgress.xpToNextLevel) XP to go")
                }
            }
            .padding()
        }
    }
}

struct PrimaryGoalsDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Primary Goals")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                ForEach(progressManager.userProgress.activePrimaryGoals, id: \.goal) { goalProgress in
                    UnifiedGoalProgressRow(goalProgress: goalProgress)
                }
            }
            .padding()
        }
    }
}

struct SupportingToolsDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Supporting Tools")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                ForEach(progressManager.userProgress.activeSupportingTools, id: \.tool) { toolProgress in
                    UnifiedToolProgressRow(toolProgress: toolProgress)
                }
            }
            .padding()
        }
    }
}

struct StreakDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Streak Details")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                HStack {
                    Text("Current Streak: \(progressManager.userProgress.currentStreak) days")
                    Spacer()
                    Text("Bonus: \(String(format: "%.1f", progressManager.userProgress.streakBonus))x XP")
                        .foregroundColor(.orange)
                }
            }
            .padding()
        }
    }
}

struct LearningJourneyDetailSection: View {
    @ObservedObject private var progressManager = AchievementProgressManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Learning Journey")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                HStack {
                    Text("Current Stage: \(progressManager.userProgress.learningStage.displayName)")
                    Spacer()
                    Text("\(Int(progressManager.userProgress.learningProgress))%")
                        .foregroundColor(.purple)
                }
            }
            .padding()
        }
    }
}

#Preview {
    UnifiedProgressCard()
        .padding()
}