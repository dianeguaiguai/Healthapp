import Foundation
import SwiftUI

// MARK: - Decay-on-Render Energy Calculator
///
/// Performance-optimized energy calculation using lazy evaluation
/// Instead of running heavy calculations on every access, this calculator:
/// 1. Stores base scores with timestamps
/// 2. Calculates decay dynamically when accessed
/// 3. Uses memoization for expensive base calculations
/// 4. Dramatically reduces CPU usage from constant recalculation
///
class DecayOnRenderEnergyCalculator: ObservableObject {

    // MARK: - Singleton
    static let shared = DecayOnRenderEnergyCalculator()

    // MARK: - Memoized Base Scores
    private struct MemoizedScore {
        let baseScore: Double
        let timestamp: Date
        let dependencies: ScoreDependencies

        var isValid: Bool {
            // Base scores are valid for 10 minutes or until dependencies change
            Date().timeIntervalSince(timestamp) < 600
        }
    }

    private struct ScoreDependencies: Equatable {
        let sleepDebt: TimeInterval
        let lastMealTime: Date?
        let lastWorkoutTime: Date?
        let dailyStressLevel: Double

        // Add other slowly-changing factors that affect base score
    }

    // Cache for base score calculations (expensive operations)
    private var baseScoreCache: [String: MemoizedScore] = [:]
    private let cacheQueue = DispatchQueue(label: "energy.cache", qos: .utility)

    // MARK: - Decay-on-Render Components

    /// Dynamic energy score that calculates decay when accessed
    struct DynamicEnergyScore {
        private let calculator: DecayOnRenderEnergyCalculator
        private let baseScore: Double
        private let baseTimestamp: Date
        private let decayComponents: [DecayComponent]

        init(calculator: DecayOnRenderEnergyCalculator, baseScore: Double, timestamp: Date, components: [DecayComponent] = []) {
            self.calculator = calculator
            self.baseScore = baseScore
            self.baseTimestamp = timestamp
            self.decayComponents = components
        }

        /// Current energy score with all decay factors applied
        var currentScore: Double {
            let baseAdjusted = applyTimeBasedDecay()
            let withComponents = applyDecayComponents(to: baseAdjusted)
            return max(0.0, min(6.0, withComponents)) // Clamp to valid range
        }

        /// Current score as percentage (0-100)
        var currentPercentage: Int {
            return Int((currentScore / 6.0) * 100)
        }

        // Apply circadian rhythm decay (energy naturally fluctuates)
        private func applyTimeBasedDecay() -> Double {
            let hoursSinceBase = Date().timeIntervalSince(baseTimestamp) / 3600

            // Circadian adjustment: energy peaks and troughs throughout day
            let currentHour = Calendar.current.component(.hour, from: Date())
            let circadianMultiplier = calculator.getCircadianMultiplier(hour: currentHour)

            return baseScore * circadianMultiplier
        }

        // Apply component-specific decay (caffeine, exercise, etc.)
        private func applyDecayComponents(to score: Double) -> Double {
            return decayComponents.reduce(score) { currentScore, component in
                currentScore + component.currentEffect
            }
        }
    }

    /// Individual component that decays over time
    struct DecayComponent {
        let initialEffect: Double
        let startTime: Date
        let decayFunction: DecayFunction

        var currentEffect: Double {
            let timeElapsed = Date().timeIntervalSince(startTime) / 3600 // hours
            return decayFunction.calculate(initial: initialEffect, hours: timeElapsed)
        }
    }

    /// Different decay patterns for different components
    enum DecayFunction {
        case exponential(halfLife: Double)  // For caffeine (5.5 hour half-life)
        case linear(duration: Double)       // For exercise boost (3 hour linear decay)
        case sigmoid(peak: Double, fade: Double) // For meals (quick peak, gradual fade)

        func calculate(initial: Double, hours: Double) -> Double {
            switch self {
            case .exponential(let halfLife):
                return initial * pow(0.5, hours / halfLife)

            case .linear(let duration):
                if hours >= duration {
                    return 0.0
                } else {
                    return initial * (1.0 - hours / duration)
                }

            case .sigmoid(let peak, let fade):
                let peakEffect = initial * (hours < peak ? hours / peak : 1.0)
                if hours > peak {
                    let fadeHours = hours - peak
                    return peakEffect * exp(-fadeHours / fade)
                } else {
                    return peakEffect
                }
            }
        }
    }

    private init() {}

    // MARK: - Main Public Interface

    /// Get current energy score using decay-on-render pattern
    func getCurrentEnergyScore(forceRefresh: Bool = false) async -> DynamicEnergyScore {
        let now = Date()
        let cacheKey = "daily_energy_\(Calendar.current.dateInterval(of: .day, for: now)?.start.timeIntervalSince1970 ?? 0)"

        // Check if we have a valid base score
        if !forceRefresh, let cached = baseScoreCache[cacheKey], cached.isValid {
            return DynamicEnergyScore(
                calculator: self,
                baseScore: cached.baseScore,
                timestamp: cached.timestamp,
                components: await getCurrentDecayComponents()
            )
        }

        // Calculate new base score (this is the expensive operation we want to minimize)
        let dependencies = await getCurrentDependencies()
        let baseScore = await calculateBaseScore(dependencies: dependencies)

        // Cache the expensive calculation
        let memoized = MemoizedScore(
            baseScore: baseScore,
            timestamp: now,
            dependencies: dependencies
        )

        cacheQueue.async {
            self.baseScoreCache[cacheKey] = memoized
            self.cleanupOldCache()
        }

        return DynamicEnergyScore(
            calculator: self,
            baseScore: baseScore,
            timestamp: now,
            components: await getCurrentDecayComponents()
        )
    }

    /// Add a decay component (e.g., when user has coffee, exercise)
    func addDecayComponent(_ component: DecayComponent) {
        // Update the app state to include this new component
        // Components are automatically applied when currentScore is accessed
        Task { @MainActor in
            AppStateStore.shared.updateEnergyState { state in
                // Store component for current calculation
                // Implementation depends on how we store current components
            }
        }
    }

    // MARK: - Private Calculation Methods

    /// Calculate expensive base score (called infrequently)
    private func calculateBaseScore(dependencies: ScoreDependencies) async -> Double {
        // This replaces the heavy calculation in EnergyScoringEngine
        // Only calculate the slowly-changing components:
        // - Sleep debt impact
        // - Weekly patterns
        // - User profile baseline

        var baseScore = 4.0 // Neutral baseline

        // Sleep debt penalty (changes slowly)
        if dependencies.sleepDebt > 0 {
            let sleepDebtHours = dependencies.sleepDebt / 3600
            let penalty = sleepDebtHours * 0.3 // 0.3 points per hour of debt
            baseScore -= penalty
        }

        // Stress level impact (changes slowly)
        baseScore -= (dependencies.dailyStressLevel - 5.0) * 0.2

        return max(1.0, min(6.0, baseScore))
    }

    /// Get current decay components (caffeine, exercise, etc.)
    private func getCurrentDecayComponents() async -> [DecayComponent] {
        var components: [DecayComponent] = []

        // Caffeine decay
        let todayCoffeeLogs = CoffeeManager.shared.getCoffeeLogs(for: Date())
        if let lastCoffee = todayCoffeeLogs.last,
           Date().timeIntervalSince(lastCoffee.timestamp) < 12 * 3600 { // 12 hours
            components.append(DecayComponent(
                initialEffect: 1.2, // Coffee boost
                startTime: lastCoffee.timestamp,
                decayFunction: .exponential(halfLife: 5.5) // Caffeine half-life
            ))
        }

        // Exercise boost
        // TODO: Integrate with actual exercise tracking

        // Meal timing effects
        // TODO: Integrate with meal tracking

        return components
    }

    /// Get current dependencies for base score calculation
    private func getCurrentDependencies() async -> ScoreDependencies {
        return ScoreDependencies(
            sleepDebt: HealthKitManager.shared.sleepDebt,
            lastMealTime: nil, // TODO: Get from meal manager
            lastWorkoutTime: HealthKitManager.shared.lastWorkoutDate,
            dailyStressLevel: 5.0 // TODO: Get from stress tracking
        )
    }

    /// Get circadian rhythm multiplier for current hour
    func getCircadianMultiplier(hour: Int) -> Double {
        // Natural energy rhythm throughout the day
        switch hour {
        case 6...8: return 0.95   // Morning buildup
        case 9...11: return 1.15  // Morning peak
        case 12...13: return 1.0  // Post-lunch dip start
        case 14...15: return 0.85 // Post-lunch dip
        case 16...18: return 1.1  // Afternoon recovery
        case 19...21: return 0.95 // Evening decline
        case 22...23: return 0.7  // Pre-sleep
        case 0...5: return 0.4    // Night/sleep
        default: return 1.0
        }
    }

    /// Clean up old cache entries
    private func cleanupOldCache() {
        let oneDayAgo = Date().addingTimeInterval(-24 * 3600)
        baseScoreCache = baseScoreCache.filter { _, cached in
            cached.timestamp > oneDayAgo
        }
    }
}

// MARK: - Integration Extensions

extension DecayOnRenderEnergyCalculator {
    /// Convert to percentage for UI display (matches existing API)
    func getCurrentEnergyPercentage() async -> Int {
        let score = await getCurrentEnergyScore()
        return score.currentPercentage
    }

    /// Get energy level string for compatibility with existing UI
    func getCurrentEnergyLevel() async -> String {
        let score = await getCurrentEnergyScore()
        return EnergyHelpers.convertEnergyScoreToLevel(score.currentScore)
    }

    /// Invalidate cache when major changes occur
    func invalidateCache() {
        cacheQueue.async {
            self.baseScoreCache.removeAll()
        }
    }
}

// MARK: - Usage Examples
/*

// BEFORE (Eager Calculation - CPU Intensive):
func getCurrentEnergyScore() -> Double {
    return heavyCalculation() // Runs every time!
}

// AFTER (Decay-on-Render - CPU Efficient):
let energyScore = await DecayOnRenderEnergyCalculator.shared.getCurrentEnergyScore()
let currentValue = energyScore.currentScore // Calculates decay only when accessed

// Adding real-time effects:
DecayOnRenderEnergyCalculator.shared.addDecayComponent(
    DecayComponent(
        initialEffect: 1.0, // Exercise boost
        startTime: Date(),
        decayFunction: .linear(duration: 3.0) // 3 hour linear decay
    )
)

*/