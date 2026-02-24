import SwiftUI

// MARK: - Avatar Habitat View (Main Component)
struct AvatarHabitatView: View {
    let healthData: HealthData
    let currentTime: Date
    let onCustomizeAvatar: () -> Void
    
    @State private var avatarConfig: AvatarConfig = AvatarConfig()
    @State private var currentAction: AvatarAction = .idle
    
    var body: some View {
        DynamicSkyHabitatView(currentTime: currentTime) {
            VStack(spacing: 0) {
                // HUD Gauges
                ZStack {
                    HStack {
                        CircularPillarGaugeView(
                            label: "Metabolic",
                            score: healthData.metabolicScore,
                            icon: "🔥",
                            position: .left
                        )
                        .padding(.leading, 16)
                        .padding(.top, 80)
                        
                        Spacer()
                        
                        CircularPillarGaugeView(
                            label: "Neural",
                            score: healthData.neuralScore,
                            icon: "🧠",
                            position: .right
                        )
                        .padding(.trailing, 16)
                        .padding(.top, 80)
                    }
                }
                
                // Central Avatar
                VStack(spacing: 16) {
                    Spacer()
                    
                    // Avatar with scale
                    ZStack {
                        AnimatedAvatarView(
                            config: avatarConfig,
                            currentAction: currentAction,
                            mood: healthData.mood
                        )
                        .scaleEffect(2.5) // Larger avatar (150x150 equivalent)
                        .frame(width: 150, height: 150)
                    }
                    
                    // Customize button
                    Button(action: onCustomizeAvatar) {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 12))
                            Text("Customize")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .foregroundColor(.gray.opacity(0.8))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.9))
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    }
                    
                    // Speech bubble
                    VStack(spacing: 0) {
                        // Bubble tail pointing up
                        Triangle()
                            .fill(Color.white.opacity(0.95))
                            .frame(width: 20, height: 10)
                        
                        // Bubble content
                        Text(healthData.avatarMessage)
                            .font(.system(size: 14))
                            .foregroundColor(.gray.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color.white.opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                    }
                    .frame(maxWidth: 280)
                    
                    // Circadian & Energy info bar
                    HStack(spacing: 8) {
                        Text("🌙")
                        Text("Circadian: \(Int(healthData.circadianScore))%")
                            .font(.system(size: 12, weight: .medium))
                        
                        Text("•")
                            .foregroundColor(.white.opacity(0.6))
                        
                        Text("Energy: \(Int(healthData.energyScore))%")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.2))
                    .clipShape(Capsule())
                    .backdrop(BlurEffect(style: .systemThinMaterial))
                    
                    Spacer()
                }
                .padding(.vertical, 20)
            }
        }
        .frame(minHeight: 400)
    }
}

// MARK: - Triangle Shape (for speech bubble tail)
struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Health Data Model
struct HealthData {
    // Pillar scores (0-100)
    var metabolicScore: Double
    var circadianScore: Double
    var neuralScore: Double
    
    // Avatar state
    var mood: AvatarMood
    var avatarMessage: String
    
    // Computed energy score
    var energyScore: Double {
        (metabolicScore + circadianScore + neuralScore) / 3.0
    }
    
    // Activity data (24-hour arrays)
    var waterActivities: [Int] = Array(repeating: 0, count: 24)
    var mealActivities: [Int] = Array(repeating: 0, count: 24)
    var coffeeActivities: [Int] = Array(repeating: 0, count: 24)
    var exerciseActivities: [Int] = Array(repeating: 0, count: 24)
    var sleepHours: [Int] = Array(repeating: 0, count: 24)
    var lightExposure: [Int] = Array(repeating: 0, count: 24)
    var recoveryActivities: [Int] = Array(repeating: 0, count: 24)
    
    // Sleep data
    var isSleeping: Bool = false
    var sleepDuration: Double = 0 // hours
    
    // Static example data for preview
    static var example: HealthData {
        HealthData(
            metabolicScore: 75,
            circadianScore: 45,
            neuralScore: 88,
            mood: .happy,
            avatarMessage: "Great job staying hydrated! Let's keep that energy up! 💪",
            waterActivities: [0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0],
            mealActivities: [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0],
            coffeeActivities: [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            sleepDuration: 7.5
        )
    }
}

// MARK: - Preview
#Preview {
    ScrollView {
        VStack(spacing: 16) {
            AvatarHabitatView(
                healthData: .example,
                currentTime: Date(),
                onCustomizeAvatar: {
                    print("Customize avatar tapped")
                }
            )
            .padding(.horizontal)
        }
    }
    .background(Color(red: 0.96, green: 0.97, blue: 0.98))
}
