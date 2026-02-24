import Foundation
import SwiftUI

struct EnergyTimeSlotView: View {
    let timeSlot: EnergyTimeSlot
    let isActive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: timeSlot.icon)
                .font(.title3)
                .foregroundColor(isActive ? .primaryRed : .secondary)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(timeSlot.hour):00")
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Spacer()

                    Text(timeSlot.level)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(energyLevelColor.opacity(0.2))
                        .foregroundColor(energyLevelColor)
                        .cornerRadius(8)
                }

                Text(timeSlot.activity)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(timeSlot.tcmPhase)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .italic()

                Text(timeSlot.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }

    private var energyLevelColor: Color {
        switch timeSlot.level {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
        default: return .secondary
        }
    }
}
