import Foundation
import SwiftUI

/// Manual sleep schedule setup step for onboarding flow (shown when no HealthKit sleep data found)
struct OnboardingManualSleepScheduleView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var wakeTime: Date
    @State private var sleepTime: Date
    @State private var hasSaved = false
    
    init(onNext: @escaping () -> Void, onBack: @escaping () -> Void) {
        self.onNext = onNext
        self.onBack = onBack
        
        // Initialize with current user preferences or defaults
        let manager = UserPreferencesManager.shared
        _wakeTime = State(initialValue: manager.wakeTime)
        _sleepTime = State(initialValue: manager.sleepTime)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(userPreferences.currentStep) of 14")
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
                        Text("Set Your Sleep Schedule")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Text("Tell us your typical wake and sleep times. This helps us optimize your daily schedule.")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                    
                    // Info box
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Why We Need This")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                
                                Text("Your sleep schedule helps us align meal timing, focus blocks, and energy recommendations with your circadian rhythm.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                    
                    // Sleep Schedule Setup
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sleep Schedule")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            VStack(spacing: 24) {
                                // Wake Time
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Image(systemName: "sunrise.fill")
                                            .foregroundColor(.orange)
                                            .font(.title3)
                                        
                                        Text("Wake Time")
                                            .font(.headline)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                    }
                                    
                                    DatePicker(
                                        "",
                                        selection: $wakeTime,
                                        displayedComponents: .hourAndMinute
                                    )
                                    .labelsHidden()
                                    .datePickerStyle(.wheel)
                                    .frame(height: 120)
                                }
                                
                                Divider()
                                
                                // Sleep Time
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Image(systemName: "moon.fill")
                                            .foregroundColor(.blue)
                                            .font(.title3)
                                        
                                        Text("Sleep Time")
                                            .font(.headline)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                    }
                                    
                                    DatePicker(
                                        "",
                                        selection: $sleepTime,
                                        displayedComponents: .hourAndMinute
                                    )
                                    .labelsHidden()
                                    .datePickerStyle(.wheel)
                                    .frame(height: 120)
                                }
                            }
                            .padding(20)
                        }
                        
                        // Duration display
                        HStack {
                            Image(systemName: "bed.double.fill")
                                .foregroundColor(.purple)
                            
                            Text("Sleep Duration: \(calculateSleepDuration())")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Spacer()
                        }
                        .padding()
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            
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
                        // Save the schedule
                        userPreferences.wakeTime = wakeTime
                        userPreferences.sleepTime = sleepTime
                        userPreferences.saveEssentialData()
                        
                        HapticManager.shared.notification(type: .success)
                        hasSaved = true
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            onNext()
                        }
                    }) {
                        HStack(spacing: 8) {
                            if hasSaved {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Saved")
                            } else {
                                Text("Continue")
                                Image(systemName: "arrow.right")
                            }
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.primaryRed)
                        .cornerRadius(14)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
                .background(Color(UIColor.systemBackground))
            }
        }
    }
    
    // MARK: - Helper Functions
    private func calculateSleepDuration() -> String {
        let calendar = Calendar.current
        let wakeComponents = calendar.dateComponents([.hour, .minute], from: wakeTime)
        let sleepComponents = calendar.dateComponents([.hour, .minute], from: sleepTime)
        
        guard let wakeHour = wakeComponents.hour,
              let wakeMinute = wakeComponents.minute,
              let sleepHour = sleepComponents.hour,
              let sleepMinute = sleepComponents.minute else {
            return "Calculating..."
        }
        
        // Calculate sleep duration (handle cross-midnight)
        var hours = wakeHour - sleepHour
        var minutes = wakeMinute - sleepMinute
        
        if minutes < 0 {
            minutes += 60
            hours -= 1
        }
        
        if hours < 0 {
            hours += 24
        }
        
        return String(format: "%d hours %d minutes", hours, minutes)
    }
}

// MARK: - Preview
struct OnboardingManualSleepScheduleView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingManualSleepScheduleView(
            onNext: {},
            onBack: {}
        )
    }
}

