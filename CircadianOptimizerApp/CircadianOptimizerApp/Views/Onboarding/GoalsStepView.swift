import Foundation
import SwiftUI

// MARK: - Goals Step View
struct GoalsStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var selectedGoals: Set<String> = []

    let goals = [
        ("bed.double.fill", "Better Sleep", "sleep"),
        ("brain.head.profile", "Mental Clarity", "clarity"),
        ("figure.run", "Peak Performance", "performance"),
        ("heart.circle", "Stress Management", "stress")
    ]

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
                            ForEach(goals, id: \.2) { icon, title, id in
                                GoalCard(
                                    icon: icon,
                                    title: title,
                                    isSelected: selectedGoals.contains(id),
                                    action: {
                                        HapticManager.shared.impact(style: .light)
                                        if selectedGoals.contains(id) {
                                            selectedGoals.remove(id)
                                        } else {
                                            selectedGoals.insert(id)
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

            // Continue Button
            VStack {
                Button(action: {
                    HapticManager.shared.notification(type: .success)
                    // Save user goals
                    UserDefaults.standard.set(Array(selectedGoals), forKey: "userGoals")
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
                .padding(.vertical, 20)
            }
            .background(Color(UIColor.systemBackground))
        }
    }
}