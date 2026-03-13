import Foundation
import SwiftUI

/// Intermittent Fasting setup step for onboarding flow
struct OnboardingIntermittentFastingStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared
    @State private var selectedProtocol: FastingProtocol? = nil
    @State private var eatingWindowStartHour: Int = 12
    @State private var eatingWindowStartMinute: Int = 0
    @State private var showingTimePicker = false
    
    private let calendar = Calendar.current
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(userPreferences.currentStep) of 13")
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
                        Text("Eating Schedule")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Text("Set up intermittent fasting to optimize your eating window for energy and productivity")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                    
                    // Optional setup
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                            
                            Text("This is optional. You can continue without setting up and configure it later in Settings.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                    
                    // Eating Window Timing (simplified - set time first)
                    VStack(alignment: .leading, spacing: 16) {
                        Text("When do you prefer to start eating?")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            VStack(alignment: .leading, spacing: 16) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Start Time")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        
                                        let previewDate = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? Date()
                                        Text(previewDate, style: .time)
                                            .font(.title3)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.orange)
                                    }
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        showingTimePicker = true
                                        HapticManager.shared.impact(style: .light)
                                    }) {
                                        HStack {
                                            Image(systemName: "clock.fill")
                                            Text("Change")
                                        }
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(Color.orange)
                                        .cornerRadius(10)
                                    }
                                }
                                
                                Text("Your eating window will start at this time each day. You can adjust this later.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(20)
                        }
                    }
                    
                    // Protocol Selection (simplified)
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Choose a Protocol (Optional)")
                            .font(.headline)
                        
                        VStack(spacing: 12) {
                            ForEach(FastingProtocol.allCases.filter { $0 != .custom && $0 != .fiveTwo }, id: \.self) { fastingProtocol in
                                ProtocolOptionCard(
                                    fastingProtocol: fastingProtocol,
                                    isSelected: selectedProtocol == fastingProtocol,
                                    action: {
                                        HapticManager.shared.impact(style: .medium)
                                        selectedProtocol = fastingProtocol
                                        configureProtocol(fastingProtocol)
                                    }
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 24)
                .padding(.bottom, 24)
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
                        // If protocol selected, configure it; otherwise just continue
                        if let fastingProtocol = selectedProtocol {
                            configureProtocol(fastingProtocol)
                            HapticManager.shared.notification(type: .success)
                        }
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            Text("Continue")
                            if let fastingProtocol = selectedProtocol {
                                Text("(\(fastingProtocol.rawValue))")
                                    .font(.caption)
                                    .opacity(0.8)
                            }
                            Image(systemName: "arrow.right")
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
        .sheet(isPresented: $showingTimePicker) {
            EatingWindowTimePickerSheet(
                selectedHour: $eatingWindowStartHour,
                selectedMinute: $eatingWindowStartMinute,
                onSave: {
                    // Time will be used when protocol is selected
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
    }
    
    // MARK: - Protocol Option Card
    private struct ProtocolOptionCard: View {
        let fastingProtocol: FastingProtocol
        let isSelected: Bool
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 16) {
                    // Selection indicator
                    ZStack {
                        Circle()
                            .stroke(isSelected ? Color.primaryRed : Color.gray.opacity(0.3), lineWidth: 2)
                            .frame(width: 24, height: 24)
                        
                        if isSelected {
                            Circle()
                                .fill(Color.primaryRed)
                                .frame(width: 16, height: 16)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(fastingProtocol.rawValue)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(protocolDescription)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                    
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.primaryRed)
                            .font(.title3)
                    }
                }
                .padding(16)
                .background(isSelected ? Color.primaryRed.opacity(0.1) : Color(.systemGray6))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
        }
        
        private var protocolDescription: String {
            switch fastingProtocol {
            case .sixteenEight:
                return "Fast for 16 hours, eat within 8 hours. Most popular for beginners."
            case .eighteenSix:
                return "Fast for 18 hours, eat within 6 hours. Moderate challenge."
            case .twentyFour:
                return "Fast for 20 hours, eat within 4 hours. Advanced protocol."
            case .omad:
                return "One Meal A Day. Fast for 23 hours, eat within 1 hour."
            case .custom, .fiveTwo:
                return ""
            }
        }
    }
    
    // MARK: - Helper Functions
    private func configureProtocol(_ fastingProtocol: FastingProtocol) {
        // Use the time set in UI, or default to 12:00
        let startTime = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? 
                       calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()

        // Persist as preferred meal start so standard (non-IF) meal timing matches onboarding choice
        UserPreferencesManager.shared.preferredMealStartTime = startTime

        fastingManager.setProtocol(fastingProtocol, eatingWindowStart: startTime)
        
        // Schedule notifications if permissions are granted
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            NotificationManager.shared.scheduleSmartNotifications()
        }
    }
}

// MARK: - Preview
struct OnboardingIntermittentFastingStepView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingIntermittentFastingStepView(
            onNext: {},
            onBack: {}
        )
    }
}

