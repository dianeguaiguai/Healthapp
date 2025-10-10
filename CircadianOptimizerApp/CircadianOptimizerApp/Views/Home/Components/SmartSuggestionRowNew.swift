import Foundation
import SwiftUI

struct SmartSuggestionRowNew: View {
    let suggestion: SmartSuggestion
    let onTap: () -> Void
    let onQuickAction: () -> Void
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                // Activity Icon
                Image(systemName: suggestion.activity.icon)
                    .font(.title2)
                    .foregroundColor(.primaryRed)
                    .frame(width: 32, height: 32)
                    .background(Color.primaryRed.opacity(0.1))
                    .cornerRadius(8)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(suggestion.activity.rawValue)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        // Energy Score Badge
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
                    
                    Text(suggestion.reason)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    
                    HStack {
                        Text(formatStartTime(suggestion.startTime))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text(formatDuration(suggestion.duration))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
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
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color(.systemGray4), lineWidth: 1)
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
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        let hours = Int(duration) / 3600
        let minutes = Int(duration) % 3600 / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}
