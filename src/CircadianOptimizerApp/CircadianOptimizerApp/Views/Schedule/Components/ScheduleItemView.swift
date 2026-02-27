import Foundation
import SwiftUI

struct ScheduleItemView: View {
    let item: ScheduleItem
    let currentTime: Date
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool // false = TCM, true = Smart
    var needsOptimization: Bool = false  // Highlight from coach action
    @State private var showingEditSheet = false
    @State private var showingDeleteAlert = false

    private var isCompleted: Bool {
        return currentTime > item.endTime
    }

    // Helper computed properties to break up complex expressions
    private var projectBadgeBackground: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(isCompleted ? Color.blue.opacity(0.08) : Color.blue.opacity(0.15))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isCompleted ? Color.blue.opacity(0.2) : Color.blue.opacity(0.4), lineWidth: 0.5)
            )
    }

    private var taskBadgeBackground: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(isCompleted ? Color.green.opacity(0.08) : Color.green.opacity(0.15))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isCompleted ? Color.green.opacity(0.2) : Color.green.opacity(0.4), lineWidth: 0.5)
            )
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
                                .background(isCompleted ? Color.secondary.opacity(0.1) : (item.type == .focusBlock ? Color.primaryRed : Color.accentColor).opacity(0.1))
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

                            // Project/Task badges for focus blocks - Enhanced Design
                            if item.type == .focusBlock, let focusBlock = getFocusBlockFromItem(),
                               (focusBlock.projectName != nil || focusBlock.taskName != nil) {

                                HStack(spacing: 8) {
                                    // Project badge
                                    if let projectName = focusBlock.projectName {
                                        HStack(spacing: 5) {
                                            Image(systemName: "folder.fill")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(isCompleted ? .blue.opacity(0.6) : .blue)
                                            Text(projectName)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(isCompleted ? .blue.opacity(0.7) : .blue)
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(projectBadgeBackground)
                                    }

                                    // Task badge
                                    if let taskName = focusBlock.taskName {
                                        HStack(spacing: 5) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(isCompleted ? .green.opacity(0.6) : .green)
                                            Text(taskName)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(isCompleted ? .green.opacity(0.7) : .green)
                                                .lineLimit(1)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(taskBadgeBackground)
                                    }

                                    Spacer()
                                }
                                .padding(.top, 2)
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
                .stroke(
                    needsOptimization ? Color.orange : (item.isActive ? Color.primaryRed : Color.clear),
                    lineWidth: needsOptimization ? 3 : 2
                )
        )
        .background(
            // Subtle background highlight for optimization-needed blocks
            needsOptimization ?
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.orange.opacity(0.05))
                : nil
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
                // Phase 4: Uses @EnvironmentObject for focusBlockManager
                EditFocusBlockView(
                    block: focusBlock,
                    todayEvents: []
                )
            }
        }
        .onAppear {
            // Debug logging for focus blocks
            if item.type == .focusBlock, let focusBlock = getFocusBlockFromItem() {
                print("🐛 ScheduleItemView: Focus block debug")
                print("   - Title: \(focusBlock.title)")
                print("   - Project: \(focusBlock.projectName ?? "nil")")
                print("   - Task: \(focusBlock.taskName ?? "nil")")
                print("   - Has project/task: \(focusBlock.projectName != nil || focusBlock.taskName != nil)")
            }
        }
        .alert("Delete Focus Block", isPresented: $showingDeleteAlert) {
            Button("Delete", role: .destructive) {
                deleteFocusBlockFromSchedule(item.id)
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func getFocusBlockFromId(_ id: String) -> FocusBlock? {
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
        if energyDisplayMode {
            // Smart mode - use user energy score with time-based calculation for consistency with Energy Profile
            let energyScore = energyScoringEngine.getUserEnergyScore(at: time)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional energy calculation
            let hour = Calendar.current.component(.hour, from: time)
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getEnergyColor(for time: Date) -> Color {
        if energyDisplayMode {
            // Smart mode - thermal scale based on score with time-based calculation for consistency with Energy Profile
            let energyScore = energyScoringEngine.getUserEnergyScore(at: time)
            return EnergyColorSystem.getEnergyColor(score: energyScore)
        } else {
            // TCM mode - thermal scale based on TCM level
            let hour = Calendar.current.component(.hour, from: time)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return EnergyColorSystem.getEnergyColor(level: energyLevel)
        }
    }

    private func getMatchPercentage(for time: Date) -> Int {
        guard let focusBlock = getFocusBlockFromItem() else { return 0 }

        let hour = Calendar.current.component(.hour, from: time)
        let energyScore = energyDisplayMode ?
            energyScoringEngine.getUserActivityEnergyScore(for: focusBlock.type, hour: hour) :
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

    private func getFocusBlockFromItem() -> FocusBlock? {
        return getFocusBlockFromId(item.id)
    }

    // Helper functions for energy color mapping
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        return EnergyScoringEngine.convertEnergyScoreToLevel(score)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(duration)
    }
}
