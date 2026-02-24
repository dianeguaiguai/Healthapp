//
//  InterventionView.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//  Main intervention UI that appears when users try to open distracting apps
//

import SwiftUI

// MARK: - Main Intervention View

struct InterventionView: View {
    @ObservedObject var interventionHandler = InterventionHandler.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showContinueButton = false

    var body: some View {
        if interventionHandler.isRedirecting {
            // Show redirecting state when no focus block is active
            ZStack {
                Color.black.opacity(0.8)
                    .ignoresSafeArea()

                VStack(spacing: 20) {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(1.5)

                    Text("Redirecting...")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                }
            }
            .transition(.opacity)
        } else if interventionHandler.showInterventionView,
           let context = interventionHandler.currentIntervention {
            ZStack {
                // Dark overlay
                Color.black.opacity(0.8)
                    .ignoresSafeArea()

                // Intervention content
                VStack(spacing: 24) {
                    // App icon and message focused on distraction
                    VStack(spacing: 16) {
                        Image(systemName: "apps.iphone")
                            .font(.system(size: 60))
                            .foregroundColor(.primaryRed)

                        Text("Don't Get Distracted")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)

                        Text("You're in the middle of a focus block. Stay focused on your goal.")
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    // Always show breathing exercise intervention
                    InterventionContentView(
                        intervention: context.intervention,
                        onCompleted: { showContinueButton = true }
                    )

                    // Action buttons
                    VStack(spacing: 12) {
                        Button("I'll Focus Instead") {
                            interventionHandler.recordSave()
                            HapticManager.shared.notification(type: .success)
                        }
                        .buttonStyle(FocusPrimaryButtonStyle())

                        if showContinueButton {
                            Button("Continue to \(context.appName)") {
                                interventionHandler.recordBypass()
                                // HYBRID ARCHITECTURE: Use extension approach to prevent infinite loops
                                interventionHandler.openTargetAppViaExtension(context.appName)
                                HapticManager.shared.impact(style: .medium)
                            }
                            .buttonStyle(SecondaryButtonStyle())
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: showContinueButton)
                    .padding(.horizontal, 24)
                }
                .padding(24)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
            .animation(.easeInOut(duration: 0.3), value: interventionHandler.showInterventionView)
            .onAppear {
                // Reset state when intervention appears
                showContinueButton = false
            }
            .onChange(of: interventionHandler.currentIntervention?.id) { _ in
                // Reset state when a new intervention is shown
                showContinueButton = false
            }
        }
    }
}

// MARK: - Energy Level Indicator

struct EnergyLevelIndicator: View {
    let energyLevel: EnergyLevel

    var body: some View {
        HStack(spacing: 12) {
            Text(energyLevel.emoji)
                .font(.title)

            VStack(alignment: .leading, spacing: 4) {
                Text(energyLevel.rawValue)
                    .font(.headline)
                    .foregroundColor(energyLevel.color)

                Text("Energy Period")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(energyLevel.color.opacity(0.1))
                .strokeBorder(energyLevel.color.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Intervention Content View

struct InterventionContentView: View {
    let intervention: InterventionType
    let onCompleted: () -> Void

    var body: some View {
        switch intervention {
        case .breathingExercise:
            InterventionBreathingView(onCompleted: onCompleted)
        case .delayTimer:
            InterventionDelayView(onCompleted: onCompleted)
        case .simpleReminder:
            InterventionReminderView(onCompleted: onCompleted)
        }
    }
}

// MARK: - Breathing Exercise View

struct InterventionBreathingView: View {
    let onCompleted: () -> Void
    @State private var isBreathing = false
    @State private var breathingProgress: CGFloat = 0
    @State private var breathingTimer: Timer?
    @State private var timeRemaining = 15

    var body: some View {
        VStack(spacing: 20) {
            Text("Take 3 Deep Breaths")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            // Breathing circle animation
            ZStack {
                Circle()
                    .stroke(Color.blue.opacity(0.3), lineWidth: 3)
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 120, height: 120)
                    .scaleEffect(isBreathing ? 1.2 : 0.8)
                    .animation(
                        Animation.easeInOut(duration: 4.0)
                            .repeatForever(autoreverses: true),
                        value: isBreathing
                    )

                Text(isBreathing ? "Breathe In" : "Breathe Out")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }

            Text("\(timeRemaining)s remaining")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .onAppear {
            startBreathingExercise()
        }
        .onDisappear {
            breathingTimer?.invalidate()
        }
    }

    private func startBreathingExercise() {
        isBreathing = true
        breathingTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            timeRemaining -= 1
            if timeRemaining <= 0 {
                breathingTimer?.invalidate()
                onCompleted() // Notify that breathing exercise is complete
            }
        }
    }
}

// MARK: - Delay Timer View

struct InterventionDelayView: View {
    let onCompleted: () -> Void
    @State private var timeRemaining = 10
    @State private var timer: Timer?

    var body: some View {
        VStack(spacing: 20) {
            Text("Wait a Moment")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            // Countdown circle
            ZStack {
                Circle()
                    .stroke(Color.orange.opacity(0.3), lineWidth: 8)
                    .frame(width: 100, height: 100)

                Circle()
                    .trim(from: 0, to: CGFloat(10 - timeRemaining) / 10.0)
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 100, height: 100)
                    .animation(.linear(duration: 1.0), value: timeRemaining)

                Text("\(timeRemaining)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.orange)
            }

            Text("Take this time to consider if this app aligns with your current goals")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            timer?.invalidate()
        }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if timeRemaining > 0 {
                timeRemaining -= 1
            } else {
                timer?.invalidate()
                onCompleted() // Notify that delay timer is complete
            }
        }
    }
}

// MARK: - Simple Reminder View

struct InterventionReminderView: View {
    let onCompleted: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lightbulb.fill")
                .font(.system(size: 40))
                .foregroundColor(.yellow)

            Text("Gentle Reminder")
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(.white)

            Text("You're in a low energy period. Consider if this is the best time to engage with distracting content.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .onAppear {
            // Simple reminder completes immediately
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                onCompleted()
            }
        }
    }
}

// MARK: - Button Styles

struct FocusPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.green)
                    .opacity(configuration.isPressed ? 0.8 : 1.0)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                    .fill(Color.clear)
                    .opacity(configuration.isPressed ? 0.5 : 1.0)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview {
    InterventionView()
        .environmentObject(InterventionHandler.shared)
}