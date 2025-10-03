import Foundation
import SwiftUI

// MARK: - Performance Baseline Step View
struct PerformanceBaselineStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var currentQuestionIndex = 0
    
    private let questions = [
        QuestionData(
            title: "Basic Info",
            subtitle: "Let's start with your name",
            type: .basicInfo
        ),
        QuestionData(
            title: "Sleep Schedule",
            subtitle: "Tell us about your typical sleep pattern",
            type: .sleepSchedule
        ),
        QuestionData(
            title: "Energy Patterns",
            subtitle: "When do you feel most and least energetic?",
            type: .energyPatterns
        ),
        QuestionData(
            title: "Lifestyle Factors",
            subtitle: "Help us understand your daily habits",
            type: .lifestyleFactors
        ),
        QuestionData(
            title: "Performance Goals",
            subtitle: "What do you want to optimize?",
            type: .performanceGoals
        ),
        QuestionData(
            title: "Work Schedule",
            subtitle: "Tell us about your work routine",
            type: .workSchedule
        )
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        if currentQuestionIndex > 0 {
                            currentQuestionIndex -= 1
                        } else {
                            onBack()
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }

                    Spacer()

                    Button("Skip") {
                        HapticManager.shared.impact(style: .light)
                        onNext()
                    }
                    .foregroundColor(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(questions[currentQuestionIndex].title)
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text(questions[currentQuestionIndex].subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)

            ScrollView {
                VStack(spacing: 24) {
                    // Question Content
                    Group {
                        switch questions[currentQuestionIndex].type {
                        case .basicInfo:
                            BasicInfoQuestionView(onboardingManager: onboardingManager)
                        case .sleepSchedule:
                            SleepScheduleQuestionView(profile: $onboardingManager.performanceProfile.sleepSchedule)
                        case .energyPatterns:
                            EnergyPatternsQuestionView(profile: $onboardingManager.performanceProfile.energyPatterns)
                        case .lifestyleFactors:
                            LifestyleFactorsQuestionView(profile: $onboardingManager.performanceProfile.lifestyleFactors)
                        case .performanceGoals:
                            PerformanceGoalsQuestionView(profile: $onboardingManager.performanceProfile.performanceGoals)
                        case .workSchedule:
                            WorkScheduleQuestionView(profile: $onboardingManager.performanceProfile.workSchedule)
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }

            // Navigation
            VStack(spacing: 12) {
                // Progress indicator
                HStack(spacing: 8) {
                    ForEach(0..<questions.count, id: \.self) { index in
                        Circle()
                            .fill(index <= currentQuestionIndex ? Color.primaryRed : Color.gray.opacity(0.3))
                            .frame(width: 8, height: 8)
                    }
                }
                
                HStack(spacing: 16) {
                    if currentQuestionIndex > 0 {
                        Button("Previous") {
                            HapticManager.shared.impact(style: .light)
                            currentQuestionIndex -= 1
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }
                    
                    Button(currentQuestionIndex == questions.count - 1 ? "Complete" : "Next") {
                        HapticManager.shared.impact(style: .medium)
                        if currentQuestionIndex == questions.count - 1 {
                            onNext()
                        } else {
                            currentQuestionIndex += 1
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.primaryRed)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }
}

// MARK: - Question Data Structure
struct QuestionData {
    let title: String
    let subtitle: String
    let type: QuestionType
}

enum QuestionType {
    case basicInfo
    case sleepSchedule
    case energyPatterns
    case lifestyleFactors
    case performanceGoals
    case workSchedule
}
