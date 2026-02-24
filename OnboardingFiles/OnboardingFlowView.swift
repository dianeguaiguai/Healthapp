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
            // Current Step View - New sequence: 1,2,3,5,6,7,4,8,11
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
            case .healthHabitsIntro:  // ✅ NEW: Replaces welcome
                HealthHabitsIntroductionView(
                    onNext: userPreferences.nextStep,
                    onBack: nil  // No back button on first step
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
            case .age:
                AgeStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .hydration:  // ✅ NEW: Separate hydration step
                OnboardingHydrationView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .coffee:  // ✅ NEW: Separate coffee step
                OnboardingCoffeeView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .meals:  // ✅ NEW: Separate meals step
                OnboardingMealView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .healthKitPermission:  // ✅ MOVED: Before focus questions
                OnboardingHealthKitPermissionView(
                    onNext: {
                        // Check if we need to show manual sleep schedule
                        let healthKitManager = HealthKitManager.shared
                        let permissionManager = PermissionManagerV2.shared
                        
                        Task {
                            let hasData = await healthKitManager.hasSleepData()
                            
                            await MainActor.run {
                                if !hasData && healthKitManager.isHealthKitAvailable && permissionManager.healthKitEnabled {
                                    userPreferences.nextStep()  // Go to manual sleep schedule
                                } else {
                                    // Skip manual schedule, go to location permission
                                    if userPreferences.currentStepEnum == .manualSleepSchedule {
                                        userPreferences.nextStep()
                                    }
                                    // Continue to location permission
                                    while userPreferences.currentStepEnum != .locationPermission {
                                        userPreferences.nextStep()
                                    }
                                }
                            }
                        }
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .locationPermission:  // ✅ MOVED: Combined with HealthKit
                OnboardingLocationPermissionView(
                    onNext: {
                        // After location, check if manual sleep schedule needed
                        let healthKitManager = HealthKitManager.shared
                        Task {
                            let hasData = await healthKitManager.hasSleepData()
                            await MainActor.run {
                                if !hasData {
                                    // Navigate to manual sleep schedule
                                    while userPreferences.currentStepEnum != .manualSleepSchedule {
                                        userPreferences.nextStep()
                                    }
                                } else {
                                    // Skip to energy patterns
                                    while userPreferences.currentStepEnum != .energyPatterns {
                                        userPreferences.nextStep()
                                    }
                                }
                            }
                        }
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .manualSleepSchedule:
                SleepScheduleStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .energyPatterns:  // ✅ MOVED: After permissions
                // ✅ REFINED: Use consolidated energy patterns view (combines high + low)
                ConsolidatedEnergyPatternsStepView(
                    onboardingManager: userPreferences,
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .energyPatternsLow:
                // ✅ REFINED: Skip this step (now combined with energyPatterns)
                // Auto-advance to next step
                ZStack {
                    LinearGradient(
                        gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                }
                .onAppear {
                    DispatchQueue.main.async {
                        userPreferences.nextStep()
                    }
                }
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
            case .activityEnergyBaselines:
                // ✅ REFINED: Use simplified view (only asks for top 3 selected activities, 1 question each)
                SimplifiedActivityEnergyBaselinesView()
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .dopamineBaselines:
                DopamineOnboardingView()
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .calendarPermission:  // ✅ MOVED: After focus questions
                OnboardingCalendarPermissionView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .notificationPermission:
                OnboardingNotificationPermissionView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .manualSleepSchedule:
                OnboardingManualSleepScheduleView(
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
                        // Navigate to data processing step instead of completing directly
                        userPreferences.nextStep()
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .dataProcessing:
                OnboardingDataProcessingView(
                    onComplete: {
                        userPreferences.nextStep()
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .healthReport:
                OnboardingHealthReportView(
                    onContinue: {
                        userPreferences.completeOnboarding()
                        isFirstTime = false
                    }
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

                            Text("\(userPreferences.currentStep - 1)/15")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        ProgressBar(value: Double(userPreferences.currentStep - 1) / 15.0)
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