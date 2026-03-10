import Foundation

// MARK: - Light Exposure Data Models

/// Complete light exposure data for a single day
struct LightExposure: Codable {
    // Morning window (critical for circadian alignment)
    let morningLightMinutes: Int        // Minutes of inferred outdoor time within 60 min of wake
    let morningLightIntensity: LightIntensity // Natural/Artificial/Mixed
    let morningLightTimestamp: Date?    // When first exposure likely occurred

    // Evening window (critical for sleep onset)
    let eveningLightCutoff: Date?       // Last bright light exposure
    let eveningScreenTime: Int          // Minutes of screen use after sunset

    // Cumulative daily metrics
    let naturalLightHours: Double       // Total estimated outdoor time today
    let artificialBrightLightMinutes: Int // Indoor bright light exposure

    // Tracking metadata
    let dataSource: LightDataSource     // How this data was obtained
    let confidence: Double              // 0-1 (how confident in this estimate)
    let calculatedAt: Date              // When estimation was performed

    // Weekly aggregates (for insights)
    var weeklyAverageMorningMinutes: Double?
    var weeklyTrend: LightExposureTrend?

    /// Calculate circadian alignment bonus from this light exposure
    func calculateCircadianBonus() -> Double {
        var bonus: Double = 0.0

        // Morning light bonus (most impactful)
        let morningScore = Double(morningLightMinutes) / 30.0 // Target: 30 min
        let intensityMultiplier = morningLightIntensity.effectivenessMultiplier
        bonus += min(morningScore * intensityMultiplier, 1.0) * 0.3

        // Evening light penalty
        if let cutoff = eveningLightCutoff {
            let now = Date()
            let calendar = Calendar.current
            let bedtimeHour = UserPreferencesManager.shared.sleepTime
            let bedtime = calendar.date(bySettingHour: calendar.component(.hour, from: bedtimeHour),
                                       minute: calendar.component(.minute, from: bedtimeHour),
                                       second: 0, of: now) ?? now

            let hoursBeforeBed = bedtime.timeIntervalSince(cutoff) / 3600

            if hoursBeforeBed < 2 {
                bonus -= 0.2  // Significant penalty for late light
            } else if hoursBeforeBed < 3 {
                bonus -= 0.1  // Moderate penalty
            }
        }

        // Apply confidence weighting
        bonus *= confidence

        return bonus
    }

    /// Get quality rating for this light exposure
    var qualityRating: LightExposureQuality {
        if morningLightMinutes >= 20 && morningLightIntensity == .natural {
            return .excellent
        } else if morningLightMinutes >= 15 {
            return .good
        } else if morningLightMinutes >= 10 {
            return .moderate
        } else if morningLightMinutes >= 5 {
            return .poor
        } else {
            return .insufficient
        }
    }
}

/// Light intensity categories with effectiveness multipliers
enum LightIntensity: String, Codable, CaseIterable {
    case natural    // Outdoor daylight (10,000+ lux)
    case bright     // Indoor bright light (1,000-10,000 lux)
    case moderate   // Standard indoor (100-1,000 lux)
    case dim        // Evening dim (<100 lux)

    var effectivenessMultiplier: Double {
        switch self {
        case .natural: return 1.0   // 100% effective
        case .bright: return 0.6    // 60% effective
        case .moderate: return 0.3  // 30% effective
        case .dim: return 0.1       // 10% effective
        }
    }

    var description: String {
        switch self {
        case .natural: return "Natural sunlight"
        case .bright: return "Bright indoor light"
        case .moderate: return "Standard indoor light"
        case .dim: return "Dim light"
        }
    }

    var icon: String {
        switch self {
        case .natural: return "sun.max.fill"
        case .bright: return "lightbulb.fill"
        case .moderate: return "lightbulb"
        case .dim: return "moon.fill"
        }
    }
}

/// Source of light exposure data
enum LightDataSource: String, Codable {
    case inferred           // From activity patterns (default)
    case sensorBased        // From device sensors (future)
    case hybrid             // Combined sources
    case manual             // User input (future)
    case appleWatchSensor   // From Apple Watch Time in Daylight

    var description: String {
        switch self {
        case .inferred: return "Activity-inferred"
        case .sensorBased: return "Sensor-based"
        case .hybrid: return "Multiple sources"
        case .manual: return "User-reported"
        case .appleWatchSensor: return "Apple Watch sensor"
        }
    }

    var reliability: Double {
        switch self {
        case .inferred: return 0.7
        case .sensorBased: return 0.9
        case .hybrid: return 0.85
        case .manual: return 0.8
        case .appleWatchSensor: return 0.95
        }
    }
}

/// Trend analysis for weekly light exposure
enum LightExposureTrend: String, Codable {
    case improving
    case stable
    case declining
    case insufficient

    var description: String {
        switch self {
        case .improving: return "Getting better"
        case .stable: return "Consistent"
        case .declining: return "Decreasing"
        case .insufficient: return "Too low"
        }
    }

    var color: String {
        switch self {
        case .improving: return "green"
        case .stable: return "blue"
        case .declining: return "orange"
        case .insufficient: return "red"
        }
    }
}

/// Quality rating for light exposure
enum LightExposureQuality: String, Codable, CaseIterable {
    case excellent      // 20+ min natural light
    case good          // 15+ min
    case moderate      // 10+ min
    case poor          // 5+ min
    case insufficient  // < 5 min

    var description: String {
        switch self {
        case .excellent: return "Excellent"
        case .good: return "Good"
        case .moderate: return "Moderate"
        case .poor: return "Poor"
        case .insufficient: return "Insufficient"
        }
    }

    var color: String {
        switch self {
        case .excellent: return "green"
        case .good: return "blue"
        case .moderate: return "yellow"
        case .poor: return "orange"
        case .insufficient: return "red"
        }
    }

    var targetRecommendation: String {
        switch self {
        case .excellent: return "Keep up the great work!"
        case .good: return "Try to get 20+ minutes for optimal benefits"
        case .moderate: return "Aim for 15+ minutes of morning light"
        case .poor: return "Try a 10-minute morning walk"
        case .insufficient: return "Step outside for just 5 minutes after waking"
        }
    }
}

/// Daily light record for storage and analysis
struct DailyLightRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let wakeTime: Date
    let exposure: LightExposure
    let inferenceInputs: LightInferenceInputs

    /// Age of this record in days
    var ageInDays: Int {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: date, to: Date())
        return components.day ?? 0
    }
}

/// Input data used for light exposure inference
struct LightInferenceInputs: Codable {
    let morningStepCount: Int           // Steps in first 60 min after wake
    let morningWorkoutDetected: Bool    // Workout within 60 min of wake
    let morningWorkoutType: String?     // Type of workout (running, walking, etc.)
    let outdoorLocationMinutes: Int     // Minutes spent at outdoor locations
    let screenBrightnessData: [BrightnessRecord]? // Device brightness data
    let weatherData: WeatherData?       // Weather condition data
    let sunriseTime: Date?              // Sunrise time for the day
    let sunsetTime: Date?               // Sunset time for the day
    let timeOfDay: TimeOfDayCategory    // Time category (morning_optimal, daytime, evening_avoid)

    /// Calculate confidence score for this inference
    var inferenceConfidence: Double {
        var confidence = 0.3 // Base confidence

        if morningStepCount > 0 { confidence += 0.2 }
        if morningWorkoutDetected { confidence += 0.3 }
        if outdoorLocationMinutes > 0 { confidence += 0.2 }
        if let screenData = screenBrightnessData, !screenData.isEmpty { confidence += 0.1 }
        if weatherData != nil { confidence += 0.1 }

        return min(confidence, 1.0)
    }
}

/// Time of day category for light exposure
enum TimeOfDayCategory: String, Codable {
    case morningOptimal    // 0-2 hours after sunrise
    case daytime          // Between morning and evening
    case eveningAvoid     // 2-3 hours before sunset
    case night            // After sunset
    
    var description: String {
        switch self {
        case .morningOptimal: return "Morning Optimal"
        case .daytime: return "Daytime"
        case .eveningAvoid: return "Evening"
        case .night: return "Night"
        }
    }
}

/// Device brightness record for future sensor integration
struct BrightnessRecord: Codable {
    let timestamp: Date
    let brightnessLevel: Double         // 0.0-1.0
    let ambientLightLevel: Double?      // Lux if available
}

/// Weekly summary for insights dashboard
struct WeeklyLightSummary: Codable {
    let weekStartDate: Date
    let dailyRecords: [DailyLightRecord]
    let averageMorningMinutes: Double
    let averageNaturalLightHours: Double
    let trend: LightExposureTrend
    let bestDay: Date?
    let worstDay: Date?
    let daysWithGoodExposure: Int       // Days with 15+ minutes

    /// Calculate improvement from previous week
    var improvementFromLastWeek: Double? {
        // This would be calculated by comparing with previous week's data
        // Implementation would require historical data access
        return nil
    }

    /// Get actionable recommendation based on this week's data
    var weeklyRecommendation: String {
        if averageMorningMinutes >= 20 {
            return "Excellent light exposure! Keep maintaining this routine."
        } else if averageMorningMinutes >= 15 {
            return "Good progress! Try to get 20+ minutes for optimal benefits."
        } else if averageMorningMinutes >= 10 {
            return "You're building a good habit. Aim for 15+ minutes daily."
        } else if averageMorningMinutes >= 5 {
            return "Great start! Try adding a short morning walk to boost your light exposure."
        } else {
            return "Light exposure is crucial for energy. Start with just 5 minutes outside each morning."
        }
    }
}

/// Insight generated from light exposure analysis
struct LightExposureInsight: Identifiable, Codable {
    let id: UUID
    let type: InsightType
    let title: String
    let description: String
    let actionText: String?
    let priority: Int                   // Lower = higher priority

    enum InsightType: String, Codable {
        case positive           // Celebrating good habits
        case improvement        // Suggestions for improvement
        case warning           // Concerning patterns
        case education         // Educational content

        var icon: String {
            switch self {
            case .positive: return "checkmark.circle.fill"
            case .improvement: return "arrow.up.circle.fill"
            case .warning: return "exclamationmark.triangle.fill"
            case .education: return "lightbulb.fill"
            }
        }

        var color: String {
            switch self {
            case .positive: return "green"
            case .improvement: return "blue"
            case .warning: return "orange"
            case .education: return "purple"
            }
        }
    }
}

// MARK: - Extensions

extension Array where Element == DailyLightRecord {
    /// Get records within date range
    func between(_ startDate: Date, and endDate: Date) -> [DailyLightRecord] {
        return self.filter { $0.date >= startDate && $0.date <= endDate }
    }

    /// Get records for the current week
    func currentWeek() -> [DailyLightRecord] {
        let calendar = Calendar.current
        let now = Date()
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) else {
            return []
        }
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else {
            return []
        }
        return between(weekStart, and: weekEnd)
    }

    /// Calculate average morning light minutes
    var averageMorningMinutes: Double {
        guard !isEmpty else { return 0.0 }
        let total = self.reduce(0) { $0 + $1.exposure.morningLightMinutes }
        return Double(total) / Double(count)
    }

    /// Calculate trend over time
    func calculateTrend() -> LightExposureTrend {
        guard count >= 3 else { return .insufficient }

        // Split into first and second half
        let midpoint = count / 2
        let firstHalf = Array(self.prefix(midpoint))
        let secondHalf = Array(self.suffix(midpoint))

        let firstHalfAvg = firstHalf.averageMorningMinutes
        let secondHalfAvg = secondHalf.averageMorningMinutes

        let overallAvg = averageMorningMinutes

        if overallAvg < 5 {
            return .insufficient
        } else if secondHalfAvg > firstHalfAvg * 1.2 {
            return .improving
        } else if secondHalfAvg < firstHalfAvg * 0.8 {
            return .declining
        } else {
            return .stable
        }
    }
}

extension LightExposure {
    /// Create a default/fallback light exposure when no data available
    static func fallback(for date: Date, wakeTime: Date) -> LightExposure {
        return LightExposure(
            morningLightMinutes: 5,         // Minimal assumption
            morningLightIntensity: .moderate,
            morningLightTimestamp: wakeTime.addingTimeInterval(30 * 60), // 30 min after wake
            eveningLightCutoff: nil,
            eveningScreenTime: 60,          // Assume some screen time
            naturalLightHours: 0.0,         // No measured outdoor time (fallback — no real data)
            artificialBrightLightMinutes: 0,
            dataSource: .inferred,
            confidence: 0.3,                // Low confidence fallback
            calculatedAt: Date()
        )
    }

    /// Create light exposure from morning activity data
    static func fromMorningActivity(
        wakeTime: Date,
        steps: Int,
        workout: WorkoutData?,
        outdoorMinutes: Int,
        calculatedAt: Date = Date()
    ) -> LightExposure {

        var totalMinutes = 0
        var intensity: LightIntensity = .moderate
        var firstExposureTime: Date? = nil

        // 1. Check for outdoor workout (strongest signal)
        if let workout = workout {
            let minutesAfterWake = workout.startTime.timeIntervalSince(wakeTime) / 60

            if minutesAfterWake >= 0 && minutesAfterWake <= 60 {
                let outdoorTypes = ["running", "walking", "cycling", "hiking", "outdoor"]
                let isLikelyOutdoor = outdoorTypes.contains { workout.type.lowercased().contains($0) }

                if isLikelyOutdoor {
                    totalMinutes += Int(workout.duration / 60)
                    intensity = .natural
                    firstExposureTime = workout.startTime
                }
            }
        }

        // 2. Add step-based estimate
        if steps > 500 {
            let estimatedMinutes = min(Int(Double(steps) * 0.004), 30) // 1 min per 250 steps (consistent with LightExposureEstimator)
            totalMinutes += estimatedMinutes

            if steps > 1000 && intensity != .natural {
                intensity = .bright
            }

            if firstExposureTime == nil {
                firstExposureTime = wakeTime.addingTimeInterval(15 * 60) // 15 min after wake
            }
        }

        // 3. Add outdoor location minutes
        if outdoorMinutes > 0 {
            totalMinutes += outdoorMinutes
            intensity = .natural

            if firstExposureTime == nil {
                firstExposureTime = wakeTime.addingTimeInterval(10 * 60) // 10 min after wake
            }
        }

        // 4. Apply baseline minimum
        if totalMinutes == 0 {
            totalMinutes = 5
            intensity = .moderate
        }

        // Cap at 60 minutes for morning window
        totalMinutes = min(totalMinutes, 60)

        // Calculate confidence
        let confidence = calculateConfidence(
            hasSteps: steps > 0,
            hasWorkout: workout != nil,
            hasLocation: outdoorMinutes > 0
        )

        return LightExposure(
            morningLightMinutes: totalMinutes,
            morningLightIntensity: intensity,
            morningLightTimestamp: firstExposureTime,
            eveningLightCutoff: nil,
            eveningScreenTime: 60, // Default assumption
            naturalLightHours: Double(totalMinutes + outdoorMinutes) / 60.0,
            artificialBrightLightMinutes: 0,
            dataSource: .inferred,
            confidence: confidence,
            calculatedAt: calculatedAt
        )
    }

    private static func calculateConfidence(
        hasSteps: Bool,
        hasWorkout: Bool,
        hasLocation: Bool
    ) -> Double {
        var confidence = 0.3 // Base confidence

        if hasSteps { confidence += 0.2 }
        if hasWorkout { confidence += 0.3 }
        if hasLocation { confidence += 0.2 }

        return min(confidence, 1.0)
    }
}

/// Simplified workout data for light exposure inference
struct WorkoutData: Codable {
    let startTime: Date
    let duration: TimeInterval
    let type: String
    let isOutdoor: Bool?
}

// MARK: - Constants

struct LightExposureConstants {
    static let minMorningMinutesForGood = 15
    static let targetMorningMinutes = 20
    static let maxMorningWindowMinutes = 60
    static let eveningLightCutoffHours = 3.0  // 3 hours before bedtime
    static let minimumConfidenceThreshold = 0.3
}