import Foundation

// MARK: - Challenge Streak Data
struct ChallengeStreakData: Codable {
    let challengeId: String
    let memberId: String
    var dailyCompletions: [String: Bool] // Date string (yyyy-MM-dd) -> whether target was met
    var currentStreak: Int // Current consecutive days
    var longestStreak: Int // Best streak achieved
    var lastCompletionDate: Date? // Last day target was met
    
    init(challengeId: String, memberId: String) {
        self.challengeId = challengeId
        self.memberId = memberId
        self.dailyCompletions = [:]
        self.currentStreak = 0
        self.longestStreak = 0
        self.lastCompletionDate = nil
    }
}

// MARK: - Challenge Streak Service
/// Manages streak tracking for family challenges
/// All date calculations use the member's timezone to ensure correct day boundaries
class ChallengeStreakService {
    static let shared = ChallengeStreakService()
    
    private let userDefaults = UserDefaults.standard
    private let streakDataKey = "challengeStreakData.v1"
    
    private init() {}
    
    // MARK: - Streak Data Management
    
    /// Get streak data for a member and challenge
    func getStreakData(challengeId: String, memberId: String) -> ChallengeStreakData {
        let allData = getAllStreakData()
        let key = "\(challengeId)_\(memberId)"
        
        if let existing = allData[key] {
            return existing
        }
        
        // Create new streak data
        let newData = ChallengeStreakData(challengeId: challengeId, memberId: memberId)
        var updated = allData
        updated[key] = newData
        saveAllStreakData(updated)
        return newData
    }
    
    /// Update streak data
    func updateStreakData(_ data: ChallengeStreakData) {
        var allData = getAllStreakData()
        let key = "\(data.challengeId)_\(data.memberId)"
        allData[key] = data
        saveAllStreakData(allData)
    }
    
    /// Get all streak data
    private func getAllStreakData() -> [String: ChallengeStreakData] {
        guard let data = userDefaults.data(forKey: streakDataKey),
              let decoded = try? JSONDecoder().decode([String: ChallengeStreakData].self, from: data) else {
            return [:]
        }
        return decoded
    }
    
    /// Save all streak data
    private func saveAllStreakData(_ data: [String: ChallengeStreakData]) {
        if let encoded = try? JSONEncoder().encode(data) {
            userDefaults.set(encoded, forKey: streakDataKey)
        }
    }
    
    // MARK: - Streak Calculation
    
    /// Update streak for a member based on today's completion status
    /// Uses the member's timezone for correct day boundary calculation
    func updateMemberStreak(challenge: FamilyChallenge, member: FamilyMemberActivity, todayMet: Bool) {
        var streakData = getStreakData(challengeId: challenge.id, memberId: member.id)
        let calendar = member.memberCalendar
        let today = calendar.startOfDay(for: Date())
        let dateKey = dateToString(today, timeZone: member.memberTimeZone)
        
        // Update today's completion status
        streakData.dailyCompletions[dateKey] = todayMet
        
        if todayMet {
            // Check if already counted today (using member's timezone)
            if let lastDate = streakData.lastCompletionDate,
               calendar.isDate(lastDate, inSameDayAs: Date()) {
                // Already counted today, no change
                updateStreakData(streakData)
                return
            }
            
            // Check if consecutive day
            if let lastDate = streakData.lastCompletionDate {
                let daysBetween = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastDate), to: today).day ?? 0
                
                if daysBetween == 1 {
                    // Consecutive day - increment streak
                    streakData.currentStreak += 1
                } else if daysBetween > 1 {
                    // Streak broken, start new streak
                    streakData.currentStreak = 1
                } else {
                    // Same day or future - shouldn't happen
                    streakData.currentStreak = max(1, streakData.currentStreak)
                }
            } else {
                // First completion
                streakData.currentStreak = 1
            }
            
            streakData.lastCompletionDate = today
            
            // Update longest streak
            if streakData.currentStreak > streakData.longestStreak {
                streakData.longestStreak = streakData.currentStreak
            }
        } else {
            // Target not met today - streak broken
            streakData.currentStreak = 0
        }
        
        updateStreakData(streakData)
    }
    
    /// Check if today's target was met for a challenge
    /// Uses the member's timezone for time-based challenge evaluation
    func checkTodayTargetMet(challenge: FamilyChallenge, member: FamilyMemberActivity) -> Bool {
        guard let baseType = challenge.challengeType.baseType ?? (challenge.challengeType.isTimeType ? challenge.challengeType : nil) else {
            // For non-streak types, use the challenge type directly
            return checkCountTargetMet(challenge: challenge, member: member)
        }
        
        // For streak types, check the base type
        switch baseType {
        case .hydration:
            return member.waterCount >= challenge.targetValue
        case .meals:
            return member.mealCount >= challenge.targetValue
        case .exercise:
            return member.exerciseMinutes >= challenge.targetValue
        case .sleep:
            return member.sleepHours >= Double(challenge.targetValue)
        case .light:
            return member.lightMinutes >= challenge.targetValue
        case .movement:
            return member.movementMinutes >= challenge.targetValue
        case .focus:
            return member.focusMinutes >= challenge.targetValue
        case .recovery:
            return member.recoveryMinutes >= challenge.targetValue
        case .coffee:
            return member.coffeeCount <= challenge.targetValue // Limit, not minimum
        case .wakeTime:
            guard let memberWakeTime = member.wakeTime,
                  let targetTime = challenge.targetTime else { return false }
            let calendar = member.memberCalendar
            let memberHour = calendar.component(.hour, from: memberWakeTime)
            let memberMinute = calendar.component(.minute, from: memberWakeTime)
            let targetHour = calendar.component(.hour, from: targetTime)
            let targetMinute = calendar.component(.minute, from: targetTime)
            
            let memberMinutes = memberHour * 60 + memberMinute
            let targetMinutes = targetHour * 60 + targetMinute
            // Wake up on or before target time
            return memberMinutes <= targetMinutes
        case .sleepTime:
            guard let memberSleepTime = member.sleepTime,
                  let targetTime = challenge.targetTime else { return false }
            let calendar = member.memberCalendar
            let memberHour = calendar.component(.hour, from: memberSleepTime)
            let memberMinute = calendar.component(.minute, from: memberSleepTime)
            let targetHour = calendar.component(.hour, from: targetTime)
            let targetMinute = calendar.component(.minute, from: targetTime)
            
            let memberMinutes = memberHour * 60 + memberMinute
            let targetMinutes = targetHour * 60 + targetMinute
            // Sleep on or before target time
            return memberMinutes <= targetMinutes
        default:
            return false
        }
    }
    
    /// Check if count-based target was met
    /// Uses member's timezone for time-based comparisons
    private func checkCountTargetMet(challenge: FamilyChallenge, member: FamilyMemberActivity) -> Bool {
        switch challenge.challengeType {
        case .hydration:
            return member.waterCount >= challenge.targetValue
        case .meals:
            return member.mealCount >= challenge.targetValue
        case .exercise:
            return member.exerciseMinutes >= challenge.targetValue
        case .sleep:
            return member.sleepHours >= Double(challenge.targetValue)
        case .light:
            return member.lightMinutes >= challenge.targetValue
        case .movement:
            return member.movementMinutes >= challenge.targetValue
        case .focus:
            return member.focusMinutes >= challenge.targetValue
        case .recovery:
            return member.recoveryMinutes >= challenge.targetValue
        case .coffee:
            return member.coffeeCount <= challenge.targetValue
        case .wakeTime:
            guard let memberWakeTime = member.wakeTime,
                  let targetTime = challenge.targetTime else { return false }
            let calendar = member.memberCalendar
            let memberMinutes = calendar.component(.hour, from: memberWakeTime) * 60 + calendar.component(.minute, from: memberWakeTime)
            let targetMinutes = calendar.component(.hour, from: targetTime) * 60 + calendar.component(.minute, from: targetTime)
            return memberMinutes <= targetMinutes
        case .sleepTime:
            guard let memberSleepTime = member.sleepTime,
                  let targetTime = challenge.targetTime else { return false }
            let calendar = member.memberCalendar
            let memberMinutes = calendar.component(.hour, from: memberSleepTime) * 60 + calendar.component(.minute, from: memberSleepTime)
            let targetMinutes = calendar.component(.hour, from: targetTime) * 60 + calendar.component(.minute, from: targetTime)
            return memberMinutes <= targetMinutes
        default:
            return false
        }
    }
    
    /// Get current streak for a member
    func getCurrentStreak(challengeId: String, memberId: String) -> Int {
        let streakData = getStreakData(challengeId: challengeId, memberId: memberId)
        return streakData.currentStreak
    }
    
    /// Helper to convert date to string using specified timezone
    /// This ensures streak date keys are consistent with the member's local date
    private func dateToString(_ date: Date, timeZone: TimeZone = TimeZone.current) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }
}
