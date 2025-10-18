import SwiftUI

// MARK: - Today at a Glance Card
/// Simple summary of today's progress - lightweight version focused on TODAY only
/// All data calculated from real user data
struct TodayAtAGlanceCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @Binding var selectedTab: Tab
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "calendar.circle.fill")
                        .foregroundColor(Color.primaryRed)
                        .font(.title2)
                    
                    Text("Today at a Glance")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                }
                
                // Today's stats
                VStack(alignment: .leading, spacing: 12) {
                    // Blocks completed today
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(getTodayProgressColor())
                            .font(.title3)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(getTodayCompletedBlocks()) blocks completed")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Text("Today")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Current streak
                    HStack(spacing: 8) {
                        Text(streakManager.getStreakEmoji())
                            .font(.title3)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(streakManager.currentStreak)-day streak")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Text(getStreakMessage())
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Informational summary (removed circular navigation CTA)
                HStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("See more details in the Insights tab")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
        .screenPadding()
    }
    
    // MARK: - Helper Functions
    
    private func getTodayCompletedBlocks() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today) && !block.wasStoppedEarly
        }.count
    }
    
    private func getTodayProgressColor() -> Color {
        let todayBlocks = getTodayCompletedBlocks()
        switch todayBlocks {
        case 0: return .secondary
        case 1: return .orange
        case 2: return Color.emeraldGreen
        default: return Color.emeraldGreen
        }
    }
    
    private func getStreakMessage() -> String {
        let streak = streakManager.currentStreak
        switch streak {
        case 0: return "Start your first streak!"
        case 1: return "Keep it going!"
        case 2...6: return "Building momentum"
        case 7...13: return "Great consistency!"
        default: return "Amazing dedication!"
        }
    }
}

// MARK: - Preview
struct TodayAtAGlanceCard_Previews: PreviewProvider {
    static var previews: some View {
        TodayAtAGlanceCard(selectedTab: .constant(.home))
            .environmentObject(FocusBlockManager())
            .background(Color(.systemGroupedBackground))
    }
}

