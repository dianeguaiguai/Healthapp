import SwiftUI

// MARK: - Simplified Focus Momentum Card
/// Simplified version of Focus Momentum for Home View
/// Replaces StreakProgressBanner with more actionable momentum tracking
struct SimplifiedFocusMomentumCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @Binding var selectedTab: Tab
    @State private var showingStreakFreezeAlert = false
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            selectedTab = .coach
        }) {
            CardView {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.circle.fill")
                                .foregroundColor(.orange)
                                .font(.title2)
                            
                            Text("Focus Momentum")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Current Streak & Today's Progress
                    HStack(spacing: 20) {
                        // Current Streak
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Current Streak")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            HStack(spacing: 6) {
                                Text(streakManager.getStreakEmoji())
                                    .font(.title2)
                                
                                Text("\(streakManager.currentStreak) days")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                                
                                // Streak Freeze Indicator
                                if streakManager.streakFreezeUsedThisWeek {
                                    Image(systemName: "shield.lefthalf.filled")
                                        .font(.caption)
                                        .foregroundColor(.emeraldGreen)
                                }
                            }
                        }
                        
                        Spacer()
                        
                        // Today's Progress
                        VStack(alignment: .trailing, spacing: 4) {
                            Text("Today")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text("\(getTodayCompletedBlocks()) blocks")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(getTodayProgressColor())
                        }
                    }
                    
                    // Weekly Progress Bar
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("This Week")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Spacer()
                            
                            Text("\(getWeeklyCompletionRate())%")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(getWeeklyCompletionColor())
                        }
                        
                        // Progress bar
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.secondary.opacity(0.2))
                                    .frame(height: 8)
                                
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(getWeeklyCompletionColor())
                                    .frame(width: geometry.size.width * CGFloat(getWeeklyCompletionRate()) / 100, height: 8)
                            }
                        }
                        .frame(height: 8)
                    }
                    
                    // Motivational Message
                    Text(getMotivationalMessage())
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                    
                    // Streak Freeze Button (if available)
                    if !streakManager.streakFreezeUsedThisWeek {
                        Button(action: {
                            showingStreakFreezeAlert = true
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "shield.lefthalf.filled")
                                    .font(.caption)
                                    .foregroundColor(.emeraldGreen)
                                
                                Text("Freeze Streak")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.emeraldGreen)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.emeraldGreen.opacity(0.1))
                            .cornerRadius(8)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    
                    // Learn More Banner
                    FocusMomentumBanner()
                }
                .padding(20)
            }
        }
        .buttonStyle(PlainButtonStyle())
        .alert("Freeze Streak", isPresented: $showingStreakFreezeAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Freeze Streak") {
                streakManager.useStreakFreeze()
                HapticManager.shared.notification(type: .success)
            }
        } message: {
            Text("Freeze your streak to protect it from being lost. You can use this once per week.")
        }
    }
    
    // MARK: - Helper Methods
    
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
    
    private func getWeeklyCompletionRate() -> Int {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        
        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }
        
        guard !weeklyBlocks.isEmpty else { return 0 }
        
        let completedCount = weeklyBlocks.filter { !$0.wasStoppedEarly }.count
        return Int((Double(completedCount) / Double(weeklyBlocks.count)) * 100)
    }
    
    private func getWeeklyCompletionColor() -> Color {
        let rate = getWeeklyCompletionRate()
        switch rate {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }
    
    private func getMotivationalMessage() -> String {
        let todayBlocks = getTodayCompletedBlocks()
        let streak = streakManager.currentStreak
        
        if streak >= 7 {
            return "🔥 Amazing streak! Keep the momentum going!"
        } else if streak >= 3 {
            return "⚡ Great momentum! You're building a strong habit."
        } else if todayBlocks >= 2 {
            return "💪 Productive day! Consider starting a streak."
        } else if todayBlocks == 1 {
            return "✨ Great start! One more block to build momentum."
        } else {
            return "🎯 Ready to start your focus journey?"
        }
    }
}

// MARK: - Preview
// MARK: - Focus Momentum Banner
struct FocusMomentumBanner: View {
    @State private var showingDetailedMomentum = false
    
    var body: some View {
        Button(action: {
            showingDetailedMomentum = true
            HapticManager.shared.impact(style: .light)
        }) {
            HStack(spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.title3)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Learn more about your focus block activities")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    Text("See detailed performance analysis and insights")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
        .sheet(isPresented: $showingDetailedMomentum) {
            FocusMomentumModal()
        }
    }
}

// MARK: - Focus Momentum Modal
/// Uses the exact same component as Coach view's FocusBlockMomentumCard
struct FocusMomentumModal: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTimeRange: CoachView.InsightsTimeRange = .week
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Focus Momentum")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)
                                
                                Text("Detailed performance analysis and insights")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        
                        // Time Range Selector
                        HStack {
                            Text("Time Range:")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Spacer()
                            
                            Picker("Time Range", selection: $selectedTimeRange) {
                                Text("7 Days").tag(CoachView.InsightsTimeRange.week)
                                Text("30 Days").tag(CoachView.InsightsTimeRange.month)
                                Text("90 Days").tag(CoachView.InsightsTimeRange.threeMonths)
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            .frame(width: 200)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    
                    // Focus Block Momentum Card (Same as Coach view)
                    FocusBlockMomentumCard(
                        focusBlockManager: focusBlockManager,
                        timeRange: selectedTimeRange
                    )
                    .padding(.horizontal, 24)
                }
                .padding(.bottom, 100)
            }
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
}

struct SimplifiedFocusMomentumCard_Previews: PreviewProvider {
    static var previews: some View {
        SimplifiedFocusMomentumCard(selectedTab: .constant(.home))
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
