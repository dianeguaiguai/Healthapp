import Foundation
import SwiftUI

// MARK: - Contextual Card Engine
/// Intelligent card selection and priority ordering system
/// Analyzes current state and generates prioritized contextual coaching cards
class ContextualCardEngine: ObservableObject {
    static let shared = ContextualCardEngine()

    // MARK: - Card Types
    enum CardType: String, CaseIterable {
        case energyWarning = "energy_warning"
        case rechargeReminder = "recharge_reminder"
        case windDown = "wind_down"
        case perfectTiming = "perfect_timing"
        case trendingUp = "trending_up"

        var priority: Int {
            switch self {
            case .energyWarning: return 1      // Highest - prevents poor scheduling
            case .rechargeReminder: return 2   // High - prevents burnout
            case .windDown: return 3           // Medium - sleep preparation
            case .perfectTiming: return 4      // Low - positive reinforcement
            case .trendingUp: return 5         // Lowest - encouragement
            }
        }

        var dismissalKey: String {
            return "contextual_card_dismissed_\(self.rawValue)"
        }
    }

    // MARK: - Card Data Structure
    struct ContextualCard: Identifiable {
        let id = UUID()
        let type: CardType
        let title: String
        let message: String
        let actionText: String
        let action: (() -> Void)?
        let icon: String
        let color: Color

        var priority: Int {
            return type.priority
        }
    }

    // MARK: - Public Methods

    /// Get prioritized contextual cards for current state
    /// - Parameters:
    ///   - focusBlockManager: Current focus block manager
    ///   - currentTime: Current time
    ///   - maxCards: Maximum number of cards to return (default: 2)
    /// - Returns: Array of contextual cards (max 2)
    func getContextualCards(
        focusBlockManager: FocusBlockManager,
        currentTime: Date = Date(),
        maxCards: Int = 2
    ) -> [ContextualCard] {
        var cards: [ContextualCard] = []

        // Check each card type and generate if applicable
        // REMOVED: Energy warning cards disabled per user request
        // if let energyWarning = generateEnergyWarningCard(focusBlockManager: focusBlockManager, currentTime: currentTime) {
        //     cards.append(energyWarning)
        // }

        if let rechargeReminder = generateRechargeReminderCard(focusBlockManager: focusBlockManager, currentTime: currentTime) {
            cards.append(rechargeReminder)
        }

        if let windDown = generateWindDownCard(currentTime: currentTime) {
            cards.append(windDown)
        }

        if let perfectTiming = generatePerfectTimingCard(currentTime: currentTime) {
            cards.append(perfectTiming)
        }

        if let trendingUp = generateTrendingUpCard(focusBlockManager: focusBlockManager) {
            cards.append(trendingUp)
        }

        // Filter out dismissed cards for today
        cards = cards.filter { !isCardDismissedToday($0.type) }

        // Sort by priority (lower number = higher priority)
        cards.sort { $0.priority < $1.priority }

        // Return max 2 cards
        return Array(cards.prefix(maxCards))
    }

    // MARK: - Card Generation Methods

    /// Generate energy warning card if user has blocks scheduled during low-energy hours
    private func generateEnergyWarningCard(focusBlockManager: FocusBlockManager, currentTime: Date) -> ContextualCard? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: today) ?? Date()

        // Get today's scheduled blocks
        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today &&
            block.startTime < endOfToday &&
            block.status == .scheduled
        }

        // Check if any blocks are during low-energy hours (energy < 2.5/6)
        for block in todayBlocks {
            let hour = calendar.component(.hour, from: block.startTime)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyScore = getEnergyScore(energyLevel)

            if energyScore < 2.5 {
                let timeString = DateFormatterCache.hourMinute.string(from: block.startTime)
                let optimalHour = getOptimalHourForActivity()
                let optimalTimeString = DateFormatterCache.hourMinute.string(from: calendar.date(bySettingHour: optimalHour, minute: 0, second: 0, of: today) ?? today)

                return ContextualCard(
                    type: .energyWarning,
                    title: "⚠️ Low Energy Schedule",
                    message: "\(block.title) at \(timeString) is during low energy hours. Consider rescheduling to \(optimalTimeString) for better performance.",
                    actionText: "Reschedule",
                    action: nil, // Will be handled by parent view
                    icon: "exclamationmark.triangle.fill",
                    color: .orange
                )
            }
        }

        return nil
    }

    /// Generate recharge reminder if user has been working 3+ hours straight
    private func generateRechargeReminderCard(focusBlockManager: FocusBlockManager, currentTime: Date) -> ContextualCard? {
        guard let activeBlock = focusBlockManager.getActiveBlock() else { return nil }

        let duration = currentTime.timeIntervalSince(activeBlock.startTime)
        let hours = duration / 3600

        if hours >= 3.0 {
            let hoursText = String(format: "%.1f", hours)
            return ContextualCard(
                type: .rechargeReminder,
                title: "⏰ Time to Recharge",
                message: "You've been working for \(hoursText) hours straight. A 5-10 minute break will help sustain your energy and focus.",
                actionText: "Take Break",
                action: nil,
                icon: "battery.25",
                color: .blue
            )
        }

        return nil
    }

    /// Generate wind down card if approaching sleep time (2 hours before)
    private func generateWindDownCard(currentTime: Date) -> ContextualCard? {
        let calendar = Calendar.current
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let currentHour = calendar.component(.hour, from: currentTime)

        // Calculate hours until sleep
        var hoursUntilSleep = sleepHour - currentHour
        if hoursUntilSleep < 0 { hoursUntilSleep += 24 }

        // Show if 1-3 hours before sleep
        if hoursUntilSleep >= 1 && hoursUntilSleep <= 3 {
            return ContextualCard(
                type: .windDown,
                title: "🌙 Wind Down Time",
                message: "Sleep in \(hoursUntilSleep) hours. Start winding down: dim lights, avoid screens, try NSDR or light reading for optimal sleep quality.",
                actionText: "Learn More",
                action: nil,
                icon: "moon.stars.fill",
                color: .purple
            )
        }

        return nil
    }

    /// Generate perfect timing card if current hour matches high-energy activity well
    private func generatePerfectTimingCard(currentTime: Date) -> ContextualCard? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour)
        let energyScore = getEnergyScore(energyLevel)

        // Show if energy is high (4.5+/6) and no active block
        if energyScore >= 4.5 {
            let activitySuggestion = getSuggestedActivity(energyScore: energyScore)

            return ContextualCard(
                type: .perfectTiming,
                title: "🎯 Perfect Timing!",
                message: "Your energy is at \(String(format: "%.1f", energyScore))/6 right now - ideal for \(activitySuggestion). Great time to tackle important work!",
                actionText: "Create Block",
                action: nil,
                icon: "star.fill",
                color: .emeraldGreen
            )
        }

        return nil
    }

    /// Generate trending up card if 3-day energy improvement detected
    private func generateTrendingUpCard(focusBlockManager: FocusBlockManager) -> ContextualCard? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Get last 6 days of blocks to compare 3-day periods
        guard let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) else { return nil }

        let recentBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= sixDaysAgo &&
            block.reportedEnergyLevel != nil &&
            block.status == .completed
        }

        guard recentBlocks.count >= 6 else { return nil } // Need sufficient data

        // Split into two 3-day periods
        guard let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: today) else { return nil }

        let olderBlocks = recentBlocks.filter { $0.startTime < threeDaysAgo }
        let recentThreeDays = recentBlocks.filter { $0.startTime >= threeDaysAgo }

        guard !olderBlocks.isEmpty && !recentThreeDays.isEmpty else { return nil }

        // Calculate average energy for each period
        let olderAvg = olderBlocks.map { Double($0.reportedEnergyLevel ?? 0) }.reduce(0, +) / Double(olderBlocks.count)
        let recentAvg = recentThreeDays.map { Double($0.reportedEnergyLevel ?? 0) }.reduce(0, +) / Double(recentThreeDays.count)

        let improvement = ((recentAvg - olderAvg) / olderAvg) * 100

        // Show if 15%+ improvement
        if improvement >= 15 {
            return ContextualCard(
                type: .trendingUp,
                title: "📈 You're Trending Up!",
                message: "Your energy is up \(Int(improvement))% this week! You're optimizing well - keep up the momentum with smart scheduling.",
                actionText: "View Insights",
                action: nil,
                icon: "chart.line.uptrend.xyaxis",
                color: .blue
            )
        }

        return nil
    }

    // MARK: - Dismissal Management

    /// Mark a card as dismissed for today
    func dismissCard(_ type: CardType) {
        let key = "\(type.dismissalKey)_\(getTodayDateKey())"
        UserDefaults.standard.set(true, forKey: key)
    }

    /// Check if card has been dismissed today
    private func isCardDismissedToday(_ type: CardType) -> Bool {
        let key = "\(type.dismissalKey)_\(getTodayDateKey())"
        return UserDefaults.standard.bool(forKey: key)
    }

    /// Get today's date key for UserDefaults
    private func getTodayDateKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // MARK: - Helper Methods

    /// Convert energy level string to numeric score (0-6)
    private func getEnergyScore(_ energyLevel: String) -> Double {
        switch energyLevel {
        case "Very High": return 6.0
        case "High": return 5.0
        case "Medium-High": return 4.0
        case "Medium": return 3.0
        case "Medium-Low": return 2.0
        case "Low": return 1.0
        default: return 0.0
        }
    }

    /// Get optimal hour for scheduling (peak energy)
    private func getOptimalHourForActivity() -> Int {
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        // Peak energy typically 2-6 hours after waking
        return (wakeHour + 3) % 24
    }

    /// Get suggested activity based on energy score
    private func getSuggestedActivity(energyScore: Double) -> String {
        if energyScore >= 5.0 {
            return "Deep Work or Creative Projects"
        } else if energyScore >= 4.0 {
            return "Important Meetings or Problem Solving"
        } else {
            return "Focused Tasks"
        }
    }
}
