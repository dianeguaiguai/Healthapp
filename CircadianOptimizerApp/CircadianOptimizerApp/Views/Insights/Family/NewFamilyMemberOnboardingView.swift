import SwiftUI

// MARK: - New Family Member Onboarding
/// Quick onboarding flow for new family members
struct NewFamilyMemberOnboardingView: View {
    let familyName: String
    let relationship: String
    @Environment(\.dismiss) private var dismiss
    @State private var currentStep = 0
    @State private var hasCompletedPermissions = false

    private let steps = [
        FamilyOnboardingStep(
            title: "Welcome to Family Mode!",
            subtitle: "Track health goals together and motivate each other",
            icon: "heart.fill",
            color: .red
        ),
        FamilyOnboardingStep(
            title: "Share Energy Patterns",
            subtitle: "See how your daily energy compares with your family members",
            icon: "chart.line.uptrend.xyaxis",
            color: .blue
        ),
        FamilyOnboardingStep(
            title: "Family Challenges",
            subtitle: "Participate in fun health challenges together",
            icon: "trophy.fill",
            color: .orange
        ),
        FamilyOnboardingStep(
            title: "Gentle Nudges",
            subtitle: "Send encouraging reminders to help each other stay on track",
            icon: "bell.fill",
            color: .green
        )
    ]

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Progress indicator
                progressIndicator

                // Main content
                ZStack {
                    ForEach(0..<steps.count, id: \.self) { index in
                        if index == currentStep {
                            stepView(steps[index])
                                .transition(.asymmetric(
                                    insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)
                                ))
                        }
                    }
                }
                .animation(.easeInOut(duration: 0.3), value: currentStep)

                // Navigation buttons
                navigationButtons
            }
            .background(
                LinearGradient(
                    colors: [
                        steps[currentStep].color.opacity(0.05),
                        steps[currentStep].color.opacity(0.02),
                        Color.white
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .navigationTitle("Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Skip") {
                        completeOnboarding()
                    }
                }
            }
        }
    }

    // MARK: - Views

    private var progressIndicator: some View {
        HStack {
            ForEach(0..<steps.count, id: \.self) { index in
                Capsule()
                    .fill(index <= currentStep ? steps[currentStep].color : Color.gray.opacity(0.3))
                    .frame(height: 4)
                    .animation(.easeInOut(duration: 0.3), value: currentStep)

                if index < steps.count - 1 {
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    private func stepView(_ step: FamilyOnboardingStep) -> some View {
        VStack(spacing: 32) {
            Spacer()

            // Icon and content
            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(step.color.opacity(0.15))
                        .frame(width: 120, height: 120)

                    Image(systemName: step.icon)
                        .font(.system(size: 48, weight: .medium))
                        .foregroundColor(step.color)
                }

                VStack(spacing: 16) {
                    Text(step.title)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundColor(.primary)

                    Text(step.subtitle)
                        .font(.system(size: 18))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
            }

            // Additional content for specific steps
            if currentStep == 0 {
                familyWelcomeCard
            } else if currentStep == steps.count - 1 {
                permissionsCard
            }

            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private var familyWelcomeCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "house.fill")
                    .foregroundColor(.blue)
                Text("Joining: \(familyName)")
                    .font(.system(size: 16, weight: .semibold))
            }

            HStack {
                Image(systemName: "person.2.fill")
                    .foregroundColor(.green)
                Text("Your Role: \(relationship)")
                    .font(.system(size: 16, weight: .semibold))
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.8))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    private var permissionsCard: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Quick Setup:")
                    .font(.system(size: 16, weight: .semibold))

                VStack(alignment: .leading, spacing: 8) {
                    permissionRow(
                        icon: "heart.fill",
                        title: "HealthKit",
                        subtitle: "Track sleep, exercise, and wellness data",
                        isRecommended: true
                    )

                    permissionRow(
                        icon: "bell.fill",
                        title: "Notifications",
                        subtitle: "Get gentle reminders and family updates",
                        isRecommended: false
                    )
                }
            }

            Button(action: {
                requestPermissions()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: hasCompletedPermissions ? "checkmark.circle.fill" : "gear")
                    Text(hasCompletedPermissions ? "Setup Complete" : "Quick Setup")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(hasCompletedPermissions ? Color.green : Color.blue)
                .cornerRadius(12)
            }
            .disabled(hasCompletedPermissions)
        }
        .padding(16)
        .background(Color.white.opacity(0.8))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    private func permissionRow(icon: String, title: String, subtitle: String, isRecommended: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))

                    if isRecommended {
                        Text("Recommended")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(4)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
    }

    private var navigationButtons: some View {
        HStack {
            if currentStep > 0 {
                Button(action: {
                    withAnimation {
                        currentStep -= 1
                    }
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .foregroundColor(.secondary)
                    .padding(.vertical, 12)
                }
            }

            Spacer()

            if currentStep < steps.count - 1 {
                Button(action: {
                    withAnimation {
                        currentStep += 1
                    }
                }) {
                    HStack {
                        Text("Next")
                        Image(systemName: "chevron.right")
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(steps[currentStep].color)
                    .cornerRadius(12)
                }
            } else {
                Button(action: completeOnboarding) {
                    HStack {
                        Text("Get Started")
                        Image(systemName: "arrow.right.circle.fill")
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(12)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 32)
    }

    // MARK: - Actions

    private func requestPermissions() {
        // Mock permission request - in real app, would request actual permissions
        Task {
            // Simulate permission request delay
            try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second

            await MainActor.run {
                withAnimation {
                    hasCompletedPermissions = true
                }
            }
        }
    }

    private func completeOnboarding() {
        // Mark onboarding as completed
        UserPreferencesManager.shared.hasCompletedOnboarding = true
        dismiss()
    }
}

// MARK: - Supporting Types

struct FamilyOnboardingStep {
    let title: String
    let subtitle: String
    let icon: String
    let color: Color
}

// MARK: - Preview

struct NewFamilyMemberOnboardingView_Previews: PreviewProvider {
    static var previews: some View {
        NewFamilyMemberOnboardingView(
            familyName: "The Johnson Family",
            relationship: "Partner"
        )
    }
}