import SwiftUI

// MARK: - Streak Detail Sheet
/// Detail sheet showing total focus hours and streak information
struct StreakDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var streakManager = StreakManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header section with streak emoji and number
                    VStack(spacing: 12) {
                        Text(streakManager.getStreakEmoji())
                            .font(.system(size: 64))
                        
                        Text("\(streakManager.currentStreak)-day streak")
                            .font(.title)
                            .fontWeight(.bold)
                        
                        Text(getStreakMessage())
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)
                    
                    // Stats cards
                    VStack(spacing: 16) {
                        // Total Focus Hours
                        GlassContainer(depth: .deep, cornerRadius: 18, waterTheme: true) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: "clock.fill")
                                        .foregroundColor(.blue)
                                        .font(.title3)
                                    
                                    Text("Total Focus Hours")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                    
                                    Spacer()
                                }
                                
                                Text("\(getTotalFocusHours()) hours")
                                    .font(.title)
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Text("All time")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(20)
                        }
                        .padding(.horizontal, 16)
                        
                        // Streak Information
                        GlassContainer(depth: .deep, cornerRadius: 18, waterTheme: true) {
                            VStack(alignment: .leading, spacing: 16) {
                                HStack {
                                    Text(streakManager.getStreakEmoji())
                                        .font(.title2)
                                    
                                    Text("Streak Details")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                    
                                    Spacer()
                                }
                                
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Text("Current Streak")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        
                                        Spacer()
                                        
                                        Text("\(streakManager.currentStreak) days")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                    }
                                    
                                    Divider()
                                    
                                    HStack {
                                        Text("Longest Streak")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        
                                        Spacer()
                                        
                                        Text("\(streakManager.longestStreak) days")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                    }
                                    
                                    Divider()
                                    
                                    HStack {
                                        Text("Total Active Days")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        
                                        Spacer()
                                        
                                        Text("\(streakManager.totalActiveDays) days")
                                            .font(.subheadline)
                                            .fontWeight(.semibold)
                                    }
                                }
                            }
                            .padding(20)
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 20)
            }
            .navigationTitle("Streak & Focus")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    // MARK: - Helper Functions
    
    private func getTotalFocusHours() -> Int {
        let totalSeconds = focusBlockManager.focusBlocks
            .filter { $0.status == .completed }
            .reduce(0.0) { sum, block in
                // Calculate actual time spent: use actualDuration if stopped early, otherwise full duration
                let actualTimeSpent: TimeInterval
                if block.wasStoppedEarly, let actualDuration = block.actualDuration {
                    actualTimeSpent = actualDuration
                } else {
                    actualTimeSpent = block.duration
                }
                return sum + actualTimeSpent
            }
        return Int(totalSeconds / 3600) // Convert seconds directly to hours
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
#Preview {
    StreakDetailSheet()
        .environmentObject(FocusBlockManager())
        .background(Color(.systemGroupedBackground))
}

