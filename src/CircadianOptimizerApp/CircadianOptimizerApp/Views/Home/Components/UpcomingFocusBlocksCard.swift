import Foundation
import SwiftUI

struct UpcomingFocusBlocksCard: View {
    let currentTime: Date
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab
    
    // Computed property that will automatically update when focusBlockManager.focusBlocks changes
    private var upcomingBlocks: [FocusBlock] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let now = currentTime
        
        return focusBlockManager.focusBlocks.filter { block in
            // Only show blocks that are:
            // 1. Today's blocks
            // 2. Start in the future (not currently active)
            // 3. Not completed (endTime > now)
            // 4. Not stopped early
            let isToday = block.startTime >= today && block.startTime < tomorrow
            let isFuture = block.startTime > now
            let isNotCompleted = block.endTime > now
            let isNotStoppedEarly = !block.wasStoppedEarly
            
            return isToday && isFuture && isNotCompleted && isNotStoppedEarly
        }.sorted { $0.startTime < $1.startTime }
    }
    
    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 18, waterTheme: true) {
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
}

struct UpcomingFocusBlockRow: View {
    let block: FocusBlock
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            // Time display
            VStack(alignment: .leading, spacing: 2) {
                Text(block.startTime, style: .time)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(FormattingHelpers.formatDuration(block.duration))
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
        // Since we filter out active and completed blocks, all shown blocks should be scheduled
        if now >= block.startTime && now <= block.endTime {
            return .green // Active (shouldn't appear due to filtering, but just in case)
        } else if now > block.endTime || block.wasStoppedEarly {
            return .gray // Completed (shouldn't appear due to filtering, but just in case)
        } else {
            return .blue // Scheduled (this should be the only case now)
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
