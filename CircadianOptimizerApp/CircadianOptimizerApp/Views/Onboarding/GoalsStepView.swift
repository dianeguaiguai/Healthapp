import Foundation
import SwiftUI

// MARK: - Goals Step View
struct GoalsStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var selectedGoals: Set<ProductivityGoal> = []
    @ObservedObject private var prefs = UserPreferencesManager.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()

                    Button("Skip") {
                        HapticManager.shared.impact(style: .light)
                        onNext()
                    }
                    .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Goals")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("What do you want to achieve?")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 24) {
                    // Goals Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Select your primary goals")
                            .font(.headline)
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ForEach(ProductivityGoal.allCases, id: \.self) { goal in
                                GoalCard(
                                    icon: goal.icon,
                                    title: goal.rawValue,
                                    isSelected: selectedGoals.contains(goal),
                                    action: {
                                        HapticManager.shared.impact(style: .light)
                                        if selectedGoals.contains(goal) {
                                            selectedGoals.remove(goal)
                                        } else {
                                            selectedGoals.insert(goal)
                                        }
                                    }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 100)
            }

            // Continue Button - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                VStack {
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        // Save user goals to UserPreferencesManager
                        prefs.selectedGoals = selectedGoals
                        onNext()
                    }) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(Color.primaryRed)
                            .cornerRadius(14)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                }
                .background(Color(UIColor.systemBackground))
            }
        }
        .onAppear {
            // Load existing goals if user is editing
            selectedGoals = prefs.selectedGoals
        }
    }
}