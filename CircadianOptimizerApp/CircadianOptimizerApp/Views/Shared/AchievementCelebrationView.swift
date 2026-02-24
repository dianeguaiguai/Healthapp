import SwiftUI

// MARK: - Achievement Celebration View
/// Displays achievement celebrations with animations and haptic feedback
struct AchievementCelebrationView: View {
    let achievement: any Achievement
    let onDismiss: () -> Void
    
    var body: some View {
        CelebrationCardContainer(
            primaryColor: achievementColor,
            title: achievement.title,
            subtitle: achievement.description,
            showConfetti: true,
            onDismiss: onDismiss
        ) {
            VStack(spacing: 20) {
                // Duolingo-style Achievement Badge
                DuolingoStyleBadge(
                    primaryColor: achievementColor,
                    icon: achievementIcon,
                    progress: achievement.progress > 0 ? Double(achievement.progress) / 100.0 : 1.0,
                    size: 120
                )
                
                // Progress indicator
                if achievement.progress > 0 {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Progress")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.8))
                            
                            Spacer()
                            
                            Text("\(Int(achievement.progress))%")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }
                        
                        ProgressView(value: achievement.progress, total: 100)
                            .progressViewStyle(LinearProgressViewStyle(tint: .white))
                            .scaleEffect(x: 1, y: 1.5, anchor: .center)
                            .background(Color.white.opacity(0.3))
                            .cornerRadius(4)
                    }
                    .padding(.horizontal)
                }
                
                // Unlocked feature
                if let feature = achievement.unlocksFeature {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundColor(.white)
                        
                        Text("Unlocked: \(feature)")
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.25))
                    )
                }
            }
        }
        .onAppear {
            // Trigger haptic feedback
            HapticManager.shared.notification(type: .success)
        }
    }
    
    // MARK: - Computed Properties
    
    private var achievementColor: Color {
        if let primaryAchievement = achievement as? PrimaryAchievement {
            // Goals feature removed - use default color for primary achievements
            return .blue
        } else if let supportingAchievement = achievement as? SupportingAchievement {
            switch supportingAchievement.type {
            case .dataQuality: return .blue
            case .consistency: return .orange
            case .energyOptimizer: return .green
            case .systemMaster: return .purple
            }
        }
        return .blue
    }
    
    private var achievementIcon: String {
        if let primaryAchievement = achievement as? PrimaryAchievement {
            // Goals feature removed - use default icon for primary achievements
            return "star.fill"
        } else if let supportingAchievement = achievement as? SupportingAchievement {
            switch supportingAchievement.type {
            case .dataQuality: return "chart.bar.fill"
            case .consistency: return "flame.fill"
            case .energyOptimizer: return "bolt.fill"
            case .systemMaster: return "graduationcap.fill"
            }
        }
        return "star.fill"
    }
}

// MARK: - Confetti View (using existing implementation)

// MARK: - Achievement Celebration Overlay
struct AchievementCelebrationOverlay: View {
    @ObservedObject private var achievementManager = AchievementProgressManager.shared
    
    var body: some View {
        if achievementManager.showCelebration,
           let celebration = achievementManager.currentCelebration {
            AchievementCelebrationView(
                achievement: celebration.achievement,
                onDismiss: {
                    AchievementProgressManager.shared.dismissCelebration()
                }
            )
            .zIndex(1000)
        }
    }
}
