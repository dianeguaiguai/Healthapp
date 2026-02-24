//
//  DelayTimerView.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import SwiftUI

struct DelayTimerView: View {
    let duration: Int // Duration in seconds
    @Binding var isComplete: Bool
    
    @State private var countdown: Int
    @State private var timer: Timer?
    
    init(duration: Int, isComplete: Binding<Bool>) {
        self.duration = duration
        self._isComplete = isComplete
        self._countdown = State(initialValue: duration)
    }
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Take a Moment")
                .font(.headline)
                .foregroundColor(.primary)
            
            // Circular countdown timer
            ZStack {
                // Background circle
                Circle()
                    .stroke(lineWidth: 12)
                    .opacity(0.2)
                    .foregroundColor(.blue)
                    .frame(width: 140, height: 140)
                
                // Progress circle
                Circle()
                    .trim(from: 0.0, to: CGFloat(countdown) / CGFloat(duration))
                    .stroke(style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
                    .foregroundColor(.blue)
                    .rotationEffect(Angle(degrees: 270.0))
                    .animation(.linear(duration: 1.0), value: countdown)
                    .frame(width: 140, height: 140)
                
                // Countdown number
                VStack(spacing: 4) {
                    Text("\(countdown)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    
                    Text("seconds")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .frame(height: 160)
            
            // Message
            Text("This brief pause helps you make mindful choices")
                .font(.subheadline)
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
            if countdown > 0 {
                countdown -= 1
                
                // Haptic feedback at milestones
                if countdown == 5 || countdown == 3 || countdown == 1 {
                    HapticManager.shared.impact(style: .light)
                }
            } else {
                // Timer complete
                timer?.invalidate()
                withAnimation(.spring()) {
                    isComplete = true
                }
                HapticManager.shared.notification(type: .success)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    DelayTimerView(duration: 10, isComplete: .constant(false))
        .padding()
        .background(Color(.systemBackground))
}



