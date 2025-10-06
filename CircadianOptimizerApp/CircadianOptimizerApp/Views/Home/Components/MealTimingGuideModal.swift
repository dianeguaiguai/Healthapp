import Foundation
import SwiftUI

struct MealTimingGuideModal: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var mealTimingManager = MealTimingManager.shared

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("TCM Meal Timing Guide")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Text("Optimize your energy by eating at the right times")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    // Meal Cards
                    VStack(spacing: 16) {
                        MealTimingDetailCard(
                            time: getPersonalizedBreakfastTime(),
                            title: "Substantial Breakfast",
                            calories: "30-40% of daily calories",
                            description: "Peak digestive fire - largest meal",
                            tcmPhase: "1 hour after waking",
                            icon: "sun.and.horizon.fill",
                            color: .orange,
                            recommendations: [
                                "Protein-rich foods for sustained energy",
                                "Complex carbohydrates for fuel",
                                "Warm, cooked foods preferred",
                                "Take time to eat mindfully"
                            ]
                        )

                        MealTimingDetailCard(
                            time: getPersonalizedLunchTime(),
                            title: "Moderate Lunch",
                            calories: "20-30% of daily calories",
                            description: "Social connection optimal",
                            tcmPhase: "4.5 hours after breakfast",
                            icon: "heart.fill",
                            color: .red,
                            recommendations: [
                                "Balanced meal with vegetables",
                                "Lighter than breakfast",
                                "Good time for social meals",
                                "Avoid heavy, greasy foods"
                            ]
                        )

                        MealTimingDetailCard(
                            time: getPersonalizedDinnerTime(),
                            title: "Light Dinner",
                            calories: "20-25% of daily calories",
                            description: "Early evening transition - lightest meal",
                            tcmPhase: "4 hours before sleep",
                            icon: "moon.fill",
                            color: .blue,
                            recommendations: [
                                "Lightest meal of the day",
                                "Eat at least 3 hours before bed",
                                "Easily digestible foods",
                                "Avoid cold or raw foods"
                            ]
                        )
                    }
                    .padding(.horizontal, 24)

                    // General Tips
                    VStack(alignment: .leading, spacing: 12) {
                        Text("General Tips")
                            .font(.headline)
                            .foregroundColor(.primary)

                        VStack(alignment: .leading, spacing: 8) {
                            TipRow(icon: "clock.fill", text: "Front-load your calories earlier in the day")
                            TipRow(icon: "flame.fill", text: "Digestive fire is strongest in the morning")
                            TipRow(icon: "moon.zzz.fill", text: "Light dinner improves sleep quality")
                            TipRow(icon: "heart.fill", text: "Consistent meal timing optimizes energy")
                        }
                    }
                    .padding(20)
                    .background(Color.primaryRed.opacity(0.05))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }
    
    // MARK: - Helper Functions
    
    private func getPersonalizedBreakfastTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let calendar = Calendar.current
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.breakfastHoursAfterWake), to: wakeTime) ?? wakeTime
        let breakfastEnd = calendar.date(byAdding: .hour, value: 1, to: breakfastStart) ?? breakfastStart
        
        return FormattingHelpers.formatTimeRange(start: breakfastStart, end: breakfastEnd)
    }
    
    private func getPersonalizedLunchTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let calendar = Calendar.current
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.breakfastHoursAfterWake), to: wakeTime) ?? wakeTime
        
        // Lunch: 4.5 hours after breakfast
        let lunchStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.lunchHoursAfterBreakfast), to: breakfastStart) ?? breakfastStart
        let lunchEnd = calendar.date(byAdding: .hour, value: 1, to: lunchStart) ?? lunchStart
        
        return FormattingHelpers.formatTimeRange(start: lunchStart, end: lunchEnd)
    }
    
    private func getPersonalizedDinnerTime() -> String {
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let calendar = Calendar.current
        
        // Dinner: 4 hours before sleep time
        let dinnerEnd = calendar.date(byAdding: .hour, value: -Int(MealTimingManager.dinnerHoursBeforeSleep), to: sleepTime) ?? sleepTime
        let dinnerStart = calendar.date(byAdding: .hour, value: -1, to: dinnerEnd) ?? dinnerEnd
        
        return FormattingHelpers.formatTimeRange(start: dinnerStart, end: dinnerEnd)
    }
    
}
