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
            VStack(spacing: 0) {
                // Progress Bar (hidden for DailyRhythmView, EnergyAndActivitySetupView, and authentication)
                if userPreferences.currentStepEnum != .hydration &&
                   userPreferences.currentStepEnum != .energyPatterns &&
                   userPreferences.currentStepEnum != .authentication &&
                   userPreferences.currentStepEnum != .mapYourDay &&
                   userPreferences.currentStepEnum != .personalIntro &&
                   userPreferences.currentStepEnum != .goalsIntro &&
                   userPreferences.currentStepEnum != .scheduleIntro {
                    ProgressBarView(
                        currentScreen: userPreferences.currentVisibleStepIndex,
                        totalScreens: userPreferences.totalVisibleSteps,
                        progress: userPreferences.progress
                    )
                }
                
                // Current Step View - New sequence: 1,2,3,5,6,7,4,8,11
                switch userPreferences.currentStepEnum {
            case .videoDemo:
                // ✅ REMOVED: Auto-skip video demo step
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
            case .authentication:  // ✅ NEW: First step - registration
                iCloudAuthenticationView(
                    onNext: {
                        // Explicitly go to healthHabitsIntro (next visible step) after authentication
                        // Don't use nextStep() because authentication is not in visibleSteps array
                        userPreferences.currentStep = OnboardingStep.healthHabitsIntro.rawValue
                    },
                    onBack: nil  // No back button on first step
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .healthHabitsIntro:  // Now second step
                HealthHabitsIntroductionView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep  // Now has back button
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .homePreview:  // ✅ NEW: Interactive home view preview
                OnboardingHomePreviewView(
                    onNext: userPreferences.nextStep,
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .name:
                QuickSetupView(
                    onboardingManager: userPreferences,
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.mapYourDay.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .age:
                // ✅ AUTO-SKIP: Age is now combined with name step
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
            case .hydration:  // DailyRhythmView (HealthKit embedded in Sleep card, Location in Daylight card)
                DailyRhythmView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.goalsIntro.rawValue
                    },
                    onBack: {
                        userPreferences.currentStep = OnboardingStep.mapYourDay.rawValue
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .coffee:  // ✅ AUTO-SKIP: Now part of DailyRhythmView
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
            case .meals:  // ✅ AUTO-SKIP: Now part of DailyRhythmView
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
            case .energyPatterns:  // Energy & activity setup
                EnergyAndActivitySetupView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.scheduleIntro.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .healthKitPermission:  // Now embedded in Sleep card — auto-skip if user lands here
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
            case .locationPermission:  // Now embedded in Daylight card — auto-skip if user lands here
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
            case .manualSleepSchedule:  // ✅ REMOVED: This step is no longer shown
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
            case .workHours:  // ✅ REMOVED: Now embedded as a card in DailyRhythmView (card 4, after sleep)
                // This step is now part of DailyRhythmView swipeable cards
                // Auto-skip to next step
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
            case .energyPatternsLow, .activityRequirements, .activityEnergyBaselines, .dopamineBaselines:
                // ✅ AUTO-SKIP: These steps are now combined into EnergyAndActivitySetupView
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
            case .calendarPermission:  // Now part of StayOnTrackView — auto-skip if user lands here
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
            case .notificationPermission:  // Now part of StayOnTrackView — auto-skip if user lands here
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
            case .mapYourDay:
                MapYourDayView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.hydration.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .personalIntro:
                PersonalIntroView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.name.rawValue
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .goalsIntro:
                GoalsIntroView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.energyPatterns.rawValue
                    },
                    onBack: {
                        userPreferences.currentStep = OnboardingStep.hydration.rawValue
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .scheduleIntro:
                ScheduleIntroView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.typicalDay.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .typicalDay:
                TypicalDayView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.stayOnTrack.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .stayOnTrack:
                StayOnTrackView(
                    onNext: {
                        userPreferences.currentStep = OnboardingStep.completion.rawValue
                    },
                    onBack: userPreferences.previousStep
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .completion:  // ✅ NEW: Completion screen with confetti and insights
                OnboardingCompletionView(
                    onComplete: {
                        // Complete onboarding and go directly to home view
                        userPreferences.completeOnboarding()
                        isFirstTime = false
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
            case .dataProcessing:
                // ✅ AUTO-SKIP: Removed - completion now goes directly to home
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
                        userPreferences.completeOnboarding()
                        isFirstTime = false
                    }
                }
            case .healthReport:
                // ✅ AUTO-SKIP: Removed - completion now goes directly to home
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
                        userPreferences.completeOnboarding()
                        isFirstTime = false
                    }
                }
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: userPreferences.currentStep)
    }
}

// MARK: - Progress Bar View
struct ProgressBarView: View {
    let currentScreen: Int
    let totalScreens: Int
    let progress: Double
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Step \(currentScreen) of \(totalScreens)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text("\(Int(progress * 100))% Complete")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.gray.opacity(0.2))
                                .frame(height: 8)
                            
                            RoundedRectangle(cornerRadius: 4)
                                .fill(
                                    LinearGradient(
                                        colors: [Color.purple, Color.blue],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: geometry.size.width * progress, height: 8)
                                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
                        }
                    }
                    .frame(height: 8)
                }
                .padding()
            }
            .background(.ultraThinMaterial)
            .overlay(
                Rectangle()
                    .frame(height: 1)
                    .foregroundColor(Color.gray.opacity(0.2)),
                alignment: .bottom
            )
        }
    }
}