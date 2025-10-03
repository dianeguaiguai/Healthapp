import Foundation
import SwiftUI
import EventKit

struct EventCardView: View {
    let event: EKEvent
    let currentTime: Date

    private var isActive: Bool {
        currentTime >= event.startDate && currentTime <= event.endDate
    }

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                VStack {
                    Text(event.startDate, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Rectangle()
                        .fill(isActive ? Color.primaryRed : Color.secondary)
                        .frame(width: 3, height: 40)
                        .cornerRadius(2)
                    Text(event.endDate, style: .time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title ?? "Untitled Event")
                        .font(.headline)
                        .foregroundColor(isActive ? .primaryRed : .primary)

                    if let location = event.location, !location.isEmpty {
                        Label(location, systemImage: "location")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Text("\(formatDuration(event.endDate.timeIntervalSince(event.startDate)))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if isActive {
                    Image(systemName: "play.circle.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title2)
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}
