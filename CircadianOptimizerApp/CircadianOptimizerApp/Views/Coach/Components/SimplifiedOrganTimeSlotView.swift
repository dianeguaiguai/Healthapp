import Foundation
import SwiftUI

struct SimplifiedOrganTimeSlotView: View {
    let timeSlot: OrganTimeSlot
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Chinese Character Circle - Red for active, Gray for inactive
            ZStack {
                Circle()
                    .fill(isActive ? Color.primaryRed : Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)

                Text(getChineseCharacter())
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }

            // Organ Info
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(timeSlot.organ)
                        .font(.headline)
                        .foregroundColor(isActive ? Color.primaryRed : .primary)

                    Text(getTimeRange())
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text(getShortDescription())
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(isActive ? Color.primaryRed.opacity(0.05) : Color.clear)
        .cornerRadius(12)
    }

    private func getTimeRange() -> String {
        let endHour = (timeSlot.hour + 2) % 24
        return "\(formatHour(timeSlot.hour))-\(formatHour(endHour))"
    }

    private func formatHour(_ hour: Int) -> String {
        if hour == 0 { return "12 AM" }
        else if hour < 12 { return "\(hour) AM" }
        else if hour == 12 { return "12 PM" }
        else { return "\(hour - 12) PM" }
    }

    private func getChineseCharacter() -> String {
        switch timeSlot.organ {
        case "Large Intestine": return "大腸"
        case "Stomach": return "胃"
        case "Spleen": return "脾"
        case "Heart": return "心"
        case "Small Intestine": return "小腸"
        case "Bladder": return "膀胱"
        case "Kidney": return "腎"
        case "Pericardium": return "心包"
        case "Triple Burner": return "三焦"
        case "Gallbladder": return "膽"
        case "Liver": return "肝"
        case "Lung": return "肺"
        default: return "時"
        }
    }

    private func getShortDescription() -> String {
        switch timeSlot.organ {
        case "Lung": return "Deep sleep, breathing exercises"
        case "Large Intestine": return "Elimination, cold exposure"
        case "Stomach": return "Largest meal, nourishment"
        case "Spleen": return "Mental work, first focus block"
        case "Heart": return "Social interactions, light activities"
        case "Small Intestine": return "Processing info, second focus block"
        case "Bladder": return "Study, intellectual work, hydration"
        case "Kidney": return "Dinner, gentle exercise, family time"
        case "Pericardium": return "Relaxation, intimate conversations"
        case "Triple Burner": return "Preparing for sleep, stretching"
        case "Gallbladder": return "Decision making, planning"
        case "Liver": return "Deep sleep, detoxification"
        default: return "Energy transition"
        }
    }
}
