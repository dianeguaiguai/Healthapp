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
                            // Question 1: Novelty
                            DopamineQuestionCard(
                                title: "How does variety affect your focus?",
                                subtitle: "Some people focus better with routine, others need variety",
                                options: [
                                    ("variety_helps", "I focus better with variety and new challenges", "🎯"),
                                    ("routine_preferred", "I prefer routine but can handle some variety", "🔄"),
                                    ("consistency_needed", "I need consistent, familiar tasks to focus", "📋")
                                ],
                                selectedValue: viewModel.baseline.noveltyResponse,
                                onSelectionChange: { value in
                                    viewModel.updateNoveltyResponse(value)
                                },
                                color: .blue
                            )

                            // Question 2: Success
                            DopamineQuestionCard(
                                title: "How do recent wins affect your energy?",
                                subtitle: "Understanding your motivation patterns",
                                options: [
                                    ("big_boost", "Big boost - success energizes me for hours", "🚀"),
                                    ("moderate_boost", "Moderate boost - helps but fades quickly", "⚡"),
                                    ("minimal_effect", "Minimal effect - I stay steady regardless", "🎯")
                                ],
                                selectedValue: viewModel.baseline.successResponse,
                                onSelectionChange: { value in
                                    viewModel.updateSuccessResponse(value)
                                },
                                color: .green
                            )

                            // Question 3: Task Switching
                            DopamineQuestionCard(
                                title: "How do you handle switching between different types of work?",
                                subtitle: "Context switching affects everyone differently",
                                options: [
                                    ("energizing", "Switching energizes me and keeps me engaged", "🔄"),
                                    ("small_ok_big_drain", "Small switches are fine, big ones drain me", "⚠️"),
                                    ("all_switching_hurts", "Any switching significantly hurts my focus", "🛑")
                                ],
                                selectedValue: viewModel.baseline.switchingResponse,
                                onSelectionChange: { value in
                                    viewModel.updateSwitchingResponse(value)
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

    func updateNoveltyResponse(_ value: String) {
        baseline.noveltyResponse = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateSuccessResponse(_ value: String) {
        baseline.successResponse = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateSwitchingResponse(_ value: String) {
        baseline.switchingResponse = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    private func updateCanSave() {
        canSave = !baseline.noveltyResponse.isEmpty &&
                 !baseline.successResponse.isEmpty &&
                 !baseline.switchingResponse.isEmpty
    }

    func saveAndDismiss() {
        userPreferencesManager.saveDopamineBaseline(baseline)

        AppLogger.info(
            "✅ Dopamine baseline saved: novelty=\(baseline.noveltyResponse), success=\(baseline.successResponse), switching=\(baseline.switchingResponse)",
            category: .energy
        )

        updateCanSave()
    }
}