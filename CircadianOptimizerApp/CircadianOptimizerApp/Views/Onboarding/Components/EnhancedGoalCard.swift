import SwiftUI

// MARK: - Enhanced Goal Card
/// Detailed goal card for goal selection with comprehensive information
struct EnhancedGoalCard: View {
    let goal: UserGoal
    let isSelected: Bool
    let action: () -> Void

    @State private var showDetails = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 16) {
                // Header with icon and title
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(isSelected ? goal.color : goal.color.opacity(0.2))
                            .frame(width: 48, height: 48)

                        Image(systemName: goal.icon)
                            .font(.title3)
                            .foregroundColor(isSelected ? .white : goal.color)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.rawValue)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)

                        Text(goal.whatItMeans)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    // Selection indicator
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundColor(isSelected ? goal.color : .gray.opacity(0.3))
                }

                Divider()

                // How We Help section
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "lightbulb.fill")
                            .font(.caption)
                            .foregroundColor(.orange)

                        Text("How We Help")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)
                    }

                    ForEach(goal.howWeHelp.prefix(2), id: \.self) { help in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Text(help)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }
                    }

                    if goal.howWeHelp.count > 2 {
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            showDetails = true
                        }) {
                            Text("See all benefits →")
                                .font(.caption)
                                .foregroundColor(goal.color)
                        }
                    }
                }

                // Expected Outcomes section
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.caption)
                            .foregroundColor(.emeraldGreen)

                        Text("Expected Outcomes")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)
                    }

                    ForEach(goal.expectedOutcomes.prefix(2), id: \.self) { outcome in
                        HStack(alignment: .top, spacing: 6) {
                            Text("✓")
                                .font(.caption)
                                .foregroundColor(.emeraldGreen)

                            Text(outcome)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? goal.color.opacity(0.05) : Color(.systemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? goal.color : Color.gray.opacity(0.2), lineWidth: isSelected ? 2 : 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .sheet(isPresented: $showDetails) {
            GoalDetailSheet(goal: goal)
        }
    }
}

// MARK: - Goal Detail Sheet

struct GoalDetailSheet: View {
    @Environment(\.dismiss) var dismiss
    let goal: UserGoal

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(goal.color.opacity(0.2))
                                .frame(width: 64, height: 64)

                            Image(systemName: goal.icon)
                                .font(.largeTitle)
                                .foregroundColor(goal.color)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(goal.rawValue)
                                .font(.title2)
                                .fontWeight(.bold)

                            Text(goal.whatItMeans)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()

                    // How We Help
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.orange)
                            Text("How We Help")
                                .font(.headline)
                        }

                        ForEach(goal.howWeHelp, id: \.self) { help in
                            HStack(alignment: .top, spacing: 12) {
                                Text("•")
                                    .font(.subheadline)
                                    .foregroundColor(goal.color)

                                Text(help)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // What You'll See
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.bar.fill")
                                .foregroundColor(.blue)
                            Text("What You'll See")
                                .font(.headline)
                        }

                        ForEach(goal.measurableMetrics, id: \.self) { metric in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(goal.color)

                                Text(metric)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Expected Outcomes
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .foregroundColor(.emeraldGreen)
                            Text("Expected Outcomes")
                                .font(.headline)
                        }

                        ForEach(goal.expectedOutcomes, id: \.self) { outcome in
                            HStack(alignment: .top, spacing: 12) {
                                Text("✓")
                                    .font(.subheadline)
                                    .fontWeight(.bold)
                                    .foregroundColor(.emeraldGreen)

                                Text(outcome)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Baseline Info
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Image(systemName: "flag.fill")
                                .foregroundColor(.purple)
                            Text("Getting Started")
                                .font(.headline)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("To track your progress:")
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            HStack(alignment: .top, spacing: 12) {
                                Text("1.")
                                    .font(.subheadline)
                                    .foregroundColor(goal.color)

                                Text("Complete at least 5 focus blocks with feedback")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }

                            HStack(alignment: .top, spacing: 12) {
                                Text("2.")
                                    .font(.subheadline)
                                    .foregroundColor(goal.color)

                                Text("We'll establish your baseline metrics")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }

                            HStack(alignment: .top, spacing: 12) {
                                Text("3.")
                                    .font(.subheadline)
                                    .foregroundColor(goal.color)

                                Text("Track your improvement over time")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding()
                    .background(goal.color.opacity(0.1))
                    .cornerRadius(12)
                }
                .padding()
            }
            .navigationTitle("Goal Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Previews

struct EnhancedGoalCard_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 16) {
            EnhancedGoalCard(
                goal: .energyOptimization,
                isSelected: true,
                action: {}
            )

            EnhancedGoalCard(
                goal: .peakPerformance,
                isSelected: false,
                action: {}
            )
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
