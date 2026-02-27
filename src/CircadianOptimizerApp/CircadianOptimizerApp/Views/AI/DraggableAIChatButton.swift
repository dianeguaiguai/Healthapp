import SwiftUI

// MARK: - Draggable AI Chat Button
/// Draggable version of AIChatButton that users can reposition when it blocks content
struct DraggableAIChatButton: View {
    @ObservedObject private var usageManager = AIUsageManager.shared
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var showChatSheet = false
    @State private var showUpgradeSheet = false

    // Drag state management
    @State private var position: CGPoint = CGPoint(x: 300, y: 400)
    @State private var isDragging = false
    @State private var dragOffset = CGSize.zero

    private let fabSize = CGSize(width: 120, height: 44) // Approximate button size

    var body: some View {
        // Only show if user has AI access
        if hasAIAccess {
            Button(action: {
                // Only handle tap if not dragging
                if !isDragging {
                    handleButtonTap()
                }
            }) {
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
                .shadow(color: .blue.opacity(isDragging ? 0.5 : 0.3), radius: isDragging ? 12 : 8, x: 0, y: isDragging ? 6 : 4)
                .scaleEffect(isDragging ? 1.05 : 1.0)
                .overlay(
                    // Usage indicator for non-Pro users
                    usageIndicatorOverlay,
                    alignment: .topTrailing
                )
            }
            .buttonStyle(.plain)
            .position(x: position.x + dragOffset.width, y: position.y + dragOffset.height)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if !isDragging {
                            isDragging = true
                            // Haptic feedback on drag start
                            let impactFeedback = UIImpactFeedbackGenerator(style: .medium)
                            impactFeedback.impactOccurred()
                        }
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        isDragging = false

                        // Calculate new position
                        let newPosition = CGPoint(
                            x: position.x + value.translation.width,
                            y: position.y + value.translation.height
                        )

                        // Apply constraints and save
                        let constrainedPosition = FABPositionManager.shared.constrainPosition(newPosition, fabSize: fabSize)
                        position = constrainedPosition
                        FABPositionManager.shared.saveAIFABPosition(constrainedPosition)

                        // Reset drag offset
                        dragOffset = .zero

                        // Haptic feedback on drag end
                        let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                        impactFeedback.impactOccurred()
                    }
            )
            .gesture(
                // Long press to reset position
                LongPressGesture(minimumDuration: 1.0)
                    .onEnded { _ in
                        withAnimation(.spring()) {
                            position = FABPositionManager.defaultAIFABPosition
                            FABPositionManager.shared.saveAIFABPosition(position)
                        }

                        // Haptic feedback for reset
                        let notificationFeedback = UINotificationFeedbackGenerator()
                        notificationFeedback.notificationOccurred(.success)
                    }
            )
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: position)
            .sheet(isPresented: $showChatSheet) {
                AIChatView()
            }
            .sheet(isPresented: $showUpgradeSheet) {
                AIUpgradeView()
            }
        }
    }

    // MARK: - Helper Methods (copied from original AIChatButton)

    private var hasAIAccess: Bool {
        userPrefs.hasAIEnhancedSubscription || userPrefs.hasAIProSubscription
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

        // Provide haptic feedback
        HapticManager.shared.impact(style: .light)

        if summary.hasReachedLimit && summary.subscriptionTier == .free {
            // Free tier reached limit - show upgrade
            showUpgradeSheet = true
        } else if summary.subscriptionTier == .free {
            // Free tier still has access - but limited to explanations only
            // Show upgrade sheet with explanation
            showUpgradeSheet = true
        } else {
            // Has AI subscription - show chat
            showChatSheet = true
        }

        // Log analytics
        AppLogger.info("[AI] Chat button tapped - tier: \(summary.subscriptionTier), remaining: \(summary.conversationsRemaining)", category: .ai)
    }
}