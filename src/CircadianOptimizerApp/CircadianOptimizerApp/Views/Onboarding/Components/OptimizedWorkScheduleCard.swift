import SwiftUI

// MARK: - Optimized Work Schedule Card
/// Displays the optimized work schedule with timing recommendations
struct OptimizedWorkScheduleCard: View {
    let schedule: OptimizedWorkSchedule
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack {
                Text("📅")
                    .font(.system(size: 32))
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Optimized Work Schedule")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("Strategy: \(schedule.strategy)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Work Energy Percentage
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(EnergyScoringEngine.convertEnergyScoreToPercentage(schedule.workEnergy))%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.purple)
                    Text("Focus Energy")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            
            Divider()
            
            // Activities List
            if schedule.activities.isEmpty {
                Text("No activities scheduled")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(schedule.activities.enumerated()), id: \.offset) { index, activity in
                        ActivityScheduleRow(activity: activity, index: index)
                    }
                }
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
}

// MARK: - Activity Schedule Row
struct ActivityScheduleRow: View {
    let activity: ScheduledActivity
    let index: Int
    
    var body: some View {
        HStack(spacing: 12) {
            // Index number
            Text("\(index + 1).")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
                .frame(width: 24, alignment: .trailing)
            
            // Icon
            Image(systemName: iconForActivity(activity.type))
                .font(.title3)
                .foregroundColor(colorForActivity(activity.type))
                .frame(width: 32)
            
            // Activity details
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text(formatTime(activity.startTime) + " • \(Int(activity.duration/60)) min")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
    
    private func iconForActivity(_ type: WorkActivityType) -> String {
        switch type {
        case .exercise: return "figure.run"
        case .focusBlock: return "brain.head.profile"
        case .recovery: return "leaf.fill"
        }
    }
    
    private func colorForActivity(_ type: WorkActivityType) -> Color {
        switch type {
        case .exercise: return .green
        case .focusBlock: return .blue
        case .recovery: return .purple
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

