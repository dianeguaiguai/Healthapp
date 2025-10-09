import Foundation
import SwiftUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var prefs = UserPreferencesManager.shared
    @ObservedObject private var goalManager = GoalManager.shared
    @State private var name: String
    @State private var wakeTime: Date
    @State private var sleepTime: Date
    @State private var selectedGoals: Set<UserGoal>
    @ObservedObject private var healthKitManager = HealthKitManager.shared

    init() {
        let preferences = UserPreferencesManager.shared
        let goals = GoalManager.shared
        _name = State(initialValue: preferences.userName)
        _wakeTime = State(initialValue: preferences.wakeTime)
        _sleepTime = State(initialValue: preferences.sleepTime)
        _selectedGoals = State(initialValue: goals.selectedGoals)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Name Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Name")
                            .font(.headline)

                        TextField("Enter your name", text: $name)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                    .padding(.horizontal, 24)

                    // Sleep Schedule Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sleep Schedule")
                            .font(.headline)

                        // HealthKit Override Indicator
                        if healthKitManager.hasTodaysWakeTime {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("HealthKit Active")
                                        .font(.caption).bold()
                                        .foregroundColor(.blue)
                                    Text("Detected wake: \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!)). Manual setting used as fallback.")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(8)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                        }

                        HStack {
                            Label(
                                healthKitManager.hasTodaysWakeTime ? "Wake Time (Fallback)" : "Wake Time",
                                systemImage: "sun.max.fill"
                            )
                            .foregroundColor(.orange)
                            Spacer()
                            DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        HStack {
                            Label(
                                healthKitManager.hasTodaysWakeTime ? "Sleep Time (Fallback)" : "Sleep Time",
                                systemImage: "moon.fill"
                            )
                            .foregroundColor(.blue)
                            Spacer()
                            DatePicker("", selection: $sleepTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                    .padding(.horizontal, 24)

                    // Goals Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Your Goals")
                            .font(.headline)

                        VStack(spacing: 12) {
                            ForEach(UserGoal.allCases, id: \.self) { goal in
                                Button(action: {
                                    if selectedGoals.contains(goal) {
                                        selectedGoals.remove(goal)
                                    } else if selectedGoals.count < 4 {
                                        selectedGoals.insert(goal)
                                    } else {
                                        HapticManager.shared.notification(type: .warning)
                                    }
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    HStack(spacing: 12) {
                                        Image(systemName: goal.icon)
                                            .font(.title3)
                                            .foregroundColor(selectedGoals.contains(goal) ? .white : goal.color)
                                            .frame(width: 32)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(goal.rawValue)
                                                .font(.headline)
                                                .foregroundColor(selectedGoals.contains(goal) ? .white : .primary)

                                            Text(goal.whatItMeans)
                                                .font(.caption)
                                                .foregroundColor(selectedGoals.contains(goal) ? .white.opacity(0.9) : .secondary)
                                        }

                                        Spacer()

                                        if selectedGoals.contains(goal) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.title3)
                                                .foregroundColor(.white)
                                        }
                                    }
                                    .padding()
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(selectedGoals.contains(goal) ? goal.color : Color(.systemGray6))
                                    )
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 24)
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveProfile()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func saveProfile() {
        prefs.userName = name
        prefs.wakeTime = wakeTime
        prefs.sleepTime = sleepTime

        // Update goals via GoalManager
        // Remove deselected goals
        for goal in goalManager.selectedGoals {
            if !selectedGoals.contains(goal) {
                goalManager.deselectGoal(goal)
            }
        }

        // Add newly selected goals
        for goal in selectedGoals {
            if !goalManager.selectedGoals.contains(goal) {
                goalManager.selectGoal(goal)
            }
        }

        HapticManager.shared.notification(type: .success)
    }
}
