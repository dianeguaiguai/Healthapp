import Foundation
import SwiftUI

struct OrganTimeSlotView: View {
    let timeSlot: OrganTimeSlot
    let isActive: Bool

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                VStack {
                    Text(timeSlot.emoji)
                        .font(.title2)
                    Text("\(timeSlot.hour):00")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(timeSlot.organ)
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Text(timeSlot.element)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isActive {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title3)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
    }
}
