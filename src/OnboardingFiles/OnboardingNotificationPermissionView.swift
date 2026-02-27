import SwiftUI

/// Notification permission screen for onboarding flow
struct OnboardingNotificationPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequesting = false
    @State private var hasResponded = false
    let onNext: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    Spacer()
                        .frame(height: 40)
                    // Header
                    VStack(alignment: .leading, spacing: 24) {
                        // Icon
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.purple.opacity(0.2), Color.purple.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 120, height: 120)

                            Image(systemName: "bell.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.purple)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Smart Notifications")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Get personalized reminders at optimal times")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Explanation
                    Text("Receive gentle reminders at the perfect moments in your circadian rhythm. Our smart notifications are timed to when you're most likely to benefit from them.")
                        .font(.body)
                        .foregroundColor(.secondary)

                    // Benefits list
                    VStack(spacing: 16) {
                        OnboardingNotificationBenefitRow(
                            icon: "sun.max.fill",
                            title: "Energy Dip Alerts",
                            description: "Get reminders to take breaks during natural energy lows",
                            time: "2:30 PM"
                        )

                        OnboardingNotificationBenefitRow(
                            icon: "fork.knife",
                            title: "Meal Timing",
                            description: "Optimize your eating schedule for better energy",
                            time: "12:15 PM"
                        )

                        OnboardingNotificationBenefitRow(
                            icon: "bed.double.fill",
                            title: "Sleep Preparation",
                            description: "Wind down reminders for better sleep quality",
                            time: "9:45 PM"
                        )
                    }

                    // Action buttons
                    VStack(spacing: 16) {
                        if hasResponded {
                            // Completion state - show success indicator
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.green)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Notifications Configured")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    
                                    Text(permissionManager.notificationState == .granted ? "Notifications enabled" : "Notifications disabled")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.green.opacity(0.1))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.green.opacity(0.3), lineWidth: 1)
                            )
                        } else {
                            // Enable button
                            Button(action: {
                                requestPermission()
                            }) {
                                HStack {
                                    if isRequesting {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.8)
                                        Text("Requesting...")
                                    } else {
                                        Text("Enable Smart Notifications")
                                        Image(systemName: "bell.fill")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [.purple, .purple.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)
                            
                            // Privacy note
                            Text("You can customize which notifications you receive in Settings.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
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
                        onBack()
                    }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.headline)
                        .foregroundColor(hasResponded ? .secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(hasResponded ? Color.gray.opacity(0.1) : Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .disabled(hasResponded)
                    .opacity(hasResponded ? 0.5 : 1.0)

                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            if hasResponded {
                                Image(systemName: "checkmark.circle.fill")
                            }
                            Text("Continue")
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(hasResponded ? Color.purple : Color.gray)
                        )
                    }
                    .disabled(!hasResponded)
                    .scaleEffect(hasResponded ? 1.02 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hasResponded)
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(Color(UIColor.systemBackground))
            }
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private func requestPermission() {
        isRequesting = true

        Task {
            let granted = await permissionManager.requestNotificationPermission()

            await MainActor.run {
                isRequesting = false
                hasResponded = true
                // If permission was granted, enable the feature
                if granted {
                    permissionManager.notificationsEnabled = true
                } else {
                    // If permission was denied, explicitly set as disabled
                    permissionManager.notificationsEnabled = false
                }
            }
        }
    }
}

// MARK: - Onboarding Notification Benefit Row

struct OnboardingNotificationBenefitRow: View {
    let icon: String
    let title: String
    let description: String
    let time: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.purple)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Spacer()

                    Text(time)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(8)
                }

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

// MARK: - Preview

struct OnboardingNotificationPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingNotificationPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}