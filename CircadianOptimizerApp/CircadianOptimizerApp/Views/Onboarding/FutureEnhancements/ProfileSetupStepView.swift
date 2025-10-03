import Foundation
import SwiftUI

// MARK: - Profile Setup Step View
struct ProfileSetupStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var name = ""
    @State private var wakeTime = Date()
    @State private var sleepTime = Date()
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
                    Text("Personalize")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Tell us about your routine")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 24) {
                    // Name Input
                    CardView {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your Name")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            TextField("Enter your name", text: $name)
                                .font(.headline)
                        }
                    }

                    // Sleep Schedule
                    CardView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Sleep Schedule")
                                .font(.headline)

                            VStack(spacing: 12) {
                                HStack {
                                    Label("Wake Time", systemImage: "sunrise.fill")
                                        .foregroundColor(.orange)
                                    Spacer()
                                    DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                }

                                Divider()

                                HStack {
                                    Label("Sleep Time", systemImage: "moon.fill")
                                        .foregroundColor(.indigo)
                                    Spacer()
                                    DatePicker("", selection: $sleepTime, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                }
                            }
                        }
                    }

                    // Goals Selection
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Goals")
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

            // Complete Setup Button
            VStack {
                Button(action: {
                    HapticManager.shared.notification(type: .success)
                    // Save user preferences
                    UserDefaults.standard.set(name, forKey: "userName")
                    UserDefaults.standard.set(wakeTime, forKey: "wakeTime")
                    UserDefaults.standard.set(sleepTime, forKey: "sleepTime")
                    UserDefaults.standard.set(Array(selectedGoals), forKey: "userGoals")
                    onNext()
                }) {
                    Text("Complete Setup")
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