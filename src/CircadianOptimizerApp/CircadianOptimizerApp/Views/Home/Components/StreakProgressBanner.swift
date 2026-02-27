import SwiftUI

// MARK: - Streak Progress Banner Component
/// Duolingo-inspired streak display with daily progress tracking
/// Replaces DailyProgressSection in HomeView
struct StreakProgressBanner: View {
    @ObservedObject var streakManager = StreakManager.shared
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab

    @State private var currentTime = Date()
    @State private var showGlowEffect = false

    @StateObject private var timeUpdateService = TimeUpdateService.shared

    // Daily goal for activity count (default: 3)
    private let dailyGoal = 3

    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            selectedTab = .profile
        }) {
            CardView {
                VStack(spacing: 20) {
                    // Streak Header
                    HStack(alignment: .center, spacing: 12) {
                        // Evolving Flame Emoji
                        Text(streakManager.getStreakEmoji())
                            .font(.system(size: 44))
                            // DISABLED: repeatForever animation causes continuous CPU usage
                            // Using simple opacity change instead of continuous animation
                            .opacity(showGlowEffect ? 0.8 : 1.0)
                            // .scaleEffect(showGlowEffect ? 1.1 : 1.0)
                            // .animation(
                            //     showGlowEffect ?
                            //         Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: true) :
                            //         .default,
                            //     value: showGlowEffect
                            // )

                        VStack(alignment: .leading, spacing: 4) {
                            // Streak Count
                            HStack(spacing: 6) {
                                Text("\(streakManager.currentStreak)")
                                    .font(.title.bold())
                                    .foregroundColor(.primary)

                                Text("Day Streak")
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                            }

                            // Subtitle
                            Text(getStreakSubtitle())
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        // Navigation Chevron
                        Image(systemName: "chevron.right")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.6))
                    }

                    Divider()

                    // Daily Progress Section
                    VStack(alignment: .leading, spacing: 12) {
                        // Progress Bar
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Today's Progress")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(.primary)

                                Spacer()

                                Text("\(getTodayActivityCount())/\(dailyGoal) activities")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(getProgressColor())
                            }

                            // Progress Bar
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    // Background
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.gray.opacity(0.15))
                                        .frame(height: 12)

                                    // Progress Fill
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(
                                            LinearGradient(
                                                gradient: Gradient(colors: [
                                                    getProgressColor(),
                                                    getProgressColor().opacity(0.8)
                                                ]),
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: min(getProgressPercentage() * geometry.size.width, geometry.size.width), height: 12)
                                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: getTodayActivityCount())
                                }
                            }
                            .frame(height: 12)
                        }

                        // Motivational Message
                        HStack(spacing: 8) {
                            Image(systemName: getMotivationalIcon())
                                .font(.caption)
                                .foregroundColor(getProgressColor())

                            Text(getMotivationalMessage())
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
                .padding(20)
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            updateGlowEffect()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
            updateGlowEffect()
        }
    }

    // MARK: - Helper Functions

    /// Get subtitle text based on streak status
    private func getStreakSubtitle() -> String {
        if streakManager.currentStreak == 0 {
            return "Start your journey today"
        } else if streakManager.currentStreak < streakManager.longestStreak {
            return "Best: \(streakManager.longestStreak) days"
        } else if streakManager.currentStreak == streakManager.longestStreak && streakManager.currentStreak > 1 {
            return "Personal best! 🎉"
        } else {
            return "Keep the momentum going!"
        }
    }

    /// Count today's activities (completed blocks + energy check-ins)
    private func getTodayActivityCount() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: today) ?? Date()

        // Count completed focus blocks
        let completedBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today &&
            block.startTime < endOfToday &&
            block.status == .completed
        }.count

        // StreakManager tracks if today has any activity
        return streakManager.todayHasActivity ? max(completedBlocks, 1) : 0
    }

    /// Calculate progress percentage (0.0 to 1.0)
    private func getProgressPercentage() -> CGFloat {
        let count = CGFloat(getTodayActivityCount())
        let goal = CGFloat(dailyGoal)
        return min(count / goal, 1.0)
    }

    /// Get progress color based on completion
    private func getProgressColor() -> Color {
        let count = getTodayActivityCount()
        let remaining = dailyGoal - count

        if count >= dailyGoal {
            return .emeraldGreen  // Goal met
        } else if remaining == 1 {
            return .orange  // One activity away
        } else if isStreakAtRisk() {
            return .primaryRed  // Streak at risk
        } else {
            return .blue  // On track
        }
    }

    /// Get motivational icon based on progress
    private func getMotivationalIcon() -> String {
        let count = getTodayActivityCount()

        if count >= dailyGoal {
            return "checkmark.circle.fill"
        } else if isStreakAtRisk() {
            return "exclamationmark.triangle.fill"
        } else {
            return "star.fill"
        }
    }

    /// Get motivational message based on progress and time
    private func getMotivationalMessage() -> String {
        let count = getTodayActivityCount()
        let remaining = dailyGoal - count
        let hour = Calendar.current.component(.hour, from: currentTime)

        // Goal already met
        if count >= dailyGoal {
            return "Amazing! You've hit your daily goal 🎉"
        }

        // Streak at risk (after 8 PM, no activity)
        if isStreakAtRisk() {
            if streakManager.currentStreak > 0 {
                return "Don't break your \(streakManager.currentStreak)-day streak! Create a block or check energy"
            } else {
                return "Start your first activity to begin a streak!"
            }
        }

        // One activity away
        if remaining == 1 {
            return "So close! Complete 1 more activity to reach your goal"
        }

        // Multiple activities remaining
        if hour < 12 {
            return "Great start! Complete \(remaining) more activities today"
        } else if hour < 17 {
            return "Keep it up! \(remaining) activities left to hit your goal"
        } else {
            return "Evening push! \(remaining) activities to go"
        }
    }

    /// Check if streak is currently at risk
    private func isStreakAtRisk() -> Bool {
        return streakManager.isStreakAtRisk()
    }

    /// Update glow effect based on streak risk
    private func updateGlowEffect() {
        showGlowEffect = isStreakAtRisk()
    }
}

// MARK: - Preview
struct StreakProgressBanner_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            // Preview with active streak
            StreakProgressBanner(selectedTab: .constant(.home))
                .environmentObject(FocusBlockManager())
                .padding()

            // Preview with no streak
            StreakProgressBanner(selectedTab: .constant(.home))
                .environmentObject(FocusBlockManager())
                .padding()
                .onAppear {
                    StreakManager.shared.resetStreak()
                }
        }
        .background(Color(.systemGroupedBackground))
    }
}
