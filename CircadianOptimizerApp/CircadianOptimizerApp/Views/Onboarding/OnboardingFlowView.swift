import Foundation
import SwiftUI

// MARK: - Onboarding Flow View
struct OnboardingFlowView: View {
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @Binding var isFirstTime: Bool
    let locationManager: LocationManager
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager

    var body: some View {
        ZStack {
            // Current Step View
            switch userPreferences.currentStepEnum {
            case .videoDemo:
                VideoPlayerDemoView(
                    onContinue: userPreferences.nextStep,
                    onSkip: userPreferences.nextStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .welcome:
                WelcomeStepView(
                    onNext: userPreferences.nextStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .name:
                NameStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .sleepSchedule:
                SleepScheduleStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .goals:
                GoalsStepView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .energyPatterns:
                PersonalEnergyPatternsStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .activityRequirements:
                ActivityEnergyRequirementsStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .permissions:
                PermissionsStepView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .privacy:
                PrivacyStepView(
                    onNext: {
                        userPreferences.completeOnboarding()
                        isFirstTime = false
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            }

            // Progress Indicator (except for videoDemo and welcome) - positioned at top
            if userPreferences.currentStep > 1 {
                VStack {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Setup Progress")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("\(userPreferences.currentStep - 1)/7")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        ProgressBar(value: Double(userPreferences.currentStep - 1) / 7.0)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .background(Color(UIColor.systemBackground))

                    Spacer()
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: userPreferences.currentStep)
    }
}