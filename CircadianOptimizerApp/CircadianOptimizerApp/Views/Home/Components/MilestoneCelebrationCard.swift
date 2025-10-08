import SwiftUI

// MARK: - Milestone Celebration Card
/// Duolingo-inspired full-screen celebration overlay with confetti animation
/// Displays when user reaches streak milestones (3, 7, 14, 30, 100 days)
struct MilestoneCelebrationCard: View {
    let milestone: MilestoneManager.Milestone
    let onDismiss: () -> Void

    @State private var showConfetti = false
    @State private var showBadge = false
    @State private var showButtons = false

    var body: some View {
        ZStack {
            // Semi-transparent background
            Color.black.opacity(0.6)
                .ignoresSafeArea()
                .onTapGesture {
                    dismissWithAnimation()
                }

            // Confetti Layer
            if showConfetti {
                ConfettiView()
                    .ignoresSafeArea()
            }

            // Celebration Card
            VStack(spacing: 32) {
                // Header
                VStack(spacing: 12) {
                    Text("🎉 AMAZING! 🎉")
                        .font(.title2.bold())
                        .foregroundColor(.white)

                    // Badge Icon with animation
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        milestone.badgeColor,
                                        milestone.badgeColor.opacity(0.7)
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 120, height: 120)
                            .shadow(color: milestone.badgeColor.opacity(0.5), radius: 20, x: 0, y: 10)

                        Text(milestone.emoji)
                            .font(.system(size: 60))
                    }
                    .scaleEffect(showBadge ? 1.0 : 0.3)
                    .rotationEffect(.degrees(showBadge ? 0 : -180))
                    .opacity(showBadge ? 1.0 : 0.0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.6, blendDuration: 0), value: showBadge)

                    // Milestone Title
                    Text("\(milestone.days)-DAY STREAK!")
                        .font(.largeTitle.bold())
                        .foregroundColor(.white)

                    Text(milestone.title)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.white.opacity(0.9))
                }

                // Motivational Message
                Text(milestone.message)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 24)

                // Unlock Feature (if available)
                if let unlockFeature = milestone.unlockFeature {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.open.fill")
                            .font(.caption)
                        Text("Unlocked: \(unlockFeature)")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.emeraldGreen)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.emeraldGreen.opacity(0.2))
                    )
                }

                // Action Buttons
                if showButtons {
                    VStack(spacing: 12) {
                        // Claim Badge Button
                        Button(action: {
                            HapticManager.shared.notification(type: .success)
                            dismissWithAnimation()
                        }) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.headline)
                                Text("Claim Your Badge")
                                    .font(.headline)
                                    .fontWeight(.bold)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        milestone.badgeColor,
                                        milestone.badgeColor.opacity(0.8)
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                        }

                        // Share Button
                        Button(action: {
                            shareAchievement()
                        }) {
                            HStack {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.subheadline)
                                Text("Share Achievement")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(.white.opacity(0.9))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.white.opacity(0.3), lineWidth: 2)
                            )
                        }
                    }
                    .opacity(showButtons ? 1.0 : 0.0)
                    .animation(.easeIn(duration: 0.3).delay(0.6), value: showButtons)
                }
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color(red: 0.2, green: 0.2, blue: 0.3),
                                Color(red: 0.15, green: 0.15, blue: 0.25)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: .black.opacity(0.3), radius: 30, x: 0, y: 20)
            )
            .padding(.horizontal, 24)
        }
        .onAppear {
            startCelebrationSequence()

            // Auto-dismiss after 10 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                dismissWithAnimation()
            }
        }
    }

    // MARK: - Helper Functions

    private func startCelebrationSequence() {
        // Trigger haptic feedback
        HapticManager.shared.notification(type: .success)

        // Sequence animations
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showConfetti = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showBadge = true
            HapticManager.shared.impact(style: .heavy)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            showButtons = true
        }
    }

    private func dismissWithAnimation() {
        withAnimation(.easeOut(duration: 0.3)) {
            onDismiss()
        }
    }

    private func shareAchievement() {
        let shareText = "🎉 I just reached a \(milestone.days)-day streak on CircadianOptimizer! \(milestone.emoji)"

        let activityVC = UIActivityViewController(
            activityItems: [shareText],
            applicationActivities: nil
        )

        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootViewController = windowScene.windows.first?.rootViewController {
            rootViewController.present(activityVC, animated: true)
        }

        HapticManager.shared.impact(style: .light)
    }
}

// MARK: - Confetti View
struct ConfettiView: View {
    @State private var confettiPieces: [ConfettiPiece] = []

    var body: some View {
        ZStack {
            ForEach(confettiPieces) { piece in
                ConfettiPieceView(piece: piece)
            }
        }
        .onAppear {
            generateConfetti()
        }
    }

    private func generateConfetti() {
        let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]

        for _ in 0..<50 {
            let piece = ConfettiPiece(
                id: UUID(),
                x: CGFloat.random(in: 0...UIScreen.main.bounds.width),
                y: -50,
                color: colors.randomElement() ?? .blue,
                rotation: Double.random(in: 0...360)
            )
            confettiPieces.append(piece)
        }
    }
}

// MARK: - Confetti Piece
struct ConfettiPiece: Identifiable {
    let id: UUID
    let x: CGFloat
    let y: CGFloat
    let color: Color
    let rotation: Double
}

struct ConfettiPieceView: View {
    let piece: ConfettiPiece

    @State private var yPosition: CGFloat = -50
    @State private var rotationAngle: Double = 0
    @State private var opacity: Double = 1.0

    var body: some View {
        Circle()
            .fill(piece.color)
            .frame(width: 10, height: 10)
            .position(x: piece.x, y: yPosition)
            .rotationEffect(.degrees(rotationAngle))
            .opacity(opacity)
            .onAppear {
                withAnimation(
                    Animation
                        .linear(duration: Double.random(in: 2.0...4.0))
                        .repeatCount(1, autoreverses: false)
                ) {
                    yPosition = UIScreen.main.bounds.height + 100
                }

                withAnimation(
                    Animation
                        .linear(duration: Double.random(in: 1.0...2.0))
                        .repeatForever(autoreverses: false)
                ) {
                    rotationAngle = piece.rotation + 360
                }

                withAnimation(
                    Animation
                        .linear(duration: 3.0)
                        .delay(1.0)
                ) {
                    opacity = 0.0
                }
            }
    }
}

// MARK: - Preview
struct MilestoneCelebrationCard_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.blue.ignoresSafeArea()

            MilestoneCelebrationCard(
                milestone: MilestoneManager.Milestone(
                    days: 7,
                    title: "One Week Warrior!",
                    message: "A full week of dedication - you're unstoppable!",
                    emoji: "🔥",
                    badgeColor: .orange,
                    unlockFeature: "Streak Freeze"
                ),
                onDismiss: {}
            )
        }
    }
}
