import Foundation
import SwiftUI

// MARK: - Streak Manager
class StreakManager: ObservableObject {
    static let shared = StreakManager()

    // MARK: - Published Properties
    @Published var currentStreak: Int {
        didSet { UserDefaults.standard.set(currentStreak, forKey: Keys.currentStreak) }
    }

    @Published var longestStreak: Int {
        didSet { UserDefaults.standard.set(longestStreak, forKey: Keys.longestStreak) }
    }

    @Published var totalActiveDays: Int {
        didSet { UserDefaults.standard.set(totalActiveDays, forKey: Keys.totalActiveDays) }
    }

    @Published var lastActivityDate: Date? {
        didSet {
            if let date = lastActivityDate {
                UserDefaults.standard.set(date, forKey: Keys.lastActivityDate)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.lastActivityDate)
            }
        }
    }

    @Published var todayHasActivity: Bool = false

    // MARK: - Streak Freeze Properties (Duolingo-inspired)
    @Published var streakFreezeAvailable: Bool = false {
        didSet { UserDefaults.standard.set(streakFreezeAvailable, forKey: Keys.streakFreezeAvailable) }
    }

    @Published var streakFreezeUsedThisWeek: Bool = false {
        didSet { UserDefaults.standard.set(streakFreezeUsedThisWeek, forKey: Keys.streakFreezeUsedThisWeek) }
    }

    @Published var streakFreezeGracePeriodEnd: Date? = nil {
        didSet {
            if let date = streakFreezeGracePeriodEnd {
                UserDefaults.standard.set(date, forKey: Keys.streakFreezeGracePeriodEnd)
            } else {
                UserDefaults.standard.removeObject(forKey: Keys.streakFreezeGracePeriodEnd)
            }
        }
    }

    // MARK: - UserDefaults Keys
    private enum Keys {
        static let currentStreak = "currentStreak"
        static let longestStreak = "longestStreak"
        static let totalActiveDays = "totalActiveDays"
        static let lastActivityDate = "lastActivityDate"
        static let activeDatesSet = "activeDatesSet"
        static let streakFreezeAvailable = "streakFreezeAvailable"
        static let streakFreezeUsedThisWeek = "streakFreezeUsedThisWeek"
        static let streakFreezeGracePeriodEnd = "streakFreezeGracePeriodEnd"
        static let lastStreakFreezeReset = "lastStreakFreezeReset"
    }

    // Set of all active dates (for calendar visualization)
    private var activeDates: Set<String> {
        get {
            let array = UserDefaults.standard.stringArray(forKey: Keys.activeDatesSet) ?? []
            return Set(array)
        }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: Keys.activeDatesSet)
        }
    }

    // MARK: - Initialization
    private init() {
        self.currentStreak = UserDefaults.standard.integer(forKey: Keys.currentStreak)
        self.longestStreak = UserDefaults.standard.integer(forKey: Keys.longestStreak)
        self.totalActiveDays = UserDefaults.standard.integer(forKey: Keys.totalActiveDays)
        self.lastActivityDate = UserDefaults.standard.object(forKey: Keys.lastActivityDate) as? Date
        self.streakFreezeAvailable = UserDefaults.standard.bool(forKey: Keys.streakFreezeAvailable)
        self.streakFreezeUsedThisWeek = UserDefaults.standard.bool(forKey: Keys.streakFreezeUsedThisWeek)
        self.streakFreezeGracePeriodEnd = UserDefaults.standard.object(forKey: Keys.streakFreezeGracePeriodEnd) as? Date

        // Check if today already has activity
        self.todayHasActivity = checkTodayHasActivity()

        // Update streak status on init (in case app wasn't opened yesterday)
        updateStreakStatus()

        // Check if streak freeze needs weekly reset (every Sunday)
        checkStreakFreezeReset()

        // Check if streak freeze should be unlocked (7+ day streak)
        updateStreakFreezeAvailability()
    }

    // MARK: - Public Methods

    /// Call this when user completes a meaningful activity (focus block, energy check-in)
    func recordActivity() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Check if this is first activity today
        let wasFirstActivityToday = !todayHasActivity

        // Mark today as active
        let dateKey = dateToString(today)
        var dates = activeDates
        dates.insert(dateKey)
        activeDates = dates
        todayHasActivity = true

        // Only update streak if this is the first activity today
        guard wasFirstActivityToday else { return }

        if let lastActivity = lastActivityDate {
            let lastActivityDay = calendar.startOfDay(for: lastActivity)
            let daysBetween = calendar.dateComponents([.day], from: lastActivityDay, to: today).day ?? 0

            if daysBetween == 0 {
                // Same day - no streak change
                return
            } else if daysBetween == 1 {
                // Consecutive day - increment streak
                currentStreak += 1
                totalActiveDays += 1

                // Update longest streak if needed
                if currentStreak > longestStreak {
                    longestStreak = currentStreak
                }
                
                // Award XP for maintaining streak
                let xpSystem = XPLevelSystem.shared
                xpSystem.addXP(
                    XPLevelSystem.XPSource.streak.xpValue,
                    source: .streak,
                    description: "Maintained \(currentStreak) day streak"
                )
            } else {
                // Streak broken - start new streak
                currentStreak = 1
                totalActiveDays += 1
            }
        } else {
            // First ever activity
            currentStreak = 1
            longestStreak = 1
            totalActiveDays = 1
        }

        lastActivityDate = today

        // Check for milestone achievements
        checkForMilestones()

        // Update streak freeze availability
        updateStreakFreezeAvailability()
    }

    /// Check if user is at risk of losing streak (call at app launch)
    func isStreakAtRisk() -> Bool {
        guard currentStreak > 0 else { return false }
        guard !todayHasActivity else { return false }

        let calendar = Calendar.current
        let now = Date()
        let hour = calendar.component(.hour, from: now)

        // At risk if it's after 8 PM and no activity today
        return hour >= 20
    }

    /// Reset streak (for testing or user request)
    func resetStreak() {
        currentStreak = 0
        lastActivityDate = nil
        todayHasActivity = false
    }

    /// Check if a specific date has activity (for calendar visualization)
    func hasActivity(on date: Date) -> Bool {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        let dateKey = dateToString(day)
        return activeDates.contains(dateKey)
    }

    /// Get streak status message
    func getStreakMessage() -> String {
        if currentStreak == 0 {
            return "Start your streak today!"
        } else if currentStreak == 1 {
            return "1 day streak"
        } else {
            return "\(currentStreak) day streak"
        }
    }

    /// Get streak emoji
    func getStreakEmoji() -> String {
        if currentStreak == 0 {
            return "💫"
        } else if currentStreak < 3 {
            return "🔥"
        } else if currentStreak < 7 {
            return "🔥🔥"
        } else if currentStreak < 30 {
            return "🔥🔥🔥"
        } else {
            return "🏆"
        }
    }

    // MARK: - Private Methods

    private func checkTodayHasActivity() -> Bool {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let dateKey = dateToString(today)
        return activeDates.contains(dateKey)
    }

    /// Update streak status with grace period consideration
    private func updateStreakStatus() {
        guard let lastActivity = lastActivityDate else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastActivityDay = calendar.startOfDay(for: lastActivity)
        let daysBetween = calendar.dateComponents([.day], from: lastActivityDay, to: today).day ?? 0

        // Check if in grace period
        if daysBetween > 1 && isInGracePeriod() {
            AppLogger.info("Streak protected by grace period", category: .general)
            return
        }

        // If more than 1 day has passed without activity, break the streak
        if daysBetween > 1 {
            currentStreak = 0
            AppLogger.info("Streak broken after \(daysBetween) days", category: .general)
        }
    }

    private func dateToString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    // MARK: - Milestone Integration (Milestones feature removed)

    /// Check for milestone achievements and trigger celebrations
    private func checkForMilestones() {
        // Milestones feature removed
        return
    }

    // MARK: - Streak Freeze Methods (Duolingo-inspired)

    /// Update streak freeze availability based on current streak
    private func updateStreakFreezeAvailability() {
        // Unlock streak freeze after achieving 7-day milestone
        if currentStreak >= 7 && !streakFreezeAvailable {
            streakFreezeAvailable = true
            AppLogger.success("🛡️ Streak Freeze unlocked!", category: .general)
        }
    }
    

    /// Use streak freeze to protect streak (24h grace period)
    func useStreakFreeze() {
        guard streakFreezeAvailable && !streakFreezeUsedThisWeek else {
            AppLogger.warning("Streak freeze not available", category: .general)
            return
        }

        // Extend grace period by 24 hours
        let gracePeriodEnd = Date().addingTimeInterval(86400) // 24 hours
        streakFreezeGracePeriodEnd = gracePeriodEnd
        streakFreezeUsedThisWeek = true

        AppLogger.success("🛡️ Streak Freeze activated! Grace period: 24 hours", category: .general)
    }

    /// Check if currently in streak freeze grace period
    func isInGracePeriod() -> Bool {
        guard let gracePeriodEnd = streakFreezeGracePeriodEnd else { return false }
        return Date() < gracePeriodEnd
    }

    /// Reset streak freeze weekly (every Sunday)
    private func checkStreakFreezeReset() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastReset = UserDefaults.standard.object(forKey: Keys.lastStreakFreezeReset) as? Date

        // Check if it's Sunday and we haven't reset this week
        if calendar.component(.weekday, from: today) == 1 { // Sunday = 1
            if let lastReset = lastReset {
                let daysSinceReset = calendar.dateComponents([.day], from: lastReset, to: today).day ?? 0
                if daysSinceReset >= 7 {
                    // Reset streak freeze
                    streakFreezeUsedThisWeek = false
                    streakFreezeGracePeriodEnd = nil
                    UserDefaults.standard.set(today, forKey: Keys.lastStreakFreezeReset)
                    AppLogger.info("🛡️ Streak Freeze reset for new week", category: .general)
                }
            } else {
                // First time - set last reset
                UserDefaults.standard.set(today, forKey: Keys.lastStreakFreezeReset)
            }
        }
    }
}
