import Foundation

// MARK: - TCM Energy Calculator
class TCMEnergyCalculator {
    static func generateEnergyPrediction(wakeTime: Date, goal: ProductivityGoal, currentTime: Date) -> EnergyPrediction {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)

        AppLogger.debug("TCM Debug - Current time: \(currentHour):\(currentMinute)", category: .tcm)
        AppLogger.debug("TCM Debug - Wake time hour: \(calendar.component(.hour, from: wakeTime))", category: .tcm)
        AppLogger.debug("TCM Debug - Goal: \(goal.rawValue)", category: .tcm)

        // Find next optimal time based on current time and TCM phases
        let optimalTimes = getOptimalTimes(for: wakeTime, goal: goal)

        AppLogger.debug("TCM Debug - Optimal hours: \(optimalTimes.map { calendar.component(.hour, from: $0) })", category: .tcm)

        // Find next time that is AFTER current time (including minutes)
        let nextOptimalTime = optimalTimes.first { time in
            time > currentTime
        } ?? optimalTimes.first ?? currentTime

        let optimalHour = calendar.component(.hour, from: nextOptimalTime)
        AppLogger.debug("TCM Debug - Selected optimal hour: \(optimalHour)", category: .tcm)

        let tcmPhase = getTCMPhase(for: optimalHour)
        let activityType = getOptimalActivity(for: goal, hour: optimalHour)

        return EnergyPrediction(
            optimalTime: nextOptimalTime,
            tcmPhase: tcmPhase.name,
            tcmCharacter: tcmPhase.character,
            energyLevel: tcmPhase.energyLevel,
            activityType: activityType,
            confidence: "Based on 5000-year-old TCM wisdom",
            explanation: "Your body's energy peaks during \(tcmPhase.name) (\(tcmPhase.character)), making it perfect for \(activityType.lowercased())."
        )
    }

    private static func getOptimalTimes(for wakeTime: Date, goal: ProductivityGoal) -> [Date] {
        let calendar = Calendar.current
        let baseDate = calendar.startOfDay(for: Date())
        let wakeHour = calendar.component(.hour, from: wakeTime)

        // TCM-based optimal times (fixed, no adjustment)
        var optimalHours: [Int] = []

        switch goal {
        case .sleep:
            optimalHours = [7, 15, 19, 21] // Active times for better sleep later
        case .clarity:
            optimalHours = [9, 11, 15, 17] // Spleen, Heart, Bladder, Kidney times
        case .performance:
            optimalHours = [7, 9, 19] // Stomach, Spleen, Pericardium times
        case .stress:
            optimalHours = [9, 13, 17, 21] // Balanced throughout day
        }

        // Filter out times before wake time, then add tomorrow's first slot if needed
        var validHours = optimalHours.filter { $0 >= wakeHour }

        // If no valid hours today, use tomorrow's first optimal hour
        if validHours.isEmpty {
            validHours = [optimalHours.first ?? 9]
        }

        AppLogger.debug("TCM Debug - Wake hour: \(wakeHour), Base optimal hours: \(optimalHours), Valid hours: \(validHours)", category: .tcm)

        return validHours.compactMap { hour in
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate)
        }
    }

    private static func getTCMPhase(for hour: Int) -> (name: String, character: String, energyLevel: String) {
        // Use canonical implementation from SmartRecommendationEngine for phase name
        let phaseName = SmartRecommendationEngine.getTCMPhaseForHour(hour)

        // Map phase name to character and energy level
        // Calculate hours after wake for energy level determination
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        let (character, energyLevel) = getTCMMetadata(for: hoursAfterWake)
        return (phaseName, character, energyLevel)
    }

    private static func getTCMMetadata(for hoursAfterWake: Int) -> (character: String, energyLevel: String) {
        switch hoursAfterWake {
        case 0..<2: return ("大", "Medium")
        case 2..<4: return ("脾", "High")
        case 4..<6: return ("心", "High")
        case 6..<8: return ("小", "Medium")
        case 8..<10: return ("膀", "Medium-High")
        case 10..<12: return ("腎", "Medium-High")
        case 12..<14: return ("包", "Medium")
        case 14..<16: return ("三", "Low")
        case 16..<18: return ("胆", "Very Low")
        case 18..<20: return ("肝", "Very Low")
        case 20..<22: return ("肺", "Very Low")
        case 22..<24: return ("胃", "Low")
        default: return ("休", "Low")
        }
    }

    private static func getOptimalActivity(for goal: ProductivityGoal, hour: Int) -> String {
        let tcmPhase = getTCMPhase(for: hour)
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch goal {
        case .sleep:
            switch hoursAfterWake {
            case 2..<4: return "Exercise & Movement"
            case 4..<8: return "Active Work"
            case 8..<10: return "Light Physical Activity"
            case 10..<14: return "Relaxing Activities"
            default: return "Restful Tasks"
            }
        case .clarity:
            switch hoursAfterWake {
            case 2..<4: return "Deep Work & Analysis"
            case 4..<6: return "Creative Projects"
            case 8..<10: return "Learning & Problem Solving"
            default: return "Focused Tasks"
            }
        case .performance:
            switch tcmPhase.energyLevel {
            case "High": return "High-Priority Tasks"
            case "Medium-High": return "Moderate Intensity Work"
            case "Medium": return "Steady Progress Tasks"
            default: return "Light Activities"
            }
        case .stress:
            switch hoursAfterWake {
            case 2..<4: return "Important Work"
            case 6..<8: return "Administrative Tasks"
            case 10..<12: return "Creative Projects"
            case 12..<14: return "Reflection & Planning"
            default: return "Balanced Activities"
            }
        }
    }
}
