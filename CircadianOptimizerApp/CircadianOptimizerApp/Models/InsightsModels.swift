import Foundation
import SwiftUI

// MARK: - Energy Point
/// Represents an energy data point at a specific hour
struct EnergyPoint: Identifiable, Codable {
    let id: String
    let hour: Int // 0-23
    let energy: Double // 0-100
    let timestamp: Date? // Optional timestamp for determining if it's today
    
    init(hour: Int, energy: Double, timestamp: Date? = nil) {
        self.id = "\(hour)"
        self.hour = hour
        self.energy = energy
        self.timestamp = timestamp
    }
}

// MARK: - Health Action
/// Represents a health action with type, time, and icon
struct HealthAction: Identifiable, Codable {
    let id: String
    let type: HealthActionType
    let time: Double // Hour as Double (0.0-23.99)
    let icon: String
    let timestamp: Date
    
    init(type: HealthActionType, time: Double, icon: String? = nil, timestamp: Date = Date()) {
        self.id = UUID().uuidString
        self.type = type
        self.time = time
        self.icon = icon ?? type.icon
        self.timestamp = timestamp
    }
}

// MARK: - Health Action Type
/// Enum for health action types (maps to ActionType)
enum HealthActionType: String, Codable, CaseIterable {
    case water = "water"
    case meals = "meals"
    case coffee = "coffee"
    case exercise = "exercise"
    case sleep = "sleep"
    case light = "light"
    case recovery = "recovery"
    case movement = "movement"
    case focus = "focus"
    
    var displayName: String {
        switch self {
        case .water: return "Water"
        case .meals: return "Meals"
        case .coffee: return "Coffee"
        case .exercise: return "Exercise"
        case .sleep: return "Sleep"
        case .light: return "Light"
        case .recovery: return "Recovery"
        case .movement: return "Movement"
        case .focus: return "Focus"
        }
    }
    
    var icon: String {
        switch self {
        case .water: return "💧"
        case .meals: return "🍽️"
        case .coffee: return "☕"
        case .exercise: return "💪"
        case .sleep: return "😴"
        case .light: return "☀️"
        case .recovery: return "☘️"
        case .movement: return "🚶‍♂️"
        case .focus: return "🎯"
        }
    }
    
    var color: Color {
        switch self {
        case .water: return .cyan
        case .meals: return .orange
        case .coffee: return .brown
        case .exercise: return .purple
        case .sleep: return .indigo
        case .light: return .orange
        case .recovery: return .green
        case .movement: return .mint
        case .focus: return .red
        }
    }
}

// MARK: - Day Data
/// Represents a single day's energy and activity data
struct DayData: Identifiable, Codable {
    let id: String
    let date: Date
    let day: String // Day name (e.g., "Monday", "Dec 9")
    let emoji: String // Day emoji
    let energyData: [EnergyPoint] // 24-hour energy curve
    let actions: [HealthAction] // Health actions for the day
    let avgEnergy: Double // Average energy for the day
    let totalActions: Int // Total number of actions
    let waterCount: Int
    let mealCount: Int
    let workoutCount: Int
    
    init(
        date: Date,
        day: String,
        emoji: String,
        energyData: [EnergyPoint],
        actions: [HealthAction],
        avgEnergy: Double,
        totalActions: Int,
        waterCount: Int,
        mealCount: Int,
        workoutCount: Int
    ) {
        self.id = UUID().uuidString
        self.date = date
        self.day = day
        self.emoji = emoji
        self.energyData = energyData
        self.actions = actions
        self.avgEnergy = avgEnergy
        self.totalActions = totalActions
        self.waterCount = waterCount
        self.mealCount = mealCount
        self.workoutCount = workoutCount
    }
}

// MARK: - Week Data
/// Represents a week's energy and activity data
struct WeekData: Identifiable, Codable {
    let id: String
    let startDate: Date
    let endDate: Date
    let days: [DayData] // 7 days of data
    let weekAverage: Double // Average energy across the week
    let bestDay: DayData? // Day with highest average energy
    let totalWaterIntake: Int // Total glasses/units of water
    let activeDays: Int // Days with workouts
    
    init(
        startDate: Date,
        endDate: Date,
        days: [DayData],
        weekAverage: Double,
        bestDay: DayData?,
        totalWaterIntake: Int,
        activeDays: Int
    ) {
        self.id = UUID().uuidString
        self.startDate = startDate
        self.endDate = endDate
        self.days = days
        self.weekAverage = weekAverage
        self.bestDay = bestDay
        self.totalWaterIntake = totalWaterIntake
        self.activeDays = activeDays
    }
    
    // Mock data for previews
    static func mockData() -> WeekData {
        let calendar = Calendar.current
        let today = Date()
        let startDate = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        let endDate = today
        
        let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let emojis = ["🌅", "☀️", "🌤️", "⛅", "🌦️", "🌈", "🌙"]
        
        var days: [DayData] = []
        for i in 0..<7 {
            let date = calendar.date(byAdding: .day, value: i, to: startDate) ?? today
            let dayName = dayNames[i]
            let emoji = emojis[i]
            
            // Generate mock energy curve (24 hours)
            var energyPoints: [EnergyPoint] = []
            for hour in 0..<24 {
                let baseEnergy = 50.0 + Double.random(in: -20...30)
                let energy = max(0, min(100, baseEnergy + sin(Double(hour) * .pi / 12) * 20))
                energyPoints.append(EnergyPoint(hour: hour, energy: energy))
            }
            
            // Generate mock actions
            var actions: [HealthAction] = []
            actions.append(HealthAction(type: .water, time: 8.0))
            actions.append(HealthAction(type: .meals, time: 9.0))
            actions.append(HealthAction(type: .exercise, time: 10.0))
            actions.append(HealthAction(type: .water, time: 14.0))
            actions.append(HealthAction(type: .meals, time: 13.0))
            
            let avgEnergy = energyPoints.map { $0.energy }.reduce(0, +) / Double(energyPoints.count)
            
            days.append(DayData(
                date: date,
                day: dayName,
                emoji: emoji,
                energyData: energyPoints,
                actions: actions,
                avgEnergy: avgEnergy,
                totalActions: actions.count,
                waterCount: 2,
                mealCount: 2,
                workoutCount: i % 3 == 0 ? 1 : 0
            ))
        }
        
        let weekAvg = days.map { $0.avgEnergy }.reduce(0, +) / Double(days.count)
        let bestDay = days.max(by: { $0.avgEnergy < $1.avgEnergy })
        let totalWater = days.map { $0.waterCount }.reduce(0, +)
        let activeDays = days.filter { $0.workoutCount > 0 }.count
        
        return WeekData(
            startDate: startDate,
            endDate: endDate,
            days: days,
            weekAverage: weekAvg,
            bestDay: bestDay,
            totalWaterIntake: totalWater,
            activeDays: activeDays
        )
    }
}

// MARK: - Monthly Data
/// Represents a month's aggregated energy and activity data
struct MonthlyData: Identifiable, Codable {
    let id: String
    let month: Date // First day of the month
    let weeks: [WeekData] // Weeks in the month
    let monthlyAverage: Double
    let totalActions: Int
    let bestWeek: WeekData?
    
    init(
        month: Date,
        weeks: [WeekData],
        monthlyAverage: Double,
        totalActions: Int,
        bestWeek: WeekData?
    ) {
        self.id = UUID().uuidString
        self.month = month
        self.weeks = weeks
        self.monthlyAverage = monthlyAverage
        self.totalActions = totalActions
        self.bestWeek = bestWeek
    }
    
    static func mockData() -> MonthlyData {
        var weeks: [WeekData] = []
        for _ in 0..<4 {
            weeks.append(WeekData.mockData())
        }
        
        let monthlyAvg = weeks.map { $0.weekAverage }.reduce(0, +) / Double(weeks.count)
        let totalActions = weeks.flatMap { $0.days }.map { $0.totalActions }.reduce(0, +)
        let bestWeek = weeks.max(by: { $0.weekAverage < $1.weekAverage })
        
        return MonthlyData(
            month: Date(),
            weeks: weeks,
            monthlyAverage: monthlyAvg,
            totalActions: totalActions,
            bestWeek: bestWeek
        )
    }
}

// MARK: - Calendar Day
/// Represents a day in the calendar heatmap
struct CalendarDay: Identifiable {
    let id: String
    let dayNumber: Int
    let dayData: DayData?
    let isToday: Bool
    let isFromPreviousMonth: Bool
    let isFromNextMonth: Bool
    
    init(dayNumber: Int, dayData: DayData? = nil, isToday: Bool = false, isFromPreviousMonth: Bool = false, isFromNextMonth: Bool = false) {
        self.id = UUID().uuidString
        self.dayNumber = dayNumber
        self.dayData = dayData
        self.isToday = isToday
        self.isFromPreviousMonth = isFromPreviousMonth
        self.isFromNextMonth = isFromNextMonth
    }
}

// MARK: - Energy Level Enum
enum EnergyLevel: CaseIterable {
    case low, medium, high, veryHigh
    
    var color: Color {
        switch self {
        case .low: return Color(red: 0.94, green: 0.27, blue: 0.27)
        case .medium: return Color(red: 0.96, green: 0.62, blue: 0.04)
        case .high: return Color(red: 0.10, green: 0.73, blue: 0.51)
        case .veryHigh: return Color(red: 0.06, green: 0.50, blue: 0.35)
        }
    }
    
    var label: String {
        switch self {
        case .low: return "Low"
        case .medium: return "Med"
        case .high: return "High"
        case .veryHigh: return "Peak"
        }
    }
}

// MARK: - Day Data Energy Level Extension
extension DayData {
    var energyLevel: EnergyLevel {
        switch avgEnergy {
        case 0..<40: return .low
        case 40..<65: return .medium
        case 65..<85: return .high
        default: return .veryHigh
        }
    }
}

// MARK: - Month Data (for Monthly View)
/// Extended month data structure for the monthly view UI
struct MonthData {
    let month: Date
    let monthName: String
    let year: Int
    let calendarDays: [CalendarDay]
    let monthlyAverage: Double
    let trendColor: Color
    let trendDirection: String
    let trendPercentage: String
    let bestDay: DayData?
    let totalWater: Int
    let totalWorkouts: Int
    let activePercentage: Int
    let avgSleepHours: Double
    let bestStreak: Int
    let currentHydrationStreak: Int
    let currentWorkoutStreak: Int
    let currentEnergyStreak: Int
    
    static func from(monthlyData: MonthlyData, calendar: Calendar = .current) -> MonthData {
        // Calculate calendar days for the month
        let monthStart = monthlyData.month
        let monthComponents = calendar.dateComponents([.year, .month], from: monthStart)
        guard let firstDay = calendar.date(from: monthComponents),
              let range = calendar.range(of: .day, in: .month, for: monthStart) else {
            return MonthData.empty(month: monthStart)
        }
        
        var calendarDays: [CalendarDay] = []
        let today = calendar.startOfDay(for: Date())
        let onboardingDate = UserPreferencesManager.shared.onboardingCompletionDate
        let onboardingStart = onboardingDate != nil ? calendar.startOfDay(for: onboardingDate!) : nil
        
        // Get first weekday (returns Int, not Optional)
        // Calendar.weekday: Sunday=1, Monday=2, ..., Saturday=7
        let firstWeekday = calendar.component(.weekday, from: firstDay)
        
        // Convert to Monday-based (Monday = 0)
        // Formula: (weekday + 5) % 7
        // Sunday (1) -> 6, Monday (2) -> 0, Tuesday (3) -> 1, etc.
        let mondayBasedWeekday = (firstWeekday + 5) % 7
        
        // Add days from previous month (to align with Monday start)
        // Calculate actual dates from previous month instead of showing "0"
        let emptyDays = mondayBasedWeekday
        for i in 0..<emptyDays {
            // Calculate the date going backwards from firstDay
            if let previousDate = calendar.date(byAdding: .day, value: -(emptyDays - i), to: firstDay) {
                let previousDayNumber = calendar.component(.day, from: previousDate)
                calendarDays.append(CalendarDay(dayNumber: previousDayNumber, isFromPreviousMonth: true))
            }
        }
        
        // Create a dictionary of day data by date
        let dayDataByDate = Dictionary(uniqueKeysWithValues: monthlyData.weeks.flatMap { $0.days }.map { (calendar.startOfDay(for: $0.date), $0) })
        
        // Add days for the month
        for day in range {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) else { continue }
            let dayStart = calendar.startOfDay(for: date)
            let dayData = dayDataByDate[dayStart]
            
            let isToday = calendar.isDate(date, inSameDayAs: today)
            
            // ✅ FIX: Only show days with actual stored scores in iCloud, not recalculated fallback values
            // Check if this date has stored scores before including it
            let hasStoredScores = !HistoricalEnergyScoreManager.shared.getScores(for: dayStart).isEmpty
            
            #if DEBUG
            if !hasStoredScores && dayStart <= today {
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "yyyy-MM-dd"
                dateFormatter.timeZone = TimeZone.current
                let dateKey = dateFormatter.string(from: dayStart)
                // Only log for dates that should have data (past dates, not future)
                AppLogger.debug("📊 [MONTHLY] No stored scores for \(dateKey) (day \(day))", category: .energy)
            }
            #endif
            
            // ✅ FIX: Show all days with data, regardless of onboarding date
            // User wants to see all health score metrics since app's first installation
            // The onboarding filter was preventing historical data from showing
            let finalDayData: DayData?
            if !hasStoredScores {
                // No stored scores in iCloud - don't show this day (it would be fake fallback data)
                finalDayData = nil
            } else if let onboardingStart = onboardingStart, dayStart < onboardingStart {
                // Date is before onboarding, but we still want to show data if it exists
                // Only filter out if there's no actual data
                if let dayData = dayData, !dayData.energyData.isEmpty {
                    finalDayData = dayData
                } else {
                    finalDayData = nil
                }
            } else {
                finalDayData = dayData
            }
            
            calendarDays.append(CalendarDay(dayNumber: day, dayData: finalDayData, isToday: isToday))
        }
        
        // Add days from next month if month doesn't end on Sunday
        // Calculate how many days are needed to complete the last week (6 rows like iOS Calendar)
        let totalDaysInGrid = calendarDays.count
        let daysNeededForCompleteWeek = (7 - (totalDaysInGrid % 7)) % 7
        if daysNeededForCompleteWeek > 0 {
            // Get the last day of the month
            if let lastDayOfMonth = calendar.date(byAdding: .day, value: range.count - 1, to: firstDay) {
                // Add days from next month
                for i in 1...daysNeededForCompleteWeek {
                    if let nextMonthDate = calendar.date(byAdding: .day, value: i, to: lastDayOfMonth) {
                        let nextMonthDayNumber = calendar.component(.day, from: nextMonthDate)
                        calendarDays.append(CalendarDay(dayNumber: nextMonthDayNumber, isFromNextMonth: true))
                    }
                }
            }
        }
        
        // Calculate trends
        let weeks = monthlyData.weeks
        let trendColor: Color
        let trendDirection: String
        let trendPercentage: String
        
        if weeks.count >= 2 {
            let firstHalf = Array(weeks.prefix(weeks.count / 2))
            let secondHalf = Array(weeks.suffix(weeks.count / 2))
            let firstAvg = firstHalf.map { $0.weekAverage }.reduce(0, +) / Double(max(firstHalf.count, 1))
            let secondAvg = secondHalf.map { $0.weekAverage }.reduce(0, +) / Double(max(secondHalf.count, 1))
            let diff = secondAvg - firstAvg
            
            if diff > 2 {
                trendColor = .green
                trendDirection = "↑ Improving"
                trendPercentage = "+\(Int(diff))%"
            } else if diff < -2 {
                trendColor = .red
                trendDirection = "↓ Declining"
                trendPercentage = "\(Int(diff))%"
            } else {
                trendColor = .orange
                trendDirection = "→ Stable"
                trendPercentage = "±\(Int(abs(diff)))%"
            }
        } else {
            trendColor = .orange
            trendDirection = "→ Stable"
            trendPercentage = "0%"
        }
        
        // Calculate aggregates
        let allDays = weeks.flatMap { $0.days }
        // Filter to only days with energy data
        let daysWithData = allDays.filter { !$0.energyData.isEmpty }
        
        let totalWater = daysWithData.map { $0.waterCount }.reduce(0, +)
        let totalWorkouts = daysWithData.map { $0.workoutCount }.reduce(0, +)
        let activeDays = daysWithData.filter { $0.workoutCount > 0 }.count
        let activePercentage = daysWithData.isEmpty ? 0 : Int((Double(activeDays) / Double(daysWithData.count)) * 100)
        
        // Calculate streaks (simplified - would need historical data for accurate streaks)
        let bestStreak = calculateBestStreak(days: daysWithData)
        let currentHydrationStreak = calculateCurrentStreak(days: daysWithData, type: .water)
        let currentWorkoutStreak = calculateCurrentStreak(days: daysWithData, type: .exercise)
        let currentEnergyStreak = calculateEnergyStreak(days: daysWithData)
        
        // Calculate average sleep (placeholder - would need actual sleep data)
        let avgSleepHours = 7.5 // Placeholder
        
        // Calculate best day from days with data
        let bestDay = daysWithData.max(by: { $0.avgEnergy < $1.avgEnergy })
        
        // Calculate monthly average from days with data only
        let monthlyAverage = daysWithData.isEmpty ? 0.0 : daysWithData.map { $0.avgEnergy }.reduce(0, +) / Double(daysWithData.count)
        
        let monthName = DateFormatter().monthSymbols[calendar.component(.month, from: monthStart) - 1]
        let year = calendar.component(.year, from: monthStart)
        
        return MonthData(
            month: monthStart,
            monthName: monthName,
            year: year,
            calendarDays: calendarDays,
            monthlyAverage: monthlyAverage,
            trendColor: trendColor,
            trendDirection: trendDirection,
            trendPercentage: trendPercentage,
            bestDay: bestDay,
            totalWater: totalWater,
            totalWorkouts: totalWorkouts,
            activePercentage: activePercentage,
            avgSleepHours: avgSleepHours,
            bestStreak: bestStreak,
            currentHydrationStreak: currentHydrationStreak,
            currentWorkoutStreak: currentWorkoutStreak,
            currentEnergyStreak: currentEnergyStreak
        )
    }
    
    static func empty(month: Date) -> MonthData {
        let calendar = Calendar.current
        let monthName = DateFormatter().monthSymbols[calendar.component(.month, from: month) - 1]
        let year = calendar.component(.year, from: month)
        return MonthData(
            month: month,
            monthName: monthName,
            year: year,
            calendarDays: [],
            monthlyAverage: 0,
            trendColor: .orange,
            trendDirection: "→ Stable",
            trendPercentage: "0%",
            bestDay: nil,
            totalWater: 0,
            totalWorkouts: 0,
            activePercentage: 0,
            avgSleepHours: 0,
            bestStreak: 0,
            currentHydrationStreak: 0,
            currentWorkoutStreak: 0,
            currentEnergyStreak: 0
        )
    }
    
    static func mockData() -> MonthData {
        let calendar = Calendar.current
        let today = Date()
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        
        var calendarDays: [CalendarDay] = []
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        // Convert to Monday-based (Monday = 0) to match iOS Calendar format
        let mondayBasedWeekday = (firstWeekday + 5) % 7
        let emptyDays = mondayBasedWeekday
        
        // Add days from previous month
        for i in 0..<emptyDays {
            if let previousDate = calendar.date(byAdding: .day, value: -(emptyDays - i), to: monthStart) {
                let previousDayNumber = calendar.component(.day, from: previousDate)
                calendarDays.append(CalendarDay(dayNumber: previousDayNumber, isFromPreviousMonth: true))
            }
        }
        
        if let range = calendar.range(of: .day, in: .month, for: monthStart) {
            for day in range {
                let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) ?? today
                let isToday = calendar.isDate(date, inSameDayAs: today)
                let dayData = DayData(
                    date: date,
                    day: "\(day)",
                    emoji: "🌤️",
                    energyData: [],
                    actions: [],
                    avgEnergy: Double.random(in: 40...90),
                    totalActions: Int.random(in: 0...5),
                    waterCount: Int.random(in: 0...4),
                    mealCount: Int.random(in: 0...3),
                    workoutCount: Int.random(in: 0...1)
                )
                calendarDays.append(CalendarDay(dayNumber: day, dayData: dayData, isToday: isToday))
            }
        }
        
        let monthName = DateFormatter().monthSymbols[calendar.component(.month, from: monthStart) - 1]
        let year = calendar.component(.year, from: monthStart)
        
        return MonthData(
            month: monthStart,
            monthName: monthName,
            year: year,
            calendarDays: calendarDays,
            monthlyAverage: 65.0,
            trendColor: .green,
            trendDirection: "↑ Improving",
            trendPercentage: "+5%",
            bestDay: nil,
            totalWater: 45,
            totalWorkouts: 12,
            activePercentage: 60,
            avgSleepHours: 7.5,
            bestStreak: 7,
            currentHydrationStreak: 3,
            currentWorkoutStreak: 5,
            currentEnergyStreak: 4
        )
    }
}

// Helper functions for streaks
private func calculateBestStreak(days: [DayData]) -> Int {
    // Simplified - would need consecutive day logic
    return 7
}

private func calculateCurrentStreak(days: [DayData], type: HealthActionType) -> Int {
    // Simplified - would need to check consecutive days with the action
    return 3
}

private func calculateEnergyStreak(days: [DayData]) -> Int {
    // Simplified - would need consecutive days with high energy
    return 4
}

// MARK: - Family Member Activity
/// Represents a family member's activity and energy data
struct FamilyMemberActivity: Identifiable, Codable {
    var id: String
    var name: String
    var avatar: String // Emoji avatar
    var email: String?
    var relationship: String // e.g., "Partner", "Friend", "Child"
    var isCurrentUser: Bool
    var energyCurve: [EnergyPoint] // Today's energy curve
    var activities: [HealthAction] // Today's activities
    var totalActivities: Int
    var waterCount: Int // ml (was glasses, but now ml for consistency)
    var mealCount: Int
    var workoutCount: Int
    // New metrics for expanded challenge types
    var exerciseMinutes: Int // Total exercise minutes
    var sleepHours: Double // Sleep duration in hours
    var lightMinutes: Int // Light exposure minutes
    var movementMinutes: Int // Post-meal movement minutes
    var focusMinutes: Int // Focus duration minutes
    var recoveryMinutes: Int // Recovery duration minutes
    var coffeeCount: Int // Coffee cups
    var wakeTime: Date? // Wake up time
    var sleepTime: Date? // Sleep time
    var needsNudge: NudgeData? // Optional nudge suggestion
    var colorName: String // Color name for storage (e.g., "blue", "purple")
    var timeZoneIdentifier: String // Member's timezone (e.g., "America/New_York", "Asia/Shanghai")
    var lastUpdated: Date? // Last sync timestamp from CloudKit
    var ownedChallenges: [FamilyChallenge] // Challenges created by this member
    var participatingChallengeIds: [String] // Challenge IDs this member participates in
    
    /// The member's timezone, resolved from the stored identifier
    var memberTimeZone: TimeZone {
        return TimeZone(identifier: timeZoneIdentifier) ?? TimeZone.current
    }
    
    /// A Calendar configured with the member's timezone
    var memberCalendar: Calendar {
        var cal = Calendar.current
        cal.timeZone = memberTimeZone
        return cal
    }
    
    /// Short display label for the member's timezone (e.g., "EST", "CST")
    var timeZoneAbbreviation: String {
        return memberTimeZone.abbreviation() ?? timeZoneIdentifier
    }
    
    /// Whether this member is in a different timezone than the viewer
    var isInDifferentTimeZone: Bool {
        return memberTimeZone.identifier != TimeZone.current.identifier
    }
    
    /// The member's current local time
    var memberLocalTime: Date {
        return Date() // Same instant, but when formatted with memberTimeZone it shows their local time
    }
    
    /// Format a time string showing the member's local time
    var memberLocalTimeString: String {
        let formatter = DateFormatter()
        formatter.timeZone = memberTimeZone
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: Date())
    }
    
    var swiftUIColor: Color {
        switch colorName {
        case "blue": return .blue
        case "purple": return .purple
        case "pink": return .pink
        case "green": return .green
        case "orange": return .orange
        case "red": return .red
        case "cyan": return .cyan
        default: return .blue
        }
    }
    
    init(
        id: String = UUID().uuidString,
        name: String,
        avatar: String,
        email: String? = nil,
        relationship: String,
        isCurrentUser: Bool = false,
        energyCurve: [EnergyPoint],
        activities: [HealthAction],
        totalActivities: Int,
        waterCount: Int,
        mealCount: Int,
        workoutCount: Int,
        exerciseMinutes: Int = 0,
        sleepHours: Double = 0.0,
        lightMinutes: Int = 0,
        movementMinutes: Int = 0,
        focusMinutes: Int = 0,
        recoveryMinutes: Int = 0,
        coffeeCount: Int = 0,
        wakeTime: Date? = nil,
        sleepTime: Date? = nil,
        needsNudge: NudgeData? = nil,
        colorName: String = "blue",
        timeZoneIdentifier: String = TimeZone.current.identifier,
        lastUpdated: Date? = nil,
        ownedChallenges: [FamilyChallenge] = [],
        participatingChallengeIds: [String] = []
    ) {
        self.id = id
        self.name = name
        self.avatar = avatar
        self.email = email
        self.relationship = relationship
        self.isCurrentUser = isCurrentUser
        self.energyCurve = energyCurve
        self.activities = activities
        self.totalActivities = totalActivities
        self.waterCount = waterCount
        self.mealCount = mealCount
        self.workoutCount = workoutCount
        self.exerciseMinutes = exerciseMinutes
        self.sleepHours = sleepHours
        self.lightMinutes = lightMinutes
        self.movementMinutes = movementMinutes
        self.focusMinutes = focusMinutes
        self.recoveryMinutes = recoveryMinutes
        self.coffeeCount = coffeeCount
        self.wakeTime = wakeTime
        self.sleepTime = sleepTime
        self.needsNudge = needsNudge
        self.colorName = colorName
        self.timeZoneIdentifier = timeZoneIdentifier
        self.lastUpdated = lastUpdated
        self.ownedChallenges = ownedChallenges
        self.participatingChallengeIds = participatingChallengeIds
    }
    
    static func mockFamilyData() -> [FamilyMemberActivity] {
        let avatars = ["👨", "👩", "👦", "👧", "🧑"]
        let names = ["You", "Sarah", "Alex", "Emma", "Mike"]
        let relationships = ["You", "Partner", "Friend", "Child", "Friend"]
        
        var members: [FamilyMemberActivity] = []
        
        for i in 0..<5 {
            var energyPoints: [EnergyPoint] = []
            for hour in 0..<24 {
                let energy = 50.0 + Double.random(in: -20...30)
                energyPoints.append(EnergyPoint(hour: hour, energy: energy))
            }
            
            var actions: [HealthAction] = []
            if i == 0 { // Current user
                actions.append(HealthAction(type: .water, time: 8.0))
                actions.append(HealthAction(type: .meals, time: 9.0))
                actions.append(HealthAction(type: .exercise, time: 10.0))
            }
            
            let nudge: NudgeData? = i > 0 && i % 2 == 0 ? NudgeData(
                type: .water,
                message: "Haven't had water in 3 hours"
            ) : nil
            
            members.append(FamilyMemberActivity(
                name: names[i],
                avatar: avatars[i],
                relationship: relationships[i],
                isCurrentUser: i == 0,
                energyCurve: energyPoints,
                activities: actions,
                totalActivities: actions.count,
                waterCount: i == 0 ? 2000 : 0, // ml
                mealCount: i == 0 ? 2 : 0,
                workoutCount: i == 0 ? 1 : 0,
                exerciseMinutes: i == 0 ? 30 : 0,
                sleepHours: i == 0 ? 7.5 : 0.0,
                lightMinutes: i == 0 ? 30 : 0,
                movementMinutes: i == 0 ? 10 : 0,
                focusMinutes: i == 0 ? 60 : 0,
                recoveryMinutes: i == 0 ? 30 : 0,
                coffeeCount: i == 0 ? 2 : 0,
                wakeTime: i == 0 ? Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) : nil,
                sleepTime: i == 0 ? Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) : nil,
                needsNudge: nudge,
                colorName: ["blue", "purple", "pink", "green", "orange"][i],
                ownedChallenges: [],
                participatingChallengeIds: []
            ))
        }
        
        return members
    }
}

// MARK: - Nudge Data
/// Represents a nudge/reminder for a family member
struct NudgeData: Codable {
    let type: HealthActionType
    let message: String
    let timestamp: Date
    
    init(type: HealthActionType, message: String, timestamp: Date = Date()) {
        self.type = type
        self.message = message
        self.timestamp = timestamp
    }
}

// MARK: - Challenge Target Type
enum ChallengeTargetType: String, Codable {
    case count = "count"            // Total amount (ml, minutes, etc.)
    case streak = "streak"          // Consecutive days
    case competitive = "competitive" // Leaderboard — no target, ends when time runs out
}

// MARK: - Challenge Type
enum ChallengeType: String, Codable, CaseIterable {
    // Count-based challenges
    case hydration = "hydration"           // ml
    case meals = "meals"                   // count
    case exercise = "exercise"             // minutes
    case sleep = "sleep"                   // hours (duration)
    case light = "light"                   // minutes
    case movement = "movement"             // minutes (post-meal walk)
    case focus = "focus"                   // minutes (duration)
    case recovery = "recovery"             // minutes (duration)
    case coffee = "coffee"                 // count
    
    // Time-based challenges
    case wakeTime = "wakeTime"             // Time (hour:minute)
    case sleepTime = "sleepTime"           // Time (hour:minute)
    
    // Streak-based challenges
    case hydrationStreak = "hydrationStreak"
    case mealsStreak = "mealsStreak"
    case exerciseStreak = "exerciseStreak"
    case sleepStreak = "sleepStreak"
    case lightStreak = "lightStreak"
    case movementStreak = "movementStreak"
    case focusStreak = "focusStreak"
    case recoveryStreak = "recoveryStreak"
    case wakeTimeStreak = "wakeTimeStreak"
    case sleepTimeStreak = "sleepTimeStreak"
    
    var displayName: String {
        switch self {
        case .hydration: return "Hydration"
        case .meals: return "Meals"
        case .exercise: return "Exercise"
        case .sleep: return "Sleep"
        case .light: return "Light Exposure"
        case .movement: return "Post-Meal Movement"
        case .focus: return "Focus"
        case .recovery: return "Recovery"
        case .coffee: return "Coffee"
        case .wakeTime: return "Wake Up Time"
        case .sleepTime: return "Sleep Time"
        case .hydrationStreak: return "Hydration Streak"
        case .mealsStreak: return "Meals Streak"
        case .exerciseStreak: return "Exercise Streak"
        case .sleepStreak: return "Sleep Streak"
        case .lightStreak: return "Light Exposure Streak"
        case .movementStreak: return "Movement Streak"
        case .focusStreak: return "Focus Streak"
        case .recoveryStreak: return "Recovery Streak"
        case .wakeTimeStreak: return "Wake Time Streak"
        case .sleepTimeStreak: return "Sleep Time Streak"
        }
    }
    
    var emoji: String {
        switch self {
        case .hydration, .hydrationStreak: return "💧"
        case .meals, .mealsStreak: return "🍽️"
        case .exercise, .exerciseStreak: return "💪"
        case .sleep, .sleepStreak: return "😴"
        case .light, .lightStreak: return "☀️"
        case .movement, .movementStreak: return "🚶‍♂️"
        case .focus, .focusStreak: return "🎯"
        case .recovery, .recoveryStreak: return "☘️"
        case .coffee: return "☕"
        case .wakeTime, .wakeTimeStreak: return "🌅"
        case .sleepTime, .sleepTimeStreak: return "🌙"
        }
    }
    
    var color: Color {
        switch self {
        case .hydration, .hydrationStreak: return .cyan
        case .meals, .mealsStreak: return .orange
        case .exercise, .exerciseStreak: return .purple
        case .sleep, .sleepStreak: return .indigo
        case .light, .lightStreak: return .orange
        case .movement, .movementStreak: return .mint
        case .focus, .focusStreak: return .red
        case .recovery, .recoveryStreak: return .green
        case .coffee: return .brown
        case .wakeTime, .wakeTimeStreak: return .blue
        case .sleepTime, .sleepTimeStreak: return .indigo
        }
    }
    
    var unit: String {
        switch self {
        case .hydration: return "ml"
        case .meals: return "meals"
        case .exercise: return "minutes"
        case .sleep: return "hours"
        case .light: return "minutes"
        case .movement: return "minutes"
        case .focus: return "minutes"
        case .recovery: return "minutes"
        case .coffee: return "cups"
        case .wakeTime, .sleepTime: return "time"
        // Streaks
        case .hydrationStreak, .mealsStreak, .exerciseStreak, .sleepStreak,
             .lightStreak, .movementStreak, .focusStreak, .recoveryStreak,
             .wakeTimeStreak, .sleepTimeStreak:
            return "days"
        }
    }
    
    var defaultTarget: Int {
        switch self {
        case .hydration: return 2000  // ml
        case .meals: return 3
        case .exercise: return 30    // minutes
        case .sleep: return 7        // hours
        case .light: return 30       // minutes
        case .movement: return 10    // minutes
        case .focus: return 60       // minutes
        case .recovery: return 30     // minutes
        case .coffee: return 2
        case .wakeTime: return 7 * 60  // 7:00 AM in minutes since midnight
        case .sleepTime: return 23 * 60 // 11:00 PM in minutes since midnight
        // Streaks
        case .hydrationStreak, .mealsStreak, .exerciseStreak, .sleepStreak,
             .lightStreak, .movementStreak, .focusStreak, .recoveryStreak,
             .wakeTimeStreak, .sleepTimeStreak:
            return 7  // days
        }
    }
    
    var isStreakType: Bool {
        switch self {
        case .hydrationStreak, .mealsStreak, .exerciseStreak, .sleepStreak,
             .lightStreak, .movementStreak, .focusStreak, .recoveryStreak,
             .wakeTimeStreak, .sleepTimeStreak:
            return true
        default:
            return false
        }
    }
    
    var isTimeType: Bool {
        switch self {
        case .wakeTime, .sleepTime, .wakeTimeStreak, .sleepTimeStreak:
            return true
        default:
            return false
        }
    }
    
    var baseType: ChallengeType? {
        // Get the base type for streak types
        switch self {
        case .hydrationStreak: return .hydration
        case .mealsStreak: return .meals
        case .exerciseStreak: return .exercise
        case .sleepStreak: return .sleep
        case .lightStreak: return .light
        case .movementStreak: return .movement
        case .focusStreak: return .focus
        case .recoveryStreak: return .recovery
        case .wakeTimeStreak: return .wakeTime
        case .sleepTimeStreak: return .sleepTime
        default: return nil
        }
    }
    
    func generateTitle(target: Int, targetType: ChallengeTargetType = .count) -> String {
        if targetType == .competitive {
            return "\(displayName) Competition"
        }
        return "\(displayName) Challenge"
    }
    
    func generateDescription(target: Int, targetType: ChallengeTargetType = .count) -> String {
        if targetType == .competitive {
            return "Who can do the most \(displayName.lowercased()) before time runs out?"
        }
        if isStreakType {
            let baseName = baseType?.displayName.lowercased() ?? displayName.lowercased()
            return "Maintain \(target) consecutive days of \(baseName)"
        } else {
            switch self {
            case .hydration:
                return "Reach \(target)ml of water intake daily"
            case .meals:
                return "Eat \(target) meals per day"
            case .exercise:
                return "Complete \(target) minutes of exercise daily"
            case .sleep:
                return "Get \(target) hours of sleep per night"
            case .light:
                return "Get \(target) minutes of light exposure daily"
            case .movement:
                return "Walk \(target) minutes after meals daily"
            case .focus:
                return "Complete \(target) minutes of focused work daily"
            case .recovery:
                return "Complete \(target) minutes of recovery activities daily"
            case .coffee:
                return "Limit to \(target) cups of coffee per day"
            case .wakeTime:
                let hour = target / 60
                let minute = target % 60
                let formatter = DateFormatter()
                formatter.dateFormat = "h:mm a"
                if let time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) {
                    let timeString = formatter.string(from: time)
                    return "Wake up by \(timeString) daily"
                }
                return "Wake up on time daily"
            case .sleepTime:
                let hour = target / 60
                let minute = target % 60
                let formatter = DateFormatter()
                formatter.dateFormat = "h:mm a"
                if let time = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) {
                    let timeString = formatter.string(from: time)
                    return "Go to sleep by \(timeString) daily"
                }
                return "Go to sleep on time daily"
            default:
                return "Reach \(target) \(unit) daily"
            }
        }
    }
}

// MARK: - Challenge Category (for grouped UI)
enum ChallengeCategory: String, CaseIterable, Identifiable {
    case nutrition = "Nutrition"
    case activity = "Activity"
    case schedule = "Schedule"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .nutrition: return "fork.knife"
        case .activity: return "figure.run"
        case .schedule: return "clock"
        }
    }
    
    var color: Color {
        switch self {
        case .nutrition: return .orange
        case .activity: return .purple
        case .schedule: return .blue
        }
    }
    
    var subtitle: String {
        switch self {
        case .nutrition: return "Food, water & coffee"
        case .activity: return "Exercise, focus & recovery"
        case .schedule: return "Sleep & wake times"
        }
    }
    
    /// Base (non-streak) challenge types in this category
    var challengeTypes: [ChallengeType] {
        switch self {
        case .nutrition: return [.hydration, .meals, .coffee]
        case .activity: return [.exercise, .sleep, .light, .movement, .focus, .recovery]
        case .schedule: return [.wakeTime, .sleepTime]
        }
    }
}

extension ChallengeType {
    /// The category this challenge type belongs to
    var category: ChallengeCategory {
        switch self {
        case .hydration, .hydrationStreak, .meals, .mealsStreak, .coffee:
            return .nutrition
        case .exercise, .exerciseStreak, .sleep, .sleepStreak,
             .light, .lightStreak, .movement, .movementStreak,
             .focus, .focusStreak, .recovery, .recoveryStreak:
            return .activity
        case .wakeTime, .wakeTimeStreak, .sleepTime, .sleepTimeStreak:
            return .schedule
        }
    }
    
    /// Short description shown in the challenge picker
    var shortDescription: String {
        switch self {
        case .hydration, .hydrationStreak: return "Track daily water intake"
        case .meals, .mealsStreak: return "Track meals per day"
        case .coffee: return "Limit daily coffee intake"
        case .exercise, .exerciseStreak: return "Minutes of exercise daily"
        case .sleep, .sleepStreak: return "Hours of sleep per night"
        case .light, .lightStreak: return "Minutes of sunlight exposure"
        case .movement, .movementStreak: return "Post-meal walking minutes"
        case .focus, .focusStreak: return "Minutes of focused work"
        case .recovery, .recoveryStreak: return "Minutes of recovery activities"
        case .wakeTime, .wakeTimeStreak: return "Wake up by a target time"
        case .sleepTime, .sleepTimeStreak: return "Go to bed by a target time"
        }
    }
    
    /// The streak variant of this base type (nil if already a streak)
    var streakVariant: ChallengeType? {
        switch self {
        case .hydration: return .hydrationStreak
        case .meals: return .mealsStreak
        case .exercise: return .exerciseStreak
        case .sleep: return .sleepStreak
        case .light: return .lightStreak
        case .movement: return .movementStreak
        case .focus: return .focusStreak
        case .recovery: return .recoveryStreak
        case .wakeTime: return .wakeTimeStreak
        case .sleepTime: return .sleepTimeStreak
        default: return nil // Already a streak type
        }
    }
    
    /// All base (non-streak) challenge types, for use in the picker UI
    static var baseCases: [ChallengeType] {
        return [.hydration, .meals, .coffee, .exercise, .sleep, .light, .movement, .focus, .recovery, .wakeTime, .sleepTime]
    }
}

// MARK: - Family Challenge
/// Represents a family challenge/goal
struct FamilyChallenge: Identifiable, Codable {
    let id: String
    let title: String
    let description: String
    let emoji: String
    let challengeType: ChallengeType
    let targetValue: Int // For time challenges: minutes since midnight (e.g., 7:00 AM = 420)
    let targetType: ChallengeTargetType // count or streak
    let progress: Double // 0.0-1.0
    let progressPercentage: Int // 0-100
    let participants: [String] // Member IDs
    let endDate: Date
    let createdAt: Date // Track challenge start
    
    init(
        id: String = UUID().uuidString,
        title: String,
        description: String,
        emoji: String,
        challengeType: ChallengeType,
        targetValue: Int,
        targetType: ChallengeTargetType? = nil,
        progress: Double = 0.0,
        progressPercentage: Int = 0,
        participants: [String],
        endDate: Date,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.emoji = emoji
        self.challengeType = challengeType
        self.targetValue = targetValue
        // Auto-determine target type if not provided
        self.targetType = targetType ?? (challengeType.isStreakType ? .streak : .count)
        self.progress = progress
        self.progressPercentage = progressPercentage
        self.participants = participants
        self.endDate = endDate
        self.createdAt = createdAt
    }
    
    var isCompetitive: Bool { targetType == .competitive }
    
    // Helper for time challenges
    var targetTime: Date? {
        guard challengeType.isTimeType else { return nil }
        let hour = targetValue / 60
        let minute = targetValue % 60
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date())
    }
    
    // Helper to format target time as string
    var targetTimeString: String {
        guard let time = targetTime else { return "" }
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: time)
    }
}

// MARK: - Family Invite
/// Represents a family invitation with status tracking
struct FamilyInvite: Identifiable, Codable {
    let id: String
    let inviterId: String // Current user's ID
    let inviterName: String
    let inviteeEmail: String
    let inviteeName: String?
    let relationship: String
    let status: InviteStatus
    let createdAt: Date
    let respondedAt: Date?
    let inviteToken: String // For deep linking
    
    enum InviteStatus: String, Codable {
        case pending
        case accepted
        case declined
        case expired
    }
    
    init(
        id: String = UUID().uuidString,
        inviterId: String,
        inviterName: String,
        inviteeEmail: String,
        inviteeName: String? = nil,
        relationship: String,
        status: InviteStatus = .pending,
        createdAt: Date = Date(),
        respondedAt: Date? = nil,
        inviteToken: String = UUID().uuidString
    ) {
        self.id = id
        self.inviterId = inviterId
        self.inviterName = inviterName
        self.inviteeEmail = inviteeEmail
        self.inviteeName = inviteeName
        self.relationship = relationship
        self.status = status
        self.createdAt = createdAt
        self.respondedAt = respondedAt
        self.inviteToken = inviteToken
    }
}

// Note: Color is not Codable by default. For storage, convert to/from string or RGB values in the service layer.

