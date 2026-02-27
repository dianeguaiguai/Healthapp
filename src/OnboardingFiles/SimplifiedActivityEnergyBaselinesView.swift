import SwiftUI

// MARK: - Simplified Activity Energy Baselines View
/// Only asks for energy baselines for the top 3 selected high-energy activities
struct SimplifiedActivityEnergyBaselinesView: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @StateObject private var viewModel = SimplifiedActivityEnergyBaselinesViewModel()

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Progress Indicator
                VStack(spacing: 8) {
                    HStack {
                        Text("Step \(onboardingManager.currentStep) of \(OnboardingStep.allCases.count)")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        Spacer()
                    }

                    ProgressView(value: onboardingManager.progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                        .scaleEffect(x: 1, y: 0.5, anchor: .center)
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)

                ScrollView {
                    VStack(alignment: .leading, spacing: 32) {
                        // Header
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Fine-tune your top activities")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Help us understand your energy patterns for your most important activities. This will personalize your energy predictions.")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }

                        // Activity Cards (only for selected high-energy activities)
                        if viewModel.selectedActivities.isEmpty {
                            VStack(spacing: 16) {
                                HStack {
                                    Image(systemName: "info.circle.fill")
                                        .foregroundColor(.blue)
                                    Text("No high-energy activities selected. We'll use default settings.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(12)
                            }
                        } else {
                            VStack(spacing: 16) {
                                ForEach(viewModel.selectedActivities, id: \.self) { activity in
                                    SimplifiedActivityEnergyCard(
                                        activity: activity,
                                        baseline: viewModel.getBaseline(for: activity),
                                        onUpdate: { updated in
                                            viewModel.updateBaseline(for: activity, baseline: updated)
                                        }
                                    )
                                }
                            }
                        }

                        // Info Box
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.orange)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Why this matters")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)

                                Text("Your answers help us predict the best times for each activity type based on your unique fatigue patterns.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                }

                // Back and Continue Buttons
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 1)

                    HStack(spacing: 16) {
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            onboardingManager.previousStep()
                        }) {
                            HStack {
                                Image(systemName: "chevron.left")
                                Text("Back")
                            }
                            .font(.headline)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                        }

                        Button(action: {
                            viewModel.saveAndDismiss()
                            HapticManager.shared.notification(type: .success)
                            onboardingManager.nextStep()
                        }) {
                            HStack(spacing: 8) {
                                Text("Continue")
                                Image(systemName: "arrow.right.circle.fill")
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.primaryRed)
                                    .shadow(color: Color.primaryRed.opacity(0.3), radius: 8, x: 0, y: 4)
                            )
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                    .background(Color(UIColor.systemBackground))
                }
            }
        }
    }
}

// MARK: - Simplified Activity Energy Card
struct SimplifiedActivityEnergyCard: View {
    let activity: FocusBlockType
    let baseline: ActivityFatigueBaseline
    let onUpdate: (ActivityFatigueBaseline) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Activity Header
            HStack {
                Image(systemName: activity.icon)
                    .font(.title2)
                    .foregroundColor(activity.color)
                
                Text(activity.rawValue)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
            }

            // Question 1: Duration (simplified - only ask this)
            VStack(alignment: .leading, spacing: 12) {
                Text("How long can you typically do this before feeling tired?")
                    .font(.subheadline)
                    .fontWeight(.medium)

                VStack(spacing: 8) {
                    ForEach(getDurationOptions(for: activity), id: \.0) { option in
                        Button(action: {
                            var updated = baseline
                            updated.maxBlocksBeforeFatigue = option.0
                            onUpdate(updated)
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.1)
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text(option.2)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if baseline.maxBlocksBeforeFatigue == option.0 {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(activity.color)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(baseline.maxBlocksBeforeFatigue == option.0 ? activity.color.opacity(0.1) : Color(.systemGray6))
                            )
                            .foregroundColor(.primary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(
                                        baseline.maxBlocksBeforeFatigue == option.0 ? activity.color : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }

    func getDurationOptions(for activity: FocusBlockType) -> [(String, String, String)] {
        switch activity {
        case .deepWork, .learning:
            return [
                ("1-2", "30-60 min", "Short bursts"),
                ("3-4", "1-2 hours", "Moderate focus"),
                ("5+", "2+ hours", "Deep flow")
            ]
        case .creative, .admin:
            return [
                ("1-2", "45-90 min", "Quick sessions"),
                ("3-4", "1.5-3 hours", "Extended work"),
                ("5+", "3+ hours", "Marathon mode")
            ]
        case .meeting:
            return [
                ("1-2", "30-60 min", "Short meetings"),
                ("3-4", "1-2 hours", "Long discussions"),
                ("5+", "2+ hours", "All-day workshops")
            ]
        case .exercise:
            return [
                ("1-2", "20-45 min", "Quick workout"),
                ("3-4", "45-90 min", "Standard session"),
                ("5+", "90+ min", "Extended training")
            ]
        case .recovery:
            return [
                ("1-2", "10-30 min", "Brief rest"),
                ("3-4", "30-60 min", "Good break"),
                ("5+", "60+ min", "Deep recovery")
            ]
        default:
            return [
                ("1-2", "30-60 min", "Short sessions"),
                ("3-4", "1-2 hours", "Moderate"),
                ("5+", "2+ hours", "Extended")
            ]
        }
    }
}

// MARK: - ViewModel
@MainActor
class SimplifiedActivityEnergyBaselinesViewModel: ObservableObject {
    @Published var canSave = false

    private let userPreferencesManager = UserPreferencesManager.shared
    private var baselines: [String: ActivityFatigueBaseline] = [:]

    var selectedActivities: [FocusBlockType] {
        // Get the 3 selected high-energy activities
        let selectedIds = userPreferencesManager.highEnergyActivities
        return FocusBlockType.allCases.filter { activity in
            selectedIds.contains(activity.rawValue)
        }
    }

    init() {
        loadExistingBaselines()
    }

    func loadExistingBaselines() {
        for activity in selectedActivities {
            if let existingBaseline = userPreferencesManager.getActivityFatigueBaseline(activity.rawValue) {
                baselines[activity.rawValue] = existingBaseline
            } else {
                baselines[activity.rawValue] = ActivityFatigueBaseline(
                    activityId: activity.rawValue,
                    maxBlocksBeforeFatigue: "3-4",
                    customAnswer: ""
                )
            }
        }
        updateCanSave()
    }

    func getBaseline(for activity: FocusBlockType) -> ActivityFatigueBaseline {
        return baselines[activity.rawValue] ?? ActivityFatigueBaseline(
            activityId: activity.rawValue,
            maxBlocksBeforeFatigue: "3-4",
            customAnswer: ""
        )
    }

    func updateBaseline(for activity: FocusBlockType, baseline: ActivityFatigueBaseline) {
        baselines[activity.rawValue] = baseline
        userPreferencesManager.saveActivityFatigueBaseline(
            activityId: activity.rawValue,
            baseline: baseline
        )
        updateCanSave()
    }

    private func updateCanSave() {
        // Only require duration selection (simplified)
        canSave = selectedActivities.allSatisfy { activity in
            let baseline = baselines[activity.rawValue] ?? ActivityFatigueBaseline(activityId: activity.rawValue)
            return !baseline.maxBlocksBeforeFatigue.isEmpty
        }
    }

    func saveAndDismiss() {
        for (activityId, baseline) in baselines {
            userPreferencesManager.saveActivityFatigueBaseline(
                activityId: activityId,
                baseline: baseline
            )
        }
    }
}

