import Foundation
import HealthKit

// MARK: - Exercise Intensity Enum
enum ExerciseIntensity: String, Codable {
    case moderate = "moderate"
    case vigorous = "vigorous"
    case light = "light"
    case unknown = "unknown"
    
    var displayName: String {
        switch self {
        case .moderate: return "Moderate"
        case .vigorous: return "Vigorous"
        case .light: return "Light"
        case .unknown: return "Unknown"
        }
    }
    
    var color: String {
        switch self {
        case .moderate: return "orange"
        case .vigorous: return "red"
        case .light: return "blue"
        case .unknown: return "gray"
        }
    }
}

// MARK: - Exercise Session
struct ExerciseSession: Codable, Identifiable {
    let id: UUID
    let startDate: Date
    let duration: TimeInterval // in seconds - total workout duration
    let intensity: ExerciseIntensity // dominant intensity (for backward compatibility)
    let averageHeartRate: Double? // bpm
    let activityType: String? // e.g., "Running", "Cycling"
    let source: ExerciseSource
    let healthKitWorkoutId: String? // UUID of HealthKit workout if synced
    
    // Separate durations for each intensity zone (calculated from heart rate samples)
    let moderateDuration: TimeInterval // seconds spent in moderate zone
    let vigorousDuration: TimeInterval // seconds spent in vigorous zone
    
    init(
        id: UUID = UUID(),
        startDate: Date,
        duration: TimeInterval,
        intensity: ExerciseIntensity,
        averageHeartRate: Double? = nil,
        activityType: String? = nil,
        source: ExerciseSource,
        healthKitWorkoutId: String? = nil,
        moderateDuration: TimeInterval = 0,
        vigorousDuration: TimeInterval = 0
    ) {
        self.id = id
        self.startDate = startDate
        self.duration = duration
        self.intensity = intensity
        self.averageHeartRate = averageHeartRate
        self.activityType = activityType
        self.source = source
        self.healthKitWorkoutId = healthKitWorkoutId
        self.moderateDuration = moderateDuration
        self.vigorousDuration = vigorousDuration
    }
    
    var durationMinutes: Int {
        return Int(duration / 60)
    }
    
    var moderateDurationMinutes: Int {
        return Int(moderateDuration / 60)
    }
    
    var vigorousDurationMinutes: Int {
        return Int(vigorousDuration / 60)
    }
    
    var endDate: Date {
        return startDate.addingTimeInterval(duration)
    }
}

// MARK: - Exercise Source
enum ExerciseSource: String, Codable {
    case healthKit = "healthkit"
    case manual = "manual"
}

// MARK: - Weekly Exercise Progress
struct WeeklyExerciseProgress: Codable {
    let weekStartDate: Date
    var moderateMinutes: Int
    var vigorousMinutes: Int
    
    init(weekStartDate: Date, moderateMinutes: Int = 0, vigorousMinutes: Int = 0) {
        self.weekStartDate = weekStartDate
        self.moderateMinutes = moderateMinutes
        self.vigorousMinutes = vigorousMinutes
    }
    
    var totalMinutes: Int {
        return moderateMinutes + vigorousMinutes
    }
    
    var moderateProgress: Double {
        return min(1.0, Double(moderateMinutes) / 150.0)
    }
    
    var vigorousProgress: Double {
        return min(1.0, Double(vigorousMinutes) / 75.0)
    }
    
    var hasMetModerateTarget: Bool {
        return moderateMinutes >= 150
    }
    
    var hasMetVigorousTarget: Bool {
        return vigorousMinutes >= 75
    }
    
    var hasMetAnyTarget: Bool {
        return hasMetModerateTarget || hasMetVigorousTarget
    }
}

// MARK: - Heart Rate Zone Calculator
class HeartRateZoneCalculator {
    static let shared = HeartRateZoneCalculator()
    
    private init() {}
    
    /// Calculate maximum heart rate using the standard formula: 220 - age
    /// - Parameter age: User's age in years
    /// - Returns: Maximum heart rate in bpm
    func calculateMaxHeartRate(age: Int) -> Int {
        return max(100, 220 - age) // Minimum 100 bpm for safety
    }
    
    /// Calculate moderate intensity heart rate zone (50-70% of max HR)
    /// - Parameter age: User's age in years
    /// - Returns: Tuple of (min, max) heart rate in bpm
    func calculateModerateZone(age: Int) -> (min: Int, max: Int) {
        let maxHR = calculateMaxHeartRate(age: age)
        let min = Int(Double(maxHR) * 0.50)
        let max = Int(Double(maxHR) * 0.70)
        return (min, max)
    }
    
    /// Calculate vigorous intensity heart rate zone (70-85% of max HR)
    /// - Parameter age: User's age in years
    /// - Returns: Tuple of (min, max) heart rate in bpm
    func calculateVigorousZone(age: Int) -> (min: Int, max: Int) {
        let maxHR = calculateMaxHeartRate(age: age)
        let min = Int(Double(maxHR) * 0.70)
        let max = Int(Double(maxHR) * 0.85)
        return (min, max)
    }
    
    /// Classify exercise intensity based on average heart rate
    /// - Parameters:
    ///   - averageHeartRate: Average heart rate during exercise in bpm
    ///   - age: User's age in years
    /// - Returns: Classified exercise intensity
    func classifyIntensity(averageHeartRate: Double, age: Int) -> ExerciseIntensity {
        let maxHR = Double(calculateMaxHeartRate(age: age))
        let hrPercentage = (averageHeartRate / maxHR) * 100.0
        
        if hrPercentage < 50.0 {
            return .light
        } else if hrPercentage >= 50.0 && hrPercentage < 70.0 {
            return .moderate
        } else if hrPercentage >= 70.0 && hrPercentage <= 85.0 {
            return .vigorous
        } else {
            // Above 85% - classify as vigorous for safety (very high intensity)
            return .vigorous
        }
    }
    
    /// Get heart rate zone description for a given heart rate
    /// - Parameters:
    ///   - heartRate: Current heart rate in bpm
    ///   - age: User's age in years
    /// - Returns: Description string of the heart rate zone
    func getZoneDescription(heartRate: Double, age: Int) -> String {
        let intensity = classifyIntensity(averageHeartRate: heartRate, age: age)
        let maxHR = calculateMaxHeartRate(age: age)
        let percentage = Int((heartRate / Double(maxHR)) * 100.0)
        
        switch intensity {
        case .light:
            return "Light (\(percentage)% of max HR)"
        case .moderate:
            return "Moderate (\(percentage)% of max HR)"
        case .vigorous:
            return "Vigorous (\(percentage)% of max HR)"
        case .unknown:
            return "Unknown"
        }
    }
    
    /// Estimate heart rate from performance/intensity rating (1-5 scale)
    /// - Parameters:
    ///   - performanceRating: User's rating of workout intensity/performance (1-5)
    ///   - age: User's age in years
    /// - Returns: Estimated average heart rate in bpm
    func estimateHeartRateFromPerformanceRating(_ performanceRating: Int, age: Int) -> Double {
        let maxHR = Double(calculateMaxHeartRate(age: age))
        
        // Map performance rating to heart rate percentage
        // 1 = very easy (light intensity ~40% max HR)
        // 2 = easy (light-moderate ~55% max HR)
        // 3 = moderate (moderate ~60% max HR)
        // 4 = hard (vigorous ~75% max HR)
        // 5 = very hard (vigorous ~80% max HR)
        let hrPercentage: Double
        switch performanceRating {
        case 1: hrPercentage = 0.40  // Light
        case 2: hrPercentage = 0.55  // Light-Moderate
        case 3: hrPercentage = 0.60  // Moderate
        case 4: hrPercentage = 0.75  // Vigorous
        case 5: hrPercentage = 0.80  // Vigorous (high)
        default: hrPercentage = 0.60  // Default to moderate
        }
        
        return maxHR * hrPercentage
    }
}

