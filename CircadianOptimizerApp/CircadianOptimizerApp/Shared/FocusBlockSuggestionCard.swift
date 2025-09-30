import SwiftUI

struct FocusBlockSuggestionCard: View {
    let block: SuggestedFocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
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

        if energyDisplayMode {
            // Smart mode: Use personalized energy score
            let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: focusBlockType, hour: hour)
            return SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: block.activityType)
        } else {
            // TCM mode: Use traditional TCM energy for calculation
            let tcmEnergyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let tcmEnergyScore = convertTCMEnergyToScore(tcmEnergyLevel)
            return SmartRecommendationEngine.calculateActivityMatch(energyScore: tcmEnergyScore, activityType: block.activityType)
        }
    }

    private var energyLevelLabel: String {
        let hour = Calendar.current.component(.hour, from: block.startTime)

        if energyDisplayMode {
            // Smart mode: Convert personalized score to level
            let personalizedScore = focusBlockManager.getUserActivityEnergyScore(for: focusBlockType, hour: hour)
            return convertEnergyScoreToLevel(personalizedScore)
        } else {
            // TCM mode: Use traditional TCM energy level
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    // Helper function to convert TCM energy level to numeric score
    private func convertTCMEnergyToScore(_ tcmLevel: String) -> Double {
        switch tcmLevel {
        case "High": return 5.0
        case "Medium-High": return 4.0
        case "Medium": return 3.0
        case "Medium-Low": return 2.0
        case "Low", "Very Low": return 1.0
        default: return 3.0
        }
    }

    // Helper function to convert numeric score to energy level label
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 4.5...: return "High"
        case 3.5..<4.5: return "Medium-High"
        case 2.5..<3.5: return "Medium"
        case 1.5..<2.5: return "Medium-Low"
        default: return "Low"
        }
    }

    private var energyColor: Color {
        switch energyLevelLabel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .secondary
        }
    }

    private func getMatchEmoji(for score: Double) -> String {
        switch score {
        case 80...100: return "🟢"  // Excellent match
        case 60..<80: return "🟡"   // Good match
        case 40..<60: return "🟠"   // Fair match
        default: return "🔴"        // Poor match
        }
    }

    private func getMatchColor(for score: Double) -> Color {
        switch score {
        case 80...100: return .emeraldGreen    // Excellent match
        case 60..<80: return .orange           // Good match
        case 40..<60: return .orange           // Fair match
        default: return .red                   // Poor match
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
                // Energy Level with TCM indicator
                HStack(spacing: 4) {
                    Text("⚡")
                        .font(.caption2)
                    Text("\(energyLevelLabel)")
                        .font(.caption2)
                        .foregroundColor(energyColor)
                    Text("(\(energyDisplayMode ? "Smart" : "TCM"))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(energyColor.opacity(0.12))
                .cornerRadius(8)

                // Activity Match with traffic light
                HStack(spacing: 4) {
                    Text(getMatchEmoji(for: performanceScore))
                        .font(.caption2)
                    Text("\(Int(performanceScore))% Match")
                        .font(.caption2)
                        .foregroundColor(getMatchColor(for: performanceScore))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(getMatchColor(for: performanceScore).opacity(0.12))
                .cornerRadius(8)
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
