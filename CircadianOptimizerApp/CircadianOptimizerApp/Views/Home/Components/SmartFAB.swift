import SwiftUI

// MARK: - Smart Context Model
struct SmartContext {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
    let type: ContextType

    enum ContextType {
        case peakEnergyNow
        case peakEnergyAvailable
        case recoveryNeeded
    }

    static let peakEnergyNow = SmartContext(
        id: "peak-energy-now",
        title: "Focus Now",
        subtitle: "High energy time",
        icon: "bolt.circle.fill",
        color: .orange,
        type: .peakEnergyNow
    )

    static let peakEnergyAvailable = SmartContext(
        id: "peak-energy-available",
        title: "Schedule Focus",
        subtitle: "Next peak time",
        icon: "calendar.circle",
        color: .orange,
        type: .peakEnergyAvailable
    )

    static let recoveryNeeded = SmartContext(
        id: "recovery-needed",
        title: "Take Break",
        subtitle: "Recharge recommended",
        icon: "leaf.circle.fill",
        color: .blue,
        type: .recoveryNeeded
    )
}

// MARK: - Smart FAB Component
struct SmartFAB: View {
    let context: SmartContext?
    let onAction: () -> Void
    @State private var isPressed = false

    var body: some View {
        if let context = context {
            Button(action: {
                HapticManager.shared.impact(style: .light)
                onAction()
            }) {
                HStack(spacing: 10) {
                    Image(systemName: context.icon)
                        .font(.system(size: 18, weight: .semibold))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Text(context.subtitle)
                            .font(.caption2)
                            .fontWeight(.medium)
                            .opacity(0.9)
                    }
                }
                .foregroundColor(.gray)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(
                    .regularMaterial.opacity(0.9),
                    in: Capsule()
                )
                .background(
                    LinearGradient(
                        colors: [
                            context.color,
                            context.color.opacity(0.8)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    context.color.opacity(0.6),
                                    Color.clear
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
                .compositingGroup()
                .shadow(
                    color: context.color.opacity(0.3),
                    radius: 8,
                    x: 0,
                    y: 4
                )
                .shadow(
                    color: .black.opacity(0.1),
                    radius: 12,
                    x: 0,
                    y: 6
                )
                .scaleEffect(isPressed ? 0.95 : 1.0)
                .opacity(isPressed ? 0.8 : 1.0)
            }
            .pressEvents {
                isPressed = true
            } onRelease: {
                isPressed = false
            }
            .transition(.asymmetric(
                insertion: .scale(scale: 0.8).combined(with: .opacity),
                removal: .scale(scale: 0.9).combined(with: .opacity)
            ))
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: context.id)
            .animation(.easeInOut(duration: 0.15), value: isPressed)
        }
    }
}

// MARK: - Button Press Helpers
extension View {
    func pressEvents(onPress: @escaping () -> Void, onRelease: @escaping () -> Void) -> some View {
        modifier(PressEventsModifier(onPress: onPress, onRelease: onRelease))
    }
}

struct PressEventsModifier: ViewModifier {
    let onPress: () -> Void
    let onRelease: () -> Void

    func body(content: Content) -> some View {
        content
            .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in
                if pressing {
                    onPress()
                } else {
                    onRelease()
                }
            }, perform: {})
    }
}

// MARK: - Preview
#Preview {
    VStack(spacing: 20) {
        SmartFAB(context: .peakEnergyNow) {
            print("Peak Energy FAB tapped")
        }

        SmartFAB(context: .recoveryNeeded) {
            print("Recovery FAB tapped")
        }

        SmartFAB(context: .peakEnergyAvailable) {
            print("Peak Available FAB tapped")
        }
    }
    .padding()
    .background(Color.gray.opacity(0.1))
}