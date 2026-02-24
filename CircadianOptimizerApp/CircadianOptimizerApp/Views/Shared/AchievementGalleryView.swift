import SwiftUI

// MARK: - Enhanced Achievement Gallery View
/// Comprehensive achievement gallery showing all available achievements
/// Features: Filter, search, locked/unlocked status, progress indicators
struct AchievementGalleryView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    // Goals feature removed
    
    @State private var searchText = ""
    @State private var selectedFilter: AchievementFilter = .all
    @State private var showUnlockedOnly = false
    
    enum AchievementFilter: String, CaseIterable {
        case all = "All"
        case primary = "Primary Goals"
        case supporting = "Supporting Tools"
        case unlocked = "Unlocked"
        case locked = "Locked"
    }
    
    var filteredAchievements: [GalleryAchievement] {
        let allAchievements = getAllAchievements()
        
        var filtered = allAchievements
        
        // Apply search filter
        if !searchText.isEmpty {
            filtered = filtered.filter { achievement in
                achievement.title.localizedCaseInsensitiveContains(searchText) ||
                achievement.description.localizedCaseInsensitiveContains(searchText)
            }
        }
        
        // Apply type filter
        switch selectedFilter {
        case .all:
            break
        case .primary:
            filtered = filtered.filter { $0.type == .primary }
        case .supporting:
            filtered = filtered.filter { $0.type == .supporting }
        case .unlocked:
            filtered = filtered.filter { $0.isUnlocked }
        case .locked:
            filtered = filtered.filter { !$0.isUnlocked }
        }
        
        // Apply unlocked-only toggle
        if showUnlockedOnly {
            filtered = filtered.filter { $0.isUnlocked }
        }
        
        return filtered
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search and Filter Bar
                VStack(spacing: 12) {
                    // Search Bar
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        
                        TextField("Search achievements...", text: $searchText)
                            .textFieldStyle(PlainTextFieldStyle())
                        
                        if !searchText.isEmpty {
                            Button(action: {
                                searchText = ""
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(.systemGray6))
                    .cornerRadius(10)
                    
                    // Filter Picker
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(AchievementFilter.allCases, id: \.self) { filter in
                                FilterChip(
                                    title: filter.rawValue,
                                    isSelected: selectedFilter == filter,
                                    count: getFilterCount(for: filter)
                                ) {
                                    HapticManager.shared.impact(style: .light)
                                    selectedFilter = filter
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    // Unlocked Only Toggle
                    Toggle(isOn: $showUnlockedOnly) {
                        HStack {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundColor(.green)
                            Text("Show unlocked only")
                                .font(.subheadline)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 4)
                }
                .padding()
                .background(Color(.systemBackground))
                
                Divider()
                
                // Achievement List
                ScrollView {
                    LazyVStack(spacing: 16) {
                        if filteredAchievements.isEmpty {
                            EmptyAchievementStateView(searchText: searchText)
                        } else {
                            ForEach(filteredAchievements) { achievement in
                                AchievementGalleryCard(achievement: achievement)
                            }
                        }
                    }
                    .padding()
                }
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
    
    private func getAllAchievements() -> [GalleryAchievement] {
        var achievements: [GalleryAchievement] = []
        
        // Goals feature removed - no primary achievements from goals
        
        // Supporting Achievements
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        
        // Data Quality Master
        let dataQualityMilestones = [10, 50, 100, 500]
        for milestone in dataQualityMilestones {
            let achievementId = "data_quality_\(milestone)"
            let isUnlocked = achievementManager.supportingAchievements.contains { $0.id == achievementId }
            let currentValue = qualityAssessment.qualityBlocks
            let progressPercentage = min(Double(currentValue) / Double(milestone), 1.0)
            
            achievements.append(GalleryAchievement(
                id: achievementId,
                title: "Data Quality Master",
                description: "Complete \(milestone) quality focus blocks",
                type: .supporting,
                icon: "chart.bar.fill",
                color: .blue,
                isUnlocked: isUnlocked,
                progress: Double(currentValue),
                target: Double(milestone),
                progressPercentage: progressPercentage,
                unlockedAt: achievementManager.supportingAchievements.first { $0.id == achievementId }?.unlockedAt
            ))
        }
        
        // Consistency Builder
        let streakManager = StreakManager.shared
        let consistencyMilestones = [3, 7, 30, 100]
        for milestone in consistencyMilestones {
            let achievementId = "consistency_\(milestone)"
            let isUnlocked = achievementManager.supportingAchievements.contains { $0.id == achievementId }
            let currentValue = streakManager.currentStreak
            let progressPercentage = min(Double(currentValue) / Double(milestone), 1.0)
            
            achievements.append(GalleryAchievement(
                id: achievementId,
                title: "Consistency Builder",
                description: "Maintain a \(milestone)-day streak",
                type: .supporting,
                icon: "flame.fill",
                color: .orange,
                isUnlocked: isUnlocked,
                progress: Double(currentValue),
                target: Double(milestone),
                progressPercentage: progressPercentage,
                unlockedAt: achievementManager.supportingAchievements.first { $0.id == achievementId }?.unlockedAt
            ))
        }
        
        // Energy Optimizer
        let energyAlignmentScore = getEnergyAlignmentScore()
        let energyMilestones = [60, 70, 80, 90]
        for milestone in energyMilestones {
            let achievementId = "energy_optimizer_\(milestone)"
            let isUnlocked = achievementManager.supportingAchievements.contains { $0.id == achievementId }
            let progressPercentage = min(Double(energyAlignmentScore) / Double(milestone), 1.0)
            
            achievements.append(GalleryAchievement(
                id: achievementId,
                title: "Energy Optimizer",
                description: "Achieve \(milestone)% energy alignment",
                type: .supporting,
                icon: "bolt.fill",
                color: .green,
                isUnlocked: isUnlocked,
                progress: Double(energyAlignmentScore),
                target: Double(milestone),
                progressPercentage: progressPercentage,
                unlockedAt: achievementManager.supportingAchievements.first { $0.id == achievementId }?.unlockedAt
            ))
        }
        
        // System Master
        let systemMasterMilestones = [25, 50, 75, 100]
        let overallProgress = achievementManager.userProgress.overallProgress * 100
        for milestone in systemMasterMilestones {
            let achievementId = "system_master_\(milestone)"
            let isUnlocked = achievementManager.supportingAchievements.contains { $0.id == achievementId }
            let progressPercentage = min(overallProgress / Double(milestone), 1.0)
            
            achievements.append(GalleryAchievement(
                id: achievementId,
                title: "System Master",
                description: "Reach \(milestone)% overall progress",
                type: .supporting,
                icon: "graduationcap.fill",
                color: .purple,
                isUnlocked: isUnlocked,
                progress: overallProgress,
                target: Double(milestone),
                progressPercentage: progressPercentage,
                unlockedAt: achievementManager.supportingAchievements.first { $0.id == achievementId }?.unlockedAt
            ))
        }
        
        return achievements
    }
    
    private func getFilterCount(for filter: AchievementFilter) -> Int {
        let allAchievements = getAllAchievements()
        
        switch filter {
        case .all:
            return allAchievements.count
        case .primary:
            return allAchievements.filter { $0.type == .primary }.count
        case .supporting:
            return allAchievements.filter { $0.type == .supporting }.count
        case .unlocked:
            return allAchievements.filter { $0.isUnlocked }.count
        case .locked:
            return allAchievements.filter { !$0.isUnlocked }.count
        }
    }
    
    // Goals feature removed - methods removed
    
    private func getEnergyAlignmentScore() -> Int {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }
        
        guard !completedBlocks.isEmpty else { return 0 }
        
        var totalAlignment = 0.0
        for block in completedBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyProfileManager.getTCMEnergyScore(for: hour)
            let reportedEnergy = Double(block.reportedEnergyLevel ?? 0)
            
            let energyDiff = abs(tcmEnergy - reportedEnergy)
            let alignment = max(0, 1.0 - (energyDiff / 6.0))
            totalAlignment += alignment
        }
        
        return Int((totalAlignment / Double(completedBlocks.count)) * 100.0)
    }
}

// MARK: - Gallery Achievement Model
struct GalleryAchievement: Identifiable {
    let id: String
    let title: String
    let description: String
    let type: AchievementType
    let icon: String
    let color: Color
    let isUnlocked: Bool
    let progress: Double
    let target: Double
    let progressPercentage: Double
    let unlockedAt: Date?
    
    enum AchievementType {
        case primary
        case supporting
    }
}

// MARK: - Achievement Gallery Card
struct AchievementGalleryCard: View {
    let achievement: GalleryAchievement
    
    var body: some View {
        HStack(spacing: 16) {
            // Duolingo-style Badge
            ZStack {
                DuolingoStyleBadge(
                    primaryColor: achievement.isUnlocked ? achievement.color : Color.gray,
                    icon: achievement.icon,
                    progress: achievement.progressPercentage,
                    size: 60
                )
                .opacity(achievement.isUnlocked ? 1.0 : 0.5)
                
                // Lock overlay for locked achievements
                if !achievement.isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundColor(.white)
                        .padding(4)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Circle())
                        .offset(x: 20, y: 20)
                }
            }
            
            // Achievement Info
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(achievement.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(achievement.isUnlocked ? .primary : .secondary)
                    
                    Spacer()
                    
                    if achievement.isUnlocked {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                }
                
                Text(achievement.description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                
                // Progress Bar
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Progress")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(achievement.progress))/\(Int(achievement.target))")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(achievement.color)
                    }
                    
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
                                            achievement.color,
                                            achievement.color.opacity(0.7)
                                        ]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geometry.size.width * achievement.progressPercentage)
                                .animation(.spring(response: 0.5), value: achievement.progressPercentage)
                        }
                    }
                    .frame(height: 6)
                }
                
                // Unlocked date
                if achievement.isUnlocked, let unlockedAt = achievement.unlockedAt {
                    HStack {
                        Image(systemName: "calendar")
                            .font(.caption2)
                        Text("Unlocked \(unlockedAt, style: .date)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(achievement.isUnlocked ? Color(.systemBackground) : Color(.systemGray6))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(
                            achievement.isUnlocked ? achievement.color.opacity(0.3) : Color.clear,
                            lineWidth: 2
                        )
                )
        )
        .shadow(color: achievement.isUnlocked ? achievement.color.opacity(0.2) : Color.clear, radius: 8)
    }
}

// MARK: - Filter Chip
struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let count: Int
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(isSelected ? .semibold : .regular)
                
                Text("(\(count))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? Color.blue : Color(.systemGray5))
            )
        }
    }
}

// MARK: - Empty Achievement State View
struct EmptyAchievementStateView: View {
    let searchText: String
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            Text(searchText.isEmpty ? "No Achievements Found" : "No Results")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(searchText.isEmpty ? "Start working towards your goals to unlock achievements!" : "Try adjusting your search or filters")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }
}

// MARK: - Preview
#Preview {
    AchievementGalleryView()
        .environmentObject(FocusBlockManager())
}
