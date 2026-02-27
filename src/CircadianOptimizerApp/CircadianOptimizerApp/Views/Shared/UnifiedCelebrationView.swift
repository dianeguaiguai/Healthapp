import SwiftUI

// MARK: - Unified Celebration View
/// Single view that handles all celebration types through the CelebrationCoordinator
struct UnifiedCelebrationView: View {
    @ObservedObject private var coordinator = CelebrationCoordinator.shared
    
    var body: some View {
        if coordinator.isShowingCelebration,
           let celebration = coordinator.currentCelebration {
            celebrationView(for: celebration)
                .zIndex(1000)
        }
    }
    
    @ViewBuilder
    private func celebrationView(for celebration: CelebrationEvent) -> some View {
        switch celebration {
        case .achievement(let achievement):
            AchievementCelebrationView(
                achievement: achievement,
                onDismiss: {
                    coordinator.dismissCurrentCelebration()
                }
            )
            
        case .levelUp(let newLevel, let oldLevel):
            LevelUpCelebration(
                newLevel: newLevel,
                oldLevel: oldLevel,
                onDismiss: {
                    coordinator.dismissCurrentCelebration()
                }
            )
        }
    }
}


// MARK: - Preview
#Preview {
    ZStack {
        Color.blue.ignoresSafeArea()
        
        UnifiedCelebrationView()
    }
}
