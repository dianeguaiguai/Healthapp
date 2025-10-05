import Foundation
import SwiftUI

struct CurrentMealGuidanceCard: View {
    let currentTime: Date
    @State private var isDismissed = false
    @State private var showingMealGuide = false

    var body: some View {
        if let mealInfo = getCurrentMealInfo(), !isDismissed {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    // Meal Emoji Icon
                    Text(mealInfo.emoji)
                        .font(.system(size: 40))

                    VStack(alignment: .leading, spacing: 4) {
                        // Friendly Title
                        Text(mealInfo.friendlyTitle)
                            .font(.title2.bold())
                            .foregroundColor(.primary)

                        Text(mealInfo.timeRange)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        isDismissed = true
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.6))
                    }
                }

                Divider()

                // Friendly Description
                Text(mealInfo.friendlyDescription)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                // Calorie Guidance
                HStack {
                    Image(systemName: "flame.fill")
                        .font(.caption)
                        .foregroundColor(mealInfo.color)
                    Text(mealInfo.calories)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(mealInfo.color.opacity(0.15))
                .cornerRadius(8)

                Divider()

                // Learn More Button
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    showingMealGuide = true
                }) {
                    HStack {
                        Text("Learn More About Meal Timing")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.subheadline)
                    }
                    .foregroundColor(mealInfo.color)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .background(mealInfo.color.opacity(0.15))
                    .cornerRadius(10)
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                mealInfo.color.opacity(0.1),
                                mealInfo.color.opacity(0.05)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(mealInfo.color.opacity(0.3), lineWidth: 2)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(.spring(), value: isDismissed)
            .sheet(isPresented: $showingMealGuide) {
                MealTimingGuideModal()
            }
        }
    }

    // MARK: - Helper Functions

    private func getCurrentMealInfo() -> (emoji: String, friendlyTitle: String, friendlyDescription: String, timeRange: String, icon: String, color: Color, calories: String, tcmRationale: String, isActive: Bool)? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since wake (with fractional hours for minutes)
        var hoursAfterWake = Double(currentHour) - Double(wakeHour) + Double(currentMinute) / 60.0
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Breakfast Window: 0.5-2.5 hours after wake (based on Huberman - cortisol peak)
        if hoursAfterWake >= 0.5 && hoursAfterWake < 2.5 {
            let breakfastStartHour = (wakeHour + 1) % 24
            let breakfastEndHour = (wakeHour + 2) % 24
            let isActive = hoursAfterWake >= 1.0 && hoursAfterWake < 2.0
            return (
                emoji: "🌅",
                friendlyTitle: isActive ? "Hey, time for breakfast!" : "Breakfast window opening soon",
                friendlyDescription: isActive ? "Your digestive fire is at its peak right now. Make this your biggest, most nourishing meal of the day!" : "Get ready! Your body will be primed for a substantial breakfast soon.",
                timeRange: formatTimeRange(start: breakfastStartHour, end: breakfastEndHour),
                icon: "sun.and.horizon.fill",
                color: .orange,
                calories: "30-40% of daily calories",
                tcmRationale: "Peak digestive fire 1-2 hours after waking. Make this your largest meal for optimal energy throughout the day.",
                isActive: isActive
            )
        }

        // Lunch Window: 4-6 hours after wake
        if hoursAfterWake >= 4.0 && hoursAfterWake < 6.0 {
            let lunchStartHour = (wakeHour + 4) % 24
            let lunchEndHour = (wakeHour + 5) % 24
            let isActive = hoursAfterWake >= 4.5 && hoursAfterWake < 5.5
            return (
                emoji: "🍽️",
                friendlyTitle: isActive ? "Lunch break! 🌟" : "Lunch time approaching",
                friendlyDescription: isActive ? "Perfect timing for a social meal. Your midday energy is strong—enjoy good food with good company!" : "Lunch window opens soon. A great time for connection and nourishment.",
                timeRange: formatTimeRange(start: lunchStartHour, end: lunchEndHour),
                icon: "heart.fill",
                color: .red,
                calories: "20-30% of daily calories",
                tcmRationale: "Midday energy peaks. Perfect for collaborative meals and social connection.",
                isActive: isActive
            )
        }

        // Dinner Window: 10-12 hours after wake (before wind-down)
        if hoursAfterWake >= 10.0 && hoursAfterWake < 12.0 {
            let dinnerStartHour = (wakeHour + 10) % 24
            let dinnerEndHour = (wakeHour + 11) % 24
            let isActive = hoursAfterWake >= 10.5 && hoursAfterWake < 11.5
            return (
                emoji: "🌙",
                friendlyTitle: isActive ? "Light dinner window 💫" : "Dinner time approaching",
                friendlyDescription: isActive ? "Keep it light and easy to digest. Your body is winding down for rest—a lighter meal means better sleep!" : "Dinner window opens soon. Remember: light and early is best for quality sleep.",
                timeRange: formatTimeRange(start: dinnerStartHour, end: dinnerEndHour),
                icon: "moon.fill",
                color: .blue,
                calories: "20-25% of daily calories",
                tcmRationale: "Digestion slows as body prepares for rest. Keep this meal light and early for better sleep.",
                isActive: isActive
            )
        }

        return nil
    }

    // Helper function to format time ranges dynamically
    private func formatTimeRange(start: Int, end: Int) -> String {
        return FormattingHelpers.formatTimeRange(start: start, end: end)
    }
}
