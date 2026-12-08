import SwiftUI

// MARK: - Evening Reflection Card Component
/// Simplified evening reflection: auto daily summary + 1-tap energy rating
struct EveningReflectionCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @ObservedObject var streakManager = StreakManager.shared
    @ObservedObject var hydrationManager = HydrationManager.shared
    @ObservedObject var coffeeManager = CoffeeManager.shared

    @State private var energyRating: Int? = nil
    @State private var hasSubmitted: Bool = false
    @State private var isDismissed: Bool = false

    var body: some View {
        if !isDismissed {
            GlassContainer(depth: .deep, cornerRadius: 16, waterTheme: true) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Evening Reflection")
                                .font(.title2.bold())
                                .foregroundColor(.primary)

                            Text("How was your day?")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "moon.stars.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.purple)

                        if !hasSubmitted {
                            Button(action: {
                                HapticManager.shared.impact(style: .light)
                                let key = "eveningReflection_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
                                UserDefaults.standard.set(true, forKey: key)
                                isDismissed = true
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title3)
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }

                    Divider()

                    // Auto-generated daily summary (always shown)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Today's Summary")
                            .font(.headline)
                            .fontWeight(.semibold)

                        // Focus Performance
                        DailySummaryRow(
                            icon: "checkmark.circle.fill",
                            iconColor: .emeraldGreen,
                            title: "Focus Performance",
                            detail: getFocusPerformanceSummary()
                        )

                        // Health Highlights
                        DailySummaryRow(
                            icon: "heart.fill",
                            iconColor: .primaryRed,
                            title: "Health & Lifestyle",
                            detail: getHealthLifestyleSummary()
                        )

                        // Performance Insight
                        let insight = getPerformanceInsight()
                        if !insight.isEmpty {
                            DailySummaryRow(
                                icon: "chart.line.uptrend.xyaxis",
                                iconColor: .blue,
                                title: "Performance Insight",
                                detail: insight
                            )
                        }
                        
                        // Wind-down tips (replaces removed Evening Wind-Down notifications)
                        let windDownTip = getWindDownTip()
                        if !windDownTip.isEmpty {
                            DailySummaryRow(
                                icon: "moon.stars.fill",
                                iconColor: .purple,
                                title: "Sleep Prep",
                                detail: windDownTip
                            )
                        }
                    }

                    if !hasSubmitted {
                        Divider()

                        // Single question: How was your energy today?
                        VStack(alignment: .leading, spacing: 10) {
                            Text("How was your energy today?")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            HStack(spacing: 10) {
                                ForEach(1...5, id: \.self) { rating in
                                    Button(action: {
                                        energyRating = rating
                                        HapticManager.shared.impact(style: .light)
                                        // Auto-submit after tap
                                        submitReflection()
                                    }) {
                                        VStack(spacing: 4) {
                                            Text(EnergyHelpers.getEnergyEmoji(for: rating))
                                                .font(.title2)

                                            Text("\(rating)")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(energyRating == rating ? .purple : .secondary)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(energyRating == rating ? Color.purple.opacity(0.2) : Color.gray.opacity(0.1))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(energyRating == rating ? Color.purple : Color.clear, lineWidth: 2)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        Divider()

                        // Submitted: streak + motivational message
                        VStack(spacing: 12) {
                            HStack(spacing: 12) {
                                Text(CoachRedesignFlags.gamificationVisible ? streakManager.getStreakEmoji() : "🌙")
                                    .font(.system(size: 36))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(CoachRedesignFlags.gamificationVisible ? streakManager.getStreakMessage() : String(localized: "Thanks for checking in tonight"))
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    Text(getMotivationalMessage())
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.purple.opacity(0.08))
                            )

                            Text("Great job today! See you tomorrow 🌅")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .onAppear {
                loadTodayReflection()
            }
        }
    }

    // MARK: - Summary Helpers

    private func getFocusPerformanceSummary() -> String {
        let completed = getTodayCompletedBlocks()
        let planned = getTodayPlannedBlocks()

        if planned > 0 {
            return "📊 \(completed)/\(planned) focus blocks completed"
        }
        return "📊 \(completed) focus blocks completed today"
    }

    private func getHealthLifestyleSummary() -> String {
        let hydrationL = Double(hydrationManager.dailyTotal) / 1000.0
        let coffeeCount = coffeeManager.todayCount

        var parts: [String] = []
        if hydrationManager.dailyTotal > 0 {
            parts.append("💧 \(String(format: "%.1f", hydrationL))L water")
        }
        if coffeeCount > 0 {
            parts.append("☕ \(coffeeCount) coffee\(coffeeCount == 1 ? "" : "s")")
        }
        parts.append("🍽️ Meal timing tracked")

        return parts.joined(separator: ", ")
    }

    private func getPerformanceInsight() -> String {
        let weekday = Calendar.current.component(.weekday, from: Date())
        let completed = getTodayCompletedBlocks()

        switch weekday {
        case 2: // Monday
            return completed >= 2
                ? "💡 Strong Monday start with \(completed) focus blocks"
                : "💡 Monday data captured — patterns building"
        case 6: // Friday
            let weekTotal = getTotalWeekFocusBlocks()
            return weekTotal >= 10
                ? "💡 Great week! \(weekTotal) total focus blocks"
                : "💡 Week reflection complete — energy rhythm mapped"
        case 7: // Saturday
            return "💡 Saturday data captured — weekend patterns analyzed"
        case 1: // Sunday
            return "💡 Sunday reflection — weekly rhythm mapped"
        default:
            return "💡 Today's energy pattern captured"
        }
    }

    // MARK: - Focus Block Helpers

    private func getTodayCompletedBlocks() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        return focusBlockManager.focusBlocks.filter { block in
            Calendar.current.startOfDay(for: block.startTime) == today && block.reportedEnergyLevel != nil
        }.count
    }

    private func getTodayPlannedBlocks() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        return focusBlockManager.focusBlocks.filter { block in
            Calendar.current.startOfDay(for: block.startTime) == today
        }.count
    }

    private func getTotalWeekFocusBlocks() -> Int {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart && block.reportedEnergyLevel != nil
        }.count
    }

    // MARK: - Wind-Down Tips (migrated from removed Evening Wind-Down notifications)
    
    private func getWindDownTip() -> String {
        let hoursBeforeSleep = TimeHelpers.hoursBeforeSleepTime()
        
        if hoursBeforeSleep <= 1.5 && hoursBeforeSleep > 0.75 {
            return "🌙 Dim lights and reduce screen brightness for better melatonin production"
        } else if hoursBeforeSleep <= 0.75 && hoursBeforeSleep > 0 {
            return "🌡️ Cool room to 65°F/18°C, avoid caffeine, consider light reading"
        }
        return ""
    }
    
    // MARK: - Motivational

    private func getMotivationalMessage() -> String {
        if let rating = energyRating, rating >= 4 {
            return "Great energy today! Keep the momentum going 💪"
        }
        return "Tomorrow is a new opportunity! You've got this 🌟"
    }

    // MARK: - Reflection Persistence

    private func submitReflection() {
        guard let energyLevel = energyRating else { return }

        // Generate daily summary metrics
        let focusBlocks = getTodayCompletedBlocks()
        let hydration = hydrationManager.dailyTotal
        let coffee = coffeeManager.todayCount

        // Create evening reflection with defaults for removed fields (backward compatible)
        let eveningReflection = EveningReflectionData(
            energyRating: energyLevel,
            accomplishedGoal: true, // Default — no longer asked
            tomorrowFocus: "", // No longer collected
            priorityAchieved: nil,
            focusBlocksCompleted: focusBlocks,
            hydrationAmount: hydration,
            coffeeCount: coffee,
            mealTimingCompliance: 0.0,
            energyPeakHour: nil,
            energyLowHour: nil
        )

        EnergyDataManager.shared.submitEveningReflection(eveningReflection)

        // Save to UserDefaults for legacy compatibility
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        UserDefaults.standard.set(energyRating, forKey: "reflection_energy_\(dateKey)")
        UserDefaults.standard.set(true, forKey: "reflection_goal_\(dateKey)")
        UserDefaults.standard.set("", forKey: "reflection_tomorrow_\(dateKey)")
        UserDefaults.standard.set(true, forKey: "reflection_submitted_\(dateKey)")

        StreakManager.shared.recordActivity()

        HapticManager.shared.notification(type: .success)
        withAnimation(.easeInOut(duration: 0.3)) {
            hasSubmitted = true
        }

        AppLogger.info("Evening reflection submitted: Energy \(energyLevel)/5", category: .feedback)
    }

    private func loadTodayReflection() {
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        let dismissed = UserDefaults.standard.bool(forKey: "eveningReflection_dismissed_\(dateKey)")
        let submitted = UserDefaults.standard.bool(forKey: "reflection_submitted_\(dateKey)")

        if dismissed {
            isDismissed = true
        } else if submitted {
            hasSubmitted = true
            energyRating = UserDefaults.standard.integer(forKey: "reflection_energy_\(dateKey)")
        }
    }
}

// MARK: - Daily Summary Row Component
struct DailySummaryRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(detail)
                    .font(.subheadline)
                    .foregroundColor(.primary)
            }

            Spacer()
        }
    }
}

// MARK: - Preview
struct EveningReflectionCard_Previews: PreviewProvider {
    static var previews: some View {
        EveningReflectionCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
