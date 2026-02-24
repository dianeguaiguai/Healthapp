import SwiftUI

// MARK: - Duolingo Style Badge Component
/// Duolingo-inspired achievement badge with circular progress ring and star center
/// Features vibrant colors, glowing effects, and smooth animations
struct DuolingoStyleBadge: View {
    let primaryColor: Color
    let emoji: String?
    let icon: String?
    let number: Int?
    let progress: Double // 0.0 to 1.0
    let size: CGFloat
    
    @State private var isAnimating = false
    @State private var showProgressRing = false
    @State private var showStar = false
    @State private var pulseScale: CGFloat = 1.0
    
    init(
        primaryColor: Color,
        emoji: String? = nil,
        icon: String? = nil,
        number: Int? = nil,
        progress: Double = 1.0,
        size: CGFloat = 120
    ) {
        self.primaryColor = primaryColor
        self.emoji = emoji
        self.icon = icon
        self.number = number
        self.progress = progress
        self.size = size
    }
    
    var body: some View {
        ZStack {
            // Outer glow ring (yellow/gold progress ring)
            Circle()
                .trim(from: 0, to: showProgressRing ? progress : 0)
                .stroke(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color(red: 1.0, green: 0.84, blue: 0.0), // Gold
                            Color(red: 1.0, green: 0.65, blue: 0.0)  // Orange-gold
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .frame(width: size + 24, height: size + 24)
                .rotationEffect(.degrees(-90))
                .opacity(showProgressRing ? 1.0 : 0.0)
                .animation(.easeInOut(duration: 0.8), value: showProgressRing)
            
            // Inner vibrant circle (primary color)
            Circle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            primaryColor,
                            primaryColor.opacity(0.8)
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .shadow(color: primaryColor.opacity(0.6), radius: 20, x: 0, y: 10)
                .scaleEffect(pulseScale)
            
            // Pulsing glow effect
            Circle()
                .fill(primaryColor.opacity(0.3))
                .frame(width: size + 20, height: size + 20)
                .scaleEffect(isAnimating ? 1.2 : 1.0)
                .opacity(isAnimating ? 0.0 : 0.6)
                .animation(
                    Animation.easeInOut(duration: 1.5)
                        .repeatForever(autoreverses: false),
                    value: isAnimating
                )
            
            // Content (emoji, icon, or number)
            if let emoji = emoji {
                Text(emoji)
                    .font(.system(size: size * 0.5))
                    .scaleEffect(showStar ? 1.0 : 0.3)
                    .opacity(showStar ? 1.0 : 0.0)
            } else if let number = number {
                Text("\(number)")
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundColor(.blue)
                    .scaleEffect(showStar ? 1.0 : 0.3)
                    .opacity(showStar ? 1.0 : 0.0)
            } else if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundColor(.white)
                    .scaleEffect(showStar ? 1.0 : 0.3)
                    .opacity(showStar ? 1.0 : 0.0)
            }
            
            // Sparkle star overlay (for full progress)
            if progress >= 1.0 && showStar {
                ForEach(0..<8, id: \.self) { index in
                    Image(systemName: "sparkle")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                        .offset(
                            x: cos(Double(index) * .pi / 4) * (size * 0.6),
                            y: sin(Double(index) * .pi / 4) * (size * 0.6)
                        )
                        .opacity(showStar ? 1.0 : 0.0)
                        .animation(
                            Animation.easeInOut(duration: 1.0)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.1),
                            value: showStar
                        )
                }
            }
        }
        .onAppear {
            startAnimation()
        }
    }
    
    private func startAnimation() {
        // Show progress ring first
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.easeInOut(duration: 0.8)) {
                showProgressRing = true
            }
        }
        
        // Show star/content
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6)) {
                showStar = true
                pulseScale = 1.0
            }
        }
        
        // Start pulsing animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            isAnimating = true
        }
    }
}

// MARK: - Duolingo Style Celebration Container
/// Container that provides the Duolingo-inspired celebration background and styling
struct DuolingoCelebrationContainer<Content: View>: View {
    let content: Content
    let primaryColor: Color
    
    init(primaryColor: Color = Color(red: 0.2, green: 0.6, blue: 0.9), @ViewBuilder content: () -> Content) {
        self.primaryColor = primaryColor
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            // Vibrant background gradient
            LinearGradient(
                gradient: Gradient(colors: [
                    primaryColor.opacity(0.95),
                    primaryColor.opacity(0.85),
                    primaryColor.opacity(0.75)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            content
        }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        
        VStack(spacing: 40) {
            DuolingoStyleBadge(
                primaryColor: .green,
                emoji: "🔥",
                progress: 1.0,
                size: 140
            )
            
            DuolingoStyleBadge(
                primaryColor: .blue,
                icon: "star.fill",
                progress: 0.75,
                size: 100
            )
            
            DuolingoStyleBadge(
                primaryColor: .orange,
                emoji: "⭐",
                progress: 1.0,
                size: 120
            )
        }
    }
}

