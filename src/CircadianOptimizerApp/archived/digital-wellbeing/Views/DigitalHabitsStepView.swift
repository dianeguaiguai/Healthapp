//
//  DigitalHabitsStepView.swift
//  CircadianOptimizerApp
//
//  Created for Screen Time Integration - Phase 2.1
//  Allows users to select distracting apps (Shortcuts setup is deferred)
//

import SwiftUI

struct DigitalHabitsStepView: View {
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var selectedApps: Set<String> = []
    @State private var showingSetupGuide = false
    @State private var shortcutsSetupCompleted = false
    let onNext: () -> Void
    let onBack: () -> Void
    
    // Top 12 social media apps from App Store
    let commonDistractions: [DistractionApp] = [
        DistractionApp(name: "Instagram", icon: "camera.viewfinder", category: .social),
        DistractionApp(name: "TikTok", icon: "play.rectangle.fill", category: .social),
        DistractionApp(name: "Facebook", icon: "person.2.fill", category: .social),
        DistractionApp(name: "Snapchat", icon: "camera.circle.fill", category: .social),
        DistractionApp(name: "X", icon: "x.circle.fill", category: .social),
        DistractionApp(name: "WhatsApp", icon: "bubble.left.and.bubble.right.fill", category: .social),
        DistractionApp(name: "WeChat", icon: "message.circle.fill", category: .social),
        DistractionApp(name: "RedNote", icon: "square.fill", category: .social),
        DistractionApp(name: "Telegram", icon: "airplane.circle.fill", category: .social),
        DistractionApp(name: "Discord", icon: "bubble.left.and.exclamationmark.bubble.right.fill", category: .social),
        DistractionApp(name: "LinkedIn", icon: "building.2.fill", category: .social),
        DistractionApp(name: "Pinterest", icon: "pin.circle.fill", category: .social),
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(userPreferences.currentStep) of 10")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: userPreferences.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    // Header
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Which apps distract you?")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)

                        Text("Select the apps that tend to pull you away from focused work. I'll help you protect your peak energy time.")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }

                    // App selection grid
                    LazyVGrid(columns: [
                        GridItem(.adaptive(minimum: 100), spacing: 16)
                    ], spacing: 16) {
                        ForEach(commonDistractions) { app in
                            AppSelectionCard(
                                app: app,
                                isSelected: selectedApps.contains(app.name)
                            ) {
                                if selectedApps.contains(app.name) {
                                    selectedApps.remove(app.name)
                                } else {
                                    selectedApps.insert(app.name)
                                }
                            }
                        }
                    }

                    // Digital Wellbeing Status Card (simplified version)
                    if !selectedApps.isEmpty {
                        DigitalWellbeingOnboardingStatusCard(
                            selectedApps: Array(selectedApps),
                            shortcutsSetupCompleted: shortcutsSetupCompleted,
                            onShowSetupGuide: { showingSetupGuide = true }
                        )
                    }

                    // Info box (if no apps selected)
                    if selectedApps.isEmpty {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Smart Alerts")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)

                                Text("Select apps above to set up smart alerts that protect your focus time")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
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
                        // Save selected apps to UserDefaults
                        userPreferences.distractingApps = Array(selectedApps)
                        HapticManager.shared.notification(type: .success)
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
                                .fill(Color.primaryRed)
                                .shadow(color: Color.primaryRed.opacity(0.3), radius: 8, x: 0, y: 4)
                        )
                    }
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
        .sheet(isPresented: $showingSetupGuide) {
            NavigationView {
                SmartAlertsSetupInterface(
                    selectedApps: Array(selectedApps),
                    isOnboarding: true
                )
            }
        }
        .onAppear {
            // Load previously selected apps if any
            selectedApps = Set(userPreferences.distractingApps)
            // Check shortcuts setup status through intervention detection
            refreshShortcutsStatus()
        }
        .onChange(of: selectedApps) { _ in
            // Auto-save when apps change
            userPreferences.distractingApps = Array(selectedApps)
            // Refresh status when apps change
            refreshShortcutsStatus()
        }
    }

    private func refreshShortcutsStatus() {
        // Check if any selected apps have been validated through intervention logging
        let hasAnyValidatedShortcuts = selectedApps.contains { app in
            // Check if shortcut has been triggered (intervention logged)
            let hasTriggeredIntervention = !DistractionManager.shared.distractions.filter {
                $0.appName == app && $0.source == .wellbeing
            }.isEmpty

            // Check manual completion or validation flags
            let manuallyCompleted = UserDefaults.standard.bool(forKey: "manualShortcutSetup_\(app)")
            let validatedThroughUse = UserDefaults.standard.bool(forKey: "shortcutValidated_\(app)")

            return hasTriggeredIntervention || manuallyCompleted || validatedThroughUse
        }

        shortcutsSetupCompleted = hasAnyValidatedShortcuts || UserDefaults.standard.bool(forKey: "onboardingShortcutsCompleted")
    }
}


// MARK: - Digital Wellbeing Onboarding Status Card
struct DigitalWellbeingOnboardingStatusCard: View {
    let selectedApps: [String]
    let shortcutsSetupCompleted: Bool
    let onShowSetupGuide: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Image(systemName: "apps.iphone")
                    .font(.title2)
                    .foregroundColor(.primaryRed)

                Text("Digital Wellbeing")
                    .font(.headline)
                    .fontWeight(.semibold)

                Spacer()

                Button("Settings") {
                    onShowSetupGuide()
                    HapticManager.shared.impact(style: .light)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            // Status Summary
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Distracting Apps")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("\(selectedApps.count) apps configured")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("Smart Alerts")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack(spacing: 4) {
                        Image(systemName: shortcutsSetupCompleted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(shortcutsSetupCompleted ? .green : .orange)

                        Text(shortcutsSetupCompleted ? "Active" : "Setup Required")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(shortcutsSetupCompleted ? .green : .orange)
                    }
                }
            }

            // Setup Prompt
            if !shortcutsSetupCompleted {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.yellow)

                    Text("Tap 'Settings' above to set up smart alerts. You can continue and complete this later.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(Color.yellow.opacity(0.1))
                .cornerRadius(8)
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}



// MARK: - Preview

#Preview {
    DigitalHabitsStepView(
        onNext: {},
        onBack: {}
    )
}



