import SwiftUI

// MARK: - Activity Energy Baselines Step View
struct ActivityEnergyOnboardingView: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @StateObject private var viewModel = ActivityEnergyOnboardingViewModel()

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
                        Text("Step \(onboardingManager.currentStep) of 18")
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
                            Text("Fine-tune your energy patterns")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Help us understand your unique focus patterns for each activity type. This will personalize your energy predictions.")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }

                        // Activity Cards
                        VStack(spacing: 16) {
                            ForEach(FocusBlockType.userSelectableTypes, id: \.self) { activity in
                                ActivityEnergyCard(
                                    activity: activity,
                                    baseline: viewModel.getBaseline(for: activity),
                                    onUpdate: { updated in
                                        viewModel.updateBaseline(for: activity, baseline: updated)
                                    }
                                )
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

                                Text("Everyone has different energy patterns. Your answers help us predict the best times for each activity type based on your unique fatigue patterns.")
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

                // Back and Continue Buttons - Fixed layout with proper safe area handling
                VStack(spacing: 0) {
                    // Divider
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
                                    .fill(
                                        viewModel.canSave ?
                                            Color.primaryRed :
                                            Color.gray
                                    )
                                    .shadow(color: viewModel.canSave ? Color.primaryRed.opacity(0.3) : .clear, radius: 8, x: 0, y: 4)
                            )
                        }
                        .disabled(!viewModel.canSave)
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

// MARK: - Activity Card Component
struct ActivityEnergyCard: View {
    let activity: FocusBlockType
    @State var baseline: ActivityFatigueBaseline
    let onUpdate: (ActivityFatigueBaseline) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(activity.color.opacity(0.1))
                        .frame(width: 50, height: 50)

                    Image(systemName: activity.icon)
                        .font(.title3)
                        .foregroundColor(activity.color)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(activity.displayName)
                        .font(.headline)
                        .fontWeight(.semibold)

                    Text(activity.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            // Question 1: Fatigue Capacity
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("How long can you focus on \(activity.displayName.lowercased()) without a break?")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text("Before you feel mentally drained and need to rest")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .italic()
                }

                let durationOptions = getDurationOptions(for: activity)

                HStack(spacing: 8) {
                    ForEach(durationOptions, id: \.0) { option in
                        Button(action: {
                            baseline.maxBlocksBeforeFatigue = option.0
                            onUpdate(baseline)
                            HapticManager.shared.impact(style: .light)
                        }) {
                            VStack(spacing: 4) {
                                Text(option.1)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)

                                Text(option.2)
                                    .font(.caption2)
                                    .opacity(0.8)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(baseline.maxBlocksBeforeFatigue == option.0 ? activity.color : Color(.systemGray6))
                            )
                            .foregroundColor(baseline.maxBlocksBeforeFatigue == option.0 ? .white : .primary)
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

            // Divider
            Rectangle()
                .fill(Color.gray.opacity(0.2))
                .frame(height: 1)

            // Question 2: Activity-Specific
            VStack(alignment: .leading, spacing: 12) {
                Text(activitySpecificQuestion)
                    .font(.subheadline)
                    .fontWeight(.medium)

                VStack(spacing: 8) {
                    ForEach(activitySpecificOptions, id: \.self) { option in
                        Button(action: {
                            baseline.customAnswer = option
                            onUpdate(baseline)
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                Text(option)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Spacer()
                                if baseline.customAnswer == option {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(activity.color)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(baseline.customAnswer == option ? activity.color.opacity(0.1) : Color(.systemGray6))
                            )
                            .foregroundColor(.primary)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(
                                        baseline.customAnswer == option ? activity.color : Color.clear,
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

    // MARK: - Duration Options
    func getDurationOptions(for activity: FocusBlockType) -> [(String, String, String)] {
        switch activity {
        case .deepWork, .learning:
            // More mentally demanding activities
            return [
                ("1-2", "30-60 min", "Short bursts"),
                ("3-4", "1-2 hours", "Moderate focus"),
                ("5+", "2+ hours", "Deep flow")
            ]
        case .creative, .admin:
            // Variable intensity activities
            return [
                ("1-2", "45-90 min", "Quick sessions"),
                ("3-4", "1.5-3 hours", "Extended work"),
                ("5+", "3+ hours", "Marathon mode")
            ]
        case .meeting:
            // Different energy pattern
            return [
                ("1-2", "30-60 min", "Short meetings"),
                ("3-4", "1-2 hours", "Long discussions"),
                ("5+", "2+ hours", "All-day workshops")
            ]
        case .exercise:
            // Physical activity
            return [
                ("1-2", "20-45 min", "Quick workout"),
                ("3-4", "45-90 min", "Standard session"),
                ("5+", "90+ min", "Extended training")
            ]
        case .recovery:
            // Rest activity
            return [
                ("1-2", "10-30 min", "Brief rest"),
                ("3-4", "30-60 min", "Good break"),
                ("5+", "60+ min", "Deep recovery")
            ]
        }
    }

    // MARK: - Activity-Specific Questions
    var activitySpecificQuestion: String {
        switch activity {
        case .deepWork:
            return "How do you feel after intense problem-solving?"
        case .creative:
            return "Does switching between creative tasks help your focus?"
        case .admin:
            return "How does routine administrative work affect you?"
        case .learning:
            return "How tiring is learning compared to your other work?"
        case .meeting:
            return "What drains you most about meetings?"
        case .exercise:
            return "How does exercise affect your mental energy?"
        case .recovery:
            return "How do recovery sessions make you feel?"
        }
    }

    var activitySpecificOptions: [String] {
        switch activity {
        case .deepWork:
            return ["Energized & accomplished", "Mentally satisfied", "Completely drained"]
        case .creative:
            return ["Yes, variety helps focus", "Sometimes helpful", "No, I prefer single focus"]
        case .admin:
            return ["Very tiring & draining", "Moderately tiring", "Easy & refreshing"]
        case .learning:
            return ["Much more tiring", "About the same", "Less tiring than work"]
        case .meeting:
            return ["Mental focus fatigue", "Social interaction drain", "Both equally"]
        case .exercise:
            return ["Boosts mental clarity", "Neutral effect", "Tires me mentally"]
        case .recovery:
            return ["Very refreshing", "Somewhat helpful", "Doesn't help much"]
        }
    }
}

// MARK: - ViewModel
@MainActor
class ActivityEnergyOnboardingViewModel: ObservableObject {
    @Published var baselines: [String: ActivityFatigueBaseline] = [:]
    @Published var canSave = false

    private let userPreferencesManager = UserPreferencesManager.shared

    init() {
        loadExistingBaselines()
    }

    func loadExistingBaselines() {
        for activity in FocusBlockType.userSelectableTypes {
            // Try to load existing baseline first
            if let existingBaseline = userPreferencesManager.getActivityFatigueBaseline(activity.rawValue) {
                baselines[activity.rawValue] = existingBaseline
            } else {
                // Only create new baseline if none exists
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
            activityId: activity.rawValue
        )
    }

    func updateBaseline(for activity: FocusBlockType, baseline: ActivityFatigueBaseline) {
        baselines[activity.rawValue] = baseline

        // Save immediately to persist user's selection
        userPreferencesManager.saveActivityFatigueBaseline(
            activityId: activity.rawValue,
            baseline: baseline
        )

        updateCanSave()
    }

    private func updateCanSave() {
        canSave = baselines.values.allSatisfy { baseline in
            !baseline.maxBlocksBeforeFatigue.isEmpty &&
            !baseline.customAnswer.isEmpty
        }
    }

    func saveAndDismiss() {
        for (activityId, baseline) in baselines {
            userPreferencesManager.saveActivityFatigueBaseline(
                activityId: activityId,
                baseline: baseline
            )
        }

        AppLogger.info(
            "✅ Activity energy baselines saved: \(baselines.count) activities",
            category: .energy
        )
    }
}

// MARK: - FocusBlockType Extensions
extension FocusBlockType {
    var displayName: String {
        switch self {
        case .deepWork: return "Deep Work"
        case .creative: return "Creative"
        case .admin: return "Admin"
        case .learning: return "Learning"
        case .meeting: return "Meeting"
        case .exercise: return "Exercise"
        case .recovery: return "Recovery"
        }
    }

    var description: String {
        switch self {
        case .deepWork: return "Focused problem-solving"
        case .creative: return "Creative projects & ideas"
        case .admin: return "Routine tasks & admin"
        case .learning: return "Studying & acquiring knowledge"
        case .meeting: return "Meetings & collaboration"
        case .exercise: return "Physical activity"
        case .recovery: return "Rest & restoration"
        }
    }

    static let userSelectableTypes: [FocusBlockType] = [
        .deepWork, .creative, .admin, .learning, .meeting, .exercise
    ]
}