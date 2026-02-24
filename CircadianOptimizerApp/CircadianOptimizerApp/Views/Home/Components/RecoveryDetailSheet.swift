import SwiftUI

// MARK: - Recovery Detail Sheet
/// Triggers the recovery session UI (same as smart suggestions)
struct RecoveryDetailSheet: View {
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowRecoverySession: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        // This sheet doesn't show content - it immediately triggers the recovery session
        // The actual RecoverySessionView will be shown by MainAppView
        Color.clear
            .onAppear {
                triggerRecoverySession()
            }
    }
    
    private func triggerRecoverySession() {
        let currentTime = Date()
        
        // Get recovery trigger from RecoveryIntelligenceService
        let recoveryService = RecoveryIntelligenceService(
            focusBlockManager: focusBlockManager,
            energyProfileManager: EnergyDataManager.shared,
            recoveryTrackingService: recoveryTrackingService,
            currentTime: currentTime
        )
        
        let recoveryTriggers = recoveryService.getRecoverySuggestions()
        
        // Use the first trigger if available, otherwise create a default one
        let trigger: RecoveryTrigger
        if let firstTrigger = recoveryTriggers.first {
            trigger = firstTrigger
        } else {
            // Create a default recovery trigger for manual break requests
            let defaultActivities = [
                // Physiological Recovery
                RecoveryActivity(
                    name: "Meditation",
                    icon: "brain.head.profile",
                    description: "Guided meditation or mindfulness practice",
                    estimatedDuration: 15 * 60,
                    energyRestoration: 4.0
                ),
                RecoveryActivity(
                    name: "Mindful Breathing",
                    icon: "wind",
                    description: "5-10 minutes of deep breathing exercises",
                    estimatedDuration: 10 * 60,
                    energyRestoration: 3.0
                ),
                // Psychological Recovery
                RecoveryActivity(
                    name: "Music",
                    icon: "music.note",
                    description: "Listen to calming music or nature sounds",
                    estimatedDuration: 25 * 60,
                    energyRestoration: 3.5
                ),
                RecoveryActivity(
                    name: "Reading",
                    icon: "book.fill",
                    description: "Light reading to calm the mind",
                    estimatedDuration: 20 * 60,
                    energyRestoration: 3.0
                )
            ]
            
            trigger = RecoveryTrigger(
                type: .highEnergyExpenditure,
                priority: 50,
                title: "Take a Break",
                message: "Time to recharge and restore your energy",
                suggestedDuration: 30 * 60, // 30 minutes
                contextLabel: "Manual Break",
                reason: "User requested break",
                detailedDescription: "Take some time to rest and recharge",
                recoveryActivities: defaultActivities,
                metadata: RecoveryMetadata(
                    triggeredAt: currentTime,
                    sessionLength: nil,
                    sessionsCount: nil,
                    energyLevel: nil,
                    lastRecoveryTime: nil,
                    urgency: .medium
                )
            )
        }
        
        // Set the recovery trigger in the handler
        coachActionHandler.pendingRecoverySession = trigger
        
        // Dismiss this sheet first, then trigger the recovery session after a short delay
        // This prevents presentation conflicts
        dismiss()
        
        // Wait for the sheet dismissal to complete before triggering the next sheet
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            onShowRecoverySession()
        }
    }
}

// MARK: - Preview
#Preview {
    RecoveryDetailSheet(
        recoveryTrackingService: RecoveryTrackingService(),
        focusBlockManager: FocusBlockManager(),
        coachActionHandler: CoachActionHandler(),
        onShowRecoverySession: {}
    )
}

