import Foundation
import SwiftUI

struct MealTimingView: View {
    let time: String
    let title: String
    let calories: String
    let description: String
    let tcmPhase: String
    let icon: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(isActive ? .primaryRed : .secondary)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(time)
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    Spacer()

                    Text(calories)
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.2))
                        .foregroundColor(.orange)
                        .cornerRadius(6)
                }

                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text(tcmPhase)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .italic()

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}
