import Foundation

// MARK: - Circadian Science Models
// Based on 2024 research in chronobiology, ultradian rhythms, and energy metabolism

// MARK: - Chronotype Detection

/// Individual chronotype classification based on natural energy patterns
enum Chronotype: String, CaseIterable, Codable {
    case extremeMorning = "extremeMorning"
    case moderateMorning = "moderateMorning"
    case intermediate = "intermediate"
    case moderateEvening = "moderateEvening"
    case extremeEvening = "extremeEvening"

    var displayName: String {
        switch self {
        case .extremeMorning:
            return "Extreme Morning"
        case .moderateMorning:
            return "Moderate Morning"
        case .intermediate:
            return "Intermediate"
        case .moderateEvening:
            return "Moderate Evening"
        case .extremeEvening:
            return "Extreme Evening"
        }
    }

    var description: String {
        switch self {
        case .extremeMorning:
            return "Peak energy 6-9 AM, early bedtime natural"
        case .moderateMorning:
            return "Best performance 8-11 AM, morning preference"
        case .intermediate:
            return "Flexible energy patterns, adapts well"
        case .moderateEvening:
            return "Peak focus 6-9 PM, prefers later schedule"
        case .extremeEvening:
            return "Night owl, maximum energy after 8 PM"
        }
    }

    /// Peak energy window (hour of day)
    var peakEnergyWindow: ClosedRange<Int> {
        switch self {
        case .extremeMorning:
            return 6...9
        case .moderateMorning:
            return 8...11
        case .intermediate:
            return 10...14
        case .moderateEvening:
            return 18...21
        case .extremeEvening:
            return 20...23
        }
    }

    /// Natural bedtime window
    /// Note: For windows that span midnight, use isInBedtimeWindow(hour:) helper method
    var naturalBedtimeWindow: ClosedRange<Int> {
        switch self {
        case .extremeMorning:
            return 20...22
        case .moderateMorning:
            return 21...23
        case .intermediate:
            return 22...24
        case .moderateEvening:
            // Bedtime window spans midnight (11 PM - 1 AM), use helper method for contains check
            return 23...24
        case .extremeEvening:
            return 0...2
        }
    }
    
    /// Check if an hour is within the natural bedtime window (handles midnight wraparound)
    func isInBedtimeWindow(hour: Int) -> Bool {
        switch self {
        case .extremeMorning:
            return (20...22).contains(hour)
        case .moderateMorning:
            return (21...23).contains(hour)
        case .intermediate:
            return (22...23).contains(hour)
        case .moderateEvening:
            // Bedtime window: 11 PM - 1 AM (spans midnight)
            return hour >= 23 || hour <= 1
        case .extremeEvening:
            return (0...2).contains(hour)
        }
    }
    
    /// Get the start hour of bedtime window (for display)
    var bedtimeWindowStart: Int {
        switch self {
        case .moderateEvening:
            return 23 // 11 PM
        default:
            return naturalBedtimeWindow.lowerBound
        }
    }
    
    /// Get the end hour of bedtime window (for display)
    var bedtimeWindowEnd: Int {
        switch self {
        case .moderateEvening:
            return 1 // 1 AM (next day)
        default:
            return naturalBedtimeWindow.upperBound
        }
    }

    var icon: String {
        switch self {
        case .extremeMorning:
            return "sunrise.fill"
        case .moderateMorning:
            return "sun.min.fill"
        case .intermediate:
            return "sun.max.fill"
        case .moderateEvening:
            return "sunset.fill"
        case .extremeEvening:
            return "moon.fill"
        }
    }

    var features: [String] {
        switch self {
        case .extremeMorning:
            return ["Early Riser", "High Morning Energy", "Early Bedtime"]
        case .moderateMorning:
            return ["Morning Person", "Peak AM Focus", "Structured Schedule"]
        case .intermediate:
            return ["Flexible Energy", "Adapts Well", "Balanced Rhythms"]
        case .moderateEvening:
            return ["Evening Person", "Peak PM Focus", "Later Schedule"]
        case .extremeEvening:
            return ["Night Owl", "Late Peak Energy", "Creative Evening"]
        }
    }

    /// Phase shift applied to the circadian cosine model (in hours).
    /// Positive = owl shift (peaks later), negative = lark shift (peaks earlier).
    var circadianPhaseOffset: Double {
        switch self {
        case .extremeMorning:  return -1.0
        case .moderateMorning: return -0.5
        case .intermediate:    return  0.0
        case .moderateEvening: return  1.5
        case .extremeEvening:  return  3.0
        }
    }

    /// Multiplier applied to cosine drive for hours > 8 after wake.
    /// Owls retain more evening energy; larks fade earlier.
    var eveningMultiplier: Double {
        switch self {
        case .extremeMorning:  return 0.80
        case .moderateMorning: return 0.90
        case .intermediate:    return 1.00
        case .moderateEvening: return 1.10
        case .extremeEvening:  return 1.25
        }
    }
}

// MARK: - Ultradian Rhythm Models

/// Ultradian cycle tracking (90-120 minute cycles)
struct UltradianCycle: Codable, Identifiable {
    let id: UUID
    let startTime: Date
    let duration: TimeInterval
    let type: UltradianType
    let energyLevel: Int? // 1-5 scale
    let performanceScore: Int? // 1-5 scale

    init(
        id: UUID = UUID(),
        startTime: Date,
        duration: TimeInterval,
        type: UltradianType,
        energyLevel: Int? = nil,
        performanceScore: Int? = nil
    ) {
        self.id = id
        self.startTime = startTime
        self.duration = duration
        self.type = type
        self.energyLevel = energyLevel
        self.performanceScore = performanceScore
    }

    var endTime: Date {
        return startTime.addingTimeInterval(duration)
    }
}

/// Types of ultradian cycles based on 2024 research
enum UltradianType: String, Codable {
    case basicRest = "basicRest"           // 90-120 min rest cycles
    case alertnessPeak = "alertnessPeak"   // High energy periods
    case metabolicLow = "metabolicLow"     // Energy conservation phases
    case cognitiveHigh = "cognitiveHigh"   // Peak mental performance
    case recovery = "recovery"             // Post-activity recovery

    var displayName: String {
        switch self {
        case .basicRest:
            return "Basic Rest Activity Cycle"
        case .alertnessPeak:
            return "Alertness Peak"
        case .metabolicLow:
            return "Metabolic Low Phase"
        case .cognitiveHigh:
            return "Cognitive High Phase"
        case .recovery:
            return "Recovery Phase"
        }
    }

    /// Typical duration for this cycle type (in minutes)
    var typicalDuration: TimeInterval {
        switch self {
        case .basicRest:
            return 90 * 60 // 90 minutes
        case .alertnessPeak:
            return 120 * 60 // 120 minutes
        case .metabolicLow:
            return 60 * 60 // 60 minutes
        case .cognitiveHigh:
            return 90 * 60 // 90 minutes
        case .recovery:
            return 30 * 60 // 30 minutes
        }
    }
}

// MARK: - Weekly Energy Pattern Models

/// Weekly energy pattern based on circadian research
struct WeeklyEnergyPattern: Codable {
    let mondayEnergy: Double
    let tuesdayEnergy: Double
    let wednesdayEnergy: Double
    let thursdayEnergy: Double
    let fridayEnergy: Double
    let saturdayEnergy: Double
    let sundayEnergy: Double

    /// Get energy level for a specific day of week (1=Sunday, 7=Saturday)
    func energyForDay(_ day: Int) -> Double {
        switch day {
        case 1: return sundayEnergy
        case 2: return mondayEnergy
        case 3: return tuesdayEnergy
        case 4: return wednesdayEnergy
        case 5: return thursdayEnergy
        case 6: return fridayEnergy
        case 7: return saturdayEnergy
        default: return 3.0 // Default mid-level
        }
    }

    /// Calculate weekly energy variance (measure of consistency)
    var weeklyVariance: Double {
        let values = [mondayEnergy, tuesdayEnergy, wednesdayEnergy,
                     thursdayEnergy, fridayEnergy, saturdayEnergy, sundayEnergy]
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.map { pow($0 - mean, 2) }.reduce(0, +) / Double(values.count)
        return variance
    }

    /// Identify peak energy day
    var peakEnergyDay: String {
        let energyMap: [(String, Double)] = [
            ("Monday", mondayEnergy),
            ("Tuesday", tuesdayEnergy),
            ("Wednesday", wednesdayEnergy),
            ("Thursday", thursdayEnergy),
            ("Friday", fridayEnergy),
            ("Saturday", saturdayEnergy),
            ("Sunday", sundayEnergy)
        ]

        return energyMap.max { $0.1 < $1.1 }?.0 ?? "Wednesday"
    }
}

// MARK: - Seasonal Energy Variation

/// Seasonal energy patterns based on circadian research
struct SeasonalEnergyPattern: Codable {
    let springEnergy: Double
    let summerEnergy: Double
    let fallEnergy: Double
    let winterEnergy: Double

    /// Get energy level for current season
    func currentSeasonalEnergy() -> Double {
        let month = Calendar.current.component(.month, from: Date())
        switch month {
        case 3...5: return springEnergy
        case 6...8: return summerEnergy
        case 9...11: return fallEnergy
        default: return winterEnergy
        }
    }

    /// Seasonal energy amplitude (difference between highest and lowest)
    var seasonalAmplitude: Double {
        let values = [springEnergy, summerEnergy, fallEnergy, winterEnergy]
        guard let max = values.max(), let min = values.min() else { return 0 }
        return max - min
    }
}

// MARK: - Circadian Metrics

/// Comprehensive circadian health metrics
struct CircadianMetrics: Codable {
    let chronotype: Chronotype
    let weeklyPattern: WeeklyEnergyPattern
    let seasonalPattern: SeasonalEnergyPattern
    let ultradianCycles: [UltradianCycle]
    let lastUpdated: Date

    /// Calculate chronotype alignment score (0.0 to 1.0)
    func chronotypeAlignment(for energyProfile: EnergyProfile) -> Double {
        // Check if energy patterns align with natural chronotype
        let hour = Calendar.current.component(.hour, from: Date())
        let isInPeakWindow = chronotype.peakEnergyWindow.contains(hour)
        let currentEnergy = energyProfile.avgReportedScore

        if isInPeakWindow {
            // Should have high energy during peak window
            return min(1.0, currentEnergy / 5.0)
        } else {
            // Energy outside peak window should be lower
            return max(0.0, 1.0 - (currentEnergy - 2.5) / 2.5)
        }
    }

    /// Detect current ultradian phase
    func currentUltradianPhase() -> UltradianType {
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        let minute = Calendar.current.component(.minute, from: now)
        let totalMinutes = hour * 60 + minute

        // Basic 90-minute cycle detection
        let cyclePosition = totalMinutes % 90

        switch cyclePosition {
        case 0...20:
            return .cognitiveHigh
        case 21...45:
            return .alertnessPeak
        case 46...65:
            return .metabolicLow
        case 66...89:
            return .recovery
        default:
            return .basicRest
        }
    }
}

// MARK: - Sleep Stage Correlation Models

/// Sleep stage data integration for circadian analysis
struct SleepStageCorrelation: Codable {
    let date: Date
    let deepSleepDuration: TimeInterval // Deep sleep in seconds
    let remSleepDuration: TimeInterval // REM sleep in seconds
    let lightSleepDuration: TimeInterval // Light sleep in seconds
    let sleepEfficiency: Double // Sleep efficiency percentage (0.0-1.0)
    let nextDayMorningEnergy: Int // 1-5 scale
    let nextDayEveningEnergy: Int // 1-5 scale

    /// Total sleep duration
    var totalSleepDuration: TimeInterval {
        return deepSleepDuration + remSleepDuration + lightSleepDuration
    }

    /// Deep sleep percentage
    var deepSleepPercentage: Double {
        guard totalSleepDuration > 0 else { return 0 }
        return deepSleepDuration / totalSleepDuration
    }

    /// REM sleep percentage
    var remSleepPercentage: Double {
        guard totalSleepDuration > 0 else { return 0 }
        return remSleepDuration / totalSleepDuration
    }

    /// Light sleep percentage
    var lightSleepPercentage: Double {
        guard totalSleepDuration > 0 else { return 0 }
        return lightSleepDuration / totalSleepDuration
    }
}

/// Sleep quality insights based on stage correlation
struct SleepStageInsight {
    let optimalDeepSleepRange: ClosedRange<Double> = 0.15...0.25 // 15-25% deep sleep optimal
    let optimalRemSleepRange: ClosedRange<Double> = 0.20...0.25 // 20-25% REM sleep optimal
    let optimalEfficiencyThreshold: Double = 0.85 // 85% sleep efficiency

    /// Analyze sleep stage quality
    func analyzeSleepQuality(_ correlation: SleepStageCorrelation) -> String {
        var insights: [String] = []

        // Deep sleep analysis
        if optimalDeepSleepRange.contains(correlation.deepSleepPercentage) {
            insights.append("optimal deep sleep (\(String(format: "%.0f", correlation.deepSleepPercentage * 100))%)")
        } else if correlation.deepSleepPercentage < optimalDeepSleepRange.lowerBound {
            insights.append("insufficient deep sleep (\(String(format: "%.0f", correlation.deepSleepPercentage * 100))% vs 15-25% optimal)")
        } else {
            insights.append("excessive deep sleep (\(String(format: "%.0f", correlation.deepSleepPercentage * 100))%)")
        }

        // REM sleep analysis
        if optimalRemSleepRange.contains(correlation.remSleepPercentage) {
            insights.append("healthy REM sleep (\(String(format: "%.0f", correlation.remSleepPercentage * 100))%)")
        } else if correlation.remSleepPercentage < optimalRemSleepRange.lowerBound {
            insights.append("low REM sleep (\(String(format: "%.0f", correlation.remSleepPercentage * 100))% vs 20-25% optimal)")
        }

        // Sleep efficiency
        if correlation.sleepEfficiency >= optimalEfficiencyThreshold {
            insights.append("excellent efficiency (\(String(format: "%.0f", correlation.sleepEfficiency * 100))%)")
        } else {
            insights.append("poor efficiency (\(String(format: "%.0f", correlation.sleepEfficiency * 100))% vs 85%+ optimal)")
        }

        return insights.joined(separator: ", ")
    }
}

// MARK: - Circadian Intelligence Engine

/// Engine for circadian-based insights and recommendations
class CircadianIntelligenceEngine {

    /// Detect chronotype from energy feedback patterns
    static func detectChronotype(from feedbackHistory: [FeedbackDataPoint]) -> Chronotype {
        guard !feedbackHistory.isEmpty else { return .intermediate }

        // Analyze energy patterns by hour of day
        var hourlyEnergyScores: [Int: [Int]] = [:]

        for feedback in feedbackHistory {
            let hour = feedback.hour
            if hourlyEnergyScores[hour] == nil {
                hourlyEnergyScores[hour] = []
            }
            hourlyEnergyScores[hour]?.append(feedback.energyScore)
        }

        // Calculate average energy by hour
        var hourlyAverages: [Int: Double] = [:]
        for (hour, scores) in hourlyEnergyScores {
            hourlyAverages[hour] = Double(scores.reduce(0, +)) / Double(scores.count)
        }

        // Find peak energy hours
        let peakHours = hourlyAverages.sorted { $0.value > $1.value }
            .prefix(3)
            .map { $0.key }

        let avgPeakHour = Double(peakHours.reduce(0, +)) / Double(max(1, peakHours.count))

        // Classify chronotype based on peak energy timing
        switch avgPeakHour {
        case 0...8:
            return .extremeMorning
        case 8...11:
            return .moderateMorning
        case 11...17:
            return .intermediate
        case 17...20:
            return .moderateEvening
        default:
            return .extremeEvening
        }
    }

    /// Generate weekly energy pattern from feedback
    static func analyzeWeeklyPattern(from feedbackHistory: [FeedbackDataPoint]) -> WeeklyEnergyPattern {
        var dailyScores: [Int: [Int]] = [:]

        for feedback in feedbackHistory.filter({ $0.ageInDays <= 30 }) {
            let dayOfWeek = feedback.dayOfWeek
            if dailyScores[dayOfWeek] == nil {
                dailyScores[dayOfWeek] = []
            }
            dailyScores[dayOfWeek]?.append(feedback.energyScore)
        }

        func averageForDay(_ day: Int) -> Double {
            guard let scores = dailyScores[day], !scores.isEmpty else { return 3.0 }
            return Double(scores.reduce(0, +)) / Double(scores.count)
        }

        return WeeklyEnergyPattern(
            mondayEnergy: averageForDay(2),
            tuesdayEnergy: averageForDay(3),
            wednesdayEnergy: averageForDay(4),
            thursdayEnergy: averageForDay(5),
            fridayEnergy: averageForDay(6),
            saturdayEnergy: averageForDay(7),
            sundayEnergy: averageForDay(1)
        )
    }

    /// Generate seasonal pattern analysis
    static func analyzeSeasonalPattern(from feedbackHistory: [FeedbackDataPoint]) -> SeasonalEnergyPattern {
        var seasonalScores: [Int: [Int]] = [:] // season month range to scores

        for feedback in feedbackHistory.filter({ $0.ageInDays <= 365 }) {
            let month = Calendar.current.component(.month, from: feedback.timestamp)
            let season: Int
            switch month {
            case 3...5: season = 1 // Spring
            case 6...8: season = 2 // Summer
            case 9...11: season = 3 // Fall
            default: season = 4 // Winter
            }

            if seasonalScores[season] == nil {
                seasonalScores[season] = []
            }
            seasonalScores[season]?.append(feedback.energyScore)
        }

        func averageForSeason(_ season: Int) -> Double {
            guard let scores = seasonalScores[season], !scores.isEmpty else { return 3.0 }
            return Double(scores.reduce(0, +)) / Double(scores.count)
        }

        return SeasonalEnergyPattern(
            springEnergy: averageForSeason(1),
            summerEnergy: averageForSeason(2),
            fallEnergy: averageForSeason(3),
            winterEnergy: averageForSeason(4)
        )
    }

    /// Generate circadian-based insights
    static func generateCircadianInsight(
        chronotype: Chronotype,
        currentHour: Int,
        weeklyPattern: WeeklyEnergyPattern,
        currentDayOfWeek: Int
    ) -> String {
        let currentDayEnergy = weeklyPattern.energyForDay(currentDayOfWeek)
        let isInPeakWindow = chronotype.peakEnergyWindow.contains(currentHour)

        if isInPeakWindow {
            return "🧬 Peak chronotype window! Your \(chronotype.displayName.lowercased()) energy pattern suggests optimal performance now"
        } else if currentDayEnergy > 3.5 {
            return "🧬 Strong \(getDayName(currentDayOfWeek)) energy detected - leverage this pattern even outside peak hours"
        } else if currentDayEnergy < 2.5 {
            return "🧬 Lower \(getDayName(currentDayOfWeek)) energy expected - align tasks with your natural rhythm"
        } else {
            return "🧬 Moderate energy phase - consider your \(chronotype.displayName.lowercased()) pattern for task planning"
        }
    }

    private static func getDayName(_ dayOfWeek: Int) -> String {
        switch dayOfWeek {
        case 1: return "Sunday"
        case 2: return "Monday"
        case 3: return "Tuesday"
        case 4: return "Wednesday"
        case 5: return "Thursday"
        case 6: return "Friday"
        case 7: return "Saturday"
        default: return "weekday"
        }
    }
}