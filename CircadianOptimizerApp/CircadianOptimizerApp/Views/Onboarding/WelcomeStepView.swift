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
                VStack(spacing: 20) {
                    Text("Ancient Wisdom Meets Modern Neuroscience")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)

                    VStack(spacing: 16) {
                        Text("For 5,000 years, Traditional Chinese Medicine observed energy patterns in the body.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)

                        Text("Today, neuroscience reveals WHY those patterns exist:")
                            .font(.body)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)

                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                Image(systemName: "waveform.path.ecg")
                                    .foregroundColor(.primaryRed)
                                Text("Cortisol rhythms")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "brain")
                                    .foregroundColor(.primaryRed)
                                Text("Adenosine buildup")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack(spacing: 12) {
                                Image(systemName: "thermometer")
                                    .foregroundColor(.primaryRed)
                                Text("Body temperature cycles")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                        }
                        .padding(.horizontal, 8)

                        Text("Our app combines both + AI to create the smartest energy coach, personalized to YOUR unique rhythm.")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.primaryRed)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            // Get Started Button
            Button(action: {
                HapticManager.shared.impact(style: .medium)
                onNext()
            }) {
                Text("Get Started")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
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
            .padding(.horizontal, 32)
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
