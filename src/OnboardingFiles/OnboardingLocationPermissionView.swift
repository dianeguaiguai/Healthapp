import SwiftUI

/// Location permission screen for onboarding flow
struct OnboardingLocationPermissionView: View {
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
                                        colors: [Color.blue.opacity(0.2), Color.blue.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 120, height: 120)

                            Image(systemName: "location.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.blue)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Location & Weather")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("For accurate sunrise, sunset, and real-time weather")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                    }

                    // ✅ UPDATED: Explanation for HealthKit + Location permissions
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                                .font(.title3)
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Why we need this")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("HealthKit and Location data help us understand your sleep patterns, morning light exposure, post-meal movement, and exercise habits. This creates a more accurate energy profile tailored to your unique biology.")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                        
                        Text("Your circadian rhythm is naturally synchronized with the sun and weather. Location data helps us track when you're outdoors for natural light exposure, which is critical for optimizing your energy levels.")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }

                    // Benefits list
                    VStack(spacing: 16) {
                        OnboardingBenefitRow(
                            icon: "sun.max.fill",
                            title: "Precise Light Timing",
                            description: "Get recommendations based on your actual sunrise and sunset"
                        )

                        OnboardingBenefitRow(
                            icon: "moon.fill",
                            title: "Better Sleep Schedule",
                            description: "Optimize your bedtime based on natural light cycles"
                        )

                        OnboardingBenefitRow(
                            icon: "location.fill",
                            title: "Personalized for You",
                            description: "Recommendations adapt when you travel or move"
                        )
                        
                        OnboardingBenefitRow(
                            icon: "cloud.sun.fill",
                            title: "Dynamic Sky Habitat",
                            description: "Your home screen reflects real weather and time of day"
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
                                    Text("Location Services Configured")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    
                                    Text(permissionManager.locationState == .granted ? "Location access enabled" : "Location access disabled")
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
                                        Text("Enable Location Services")
                                        Image(systemName: "location.fill")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [.blue, .blue.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)
                            
                            // Privacy note
                            Text("Your location data stays on your device and is never shared.")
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
                                .fill(hasResponded ? Color.blue : Color.gray)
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
            let granted = await permissionManager.requestLocationPermission()

            await MainActor.run {
                isRequesting = false
                hasResponded = true
                // If permission was granted, enable the feature
                if granted {
                    permissionManager.locationEnabled = true
                } else {
                    // If permission was denied, explicitly set as disabled
                    permissionManager.locationEnabled = false
                }
            }
        }
    }
}

// MARK: - Onboarding Benefit Row

struct OnboardingBenefitRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
    }
}

// MARK: - Preview

struct OnboardingLocationPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingLocationPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}