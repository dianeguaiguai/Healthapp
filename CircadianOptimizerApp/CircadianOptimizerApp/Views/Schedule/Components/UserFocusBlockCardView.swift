import Foundation
import SwiftUI

struct UserFocusBlockCardView: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var showingEditSheet = false

    private var isActive: Bool {
        let endTime = block.actualEndTime
        return currentTime >= block.startTime && currentTime <= endTime && !block.wasStoppedEarly
    }

    private var isPast: Bool {
        let endTime = block.actualEndTime
        return currentTime > endTime
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: block.type.icon)
                                .foregroundColor(block.type.color)
                                .font(.caption)
                            Text(block.title)
                                .font(.headline)
                                .foregroundColor(isActive ? .primaryRed : .primary)
                        }

                        Text(block.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        // Energy badge for the block time
                        HStack(spacing: 6) {
                            Circle()
                                .fill(energyLevelColor)
                                .frame(width: 8, height: 8)
                            Text(energyLevelLabel)
                                .font(.caption2)
                                .foregroundColor(energyLevelColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(energyLevelColor.opacity(0.12))
                                .cornerRadius(8)
                        }

                        Text(block.startTime, style: .time)
                            .font(.headline)
                            .foregroundColor(isActive ? .primaryRed : .primary)

                        Text(formatDuration(block.duration))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                HStack {
                    if isPast {
                        Label("Completed", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.green)
                    } else if isActive {
                        Label("Active", systemImage: "play.circle.fill")
                            .font(.caption)
                            .foregroundColor(.primaryRed)
                    } else {
                        Label("Scheduled", systemImage: "clock")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if !isPast {
                        Button(action: { showingEditSheet = true }) {
                            Image(systemName: "pencil")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .opacity(isPast ? 0.6 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.primaryRed : Color.clear, lineWidth: 2)
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !isPast {
                Button("Delete") {
                    focusBlockManager.deleteFocusBlock(block)
                    HapticManager.shared.impact(style: .medium)
                }
                .tint(.red)

                Button("Edit") {
                    showingEditSheet = true
                }
                .tint(.blue)
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            EditFocusBlockView(
                focusBlockManager: focusBlockManager,
                block: block,
                todayEvents: []
            )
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

    private var energyLevelLabel: String {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
    }

    private var energyLevelColor: Color {
        switch energyLevelLabel {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
        default: return .secondary
        }
    }
}
