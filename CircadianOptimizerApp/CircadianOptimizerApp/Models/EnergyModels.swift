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
