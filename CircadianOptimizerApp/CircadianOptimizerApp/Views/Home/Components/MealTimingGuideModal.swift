import Foundation
import SwiftUI

struct MealTimingGuideModal: View {
    @Environment(\.dismiss) var dismiss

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
                            time: "7:30 AM - 8:30 AM",
                            title: "Substantial Breakfast",
                            calories: "30-40% of daily calories",
                            description: "Peak digestive fire - largest meal",
                            tcmPhase: "Stomach Time (7-9 AM)",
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
                            time: "12:00 PM - 1:00 PM",
                            title: "Moderate Lunch",
                            calories: "20-30% of daily calories",
                            description: "Social connection optimal",
                            tcmPhase: "Heart Time (11 AM-1 PM)",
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
                            time: "6:30 PM - 7:30 PM",
                            title: "Light Dinner",
                            calories: "20-25% of daily calories",
                            description: "Early evening transition - lightest meal",
                            tcmPhase: "Kidney Time (5-7 PM)",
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
}
