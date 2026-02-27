import SwiftUI

// MARK: - Celebration Card Container
/// Unified container for all celebration cards with consistent Duolingo-style theming
struct CelebrationCardContainer<Content: View>: View {
    let content: Content
    let primaryColor: Color
    let title: String
    let subtitle: String?
    let showConfetti: Bool
    let onDismiss: () -> Void
    
    @State private var confettiOffset: CGFloat = -100
    @State private var confettiOpacity: Double = 0
    
    init(
        primaryColor: Color = Color(red: 0.2, green: 0.6, blue: 0.9),
        title: String,
        subtitle: String? = nil,
        showConfetti: Bool = true,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: () -> Content
    ) {
        self.primaryColor = primaryColor
        self.title = title
        self.subtitle = subtitle
        self.showConfetti = showConfetti
        self.onDismiss = onDismiss
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }
            
            // Main celebration card
            VStack(spacing: 24) {
                // Title and subtitle
                VStack(spacing: 8) {
                    Text(title)
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                    
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .shadow(color: .black.opacity(0.3), radius: 1, x: 0, y: 1)
                    }
                }
                
                // Content area
                content
                
                // Continue button
                Button(action: {
                    onDismiss()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.black) // Black text for button
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 2)
                }
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(red: 0.85, green: 0.95, blue: 0.85)) // Light green background
                    .shadow(color: Color.black.opacity(0.2), radius: 20, x: 0, y: 10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(Color.white.opacity(0.3), lineWidth: 2)
                    )
            )
            .padding(.horizontal, 24)
            
            // Confetti overlay
            if showConfetti {
                CelebrationConfettiView(primaryColor: primaryColor)
                    .offset(y: confettiOffset)
                    .opacity(confettiOpacity)
            }
        }
        .onAppear {
            startConfettiAnimation()
        }
    }
    
    private func startConfettiAnimation() {
        guard showConfetti else { return }
        
        withAnimation(.easeOut(duration: 0.8)) {
            confettiOffset = 0
            confettiOpacity = 1.0
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeIn(duration: 1.0)) {
                confettiOpacity = 0
            }
        }
    }
}

// MARK: - Celebration Confetti View
/// Animated confetti particles for celebration effects
struct CelebrationConfettiView: View {
    let primaryColor: Color
    @State private var particles: [ConfettiParticle] = []
    
    var body: some View {
        ZStack {
            ForEach(particles, id: \.id) { particle in
                Circle()
                    .fill(particle.color)
                    .frame(width: particle.size, height: particle.size)
                    .offset(x: particle.x, y: particle.y)
                    .opacity(particle.opacity)
                    .rotationEffect(.degrees(particle.rotation))
            }
        }
        .onAppear {
            generateParticles()
            animateParticles()
        }
    }
    
    private func generateParticles() {
        particles = (0..<50).map { _ in
            ConfettiParticle(
                x: Double.random(in: -200...200),
                y: -100,
                size: Double.random(in: 4...12),
                color: [primaryColor, Color.yellow, Color.orange, Color.pink, Color.purple].randomElement() ?? primaryColor,
                rotation: Double.random(in: 0...360),
                opacity: 1.0
            )
        }
    }
    
    private func animateParticles() {
        withAnimation(.easeOut(duration: 3.0)) {
            for i in particles.indices {
                particles[i].y += 800
                particles[i].rotation += 720
                particles[i].opacity = 0.0
            }
        }
    }
}

// MARK: - Confetti Particle Model
struct ConfettiParticle {
    let id = UUID()
    var x: Double
    var y: Double
    let size: Double
    let color: Color
    var rotation: Double
    var opacity: Double
}

// MARK: - Preview
#Preview {
    CelebrationCardContainer(
        primaryColor: .green,
        title: "Achievement Unlocked!",
        subtitle: "You've completed your first focus session"
    ) {
        DuolingoStyleBadge(
            primaryColor: .green,
            emoji: "🎉",
            progress: 1.0,
            size: 120
        )
    }
}
