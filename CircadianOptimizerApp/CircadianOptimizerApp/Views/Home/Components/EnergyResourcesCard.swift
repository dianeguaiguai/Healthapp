import Foundation
import SwiftUI

struct EnergyResourcesCard: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @State private var showingFullClock = false
    @State private var showingMealGuide = false

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Text("Energy Resources")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Spacer()

                    Image(systemName: "book.circle.fill")
                        .font(.title3)
                        .foregroundColor(.primaryRed.opacity(0.6))
                }

                Divider()

                // Button: View Full Energy Clock
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    showingFullClock = true
                }) {
                    HStack {
                        Image(systemName: "clock.circle.fill")
                            .font(.title3)
                            .foregroundColor(.primaryRed)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("24-Hour Energy Clock")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            Text("View complete TCM organ clock")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.4))
                    }
                    .padding(.vertical, 8)
                }

                Divider()

                // Button: Meal Timing Guide
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    showingMealGuide = true
                }) {
                    HStack {
                        Image(systemName: "fork.knife.circle.fill")
                            .font(.title3)
                            .foregroundColor(.orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Meal Timing Guide")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)

                            Text("Optimal eating windows & portions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary.opacity(0.4))
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingFullClock) {
            NavigationView {
                ScrollView {
                    VStack(spacing: 24) {
                        TCMEnergyClock(
                            currentTime: currentTime,
                            locationManager: locationManager,
                            focusBlockManager: focusBlockManager,
                            energyDisplayMode: energyDisplayMode,
                            autoSelectCurrentHour: true // Auto-select current hour when navigating from Learn More
                        )
                        .padding(.top, 20)
                    }
                    .padding(.bottom, 40)
                }
                .navigationTitle("TCM Energy Clock")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingFullClock = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
        .sheet(isPresented: $showingMealGuide) {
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
                            showingMealGuide = false
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
    }
}
