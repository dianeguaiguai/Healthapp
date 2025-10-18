import SwiftUI

// MARK: - Smart Suggestion Card
/// Surfaces the #1 most actionable suggestion based on current context
/// All suggestions calculated from real user data
struct SmartSuggestionCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @ObservedObject private var streakManager = StreakManager.shared
    @ObservedObject private var suggestionCoordinator = SuggestionCoordinator.shared
    @State private var currentTime = Date()

    @Binding var selectedTab: Tab
    let onShowBlockCreator: () -> Void
    let actionHandler: CoachActionHandler

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    
    var body: some View {
        if let suggestion = getTopSuggestion() {
            Button(action: {
                handleSuggestionAction(suggestion)
                suggestionCoordinator.unregisterSuggestion(id: suggestion.id)
            }) {
                CardView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Header
                        HStack {
                            Image(systemName: suggestion.icon)
                                .foregroundColor(suggestion.color)
                                .font(.title2)
                            
                            Text("Smart Suggestion")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            Spacer()
                        }
                        
                        // Suggestion content
                        VStack(alignment: .leading, spacing: 8) {
                            Text(suggestion.title)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Text(suggestion.message)
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        
                        // Action button
                        HStack {
                            Spacer()
                            
                            HStack(spacing: 6) {
                                Text(suggestion.actionLabel)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                
                                Image(systemName: "arrow.right")
                                    .font(.caption)
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        suggestion.color,
                                        suggestion.color.opacity(0.8)
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(12)
                        }
                    }
                    .padding(20)
                }
            }
            .buttonStyle(PlainButtonStyle())
            .screenPadding()
            .onReceive(timer) { _ in
                currentTime = Date()
            }
            .onAppear {
                if let suggestion = getTopSuggestion() {
                    suggestionCoordinator.registerSuggestion(id: suggestion.id)
                }
            }
            .onDisappear {
                if let suggestion = getTopSuggestion() {
                    suggestionCoordinator.unregisterSuggestion(id: suggestion.id)
                }
            }
        }
    }
    
    // MARK: - Suggestion Logic
    
    private func getTopSuggestion() -> Suggestion? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        
        // Priority 1: Current hour is peak hour with no block scheduled
        if isPeakHourWithNoBlock(currentHour) {
            if suggestionCoordinator.shouldShowPeakHourSuggestion(context: .home, hour: currentHour) {
                return Suggestion(
                    id: "peak-hour-\(currentHour)",
                    icon: "bolt.circle.fill",
                    color: .orange,
                    title: "Your Peak Energy Hour!",
                    message: "It's \(formatHour(currentHour)) - one of your peak energy hours. No focus block scheduled right now.",
                    actionLabel: "Create Block",
                    suggestedTime: Date(),
                    priority: 1,
                    action: .createBlock(suggestedTime: Date(), suggestedActivity: nil)
                )
            }
        }
        
        // Priority 2: Multiple blocks scheduled during low energy today
        if let lowEnergyBlocks = getLowEnergyBlocksToday(), lowEnergyBlocks.count >= 3 {
            // Check deduplication with Schedule tab
            if suggestionCoordinator.shouldShowLowEnergyBlockSuggestion(context: .home, blockCount: lowEnergyBlocks.count) {
                return Suggestion(
                    id: "low-energy-blocks-\(lowEnergyBlocks.count)",
                    icon: "exclamationmark.triangle.fill",
                    color: .orange,
                    title: "Energy Misalignment Detected",
                    message: "\(lowEnergyBlocks.count) blocks scheduled during low energy periods today. Consider rescheduling for better performance.",
                    actionLabel: "Optimize Schedule",
                    priority: 2,
                    action: .optimizeSchedule(blocksToOptimize: lowEnergyBlocks.map { $0.id })
                )
            }
        }
        
        // Priority 3: Streak at risk (after 6 PM with no blocks today)
        if isStreakAtRisk() {
            return Suggestion(
                id: "streak-risk",
                icon: "flame.fill",
                color: .red,
                title: "Keep Your Streak!",
                message: "\(streakManager.currentStreak)-day streak at risk. Complete a quick focus block to maintain your momentum.",
                actionLabel: "Quick 30-Min Block",
                suggestedTime: Date(),
                priority: 3,
                action: .quickBlock30Min
            )
        }
        
        // Priority 4: Unused peak hours remaining today
        if let unusedPeakHours = getUnusedPeakHoursToday(), !unusedPeakHours.isEmpty {
            let hoursList = unusedPeakHours.prefix(2).map { formatHour($0) }.joined(separator: ", ")
            return Suggestion(
                id: "unused-peak-hours",
                icon: "clock.badge.exclamationmark",
                color: Color.skyBlue,
                title: "Unused Peak Hours Today",
                message: "You have \(unusedPeakHours.count) unused peak energy hour\(unusedPeakHours.count == 1 ? "" : "s") remaining: \(hoursList)",
                actionLabel: "Create Block at \(formatHour(unusedPeakHours[0]))",
                suggestedTime: createDateFromHour(unusedPeakHours[0]),
                priority: 4,
                action: .createBlock(suggestedTime: createDateFromHour(unusedPeakHours[0]), suggestedActivity: nil)
            )
        }
        
        // Priority 5: Encouragement for good progress (show if user has 2+ blocks today)
        let todayBlocks = getTodayCompletedBlocks()
        if todayBlocks >= 2 {
            return Suggestion(
                id: "great-progress",
                icon: "star.fill",
                color: Color.emeraldGreen,
                title: "Great Progress Today!",
                message: "You've completed \(todayBlocks) focus blocks. Keep the momentum going with one more block to maximize your day.",
                actionLabel: "Add Another Block",
                suggestedTime: Date(),
                priority: 5,
                action: .createBlock(suggestedTime: Date(), suggestedActivity: nil)
            )
        }

        // Priority 6: Gentle nudge for first block of the day
        if todayBlocks == 0 {
            return Suggestion(
                id: "start-day",
                icon: "bolt.circle.fill",
                color: .orange,
                title: "Ready to Start Your Day?",
                message: "Begin with a focused session to build momentum. Even 30 minutes of focused work makes a difference.",
                actionLabel: "Create First Block",
                suggestedTime: Date(),
                priority: 6,
                action: .createBlock(suggestedTime: Date(), suggestedActivity: nil)
            )
        }
        
        // No suggestion - return nil to hide card
        return nil
    }
    
    private func getTodayCompletedBlocks() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today) && !block.wasStoppedEarly
        }.count
    }
    
    // MARK: - Helper Functions
    
    private func isPeakHourWithNoBlock(_ hour: Int) -> Bool {
        let peakHours = userPrefs.peakEnergyHours
        guard peakHours.contains(hour) else { return false }
        
        // Check if there's a block scheduled at this hour
        let calendar = Calendar.current
        let now = Date()
        
        let hasBlockNow = focusBlockManager.focusBlocks.contains { block in
            let blockHour = calendar.component(.hour, from: block.startTime)
            let isToday = calendar.isDate(block.startTime, inSameDayAs: now)
            let isFuture = block.startTime > now.addingTimeInterval(-3600) // Within last hour or future
            return blockHour == hour && isToday && isFuture
        }
        
        return !hasBlockNow
    }
    
    private func getLowEnergyBlocksToday() -> [FocusBlockManager.FocusBlock]? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        
        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < tomorrow
        }
        
        let lowEnergyBlocks = todayBlocks.filter { block in
            let hour = calendar.component(.hour, from: block.startTime)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(
                SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            )
            return energyScore < 3.5 // Low to medium-low energy
        }
        
        return lowEnergyBlocks.count >= 3 ? lowEnergyBlocks : nil
    }
    
    private func isStreakAtRisk() -> Bool {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        
        // Only show after 6 PM
        guard currentHour >= 18 else { return false }
        
        // Check if user has completed any blocks today
        let todayHasActivity = streakManager.todayHasActivity
        
        // Streak is at risk if user has a streak and no activity today
        return streakManager.currentStreak > 0 && !todayHasActivity
    }
    
    private func getUnusedPeakHoursToday() -> [Int]? {
        let peakHours = userPrefs.peakEnergyHours
        guard !peakHours.isEmpty else { return nil }
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
        
        // Get hours that have been used for blocks today
        let usedHours = Set(focusBlockManager.focusBlocks
            .filter { $0.startTime >= today && $0.startTime < tomorrow }
            .map { calendar.component(.hour, from: $0.startTime) }
        )
        
        // Find peak hours that are:
        // 1. Not used yet today
        // 2. Still in the future (or current hour)
        let unusedPeakHours = peakHours
            .filter { !usedHours.contains($0) && $0 >= currentHour }
            .sorted()
        
        return unusedPeakHours.isEmpty ? nil : unusedPeakHours
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour == 0 {
            return "12 AM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else if hour == 12 {
            return "12 PM"
        } else {
            return "\(hour - 12) PM"
        }
    }
    
    private func createDateFromHour(_ hour: Int) -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? Date()
    }
    
    private func handleSuggestionAction(_ suggestion: Suggestion) {
        guard let action = suggestion.action else {
            HapticManager.shared.impact(style: .medium)
            return
        }

        // Execute action via handler
        actionHandler.execute(action, selectedTab: $selectedTab, onShowBlockCreator: onShowBlockCreator)
    }
}

// MARK: - Suggestion Model
struct Suggestion: Identifiable {
    let id: String
    let icon: String
    let color: Color
    let title: String
    let message: String
    let actionLabel: String
    var suggestedTime: Date?
    let priority: Int
    var action: CoachAction?
}

// MARK: - Preview
struct SmartSuggestionCard_Previews: PreviewProvider {
    static var previews: some View {
        SmartSuggestionCard(
            selectedTab: .constant(.home),
            onShowBlockCreator: {},
            actionHandler: CoachActionHandler()
        )
        .environmentObject(FocusBlockManager())
        .background(Color(.systemGroupedBackground))
    }
}

