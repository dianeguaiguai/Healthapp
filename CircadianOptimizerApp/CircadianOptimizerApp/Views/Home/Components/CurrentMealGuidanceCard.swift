import Foundation
import SwiftUI

struct CurrentMealGuidanceCard: View {
    let currentTime: Date
    @State private var showingMealGuide = false
    @State private var isDismissed = false
    @ObservedObject private var mealTimingManager = MealTimingManager.shared

    var body: some View {
        if let mealInfo = mealTimingManager.getCurrentMealInfo(at: currentTime), !isDismissed && !isDismissedToday() {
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
                        let key = "mealGuidance_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
                        UserDefaults.standard.set(true, forKey: key)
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
            .sheet(isPresented: $showingMealGuide) {
                MealTimingGuideModal()
            }
        }
    }

    // MARK: - Helper Methods

    private func isDismissedToday() -> Bool {
        let key = "mealGuidance_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }
}
