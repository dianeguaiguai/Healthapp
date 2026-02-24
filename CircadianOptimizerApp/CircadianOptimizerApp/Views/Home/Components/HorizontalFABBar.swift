import SwiftUI

// MARK: - Horizontal FAB Bar
/// Horizontal version of FAB container for placement under tab titles
/// Now uses FABSectionView with timeline bars
struct HorizontalFABBar: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    @ObservedObject var workoutSyncService: WorkoutSyncService

    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowRecoverySession: () -> Void
    let onShowBlockCreator: ((SmartFocusBlockCreatorConfig.CreationFlow?) -> Void)?

    // Sheet states
    @State private var showingMealInput = false
    @State private var showingSleepDetail = false
    @State private var showingExerciseDetail = false
    @State private var showingLightInsights = false

    var body: some View {
        FABSectionView(
            onFABClick: { actionType in
                AppLogger.info("🎯 [FAB_DEBUG] FABSectionView triggered onFABClick for: \(actionType)", category: .energy)
                handleFABClick(actionType)
            },
            onMealLogTapped: {
                showingMealInput = true
            },
            onFocusLogTapped: {
                // Directly open focus block creator with startNow flow
                onShowBlockCreator?(.startNow)
            },
            onRecoveryLogTapped: {
                // Directly trigger recovery session scheduling
                triggerRecoverySession()
            },
            onExerciseViewTapped: {
                // Open exercise detail sheet
                showingExerciseDetail = true
            },
            onSleepViewTapped: {
                // Open sleep detail sheet
                showingSleepDetail = true
            },
            onLightViewTapped: {
                // Open light insights view
                showingLightInsights = true
            },
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Health Tracking Dashboard")
        .accessibilityHint("Collection of quick access buttons for tracking water, food, exercise, sleep, energy, and streaks")
        .sheet(isPresented: $showingMealInput) {
            SimplifiedMealInputSheet(
                onMealLogged: {
                    // Meal logged successfully
                },
                preselectedSize: .medium, // Default to medium size
                preselectedQuality: nil
            )
        }
        .sheet(isPresented: $showingSleepDetail) {
            SleepDetailSheet(healthKitManager: healthKitManager)
        }
        .sheet(isPresented: $showingExerciseDetail) {
            ExerciseDetailSheet(healthKitManager: healthKitManager)
                .environmentObject(workoutSyncService)
        }
        .sheet(isPresented: $showingLightInsights) {
            WeeklyLightInsightsView()
        }
    }
    
    // MARK: - FAB Click Handler
    /// Maps ActionType to appropriate sheet or action
    private func handleFABClick(_ actionType: ActionType) {
        AppLogger.info("🎯 [ENERGY_CACHE] [FAB] User tapped FAB: \(actionType)", category: .energy)
        
        switch actionType {
        case .water:
            // Water logging now handled by WaterLogButton in FABTimelineCard
            // No action needed here - the button handles it directly
            AppLogger.info("💧 [ENERGY_CACHE] [FAB] Water FAB tapped (handled by WaterLogButton)", category: .energy)
            break
        case .meals:
            // Meal logging now handled by MealLogButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("🍽️ [ENERGY_CACHE] [FAB] Meal FAB tapped (fallback)", category: .energy)
            showingMealInput = true
        case .coffee:
            // Coffee logging now handled by CoffeeLogButton in FABTimelineCard
            // No action needed here - the button handles it directly
            AppLogger.info("☕ [ENERGY_CACHE] [FAB] Coffee FAB tapped (handled by CoffeeLogButton)", category: .energy)
            break
        case .exercise:
            // Exercise viewing now handled by ExerciseViewButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("🏃 [ENERGY_CACHE] [FAB] Exercise FAB tapped (fallback)", category: .energy)
            showingExerciseDetail = true
        case .sleep:
            // Sleep viewing now handled by SleepViewButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("😴 [ENERGY_CACHE] [FAB] Sleep FAB tapped (fallback)", category: .energy)
            showingSleepDetail = true
        case .light:
            // Light viewing now handled by LightViewButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("☀️ [ENERGY_CACHE] [FAB] Light FAB tapped (fallback)", category: .energy)
            showingLightInsights = true
        case .recovery:
            // Recovery logging now handled by RecoveryLogButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("🧘 [ENERGY_CACHE] [FAB] Recovery FAB tapped (fallback)", category: .energy)
            triggerRecoverySession()
        case .movement:
            AppLogger.info("🚶‍♂️ [ENERGY_CACHE] [FAB] Post-meal movement tracking (placeholder)", category: .energy)
            // TODO: Add movement tracking interface if needed
        case .focus:
            // Focus logging now handled by FocusLogButton in FABTimelineCard
            // If this is called, it means the old flow was used (fallback)
            AppLogger.info("🎯 [ENERGY_CACHE] [FAB] Focus FAB tapped (fallback)", category: .energy)
            onShowBlockCreator?(.startNow)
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
