import Foundation
import SwiftUI

// MARK: - AgeStepView
struct AgeStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    
    @State private var ageText: String = ""
    @State private var selectedAge: Int? = nil

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of \(OnboardingStep.allCases.count - 1)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            // Question
            VStack(alignment: .leading, spacing: 24) {
                Text("What's your age?")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primary)
                
                // Explanation
                VStack(alignment: .leading, spacing: 8) {
                    Text("We use your age to calculate your target heart rate zones for exercise intensity tracking.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Text("This helps us classify your workouts as moderate or vigorous based on American Heart Association guidelines, so you can track progress toward your weekly activity goals (150 min moderate or 75 min vigorous).")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)

                // Age Input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Age")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    TextField("Enter your age", text: $ageText)
                        .font(.title3)
                        .keyboardType(.numberPad)
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color(.systemGray6))
                        )
                        .onChange(of: ageText) { newValue in
                            // Filter to only allow numbers
                            let filtered = newValue.filter { $0.isNumber }
                            if filtered != newValue {
                                ageText = filtered
                            }
                            
                            // Update selected age
                            if let age = Int(filtered), onboardingManager.isValidAge(age) {
                                selectedAge = age
                            } else {
                                selectedAge = nil
                            }
                        }
                    
                    if let age = selectedAge {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Age: \(age) years")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                    } else if !ageText.isEmpty {
                        HStack {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundColor(.orange)
                            Text("Please enter a valid age (13-120)")
                                .font(.caption)
                                .foregroundColor(.orange)
                        }
                    }
                }
            }
            .padding(.horizontal, 32)

            Spacer()

            // Back and Continue Buttons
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
                        if let age = selectedAge {
                            onboardingManager.userAge = age
                            onboardingManager.saveEssentialData()
                            HapticManager.shared.notification(type: .success)
                            onNext()
                        }
                    }) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(canContinue ? Color.primaryRed : Color.gray)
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
        .onAppear {
            // Pre-fill with existing age if available
            if let existingAge = onboardingManager.userAge {
                ageText = String(existingAge)
                selectedAge = existingAge
            }
        }
    }

    private var canContinue: Bool {
        selectedAge != nil && onboardingManager.isValidAge(selectedAge!)
    }
}

