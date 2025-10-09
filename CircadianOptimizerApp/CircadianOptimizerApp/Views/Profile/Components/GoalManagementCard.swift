import SwiftUI

// MARK: - Goal Management Card
/// Full implementation with progress tracking and baseline management
struct GoalManagementCard: View {
    @ObservedObject private var goalManager = GoalManager.shared
    @State private var showingGoalSelection = false
    @State private var showingWeeklyProgress = false

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(.primaryRed)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Your Goals")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text(goalManager.selectedGoals.isEmpty ? "Set your objectives" : "\(goalManager.selectedGoals.count) active goal\(goalManager.selectedGoals.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // Manage Goals button
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showingGoalSelection = true
                    }) {
                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                            .font(.caption)
                    }
                }

                // Current Goals Display
                if goalManager.selectedGoals.isEmpty {
                    // No goals set
                    VStack(spacing: 12) {
                        Image(systemName: "target")
                            .font(.system(size: 40))
                            .foregroundColor(.gray.opacity(0.5))

                        Text("No Goals Set")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)

                        Text("Tap to select goals and track your progress")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    // Show goals with progress
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(goalManager.selectedGoals).sorted(by: { $0.rawValue < $1.rawValue }), id: \.self) { goal in
                            GoalProgressRow(goal: goal)
                        }
                    }

                    // View Progress Button
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        showingWeeklyProgress = true
                    }) {
                        HStack {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .font(.subheadline)

                            Text("View Detailed Progress")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .foregroundColor(.primaryRed)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(10)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingGoalSelection) {
            GoalSelectionModal()
        }
        .sheet(isPresented: $showingWeeklyProgress) {
            WeeklyGoalProgressView()
        }
    }
}

// MARK: - Goal Progress Row

struct GoalProgressRow: View {
    let goal: UserGoal
    @ObservedObject private var goalManager = GoalManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                // Icon
                Image(systemName: goal.icon)
                    .foregroundColor(goal.color)
                    .font(.caption)
                    .frame(width: 20)

                // Goal name
                Text(goal.rawValue)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Spacer()

                // Progress percentage or baseline status
                if let progress = goalManager.goalProgresses[goal] {
                    if progress.baselineEstablished {
                        Text("\(progress.calculateProgressPercentage())%")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(goal.color)
                    } else {
                        let baselineProgress = goalManager.getBaselineProgress(for: goal)
                        Text("\(baselineProgress.current)/\(baselineProgress.required)")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                    }
                }
            }

            // Progress bar or baseline progress
            if let progress = goalManager.goalProgresses[goal] {
                if progress.baselineEstablished {
                    // Progress bar
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.gray.opacity(0.2))
                                .frame(height: 6)
                                .cornerRadius(3)

                            Rectangle()
                                .fill(goal.color)
                                .frame(width: geometry.size.width * CGFloat(progress.calculateProgressPercentage()) / 100.0, height: 6)
                                .cornerRadius(3)
                        }
                    }
                    .frame(height: 6)

                    // Status message
                    Text(progress.getProgressStatus())
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    // Baseline progress
                    let baselineProgress = goalManager.getBaselineProgress(for: goal)

                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.gray.opacity(0.2))
                                .frame(height: 6)
                                .cornerRadius(3)

                            Rectangle()
                                .fill(goal.color)
                                .frame(width: geometry.size.width * CGFloat(baselineProgress.current) / CGFloat(baselineProgress.required), height: 6)
                                .cornerRadius(3)
                        }
                    }
                    .frame(height: 6)

                    Text("Establishing baseline... Complete \(baselineProgress.required - baselineProgress.current) more focus block\(baselineProgress.required - baselineProgress.current == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Goal Selection Modal

struct GoalSelectionModal: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var goalManager = GoalManager.shared
    @State private var selectedGoals: Set<UserGoal> = []

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Introduction
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                                .font(.caption)

                            Text("Select 1-4 goals to track. Each goal helps you optimize different aspects of your energy.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }

                    // Goal count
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

                    // Goals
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
                                        HapticManager.shared.notification(type: .warning)
                                    }
                                }
                            )
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Manage Goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        // Update goal manager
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
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .onAppear {
            selectedGoals = goalManager.selectedGoals
        }
    }
}