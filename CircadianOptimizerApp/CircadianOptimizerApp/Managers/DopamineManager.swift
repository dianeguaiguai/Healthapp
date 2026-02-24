import SwiftUI
import Foundation

/// Manages real-time dopamine state tracking based on novelty, success, and task switching patterns
/// Integrates with existing DopamineState model to provide 0-1 motivation scores
/// Enhanced with Huberman Lab peak-trough-baseline dynamics and metabolic cross-talk
class DopamineManager: ObservableObject {
    @Published var currentState = DopamineState(timestamp: Date())
    @Published var enhancedState: EnhancedDopamineState?

    private let saveKey = "dopamineState.v1"
    private let enhancedStateKey = "enhancedDopamineState.v1"
    
    // MARK: - Dependencies
    private let dopamineEstimator: DopamineEstimator
    private let mealTrackingManager: MealTrackingManager
    private let lightExposureEstimator: LightExposureEstimator
    private var adaptiveLearningEngine: AdaptiveCrossTalkLearningEngine?

    init(
        dopamineEstimator: DopamineEstimator = DopamineEstimator(),
        mealTrackingManager: MealTrackingManager = MealTrackingManager.shared,
        lightExposureEstimator: LightExposureEstimator = LightExposureEstimator(),
        adaptiveLearningEngine: AdaptiveCrossTalkLearningEngine? = nil
    ) {
        self.dopamineEstimator = dopamineEstimator
        self.mealTrackingManager = mealTrackingManager
        self.lightExposureEstimator = lightExposureEstimator
        self.adaptiveLearningEngine = adaptiveLearningEngine
        loadState()
        
        // Initialize enhanced state
        Task {
            await updateEnhancedState()
        }
    }

    /// Update dopamine state after a focus session completes
    func updateAfterSession(focusBlock: FocusBlock) {
        // Convert energy level (1-6) to 1-5 rating scale for consistency
        let rating = focusBlock.reportedEnergyLevel.map { max(1.0, min(5.0, Double($0) - 1.0)) } ?? 3.0

        currentState.recordActivity(
            focusBlock.type.rawValue,
            taskName: focusBlock.taskName,
            projectName: focusBlock.projectName,
            rating: rating
        )

        // Save updated state
        saveState()

        #if DEBUG
        AppLogger.debug("🧠 Updated dopamine state after \(focusBlock.type.rawValue) session. Novelty score: \(String(format: "%.2f", getCurrentNoveltyScore(focusBlock)))", category: .energy)
        #endif
    }

    /// Record task switching for dopamine penalty calculation
    func recordTaskSwitch(from: String, to: String) {
        currentState.recordTaskSwitch(from: from, to: to)
        saveState()
    }

    /// Calculate current dopamine level (0.0 = depleted, 1.0 = highly motivated)
    func calculateCurrentDopamine() -> Double {
        let noveltyScore = getAverageNoveltyScore()
        let successBoost = currentState.getSuccessBoost()
        let switchingPenalty = currentState.getSwitchingPenalty()

        let rawDopamine = noveltyScore + successBoost - switchingPenalty

        // Clamp to 0-1 range
        let clampedDopamine = max(0.0, min(1.0, rawDopamine))

        return clampedDopamine
    }

    /// Get dopamine level as energy boost factor (0.0 = no boost, 1.0 = maximum boost)
    func getDopamineEnergyBoost() -> Double {
        return calculateCurrentDopamine()
    }
    
    // MARK: - Enhanced Huberman Lab Dynamics
    
    /// Get current dopamine phase (peak, trough, or baseline)
    func getCurrentDopaminePhase() -> DopaminePhase? {
        return enhancedState?.currentPhase
    }
    
    /// Calculate baseline depletion (long-term motivation state)
    func calculateBaselineDepletion() -> Double {
        // Analyze recent success patterns to determine baseline
        let recentRatings = currentState.recentRatings.suffix(10)
        guard !recentRatings.isEmpty else { return 0.0 }
        
        let averageRating = recentRatings.reduce(0, +) / Double(recentRatings.count)
        
        // Lower average ratings indicate baseline depletion
        if averageRating < 2.5 {
            return -0.3  // Significant depletion
        } else if averageRating < 3.5 {
            return -0.15  // Moderate depletion
        } else {
            return 0.0  // Healthy baseline
        }
    }
    
    /// Calculate reward stacking risk (multiple rewards → crash risk)
    func calculateRewardStackingRisk() -> Double {
        // Count recent success events
        let recentSuccesses = currentState.recentRatings.filter { $0 >= 4.0 }
        
        // Multiple high ratings in short time = stacking risk
        if recentSuccesses.count >= 5 {
            return 0.4  // High risk
        } else if recentSuccesses.count >= 3 {
            return 0.2  // Moderate risk
        } else {
            return 0.0  // Low risk
        }
    }
    
    /// Apply metabolic modifiers to dopamine (glucose crashes affect dopamine)
    func applyMetabolicModifiers(glucoseState: GlucoseState? = nil) -> Double {
        // Get current glucose state from meals
        let impactfulMeals = mealTrackingManager.getCurrentlyImpactfulMeals()
        
        // Check for glucose crash scenarios
        var glucoseMultiplier: Double = 1.0
        
        for meal in impactfulMeals {
            let hoursSince = Date().timeIntervalSince(meal.timestamp) / 3600.0
            
            // Glucose crash window: 1-3 hours after processed meals without movement
            if meal.mealQuality <= 2 && !meal.postMealMovement && hoursSince >= 1.0 && hoursSince <= 3.0 {
                glucoseMultiplier = 0.7  // 30% reduction in dopamine
                break
            }
            
            // Optimal metabolic state: healthy meal with movement
            if meal.mealQuality >= 4 && meal.postMealMovement && hoursSince >= 0.5 && hoursSince <= 2.0 {
                glucoseMultiplier = 1.1  // 10% boost
            }
        }
        
        return glucoseMultiplier
    }
    
    /// Apply light exposure bonus to dopamine (morning light boosts baseline)
    func applyLightExposureBonus(lightData: LightExposure? = nil) async -> Double {
        guard let lightData = lightData else {
            // Try to get today's light exposure
            do {
                let today = Calendar.current.startOfDay(for: Date())
                let exposure = try await lightExposureEstimator.estimateLightExposure(for: today)
                return calculateLightBonus(from: exposure)
            } catch {
                return 0.0
            }
        }
        
        return calculateLightBonus(from: lightData)
    }
    
    /// Update enhanced dopamine state with all modifiers
    func updateEnhancedState() async {
        do {
            let baseState = try await dopamineEstimator.estimateCurrentDopamineState(at: Date())
            
            // Apply metabolic modifiers
            let glucoseMultiplier = applyMetabolicModifiers()
            
            // Apply light exposure bonus
            let lightBonus = await applyLightExposureBonus()
            
            // Calculate baseline depletion and reward stacking
            let baselineDepletion = calculateBaselineDepletion()
            let rewardStackingRisk = calculateRewardStackingRisk()
            
            // Create enhanced state with modifiers
            let enhanced = EnhancedDopamineState(
                currentPhase: baseState.currentPhase,
                noveltyExposure: baseState.noveltyExposure,
                successEvents: baseState.successEvents,
                rewardStackingRisk: rewardStackingRisk,
                baselineDepletion: baselineDepletion,
                lastPhaseTransition: baseState.lastPhaseTransition,
                metabolicModifiers: MetabolicModifiers(
                    glucoseMultiplier: glucoseMultiplier,
                    lightExposureBonus: lightBonus,
                    exerciseBonus: baseState.metabolicModifiers.exerciseBonus,
                    lastUpdated: Date()
                )
            )
            
            DispatchQueue.main.async { [weak self] in
                self?.enhancedState = enhanced
                self?.saveEnhancedState()
            }
        } catch {
            AppLogger.error("Failed to update enhanced dopamine state: \(error)", category: .energy)
        }
    }
    
    /// Calculate light bonus from light exposure data
    private func calculateLightBonus(from lightData: LightExposure) -> Double {
        // Morning light (within 2 hours of wake) has maximum effect
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let morningWindowEnd = Calendar.current.date(byAdding: .hour, value: 2, to: wakeTime) ?? Date()
        
        let now = Date()
        let isMorningWindow = now <= morningWindowEnd && now >= wakeTime
        
        if isMorningWindow && lightData.morningLightMinutes >= 20 {
            // Optimal morning light exposure
            return 0.3  // Significant dopamine boost
        } else if isMorningWindow && lightData.morningLightMinutes >= 10 {
            return 0.15  // Moderate boost
        } else if lightData.morningLightMinutes >= 20 {
            return 0.1  // Some boost even if not in window
        } else {
            return 0.0  // No boost
        }
    }
    
    /// Get enhanced dopamine score (uses Huberman Lab dynamics)
    func getEnhancedDopamineScore() -> Double {
        guard let enhanced = enhancedState else {
            // Fallback to legacy calculation
            return calculateCurrentDopamine()
        }
        
        return enhanced.calculateDopamineScore()
    }
    
    // MARK: - Cross-Talk Learning Integration
    
    /// Set adaptive learning engine for cross-talk integration
    func setAdaptiveLearningEngine(_ engine: AdaptiveCrossTalkLearningEngine) {
        self.adaptiveLearningEngine = engine
    }
    
    /// Get dopamine state for cross-talk calculations (with learned weights)
    func getDopamineForCrossTalk() -> Double {
        let baseScore = getEnhancedDopamineScore()
        
        // Apply learned cross-talk weights if available
        if let weights = adaptiveLearningEngine?.getCurrentWeights() {
            // Light-dopamine cross-talk weight affects dopamine contribution
            return baseScore * (0.8 + weights.lightDopamineWeight * 0.2)
        }
        
        return baseScore
    }
    
    /// Record dopamine state for learning feedback
    func recordForLearning(at time: Date, actualEnergy: Double?) {
        guard let actualEnergy = actualEnergy else { return }
        
        // This would be called by the learning system to track dopamine predictions
        // vs actual energy outcomes
        AppLogger.debug(
            "📊 Dopamine learning: score=\(String(format: "%.2f", getEnhancedDopamineScore())), " +
            "actual=\(String(format: "%.2f", actualEnergy))",
            category: .energy
        )
    }

    // MARK: - Private Helper Methods

    private func getCurrentNoveltyScore(_ focusBlock: FocusBlock) -> Double {
        return currentState.getEnhancedNoveltyScore(
            for: focusBlock.type.rawValue,
            taskName: focusBlock.taskName,
            projectName: focusBlock.projectName,
            userNoveltyRating: focusBlock.userNoveltyRating
        )
    }

    private func getAverageNoveltyScore() -> Double {
        // Calculate novelty for recent activity types
        let recentActivities = Array(currentState.lastActivityTimes.keys.prefix(3))

        if recentActivities.isEmpty {
            return 0.5 // Neutral novelty when no recent activities
        }

        let noveltyScores = recentActivities.map { activityId in
            currentState.getNoveltyScore(for: activityId)
        }

        return noveltyScores.reduce(0, +) / Double(noveltyScores.count)
    }

    private func saveState() {
        if let encoded = try? JSONEncoder().encode(currentState) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    private func loadState() {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let decoded = try? JSONDecoder().decode(DopamineState.self, from: data) else {
            return
        }
        currentState = decoded
        
        // Load enhanced state if available
        if let enhancedData = UserDefaults.standard.data(forKey: enhancedStateKey),
           let enhanced = try? JSONDecoder().decode(EnhancedDopamineState.self, from: enhancedData) {
            enhancedState = enhanced
        }
    }
    
    private func saveEnhancedState() {
        guard let enhanced = enhancedState,
              let encoded = try? JSONEncoder().encode(enhanced) else {
            return
        }
        UserDefaults.standard.set(encoded, forKey: enhancedStateKey)
    }
}

// MARK: - Glucose State Helper

/// Glucose state for metabolic-dopamine cross-talk
struct GlucoseState {
    let currentLevel: Double  // 0-1 normalized
    let isCrashing: Bool
    let isOptimal: Bool
    let hoursSinceMeal: Double
}