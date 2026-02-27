//
//  ShortcutsSetupPromptView.swift
//  CircadianOptimizerApp
//
//  Created for Screen Time Integration - Phase 2.2
//  Post-onboarding prompt to set up intervention shortcuts
//

import SwiftUI

struct ShortcutsSetupPromptView: View {
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @Environment(\.dismiss) var dismiss
    let completedBlock: FocusBlock
    @State private var showingSetupInstructions = false
    
    var body: some View {
        ZStack {
            // Semi-transparent background
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    handleMaybeLater()
                }
            
            VStack(spacing: 24) {
                // Celebration first
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.emeraldGreen)
                
                Text("First Block Complete! 🎉")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("You just completed a HIGH ENERGY focus block at \(completedBlock.startTime.formatted(date: .omitted, time: .shortened))")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Divider()
                    .padding(.horizontal)
                
                // The ask
                VStack(spacing: 12) {
                    Text("Want help protecting your peak energy time?")
                        .font(.headline)
                    
                    Text("I can gently remind you when you try to open \(formattedAppList()) during high-energy hours.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                // Preview of intervention
                InterventionPreviewCard()
                    .padding(.horizontal, 24)
                
                Text("Setup takes about 2 minutes")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                // Action buttons
                VStack(spacing: 12) {
                    Button {
                        showingSetupInstructions = true
                    } label: {
                        Text("Set Up Smart Alerts")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.primaryRed)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    
                    Button {
                        handleMaybeLater()
                    } label: {
                        Text("Maybe Later")
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.systemGray6))
                            .foregroundColor(.primary)
                            .cornerRadius(12)
                    }
                    
                    Button("No Thanks") {
                        handleNoThanks()
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                .padding(.horizontal, 24)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(Color(UIColor.systemBackground))
                    .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 10)
            )
            .padding(.horizontal, 24)
        }
        .sheet(isPresented: $showingSetupInstructions) {
            ShortcutsSetupInstructionsView()
        }
    }
    
    // MARK: - Helper Methods
    
    private func formattedAppList() -> String {
        let apps = userPreferences.distractingApps
        if apps.isEmpty {
            return "distracting apps"
        } else if apps.count == 1 {
            return apps[0]
        } else if apps.count == 2 {
            return apps.joined(separator: " and ")
        } else {
            let allButLast = apps.dropLast().joined(separator: ", ")
            return "\(allButLast), and \(apps.last!)"
        }
    }
    
    private func handleMaybeLater() {
        dismiss()
    }
    
    private func handleNoThanks() {
        userPreferences.shortcutsSetupDeclined = true
        dismiss()
    }
}

// MARK: - Intervention Preview Card

struct InterventionPreviewCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundColor(.orange)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Peak Energy Detected!")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Text("This is your high-energy time")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            Text("Perfect for deep work, not scrolling Instagram.")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            HStack(spacing: 12) {
                Button("Create Focus Block") {}
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.primaryRed)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                
                Button("Continue to App") {}
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5))
                    .foregroundColor(.primary)
                    .cornerRadius(8)
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Preview

#Preview {
    ShortcutsSetupPromptView(
        completedBlock: FocusBlock(
            title: "Deep Work",
            startTime: Date(),
            duration: 90 * 60,
            tcmPhase: "Spleen",
            type: .deepWork
        )
    )
}



