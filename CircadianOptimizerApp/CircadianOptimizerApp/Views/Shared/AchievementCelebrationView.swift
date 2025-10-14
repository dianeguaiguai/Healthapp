import SwiftUI

// MARK: - Achievement Celebration View
/// Displays achievement celebrations with animations and haptic feedback
struct AchievementCelebrationView: View {
    let achievement: any Achievement
    let onDismiss: () -> Void
    
    @State private var isAnimating = false
    @State private var showConfetti = false
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }
            
            // Confetti animation
            if showConfetti {
                ConfettiView()
                    .allowsHitTesting(false)
            }
            
            // Achievement card
            VStack(spacing: 20) {
                // Achievement icon
                ZStack {
                    Circle()
                        .fill(achievementColor.opacity(0.2))
                        .frame(width: 80, height: 80)
                    
                    Image(systemName: achievementIcon)
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(achievementColor)
                        .scaleEffect(isAnimating ? 1.2 : 1.0)
                        .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: isAnimating)
                }
                
                // Achievement title
                Text(achievement.title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                
                // Achievement description
                Text(achievement.description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                // Progress indicator
                if achievement.progress > 0 {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Progress")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Spacer()
                            
                            Text("\(Int(achievement.progress))%")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(achievementColor)
                        }
                        
                        ProgressView(value: achievement.progress, total: 100)
                            .progressViewStyle(LinearProgressViewStyle(tint: achievementColor))
                    }
                    .padding(.horizontal)
                }
                
                // Unlocked feature
                if let feature = achievement.unlocksFeature {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundColor(.orange)
                        
                        Text("Unlocked: \(feature)")
                            .font(.caption)
                            .foregroundColor(.orange)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }
                
                // Dismiss button
                Button("Continue") {
                    HapticManager.shared.impact(style: .light)
                    onDismiss()
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(achievementColor)
                .cornerRadius(12)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(.systemBackground))
                    .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
            )
            .padding(.horizontal, 32)
            .scaleEffect(isAnimating ? 1.0 : 0.8)
            .opacity(isAnimating ? 1.0 : 0.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isAnimating)
        }
        .onAppear {
            // Trigger haptic feedback
            HapticManager.shared.notification(type: .success)
            
            // Start animations
            withAnimation {
                isAnimating = true
            }
            
            // Show confetti after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showConfetti = true
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var achievementColor: Color {
        if let primaryAchievement = achievement as? PrimaryAchievement {
            return primaryAchievement.type.goal.color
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
            return primaryAchievement.type.goal.icon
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
                    achievementManager.dismissCelebration()
                }
            )
            .zIndex(1000)
        }
    }
}
