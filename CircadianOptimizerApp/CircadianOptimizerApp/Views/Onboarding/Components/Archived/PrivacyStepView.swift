import Foundation
import SwiftUI

// MARK: - Privacy Step View
struct PrivacyStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var hasReadPrivacy = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Privacy")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("How we protect your data")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    PrivacyPoint(
                        icon: "lock.shield.fill",
                        title: "Data Encryption",
                        description: "All your health data is encrypted and stored locally on your device"
                    )

                    PrivacyPoint(
                        icon: "iphone",
                        title: "On-Device Processing",
                        description: "Your data never leaves your device. All calculations happen locally"
                    )

                    PrivacyPoint(
                        icon: "hand.raised.fill",
                        title: "No Third-Party Sharing",
                        description: "We never sell or share your personal information"
                    )

                    PrivacyPoint(
                        icon: "person.badge.key.fill",
                        title: "You're in Control",
                        description: "Delete your data anytime from Settings"
                    )

                    PrivacyPoint(
                        icon: "heart.fill",
                        title: "Sleep Data Privacy",
                        description: "Sleep data from HealthKit is processed on-device only. Never shared, sold, or stored externally."
                    )

                    // Privacy Agreement
                    CardView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("Privacy Agreement")
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("By continuing, you agree to our privacy practices. Your health data is used solely to provide personalized circadian recommendations.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .lineLimit(nil)

                            Toggle(isOn: $hasReadPrivacy) {
                                Text("I understand and agree")
                                    .font(.caption)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 100)
            }

            // Continue Button - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                VStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        onNext()
                    }) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(hasReadPrivacy ? Color.primaryRed : Color.gray)
                            .cornerRadius(14)
                    }
                    .disabled(!hasReadPrivacy)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                }
                .background(Color(UIColor.systemBackground))
            }
        }
    }
}

// MARK: - Privacy Point
struct PrivacyPoint: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(.primaryRed)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)

                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(nil)
            }
        }
        .padding(.vertical, 8)
    }
}