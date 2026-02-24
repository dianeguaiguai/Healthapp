import SwiftUI

// MARK: - Home FAB Container
/// Container for all FABs: Water, IF, Coffee, Sleep Hour, Recovery, Energy Clock
/// Positioned vertically on right side above tab bar like RPG status indicators
struct HomeFABContainer: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowRecoverySession: () -> Void
    
    @State private var showingWaterDetail = false
    @State private var showingMealCard = false
    @State private var showingCoffeeCard = false
    @State private var showingSleepDetail = false
    
    var body: some View {
        // Position vertically along left edge like RPG status indicators
        // Vertical stack positioned on the left side, mid-screen with background container
        VStack(spacing: 8) {
            // Water Bottle FAB
            WaterBottleFAB(onTap: {
                showingWaterDetail = true
            })

            // IF FAB
            IFFAB(onTap: {
                showingMealCard = true
            })

            // Coffee FAB
            CoffeeFAB(onTap: {
                showingCoffeeCard = true
            })

            // Sleep Hour FAB
            SleepHourFAB(
                healthKitManager: healthKitManager,
                onTap: {
                    showingSleepDetail = true
                }
            )

            // Recovery FAB
            RecoveryFAB(onTap: {
                triggerRecoverySession()
            })

            // Separator
            Rectangle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 32, height: 1)
                .padding(.vertical, 4)

        }
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground).opacity(0.3))
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        )
        .padding(.trailing, 16)
        .padding(.bottom, 80) // Above tab bar
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .sheet(isPresented: $showingWaterDetail) {
            WaterDetailSheet()
        }
        .sheet(isPresented: $showingMealCard) {
            MealQualityInputSheet(onMealLogged: {
                // Meal logged successfully
            })
        }
        .sheet(isPresented: $showingCoffeeCard) {
            CoffeeCardSheet()
        }
        .sheet(isPresented: $showingSleepDetail) {
            SleepDetailSheet(healthKitManager: healthKitManager)
        }
    }
    
    // MARK: - Recovery Session Trigger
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
        onShowRecoverySession()
    }
}

// MARK: - Preview
#Preview {
    HomeFABContainer(
        healthKitManager: HealthKitManager.shared,
        energyDisplayMode: true,
        recoveryTrackingService: RecoveryTrackingService(),
        focusBlockManager: FocusBlockManager(),
        coachActionHandler: CoachActionHandler(),
        onShowRecoverySession: {}
    )
    .background(Color.gray.opacity(0.1))
}

