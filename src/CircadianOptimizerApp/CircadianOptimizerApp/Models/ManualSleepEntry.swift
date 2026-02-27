import Foundation

// MARK: - Manual Sleep Entry Model
// Tracks manually entered sleep data when HealthKit data is unavailable

struct ManualSleepEntry: Codable, Identifiable {
    let id: UUID
    let date: Date // Date of the wake-up day (standard sleep tracking convention - sleep belongs to the day you wake up)
    let bedtime: Date
    let wakeTime: Date
    let sleepDuration: TimeInterval // in seconds
    let notes: String?
    let createdAt: Date
    
    init(
        id: UUID = UUID(),
        date: Date,
        bedtime: Date,
        wakeTime: Date,
        notes: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.date = date
        self.bedtime = bedtime
        self.wakeTime = wakeTime
        // Calculate sleep duration
        // Handle cross-day sleep correctly
        var duration = wakeTime.timeIntervalSince(bedtime)
        
        // If duration is negative, wake time is before bedtime (same day issue)
        if duration < 0 {
            // Wake time is before bedtime on same day - add 24 hours
            duration += 24 * 3600
        } else if duration > 20 * 3600 {
            // Duration > 20 hours is suspicious - likely means bedtime date is wrong
            // For example: bedtime Friday 00:30, wakeTime Saturday 06:00 = 29.5h
            // Should be: bedtime Saturday 00:30, wakeTime Saturday 06:00 = 5.5h
            // Fix by subtracting 24 hours to get the actual sleep duration
            duration -= 24 * 3600
            // If still negative or too large, clamp it
            if duration < 0 {
                duration += 24 * 3600
            }
        }
        
        // Ensure duration is reasonable (between 0 and 24 hours)
        duration = max(0, min(duration, 24 * 3600))
        
        self.sleepDuration = duration
        self.notes = notes
        self.createdAt = createdAt
    }
    
    /// Get sleep duration in hours
    var sleepDurationHours: Double {
        return sleepDuration / 3600.0
    }
}

