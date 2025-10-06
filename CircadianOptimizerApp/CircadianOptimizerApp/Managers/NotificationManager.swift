import Foundation
import UserNotifications
import SwiftUI

/// Manages all app notifications with smart scheduling and user preference respect
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    // MARK: - Published Properties
    
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    @Published var notificationsEnabled: Bool = true
    @Published var energyDipNotifications: Bool = true
    @Published var mealTimeNotifications: Bool = true
    @Published var focusBlockReminders: Bool = true
    @Published var streakReminders: Bool = true
    @Published var sleepDebtAlerts: Bool = true
    
    // MARK: - Private Properties
    
    private let center = UNUserNotificationCenter.current()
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
        loadUserPreferences()
        setupNotificationCategories()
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
        center.requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                if granted {
                    self?.authorizationStatus = .authorized
                    AppLogger.success("Notification permission granted", category: .general)
                } else {
                    self?.authorizationStatus = .denied
                    AppLogger.warning("Notification permission denied: \(error?.localizedDescription ?? "Unknown error")", category: .general)
                }
            }
        }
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
        guard authorizationStatus == .authorized && notificationsEnabled else {
            AppLogger.info("Notifications not authorized or disabled", category: .general)
            return
        }
        
        // Clear existing notifications
        clearAllNotifications()
        
        // Schedule different types of notifications
        scheduleEnergyDipNotifications()
        scheduleMealTimeNotifications()
        scheduleFocusBlockReminders()
        scheduleStreakReminders()
        scheduleSleepDebtAlerts()
        
        AppLogger.info("Smart notifications scheduled", category: .general)
    }
    
    // MARK: - Energy Dip Notifications
    
    private func scheduleEnergyDipNotifications() {
        guard energyDipNotifications else { return }
        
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
        guard mealTimeNotifications else { return }
        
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
        guard focusBlockReminders else { return }
        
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
        guard streakReminders else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let sleepHour = calendar.component(.hour, from: sleepTime)
        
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
        }
    }
    
    // MARK: - Sleep Debt Alerts
    
    private func scheduleSleepDebtAlerts() {
        guard sleepDebtAlerts else { return }
        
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
    
    private func loadUserPreferences() {
        notificationsEnabled = UserDefaults.standard.object(forKey: "notificationsEnabled") as? Bool ?? true
        energyDipNotifications = UserDefaults.standard.object(forKey: "energyDipNotifications") as? Bool ?? true
        mealTimeNotifications = UserDefaults.standard.object(forKey: "mealTimeNotifications") as? Bool ?? true
        focusBlockReminders = UserDefaults.standard.object(forKey: "focusBlockReminders") as? Bool ?? true
        streakReminders = UserDefaults.standard.object(forKey: "streakReminders") as? Bool ?? true
        sleepDebtAlerts = UserDefaults.standard.object(forKey: "sleepDebtAlerts") as? Bool ?? true
    }
    
    func saveUserPreferences() {
        UserDefaults.standard.set(notificationsEnabled, forKey: "notificationsEnabled")
        UserDefaults.standard.set(energyDipNotifications, forKey: "energyDipNotifications")
        UserDefaults.standard.set(mealTimeNotifications, forKey: "mealTimeNotifications")
        UserDefaults.standard.set(focusBlockReminders, forKey: "focusBlockReminders")
        UserDefaults.standard.set(streakReminders, forKey: "streakReminders")
        UserDefaults.standard.set(sleepDebtAlerts, forKey: "sleepDebtAlerts")
        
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
                // Could trigger NSDR flow
            case "meal_time":
                AppLogger.info("User tapped meal time notification", category: .general)
                // Could open meal logging
            case "focus_block":
                AppLogger.info("User tapped focus block notification", category: .general)
                // Could open focus block
            case "streak_reminder":
                AppLogger.info("User tapped streak reminder", category: .general)
                // Could open focus block creator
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
