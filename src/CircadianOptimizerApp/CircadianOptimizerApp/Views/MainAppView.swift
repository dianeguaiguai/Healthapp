import SwiftUI
import UIKit

// MARK: - Main App View
struct MainAppView: View {
    @State private var selectedTab: Tab = .home {
        didSet {
            print("📱 [MainAppView] selectedTab changed from \(oldValue) to \(selectedTab)")
        }
    }
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @ObservedObject private var calendarManager = CalendarManager.shared
    @StateObject private var focusBlockManager = FocusBlockManager()
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var permissionManager = PermissionManager.shared

    // Phase 2: New separated managers
    @ObservedObject private var energyProfileManager = EnergyDataManager.shared
    @StateObject private var energyScoringEngine: EnergyScoringEngine
    @StateObject private var performanceEnergyService = PerformanceOptimizedUnifiedEnergyService.shared // ✅ MIGRATED: Use performance optimized service
    @StateObject private var feedbackManager = FeedbackManager()
    
    // Focus enhancement managers
    @StateObject private var distractionManager = DistractionManager.shared
    @StateObject private var hydrationManager = HydrationManager.shared

    // Recovery system
    @StateObject private var recoveryTrackingService = RecoveryTrackingService()

    // Energy component managers
    @StateObject private var attentionFatigueManager = AttentionFatigueManager()
    @StateObject private var dopamineManager = DopamineManager()
    @StateObject private var recoveryManager = RecoveryManager()

    // Coach action handler for smart suggestions
    @StateObject private var coachActionHandler = CoachActionHandler()

    // Workout sync service for HealthKit integration
    @StateObject private var workoutSyncService = WorkoutSyncService()

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

    // Time update service for centralized timing
    @StateObject private var timeUpdateService = TimeUpdateService.shared

    // Energy feedback management
    @State private var blockAwaitingFeedback: FocusBlock?
    @State private var isFeedbackSheetPresenting = false // Track if feedback sheet is in the process of presenting
    @State private var lastFeedbackCheck = Date.distantPast
    @State private var lastHandledFeedbackTrigger = 0 // Track last handled trigger to prevent duplicate processing
    @State private var feedbackCheckTask: DispatchWorkItem? // Track pending feedback check task

    // Level up celebration
    @State private var showLevelUpCelebration = false
    @State private var levelUpData: (oldLevel: Int, newLevel: Int)?
    
    // Widget periodic update tracking
    @State private var lastWidgetUpdate: Date = .distantPast


    // Recovery session sheet
    @State private var showRecoverySession = false

    // Trigger for ScheduleView to show block creator
    @State private var triggerBlockCreatorInSchedule = false
    @State private var blockCreatorFlow: SmartFocusBlockCreatorConfig.CreationFlow? = nil

    // Sheet state management to prevent conflicts
    @State private var isAnySheetPresented = false

    // iOS 26 Glass Effects
    @State private var isScrolling = false

    // Navigation Manager for centralized navigation
    @StateObject private var navigationManager = NavigationManager.shared


    // Phase 2: Custom initializer to set up manager dependencies
    init() {
        let profileManager = EnergyDataManager.shared
        let healthKit = HealthKitManager.shared

        // Use shared instance for better performance and cache consistency
        let scoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: profileManager, healthKitManager: healthKit)

        let feedbackMgr = FeedbackManager()

        _energyScoringEngine = StateObject(wrappedValue: scoringEngine)
        // ✅ FIX: unifiedEnergyService is now @ObservedObject with singleton, no need to initialize
        _feedbackManager = StateObject(wrappedValue: feedbackMgr)
    }

    var body: some View {
        mainContent
            .preferredColorScheme(isDarkMode ? .dark : .light)
    }

    private var mainContent: some View {
        scenePhaseModifiers()
            .withErrorHandling()
    }

    private var baseContentView: some View {
        ZStack {
            // Ocean-inspired background with glass effects
            Color.oceanDepthGradient
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Content
                tabViewContent

                // Custom Tab Bar with iOS 26 fluid behavior
                CustomTabBar(selectedTab: $selectedTab, isScrolling: $isScrolling)
                    .accessibilityLabel("Navigation Tab Bar")
                    .accessibilityHint("Swipe left or right to switch between tabs, or use Voice Control to select a specific tab")
            }
            
            // In-App Notification Overlay
            InAppNotificationOverlay()
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Notification Overlay")
            HydrationPopupOverlay()
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Hydration Reminder Popup")
            
            // Unified Celebration Overlay (handles all celebration types)
            if CoachRedesignFlags.gamificationVisible {
                UnifiedCelebrationView()
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Achievement Celebration")
                    .accessibilityHint("Celebration for reaching milestones and completing goals")
            }

            // Settings (Profile) entry point when it is no longer in the tab bar
            if CoachRedesignFlags.simplifiedNavigation && selectedTab != .profile {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            HapticManager.shared.impact(style: .light)
                            selectedTab = .profile
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(.ultraThinMaterial))
                        }
                        .accessibilityLabel("Settings")
                        .padding(.trailing, 16)
                        .padding(.top, 4)
                    }
                    Spacer()
                }
            }
            
            // AI Chat Button - Global across all tabs except Profile (movable)
            if selectedTab != .profile {
                SimpleDraggableAIChatButton()
                    .accessibilityLabel("AI Assistant")
                    .accessibilityHint("Double-tap to open AI chat assistant for personalized health and productivity suggestions")
                    .accessibilityAddTraits(.isButton)
            }

            // Legacy Level Up Celebration Overlay (deprecated - will be removed after migration)
            // Using UnifiedCelebrationView instead now
            if CoachRedesignFlags.gamificationVisible, showLevelUpCelebration, let levelData = levelUpData {
                LevelUpCelebration(
                    newLevel: levelData.newLevel,
                    oldLevel: levelData.oldLevel,
                    onDismiss: {
                        showLevelUpCelebration = false
                        levelUpData = nil
                    }
                )
            }
        }
    }


    private var tabViewContent: some View {
        ZStack {
            HomeView(
                locationManager: locationManager,
                healthKitManager: healthKitManager,
                focusBlockManager: focusBlockManager,
                selectedTab: $selectedTab,
                energyDisplayMode: energyDisplayMode,
                coachActionHandler: coachActionHandler,
                onShowBlockCreator: { flow in
                    blockCreatorFlow = flow
                    triggerBlockCreatorInSchedule = true
                    selectedTab = .schedule
                },
                onShowRecoverySession: {
                    showRecoverySession = true
                },
                isScrolling: $isScrolling,
                recoveryTrackingService: recoveryTrackingService,
                workoutSyncService: workoutSyncService
            )
            .environmentObject(energyScoringEngine)
            .environment(\.isTabVisible, selectedTab == .home)
            .opacity(selectedTab == .home ? 1 : 0)
            .allowsHitTesting(selectedTab == .home)

            SoloModeContainer()
                .environmentObject(energyScoringEngine)
                .environmentObject(focusBlockManager)
                .environment(\.isTabVisible, selectedTab == .logbook)
                .opacity(selectedTab == .logbook ? 1 : 0)
                .allowsHitTesting(selectedTab == .logbook)

            ScheduleView(
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode,
                coachActionHandler: coachActionHandler,
                workoutSyncService: workoutSyncService,
                recoveryTrackingService: recoveryTrackingService,
                onShowRecoverySession: {
                    showRecoverySession = true
                },
                triggerBlockCreator: $triggerBlockCreatorInSchedule,
                blockCreatorFlow: $blockCreatorFlow
            )
            .environmentObject(energyScoringEngine)
            .environment(\.isTabVisible, selectedTab == .schedule)
            .opacity(selectedTab == .schedule ? 1 : 0)
            .allowsHitTesting(selectedTab == .schedule)

            if CoachRedesignFlags.familyModeEnabled {
                FamilyModeView()
                    .environmentObject(energyScoringEngine)
                    .environmentObject(focusBlockManager)
                    .environment(\.isTabVisible, selectedTab == .family)
                    .opacity(selectedTab == .family ? 1 : 0)
                    .allowsHitTesting(selectedTab == .family)
            }

            ProfileView(
                focusBlockManager: focusBlockManager,
                energyScoringEngine: energyScoringEngine,
                energyProfileManager: energyProfileManager,
                healthKitManager: healthKitManager
            )
            .environmentObject(focusBlockManager)
            .environment(\.isTabVisible, selectedTab == .profile)
            .opacity(selectedTab == .profile ? 1 : 0)
            .allowsHitTesting(selectedTab == .profile)
        }
    }


    private func startFeedbackMonitoring() {
        // Check immediately when starting
        checkForCompletedBlocks()

        // Feedback monitoring is now handled by TimeUpdateService minutePublisher
        // in the .onReceive modifier below
    }

    private func checkForCompletedBlocks() {
        // Throttle feedback checks to prevent excessive calls (max once every 30 seconds)
        let now = Date()
        guard now.timeIntervalSince(lastFeedbackCheck) >= 30.0 else {
            return // Skip if called too recently
        }
        lastFeedbackCheck = now

        performFeedbackCheck()
    }

    private func checkForCompletedBlocksImmediately() {
        // For immediate checks (e.g., when block completes), bypass throttle
        lastFeedbackCheck = Date()
        performFeedbackCheck()
    }

    private func performFeedbackCheck() {
        #if DEBUG
        AppLogger.debug("🔍 [FEEDBACK] Starting feedback check", category: .feedback)
        #endif
        
        // Don't show feedback modal if there's an active session running
        // This prevents UI conflicts when user completes one block and immediately starts another
        if let activeBlock = focusBlockManager.getActiveBlock() {
            #if DEBUG
            AppLogger.debug("⏸️ [FEEDBACK] Skipping feedback - active session in progress: '\(activeBlock.title)'", category: .feedback)
            #endif
            return
        }
        
        // Don't show feedback if another sheet is already presented
        guard !isAnySheetPresented else {
            #if DEBUG
            AppLogger.debug("⏸️ [FEEDBACK] Skipping feedback - another sheet is already presented", category: .feedback)
            #endif
            return
        }
        
        // Don't show feedback if we're already in the process of presenting
        guard !isFeedbackSheetPresenting else {
            #if DEBUG
            AppLogger.debug("⏸️ [FEEDBACK] Skipping feedback - feedback sheet is already presenting", category: .feedback)
            #endif
            return
        }
        
        // Don't show if we already have a block waiting for feedback
        guard blockAwaitingFeedback == nil else {
            #if DEBUG
            AppLogger.debug("⏸️ [FEEDBACK] Skipping - already showing feedback for: \(blockAwaitingFeedback?.title ?? "unknown")", category: .feedback)
            #endif
            return
        }

        // Phase 2: Use FeedbackManager
        let completedBlocks = feedbackManager.getCompletedBlocksAwaitingFeedback()
        
        #if DEBUG
        AppLogger.debug("📋 [FEEDBACK] Found \(completedBlocks.count) completed block(s) awaiting feedback", category: .feedback)
        completedBlocks.forEach { block in
            AppLogger.debug("   - '\(block.title)' (ended: \(block.actualEndTime), stoppedAt: \(block.stoppedAt != nil), actualDuration: \(block.actualDuration != nil))", category: .feedback)
        }
        #endif

        // Show feedback for the first completed block (one at a time)
        if let firstBlock = completedBlocks.first {
            #if DEBUG
            AppLogger.debug("✅ [FEEDBACK] Setting block for feedback: '\(firstBlock.title)'", category: .feedback)
            #endif
            // Mark as presenting to prevent duplicate presentations
            isFeedbackSheetPresenting = true
            // When using .sheet(item:), just set the item to trigger the sheet
            // Use async to ensure this happens after any current view updates
            // But use a very short delay to ensure the previous sheet (if any) has fully dismissed
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                // Double-check we're still good to present (no other sheet and no block already waiting)
                // Note: We already checked isAnySheetPresented above, but check again in case state changed
                guard !self.isAnySheetPresented && self.blockAwaitingFeedback == nil && self.isFeedbackSheetPresenting else {
                    #if DEBUG
                    AppLogger.debug("❌ [FEEDBACK] Cancelling feedback presentation - state changed (isAnySheetPresented: \(self.isAnySheetPresented), blockAwaitingFeedback: \(self.blockAwaitingFeedback != nil), isFeedbackSheetPresenting: \(self.isFeedbackSheetPresenting))", category: .feedback)
                    #endif
                    self.isFeedbackSheetPresenting = false
                    return
                }
                // Set the block and mark sheet as presented
                #if DEBUG
                AppLogger.debug("🎯 [FEEDBACK] Presenting feedback sheet for: '\(firstBlock.title)'", category: .feedback)
                #endif
                self.blockAwaitingFeedback = firstBlock
                self.isAnySheetPresented = true
            }
        } else {
            #if DEBUG
            AppLogger.debug("ℹ️ [FEEDBACK] No completed blocks awaiting feedback", category: .feedback)
            #endif
        }
    }

    private func applyDarkModeSetting() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }

        window.overrideUserInterfaceStyle = isDarkMode ? .dark : .light
    }

    
    // MARK: - Modifier Helpers
    
    @ViewBuilder
    private func environmentModifiers() -> some View {
        baseContentView
            .environmentObject(energyProfileManager)
            .environmentObject(energyScoringEngine)
            .environmentObject(performanceEnergyService)
            .environmentObject(PerformanceOptimizedUnifiedEnergyService.shared) // ✅ Required: Scientific energy system
            .environmentObject(feedbackManager)
            .environmentObject(navigationManager)
            .environmentObject(focusBlockManager)
            .environmentObject(distractionManager)
            .environmentObject(hydrationManager)
            .environmentObject(attentionFatigueManager)
            .environmentObject(dopamineManager)
            .environmentObject(recoveryManager)
    }
    
    @ViewBuilder
    private func lifecycleModifiers() -> some View {
        environmentModifiers()
            .onAppear {
                print("🏠 [MainAppView] onAppear - initial selectedTab: \(selectedTab)")
                print("🏠 [MainAppView] NavigationManager injected: \(navigationManager)")
                print("🏠 [MainAppView] NavigationManager address: \(Unmanaged.passUnretained(navigationManager).toOpaque())")

                // ✅ Inject dependencies into energy calculation system FIRST
                // This must happen before pre-warming to ensure calculations have proper dependencies
                PerformanceOptimizedUnifiedEnergyService.shared.setRecoveryTrackingService(recoveryTrackingService)
                PerformanceOptimizedUnifiedEnergyService.shared.setFocusBlockManager(focusBlockManager)

                // ✅ Inject FocusBlockManager into DopamineMultiplierCalculator for winner effect calculations
                DopamineMultiplierCalculator.shared.setFocusBlockManager(focusBlockManager)
                
                // ✅ NEW: Initialize Recovery Relief Calculator for physiological recovery tracking
                RecoveryReliefCalculator.shared.setRecoveryTrackingService(recoveryTrackingService)
                RecoveryReliefCalculator.shared.setFocusBlockManager(focusBlockManager)
                
                // ✅ Pre-warm energy services AFTER dependencies are injected
                // This loads MealDataService, HealthKit data, and pre-calculates energy score
                // Pass dependencies so pre-warming can use them
                EnergyServicePreWarmer.shared.preWarmServices(
                    recoveryTrackingService: recoveryTrackingService,
                    focusBlockManager: focusBlockManager
                )

                // Enable AI features for testing
                #if DEBUG
                UserPreferencesManager.shared.hasAIEnhancedSubscription = true
                AppLogger.info("[AI] AI Enhanced subscription enabled for testing", category: .ai)
                #endif

                // Apply dark mode setting on app startup
                applyDarkModeSetting()

                // Phase 2: Set up manager dependencies
                energyScoringEngine.setHealthKitManager(healthKitManager)
                energyScoringEngine.setAttentionFatigueManager(attentionFatigueManager)
                energyScoringEngine.setDopamineManager(dopamineManager)
                energyScoringEngine.setRecoveryManager(recoveryManager)
                energyScoringEngine.setFocusBlockManager(focusBlockManager)
                feedbackManager.setDependencies(
                    focusBlockManager: focusBlockManager,
                    energyProfileManager: energyProfileManager,
                    energyScoringEngine: energyScoringEngine
                )

                // REMOVED: Unauthorized HealthKit permission request
                // Phase 1 Security: HealthKit permissions should only be requested through:
                // 1. Onboarding flow (PermissionsStepView.swift)
                // 2. Profile settings (PrivacyToggleCard.swift)
                // This prevents scattered permission requests during app startup
                
                // Set up level up celebration listener
                NotificationCenter.default.addObserver(
                    forName: NSNotification.Name("LevelUp"),
                    object: nil,
                    queue: .main
                ) { notification in
                    if let userInfo = notification.userInfo,
                       let newLevel = userInfo["newLevel"] as? Int,
                       let oldLevel = userInfo["oldLevel"] as? Int {
                        levelUpData = (oldLevel: oldLevel, newLevel: newLevel)
                        showLevelUpCelebration = true
                    }
                }

                // Goals feature removed - GoalManager setup removed
                
                // Set up AchievementProgressManager with managers
                AchievementProgressManager.shared.setEnergyDataManager(energyProfileManager)

                // Connect calendar manager to focus block manager for sync
                focusBlockManager.setCalendarManager(calendarManager)
                calendarManager.forceLoadTodayEvents()
                
                // Connect feedback manager to focus block manager for immediate feedback triggers
                focusBlockManager.feedbackManager = feedbackManager

                // Connect health kit manager to focus block manager for sleep-adjusted energy
                focusBlockManager.setHealthKitManager(healthKitManager)

                // Connect energy scoring dependencies to focus block manager (required for widget data!)
                focusBlockManager.setEnergyDataManager(energyProfileManager)
                focusBlockManager.setEnergyScoringEngine(energyScoringEngine)

                // Connect energy component managers to focus block manager
                focusBlockManager.setAttentionFatigueManager(attentionFatigueManager)
                focusBlockManager.setDopamineManager(dopamineManager)
                focusBlockManager.setRecoveryManager(recoveryManager)

                // REMOVED: Unauthorized permission status surveillance
                // Phase 1 Security: Permission status should only be checked in authorized contexts:
                // 1. During onboarding flow (when user explicitly engages with permissions)
                // 2. In profile settings (when user explicitly manages permissions)
                // 3. When user explicitly requests permission (not passive surveillance)
                // This prevents unauthorized monitoring of permission state during app startup

                // Start monitoring for completed focus blocks
                startFeedbackMonitoring()
                
                // Initialize notification system
                notificationManager.setFocusBlockManager(focusBlockManager)
                notificationManager.setHealthKitManager(healthKitManager)
                notificationManager.checkAuthorizationStatus()
                // Note: scheduleSmartNotifications() is called in scenePhase handler to avoid duplication

                // Connect NotificationManager to FocusBlockManager for progress nudges
                focusBlockManager.setNotificationManager(notificationManager)
                
                // Set up HydrationManager with NotificationManager
                hydrationManager.setNotificationManager(notificationManager)
                
                // Set up HydrationManager with FocusBlockManager for context-aware reminders
                hydrationManager.setFocusBlockManager(focusBlockManager)

                // Set up WorkoutSyncService dependencies
                workoutSyncService.setDependencies(
                    healthKitManager: healthKitManager,
                    focusBlockManager: focusBlockManager
                )

                // Schedule hydration reminders if enabled
                if UserPreferencesManager.shared.hydrationRemindersEnabled {
                    AppLogger.info("[HYDRATION] Hydration reminders enabled - scheduling", category: .health)
                    hydrationManager.scheduleHydrationReminders()
                } else {
                    AppLogger.warning("[HYDRATION] Hydration reminders disabled in preferences", category: .health)
                }
                
                // ✅ Auto-log activities based on onboarding settings (first day after onboarding)
                Task {
                    let autoLoggedTypes = await OnboardingAutoLoggingService.shared.autoLogActivitiesIfNeeded()
                    if !autoLoggedTypes.isEmpty {
                        AppLogger.info("[AUTO_LOG] ✅ Auto-logged activities on first day: \(autoLoggedTypes)", category: .health)
                    }
                }

                // ✅ Initial widget data write on app launch
                // This ensures the widget has fresh data even without focus block events
                AppLogger.info("📡 [WIDGET_DATA] App launch — triggering initial widget data write", category: .energy)
                Task {
                    let score = await performanceEnergyService.getCurrentEnergyScore()
                    AppLogger.info("📡 [WIDGET_DATA] App launch — got energy score: \(String(format: "%.2f", score)), writing to widget", category: .energy)
                    await performanceEnergyService.updateWidgetData()
                    // Verify what was written
                    SharedWidgetDataManager.shared.debugReadWidgetData()
                }
            }
            .onChange(of: isDarkMode) { _, newValue in
                applyDarkModeSetting()
            }
            .onReceive(timeUpdateService.minutePublisher) { _ in
                // Check for completed blocks every minute
                checkForCompletedBlocks()
                
                // Periodic widget update every 15 minutes (even without focus blocks)
                let now = Date()
                if now.timeIntervalSince(lastWidgetUpdate) >= 900 { // 15 minutes
                    lastWidgetUpdate = now
                    AppLogger.info("📡 [WIDGET_DATA] Periodic 15-min widget update triggered", category: .energy)
                    Task {
                        await performanceEnergyService.updateWidgetData()
                    }
                }
            }
            .onChange(of: feedbackManager.feedbackTrigger) { oldValue, newValue in
                // Only process if this is a new trigger value (prevents duplicate processing)
                guard newValue != lastHandledFeedbackTrigger else {
                    #if DEBUG
                    AppLogger.debug("Skipping duplicate feedback trigger: \(newValue)", category: .feedback)
                    #endif
                    return
                }
                
                // Cancel any pending feedback check task
                feedbackCheckTask?.cancel()
                
                // Check for feedback when a block is stopped
                // Add a delay to ensure block state is fully updated and avoid race conditions
                // Use a longer delay to ensure any other sheets have time to dismiss
                #if DEBUG
                AppLogger.debug("Feedback trigger received: \(newValue), scheduling check in 1.0s", category: .feedback)
                #endif
                let task = DispatchWorkItem {
                    self.lastHandledFeedbackTrigger = newValue
                    self.checkForCompletedBlocksImmediately()
                }
                feedbackCheckTask = task
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: task)
            }
            .onDisappear {
                // Timer cleanup no longer needed - using TimeUpdateService
            }
    }
    
    @ViewBuilder
    private func sheetModifiers() -> some View {
        lifecycleModifiers()
            .sheet(item: $blockAwaitingFeedback, onDismiss: {
                // Reset state when sheet is dismissed
                #if DEBUG
                AppLogger.debug("Feedback sheet dismissed", category: .feedback)
                #endif
                blockAwaitingFeedback = nil
                isAnySheetPresented = false
                isFeedbackSheetPresenting = false
                // Check for next block after a delay to allow UI to settle
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    checkForCompletedBlocks()
                }
            }) { block in
                // Phase 2: Uses @EnvironmentObject, no prop drilling needed
                // Explicitly inject environment objects for sheet access
                EnergyFeedbackSheet(focusBlock: block)
                    .environmentObject(feedbackManager)
                    .environmentObject(energyProfileManager)
                    .environmentObject(energyScoringEngine)
                    .environmentObject(focusBlockManager)
                    .onAppear {
                        #if DEBUG
                        AppLogger.debug("Feedback sheet appeared for: \(block.title)", category: .feedback)
                        #endif
                        // Reset presenting flag once sheet is actually shown
                        isFeedbackSheetPresenting = false
                    }
            }
            .sheet(isPresented: $showRecoverySession) {
                if let recoveryTrigger = coachActionHandler.pendingRecoverySession {
                    RecoverySessionView(
                        recoveryTrackingService: recoveryTrackingService,
                        focusBlockManager: focusBlockManager,
                        recoveryTrigger: recoveryTrigger
                    )
                    .onAppear {
                        isAnySheetPresented = true
                    }
                    .onDisappear {
                        isAnySheetPresented = false
                        // Clear recovery context after session is dismissed
                        coachActionHandler.clearPendingContext()
                    }
                }
            }
    }
    
    @ViewBuilder
    private func overlayModifiers() -> some View {
        sheetModifiers()
    }
    
    @ViewBuilder
    private func scenePhaseModifiers() -> some View {
        overlayModifiers()
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if newPhase == .active {
                    // ✅ Pre-warm energy services when app becomes active
                    // This ensures fast energy calculations after app restart
                    // Pass dependencies so pre-warming can use them
                    EnergyServicePreWarmer.shared.preWarmServices(
                        recoveryTrackingService: recoveryTrackingService,
                        focusBlockManager: focusBlockManager
                    )
                    
                    // Check if hydration needs to reset (day changed at midnight)
                    hydrationManager.checkForDayChange()
                    
                    // Update IF windows for today (handles day changes at midnight)
                    IntermittentFastingManager.shared.updateWindowsForToday()
                    
                    // Refresh health data immediately when app becomes active (bypasses throttling)
                    // This ensures fresh health data is available immediately on app restart
                    healthKitManager.loadHealthDataOnAppRestart()
                    
                    // Sync HealthKit workout data when app becomes active (similar to sleep data sync)
                    // This creates focus blocks for workouts completed outside the app
                    // Uses syncRecentWorkoutsOnAppRestart to bypass throttling like sleep data
                    AppLogger.info("[APP_LIFECYCLE] App became active - syncing HealthKit workouts", category: .health)
                    Task {
                        await workoutSyncService.syncRecentWorkoutsOnAppRestart()
                    }
                    
                    // Keep Family Mode mirror fresh even when Family tab is not opened.
                    // Off in the coach redesign: this wrote health data to the CloudKit public database.
                    if CoachRedesignFlags.familyModeEnabled {
                        Task {
                            await FamilyModeService.shared.refreshCurrentUserSnapshotAndMirror()
                        }
                    }
                    
                    // Re-schedule notifications when app becomes active
                    // Note: scheduleSmartNotifications() handles authorization check internally with proper async timing
                    AppLogger.info("[APP_LIFECYCLE] App became active - scheduling notifications", category: .general)
                    notificationManager.scheduleSmartNotifications()

                    // Re-schedule hydration reminders when app becomes active
                    if UserPreferencesManager.shared.hydrationRemindersEnabled {
                        AppLogger.info("[APP_LIFECYCLE] App became active - scheduling hydration reminders", category: .health)
                        hydrationManager.scheduleHydrationReminders()
                    }

                    // Sync with external calendar changes when app becomes active
                    // This ensures any changes made in other calendar apps are reflected
                    AppLogger.info("[APP_LIFECYCLE] App became active - triggering calendar sync", category: .calendar)
                    calendarManager.forceLoadTodayEvents()
                    focusBlockManager.syncWithExternalCalendarChanges()
                    
                    // ✅ Refresh widget data when app becomes active
                    AppLogger.info("[APP_LIFECYCLE] App became active - refreshing widget energy data", category: .energy)
                    Task {
                        let score = await performanceEnergyService.getCurrentEnergyScore()
                        AppLogger.info("📡 [WIDGET_DATA] App active — energy score: \(String(format: "%.2f", score)), writing to widget", category: .energy)
                        await performanceEnergyService.updateWidgetData()
                    }

                    // Refresh light exposure data when app becomes active
                    // This ensures fresh light exposure estimates are available
                    AppLogger.info("[APP_LIFECYCLE] App became active - refreshing light exposure data", category: .insights)
                    Task {
                        do {
                            try await LightExposureInsightsManager.shared.refresh()
                        } catch {
                            AppLogger.error("[APP_LIFECYCLE] Failed to refresh light exposure: \(error)", category: .insights)
                        }
                    }
                }
            }
            .onChange(of: navigationManager.pendingTabNavigation) { oldTab, newTab in
                print("🔄 [MainAppView] onChange(pendingTabNavigation) - old: \(String(describing: oldTab)), new: \(String(describing: newTab))")
                if let tab = newTab {
                    print("🎯 [MainAppView] Setting selectedTab to: \(tab)")
                    selectedTab = tab
                    print("✅ [MainAppView] selectedTab is now: \(selectedTab)")
                    navigationManager.clearPendingNavigation()
                } else {
                    print("❌ [MainAppView] newTab is nil, no navigation will occur")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .familyInviteReceived)) { notification in
                // 🔧 GLOBAL DEEP LINK FIX: Handle family invite notifications globally
                // This ensures QR code scans switch to Family tab regardless of current tab
                print("📧 [MainAppView] Received familyInviteReceived notification globally")

                // Family Mode is off in the coach redesign: ignore old invite links.
                guard CoachRedesignFlags.familyModeEnabled else { return }

                // Switch to Family tab where FamilyModeView is located
                print("🎯 [MainAppView] Switching to Family tab for family invite")
                selectedTab = .family

                // Log token for debugging
                if let token = notification.userInfo?["token"] as? String {
                    print("🔑 [MainAppView] Family invite token: \(token)")
                } else {
                    print("⚠️ [MainAppView] No token found in notification")
                }

                // Note: FamilyModeView.onReceive will handle the actual invite display
                // This global listener just ensures we're on the right tab first
            }
    }
}
