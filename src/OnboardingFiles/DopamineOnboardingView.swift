import SwiftUI

// MARK: - Dopamine Response Patterns Step View
struct DopamineOnboardingView: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @StateObject private var viewModel = DopamineOnboardingViewModel()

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
                            Text("Understand your focus patterns")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Help us understand how different factors affect your motivation and focus. This will make our energy predictions even more accurate.")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }

                        // Questions
                        VStack(spacing: 24) {
                            // Question 1: Runner's High Sensitivity
                            DopamineQuestionCard(
                                title: "The \"Runner's High\" Sensitivity",
                                subtitle: "After a 20-minute moderate workout (like a brisk walk or light jog), how do you typically feel?",
                                options: [
                                    ("exhausted", "Exhausted and drained.", "😴"),
                                    ("same", "About the same.", "😐"),
                                    ("energized", "Energized and clearer.", "⚡"),
                                    ("buzzing", "Buzzing with energy!", "🚀")
                                ],
                                selectedValue: viewModel.baseline.exerciseSensitivity,
                                onSelectionChange: { value in
                                    viewModel.updateExerciseSensitivity(value)
                                },
                                color: .blue
                            )

                            // Question 2: Winner Effect Sensitivity
                            DopamineQuestionCard(
                                title: "The \"Winner Effect\" Sensitivity",
                                subtitle: "When you finish a difficult task on your to-do list, what is your immediate reaction?",
                                options: [
                                    ("relief", "Relief that it's over.", "😌"),
                                    ("satisfaction", "Satisfaction and readiness for the next task.", "😊"),
                                    ("keep_going", "I want to keep going!", "🔥")
                                ],
                                selectedValue: viewModel.baseline.winnerEffectSensitivity,
                                onSelectionChange: { value in
                                    viewModel.updateWinnerEffectSensitivity(value)
                                },
                                color: .green
                            )

                            // Question 3: Novelty Seeking
                            DopamineQuestionCard(
                                title: "Novelty Seeking (Exploration Bonus)",
                                subtitle: "How does starting a brand new project or learning a new skill make you feel?",
                                options: [
                                    ("anxious", "Anxious or tired.", "😰"),
                                    ("neutral", "Neutral.", "😐"),
                                    ("excited", "Excited and awake.", "🎯")
                                ],
                                selectedValue: viewModel.baseline.noveltySeeking,
                                onSelectionChange: { value in
                                    viewModel.updateNoveltySeeking(value)
                                },
                                color: .orange
                            )
                        }

                        // Info Box
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "brain.head.profile")
                                .foregroundColor(.purple)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Neuroscience insight")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)

                                Text("Your brain's dopamine system responds uniquely to novelty, success, and task switching. Understanding your patterns helps us predict optimal focus times.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                }

                // Back and Continue Buttons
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

// MARK: - Dopamine Question Card Component
struct DopamineQuestionCard: View {
    let title: String
    let subtitle: String
    let options: [(String, String, String)]  // (value, text, emoji)
    let selectedValue: String
    let onSelectionChange: (String) -> Void
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)

                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
            }

            // Options
            VStack(spacing: 8) {
                ForEach(options, id: \.0) { option in
                    Button(action: {
                        onSelectionChange(option.0)
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack(spacing: 12) {
                            Text(option.2)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.1)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer()

                            if selectedValue == option.0 {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(color)
                                    .font(.title3)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selectedValue == option.0 ? color.opacity(0.1) : Color(.systemGray6))
                        )
                        .foregroundColor(.primary)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(
                                    selectedValue == option.0 ? color : Color.clear,
                                    lineWidth: 2
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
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
}

// MARK: - ViewModel
@MainActor
class DopamineOnboardingViewModel: ObservableObject {
    @Published var baseline = DopamineBaseline()
    @Published var canSave = false

    private let userPreferencesManager = UserPreferencesManager.shared

    init() {
        loadExistingBaseline()
    }

    func loadExistingBaseline() {
        if let existing = userPreferencesManager.getDopamineBaseline() {
            baseline = existing
        }
        updateCanSave()
    }

    func updateExerciseSensitivity(_ value: String) {
        baseline.exerciseSensitivity = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateWinnerEffectSensitivity(_ value: String) {
        baseline.winnerEffectSensitivity = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateNoveltySeeking(_ value: String) {
        baseline.noveltySeeking = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    private func updateCanSave() {
        canSave = !baseline.exerciseSensitivity.isEmpty &&
                 !baseline.winnerEffectSensitivity.isEmpty &&
                 !baseline.noveltySeeking.isEmpty
    }

    func saveAndDismiss() {
        userPreferencesManager.saveDopamineBaseline(baseline)

        AppLogger.info(
            "✅ Dopamine baseline saved: exerciseSensitivity=\(baseline.exerciseSensitivity), winnerEffectSensitivity=\(baseline.winnerEffectSensitivity), noveltySeeking=\(baseline.noveltySeeking)",
            category: .energy
        )

        updateCanSave()
    }
}