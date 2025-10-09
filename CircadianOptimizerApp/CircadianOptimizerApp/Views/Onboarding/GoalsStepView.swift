import Foundation
import SwiftUI

// MARK: - Goals Step View
struct GoalsStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var selectedGoals: Set<UserGoal> = []
    @ObservedObject private var goalManager = GoalManager.shared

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

                    Text("Select 1-4 goals to track your progress")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                // Goal count indicator
                HStack(spacing: 8) {
                    Image(systemName: selectedGoals.isEmpty ? "circle" : "checkmark.circle.fill")
                        .foregroundColor(selectedGoals.isEmpty ? .gray : .emeraldGreen)
                        .font(.caption)

                    Text("\(selectedGoals.count) of 4 goals selected")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()

                    if !selectedGoals.isEmpty {
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            selectedGoals.removeAll()
                        }) {
                            Text("Clear All")
                                .font(.caption)
                                .foregroundColor(.primaryRed)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 16) {
                    // Introduction
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                                .font(.caption)

                            Text("These goals are energy-focused and aligned with how the app helps you optimize your day")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }

                    // Goals Selection
                    VStack(spacing: 16) {
                        ForEach(UserGoal.allCases) { goal in
                            EnhancedGoalCard(
                                goal: goal,
                                isSelected: selectedGoals.contains(goal),
                                action: {
                                    HapticManager.shared.impact(style: .light)
                                    if selectedGoals.contains(goal) {
                                        selectedGoals.remove(goal)
                                    } else if selectedGoals.count < 4 {
                                        selectedGoals.insert(goal)
                                    } else {
                                        // Max 4 goals - show feedback
                                        HapticManager.shared.notification(type: .warning)
                                    }
                                }
                            )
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
                        // Save user goals to GoalManager
                        for goal in selectedGoals {
                            goalManager.selectGoal(goal)
                        }
                        onNext()
                    }) {
                        HStack {
                            Text("Continue")
                                .font(.headline)

                            if !selectedGoals.isEmpty {
                                Text("(\(selectedGoals.count))")
                                    .font(.caption)
                                    .opacity(0.8)
                            }
                        }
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
            selectedGoals = goalManager.selectedGoals
        }
    }
}