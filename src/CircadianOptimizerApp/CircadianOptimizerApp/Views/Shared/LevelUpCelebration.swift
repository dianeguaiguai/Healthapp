import SwiftUI

// MARK: - Level Up Celebration
/// Duolingo-inspired level up celebration with confetti and rewards
struct LevelUpCelebration: View {
    let newLevel: Int
    let oldLevel: Int
    let onDismiss: () -> Void
    
    @State private var showRewards = false
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        CelebrationCardContainer(
            primaryColor: xpSystem.getLevel(newLevel).colorValue,
            title: "LEVEL UP!",
            subtitle: "You've reached Level \(newLevel)!",
            showConfetti: true,
            onDismiss: onDismiss
        ) {
            VStack(spacing: 20) {
                // Duolingo-style level badge
                DuolingoStyleBadge(
                    primaryColor: xpSystem.getLevel(newLevel).colorValue,
                    number: newLevel,
                    progress: 1.0,
                    size: 140
                )
                
                // Level info
                LevelInfoCard(level: xpSystem.getLevel(newLevel))
                
                // Rewards
                if showRewards {
                    RewardsCard(rewards: xpSystem.getLevel(newLevel).rewards)
                }
            }
        }
        .onAppear {
            // Trigger haptic feedback
            HapticManager.shared.notification(type: .success)
            
            // Show rewards after a delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                showRewards = true
            }
            
            // Auto-dismiss after standardized delay
            DispatchQueue.main.asyncAfter(deadline: .now() + CelebrationConstants.autoDismissDelay) {
                onDismiss()
            }
        }
    }
}

// MARK: - Level Up Animation
struct LevelUpAnimation: View {
    let oldLevel: Int
    let newLevel: Int
    @Binding var showContent: Bool
    
    @State private var showOldLevel = false
    @State private var showArrow = false
    @State private var showNewLevel = false
    @State private var showSparkles = false
    
    var body: some View {
        VStack(spacing: 20) {
            // Level transition animation
            HStack(spacing: 40) {
                // Old level
                VStack {
                    ZStack {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 80, height: 80)
                        
                        Text("\(oldLevel)")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.gray)
                    }
                    .scaleEffect(showOldLevel ? 1.0 : 0.5)
                    .opacity(showOldLevel ? 1.0 : 0.0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: showOldLevel)
                    
                    Text("Level \(oldLevel)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .opacity(showOldLevel ? 1.0 : 0.0)
                }
                
                // Arrow
                Image(systemName: "arrow.right")
                    .font(.title)
                    .foregroundColor(.orange)
                    .scaleEffect(showArrow ? 1.2 : 0.8)
                    .opacity(showArrow ? 1.0 : 0.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: showArrow)
                
                // New level
                VStack {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        XPLevelSystem.shared.getLevel(newLevel).colorValue,
                                        XPLevelSystem.shared.getLevel(newLevel).colorValue.opacity(0.7)
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 80, height: 80)
                            .shadow(color: XPLevelSystem.shared.getLevel(newLevel).colorValue.opacity(0.5), radius: 10, x: 0, y: 5)
                        
                        Text("\(newLevel)")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.black)
                        
                        // Sparkles for new level
                        if showSparkles {
                            ForEach(0..<6, id: \.self) { index in
                                Image(systemName: "sparkle")
                                    .font(.caption)
                                    .foregroundColor(.black)
                                    .offset(
                                        x: cos(Double(index) * .pi / 3) * 45,
                                        y: sin(Double(index) * .pi / 3) * 45
                                    )
                                    .opacity(showSparkles ? 1 : 0)
                                    .animation(
                                        Animation.easeInOut(duration: 1.0)
                                            .repeatForever(autoreverses: true)
                                            .delay(Double(index) * 0.1),
                                        value: showSparkles
                                    )
                            }
                        }
                    }
                    .scaleEffect(showNewLevel ? 1.0 : 0.5)
                    .opacity(showNewLevel ? 1.0 : 0.0)
                    .animation(.spring(response: 0.6, dampingFraction: 0.7), value: showNewLevel)
                    
                    Text("Level \(newLevel)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(XPLevelSystem.shared.getLevel(newLevel).colorValue)
                        .opacity(showNewLevel ? 1.0 : 0.0)
                }
            }
            
            // Level up text
            Text("LEVEL UP!")
                .font(.title)
                .fontWeight(.black)
                .foregroundColor(XPLevelSystem.shared.getLevel(newLevel).colorValue)
                .scaleEffect(showNewLevel ? 1.2 : 0.8)
                .opacity(showNewLevel ? 1.0 : 0.0)
                .animation(.spring(response: 0.5, dampingFraction: 0.6), value: showNewLevel)
        }
        .onChange(of: showContent) { _, newValue in
            if newValue {
                startAnimation()
            }
        }
    }
    
    private func startAnimation() {
        // Show old level
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showOldLevel = true
        }
        
        // Show arrow
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showArrow = true
        }
        
        // Show new level
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            showNewLevel = true
        }
        
        // Show sparkles
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            showSparkles = true
        }
    }
}

// MARK: - Level Info Card
struct LevelInfoCard: View {
    let level: XPLevel
    
    var body: some View {
        VStack(spacing: 12) {
            Text(level.name)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.black)
            
            Text(level.description)
                .font(.subheadline)
                .foregroundColor(.black.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.1))
        )
    }
}

// MARK: - Rewards Card
struct RewardsCard: View {
    let rewards: [LevelReward]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "gift.fill")
                    .foregroundColor(.black)
                
                Text("New Rewards Unlocked!")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.black)
            }
            
            ForEach(rewards, id: \.id) { reward in
                HStack(spacing: 12) {
                    Image(systemName: reward.icon)
                        .font(.title3)
                        .foregroundColor(.black)
                        .frame(width: 24)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(reward.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.black)
                        
                        Text(reward.description)
                            .font(.caption)
                            .foregroundColor(.black.opacity(0.8))
                    }
                    
                    Spacer()
                    
                    Text(reward.value)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.1))
                        .cornerRadius(8)
                }
                .padding(.vertical, 4)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.black.opacity(0.1))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.black.opacity(0.2), lineWidth: 2)
        )
    }
}

// MARK: - Level Up Confetti Components
struct LevelUpConfettiOverlay: View {
    @State private var confettiPieces: [LevelUpConfettiPiece] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(confettiPieces, id: \.id) { piece in
                    LevelUpConfettiPieceView(piece: piece, containerHeight: geometry.size.height)
                }
            }
            .onAppear {
                generateConfetti(width: geometry.size.width)
            }
        }
    }

    private func generateConfetti(width: CGFloat) {
        confettiPieces = (0..<50).map { _ in
            LevelUpConfettiPiece(
                id: UUID(),
                x: CGFloat.random(in: 0...width),
                y: -50,
                color: [.red, .blue, .green, .orange, .purple, .yellow].randomElement() ?? .blue,
                rotation: Double.random(in: 0...360)
            )
        }
    }
}

struct LevelUpConfettiPiece: Identifiable {
    let id: UUID
    let x: CGFloat
    let y: CGFloat
    let color: Color
    let rotation: Double
}

struct LevelUpConfettiPieceView: View {
    let piece: LevelUpConfettiPiece
    let containerHeight: CGFloat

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
                    yPosition = containerHeight + 100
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
