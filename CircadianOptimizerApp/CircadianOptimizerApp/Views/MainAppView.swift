import SwiftUI
import UIKit

// MARK: - Main App View
struct MainAppView: View {
    @State private var selectedTab: Tab = .home
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @ObservedObject private var calendarManager = CalendarManager.shared
    @StateObject private var focusBlockManager = FocusBlockManager()
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var permissionManager = PermissionManager.shared

    // Phase 2: New separated managers
    @StateObject private var energyProfileManager = EnergyProfileManager()
    @StateObject private var energyScoringEngine: EnergyScoringEngine
    @StateObject private var feedbackManager = FeedbackManager()

    // Coach action handler for smart suggestions
    @StateObject private var coachActionHandler = CoachActionHandler()

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

    // Energy feedback management
    @State private var blockAwaitingFeedback: FocusBlockManager.FocusBlock?
    @State private var feedbackCheckTimer: Timer?

    // Level up celebration
    @State private var showLevelUpCelebration = false
    @State private var levelUpData: (oldLevel: Int, newLevel: Int)?

    // Focus block creator sheet
    @State private var showFocusBlockCreator = false
    @State private var showCreateOptions = false
    @State private var previousTab: Tab = .home
    @State private var selectedCreateFlow: SmartFocusBlockCreatorConfig.CreationFlow = .adaptiveInterface

    // Phase 2: Custom initializer to set up manager dependencies
    init() {
        let profileManager = EnergyProfileManager()
        let scoringEngine = EnergyScoringEngine(energyProfileManager: profileManager)
        let feedbackMgr = FeedbackManager()

        _energyProfileManager = StateObject(wrappedValue: profileManager)
        _energyScoringEngine = StateObject(wrappedValue: scoringEngine)
        _feedbackManager = StateObject(wrappedValue: feedbackMgr)
    }

    var body: some View {
        ZStack {
            // Background
            Color(UIColor.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Status Bar (iOS style)
                HStack {
                    Text(Date(), style: .time)
                        .font(.caption)
                        .fontWeight(.medium)

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "wifi")
                        Image(systemName: "battery.100")
                    }
                    .font(.caption)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color(UIColor.systemBackground))

                // Content
                TabView(selection: $selectedTab) {
                    HomeView(
                        locationManager: locationManager,
                        healthKitManager: healthKitManager,
                        focusBlockManager: focusBlockManager,
                        selectedTab: $selectedTab,
                        energyDisplayMode: energyDisplayMode,
                        coachActionHandler: coachActionHandler,
                        onShowBlockCreator: { showFocusBlockCreator = true }
                    )
                    .tag(Tab.home)

                    // Phase 4: Uses @EnvironmentObject for focusBlockManager
                    ScheduleView(
                        calendarManager: calendarManager,
                        energyDisplayMode: energyDisplayMode,
                        coachActionHandler: coachActionHandler
                    )
                    .tag(Tab.schedule)

                    // .create tab shows previous tab content while action sheet is presented
                    Group {
                        if selectedTab == .create {
                            // Show the previous tab's content
                            switch previousTab {
                            case .home:
                                HomeView(
                                    locationManager: locationManager,
                                    healthKitManager: healthKitManager,
                                    focusBlockManager: focusBlockManager,
                                    selectedTab: $selectedTab,
                                    energyDisplayMode: energyDisplayMode,
                                    coachActionHandler: coachActionHandler,
                                    onShowBlockCreator: { showFocusBlockCreator = true }
                                )
                            case .schedule:
                                ScheduleView(
                                    calendarManager: calendarManager,
                                    energyDisplayMode: energyDisplayMode,
                                    coachActionHandler: coachActionHandler
                                )
                            case .insights:
                                InsightsView(energyDisplayMode: energyDisplayMode)
                            case .profile:
                                ProfileView(focusBlockManager: focusBlockManager, healthKitManager: healthKitManager)
                                    .environmentObject(focusBlockManager)
                            case .create:
                                Color.clear // Fallback
                            }
                        } else {
                            Color.clear
                        }
                    }
                    .tag(Tab.create)

                    // Phase 4: Uses @EnvironmentObject for focusBlockManager
                    InsightsView(energyDisplayMode: energyDisplayMode)
                        .tag(Tab.insights)

                    ProfileView(focusBlockManager: focusBlockManager, healthKitManager: healthKitManager)
                        .environmentObject(focusBlockManager)
                        .tag(Tab.profile)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .onChange(of: selectedTab) { oldTab, newTab in
                    if newTab == .create {
                        // Show action sheet but don't revert tab yet
                        showCreateOptions = true
                    } else if newTab != .create {
                        // Track previous tab for when create is tapped
                        previousTab = newTab
                    }
                }
                .onChange(of: showCreateOptions) { isShowing in
                    if !isShowing && selectedTab == .create {
                        // Action sheet was dismissed, revert to previous tab
                        selectedTab = previousTab
                    }
                }

                // Custom Tab Bar
                CustomTabBar(selectedTab: $selectedTab)
            }
            
            // In-App Notification Overlay
            InAppNotificationOverlay()
            
            // Level Up Celebration Overlay
            if showLevelUpCelebration, let levelData = levelUpData {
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
        // Phase 2: Inject new managers into environment (moved to ZStack level for sheet access)
        .environmentObject(energyProfileManager)
        .environmentObject(energyScoringEngine)
        .environmentObject(feedbackManager)
        // Phase 4: Inject FocusBlockManager into environment
        .environmentObject(focusBlockManager)
        // P0 Task 3: Add error alert handling
        .withErrorHandling()
        .onAppear {
            // Apply dark mode setting on app startup
            applyDarkModeSetting()

            // Phase 2: Set up manager dependencies
            energyScoringEngine.setHealthKitManager(healthKitManager)
            feedbackManager.setDependencies(
                focusBlockManager: focusBlockManager,
                energyProfileManager: energyProfileManager,
                energyScoringEngine: energyScoringEngine
            )
            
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

            // Phase 1.2: Set up GoalManager with FocusBlockManager
            GoalManager.shared.setFocusBlockManager(focusBlockManager)

            // Connect calendar manager to focus block manager for sync
            focusBlockManager.setCalendarManager(calendarManager)
            
            // Connect feedback manager to focus block manager for immediate feedback triggers
            focusBlockManager.feedbackManager = feedbackManager

            // Connect health kit manager to focus block manager for sleep-adjusted energy
            focusBlockManager.setHealthKitManager(healthKitManager)

            // Check all permission statuses
            permissionManager.checkAllPermissionStatuses()

            // Load data if HealthKit is enabled and authorized
            if permissionManager.healthKitEnabled {
                if healthKitManager.authorizationStatus == .notDetermined {
                    // Don't auto-request - let onboarding handle it
                    AppLogger.info("HealthKit not yet configured - waiting for user action", category: .health)
                } else if healthKitManager.authorizationStatus == .sharingAuthorized {
                    healthKitManager.loadDataIfAuthorized()
                } else if healthKitManager.authorizationStatus == .sharingDenied {
                    AppLogger.warning("HealthKit permission denied - using manual settings", category: .health)
                }
            }

            // Start monitoring for completed focus blocks
            startFeedbackMonitoring()
            
            // Initialize notification system
            notificationManager.setFocusBlockManager(focusBlockManager)
            notificationManager.setHealthKitManager(healthKitManager)
            notificationManager.checkAuthorizationStatus()
            if permissionManager.isNotificationAuthorized {
                notificationManager.scheduleSmartNotifications()
            }
        }
        .onChange(of: isDarkMode) { _, newValue in
            applyDarkModeSetting()
        }
        .onChange(of: feedbackManager.feedbackTrigger) { _, _ in
            // Immediately check for feedback when a block is stopped
            checkForCompletedBlocks()
        }
        .onDisappear {
            feedbackCheckTimer?.invalidate()
        }
        .sheet(item: $blockAwaitingFeedback, onDismiss: {
            // Reset state when sheet is dismissed
            blockAwaitingFeedback = nil
            // Check for next block after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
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
                .onDisappear {
                    // Clear the feedback block when sheet is dismissed
                    // This prevents the popup from showing again after submission
                    blockAwaitingFeedback = nil
                }
        }
        .actionSheet(isPresented: $showCreateOptions) {
            ActionSheet(
                title: Text("Create Focus Block"),
                buttons: [
                    .default(Text("Suggest My Next Focus")) {
                        // Show Smart Creator with adaptive interface
                        selectedCreateFlow = .adaptiveInterface
                        showFocusBlockCreator = true
                        HapticManager.shared.impact(style: .medium)
                    },
                    .default(Text("Find Time for My Activity")) {
                        // Show Smart Creator with find time flow
                        selectedCreateFlow = .findTime
                        showFocusBlockCreator = true
                        HapticManager.shared.impact(style: .medium)
                    },
                    .cancel(Text("Cancel"))
                ]
            )
        }
        .sheet(isPresented: $showFocusBlockCreator) {
            SmartFocusBlockCreator(
                calendarManager: calendarManager,
                config: createFocusBlockCreatorConfig(flow: selectedCreateFlow),
                energyDisplayMode: energyDisplayMode
            )
            .environmentObject(focusBlockManager)
            .environmentObject(energyProfileManager)
            .environmentObject(energyScoringEngine)
            .environmentObject(feedbackManager)
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .active {
                // Re-schedule notifications when app becomes active
                if permissionManager.isNotificationAuthorized {
                    notificationManager.scheduleSmartNotifications()
                }
            }
        }
    }

    private func startFeedbackMonitoring() {
        // Check every minute for completed focus blocks awaiting feedback
        feedbackCheckTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            checkForCompletedBlocks()
        }

        // Also check immediately
        checkForCompletedBlocks()
    }

    private func checkForCompletedBlocks() {
        // Don't show feedback modal if there's an active session running
        // This prevents UI conflicts when user completes one block and immediately starts another
        if focusBlockManager.getActiveBlock() != nil {
            AppLogger.debug("Skipping feedback - active session in progress", category: .feedback)
            return
        }

        // Phase 2: Use FeedbackManager
        let completedBlocks = feedbackManager.getCompletedBlocksAwaitingFeedback()

        AppLogger.debug("Checking for completed blocks: Found \(completedBlocks.count) blocks awaiting feedback", category: .feedback)

        // Show feedback for the first completed block (one at a time)
        if let firstBlock = completedBlocks.first, blockAwaitingFeedback == nil {
            AppLogger.debug("Setting block for feedback: \(firstBlock.title)", category: .feedback)
            // When using .sheet(item:), just set the item to trigger the sheet
            blockAwaitingFeedback = firstBlock
        } else if blockAwaitingFeedback != nil {
            AppLogger.debug("Skipping - already showing feedback for: \(blockAwaitingFeedback?.title ?? "unknown")", category: .feedback)
        }
    }

    private func applyDarkModeSetting() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else { return }

        window.overrideUserInterfaceStyle = isDarkMode ? .dark : .light
    }

    private func createFocusBlockCreatorConfig(flow: SmartFocusBlockCreatorConfig.CreationFlow = .adaptiveInterface) -> SmartFocusBlockCreatorConfig {
        let activeBlock = focusBlockManager.getActiveBlock()
        let todayEvents = calendarManager.todayEvents.filter { !$0.isAllDay }

        let context: SmartFocusBlockCreatorConfig.CreationContext
        if let active = activeBlock {
            context = .hasActiveBlock(active)
        } else if !todayEvents.isEmpty {
            context = .hasConflicts(todayEvents)
        } else {
            context = .noActiveBlock
        }

        // Check for pending coach action context
        let preselectedType = coachActionHandler.pendingBlockCreation?.activity
        let preferredStartTime = coachActionHandler.pendingBlockCreation?.time

        // Clear the pending context after consuming it
        if coachActionHandler.pendingBlockCreation != nil {
            // Defer clearing to allow sheet to read values
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                coachActionHandler.clearPendingContext()
            }
        }

        return SmartFocusBlockCreatorConfig(
            preselectedType: preselectedType,
            preferredStartTime: preferredStartTime,
            source: .user,
            context: context,
            flow: flow
        )
    }
}
