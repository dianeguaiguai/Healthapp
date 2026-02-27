//
//  BreathingExerciseView.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import SwiftUI

struct BreathingExerciseView: View {
    @Binding var isComplete: Bool
    @State private var scale: CGFloat = 1.0
    @State private var phase: BreathingPhase = .inhale
    @State private var countdown = 15 // Total duration: 15 seconds
    @State private var timer: Timer?
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Take a Mindful Breath")
                .font(.headline)
                .foregroundColor(.primary)
            
            // Breathing circle animation
            ZStack {
                // Outer glow
                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [
                                Color.accentColor.opacity(0.3),
                                Color.accentColor.opacity(0.0)
                            ]),
                            center: .center,
                            startRadius: 50,
                            endRadius: 100
                        )
                    )
                    .frame(width: 200, height: 200)
                    .scaleEffect(scale)
                    .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: scale)
                
                // Main circle
                Circle()
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.accentColor.opacity(0.8),
                                Color.purple.opacity(0.8)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)
                    .scaleEffect(scale)
                    .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: scale)
                
                // Phase text
                VStack(spacing: 4) {
                    Text(phase.rawValue)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                    
                    Text("\(countdown)s")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.8))
                }
            }
            .frame(height: 220)
            
            // Instructions
            Text(phase.instruction)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .onAppear {
            startBreathingCycle()
        }
        .onDisappear {
            timer?.invalidate()
        }
    }
    
    private func startBreathingCycle() {
        // Start with inhale
        scale = 1.5

        // Create countdown timer
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            countdown -= 1

            // Update breathing phase based on time
            switch countdown {
            case 11...15:
                phase = .inhale
                scale = 1.5
            case 7...10:
                phase = .hold
                scale = 1.5
            case 1...6:
                phase = .exhale
                scale = 1.0
            case 0:
                // Complete
                timer?.invalidate()
                withAnimation(.spring()) {
                    isComplete = true
                }
                HapticManager.shared.notification(type: .success)
            default:
                break
            }
        }
    }
}

enum BreathingPhase: String {
    case inhale = "Breathe In"
    case hold = "Hold"
    case exhale = "Breathe Out"
    
    var instruction: String {
        switch self {
        case .inhale:
            return "Slowly breathe in through your nose"
        case .hold:
            return "Hold your breath comfortably"
        case .exhale:
            return "Slowly breathe out through your mouth"
        }
    }
}

// MARK: - Preview

#Preview {
    BreathingExerciseView(isComplete: .constant(false))
        .padding()
        .background(Color(.systemBackground))
}



