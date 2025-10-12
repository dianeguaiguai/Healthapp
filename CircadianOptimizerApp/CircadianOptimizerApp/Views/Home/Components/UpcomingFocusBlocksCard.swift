import Foundation
import SwiftUI

struct UpcomingFocusBlocksCard: View {
    let currentTime: Date
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab
    
    var body: some View {
        CardView {
            VStack(spacing: Spacing.md) {
                HStack {
                    Label("Upcoming Focus Blocks", systemImage: "clock.fill")
                        .font(.h4)
                        .foregroundColor(.primaryRed)
                    
                    Spacer()
                    
                    // View all button
                    Button(action: {
                        selectedTab = .schedule
                    }) {
                        Text("View All")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.primaryRed)
                            .cornerRadius(8)
                    }
                }
                
                VStack(spacing: Spacing.sm) {
                    let upcomingBlocks = getUpcomingBlocksForToday()
                    
                    if upcomingBlocks.isEmpty {
                        // Empty state
                        VStack(spacing: Spacing.sm) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.h3)
                                .foregroundColor(.textTertiary)
                            Text("No focus blocks scheduled")
                                .font(.bodySecondary)
                                .foregroundColor(.textSecondary)
                                .fontWeight(.semibold)
                            Text("Tap 'View All' to schedule your first focus block.")
                                .font(.caption)
                                .foregroundColor(.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.lg)
                    } else {
                        // Show upcoming blocks (max 3)
                        ForEach(upcomingBlocks.prefix(3), id: \.id) { block in
                            UpcomingFocusBlockRow(block: block)
                        }
                        
                        // Show "and X more" if there are more than 3 blocks
                        if upcomingBlocks.count > 3 {
                            Button(action: {
                                selectedTab = .schedule
                            }) {
                                HStack {
                                    Text("and \(upcomingBlocks.count - 3) more")
                                        .font(.caption)
                                        .foregroundColor(.primaryRed)
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                        .foregroundColor(.primaryRed)
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.top, Spacing.xs)
                        }
                    }
                }
            }
            .cardPadding()
        }
    }
    
    private func getUpcomingBlocksForToday() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        
        return focusBlockManager.getUpcomingBlocks().filter { block in
            block.startTime >= today && block.startTime < tomorrow
        }.sorted { $0.startTime < $1.startTime }
    }
}

struct UpcomingFocusBlockRow: View {
    let block: FocusBlockManager.FocusBlock
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            // Time display
            VStack(alignment: .leading, spacing: 2) {
                Text(block.startTime, style: .time)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(formatDuration(block.duration))
                    .font(.caption)
                    .foregroundColor(.textSecondary)
            }
            .frame(width: 60, alignment: .leading)
            
            // Block details
            VStack(alignment: .leading, spacing: 2) {
                Text(block.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Image(systemName: block.type.icon)
                        .font(.caption2)
                        .foregroundColor(.textSecondary)
                    
                    Text(block.type.rawValue)
                        .font(.caption)
                        .foregroundColor(.textSecondary)
                    
                    Text("•")
                        .font(.caption)
                        .foregroundColor(.textSecondary)
                    
                    Text(block.tcmPhase)
                        .font(.caption)
                        .foregroundColor(.textSecondary)
                }
            }
            
            Spacer()
            
            // Status indicator
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
        }
        .padding(.vertical, Spacing.xs)
    }
    
    private var statusColor: Color {
        let now = Date()
        if now >= block.startTime && now <= block.endTime {
            return .green // Active
        } else if now > block.endTime {
            return .gray // Completed
        } else {
            return .blue // Scheduled
        }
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

#Preview {
    UpcomingFocusBlocksCard(
        currentTime: Date(),
        selectedTab: .constant(.home)
    )
    .environmentObject(FocusBlockManager())
}
