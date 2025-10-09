import SwiftUI
import UIKit

// MARK: - Main App View
struct MainAppView: View {
    @State private var selectedTab: Tab = .home
    @StateObject private var locationManager = LocationManager()
    @StateObject private var healthKitManager = HealthKitManager()
    @StateObject private var calendarManager = CalendarManager()
    @StateObject private var focusBlockManager = FocusBlockManager()
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var permissionManager = PermissionManager.shared

    // Phase 2: New separated managers
    @StateObject private var energyProfileManager = EnergyProfileManager()
    @StateObject private var energyScoringEngine: EnergyScoringEngine
    @StateObject private var feedbackManager = FeedbackManager()

    @Environment(\.colorScheme) var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("isDarkMode") private var isDarkMode = false
    @AppStorage("energyDisplayMode") private var energyDisplayMode = true // Unified system (always true)

    // Energy feedback management
    @State private var blockAwaitingFeedback: FocusBlockManager.FocusBlock?
    @State private var feedbackCheckTimer: Timer?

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
                    HomeView(locationManager: locationManager, healthKitManager: healthKitManager, focusBlockManager: focusBlockManager, selectedTab: $selectedTab, energyDisplayMode: energyDisplayMode)
                        .tag(Tab.home)

                    // Phase 4: Uses @EnvironmentObject for focusBlockManager
                    ScheduleView(calendarManager: calendarManager, energyDisplayMode: energyDisplayMode)
                        .tag(Tab.schedule)

                    // Phase 4: Uses @EnvironmentObject for focusBlockManager
                    CoachView(energyDisplayMode: energyDisplayMode)
                        .tag(Tab.coach)

                    ProfileView(focusBlockManager: focusBlockManager, healthKitManager: healthKitManager)
                        .tag(Tab.profile)
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))

                // Custom Tab Bar
                CustomTabBar(selectedTab: $selectedTab)
            }
            
            // In-App Notification Overlay
            InAppNotificationOverlay()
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
            
            // Request calendar permission if needed and enabled
            if permissionManager.calendarEnabled && calendarManager.authorizationStatus == .notDetermined {
                calendarManager.requestCalendarAccess()
            }

            // Request HealthKit permission and load sleep data if enabled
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
}
