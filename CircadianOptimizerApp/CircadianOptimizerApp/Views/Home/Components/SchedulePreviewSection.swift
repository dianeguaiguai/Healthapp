import Foundation
import SwiftUI

struct SchedulePreviewSection: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let currentTime: Date
    
    var body: some View {
                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                    Label("Today's Schedule Preview", systemImage: "calendar")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                let upcomingBlocks = getUpcomingFocusBlocks()
                
                if upcomingBlocks.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title2)
                                    .foregroundColor(.secondary)
                        Text("No focus blocks scheduled")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    VStack(spacing: 12) {
                        ForEach(upcomingBlocks.prefix(4), id: \.id) { block in
                            HStack(spacing: 12) {
                                // Time
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(block.startTime, style: .time)
                                    .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)
                                    
                                    Text("\(Int(block.duration / 60))m")
                                        .font(.caption2)
                                    .foregroundColor(.secondary)
                                }
                                .frame(width: 50, alignment: .leading)
                                
                                // Activity
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(block.title)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    Text(block.tcmPhase)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                // Status indicator (all upcoming focus blocks are blue)
                                Circle()
                                    .fill(Color.blue)
                                    .frame(width: 8, height: 8)
                            }
                            .padding(.vertical, 4)
                            
                            if block.id != upcomingBlocks.prefix(4).last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
    
    private func getUpcomingFocusBlocks() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: currentTime)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? currentTime
        
        return focusBlockManager.focusBlocks
            .filter { block in
                // Only show focus blocks that are scheduled for today AND have a start time in the future
                block.startTime >= startOfDay && block.startTime < endOfDay && block.startTime > currentTime
            }
            .sorted { $0.startTime < $1.startTime }
    }
}
