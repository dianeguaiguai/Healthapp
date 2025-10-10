import SwiftUI

// MARK: - Level Up Celebration
/// Duolingo-inspired level up celebration with confetti and rewards
struct LevelUpCelebration: View {
    let newLevel: Int
    let oldLevel: Int
    let onDismiss: () -> Void
    
    @State private var showContent = false
    @State private var showConfetti = false
    @State private var showRewards = false
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture {
                    dismissCelebration()
                }
            
            // Main celebration card
            VStack(spacing: 24) {
                // Level up animation
                LevelUpAnimation(
                    oldLevel: oldLevel,
                    newLevel: newLevel,
                    showContent: $showContent
                )
                
                if showContent {
                    // Level info
                    LevelInfoCard(level: xpSystem.getLevel(newLevel))
                    
                    // Rewards
                    if showRewards {
                        RewardsCard(rewards: xpSystem.getLevel(newLevel).rewards)
                    }
                    
                    // Continue button
                    Button(action: dismissCelebration) {
                        Text("Continue")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        xpSystem.getLevel(newLevel).colorValue,
                                        xpSystem.getLevel(newLevel).colorValue.opacity(0.8)
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                    }
                    .padding(.horizontal)
                }
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
            .scaleEffect(showContent ? 1.0 : 0.8)
            .opacity(showContent ? 1.0 : 0.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showContent)
            
            // Confetti overlay
            if showConfetti {
                ConfettiOverlay()
            }
        }
        .onAppear {
            startCelebration()
        }
    }
    
    private func startCelebration() {
        // Haptic feedback
        HapticManager.shared.impact(style: .heavy)
        
        // Show confetti
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showConfetti = true
        }
        
        // Show content
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showContent = true
        }
        
        // Show rewards
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            showRewards = true
        }
        
        // Auto dismiss after 5 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            dismissCelebration()
        }
    }
    
    private func dismissCelebration() {
        withAnimation(.easeInOut(duration: 0.3)) {
            showContent = false
            showConfetti = false
            showRewards = false
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            onDismiss()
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
                            .foregroundColor(.white)
                        
                        // Sparkles for new level
                        if showSparkles {
                            ForEach(0..<6, id: \.self) { index in
                                Image(systemName: "sparkle")
                                    .font(.caption)
                                    .foregroundColor(.white)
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
                .foregroundColor(level.colorValue)
            
            Text(level.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(16)
    }
}

// MARK: - Rewards Card
struct RewardsCard: View {
    let rewards: [LevelReward]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "gift.fill")
                    .foregroundColor(.orange)
                
                Text("New Rewards Unlocked!")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            
            ForEach(rewards, id: \.id) { reward in
                HStack(spacing: 12) {
                    Image(systemName: reward.icon)
                        .font(.title3)
                        .foregroundColor(.orange)
                        .frame(width: 24)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(reward.title)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Text(reward.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Text(reward.value)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.2))
                        .cornerRadius(8)
                }
                .padding(.vertical, 4)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.3), lineWidth: 2)
        )
    }
}

// MARK: - Confetti Overlay
struct ConfettiOverlay: View {
    @State private var confettiPieces: [ConfettiPiece] = []
    
    var body: some View {
        ZStack {
            ForEach(confettiPieces, id: \.id) { piece in
                ConfettiPieceView(piece: piece)
            }
        }
        .onAppear {
            generateConfetti()
        }
    }
    
    private func generateConfetti() {
        confettiPieces = (0..<50).map { _ in
            ConfettiPiece(
                id: UUID(),
                x: Double.random(in: 0...UIScreen.main.bounds.width),
                y: -50,
                color: [.red, .blue, .green, .orange, .purple, .yellow].randomElement() ?? .blue,
                rotation: Double.random(in: 0...360)
            )
        }
    }
}

