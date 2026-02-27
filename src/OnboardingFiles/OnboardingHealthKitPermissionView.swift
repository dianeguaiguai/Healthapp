import SwiftUI
import HealthKit

/// HealthKit permission screen for onboarding flow
struct OnboardingHealthKitPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared

    @State private var isRequesting = false
    @State private var hasResponded = false
    @State private var isVerifyingData = false
    @State private var showManualSetup = false
    @State private var permissionStep: PermissionStep = .initial
    @State private var shouldShowManualSchedule = false

    let onNext: () -> Void
    let onBack: () -> Void

    enum PermissionStep {
        case initial        // Show permission request
        case granted        // Permission granted, checking for data
        case hasData        // Data found, show automatic mode
        case noData         // No data found, will navigate to separate manual setup page
    }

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
                                        colors: [Color.red.opacity(0.2), Color.red.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 120, height: 120)

                            Image(systemName: "heart.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.red)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Apple Health Integration")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Track your sleep and activity patterns")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                    }

                    // ✅ UPDATED: Explanation for HealthKit + Location permissions
                    Group {
                        switch permissionStep {
                        case .initial:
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
                                
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.secondary)
                                        Text("Sleep: Automatically sync your sleep schedule and duration to optimize your circadian rhythm")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.secondary)
                                        Text("Morning light exposure: Location data helps track when you're outdoors for natural light")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.secondary)
                                        Text("Post-meal movement: Step count and activity data help analyze movement after meals")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("•")
                                            .foregroundColor(.secondary)
                                        Text("Exercise: Track workouts to understand how physical activity affects your energy levels")
                                            .font(.body)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.leading, 8)
                            }
                        case .granted:
                            Text("Permission granted! Checking for existing health data...")
                                .font(.body)
                                .foregroundColor(.secondary)
                        case .hasData:
                            Text("Great! We found your health data. Your sleep, activity, and health metrics will be automatically tracked.")
                                .font(.body)
                                .foregroundColor(.secondary)
                        case .noData:
                            Text("No health data found in HealthKit. You'll set up your sleep schedule on the next page.")
                                .font(.body)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Benefits list
                    VStack(spacing: 16) {
                        OnboardingHealthKitBenefitRow(
                            icon: "bed.double.fill",
                            title: "Sleep Tracking",
                            description: "Automatic sleep duration and quality monitoring from Apple Health"
                        )

                        OnboardingHealthKitBenefitRow(
                            icon: "figure.walk",
                            title: "Activity Monitoring",
                            description: "Sync workouts, step count, and exercise data to optimize energy levels"
                        )

                        OnboardingHealthKitBenefitRow(
                            icon: "chart.line.uptrend.xyaxis",
                            title: "Personalized Insights",
                            description: "Better recommendations based on real health data"
                        )

                        OnboardingHealthKitBenefitRow(
                            icon: "shield.fill",
                            title: "Secure & Private",
                            description: "All health data stays encrypted on your device"
                        )
                    }

                    // Dynamic action buttons based on step
                    VStack(spacing: 16) {
                        switch permissionStep {
                        case .initial:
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
                                        Text("Connect Apple Health")
                                        Image(systemName: "heart.fill")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [.red, .red.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)

                        case .granted:
                            // Show verification in progress
                            HStack {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .red))
                                    .scaleEffect(0.8)
                                Text("Checking for sleep data...")
                            }
                            .font(.headline)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(16)

                        case .hasData:
                            // Show enabled health data types
                            VStack(spacing: 12) {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                    Text("Apple Health Integration Active")
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                }

                                VStack(spacing: 4) {
                                    Text("✓ Sleep tracking • ✓ Workout sync • ✓ Step count • ✓ Heart rate data")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                    Text("Your health data will be used to optimize your energy schedule")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(16)

                        case .noData:
                            // Show message that manual setup will be on next page
                            VStack(spacing: 12) {
                                HStack {
                                    Image(systemName: "info.circle.fill")
                                        .foregroundColor(.blue)
                                    Text("No sleep data found. You'll set up your schedule on the next page.")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(12)

                                Text("Or set up sleep tracking in Apple Health and come back later")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }

                        // Privacy note for initial step
                        if permissionStep == .initial {
                            Text("You can manage which health data we access in your Apple Health settings.")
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
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }

                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        // If no data found and permission granted, the flow will show manual schedule
                        // Otherwise, the flow will skip it
                        onNext()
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
                                .fill(canContinue ? Color.red : Color.gray)
                        )
                    }
                    .disabled(!canContinue)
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

    // Computed property to determine if user can continue
    private var canContinue: Bool {
        switch permissionStep {
        case .initial, .granted:
            return false
        case .hasData, .noData:
            return true
        }
    }

    private func requestPermission() {
        guard !isRequesting else { return }

        isRequesting = true
        AppLogger.info("🏥 User initiated HealthKit permission request during onboarding", category: .permissions)

        Task {
            let granted = await permissionManager.requestHealthKitPermission()

            await MainActor.run {
                isRequesting = false

                if granted {
                    permissionManager.healthKitEnabled = true
                    permissionStep = .granted
                    AppLogger.info("🏥 HealthKit permission granted during onboarding - checking for data", category: .permissions)

                    // Now check for actual sleep data
                    checkForSleepData()
                } else {
                    permissionManager.healthKitEnabled = false
                    permissionStep = .noData
                    AppLogger.info("🏥 HealthKit permission denied during onboarding - showing manual setup", category: .permissions)
                }
            }
        }
    }

    private func checkForSleepData() {
        isVerifyingData = true

        Task {
            // Use the new data-based detection method
            let hasData = await healthKitManager.hasSleepData()

            await MainActor.run {
                isVerifyingData = false

                if hasData {
                    permissionStep = .hasData
                    shouldShowManualSchedule = false
                    AppLogger.info("🏥 Sleep data found in HealthKit - enabling automatic mode", category: .permissions)
                } else {
                    permissionStep = .noData
                    shouldShowManualSchedule = permissionManager.healthKitEnabled
                    AppLogger.info("🏥 No sleep data found in HealthKit - will show manual setup page", category: .permissions)
                }
            }
        }
    }
}

// MARK: - Onboarding HealthKit Benefit Row

struct OnboardingHealthKitBenefitRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.red)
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

struct OnboardingHealthKitPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingHealthKitPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}