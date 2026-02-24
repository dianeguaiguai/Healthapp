import SwiftUI

// MARK: - Simple Draggable AI Chat Button
/// Simple draggable version that actually works
struct SimpleDraggableAIChatButton: View {
    @ObservedObject private var usageManager = AIUsageManager.shared
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var showChatSheet = false
    @State private var showUpgradeSheet = false

    // Drag state - will be initialized in onAppear
    @State private var position = FABPositionManager.defaultAIFABPosition
    @State private var dragOffset = CGSize.zero
    @State private var hasLoadedPosition = false

    var body: some View {
        // Only show if user has AI access
        if hasAIAccess {
            HStack(spacing: 8) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 16, weight: .medium))
                Text("Ask AI")
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: buttonColors,
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(25)
            .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
            .overlay(
                usageIndicatorOverlay,
                alignment: .topTrailing
            )
            .position(x: position.x + dragOffset.width, y: position.y + dragOffset.height)
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        // Update the actual position and reset drag offset
                        let newX = position.x + value.translation.width
                        let newY = position.y + value.translation.height

                        // Apply screen boundaries
                        let buttonWidth: CGFloat = 120
                        let buttonHeight: CGFloat = 44
                        let padding: CGFloat = 20

                        // Get screen bounds using GeometryReader alternative
                        let screenWidth: CGFloat = UIScreen.main.bounds.width
                        let screenHeight: CGFloat = UIScreen.main.bounds.height

                        let constrainedX = max(padding + buttonWidth/2, min(newX, screenWidth - padding - buttonWidth/2))
                        let constrainedY = max(padding + buttonHeight/2, min(newY, screenHeight - padding - buttonHeight/2 - 100)) // Above tab bar

                        let constrainedPosition = CGPoint(x: constrainedX, y: constrainedY)
                        position = constrainedPosition
                        // Save position to UserDefaults
                        FABPositionManager.shared.saveAIFABPosition(constrainedPosition)
                        dragOffset = .zero
                    }
            )
            .onTapGesture {
                handleButtonTap()
            }
            .onAppear {
                // Load saved position on first appear, or use calculated default (bottom-right, above tab bar)
                if !hasLoadedPosition {
                    position = FABPositionManager.shared.loadAIFABPosition()
                    // Save the position (in case it was the new calculated default, so it persists)
                    FABPositionManager.shared.saveAIFABPosition(position)
                    hasLoadedPosition = true
                }
            }
            .sheet(isPresented: $showChatSheet) {
                AIChatView()
            }
            .sheet(isPresented: $showUpgradeSheet) {
                AIUpgradeView()
            }
        }
    }

    // MARK: - Helper Methods
    private var hasAIAccess: Bool {
        return userPrefs.hasAIEnhancedSubscription || userPrefs.hasAIProSubscription
    }

    private var buttonColors: [Color] {
        if userPrefs.hasAIProSubscription {
            return [.purple, .blue]
        } else {
            return [.blue, .cyan]
        }
    }

    @ViewBuilder
    private var usageIndicatorOverlay: some View {
        if !userPrefs.hasAIProSubscription {
            let summary = usageManager.getUsageSummary(for: userPrefs.userId)
            let remaining = summary.conversationsRemaining
            if remaining <= 3 {
                Circle()
                    .fill(.red)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Text("\(remaining)")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                    )
                    .offset(x: 8, y: -8)
            }
        }
    }

    private func handleButtonTap() {
        let summary = usageManager.getUsageSummary(for: userPrefs.userId)

        if summary.hasReachedLimit && summary.subscriptionTier == .free {
            showUpgradeSheet = true
        } else if summary.subscriptionTier == .free {
            showUpgradeSheet = true
        } else {
            showChatSheet = true
        }

        AppLogger.info("[AI] Chat button tapped - tier: \(summary.subscriptionTier), remaining: \(summary.conversationsRemaining)", category: .ai)
    }
}
