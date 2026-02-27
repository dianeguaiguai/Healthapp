import SwiftUI

// MARK: - Simplified Activity Energy Card
struct SimplifiedActivityEnergyCard: View {
    let activity: FocusBlockType
    let baseline: ActivityFatigueBaseline
    let onUpdate: (ActivityFatigueBaseline) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Activity Header
            HStack {
                Image(systemName: activity.icon)
                    .font(.title2)
                    .foregroundColor(activity.color)
                
                Text(activity.rawValue)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
            }

            // Question 1: Duration (simplified - only ask this)
            VStack(alignment: .leading, spacing: 12) {
                Text("How long can you typically do this before feeling tired?")
                    .font(.subheadline)
                    .fontWeight(.medium)

                VStack(spacing: 8) {
                    ForEach(getDurationOptions(for: activity), id: \.0) { option in
                        Button(action: {
                            // Create a new baseline with updated value
                            var updated = ActivityFatigueBaseline(
                                activityId: baseline.activityId,
                                maxBlocksBeforeFatigue: option.0,
                                customAnswer: baseline.customAnswer,
                                createdDate: baseline.createdDate,
                                practiceCount: baseline.practiceCount
                            )
                            onUpdate(updated)
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.1)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text(option.2)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if baseline.maxBlocksBeforeFatigue == option.0 {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(activity.color)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(baseline.maxBlocksBeforeFatigue == option.0 ? activity.color.opacity(0.1) : Color(.systemGray6))
                            )
                            .foregroundColor(.primary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(
                                        baseline.maxBlocksBeforeFatigue == option.0 ? activity.color : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    func getDurationOptions(for activity: FocusBlockType) -> [(String, String, String)] {
        switch activity {
        case .deepWork, .learning:
            return [
                ("1-2", "30-60 min", "Short bursts"),
                ("3-4", "1-2 hours", "Moderate focus"),
                ("5+", "2+ hours", "Deep flow")
            ]
        case .creative, .admin:
            return [
                ("1-2", "45-90 min", "Quick sessions"),
                ("3-4", "1.5-3 hours", "Extended work"),
                ("5+", "3+ hours", "Marathon mode")
            ]
        case .meeting:
            return [
                ("1-2", "30-60 min", "Short meetings"),
                ("3-4", "1-2 hours", "Long discussions"),
                ("5+", "2+ hours", "All-day workshops")
            ]
        case .exercise:
            return [
                ("1-2", "20-45 min", "Quick workout"),
                ("3-4", "45-90 min", "Standard session"),
                ("5+", "90+ min", "Extended training")
            ]
        case .recovery:
            return [
                ("1-2", "10-30 min", "Brief rest"),
                ("3-4", "30-60 min", "Good break"),
                ("5+", "60+ min", "Deep recovery")
            ]
        }
    }
}

