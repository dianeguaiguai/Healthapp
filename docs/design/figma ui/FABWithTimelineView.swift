import SwiftUI

// MARK: - FAB with Timeline View
struct FABWithTimelineView: View {
    let type: ActionType
    let icon: String
    let label: String
    let color: Color
    let activities: [Int] // 24 hours of activity counts
    let optimalWindows: [OptimalWindow]
    let currentTime: Date
    let onAction: () -> Void
    
    @State private var particleTrigger = UUID()
    
    var body: some View {
        HStack(spacing: 16) {
            // FAB Button
            Button(action: {
                onAction()
                particleTrigger = UUID()
            }) {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 64, height: 64)
                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                    
                    Text(icon)
                        .font(.system(size: 32))
                    
                    // Optimal time indicator
                    if isOptimalTime {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 12, height: 12)
                            .offset(x: 20, y: -20)
                            .modifier(PulseModifier())
                    }
                }
            }
            .scaleEffect(isOptimalTime ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.3), value: isOptimalTime)
            
            // Timeline section
            VStack(alignment: .leading, spacing: 8) {
                // Header
                HStack {
                    Text(label)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.gray.opacity(0.8))
                    
                    if isOptimalTime {
                        Text("Optimal time")
                            .font(.system(size: 11))
                            .foregroundColor(.green)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.1))
                            .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Text("\(totalActivities) times today")
                        .font(.system(size: 12))
                        .foregroundColor(.gray.opacity(0.6))
                }
                
                // Timeline bar
                TimelineBarView(
                    activities: activities,
                    optimalWindows: optimalWindows,
                    currentTime: currentTime,
                    color: color,
                    icon: icon
                )
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .backdrop(BlurEffect(style: .systemThinMaterial))
        .overlay(
            ParticleEffectView(color: color, triggerID: particleTrigger)
                .allowsHitTesting(false)
        )
    }
    
    private var isOptimalTime: Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return optimalWindows.contains { window in
            hour >= window.startHour && hour < window.endHour
        }
    }
    
    private var totalActivities: Int {
        activities.reduce(0, +)
    }
}

// MARK: - Timeline Bar View
struct TimelineBarView: View {
    let activities: [Int]
    let optimalWindows: [OptimalWindow]
    let currentTime: Date
    let color: Color
    let icon: String
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.gray.opacity(0.2))
                
                // Optimal windows with glow
                ForEach(optimalWindows) { window in
                    RoundedRectangle(cornerRadius: 16)
                        .fill(
                            LinearGradient(
                                colors: [
                                    window.color.opacity(0),
                                    window.color.opacity(0.5),
                                    window.color.opacity(0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * CGFloat(window.endHour - window.startHour) / 24)
                        .offset(x: geometry.size.width * CGFloat(window.startHour) / 24)
                        .modifier(PulseGlowModifier())
                }
                
                // Activity markers
                ForEach(0..<24, id: \.self) { hour in
                    if activities[hour] > 0 {
                        Text(icon)
                            .font(.system(size: 14))
                            .position(
                                x: geometry.size.width * (CGFloat(hour) + 0.5) / 24,
                                y: geometry.size.height / 2
                            )
                    }
                }
                
                // Current time indicator (playhead)
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2)
                    .shadow(color: .black.opacity(0.3), radius: 2)
                    .position(x: currentTimePosition(in: geometry), y: geometry.size.height / 2)
            }
        }
        .frame(height: 32)
    }
    
    private func currentTimePosition(in geometry: GeometryProxy) -> CGFloat {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        let timePercent = (Double(hour) + Double(minute) / 60.0) / 24.0
        return geometry.size.width * CGFloat(timePercent)
    }
}

// MARK: - Supporting Types
enum ActionType {
    case water, meals, coffee, exercise, sleep, light, recovery
}

struct OptimalWindow: Identifiable {
    let id = UUID()
    let startHour: Int
    let endHour: Int
    let color: Color
}

// MARK: - Animation Modifiers
struct PulseModifier: ViewModifier {
    @State private var isPulsing = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? 1.2 : 1.0)
            .opacity(isPulsing ? 0.6 : 1.0)
            .animation(
                .easeInOut(duration: 0.8)
                .repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear {
                isPulsing = true
            }
    }
}

struct PulseGlowModifier: ViewModifier {
    @State private var isPulsing = false
    
    func body(content: Content) -> some View {
        content
            .opacity(isPulsing ? 0.7 : 0.4)
            .animation(
                .easeInOut(duration: 2.0)
                .repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear {
                isPulsing = true
            }
    }
}

// MARK: - Preview
#Preview {
    VStack(spacing: 16) {
        FABWithTimelineView(
            type: .water,
            icon: "💧",
            label: "Water",
            color: .blue,
            activities: [0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0],
            optimalWindows: [
                OptimalWindow(startHour: 7, endHour: 9, color: .green),
                OptimalWindow(startHour: 12, endHour: 14, color: .green),
                OptimalWindow(startHour: 16, endHour: 18, color: .green)
            ],
            currentTime: Date(),
            onAction: {
                print("Water logged!")
            }
        )
        
        FABWithTimelineView(
            type: .coffee,
            icon: "☕",
            label: "Coffee",
            color: .brown,
            activities: [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            optimalWindows: [
                OptimalWindow(startHour: 9, endHour: 11, color: .orange),
                OptimalWindow(startHour: 13, endHour: 15, color: .orange)
            ],
            currentTime: Date(),
            onAction: {
                print("Coffee logged!")
            }
        )
    }
    .padding()
    .background(Color.gray.opacity(0.1))
}
