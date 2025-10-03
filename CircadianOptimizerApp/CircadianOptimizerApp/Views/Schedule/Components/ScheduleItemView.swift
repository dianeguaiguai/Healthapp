import Foundation
import SwiftUI

struct ScheduleItemView: View {
    let item: ScheduleItem
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false

    private var isCompleted: Bool {
        return currentTime > item.endTime
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.startTime, style: .time)
                        .font(.caption)
                        .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                        .frame(width: 60, alignment: .leading)

                    Rectangle()
                        .fill(item.isActive ? Color.primaryRed : (isCompleted ? Color.secondary.opacity(0.4) : Color.secondary))
                        .frame(width: 3, height: 40)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: item.icon)
                                .foregroundColor(isCompleted ? .secondary.opacity(0.6) : (item.type == .focusBlock ? .primaryRed : .blue))
                                .font(.system(size: 16))

                            Text(item.title)
                                .font(.headline)
                                .foregroundColor(isCompleted ? .primary.opacity(0.6) : (item.isActive ? .primaryRed : .primary))

                            Spacer()

                            if item.isActive {
                                Image(systemName: "play.circle.fill")
                                    .foregroundColor(.primaryRed)
                                    .font(.title2)
                            } else if isCompleted && item.type == .focusBlock {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green.opacity(0.7))
                                    .font(.title2)
                            }
                        }

                        Text(formatDuration(item.endTime.timeIntervalSince(item.startTime)))
                            .font(.caption)
                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)

                        HStack(spacing: 8) {
                            Text(item.type == .focusBlock ? "Focus Block" : "Calendar Event")
                                .font(.caption2)
                                .foregroundColor(isCompleted ? .secondary.opacity(0.6) : (item.type == .focusBlock ? .primaryRed : .blue))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(isCompleted ? Color.secondary.opacity(0.1) : (item.type == .focusBlock ? Color.primaryRed : Color.blue).opacity(0.1))
                                .cornerRadius(4)

                            // Energy and match info for focus blocks
                            if item.type == .focusBlock {
                                HStack(spacing: 6) {
                                    // Energy level indicator
                                    HStack(spacing: 3) {
                                        Circle()
                                            .fill(getEnergyColor(for: item.startTime))
                                            .frame(width: 8, height: 8)
                                        Text(getEnergyLevel(for: item.startTime))
                                            .font(.caption2)
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                                    }

                                    // Match percentage
                                    HStack(spacing: 3) {
                                        Image(systemName: "target")
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : getMatchColor(for: item.startTime))
                                            .font(.caption2)
                                        Text("\(getMatchPercentage(for: item.startTime))%")
                                            .font(.caption2)
                                            .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                Text("\(item.endTime, style: .time)")
                    .font(.caption)
                    .foregroundColor(isCompleted ? .secondary.opacity(0.6) : .secondary)
                    .padding(.leading, 63)
            }
        }
        .opacity(isCompleted ? 0.6 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(item.isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
        .contextMenu {
            if item.type == .focusBlock && !isCompleted {
                Button("Edit", systemImage: "pencil") {
                    showingEditSheet = true
                }

                Button("Delete", systemImage: "trash", role: .destructive) {
                    showingDeleteAlert = true
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            if let focusBlock = getFocusBlockFromId(item.id) {
                EditFocusBlockView(
                    focusBlockManager: focusBlockManager,
                    block: focusBlock,
                    todayEvents: []
                )
            }
        }
        .alert("Delete Focus Block", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                deleteFocusBlockFromSchedule(item.id)
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func getFocusBlockFromId(_ id: String) -> FocusBlockManager.FocusBlock? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return focusBlockManager.focusBlocks.first { $0.id == uuid }
    }

    private func deleteFocusBlockFromSchedule(_ id: String) {
        guard let uuid = UUID(uuidString: id) else { return }
        focusBlockManager.deleteFocusBlock(withId: uuid)
        HapticManager.shared.impact(style: .medium)
    }

    // MARK: - Energy and Match Calculation Methods

    private func getEnergyLevel(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional energy calculation
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getEnergyColor(for time: Date) -> Color {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - thermal scale based on score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - thermal scale based on TCM level
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return getTCMEnergyColor(for: energyLevel)
        }
    }

    private func getMatchPercentage(for time: Date) -> Int {
        guard let focusBlock = getFocusBlockFromItem() else { return 0 }

        let hour = Calendar.current.component(.hour, from: time)
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: focusBlock.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        let match = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: energyScore,
            activityType: ActivityTypeMapper.activityType(for: focusBlock.type)
        )

        return Int(match)
    }

    private func getMatchColor(for time: Date) -> Color {
        let percentage = getMatchPercentage(for: time)

        switch percentage {
        case 80...100: return Color.emeraldGreen
        case 40..<80: return .orange
        default: return .red
        }
    }

    private func getFocusBlockFromItem() -> FocusBlockManager.FocusBlock? {
        return getFocusBlockFromId(item.id)
    }

    // Helper functions for energy color mapping
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        return EnergyManager.convertEnergyScoreToLevel(score)
    }

    private func getSmartEnergyColor(for score: Double) -> Color {
        return EnergyManager.getSmartEnergyColor(for: score)
    }

    private func getTCMEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .gray
        }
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
