//
//  QuickSetupView.swift
//  CircadianOptimizerApp
//
//  Combined name and age setup screen
//

import SwiftUI

// MARK: - Quick Setup View
struct QuickSetupView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    
    @FocusState private var isNameFocused: Bool
    @State private var selectedAgeRange: String? = nil
    @State private var selectedBiologicalSex: String? = nil

    // Age range options
    static let ageRanges = ["18-25", "26-35", "36-45", "46-55", "56-65", "65+"]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Header
                HStack {
                    Button(action: onBack) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 40, height: 40)
                            .shadow(radius: 4)
                            .overlay(
                                Image(systemName: "chevron.left")
                                    .foregroundColor(.primary)
                            )
                    }
                    Spacer()
                }
                .padding(.horizontal)
                
                // Progress badge
                Text("\(Int(progressPercentage))% Complete")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(Color.purple)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.purple.opacity(0.2))
                    .cornerRadius(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                
                // Title
                VStack(alignment: .leading, spacing: 8) {
                    Text("Let's build your profile")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("Tell us a bit about yourself")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                
                // Name input
                VStack(alignment: .leading, spacing: 8) {
                    Text("What should we call you?")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    TextField("Your name", text: $onboardingManager.userName)
                        .textFieldStyle(RoundedTextFieldStyle())
                        .focused($isNameFocused)
                        .autocapitalization(.words)
                        .disableAutocorrection(true)
                    
                    if onboardingManager.userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Name is required")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal)
                
                // Age range
                VStack(alignment: .leading, spacing: 8) {
                    Text("Age Range")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 8) {
                        ForEach(QuickSetupView.ageRanges, id: \.self) { range in
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    selectedAgeRange = range
                                    // Convert age range to specific age and save
                                    if let age = convertAgeRangeToAge(range) {
                                        onboardingManager.userAge = age
                                    }
                                }
                                HapticManager.shared.impact(style: .light)
                            }) {
                                Text(range)
                                    .fontWeight(selectedAgeRange == range ? .semibold : .regular)
                                    .foregroundColor(selectedAgeRange == range ? Color.purple : .primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        selectedAgeRange == range ?
                                        Color.purple.opacity(0.1) : Color.clear
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(
                                                selectedAgeRange == range ? Color.purple : Color.gray.opacity(0.3),
                                                lineWidth: 2
                                            )
                                    )
                                    .cornerRadius(12)
                            }
                        }
                    }
                    
                    if selectedAgeRange == nil {
                        Text("Age range is required")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal)

                // Biological sex
                VStack(alignment: .leading, spacing: 8) {
                    Text("Biological sex")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    HStack(spacing: 10) {
                        ForEach(["Male", "Female", "Prefer not to say"], id: \.self) { option in
                            Button(action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    selectedBiologicalSex = option
                                    onboardingManager.biologicalSex = option.lowercased()
                                        .replacingOccurrences(of: " ", with: "")
                                }
                                HapticManager.shared.impact(style: .light)
                            }) {
                                Text(option)
                                    .font(.subheadline)
                                    .fontWeight(selectedBiologicalSex == option ? .semibold : .regular)
                                    .foregroundColor(selectedBiologicalSex == option ? .purple : .primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(selectedBiologicalSex == option ? Color.purple.opacity(0.1) : Color.clear)
                                    .overlay(RoundedRectangle(cornerRadius: 12)
                                        .stroke(selectedBiologicalSex == option ? Color.purple : Color.gray.opacity(0.3),
                                                lineWidth: 2))
                                    .cornerRadius(12)
                            }
                        }
                    }
                    if selectedBiologicalSex == nil {
                        Text("Required")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
                .padding(.horizontal)

                // Continue button
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onboardingManager.saveEssentialData()
                    onNext()
                }) {
                    Text("Continue")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            isQuickSetupComplete ?
                            LinearGradient(
                                colors: [Color.primaryRed, Color.blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            ) :
                            LinearGradient(
                                colors: [Color.gray.opacity(0.5), Color.gray.opacity(0.5)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(16)
                        .shadow(radius: isQuickSetupComplete ? 8 : 0)
                }
                .disabled(!isQuickSetupComplete)
                .opacity(isQuickSetupComplete ? 1.0 : 0.5)
                .padding(.horizontal)
                .padding(.bottom, 40)
            }
            .padding(.vertical)
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .onAppear {
            // Pre-fill age range if age is already set
            if let existingAge = onboardingManager.userAge {
                selectedAgeRange = convertAgeToAgeRange(existingAge)
            }
            // Pre-fill biological sex if already set
            if !onboardingManager.biologicalSex.isEmpty {
                switch onboardingManager.biologicalSex {
                case "male":   selectedBiologicalSex = "Male"
                case "female": selectedBiologicalSex = "Female"
                default:       selectedBiologicalSex = "Prefer not to say"
                }
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var progressPercentage: Double {
        let totalSteps = OnboardingStep.allCases.count - 1 // Exclude videoDemo
        let currentStep = onboardingManager.currentStep
        return (Double(currentStep) / Double(totalSteps)) * 100
    }
    
    private var isQuickSetupComplete: Bool {
        let hasName = !onboardingManager.userName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasAge  = selectedAgeRange != nil
        let hasSex  = selectedBiologicalSex != nil
        return hasName && hasAge && hasSex
    }
    
    // MARK: - Helper Functions
    
    /// Convert age range string to specific age (midpoint)
    /// Examples: "18-25" → 21, "26-35" → 30, "65+" → 70
    private func convertAgeRangeToAge(_ range: String) -> Int? {
        if range == "65+" {
            return 70 // Use 70 as midpoint for 65+
        }
        
        let components = range.components(separatedBy: "-")
        guard components.count == 2,
              let min = Int(components[0]),
              let max = Int(components[1]) else {
            return nil
        }
        
        // Calculate midpoint
        return (min + max) / 2
    }
    
    /// Convert specific age back to age range (for pre-filling)
    private func convertAgeToAgeRange(_ age: Int) -> String? {
        if age >= 65 {
            return "65+"
        } else if age >= 56 {
            return "56-65"
        } else if age >= 46 {
            return "46-55"
        } else if age >= 36 {
            return "36-45"
        } else if age >= 26 {
            return "26-35"
        } else if age >= 18 {
            return "18-25"
        }
        return nil
    }
}

// MARK: - Rounded Text Field Style
struct RoundedTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding()
            .background(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(12)
    }
}

