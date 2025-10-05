import SwiftUI

// MARK: - Streak Banner Component
struct StreakBanner: View {
    @ObservedObject var streakManager = StreakManager.shared

    var body: some View {
        HStack(spacing: 16) {
            // Flame emoji with pulse animation
            Text(streakManager.getStreakEmoji())
                .font(.system(size: 40))
                .scaleEffect(streakManager.currentStreak > 0 ? 1.0 : 0.8)
                .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: streakManager.currentStreak)

            VStack(alignment: .leading, spacing: 4) {
                Text(streakManager.getStreakMessage())
                    .font(.headline)
                    .foregroundColor(.primary)

                if streakManager.currentStreak > 0 {
                    Text(getMotivationalMessage())
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("Complete a focus block to start your streak")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            // Longest streak badge (only show if user has achieved a streak)
            if streakManager.longestStreak > 0 {
                VStack(spacing: 2) {
                    Text("Best")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(streakManager.longestStreak)")
                        .font(.title3.bold())
                        .foregroundColor(.primaryRed)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.primaryRed.opacity(0.1))
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(getBackgroundGradient())
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(getBorderColor(), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
    }

    // MARK: - Helper Methods

    private func getMotivationalMessage() -> String {
        let streak = streakManager.currentStreak

        if streak == 1 {
            return "Great start! Keep it going tomorrow"
        } else if streak < 3 {
            return "Building momentum!"
        } else if streak < 7 {
            return "You're on fire! Don't break the chain"
        } else if streak < 14 {
            return "Incredible consistency!"
        } else if streak < 30 {
            return "You're unstoppable! 🚀"
        } else {
            return "Legendary dedication! 👑"
        }
    }

    private func getBackgroundGradient() -> LinearGradient {
        if streakManager.currentStreak == 0 {
            // Neutral gradient for no streak
            return LinearGradient(
                gradient: Gradient(colors: [
                    Color(.systemGray6),
                    Color(.systemGray6)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else if streakManager.currentStreak < 7 {
            // Orange gradient for early streaks
            return LinearGradient(
                gradient: Gradient(colors: [
                    Color.orange.opacity(0.1),
                    Color.orange.opacity(0.05)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            // Red gradient for strong streaks
            return LinearGradient(
                gradient: Gradient(colors: [
                    Color.primaryRed.opacity(0.15),
                    Color.primaryRed.opacity(0.08)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private func getBorderColor() -> Color {
        if streakManager.currentStreak == 0 {
            return Color.gray.opacity(0.2)
        } else if streakManager.currentStreak < 7 {
            return Color.orange.opacity(0.3)
        } else {
            return Color.primaryRed.opacity(0.4)
        }
    }
}

// MARK: - Streak Risk Warning Banner
struct StreakRiskBanner: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundColor(.orange)

            VStack(alignment: .leading, spacing: 4) {
                Text("Your streak is at risk!")
                    .font(.headline)
                    .foregroundColor(.primary)

                Text("Complete a focus block to keep your streak alive")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.orange.opacity(0.15),
                            Color.orange.opacity(0.08)
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.4), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - Preview
struct StreakBanner_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            StreakBanner()
            StreakRiskBanner()
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
