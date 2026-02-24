//
//  EnergyScoringEngine+Scientific.swift
//  CircadianOptimizerApp
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Scientific Engine Integration
extension EnergyScoringEngine {
    
    /// The V3 Calculation Method (Replaces logic inside calculateEnergyScoreWithModifiers)
    /// Call this from your main `calculateEnergyScoreWithModifiers` method.
    /// 
    /// This implements the scientific interference model:
    /// - Clock (TCM base + light amplification)
    /// - Battery (Sleep pressure - caffeine blockade) * metabolic efficiency
    /// - Spark (Dopamine multiplier)
    func calculateScientificScore(context: EnergyCalculationContext) -> EnergyScoreWithModifiers {
        
        // 1. Get Base
        let hour = Calendar.current.component(.hour, from: context.targetTime)
        let tcmBase = getTCMEnergyScore(for: hour)
        
        #if DEBUG
        AppLogger.info("🔬 [SCIENTIFIC] ========== CALCULATION START (Hour \(hour)) ==========", category: .energy)
        AppLogger.info("🔬 [SCIENTIFIC] Target Time: \(DateFormatterCache.shortTime.string(from: context.targetTime))", category: .energy)
        AppLogger.info("🔬 [SCIENTIFIC] Mode: \(context.mode)", category: .energy)
        AppLogger.info("🔬 [SCIENTIFIC] 📊 INPUT: TCM Base = \(String(format: "%.2f", tcmBase))", category: .energy)
        #endif
        
        // 2. Get Learned Weights (if available)
        // Try to get from AdaptiveCrossTalkLearningEngine if integrated
        let weights: CrossTalkWeights
        // Note: EnergyScoringEngine doesn't currently have adaptiveLearningEngine property
        // For now, use default weights. Can be enhanced later to inject the learning engine
        weights = CrossTalkWeights()
        
        // 3. Run Science Logic
        let (scientificScore, breakdown) = EnergyScientificLogic.calculate(
            tcmBase: tcmBase,
            context: context,
            weights: weights
        )
        
        // 4. Backward Compatibility Mapping
        // We map the new scientific factors into the old "Modifier" buckets
        // so your UI charts (which expect +0.5 Coffee, -0.2 Meal) still render something useful.
        
        // Map "Pressure Blocked" to "Coffee Modifier"
        // Coffee's effect is the blockade of sleep pressure
        let rawPressure = breakdown.sleepPressure / max(0.01, 1.0 - breakdown.caffeineBlockade)
        let coffeeBonus = (rawPressure * breakdown.caffeineBlockade) * 3.0
        
        // Map "Digestion Tax" to "Meal Modifier"
        let metabolicPenalty = (breakdown.metabolicEfficiency < 1.0) ? 
            (1.0 - breakdown.metabolicEfficiency) * 0.3 : 0.0
        
        // Map "Dopamine Boost" to "Exercise Modifier"
        let exerciseBonus = (breakdown.neuralMultiplier - 1.0) * 3.0
        
        let modifiers = ModifierBreakdown(
            metabolic: EnergyMetabolicModifiers(
                meal: -metabolicPenalty,
                postMealMovement: 0, // Already factored into metabolic efficiency
                hydration: (breakdown.metabolicEfficiency - 1.0) * 0.2 // Hydration component
            ),
            neural: NeuralModifiers(
                coffee: coffeeBonus,
                exercise: exerciseBonus
            ),
            timeDecay: TimeDecayFactors() // Not needed, decay is implicit in scientific math
        )
        
        let result = EnergyScoreWithModifiers(
            score: scientificScore,
            tcmBase: tcmBase,
            modifiers: modifiers,
            confidence: 1.0,
            metadata: EnergyCalculationMetadata(
                calculationMethod: "Scientific-3-Pillar",
                processingTimeMs: 0
            ),
            pillarBreakdown: breakdown
        )
        
        #if DEBUG
        AppLogger.info("🔬 [SCIENTIFIC] ✅ OUTPUT: Final Score = \(String(format: "%.2f", scientificScore)) (\(Int((scientificScore/6.0)*100))%)", category: .energy)
        AppLogger.info("🔬 [SCIENTIFIC] 📊 BREAKDOWN: Drive=\(String(format: "%.2f", breakdown.circadianDrive)), Pressure=\(String(format: "%.3f", breakdown.sleepPressure)), Fuel=\(String(format: "%.3f", breakdown.metabolicEfficiency)), Dopamine=\(String(format: "%.3f", breakdown.neuralMultiplier))", category: .energy)
        AppLogger.info("🔬 [SCIENTIFIC] ========== CALCULATION COMPLETE ==========", category: .energy)
        #endif
        
        return result
    }
}

