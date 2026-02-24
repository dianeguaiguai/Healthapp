import Foundation
import SwiftUI

struct MealTimingDetailCard: View {
    let time: String
    let title: String
    let calories: String
    let description: String
    let tcmPhase: String
    let icon: String
    let color: Color
    let recommendations: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 60, height: 60)

                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundColor(color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title3)
                        .fontWeight(.bold)

                    Text(time)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "flame.fill")
                        .font(.caption)
                        .foregroundColor(color)
                    Text(calories)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }

                HStack(alignment: .top) {
                    Image(systemName: "info.circle.fill")
                        .font(.caption)
                        .foregroundColor(color)
                    Text("\(tcmPhase): \(description)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Recommendations:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)

                ForEach(recommendations, id: \.self) { recommendation in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(color)
                        Text(recommendation)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(20)
        .background(color.opacity(0.05))
        .cornerRadius(16)
    }
}
