import SwiftUI

/// Work hours setup step for onboarding flow
/// Uses the same style as SleepCard in DailyRhythmView
struct OnboardingWorkHoursView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var workStartTime: Date
    @State private var workEndTime: Date
    
    init(onNext: @escaping () -> Void, onBack: @escaping () -> Void) {
        self.onNext = onNext
        self.onBack = onBack
        
        // Initialize with current user preferences or defaults
        let manager = UserPreferencesManager.shared
        _workStartTime = State(initialValue: manager.workStartTime)
        _workEndTime = State(initialValue: manager.workEndTime)
    }
    
    var body: some View {
        VStack(spacing: 24) {
            // Header with back button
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
            
            // Work Hours Card (matching SleepCard style exactly)
            WorkHoursCard(workStartTime: $workStartTime, workEndTime: $workEndTime)
            
            // Navigation buttons
            HStack(spacing: 16) {
                Button(action: onBack) {
                    Text("Back")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.gray.opacity(0.2))
                        .cornerRadius(12)
                }
                
                Button(action: {
                    // Save work hours
                    userPreferences.workStartTime = workStartTime
                    userPreferences.workEndTime = workEndTime
                    onNext()
                }) {
                    Text("Continue")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue)
                        .cornerRadius(12)
                }
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 20)
        }
    }
}

// Note: WorkHoursCard is now defined in DailyRhythmView.swift since work hours
// is embedded as a swipeable card within the DailyRhythmView

