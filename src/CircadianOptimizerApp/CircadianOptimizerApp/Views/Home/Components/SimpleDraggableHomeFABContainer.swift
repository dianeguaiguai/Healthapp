import SwiftUI

// MARK: - Simple Draggable Home FAB Container
/// Simple draggable version that actually works
struct SimpleDraggableHomeFABContainer: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowRecoverySession: () -> Void

    // Sheet states
    @State private var showingWaterDetail = false
    @State private var showingMealCard = false
    @State private var showingCoffeeCard = false
    @State private var showingSleepDetail = false

    // Precise drag state
    @State private var position = CGPoint(x: 320, y: 400)
    @State private var dragOffset = CGSize.zero

    var body: some View {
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
        .position(x: position.x + dragOffset.width, y: position.y + dragOffset.height)
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    // Update the actual position and reset drag offset
                    let newX = position.x + value.translation.width
                    let newY = position.y + value.translation.height

                    // Apply screen boundaries
                    let containerWidth: CGFloat = 80
                    let containerHeight: CGFloat = 280
                    let padding: CGFloat = 20

                    // Get screen bounds
                    let screenWidth: CGFloat = UIScreen.main.bounds.width
                    let screenHeight: CGFloat = UIScreen.main.bounds.height

                    let constrainedX = max(padding + containerWidth/2, min(newX, screenWidth - padding - containerWidth/2))
                    let constrainedY = max(padding + containerHeight/2, min(newY, screenHeight - padding - containerHeight/2 - 100)) // Above tab bar

                    position = CGPoint(x: constrainedX, y: constrainedY)
                    dragOffset = .zero
                }
        )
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