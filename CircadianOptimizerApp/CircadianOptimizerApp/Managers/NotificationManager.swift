import Foundation
import UserNotifications
import SwiftUI

/// Manages all app notifications with smart scheduling and user preference respect
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    // MARK: - Published Properties
    
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    
    // MARK: - Private Properties
    
    private let center = UNUserNotificationCenter.current()
    private let permissionManager = PermissionManager.shared
    private var focusBlockManager: FocusBlockManager?
    private var healthKitManager: HealthKitManager?
    
    // MARK: - Notification Categories
    
    enum NotificationCategory: String, CaseIterable {
        case energyDip = "ENERGY_DIP"
        case mealTime = "MEAL_TIME"
        case focusBlock = "FOCUS_BLOCK"
        case streak = "STREAK"
        case sleepDebt = "SLEEP_DEBT"
        
        var displayName: String {
            switch self {
            case .energyDip: return "Energy Dip Alerts"
            case .mealTime: return "Meal Time Reminders"
            case .focusBlock: return "Focus Block Reminders"
            case .streak: return "Streak Reminders"
            case .sleepDebt: return "Sleep Debt Alerts"
            }
        }
        
        var description: String {
            switch self {
            case .energyDip: return "Get notified when your energy is naturally low"
            case .mealTime: return "Reminders for optimal meal timing"
            case .focusBlock: return "Reminders before scheduled focus blocks"
            case .streak: return "Motivational reminders to maintain your streak"
            case .sleepDebt: return "Alerts when sleep debt affects your energy"
            }
        }
    }
    
    // MARK: - Initialization
    
    override init() {
        super.init()
        
        center.delegate = self
        setupNotificationCategories()
        checkAuthorizationStatus()
    }
    
    // MARK: - Manager Setup
    
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }
    
    func setHealthKitManager(_ manager: HealthKitManager) {
        self.healthKitManager = manager
    }
    
    // MARK: - Permission Management
    
    func requestNotificationPermission() {
        permissionManager.requestNotificationPermission()
    }
    
    func checkAuthorizationStatus() {
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.authorizationStatus = settings.authorizationStatus
            }
        }
    }
    
    // MARK: - Smart Notification Scheduling
    
    /// Schedule all smart notifications based on user preferences and current state
    func scheduleSmartNotifications() {
        // Check current authorization status before proceeding
        checkAuthorizationStatus()
        
        // Use a small delay to ensure the status is updated
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self = self else { return }
            
            guard self.authorizationStatus == .authorized else {
                AppLogger.warning("❌ Notifications not authorized (status: \(self.authorizationStatus))", category: .general)
                return
            }
            
            self.performNotificationScheduling()
        }
    }
    
    private func performNotificationScheduling() {
        guard permissionManager.notificationsEnabled else {
            AppLogger.warning("❌ Notifications disabled by user", category: .general)
            return
        }
        
        // Clear existing notifications
        clearAllNotifications()
        
        var totalScheduled = 0
        
        // Count scheduled notifications for each type
        scheduleEnergyDipNotifications()
        scheduleMealTimeNotifications()
        scheduleFocusBlockReminders()
        scheduleStreakReminders()
        scheduleSleepDebtAlerts()
        
        // Query pending notifications for logging
        center.getPendingNotificationRequests { requests in
            AppLogger.success("✅ Scheduled \(requests.count) notifications", category: .general)
        }
    }
    
    // MARK: - Energy Dip Notifications
    
    private func scheduleEnergyDipNotifications() {
        guard permissionManager.energyDipNotifications else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Schedule for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            // Energy dip times: 6-7 hours after wake (afternoon dip)
            let dipHour = (wakeHour + 6) % 24
            let dipTime = calendar.date(bySettingHour: dipHour, minute: 0, second: 0, of: day) ?? day
            
            // Only schedule if it's in the future
            if dipTime > now {
                let content = UNMutableNotificationContent()
                content.title = "Energy Dip Alert"
                content.body = "Your energy is naturally low right now. Consider a 10-minute NSDR session or light movement."
                content.sound = .default
                content.categoryIdentifier = NotificationCategory.energyDip.rawValue
                content.userInfo = ["type": "energy_dip", "hour": dipHour]
                
                let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.hour, .minute], from: dipTime), repeats: false)
                let request = UNNotificationRequest(identifier: "energy_dip_\(dayOffset)_\(dipHour)", content: content, trigger: trigger)
                
                center.add(request) { error in
                    if let error = error {
                        AppLogger.error("Failed to schedule energy dip notification: \(error.localizedDescription)", category: .general)
                    }
                }
            }
        }
    }
    
    // MARK: - Meal Time Notifications
    
    private func scheduleMealTimeNotifications() {
        guard permissionManager.mealTimeNotifications else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        
        // Calculate meal times using MealTimingManager
        let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        
        // Schedule for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            // Schedule breakfast reminder (15 minutes before)
            let breakfastReminder = calendar.date(byAdding: .minute, value: -15, to: mealTimes.breakfastStart) ?? mealTimes.breakfastStart
            if breakfastReminder > now {
                scheduleMealNotification(
                    mealType: "Breakfast",
                    time: breakfastReminder,
                    message: "Time for breakfast! Your metabolism is ready for fuel.",
                    identifier: "breakfast_\(dayOffset)"
                )
            }
            
            // Schedule lunch reminder (15 minutes before)
            let lunchReminder = calendar.date(byAdding: .minute, value: -15, to: mealTimes.lunchStart) ?? mealTimes.lunchStart
            if lunchReminder > now {
                scheduleMealNotification(
                    mealType: "Lunch",
                    time: lunchReminder,
                    message: "Lunch time! Perfect timing for social connection and moderate fuel.",
                    identifier: "lunch_\(dayOffset)"
                )
            }
            
            // Schedule dinner reminder (15 minutes before)
            let dinnerReminder = calendar.date(byAdding: .minute, value: -15, to: mealTimes.dinnerStart) ?? mealTimes.dinnerStart
            if dinnerReminder > now {
                scheduleMealNotification(
                    mealType: "Dinner",
                    time: dinnerReminder,
                    message: "Dinner time! Light meal for optimal sleep quality.",
                    identifier: "dinner_\(dayOffset)"
                )
            }
        }
    }
    
    private func scheduleMealNotification(mealType: String, time: Date, message: String, identifier: String) {
        let content = UNMutableNotificationContent()
        content.title = "\(mealType) Reminder"
        content.body = message
        content.sound = .default
        content.categoryIdentifier = NotificationCategory.mealTime.rawValue
        content.userInfo = ["type": "meal_time", "meal": mealType.lowercased()]
        
        let calendar = Calendar.current
        let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: time), repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        center.add(request) { error in
            if let error = error {
                AppLogger.error("Failed to schedule \(mealType.lowercased()) notification: \(error.localizedDescription)", category: .general)
            }
        }
    }
    
    // MARK: - Focus Block Reminders
    
    private func scheduleFocusBlockReminders() {
        guard permissionManager.focusBlockReminders else { return }
        
        let calendar = Calendar.current
        let now = Date()
        
        // Get upcoming focus blocks for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            let dayStart = calendar.startOfDay(for: day)
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            
            let upcomingBlocks = focusBlockManager?.focusBlocks.filter { block in
                block.startTime >= dayStart && block.startTime < dayEnd && block.startTime > now
            }
            
            for block in upcomingBlocks ?? [] {
                // Schedule reminder 10 minutes before
                let reminderTime = calendar.date(byAdding: .minute, value: -10, to: block.startTime) ?? block.startTime
                
                if reminderTime > now {
                    let content = UNMutableNotificationContent()
                    content.title = "Focus Block Starting Soon"
                    content.body = "\(block.title) starts in 10 minutes. Time to prepare!"
                    content.sound = .default
                    content.categoryIdentifier = NotificationCategory.focusBlock.rawValue
                    content.userInfo = ["type": "focus_block", "blockId": block.id.uuidString]
                    
                    let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminderTime), repeats: false)
                    let request = UNNotificationRequest(identifier: "focus_block_\(block.id.uuidString)", content: content, trigger: trigger)
                    
                    center.add(request) { error in
                        if let error = error {
                            AppLogger.error("Failed to schedule focus block reminder: \(error.localizedDescription)", category: .general)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Streak Reminders
    
    private func scheduleStreakReminders() {
        guard permissionManager.streakReminders else { return }

        let calendar = Calendar.current
        let now = Date()
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let currentStreak = StreakManager.shared.currentStreak

        // Schedule for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }

            // Streak reminder: 2 hours before sleep time
            let reminderHour = (sleepHour - 2 + 24) % 24
            let reminderTime = calendar.date(bySettingHour: reminderHour, minute: 0, second: 0, of: day) ?? day

            if reminderTime > now {
                let content = UNMutableNotificationContent()
                content.title = "Streak Check-in"
                content.body = "Don't forget to complete a focus block today to maintain your streak!"
                content.sound = .default
                content.categoryIdentifier = NotificationCategory.streak.rawValue
                content.userInfo = ["type": "streak_reminder"]

                let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.hour, .minute], from: reminderTime), repeats: false)
                let request = UNNotificationRequest(identifier: "streak_\(dayOffset)", content: content, trigger: trigger)

                center.add(request) { error in
                    if let error = error {
                        AppLogger.error("Failed to schedule streak reminder: \(error.localizedDescription)", category: .general)
                    }
                }
            }

            // Streak Risk Notification (11 PM) - Only schedule for today if streak exists and no activity yet
            if dayOffset == 0 && currentStreak > 0 && !StreakManager.shared.todayHasActivity {
                let riskHour = 23  // 11 PM
                let riskTime = calendar.date(bySettingHour: riskHour, minute: 0, second: 0, of: day) ?? day

                if riskTime > now {
                    let riskContent = UNMutableNotificationContent()
                    riskContent.title = "⏰ Streak at Risk!"
                    riskContent.body = "Don't break your \(currentStreak)-day streak! Quick check-in or create a block saves it."
                    riskContent.sound = .default
                    riskContent.categoryIdentifier = NotificationCategory.streak.rawValue
                    riskContent.userInfo = ["type": "streak_risk"]

                    // Add action buttons
                    let createBlockAction = UNNotificationAction(identifier: "CREATE_BLOCK", title: "Create Block", options: .foreground)
                    let checkEnergyAction = UNNotificationAction(identifier: "CHECK_ENERGY", title: "Check Energy", options: .foreground)
                    let dismissAction = UNNotificationAction(identifier: "DISMISS", title: "Dismiss", options: [])

                    let streakCategory = UNNotificationCategory(
                        identifier: "STREAK_RISK",
                        actions: [createBlockAction, checkEnergyAction, dismissAction],
                        intentIdentifiers: [],
                        options: []
                    )
                    center.setNotificationCategories([streakCategory])

                    riskContent.categoryIdentifier = "STREAK_RISK"

                    let riskTrigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.hour, .minute], from: riskTime), repeats: false)
                    let riskRequest = UNNotificationRequest(identifier: "streak_risk", content: riskContent, trigger: riskTrigger)

                    center.add(riskRequest) { error in
                        if let error = error {
                            AppLogger.error("Failed to schedule streak risk notification: \(error.localizedDescription)", category: .general)
                        } else {
                            AppLogger.success("✅ Streak risk notification scheduled for 11 PM", category: .general)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Sleep Debt Alerts
    
    private func scheduleSleepDebtAlerts() {
        guard permissionManager.sleepDebtAlerts else { return }
        
        // Only schedule if we have HealthKit data and sleep debt
        guard let healthKit = healthKitManager,
              healthKit.sleepDebt > 0 else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Schedule sleep debt alert for tomorrow morning (1 hour after wake)
        let alertHour = (wakeHour + 1) % 24
        let alertTime = calendar.date(bySettingHour: alertHour, minute: 0, second: 0, of: calendar.date(byAdding: .day, value: 1, to: now) ?? now) ?? now
        
        if alertTime > now {
            let sleepDebtHours = healthKit.sleepDebtHours
            let content = UNMutableNotificationContent()
            content.title = "Sleep Debt Alert"
            content.body = "You have \(String(format: "%.1f", sleepDebtHours))h sleep debt. Consider lighter activities today."
            content.sound = .default
            content.categoryIdentifier = NotificationCategory.sleepDebt.rawValue
            content.userInfo = ["type": "sleep_debt", "debt_hours": sleepDebtHours]
            
            let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: alertTime), repeats: false)
            let request = UNNotificationRequest(identifier: "sleep_debt_alert", content: content, trigger: trigger)
            
            center.add(request) { error in
                if let error = error {
                    AppLogger.error("Failed to schedule sleep debt alert: \(error.localizedDescription)", category: .general)
                }
            }
        }
    }
    
    // MARK: - Notification Management
    
    func clearAllNotifications() {
        center.removeAllPendingNotificationRequests()
        AppLogger.info("Cleared all pending notifications", category: .general)
    }
    
    func clearNotifications(for category: NotificationCategory) {
        center.getPendingNotificationRequests { requests in
            let identifiersToRemove = requests.compactMap { request in
                request.content.categoryIdentifier == category.rawValue ? request.identifier : nil
            }
            
            self.center.removePendingNotificationRequests(withIdentifiers: identifiersToRemove)
            AppLogger.info("Cleared \(identifiersToRemove.count) notifications for \(category.displayName)", category: .general)
        }
    }
    
    // MARK: - User Preferences
    
    func saveUserPreferences() {
        // Preferences are now managed by PermissionManager
        // Reschedule notifications when preferences change
        scheduleSmartNotifications()
    }
    
    // MARK: - Notification Categories Setup
    
    private func setupNotificationCategories() {
        let energyDipAction = UNNotificationAction(identifier: "NSDR_ACTION", title: "Start NSDR", options: [])
        let energyDipCategory = UNNotificationCategory(identifier: NotificationCategory.energyDip.rawValue, actions: [energyDipAction], intentIdentifiers: [], options: [])
        
        let mealAction = UNNotificationAction(identifier: "MEAL_ACTION", title: "Log Meal", options: [])
        let mealCategory = UNNotificationCategory(identifier: NotificationCategory.mealTime.rawValue, actions: [mealAction], intentIdentifiers: [], options: [])
        
        let focusAction = UNNotificationAction(identifier: "FOCUS_ACTION", title: "Start Focus Block", options: [])
        let focusCategory = UNNotificationCategory(identifier: NotificationCategory.focusBlock.rawValue, actions: [focusAction], intentIdentifiers: [], options: [])
        
        let streakAction = UNNotificationAction(identifier: "STREAK_ACTION", title: "Create Focus Block", options: [])
        let streakCategory = UNNotificationCategory(identifier: NotificationCategory.streak.rawValue, actions: [streakAction], intentIdentifiers: [], options: [])
        
        let sleepAction = UNNotificationAction(identifier: "SLEEP_ACTION", title: "View Sleep Data", options: [])
        let sleepCategory = UNNotificationCategory(identifier: NotificationCategory.sleepDebt.rawValue, actions: [sleepAction], intentIdentifiers: [], options: [])
        
        center.setNotificationCategories([energyDipCategory, mealCategory, focusCategory, streakCategory, sleepCategory])
    }
    
    // MARK: - In-App Notifications
    
    /// Shows an in-app notification overlay
    private func showInAppNotification(
        title: String,
        message: String,
        type: InAppNotification.NotificationType = .info,
        icon: String = "bell.fill",
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        let notification = InAppNotification(
            title: title,
            message: message,
            type: type,
            icon: icon,
            actionTitle: actionTitle,
            action: action
        )
        
        InAppNotificationManager.shared.showNotification(notification)
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Show notifications even when app is in foreground
        completionHandler([.banner, .sound])
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        if let type = userInfo["type"] as? String {
            switch type {
            case "energy_dip":
                AppLogger.info("User tapped energy dip notification", category: .general)
                // Show in-app notification
                showInAppNotification(
                    title: "Energy Dip Detected",
                    message: "Your energy is naturally low. Consider taking a break or doing a quick recovery session.",
                    type: .info,
                    icon: "battery.25",
                    actionTitle: "Start Recovery",
                    action: {
                        // Could trigger NSDR flow
                        AppLogger.info("User chose to start recovery from notification", category: .general)
                    }
                )
            case "meal_time":
                AppLogger.info("User tapped meal time notification", category: .general)
                // Show in-app notification
                showInAppNotification(
                    title: "Meal Time Reminder",
                    message: "It's time for your optimal meal window. Eating now will support your circadian rhythm.",
                    type: .info,
                    icon: "fork.knife",
                    actionTitle: "Log Meal",
                    action: {
                        // Could open meal logging
                        AppLogger.info("User chose to log meal from notification", category: .general)
                    }
                )
            case "focus_block":
                AppLogger.info("User tapped focus block notification", category: .general)
                // Show in-app notification
                showInAppNotification(
                    title: "Focus Block Starting",
                    message: "Your scheduled focus block is about to begin. Get ready for a productive session!",
                    type: .success,
                    icon: "brain.head.profile",
                    actionTitle: "Start Now",
                    action: {
                        // Could open focus block
                        AppLogger.info("User chose to start focus block from notification", category: .general)
                    }
                )
            case "streak_reminder":
                AppLogger.info("User tapped streak reminder", category: .general)
                // Show in-app notification
                showInAppNotification(
                    title: "Streak Reminder",
                    message: "Don't break your focus streak! You're doing great - keep it up!",
                    type: .success,
                    icon: "flame.fill",
                    actionTitle: "Create Block",
                    action: {
                        // Could open focus block creator
                        AppLogger.info("User chose to create focus block from streak reminder", category: .general)
                    }
                )
            case "sleep_debt":
                AppLogger.info("User tapped sleep debt alert", category: .general)
                // Could open sleep data view
            default:
                break
            }
        }
        
        completionHandler()
    }
}
