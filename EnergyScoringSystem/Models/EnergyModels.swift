import SwiftUI
import Foundation

// MARK: - Energy Models

/// User's performance profile including sleep, energy patterns, and lifestyle factors
struct UserPerformanceProfile: Codable {
    var sleepSchedule: SleepSchedule
    var energyPatterns: EnergyPatterns
    var lifestyleFactors: LifestyleFactors
    var performanceGoals: PerformanceGoals
    var stressLevel: Int // 1-5 scale
    var activityLevel: Int // 1-5 scale
    var workSchedule: WorkSchedule
    var createdAt: Date

    init() {
        self.sleepSchedule = SleepSchedule()
        self.energyPatterns = EnergyPatterns()
        self.lifestyleFactors = LifestyleFactors()
        self.performanceGoals = PerformanceGoals()
        self.stressLevel = 3
        self.activityLevel = 3
        self.workSchedule = WorkSchedule()
        self.createdAt = Date()
    }
}

struct SleepSchedule: Codable {
    var typicalBedtime: Date
    var typicalWakeTime: Date
    var sleepDuration: Double // in hours
    var sleepQuality: Int // 1-5 scale
    var isConsistent: Bool

    init() {
        self.typicalBedtime = Calendar.current.date(bySettingHour: 23, minute: 0, second: 0, of: Date()) ?? Date()
        self.typicalWakeTime = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
        self.sleepDuration = 8.0
        self.sleepQuality = 3
        self.isConsistent = true
    }
}

struct EnergyPatterns: Codable {
    var morningEnergy: Int // 1-5 scale
    var afternoonEnergy: Int // 1-5 scale
    var eveningEnergy: Int // 1-5 scale
    var peakEnergyTime: String // "morning", "afternoon", "evening"
    var energyCrashTime: String // "morning", "afternoon", "evening"

    init() {
        self.morningEnergy = 3
        self.afternoonEnergy = 3
        self.eveningEnergy = 3
        self.peakEnergyTime = "morning"
        self.energyCrashTime = "afternoon"
    }
}

struct LifestyleFactors: Codable {
    var caffeineIntake: Int // 1-5 scale (1=none, 5=heavy)
    var exerciseFrequency: Int // 1-5 scale
    var screenTime: Int // 1-5 scale
    var socialActivity: Int // 1-5 scale
    var workFromHome: Bool

    init() {
        self.caffeineIntake = 3
        self.exerciseFrequency = 3
        self.screenTime = 3
        self.socialActivity = 3
        self.workFromHome = false
    }
}

struct PerformanceGoals: Codable {
    var primaryGoal: String
    var secondaryGoals: [String]
    var focusAreas: [String]

    init() {
        self.primaryGoal = "productivity"
        self.secondaryGoals = []
        self.focusAreas = []
    }
}

struct WorkSchedule: Codable {
    var workStartTime: Date
    var workEndTime: Date
    var workDays: [Int] // 0=Sunday, 1=Monday, etc.
    var hasFlexibleHours: Bool

    init() {
        self.workStartTime = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
        self.workEndTime = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
        self.workDays = [1, 2, 3, 4, 5] // Monday to Friday
        self.hasFlexibleHours = false
    }
}

// MARK: - Onboarding Models

enum ProductivityGoal: String, CaseIterable, Codable {
    case sleep = "Better Sleep"
    case clarity = "Mental Clarity"
    case performance = "Peak Performance"
    case stress = "Stress Management"

    var icon: String {
        switch self {
        case .sleep: return "bed.double.fill"
        case .clarity: return "brain.head.profile"
        case .performance: return "figure.run"
        case .stress: return "heart.circle"
        }
    }

    var description: String {
        switch self {
        case .sleep: return "Improve sleep quality and duration"
        case .clarity: return "Enhance focus and mental sharpness"
        case .performance: return "Maximize productivity and achievement"
        case .stress: return "Reduce stress and find balance"
        }
    }
}

struct EnergyPrediction: Codable {
    let optimalTime: Date
    let tcmPhase: String
    let tcmCharacter: String
    let energyLevel: String
    let activityType: String
    let confidence: String
    let explanation: String
}

// MARK: - Energy Time Slot (for schedule displays)

struct EnergyTimeSlot {
    let hour: Int
    let level: String
    let activity: String
    let icon: String
    let tcmPhase: String
    let description: String
}

// MARK: - Sleep Models

struct SleepRecommendation {
    let title: String
    let description: String
    let icon: String
    let color: Color
}

// MARK: - Morning & Evening Reflection Models

enum EnergyIntentionType: String, CaseIterable, Codable {
    case highPerformance = "High Performance"
    case steadyFocus = "Steady Focus"
    case recoveryLight = "Recovery/Light"
    case flexibleAdaptive = "Flexible/Adaptive"

    var description: String {
        switch self {
        case .highPerformance:
            return "Maximum energy and productivity focus"
        case .steadyFocus:
            return "Consistent, sustainable energy throughout day"
        case .recoveryLight:
            return "Gentle pace, focus on restoration"
        case .flexibleAdaptive:
            return "Responsive to energy as it comes"
        }
    }

    var icon: String {
        switch self {
        case .highPerformance:
            return "bolt.fill"
        case .steadyFocus:
            return "target"
        case .recoveryLight:
            return "leaf.fill"
        case .flexibleAdaptive:
            return "wind"
        }
    }

    var color: Color {
        switch self {
        case .highPerformance:
            return .orange
        case .steadyFocus:
            return .blue
        case .recoveryLight:
            return .green
        case .flexibleAdaptive:
            return .purple
        }
    }
}

struct MorningReflectionData: Codable {
    let id: UUID
    let date: Date
    let currentEnergyLevel: Int // 1-5 scale
    let energyIntention: EnergyIntentionType
    let priorityFocus: String // Optional daily priority
    let submittedAt: Date

    init(currentEnergyLevel: Int, energyIntention: EnergyIntentionType, priorityFocus: String = "") {
        self.id = UUID()
        self.date = Date()
        self.currentEnergyLevel = currentEnergyLevel
        self.energyIntention = energyIntention
        self.priorityFocus = priorityFocus
        self.submittedAt = Date()
    }
}

struct EveningReflectionData: Codable {
    let id: UUID
    let date: Date
    let energyRating: Int // 1-5 scale (existing)
    let accomplishedGoal: Bool // existing
    let tomorrowFocus: String // existing
    let priorityAchieved: Bool? // Did they achieve morning priority?
    let submittedAt: Date

    // Daily summary metrics (auto-calculated)
    let focusBlocksCompleted: Int
    let hydrationAmount: Int // ml
    let coffeeCount: Int
    let mealTimingCompliance: Double // 0-1 scale
    let energyPeakHour: Int?
    let energyLowHour: Int?

    init(energyRating: Int, accomplishedGoal: Bool, tomorrowFocus: String, priorityAchieved: Bool? = nil, focusBlocksCompleted: Int = 0, hydrationAmount: Int = 0, coffeeCount: Int = 0, mealTimingCompliance: Double = 0.0, energyPeakHour: Int? = nil, energyLowHour: Int? = nil) {
        self.id = UUID()
        self.date = Date()
        self.energyRating = energyRating
        self.accomplishedGoal = accomplishedGoal
        self.tomorrowFocus = tomorrowFocus
        self.priorityAchieved = priorityAchieved
        self.submittedAt = Date()
        self.focusBlocksCompleted = focusBlocksCompleted
        self.hydrationAmount = hydrationAmount
        self.coffeeCount = coffeeCount
        self.mealTimingCompliance = mealTimingCompliance
        self.energyPeakHour = energyPeakHour
        self.energyLowHour = energyLowHour
    }
}
