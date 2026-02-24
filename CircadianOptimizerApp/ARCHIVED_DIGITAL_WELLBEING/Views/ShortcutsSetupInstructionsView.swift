//
//  ShortcutsSetupInstructionsView.swift
//  CircadianOptimizerApp
//
//  Created for Screen Time Integration - Phase 2.2
//  Step-by-step instructions for setting up intervention shortcuts
//

import SwiftUI

struct ShortcutsSetupInstructionsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var currentStep = 0
    
    let setupSteps: [SetupStep] = [
        SetupStep(
            title: "Open Shortcuts App",
            description: "Find and open the Shortcuts app on your iPhone",
            icon: "square.grid.3x3.fill",
            instructions: [
                "Tap the Shortcuts app icon",
                "If you can't find it, swipe down and search for 'Shortcuts'"
            ]
        ),
        SetupStep(
            title: "Create Automation",
            description: "Set up an automation to intercept app launches",
            icon: "gearshape.2.fill",
            instructions: [
                "Tap the 'Automation' tab at the bottom",
                "Tap the '+' button in the top right",
                "Select 'Create Personal Automation'"
            ]
        ),
        SetupStep(
            title: "Select App Trigger",
            description: "Choose 'App' as your automation trigger",
            icon: "app.fill",
            instructions: [
                "Scroll down and tap 'App'",
                "Select 'Is Opened'",
                "Tap 'Choose' and select: \(UserPreferencesManager.shared.distractingApps.joined(separator: ", "))",
                "Tap 'Next'"
            ]
        ),
        SetupStep(
            title: "Add URL Action",
            description: "Configure the automation to notify our app which app was opened",
            icon: "bolt.fill",
            instructions: [
                "Tap 'Add Action'",
                "Search for 'Open URL'",
                "Select 'Open URL'",
                "In the URL field, enter the custom URL for your selected app (see below)",
                "Turn OFF 'Ask Before Running'",
                "Tap 'Next', then 'Done'"
            ]
        ),
        SetupStep(
            title: "All Set!",
            description: "Your smart alerts are now active",
            icon: "checkmark.circle.fill",
            instructions: [
                "Next time you open a distracting app during high-energy hours, you'll get a gentle reminder",
                "You can always adjust these settings in the Shortcuts app"
            ]
        )
    ]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Progress indicator
                ProgressView(value: Double(currentStep + 1), total: Double(setupSteps.count))
                    .tint(.primaryRed)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                
                ScrollView {
                    VStack(spacing: 24) {
                        // Current step
                        let step = setupSteps[currentStep]
                        
                        // Icon
                        Image(systemName: step.icon)
                            .font(.system(size: 60))
                            .foregroundColor(.primaryRed)
                            .padding(.top, 24)
                        
                        // Title
                        Text(step.title)
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        // Description
                        Text(step.description)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                        
                        // Enhanced icon-driven instructions
                        if currentStep == 0 {
                            // Step 1: Open Shortcuts App
                            VStack(spacing: 12) {
                                ShortcutsSetupStepRow(
                                    stepNumber: 1,
                                    icon: "square.grid.3x3.fill",
                                    iconColor: .gray,
                                    title: "Tap the Shortcuts app icon"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 2,
                                    icon: "magnifyingglass",
                                    iconColor: .blue,
                                    title: "If you can't find it, swipe down and search for 'Shortcuts'"
                                )
                            }
                            .padding(20)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal, 24)
                        } else if currentStep == 1 {
                            // Step 2: Create Automation
                            VStack(spacing: 12) {
                                ShortcutsSetupStepRow(
                                    stepNumber: 1,
                                    icon: "gearshape.2.fill",
                                    iconColor: .blue,
                                    title: "Tap the 'Automation' tab at the bottom"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 2,
                                    icon: "plus.circle.fill",
                                    iconColor: .green,
                                    title: "Tap the '+' button in the top right"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 3,
                                    icon: "person.fill",
                                    iconColor: .purple,
                                    title: "Select 'Create Personal Automation'"
                                )
                            }
                            .padding(20)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal, 24)
                        } else if currentStep == 2 {
                            // Step 3: Select App Trigger
                            VStack(spacing: 12) {
                                ShortcutsSetupStepRow(
                                    stepNumber: 1,
                                    icon: "app.fill",
                                    iconColor: .purple,
                                    title: "Scroll down and tap 'App'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 2,
                                    icon: "arrow.up.right.square.fill",
                                    iconColor: .orange,
                                    title: "Select 'Is Opened'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 3,
                                    icon: "checkmark.circle.fill",
                                    iconColor: .green,
                                    title: "Tap 'Choose' and select: \(UserPreferencesManager.shared.distractingApps.joined(separator: ", "))"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 4,
                                    icon: "arrow.right.circle.fill",
                                    iconColor: .primaryRed,
                                    title: "Tap 'Next'"
                                )
                            }
                            .padding(20)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal, 24)
                        } else if currentStep == 3 {
                            // Step 4: Add URL Action
                            VStack(spacing: 12) {
                                ShortcutsSetupStepRow(
                                    stepNumber: 1,
                                    icon: "plus.circle.fill",
                                    iconColor: .green,
                                    title: "Tap 'Add Action'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 2,
                                    icon: "magnifyingglass",
                                    iconColor: .blue,
                                    title: "Search for 'Open URL'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 3,
                                    icon: "link.circle.fill",
                                    iconColor: .orange,
                                    title: "Select 'Open URL'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 4,
                                    icon: "text.cursor",
                                    iconColor: .purple,
                                    title: "In the URL field, enter the custom URL for your selected app"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 5,
                                    icon: "xmark.circle.fill",
                                    iconColor: .red,
                                    title: "Turn OFF 'Ask Before Running'"
                                )

                                ShortcutsSetupStepRow(
                                    stepNumber: 6,
                                    icon: "checkmark.circle.fill",
                                    iconColor: .green,
                                    title: "Tap 'Next', then 'Done'"
                                )
                            }
                            .padding(20)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal, 24)
                        } else {
                            // Default fallback for other steps
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(Array(step.instructions.enumerated()), id: \.offset) { index, instruction in
                                    HStack(alignment: .top, spacing: 12) {
                                        Text("\(index + 1).")
                                            .font(.headline)
                                            .foregroundColor(.primaryRed)
                                            .frame(width: 24, alignment: .leading)

                                        Text(instruction)
                                            .font(.subheadline)
                                            .foregroundColor(.primary)

                                        Spacer()
                                    }
                                }
                            }
                            .padding(20)
                            .background(Color(.systemGray6))
                            .cornerRadius(12)
                            .padding(.horizontal, 24)
                        }

                        // URL Reference (for step 4 - Add URL Action)
                        if currentStep == 3 && step.title == "Add URL Action" {
                            URLReferenceSection()
                        }

                        // Step indicator
                        HStack(spacing: 8) {
                            ForEach(0..<setupSteps.count, id: \.self) { index in
                                Circle()
                                    .fill(index == currentStep ? Color.primaryRed : Color(.systemGray4))
                                    .frame(width: 8, height: 8)
                            }
                        }
                        .padding(.top, 16)
                    }
                }
                
                // Navigation buttons
                HStack(spacing: 16) {
                    if currentStep > 0 {
                        Button("Back") {
                            withAnimation {
                                currentStep -= 1
                            }
                        }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                    }
                    
                    Button(currentStep < setupSteps.count - 1 ? "Next" : "Done") {
                        if currentStep < setupSteps.count - 1 {
                            withAnimation {
                                currentStep += 1
                            }
                        } else {
                            // Mark setup as complete
                            userPreferences.shortcutsSetupDeclined = false
                            dismiss()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .background(Color(UIColor.systemBackground))
            }
            .navigationTitle("Setup Smart Alerts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Skip") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - URL Reference Section

struct URLReferenceSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "link.circle.fill")
                    .foregroundColor(.blue)
                Text("URL for Each App")
                    .font(.headline)
                    .fontWeight(.semibold)
                Spacer()
            }

            Text("Copy and paste the exact URL for each app:")
                .font(.caption)
                .foregroundColor(.secondary)

            ForEach(UserPreferencesManager.shared.distractingApps, id: \.self) { appName in
                AppURLRow(appName: appName)
            }
        }
        .padding(16)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(12)
        .padding(.horizontal, 24)
    }
}

struct AppURLRow: View {
    let appName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(appName)
                .font(.subheadline)
                .fontWeight(.medium)

            let urlString = "circadianoptimizer://intervention?app=\(appName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"

            Text(urlString)
                .font(.system(.caption, design: .monospaced))
                .padding(12)
                .background(Color(.systemGray5))
                .cornerRadius(8)
                .onTapGesture {
                    UIPasteboard.general.string = urlString
                    HapticManager.shared.impact(style: .light)
                }

            Text("Tap to copy")
                .font(.caption2)
                .foregroundColor(.blue)
        }
    }
}

// MARK: - Setup Step Model

struct SetupStep {
    let title: String
    let description: String
    let icon: String
    let instructions: [String]
}

// MARK: - Shortcuts Setup Step Row (matching HealthKit style)
struct ShortcutsSetupStepRow: View {
    let stepNumber: Int
    let icon: String
    let iconColor: Color
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            // Step number
            Text("\(stepNumber)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Color.primaryRed)
                .clipShape(Circle())

            // Icon
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Preview

#Preview {
    ShortcutsSetupInstructionsView()
}



