import SwiftUI

// MARK: - Circular Pillar Gauge (HUD Style)
struct CircularPillarGaugeView: View {
    let label: String
    let score: Double
    let icon: String
    let position: GaugePosition
    
    @State private var animatedScore: Double = 0
    
    enum GaugePosition {
        case left, right
    }
    
    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                // Background circle
                Circle()
                    .stroke(Color.white.opacity(0.2), lineWidth: 5)
                    .frame(width: 64, height: 64)
                
                // Progress circle
                Circle()
                    .trim(from: 0, to: animatedScore / 100)
                    .stroke(scoreColor, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .frame(width: 64, height: 64)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 1.0), value: animatedScore)
                
                // Icon and score
                VStack(spacing: 2) {
                    Text(icon)
                        .font(.system(size: 20))
                    Text("\(Int(animatedScore))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            
            // Label
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.2))
                .clipShape(Capsule())
                .backdrop(BlurEffect(style: .systemThinMaterial))
        }
        .onAppear {
            animatedScore = score
        }
        .onChange(of: score) { oldValue, newValue in
            animatedScore = newValue
        }
    }
    
    private var scoreColor: Color {
        switch animatedScore {
        case 80...100:
            return Color.green
        case 60..<80:
            return Color.orange
        case 40..<60:
            return Color(red: 1.0, green: 0.45, blue: 0.1) // Deep orange
        default:
            return Color.red
        }
    }
}

// MARK: - Blur Effect Helper
struct BlurEffect: UIViewRepresentable {
    let style: UIBlurEffect.Style
    
    func makeUIView(context: Context) -> UIVisualEffectView {
        return UIVisualEffectView(effect: UIBlurEffect(style: style))
    }
    
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

// MARK: - View Extension for Backdrop
extension View {
    func backdrop<Background: View>(_ background: Background) -> some View {
        self.background(background)
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        LinearGradient(
            colors: [.blue, .purple],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        
        HStack {
            CircularPillarGaugeView(
                label: "Metabolic",
                score: 75,
                icon: "🔥",
                position: .left
            )
            
            Spacer()
            
            CircularPillarGaugeView(
                label: "Neural",
                score: 45,
                icon: "🧠",
                position: .right
            )
        }
        .padding(.horizontal, 20)
    }
}
