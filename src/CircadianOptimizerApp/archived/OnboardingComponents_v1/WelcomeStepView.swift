import Foundation
import SwiftUI

// MARK: - WelcomeStepView
struct WelcomeStepView: View {
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 32) {
                // App Icon or Logo
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.primaryRed.opacity(0.1), Color.orange.opacity(0.1)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)

                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 48))
                        .foregroundColor(Color.primaryRed)
                }

                // Welcome Message
                VStack(spacing: Spacing.lg) {
                    Text("Ancient Wisdom Meets Modern Neuroscience")
                        .font(.h2)
                        .foregroundColor(.textPrimary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: Spacing.md) {
                        Text("For 5,000 years, Traditional Chinese Medicine observed energy patterns in the body.")
                            .font(.body)
                            .foregroundColor(.textSecondary)
                            .multilineTextAlignment(.center)

                        Text("Today, neuroscience reveals WHY those patterns exist:")
                            .font(.bodyMedium)
                            .foregroundColor(.textPrimary)
                            .multilineTextAlignment(.center)

                        VStack(spacing: Spacing.sm) {
                            HStack(spacing: Spacing.md) {
                                Image(systemName: "waveform.path.ecg")
                                    .foregroundColor(.primaryRed)
                                Text("Cortisol rhythms")
                                    .font(.bodySecondary)
                                    .foregroundColor(.textSecondary)
                                Spacer()
                            }

                            HStack(spacing: Spacing.md) {
                                Image(systemName: "brain")
                                    .foregroundColor(.primaryRed)
                                Text("Adenosine buildup")
                                    .font(.bodySecondary)
                                    .foregroundColor(.textSecondary)
                                Spacer()
                            }

                            HStack(spacing: Spacing.md) {
                                Image(systemName: "thermometer")
                                    .foregroundColor(.primaryRed)
                                Text("Body temperature cycles")
                                    .font(.bodySecondary)
                                    .foregroundColor(.textSecondary)
                                Spacer()
                            }
                        }
                        .padding(.horizontal, Spacing.sm)

                        Text("Our app combines both + AI to create the smartest energy coach, personalized to YOUR unique rhythm.")
                            .font(.bodyMedium)
                            .foregroundColor(.primaryRed)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .screenPadding()

            Spacer()

            // Get Started Button
            Button(action: {
                HapticManager.shared.impact(style: .medium)
                onNext()
            }) {
                Text("Get Started")
                    .font(.button)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Spacing.md)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.primaryRed, Color.orange]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
            }
            .screenPadding()
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
