import Foundation
import SwiftUI
import Combine

struct HomeView: View {
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @Binding var selectedTab: Tab
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowBlockCreator: (SmartFocusBlockCreatorConfig.CreationFlow?) -> Void
    let onShowRecoverySession: () -> Void
    @Binding var isScrolling: Bool // iOS 26 scroll state
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var workoutSyncService: WorkoutSyncService
    @State private var currentTime = Date()
    @State private var greeting = ""
    @State private var showingClockView = false
    @StateObject private var smartContextService: SmartContextService
    @StateObject private var habitatEnvironmentManager: HabitatEnvironmentManager

    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var showingEnergyPlayback = false
    @State private var scrollStopWorkItem: DispatchWorkItem?

    init(
        locationManager: LocationManager,
        healthKitManager: HealthKitManager,
        focusBlockManager: FocusBlockManager,
        selectedTab: Binding<Tab>,
        energyDisplayMode: Bool,
        coachActionHandler: CoachActionHandler,
        onShowBlockCreator: @escaping (SmartFocusBlockCreatorConfig.CreationFlow?) -> Void,
        onShowRecoverySession: @escaping () -> Void,
        isScrolling: Binding<Bool>,
        recoveryTrackingService: RecoveryTrackingService,
        workoutSyncService: WorkoutSyncService
    ) {
        self.locationManager = locationManager
        self.healthKitManager = healthKitManager
        self.focusBlockManager = focusBlockManager
        self._selectedTab = selectedTab
        self.energyDisplayMode = energyDisplayMode
        self.coachActionHandler = coachActionHandler
        self.onShowBlockCreator = onShowBlockCreator
        self.onShowRecoverySession = onShowRecoverySession
        self._isScrolling = isScrolling
        self.recoveryTrackingService = recoveryTrackingService
        self.workoutSyncService = workoutSyncService
        self._smartContextService = StateObject(wrappedValue: SmartContextService(
            focusBlockManager: focusBlockManager,
            recoveryTrackingService: recoveryTrackingService
        ))
        self._habitatEnvironmentManager = StateObject(wrappedValue: HabitatEnvironmentManager(
            locationManager: locationManager
        ))
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Header with tab selection
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack {
                        Text(Tab.home.title)
                        .font(.h1)

                        Spacer()
                    }

                    Text("Track your daily health actions")
                        .font(.bodySecondary)
                        .foregroundColor(.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 4)
                .background(.ultraThinMaterial.opacity(0.3))

                // Content based on selected section
                ScrollView {
                    VStack(spacing: Spacing.md) {
                        // Scroll detection — debounced to avoid per-pixel animation spam
                        GeometryReader { geometry in
                            Color.clear
                                .frame(height: 1)
                                .onAppear { isScrolling = false }
                                .onChange(of: geometry.frame(in: .global).minY) { oldValue, newValue in
                                    guard abs(newValue - oldValue) > 1 else { return }
                                    if !isScrolling { isScrolling = true }
                                    // Cancel any pending stop and reschedule
                                    scrollStopWorkItem?.cancel()
                                    let work = DispatchWorkItem {
                                        withAnimation(.easeOut(duration: 0.2)) { isScrolling = false }
                                    }
                                    scrollStopWorkItem = work
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
                                }
                        }
                        .frame(height: 1)

                        HabitatHeroCard(
                            environmentManager: habitatEnvironmentManager,
                            energyDisplayMode: energyDisplayMode,
                            healthKitManager: healthKitManager,
                            locationManager: locationManager
                        )
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Health Status Overview")
                        .accessibilityHint("Shows your metabolic, circadian, and neural pillar health scores")
                        .environmentObject(EnergyScoringEngineManager.shared.getSharedEngine(
                            energyProfileManager: EnergyDataManager.shared,
                            healthKitManager: healthKitManager
                        ))

                        // REMOVED: HealthBarCard - functionality migrated to HabitatHeroCard
                        
                        // Jet Lag Status Card (shown when traveling)
                        JetLagStatusCard()
                            .padding(.bottom, 8)

                        // Energy Evolution Chart (right below HabitatHeroCard)
                        EnergyEvolutionChart(
                            energyDisplayMode: energyDisplayMode,
                            recoveryTrackingService: recoveryTrackingService,
                            focusBlockManager: focusBlockManager,
                            showPlayback: $showingEnergyPlayback
                        )
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Energy Evolution")
                        .accessibilityHint("Shows hourly evolution of energy score with health action icons overlaid")

                        // FAB Section View (moved into ScrollView)
                        HorizontalFABBar(
                            healthKitManager: healthKitManager,
                            energyDisplayMode: energyDisplayMode,
                            workoutSyncService: workoutSyncService,
                            recoveryTrackingService: recoveryTrackingService,
                            focusBlockManager: focusBlockManager,
                            coachActionHandler: coachActionHandler,
                            onShowRecoverySession: onShowRecoverySession,
                            onShowBlockCreator: onShowBlockCreator
                        )
                        .padding(.horizontal, 24)
                        .padding(.top, 8)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Health Tracking Controls")
                        .accessibilityHint("Quick access to track water, meals, coffee, exercise, and sleep")

                        nowSection
                            .accessibilityElement(children: .contain)
                            .accessibilityLabel("Now Section")
                            .accessibilityHint("Current energy status, active sessions, and immediate suggestions")
                    }
                    .padding(.top, 4)
                    .padding(.bottom, 100)
                }
            }

            // Energy Playback Overlay
            if showingEnergyPlayback {
                EnergyPlaybackOverlay(
                    energyDisplayMode: energyDisplayMode,
                    recoveryTrackingService: recoveryTrackingService,
                    focusBlockManager: focusBlockManager
                )
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }

            // REMOVED: Legacy milestone celebrations
            // These are now handled by UnifiedCelebrationView in MainAppView
            // to prevent duplicate celebrations
        }
        .onAppear {
            updateGreeting()
            healthKitManager.loadDataIfAuthorized()
            locationManager.forceLocationUpdate()
            habitatEnvironmentManager.refreshWeather()

            // Initialize smart context
            smartContextService.updateContext()

            // NOTE: Milestone checking is handled by StreakManager and triggered only when
            // streaks are actually updated, not on every view appearance
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
            updateGreeting()
            // Context update removed - only update on meaningful changes, not every minute
        }
        .timeUpdates(.minutes)
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            // Update context when focus blocks change
            smartContextService.updateContext()
        }
        .onReceive(NotificationCenter.default.publisher(for: .dismissEnergyPlayback)) { _ in
            withAnimation {
                showingEnergyPlayback = false
            }
        }
    }

    // MARK: - Section Views

    private var nowSection: some View {
        Group {
            // Show empty state if user has never created a focus block
            if focusBlockManager.focusBlocks.isEmpty {
                RichEmptyStateView(
                    icon: "calendar.badge.plus",
                    title: "Ready to optimize your first day?",
                    subtitle: "Let's create your first focus block and start learning your energy patterns.",
                    primaryAction: {
                        onShowBlockCreator(.startNow) // Direct to guided start flow
                    },
                    primaryButtonText: "Start Your First Block"
                )
                .screenPadding()
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Empty State: Ready to optimize your first day? Let's create your first focus block and start learning your energy patterns.")
                .accessibilityHint("Double-tap to start creating your first focus block")
                .accessibilityAddTraits(.isButton)
            } else {
                // Morning Briefing Card (only within first 4 hours after wake)
                if shouldShowMorningBriefing() && !isMorningBriefingDismissedToday() {
                    MorningBriefingCard()
                        .screenPadding()
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Morning Briefing Card")
                        .accessibilityHint("View personalized morning insights and recommendations")
                }

                // Evening Reflection Card (7 PM - 1 AM)
                if shouldShowEveningReflection() {
                    EveningReflectionCard()
                        .screenPadding()
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Evening Reflection Card")
                        .accessibilityHint("Reflect on your day and provide feedback about your energy and productivity")
                }


                // AI-Powered Smart Suggestions
                AIEnhancedSuggestionCard(
                    selectedTab: $selectedTab,
                    onShowBlockCreator: onShowBlockCreator,
                    onShowRecoverySession: onShowRecoverySession,
                    actionHandler: coachActionHandler,
                    recoveryTrackingService: recoveryTrackingService
                )
                .screenPadding()
                .accessibilityElement(children: .contain)
                .accessibilityLabel("AI-Powered Smart Suggestions")
                .accessibilityHint("Personalized recommendations based on your energy patterns and current context")

                // REMOVED: Today at a Glance Card
                // Streak information is now available via the Streak FAB

                // Hydration reminders now appear as popup notifications when notifications fire
            }
        }
    }

    
    private func updateGreeting() {
        let hour = Calendar.current.component(.hour, from: currentTime)
        greeting = hour < 12 ? "Good Morning" : hour < 18 ? "Good Afternoon" : "Good Evening"
    }
    
    private func getUserName() -> String {
        // In a real app, this would come from user profile or authentication
        // For now, return a default name or get from UserDefaults
        return UserDefaults.standard.string(forKey: "userName") ?? "User"
    }
    
    // MARK: - Helper Functions
    
    private func getEnergyTimeSlots() -> [EnergyTimeSlot] {
        var slots: [EnergyTimeSlot] = []
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let activity = getOptimalActivityForHour(hour)
            let tcmPhase = getTCMPhaseForHour(hour)
            
            slots.append(EnergyTimeSlot(
                hour: hour,
                level: energyLevel,
                activity: activity,
                icon: getIconForActivity(activity),
                tcmPhase: tcmPhase,
                description: getDescriptionForHour(hour)
            ))
        }
        
        return slots
    }
    
    private func isCurrentHour(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }
    
    private func getOptimalActivityForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Morning Routine"
        case 7..<9: return "Breakfast & Planning"
        case 9..<11: return "Deep Work"
        case 11..<13: return "Meetings & Communication"
        case 13..<15: return "Lunch & Light Tasks"
        case 15..<17: return "Creative Work"
        case 17..<19: return "Exercise & Movement"
        case 19..<21: return "Social & Family"
        case 21..<23: return "Wind Down"
        default: return "Rest & Sleep"
        }
    }
    
    private func getIconForActivity(_ activity: String) -> String {
        switch activity {
        case "Morning Routine": return "sunrise.fill"
        case "Breakfast & Planning": return "fork.knife"
        case "Deep Work": return "brain.head.profile"
        case "Meetings & Communication": return "person.2.fill"
        case "Lunch & Light Tasks": return "fork.knife.circle"
        case "Creative Work": return "paintbrush.fill"
        case "Exercise & Movement": return "figure.run"
        case "Social & Family": return "heart.fill"
        case "Wind Down": return "moon.fill"
        default: return "bed.double.fill"
        }
    }
    
    // FIXED: Now uses SmartRecommendationEngine with wake-relative logic
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        return SmartRecommendationEngine.getTCMPhaseForHour(hour, energyProfileManager: nil)
    }

    private func getPhaseDescription() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return "Ideal for elimination and starting your day"
        case 2..<4: return "Peak mental clarity and focus"
        case 4..<6: return "Heart energy peaks, good for meetings"
        case 6..<8: return "Time for meals and light activity"
        case 8..<10: return "Optimal for deep work and study"
        case 10..<12: return "Wind down and prepare for evening"
        case 12..<14: return "Social time and light activities"
        case 14..<16: return "Begin sleep preparation"
        case 16..<18: return "Sleep window - time to rest"
        case 18..<20: return "Deep sleep and detoxification"
        case 20..<22: return "Deep restoration and dream phase"
        case 22..<24: return "Final sleep cycle, prepare to wake"
        default: return "Time for rest and recovery"
        }
    }

    private func getCurrentRecommendations() -> [String] {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return ["Drink warm water", "Light stretching", "Bathroom routine"]
        case 2..<4: return ["Deep work", "Problem solving", "Creative tasks"]
        case 4..<6: return ["Important meetings", "Collaboration", "Social interaction"]
        case 6..<8: return ["Meal break", "Short walk", "Light tasks"]
        case 8..<10: return ["Focused work", "Data analysis", "Study"]
        case 10..<12: return ["Wrap up work", "Exercise", "Prepare meals"]
        case 12..<14: return ["Family time", "Light reading", "Relaxation"]
        case 14..<16: return ["Dim lights", "Meditation", "Prepare for bed"]
        case 16..<18: return ["Sleep", "Rest", "Recovery"]
        case 18..<20: return ["Deep sleep", "Detoxification", "Restoration"]
        case 20..<22: return ["Deep rest", "Dream phase", "Restoration"]
        case 22..<24: return ["Final sleep cycle", "Prepare to wake", "Recovery"]
        default: return ["Rest", "Recover", "Prepare"]
        }
    }

    private func formatHours(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / Int(AppConstants.Duration.oneHour)
        let minutes = (Int(seconds) % Int(AppConstants.Duration.oneHour)) / 60
        return "\(hours)h \(minutes)m"
    }

    private func getDescriptionForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Elimination and morning preparation"
        case 7..<9: return "Best time for breakfast and digestion"
        case 9..<11: return "Peak mental clarity and focus"
        case 11..<13: return "Heart energy peaks, good for meetings"
        case 13..<15: return "Time for lunch and light activity"
        case 15..<17: return "Optimal for deep work and study"
        case 17..<19: return "Wind down and prepare for evening"
        case 19..<21: return "Social time and light activities"
        case 21..<23: return "Begin sleep preparation"
        case 23, 0: return "Decision making and planning"
        case 1..<3: return "Deep sleep and detoxification"
        case 3..<5: return "Respiratory restoration"
        default: return "Time for rest and recovery"
        }
    }


    // MARK: - Conditional Display Logic

    private func shouldShowMorningBriefing() -> Bool {
        return TimeHelpers.shouldShowMorningBriefing(at: currentTime)
    }
    
    private func shouldShowEveningReflection() -> Bool {
        return TimeHelpers.shouldShowEveningReflection(at: currentTime)
    }
    
    private func isMorningBriefingDismissedToday() -> Bool {
        let key = "morningBriefing_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    private func isMealGuidanceDismissedToday() -> Bool {
        let key = "mealGuidance_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    private func isEveningReflectionDismissedToday() -> Bool {
        let key = "eveningReflection_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }

    private func shouldShowStreakRiskWarning() -> Bool {
        return TimeHelpers.shouldShowStreakRiskWarning(
            at: currentTime,
            todayHasActivity: streakManager.todayHasActivity
        )
    }

    // MARK: - Smart FAB Actions
    private func handleFABAction() {
        guard let context = smartContextService.currentContext else { return }

        switch context.type {
        case .peakEnergyNow, .peakEnergyAvailable:
            // Peak energy contexts -> Start focus block now
            onShowBlockCreator(.startNow)

        case .recoveryNeeded:
            // Recovery context -> Start recovery session
            // Get recovery trigger from RecoveryIntelligenceService
            let recoveryService = RecoveryIntelligenceService(
                focusBlockManager: focusBlockManager,
                energyProfileManager: EnergyDataManager.shared, // Use singleton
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

}
