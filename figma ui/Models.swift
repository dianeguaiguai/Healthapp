import Foundation
import SwiftUI

// MARK: - Health Data Model
struct HealthData: Codable {
    var water: [Int]         // 24 hours
    var meals: [Int]         // 24 hours
    var coffee: [Int]        // 24 hours
    var exercise: [Int]      // 24 hours
    var light: [Int]         // 24 hours
    var recovery: [Int]      // 24 hours
    var sleepDuration: Double?
    var isSleeping: Bool
    var lastUpdated: Date
    
    static var empty: HealthData {
        HealthData(
            water: Array(repeating: 0, count: 24),
            meals: Array(repeating: 0, count: 24),
            coffee: Array(repeating: 0, count: 24),
            exercise: Array(repeating: 0, count: 24),
            light: Array(repeating: 0, count: 24),
            recovery: Array(repeating: 0, count: 24),
            sleepDuration: 7.0,
            isSleeping: false,
            lastUpdated: Date()
        )
    }
    
    func totalCount(for type: ActionType) -> Int {
        let array: [Int]
        switch type {
        case .water: array = water
        case .meals: array = meals
        case .coffee: array = coffee
        case .exercise: array = exercise
        case .light: array = light
        case .recovery: array = recovery
        case .sleep: return isSleeping ? 1 : 0
        }
        return array.reduce(0, +)
    }
}

// MARK: - Health Data Store
class HealthDataStore {
    static let shared = HealthDataStore()
    private let userDefaults = UserDefaults.standard
    private let key = "healthData"
    private var data: HealthData
    
    private init() {
        if let savedData = userDefaults.data(forKey: key),
           let decoded = try? JSONDecoder().decode(HealthData.self, from: savedData) {
            
            // Reset if it's a new day
            let calendar = Calendar.current
            if !calendar.isDateInToday(decoded.lastUpdated) {
                self.data = .empty
            } else {
                self.data = decoded
            }
        } else {
            self.data = .empty
        }
    }
    
    private func save() {
        data.lastUpdated = Date()
        if let encoded = try? JSONEncoder().encode(data) {
            userDefaults.set(encoded, forKey: key)
        }
    }
    
    func getData() -> HealthData {
        return data
    }
    
    func addWaterIntake(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.water[hour] += 1
        save()
    }
    
    func addMeal(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.meals[hour] += 1
        save()
    }
    
    func addCoffee(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.coffee[hour] += 1
        save()
    }
    
    func addExercise(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.exercise[hour] += 1
        save()
    }
    
    func addLightExposure(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.light[hour] += 1
        save()
    }
    
    func addRecovery(hour: Int) {
        guard hour >= 0 && hour < 24 else { return }
        data.recovery[hour] += 1
        save()
    }
    
    func toggleSleep() {
        data.isSleeping.toggle()
        if !data.isSleeping {
            data.sleepDuration = Double.random(in: 5...9)
        }
        save()
    }
    
    func reset() {
        data = .empty
        save()
    }
}

// MARK: - Avatar Configuration
struct AvatarConfig: Codable {
    var type: AvatarType
    var skinTone: String
    var hairColor: String
    var hairStyle: HairStyle
    
    enum AvatarType: String, Codable {
        case blob, cat, robot, human
    }
    
    enum HairStyle: String, Codable {
        case short, long, bald, curly
    }
    
    static var `default`: AvatarConfig {
        AvatarConfig(
            type: .blob,
            skinTone: "#FFD4A3",
            hairColor: "#4A3728",
            hairStyle: .short
        )
    }
}

// MARK: - Pillar Scores
struct PillarScores {
    let metabolic: Double
    let circadian: Double
    let neural: Double
    
    var overall: Double {
        (metabolic + circadian + neural) / 3.0
    }
    
    var overallColor: Color {
        switch overall {
        case 80...100: return .green
        case 60..<80: return .yellow
        case 40..<60: return .orange
        default: return .red
        }
    }
}

// MARK: - Avatar Mood
enum AvatarMood {
    case happy, neutral, sad, thirsty, hungry
    
    var gradient: [Color] {
        switch self {
        case .happy:
            return [Color(red: 0.56, green: 0.93, blue: 0.56), Color(red: 0.13, green: 0.70, blue: 0.67)]
        case .sad:
            return [Color(red: 0.73, green: 0.74, blue: 0.75), Color(red: 0.51, green: 0.51, blue: 0.51)]
        case .thirsty:
            return [Color(red: 1.0, green: 0.60, blue: 0.40), Color(red: 0.96, green: 0.26, blue: 0.21)]
        case .hungry:
            return [Color(red: 0.98, green: 0.84, blue: 0.40), Color(red: 1.0, green: 0.60, blue: 0.40)]
        default:
            return [Color(red: 0.45, green: 0.68, blue: 0.93), Color(red: 0.38, green: 0.44, blue: 0.82)]
        }
    }
}

// MARK: - Avatar Action State
enum AvatarAction {
    case idle, drinking, eating, exercising, sleeping, coffee, light, recovery, happy, sad
}
