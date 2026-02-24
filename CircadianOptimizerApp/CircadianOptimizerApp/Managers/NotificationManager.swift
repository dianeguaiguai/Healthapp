import Foundation
import UserNotifications
import SwiftUI
import CloudKit

/// Manages OS-level system notifications (push notifications, badges, sounds)
///
/// **Responsibility:** iOS UserNotifications framework integration
/// - Schedules local notifications for focus blocks, meal times, energy dips
/// - Manages notification permissions and authorization
/// - Handles notification delivery, scheduling, and cancellation
/// - Integrates with iOS notification center (appears in notification shade)
///
/// **NOT responsible for:** In-app UI overlays (see InAppNotificationManager)
///
/// **Usage:**
/// ```swift
/// // Schedule a focus block reminder
/// NotificationManager.shared.scheduleFocusBlockReminder(
///     for: focusBlock,
///     minutesBefore: 5
/// )
/// ```
class NotificationManager: NSObject, ObservableObject {
    static let shared = NotificationManager()
    
    // MARK: - Published Properties
    
    @Published var authorizationStatus: UNAuthorizationStatus = .notDetermined
    
    // MARK: - Private Properties
    
    private let center = UNUserNotificationCenter.current()
    private let permissionManager = PermissionManager.shared
    private var focusBlockManager: FocusBlockManager?
    private var healthKitManager: HealthKitManager?
    
    /// Tracks scheduled notification fire times for smart throttling (15-min window)
    private var scheduledFireTimes: [Date] = []
    private let throttleWindowSeconds: TimeInterval = 15 * 60 // 15 minutes
    
    // MARK: - Notification Categories
    
    enum NotificationCategory: String, CaseIterable {
        case dailyBriefing = "DAILY_BRIEFING"
        case mealTime = "MEAL_TIME"
        case focusBlock = "FOCUS_BLOCK"
        case hydration = "HYDRATION"
        case family = "FAMILY"
        
        var displayName: String {
            switch self {
            case .dailyBriefing: return "Daily Briefing"
            case .mealTime: return "Meal Reminders"
            case .focusBlock: return "Focus Block Reminders"
            case .hydration: return "Hydration Reminders"
            case .family: return "Family Notifications"
            }
        }
        
        var description: String {
            switch self {
            case .dailyBriefing: return "Morning summary with sleep quality, energy outlook, and streak status"
            case .mealTime: return "Reminders for optimal meal timing"
            case .focusBlock: return "Reminders before scheduled focus blocks"
            case .hydration: return "Regular reminders to drink water throughout the day"
            case .family: return "Nudges, invites, and challenge updates from family members"
            }
        }
        
        var icon: String {
            switch self {
            case .dailyBriefing: return "sun.max.fill"
            case .mealTime: return "fork.knife"
            case .focusBlock: return "target"
            case .hydration: return "drop.fill"
            case .family: return "person.2.fill"
            }
        }
        
        var color: Color {
            switch self {
            case .dailyBriefing: return .orange
            case .mealTime: return .green
            case .focusBlock: return .blue
            case .hydration: return .cyan
            case .family: return .purple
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
        // 🔐 [SECURITY] NotificationManager cannot directly request permissions
        // Only authorized entry points (onboarding, profile settings) may request permissions
        AppLogger.warning("[NOTIFICATION_MANAGER] Unauthorized permission request blocked - use PermissionGate from authorized entry points only", category: .permissions)

        // For backwards compatibility during transition, still delegate to PermissionManager for status checking only
        // permissionManager.requestNotificationPermission() // REMOVED - unauthorized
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
        
        // Clear existing notifications and reset throttle
        clearAllNotifications()
        resetThrottleTracking()
        
        // Schedule core notification types
        scheduleDailyBriefing()
        scheduleMealTimeNotifications()
        scheduleFocusBlockReminders()
        
        // Query pending notifications for detailed logging
        center.getPendingNotificationRequests { requests in
            let now = Date()
            let formatter = DateFormatter()
            formatter.dateStyle = .none
            formatter.timeStyle = .short

            AppLogger.success("✅ Scheduled \(requests.count) notifications", category: .general)
            AppLogger.info("🕐 Current time: \(formatter.string(from: now))", category: .general)

            if requests.isEmpty {
                AppLogger.warning("⚠️ No notifications were scheduled! Check timing and permissions.", category: .general)
            } else {
                AppLogger.info("📅 Next few notifications:", category: .general)

                // Sort by next fire time and show first 5
                let sortedRequests = requests.compactMap { request -> (request: UNNotificationRequest, fireDate: Date)? in
                    if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                        if let date = Calendar.current.nextDate(after: now, matching: trigger.dateComponents, matchingPolicy: .nextTime) {
                            return (request, date)
                        }
                    } else if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
                        let fireDate = now.addingTimeInterval(trigger.timeInterval)
                        return (request, fireDate)
                    }
                    return nil
                }.sorted { $0.fireDate < $1.fireDate }.prefix(5)

                for (index, item) in sortedRequests.enumerated() {
                    let timeUntil = item.fireDate.timeIntervalSince(now)
                    let timeString = timeUntil > 3600 ?
                        String(format: "%.1fh", timeUntil / 3600) :
                        String(format: "%.0fm", timeUntil / 60)

                    AppLogger.info("  \(index + 1). \(item.request.content.title) in \(timeString) (\(formatter.string(from: item.fireDate)))", category: .general)
                }
            }
        }
    }
    
    // MARK: - Daily Briefing Notification
    
    /// Schedules a single morning notification combining sleep quality, energy outlook,
    /// streak status, and sleep debt warning (replaces: Energy Dip, Streak, Sleep Debt)
    private func scheduleDailyBriefing() {
        guard permissionManager.dailyBriefingNotifications else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)
        
        // Schedule for next 3 days, 30 minutes after wake time
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            // 30 minutes after wake
            var briefingMinute = wakeMinute + 30
            var briefingHour = wakeHour
            if briefingMinute >= 60 {
                briefingMinute -= 60
                briefingHour = (briefingHour + 1) % 24
            }
            
            guard let briefingTime = calendar.date(bySettingHour: briefingHour, minute: briefingMinute, second: 0, of: day) else { continue }
            guard briefingTime > now else { continue }
            
            // Build concise briefing body
            var bodyParts: [String] = []
            
            // Sleep quality (available for tomorrow from HealthKit, placeholder for future days)
            if dayOffset == 0, let healthKit = healthKitManager {
                let sleepHours = healthKit.lastNightSleep / 3600.0
                let quality = healthKit.sleepQuality
                if sleepHours > 0 && quality != "Unknown" && quality != "No data" {
                    bodyParts.append("Sleep: \(String(format: "%.1f", sleepHours))h (\(quality))")
                }
            }
            
            // Energy outlook
            let peakHours = UserPreferencesManager.shared.peakEnergyHours
            if let firstPeak = peakHours.sorted().first {
                let peakFormatted = firstPeak > 12 ? "\(firstPeak - 12) PM" : "\(firstPeak) AM"
                bodyParts.append("Peak energy around \(peakFormatted)")
            }
            
            // Streak status
            let currentStreak = StreakManager.shared.currentStreak
            if currentStreak > 0 {
                bodyParts.append("\(currentStreak)-day streak")
            }
            
            // Sleep debt warning
            if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
                let debtHours = healthKit.sleepDebtHours
                if debtHours >= 1.0 {
                    bodyParts.append("\(String(format: "%.1f", debtHours))h sleep debt — pace yourself")
                }
            }
            
            // Fallback if no data available yet
            if bodyParts.isEmpty {
                bodyParts.append("Check your energy outlook and plan your day")
            }
            
            let content = UNMutableNotificationContent()
            content.title = "Good Morning — Daily Briefing"
            content.body = bodyParts.joined(separator: " · ")
            content.sound = .default
            content.categoryIdentifier = NotificationCategory.dailyBriefing.rawValue
            content.userInfo = ["type": "daily_briefing"]
            
            let trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: briefingTime),
                repeats: false
            )
            let request = UNNotificationRequest(identifier: "daily_briefing_\(dayOffset)", content: content, trigger: trigger)
            
            center.add(request) { error in
                if let error = error {
                    AppLogger.error("Failed to schedule daily briefing: \(error.localizedDescription)", category: .general)
                }
            }
        }
    }
    
    // MARK: - Meal Time Notifications
    
    private func scheduleMealTimeNotifications() {
        guard permissionManager.mealTimeNotifications else { return }
        
        // Check if IF is active - if so, schedule IF-specific notifications
        if IntermittentFastingManager.shared.isActive {
            scheduleIFMealNotifications()
        } else {
            scheduleTraditionalMealNotifications()
        }
    }
    
    private func scheduleTraditionalMealNotifications() {
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        
        // calculateMealTimes returns times anchored to "today" — extract hour/minute
        // and project onto each target day using the reliable bySettingHour API.
        let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        
        let breakfastHour = calendar.component(.hour, from: mealTimes.breakfastStart)
        let breakfastMinute = calendar.component(.minute, from: mealTimes.breakfastStart)
        let lunchHour = calendar.component(.hour, from: mealTimes.lunchStart)
        let lunchMinute = calendar.component(.minute, from: mealTimes.lunchStart)
        let dinnerHour = calendar.component(.hour, from: mealTimes.dinnerStart)
        let dinnerMinute = calendar.component(.minute, from: mealTimes.dinnerStart)
        
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            guard let dayBreakfastStart = calendar.date(bySettingHour: breakfastHour, minute: breakfastMinute, second: 0, of: day),
                  let dayLunchStart = calendar.date(bySettingHour: lunchHour, minute: lunchMinute, second: 0, of: day),
                  let dayDinnerStart = calendar.date(bySettingHour: dinnerHour, minute: dinnerMinute, second: 0, of: day) else {
                continue
            }
            
            // Schedule breakfast reminder (15 minutes before)
            let breakfastReminder = calendar.date(byAdding: .minute, value: -15, to: dayBreakfastStart) ?? dayBreakfastStart
            if breakfastReminder > now {
                scheduleMealNotification(
                    mealType: "Breakfast",
                    time: breakfastReminder,
                    message: "Time for breakfast! Your metabolism is ready for fuel.",
                    identifier: "breakfast_\(dayOffset)"
                )
            }
            
            // Schedule lunch reminder (15 minutes before)
            let lunchReminder = calendar.date(byAdding: .minute, value: -15, to: dayLunchStart) ?? dayLunchStart
            if lunchReminder > now {
                scheduleMealNotification(
                    mealType: "Lunch",
                    time: lunchReminder,
                    message: "Lunch time! Perfect timing for social connection and moderate fuel.",
                    identifier: "lunch_\(dayOffset)"
                )
            }
            
            // Schedule dinner reminder (15 minutes before)
            let dinnerReminder = calendar.date(byAdding: .minute, value: -15, to: dayDinnerStart) ?? dayDinnerStart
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
    
    private func scheduleIFMealNotifications() {
        let fastingManager = IntermittentFastingManager.shared
        guard let eatingWindowStart = fastingManager.eatingWindowStart,
              let eatingWindowEnd = fastingManager.eatingWindowEnd,
              let fastingProtocol = fastingManager.activeProtocol else {
            // Fall back to traditional if IF settings incomplete
            scheduleTraditionalMealNotifications()
            return
        }
        
        let calendar = Calendar.current
        let now = Date()
        
        // Schedule for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            // Get eating window times for this specific day
            let dayStartHour = calendar.component(.hour, from: eatingWindowStart)
            let dayStartMinute = calendar.component(.minute, from: eatingWindowStart)
            let dayEndHour = calendar.component(.hour, from: eatingWindowEnd)
            let dayEndMinute = calendar.component(.minute, from: eatingWindowEnd)
            
            guard let windowStart = calendar.date(bySettingHour: dayStartHour, minute: dayStartMinute, second: 0, of: day),
                  let windowEnd = calendar.date(bySettingHour: dayEndHour, minute: dayEndMinute, second: 0, of: day) else {
                continue
            }
            
            let windowDuration = windowEnd.timeIntervalSince(windowStart)
            let windowHours = windowDuration / 3600
            
            // Schedule notifications based on protocol
            if fastingProtocol == .omad {
                // OMAD: One notification when eating window opens
                let reminderTime = calendar.date(byAdding: .minute, value: -15, to: windowStart) ?? windowStart
                if reminderTime > now {
                    scheduleMealNotification(
                        mealType: "Eating Window",
                        time: reminderTime,
                        message: "Your eating window opens in 15 minutes! Time to prepare your meal.",
                        identifier: "if_eating_window_\(dayOffset)"
                    )
                }
            } else if windowHours <= 4 {
                // Short windows (4 hours or less): 1-2 meals
                // Notify when eating window opens
                let windowOpenReminder = calendar.date(byAdding: .minute, value: -15, to: windowStart) ?? windowStart
                if windowOpenReminder > now {
                    scheduleMealNotification(
                        mealType: "Eating Window Opens",
                        time: windowOpenReminder,
                        message: "Your eating window opens soon! Time to break your fast.",
                        identifier: "if_window_open_\(dayOffset)"
                    )
                }
                
                // Optional: Main meal reminder for 4-hour windows (if window allows)
                if windowHours >= 3 {
                    let mainMealTime = calendar.date(byAdding: .hour, value: 2, to: windowStart) ?? windowStart
                    let mainMealReminder = calendar.date(byAdding: .minute, value: -15, to: mainMealTime) ?? mainMealTime
                    if mainMealReminder > now && mainMealReminder < windowEnd {
                        scheduleMealNotification(
                            mealType: "Main Meal",
                            time: mainMealReminder,
                            message: "Time for your main meal! Largest meal of your eating window.",
                            identifier: "if_main_meal_\(dayOffset)"
                        )
                    }
                }
            } else if windowHours <= 6 {
                // Medium windows (6 hours): Typically 2 meals
                // Eating window opens
                let windowOpenReminder = calendar.date(byAdding: .minute, value: -15, to: windowStart) ?? windowStart
                if windowOpenReminder > now {
                    scheduleMealNotification(
                        mealType: "First Meal",
                        time: windowOpenReminder,
                        message: "Your eating window opens soon! Time to break your fast.",
                        identifier: "if_first_meal_\(dayOffset)"
                    )
                }
                
                // Second meal (main meal) - 2-3 hours after window opens
                let mainMealTime = calendar.date(byAdding: .hour, value: 2, to: windowStart) ?? windowStart
                let mainMealReminder = calendar.date(byAdding: .minute, value: -15, to: mainMealTime) ?? mainMealTime
                if mainMealReminder > now && mainMealReminder < windowEnd {
                    scheduleMealNotification(
                        mealType: "Second Meal",
                        time: mainMealReminder,
                        message: "Time for your main meal! Complete your daily nutrition.",
                        identifier: "if_second_meal_\(dayOffset)"
                    )
                }
            } else {
                // Longer windows (8 hours): 2-3 meals
                // Eating window opens
                let windowOpenReminder = calendar.date(byAdding: .minute, value: -15, to: windowStart) ?? windowStart
                if windowOpenReminder > now {
                    scheduleMealNotification(
                        mealType: "First Meal",
                        time: windowOpenReminder,
                        message: "Your eating window opens soon! Time to break your fast.",
                        identifier: "if_first_meal_\(dayOffset)"
                    )
                }
                
                // Main meal - 3-4 hours after window opens
                let mainMealTime = calendar.date(byAdding: .hour, value: 3, to: windowStart) ?? windowStart
                let mainMealReminder = calendar.date(byAdding: .minute, value: -15, to: mainMealTime) ?? mainMealTime
                if mainMealReminder > now && mainMealReminder < windowEnd {
                    scheduleMealNotification(
                        mealType: "Main Meal",
                        time: mainMealReminder,
                        message: "Time for your main meal! Largest meal of your eating window.",
                        identifier: "if_main_meal_\(dayOffset)"
                    )
                }
                
                // Optional: Reminder 1 hour before window closes (for final meal/snack)
                let windowCloseReminder = calendar.date(byAdding: .hour, value: -1, to: windowEnd) ?? windowEnd
                if windowCloseReminder > now && windowCloseReminder > mainMealReminder {
                    scheduleMealNotification(
                        mealType: "Final Meal",
                        time: windowCloseReminder,
                        message: "Your eating window closes in 1 hour. Optional final meal or snack.",
                        identifier: "if_final_meal_\(dayOffset)"
                    )
                }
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
        
        // Apply smart throttling to avoid clustering with nearby notifications
        let actualTime = throttledTime(for: time)
        let calendar = Calendar.current
        let trigger = UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: actualTime), repeats: false)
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
        
        // Re-schedule completion notifications for currently active blocks
        // (these get wiped by clearAllNotifications during the scheduling cycle)
        let activeBlocks = focusBlockManager?.focusBlocks.filter { block in
            block.stoppedAt == nil && block.actualDuration == nil
            && now >= block.startTime && now <= block.endTime
        }
        for block in activeBlocks ?? [] {
            scheduleFocusBlockCompletionNotification(for: block)
        }
        
        // Get upcoming (not yet started) focus blocks for next 3 days
        for dayOffset in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
            
            let dayStart = calendar.startOfDay(for: day)
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            
            let upcomingBlocks = focusBlockManager?.focusBlocks.filter { block in
                block.startTime >= dayStart && block.startTime < dayEnd && block.startTime > now
                && block.stoppedAt == nil && block.actualDuration == nil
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
                
                // Schedule start and completion notifications for future blocks
                scheduleFocusBlockStartNotification(for: block)
                scheduleFocusBlockCompletionNotification(for: block)
            }
        }
    }
    
    // MARK: - Focus Block Session Notifications (Start & Completion)
    
    /// Schedule a notification that fires when a focus block starts.
    /// Useful for scheduled blocks where the user may not be in the app.
    func scheduleFocusBlockStartNotification(for block: FocusBlock) {
        guard permissionManager.focusBlockReminders else { return }
        
        let calendar = Calendar.current
        let now = Date()
        
        let content = UNMutableNotificationContent()
        content.title = "Focus Session Started"
        content.body = "\(block.title) (\(Int(block.duration / 60)) min) is now in progress. Stay focused!"
        content.sound = .default
        content.categoryIdentifier = NotificationCategory.focusBlock.rawValue
        content.userInfo = ["type": "focus_block_start", "blockId": block.id.uuidString]
        
        let trigger: UNNotificationTrigger
        if block.startTime.timeIntervalSince(now) > 5 {
            // Scheduled block: fire at the start time
            trigger = UNCalendarNotificationTrigger(
                dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: block.startTime),
                repeats: false
            )
        } else {
            // Immediate "Start Now" block: fire in 1 second
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        }
        
        let request = UNNotificationRequest(
            identifier: "focus_start_\(block.id.uuidString)",
            content: content,
            trigger: trigger
        )
        
        center.add(request) { error in
            if let error = error {
                AppLogger.error("Failed to schedule focus start notification: \(error.localizedDescription)", category: .general)
            }
        }
    }
    
    /// Schedule a notification that fires when a focus block's planned duration ends.
    func scheduleFocusBlockCompletionNotification(for block: FocusBlock) {
        guard permissionManager.focusBlockReminders else { return }
        
        let calendar = Calendar.current
        let now = Date()
        
        guard block.endTime > now else { return }
        
        let durationMinutes = Int(block.duration / 60)
        
        let content = UNMutableNotificationContent()
        content.title = "Focus Session Complete!"
        content.body = "Great work! You finished \(block.title) (\(durationMinutes) min). Time to take a break."
        content.sound = .default
        content.categoryIdentifier = NotificationCategory.focusBlock.rawValue
        content.userInfo = ["type": "focus_block_complete", "blockId": block.id.uuidString]
        
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: block.endTime),
            repeats: false
        )
        let request = UNNotificationRequest(
            identifier: "focus_complete_\(block.id.uuidString)",
            content: content,
            trigger: trigger
        )
        
        center.add(request) { error in
            if let error = error {
                AppLogger.error("Failed to schedule focus completion notification: \(error.localizedDescription)", category: .general)
            }
        }
    }
    
    /// Fire an immediate notification when the user manually stops a focus session.
    func sendFocusBlockStoppedNotification(for block: FocusBlock, actualDuration: TimeInterval) {
        guard permissionManager.focusBlockReminders else { return }
        
        let actualMinutes = Int(actualDuration / 60)
        let plannedMinutes = Int(block.duration / 60)
        
        let content = UNMutableNotificationContent()
        content.title = "Focus Session Ended"
        content.body = "\(block.title) completed — \(actualMinutes) of \(plannedMinutes) min. Nice effort!"
        content.sound = .default
        content.categoryIdentifier = NotificationCategory.focusBlock.rawValue
        content.userInfo = ["type": "focus_block_stopped", "blockId": block.id.uuidString]
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "focus_stopped_\(block.id.uuidString)",
            content: content,
            trigger: trigger
        )
        
        center.add(request) { error in
            if let error = error {
                AppLogger.error("Failed to send focus stopped notification: \(error.localizedDescription)", category: .general)
            }
        }
    }
    
    // MARK: - Notification Management
    
    func clearAllNotifications() {
        // Clear all notifications EXCEPT hydration reminders (managed separately by HydrationManager)
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self = self else { return }
            
            let identifiersToRemove = requests.compactMap { request in
                // Keep hydration reminders - they're managed by HydrationManager
                request.identifier.hasPrefix("hydration_reminder_") ? nil : request.identifier
            }
            
            self.center.removePendingNotificationRequests(withIdentifiers: identifiersToRemove)
            AppLogger.info("Cleared \(identifiersToRemove.count) notifications (kept hydration reminders)", category: .general)
        }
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

    // MARK: - Debug & Testing

    /// Schedule a test notification that fires in 5 seconds for immediate verification
    func scheduleTestNotification() {
        let content = UNMutableNotificationContent()
        content.title = "🧪 Test Notification"
        content.body = "This is a test notification to verify the notification system is working. Time: \(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))"
        content.sound = .default
        content.categoryIdentifier = NotificationCategory.dailyBriefing.rawValue
        content.userInfo = ["type": "test_notification"]

        // Schedule for 5 seconds from now
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: "test_notification_\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)

        center.add(request) { error in
            if let error = error {
                AppLogger.error("❌ Failed to schedule test notification: \(error)", category: .general)
            } else {
                AppLogger.success("✅ Test notification scheduled for 5 seconds from now", category: .general)
            }
        }
    }

    /// Get details about all pending notifications for debugging
    func debugPendingNotifications() {
        // First check authorization status
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                AppLogger.info("🔐 Notification Authorization Status:", category: .general)
                AppLogger.info("  Authorization: \(settings.authorizationStatus)", category: .general)
                AppLogger.info("  Alert Setting: \(settings.alertSetting)", category: .general)
                AppLogger.info("  Badge Setting: \(settings.badgeSetting)", category: .general)
                AppLogger.info("  Sound Setting: \(settings.soundSetting)", category: .general)
                AppLogger.info("  Notification Center Setting: \(settings.notificationCenterSetting)", category: .general)
                AppLogger.info("  Lock Screen Setting: \(settings.lockScreenSetting)", category: .general)

                // Check if banners are specifically enabled
                if #available(iOS 15.0, *) {
                    AppLogger.info("  Banner Setting: \(settings.alertStyle)", category: .general)
                }
            }
        }

        center.getPendingNotificationRequests { requests in
            AppLogger.info("📊 Pending notifications debug info:", category: .general)
            AppLogger.info("Total pending: \(requests.count)", category: .general)

            if requests.isEmpty {
                AppLogger.warning("⚠️ No pending notifications found!", category: .general)
                AppLogger.info("💡 Possible causes:", category: .general)
                AppLogger.info("  1. Notifications scheduled for times that already passed", category: .general)
                AppLogger.info("  2. Permission denied or insufficient", category: .general)
                AppLogger.info("  3. App-level notification preferences disabled", category: .general)
                return
            }

            for request in requests.prefix(10) { // Show first 10
                let content = request.content
                let identifier = request.identifier

                var scheduledTime = "Unknown"
                if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                    let components = trigger.dateComponents
                    if let hour = components.hour, let minute = components.minute {
                        scheduledTime = String(format: "%02d:%02d", hour, minute)
                    }
                } else if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
                    let fireDate = Date().addingTimeInterval(trigger.timeInterval)
                    scheduledTime = DateFormatter.localizedString(from: fireDate, dateStyle: .none, timeStyle: .short)
                }

                AppLogger.info("📋 [\(identifier)] '\(content.title)' at \(scheduledTime)", category: .general)
            }

            if requests.count > 10 {
                AppLogger.info("... and \(requests.count - 10) more", category: .general)
            }
        }
    }

    // MARK: - Notification Categories Setup
    
    private func setupNotificationCategories() {
        // Daily Briefing — open app
        let briefingAction = UNNotificationAction(identifier: "BRIEFING_ACTION", title: "View Details", options: [.foreground])
        let briefingCategory = UNNotificationCategory(identifier: NotificationCategory.dailyBriefing.rawValue, actions: [briefingAction], intentIdentifiers: [], options: [])
        
        // Meal reminders
        let mealAction = UNNotificationAction(identifier: "MEAL_ACTION", title: "Log Meal", options: [])
        let mealCategory = UNNotificationCategory(identifier: NotificationCategory.mealTime.rawValue, actions: [mealAction], intentIdentifiers: [], options: [])
        
        // Focus block reminders
        let focusAction = UNNotificationAction(identifier: "FOCUS_ACTION", title: "Start Focus Block", options: [.foreground])
        let focusCategory = UNNotificationCategory(identifier: NotificationCategory.focusBlock.rawValue, actions: [focusAction], intentIdentifiers: [], options: [])
        
        // Hydration reminders
        let log250Action = UNNotificationAction(identifier: "LOG_250ML", title: "Logged 250ml", options: [])
        let log500Action = UNNotificationAction(identifier: "LOG_500ML", title: "Logged 500ml", options: [])
        let hydrationCategory = UNNotificationCategory(identifier: NotificationCategory.hydration.rawValue, actions: [log250Action, log500Action], intentIdentifiers: [], options: [])
        
        // Family notifications
        let familyCategory = UNNotificationCategory(identifier: NotificationCategory.family.rawValue, actions: [], intentIdentifiers: [], options: [])
        
        center.setNotificationCategories([briefingCategory, mealCategory, focusCategory, hydrationCategory, familyCategory])
    }
    
    // MARK: - Hydration Reminders
    
    /// Schedule a hydration reminder at a specific time
    /// - Parameters:
    ///   - time: The time to schedule the reminder
    ///   - customBody: Optional custom message body (for pre-focus-block reminders)
    func scheduleHydrationReminder(at time: Date, customBody: String? = nil) {
        let content = UNMutableNotificationContent()
        content.title = "Time to Hydrate!"
        content.body = customBody ?? "Drinking water boosts focus and cognitive performance."
        content.sound = .default
        content.categoryIdentifier = "HYDRATION"
        content.userInfo = ["type": "hydration"]
        
        // Note: Hydration category is set up in setupNotificationCategories()
        // No need to set it here as it would overwrite existing categories
        
        // Create trigger from date components
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: time)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        
        // Create unique identifier based on time
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmm"
        let identifier = "hydration_reminder_\(formatter.string(from: time))"
        
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        center.add(request) { error in
            if let error = error {
                AppLogger.error("Failed to schedule hydration reminder: \(error)", category: .general)
            } else {
                AppLogger.debug("Scheduled hydration reminder for \(time)", category: .general)
            }
        }
    }
    
    /// Cancel notifications with a specific prefix
    /// - Parameter prefix: The identifier prefix to match
    func cancelNotifications(withPrefix prefix: String) {
        center.getPendingNotificationRequests { requests in
            let identifiersToRemove = requests.compactMap { request in
                request.identifier.hasPrefix(prefix) ? request.identifier : nil
            }
            
            self.center.removePendingNotificationRequests(withIdentifiers: identifiersToRemove)
            AppLogger.debug("Cancelled \(identifiersToRemove.count) notifications with prefix '\(prefix)'", category: .general)
        }
    }
    
    // MARK: - Smart Throttling
    
    /// Returns the next available fire time that doesn't conflict with the throttle window.
    /// If `desiredTime` is within 15 minutes of an already-scheduled notification, it gets pushed forward.
    private func throttledTime(for desiredTime: Date) -> Date {
        var candidate = desiredTime
        
        // Keep pushing forward until we find a gap
        for _ in 0..<5 { // max 5 shifts (75 min)
            let hasConflict = scheduledFireTimes.contains { existing in
                abs(existing.timeIntervalSince(candidate)) < throttleWindowSeconds
            }
            if !hasConflict { break }
            candidate = candidate.addingTimeInterval(throttleWindowSeconds)
        }
        
        scheduledFireTimes.append(candidate)
        return candidate
    }
    
    /// Reset throttle tracking (called at start of scheduling cycle)
    private func resetThrottleTracking() {
        scheduledFireTimes.removeAll()
    }
    
    // MARK: - Backward Compatibility Stubs
    
    /// No-op: Progress nudges have been removed to avoid interrupting deep focus.
    /// Kept as a stub so FocusBlockManager compiles without changes.
    func scheduleProgressNudges(for block: FocusBlock) {
        // Intentionally empty — progress nudges removed in notification overhaul
    }
    
    /// No-op: Progress nudges have been removed.
    func cancelProgressNudges(for blockId: UUID) {
        // Intentionally empty — progress nudges removed in notification overhaul
    }
    
    // MARK: - Focus Block Notification Management
    
    /// Cancel all notifications related to a focus block (reminders, etc.)
    /// This is called when a block is stopped early to prevent notifications from firing after completion
    /// - Parameter blockId: The ID of the focus block
    func cancelBlockCompletionNotification(for blockId: UUID) {
        let blockIdString = blockId.uuidString
        
        // Get all pending notifications and filter for this block
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self = self else { return }
            
            var identifiersToCancel: [String] = []
            
            for request in requests {
                let identifier = request.identifier
                let userInfo = request.content.userInfo
                
                // Check if this notification is related to the block
                if let notificationBlockId = userInfo["blockId"] as? String, notificationBlockId == blockIdString {
                    identifiersToCancel.append(identifier)
                } else if identifier.contains(blockIdString) {
                    // Also catch notifications with block ID in identifier (progress nudges, reminders, etc.)
                    identifiersToCancel.append(identifier)
                }
            }
            
            if !identifiersToCancel.isEmpty {
                self.center.removePendingNotificationRequests(withIdentifiers: identifiersToCancel)
                AppLogger.debug("Cancelled \(identifiersToCancel.count) notification(s) for block \(blockIdString): \(identifiersToCancel.joined(separator: ", "))", category: .focusBlock)
            } else {
                AppLogger.debug("No pending notifications found to cancel for block \(blockIdString)", category: .focusBlock)
            }
        }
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
        let userInfo = notification.request.content.userInfo
        
        // Route family/CloudKit notifications to FamilyNotificationService
        if CKNotification(fromRemoteNotificationDictionary: userInfo) != nil {
            FamilyNotificationService.shared.handleForegroundNotification(notification)
            completionHandler([.banner, .sound, .badge])
            return
        }
        
        // Route family local notifications (nudges, invites)
        if userInfo["nudgeId"] != nil || userInfo["inviteToken"] != nil {
            FamilyNotificationService.shared.handleForegroundNotification(notification)
            completionHandler([.banner, .sound, .badge])
            return
        }
        
        // Handle hydration notifications with custom popup instead of system banner
        if let type = userInfo["type"] as? String, type == "hydration" {
            let message = notification.request.content.body
            HydrationPopupManager.shared.show(message: message)
            completionHandler([.sound])
            return
        }
        
        // Show all other notifications as banner + sound
        completionHandler([.banner, .sound])
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        // Route family/CloudKit notifications to FamilyNotificationService
        if CKNotification(fromRemoteNotificationDictionary: userInfo) != nil {
            FamilyNotificationService.shared.handleNotificationResponse(response)
            completionHandler()
            return
        }
        
        // Route family local notifications (nudges, invites)
        if userInfo["nudgeId"] != nil || userInfo["inviteToken"] != nil {
            FamilyNotificationService.shared.handleNotificationResponse(response)
            completionHandler()
            return
        }
        
        if let type = userInfo["type"] as? String {
            switch type {
            case "daily_briefing":
                AppLogger.info("User tapped daily briefing", category: .general)
                showInAppNotification(
                    title: "Daily Briefing",
                    message: response.notification.request.content.body,
                    type: .info,
                    icon: "sun.max.fill"
                )
            case "meal_time":
                AppLogger.info("User tapped meal time notification", category: .general)
                showInAppNotification(
                    title: "Meal Time Reminder",
                    message: "It's time for your optimal meal window.",
                    type: .info,
                    icon: "fork.knife",
                    actionTitle: "Log Meal",
                    action: {
                        AppLogger.info("User chose to log meal from notification", category: .general)
                    }
                )
            case "focus_block":
                AppLogger.info("User tapped focus block notification", category: .general)
                showInAppNotification(
                    title: "Focus Block Starting",
                    message: "Your scheduled focus block is about to begin.",
                    type: .success,
                    icon: "brain.head.profile",
                    actionTitle: "Start Now",
                    action: {
                        AppLogger.info("User chose to start focus block from notification", category: .general)
                    }
                )
            case "focus_block_start":
                AppLogger.info("User tapped focus session start notification", category: .general)
                showInAppNotification(
                    title: "Focus Session Active",
                    message: response.notification.request.content.body,
                    type: .success,
                    icon: "brain.head.profile"
                )
            case "focus_block_complete", "focus_block_stopped":
                AppLogger.info("User tapped focus session completion notification", category: .general)
                showInAppNotification(
                    title: "Session Complete",
                    message: response.notification.request.content.body,
                    type: .success,
                    icon: "checkmark.circle.fill"
                )
            case "hydration":
                AppLogger.info("User tapped hydration reminder", category: .general)
                let message = response.notification.request.content.body
                HydrationPopupManager.shared.show(message: message)
                if response.actionIdentifier == "LOG_250ML" {
                    HydrationManager.shared.logHydration(amount: 250)
                    AppLogger.info("Logged 250ml from notification action", category: .health)
                } else if response.actionIdentifier == "LOG_500ML" {
                    HydrationManager.shared.logHydration(amount: 500)
                    AppLogger.info("Logged 500ml from notification action", category: .health)
                }
            default:
                break
            }
        }
        
        completionHandler()
    }
}
