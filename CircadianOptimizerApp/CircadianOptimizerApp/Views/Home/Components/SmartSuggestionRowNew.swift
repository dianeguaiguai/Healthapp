import Foundation
import SwiftUI

struct SmartSuggestionRowNew: View {
    let suggestion: SmartSuggestion
    let onTap: () -> Void
    let onQuickAction: () -> Void
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            // Active Session Badge (replaces context label for active blocks)
            if suggestion.isActiveBlock {
                HStack(spacing: 6) {
                    Image(systemName: "play.circle.fill")
                        .font(.caption)
                        .foregroundColor(.blue)
                    Text("Active Session")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.blue)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Main content - matches RecommendationCard layout
            VStack(alignment: .leading, spacing: 10) {
                // Time + Badge row
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        // Large time display
                        Text(suggestion.startTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)

                        // Date display
                        Text(formatDate(suggestion.startTime))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // Energy Score Badge (using PerformanceBadge style)
                    HStack(spacing: 4) {
                        Text("\(Int(suggestion.energyScore))%")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(energyScoreColor)
                    .cornerRadius(8)
                }

                // Energy level + activity + reason
                HStack(spacing: 6) {
                    Image(systemName: "bolt.fill")
                        .font(.caption)
                        .foregroundColor(getEnergyLevelColor())

                    Text(getEnergyLevelText())
                        .font(.caption)
                        .foregroundColor(getEnergyLevelColor())

                    Text("•")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Image(systemName: suggestion.activity.icon)
                        .font(.caption)
                        .foregroundColor(.primary)

                    Text(suggestion.activity.rawValue)
                        .font(.caption)
                        .foregroundColor(.primary)
                }

                // Reason summary
                Text(suggestion.reason)
                    .font(.caption)
                    .foregroundColor(.secondary)

                // Expandable "Why this time?" section
                if isExpanded {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "clock")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text("Duration: \(formatDuration(suggestion.duration))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            Text("Energy match: \(Int(suggestion.energyScore))%")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // "Why this time?" toggle button
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(isExpanded ? "Hide details" : "Why this time?")
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    }
                    .font(.caption)
                    .foregroundColor(.primaryRed)
                }
                .buttonStyle(.plain)
            }
            
            // Action Buttons
            HStack(spacing: 12) {
                if suggestion.isActiveBlock {
                    // Complete button for active blocks (shared functionality with Home view)
                    Button(action: {
                        print("🔍 [SmartSuggestionRow] Complete button pressed for active block")
                        if let activeBlock = focusBlockManager.getActiveBlock() {
                            print("🔍 [SmartSuggestionRow] Stopping focus block: \(activeBlock.type.rawValue)")
                            focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                            HapticManager.shared.impact(style: .medium)
                            print("🔍 [SmartSuggestionRow] Focus block stopped successfully")
                        } else {
                            print("🔍 [SmartSuggestionRow] No active block found to stop")
                        }
                    }) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Complete")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(LinearGradient(
                            colors: [.green, .green.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .cornerRadius(12)
                    }
                } else if suggestion.isQuickAction {
                    Button(action: onQuickAction) {
                        HStack {
                            // Check if this is an extension action
                            if case .extendCurrent = suggestion.action {
                                Image(systemName: "arrow.right.circle.fill")
                                Text("Extend")
                            } else {
                                Image(systemName: "play.fill")
                                Text("Start Now")
                            }
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(LinearGradient(
                            colors: [.primaryRed, .primaryRed.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .cornerRadius(12)
                    }
                }
                
                if !suggestion.isActiveBlock {
                    Button(action: onTap) {
                        HStack {
                            Image(systemName: "clock")
                            Text("Schedule")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primaryRed)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(Color.primaryRed.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
            }
        }
        .padding(16)
        .background(suggestion.isActiveBlock ? Color.blue.opacity(0.05) : Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(suggestion.isActiveBlock ? Color.blue : Color(.systemGray4), lineWidth: suggestion.isActiveBlock ? 2 : 1)
        )
    }
    
    private var energyScoreColor: Color {
        // Match PerformanceBadge color system for consistency
        switch suggestion.energyScore {
        case 80...100: return .emeraldGreen    // Excellent match
        case 60..<80: return .orange           // Good/Fair match
        case 40..<60: return .orange           // Fair match
        default: return .red                   // Poor match
        }
    }
    
    private func formatStartTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getEnergyLevelText() -> String {
        switch suggestion.energyScore {
        case 80...100: return "Peak"
        case 60..<80: return "High"
        case 40..<60: return "Medium"
        case 20..<40: return "Medium-Low"
        default: return "Low"
        }
    }

    private func getEnergyLevelColor() -> Color {
        switch suggestion.energyScore {
        case 80...100: return .green
        case 60..<80: return .orange
        case 40..<60: return .yellow
        case 20..<40: return .orange
        default: return .red
        }
    }
}
