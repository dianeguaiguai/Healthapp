import Foundation
import SwiftUI

struct EnergyRatingButton: View {
    let rating: Int
    let isSelected: Bool
    let showAnimation: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(emoji)
                    .font(.largeTitle)
                    .scaleEffect(isSelected ? (showAnimation ? 1.3 : 1.1) : 1.0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6), value: showAnimation)

                Text(label)
                    .font(.caption2)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundColor(isSelected ? .primaryRed : .secondary)
            }
            .frame(width: 50, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color.primaryRed.opacity(0.1) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var emoji: String {
        switch rating {
        case 5: return "🔥"
        case 4: return "⚡"
        case 3: return "😊"
        case 2: return "😴"
        case 1: return "😵"
        default: return "❓"
        }
    }

    private var label: String {
        switch rating {
        case 5: return "Peak"
        case 4: return "High"
        case 3: return "Good"
        case 2: return "Low"
        case 1: return "Tired"
        default: return "?"
        }
    }
}
