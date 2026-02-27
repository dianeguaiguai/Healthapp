import Foundation

// MARK: - Dopamine Estimator

/// Estimates current dopamine state based on Huberman Lab research
class DopamineEstimator: ObservableObject {

    init() {}

    /// Estimate current dopamine state at a specific time
    func estimateCurrentDopamineState(at time: Date) async throws -> EnhancedDopamineState {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)

        // Simple time-based dopamine estimation (would be more sophisticated in full implementation)
        let currentPhase: DopaminePhase
        let capacityPercentage: Double
        let lastPhaseTransition = time.addingTimeInterval(-3600) // 1 hour ago
        let timeInPhase = time.timeIntervalSince(lastPhaseTransition)

        switch hour {
        case 6...9:
            currentPhase = .peak(timeInPhase: timeInPhase)
            capacityPercentage = 85.0
        case 10...12:
            currentPhase = .baseline(timeInPhase: timeInPhase)
            capacityPercentage = 75.0
        case 13...15:
            currentPhase = .trough(timeInPhase: timeInPhase)
            capacityPercentage = 40.0
        case 16...18:
            currentPhase = .baseline(timeInPhase: timeInPhase) // Recovery phase is baseline
            capacityPercentage = 60.0
        case 19...21:
            currentPhase = .baseline(timeInPhase: timeInPhase)
            capacityPercentage = 50.0
        default:
            currentPhase = .trough(timeInPhase: timeInPhase)
            capacityPercentage = 30.0
        }

        return EnhancedDopamineState(
            currentPhase: currentPhase,
            noveltyExposure: 0.5, // Default novelty
            successEvents: [], // No recent successes
            rewardStackingRisk: 0.0, // No stacking risk
            baselineDepletion: 0.0, // No baseline depletion
            lastPhaseTransition: lastPhaseTransition,
            metabolicModifiers: MetabolicModifiers(
                glucoseMultiplier: 1.0,
                lightExposureBonus: 0.0,
                exerciseBonus: 0.0,
                lastUpdated: Date()
            )
        )
    }

    /// Get dopamine pattern for a specific day
    func getDailyDopaminePattern(for date: Date) async throws -> [EnhancedDopamineState] {
        var pattern: [EnhancedDopamineState] = []
        let calendar = Calendar.current

        for hour in 6...22 {
            if let timePoint = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date) {
                let state = try await estimateCurrentDopamineState(at: timePoint)
                pattern.append(state)
            }
        }

        return pattern
    }
}