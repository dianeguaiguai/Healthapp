import SwiftUI

// MARK: - Evening Reflection Card Component
struct EveningReflectionCard: View {
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @ObservedObject var streakManager = StreakManager.shared
    @State private var energyRating: Int? = nil
    @State private var accomplishedGoal: Bool? = nil
    @State private var tomorrowFocus: String = ""
    @State private var hasSubmitted: Bool = false
    @State private var isDismissed: Bool = false

    var body: some View {
        if !isDismissed {
            VStack(alignment: .leading, spacing: 20) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Evening Reflection")
                        .font(.title2.bold())
                        .foregroundColor(.primary)

                    Text("How was your day?")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 32))
                    .foregroundColor(.purple)

                // Dismiss button (only show if not submitted)
                if !hasSubmitted {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        let key = "eveningReflection_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
                        UserDefaults.standard.set(true, forKey: key)
                        isDismissed = true
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }

            Divider()

            if !hasSubmitted {
                // Question 1: Energy Rating
                VStack(alignment: .leading, spacing: 12) {
                    Text("How was your energy today?")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    HStack(spacing: 12) {
                        ForEach(1...5, id: \.self) { rating in
                            Button(action: {
                                energyRating = rating
                                HapticManager.shared.impact(style: .light)
                            }) {
                                VStack(spacing: 4) {
                                    Text(getEnergyEmoji(rating))
                                        .font(.title2)

                                    Text("\(rating)")
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(energyRating == rating ? Color.purple.opacity(0.2) : Color.gray.opacity(0.1))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(energyRating == rating ? Color.purple : Color.clear, lineWidth: 2)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Divider()

                // Question 2: Goal Accomplishment
                VStack(alignment: .leading, spacing: 12) {
                    Text("Did you accomplish your top priority?")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    HStack(spacing: 12) {
                        Button(action: {
                            accomplishedGoal = true
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                Image(systemName: accomplishedGoal == true ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                Text("Yes")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(accomplishedGoal == true ? .emeraldGreen : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(accomplishedGoal == true ? Color.emeraldGreen.opacity(0.15) : Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)

                        Button(action: {
                            accomplishedGoal = false
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                Image(systemName: accomplishedGoal == false ? "xmark.circle.fill" : "circle")
                                    .font(.title3)
                                Text("Not yet")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(accomplishedGoal == false ? .orange : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(accomplishedGoal == false ? Color.orange.opacity(0.15) : Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                // Question 3: Tomorrow's Focus (Optional)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tomorrow's focus: (optional)")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    TextField("What's your top priority tomorrow?", text: $tomorrowFocus)
                        .textFieldStyle(.plain)
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(10)
                }

                Divider()

                // Submit Button
                Button(action: {
                    submitReflection()
                }) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Complete Reflection")
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.purple, Color.purple.opacity(0.8)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(12)
                    .opacity(canSubmit() ? 1.0 : 0.5)
                }
                .disabled(!canSubmit())
            } else {
                // Submitted State
                VStack(spacing: 16) {
                    // Streak Status
                    HStack(spacing: 12) {
                        Text(streakManager.getStreakEmoji())
                            .font(.system(size: 40))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(streakManager.getStreakMessage())
                                .font(.headline)
                                .foregroundColor(.primary)

                            Text(getMotivationalMessage())
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.purple.opacity(0.1))
                    )

                    // Daily Progress
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Today's Progress")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            Text("\(getTodayCompletedBlocks()) focus blocks completed")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        // Simple progress indicator
                        Text("\(getTodayCompletedBlocks())")
                            .font(.title.bold())
                            .foregroundColor(.purple)
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.gray.opacity(0.1))
                    )

                    // Thank you message
                    Text("Great job today! See you tomorrow 🌅")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.purple.opacity(0.1),
                            Color.blue.opacity(0.05)
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.purple.opacity(0.3), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
        .onAppear {
            loadTodayReflection()
        }
        }
    }

    // MARK: - Helper Methods

    private func getEnergyEmoji(_ rating: Int) -> String {
        return EnergyHelpers.getEnergyEmoji(for: rating)
    }

    private func canSubmit() -> Bool {
        energyRating != nil && accomplishedGoal != nil
    }

    private func submitReflection() {
        guard canSubmit() else { return }

        // Save reflection to UserDefaults
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        UserDefaults.standard.set(energyRating, forKey: "reflection_energy_\(dateKey)")
        UserDefaults.standard.set(accomplishedGoal, forKey: "reflection_goal_\(dateKey)")
        UserDefaults.standard.set(tomorrowFocus, forKey: "reflection_tomorrow_\(dateKey)")
        UserDefaults.standard.set(true, forKey: "reflection_submitted_\(dateKey)")

        // Record activity for streak
        StreakManager.shared.recordActivity()

        HapticManager.shared.notification(type: .success)
        withAnimation {
            hasSubmitted = true
        }
    }

    private func loadTodayReflection() {
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        let submitted = UserDefaults.standard.bool(forKey: "reflection_submitted_\(dateKey)")
        let dismissed = UserDefaults.standard.bool(forKey: "eveningReflection_dismissed_\(dateKey)")

        if dismissed {
            isDismissed = true
        } else if submitted {
            hasSubmitted = true
            energyRating = UserDefaults.standard.integer(forKey: "reflection_energy_\(dateKey)")
            accomplishedGoal = UserDefaults.standard.bool(forKey: "reflection_goal_\(dateKey)")
            tomorrowFocus = UserDefaults.standard.string(forKey: "reflection_tomorrow_\(dateKey)") ?? ""
        }
    }

    private func getMotivationalMessage() -> String {
        if accomplishedGoal == true {
            return "You crushed it today! Keep up the momentum 💪"
        } else {
            return "Tomorrow is a new opportunity! You've got this 🌟"
        }
    }

    private func getTodayCompletedBlocks() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return focusBlockManager.focusBlocks.filter { block in
            let blockDay = calendar.startOfDay(for: block.startTime)
            return blockDay == today && block.reportedEnergyLevel != nil
        }.count
    }
}

// MARK: - Preview
struct EveningReflectionCard_Previews: PreviewProvider {
    static var previews: some View {
        EveningReflectionCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
