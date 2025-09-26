import SwiftUI

struct FocusBlockSuggestionCard: View {
    let block: SuggestedFocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    let onAdd: (SuggestedFocusBlock) -> Void

    private var focusBlockType: FocusBlockManager.FocusBlockType {
        ActivityTypeMapper.focusType(for: block.activityType)
    }

    private var isPast: Bool {
        block.startTime.addingTimeInterval(block.duration) < currentTime
    }

    private var conflict: ConflictEvaluation {
        let calendarManager = focusBlockManager.calendarManager ?? CalendarManager()
        return ConflictEvaluator.evaluate(
            start: block.startTime,
            duration: block.duration,
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )
    }

    private var performanceScore: Double {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        // Use personalized energy score for accurate performance calculation
        let personalizedEnergyScore = focusBlockManager.getActivitySpecificEnergyScore(for: focusBlockType, hour: hour)
        let requirement = ScheduleView.getActivityEnergyRequirementStatic(block.activityType)
        return max(0.0, 1.0 - abs(personalizedEnergyScore - requirement) / 5.0) * 100.0
    }

    private var energyLevelLabel: String {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        return SmartRecommendationEngine.getEnergyLevelForHour(hour)
    }

    private var energyColor: Color {
        switch energyLevelLabel {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .green                // Moderate (25-50%)
        case "Medium-Low": return .blue             // Low Energy (0-25%)
        case "Low": return .blue                    // Low Energy (0-25%)
        case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
        default: return .secondary
        }
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                header
                Text(block.reason)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if conflict.isBlocking {
                    ConflictLabel(description: conflict.description)
                }

                footer
            }
        }
        .opacity(isPast ? 0.6 : 1.0)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label(block.title, systemImage: focusBlockType.icon)
                    .font(.headline)
                    .foregroundColor(.primary)

                Text(block.tcmPhase)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(energyColor)
                        .frame(width: 8, height: 8)
                    Text(energyLevelLabel)
                        .font(.caption2)
                        .foregroundColor(energyColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(energyColor.opacity(0.12))
                        .cornerRadius(8)
                }

                PerformanceBadge(score: performanceScore)
                Text(block.startTime, style: .time)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                Text(durationText)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button {
                onAdd(block)
            } label: {
                Label("Plan with Smart Creator", systemImage: "wand.and.stars")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(isPast)

            Spacer(minLength: 12)

            Button {
                quickAdd()
            } label: {
                Text("Quick Add")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(isPast || conflict.isBlocking)
        }
    }

    private var durationText: String {
        let minutes = Int(block.duration / 60)
        return "\(minutes) min"
    }

    private func quickAdd() {
        let newBlock = FocusBlockManager.FocusBlock(
            title: block.title,
            startTime: block.startTime,
            duration: block.duration,
            tcmPhase: block.tcmPhase,
            type: focusBlockType,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil
        )

        focusBlockManager.addFocusBlock(newBlock)
        HapticManager.shared.notification(type: .success)
    }
}
