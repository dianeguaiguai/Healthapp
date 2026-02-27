//
//  ScientificEnergySystem:EnergyScoringEngine_ScientificExtension.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Scientific Engine Integration
extension EnergyScoringEngine {
    
    /// The V3 Calculation Method (Replaces logic inside calculateEnergyScoreWithModifiers)
    /// Call this from your main `calculateEnergyScoreWithModifiers` method.
    func calculateScientificScore(context: EnergyCalculationContext) -> EnergyScoreWithModifiers {
        
        // 1. Get Base
        let hour = Calendar.current.component(.hour, from: context.targetTime)
        let tcmBase = getTCMEnergyScore(for: hour)
        
        // 2. Get Learned Weights (if available)
        // Assumes you have integrated AdaptiveCrossTalkLearningEngine into EnergyScoringEngine
        // If not, it falls back to defaults.
        // let weights = self.adaptiveLearningEngine.getCurrentWeights()
        let weights = CrossTalkWeights() // Placeholder if not yet integrated
        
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
        let rawPressure = breakdown.sleepPressure / (1.0 - max(0.01, breakdown.caffeineBlockade))
        let coffeeBonus = (rawPressure * breakdown.caffeineBlockade) * 3.0
        
        // Map "Digestion Tax" to "Meal Modifier"
        let metabolicPenalty = (breakdown.metabolicEfficiency < 1.0) ? -0.3 : 0.0
        
        let modifiers = ModifierBreakdown(
            metabolic: EnergyMetabolicModifiers(
                meal: metabolicPenalty,
                postMealMovement: 0,
                hydration: 0
            ),
            neural: NeuralModifiers(
                coffee: coffeeBonus,
                exercise: (breakdown.neuralMultiplier - 1.0) * 3.0
            ),
            timeDecay: TimeDecayFactors() // Not needed, decay is implicit in scientific math
        )
        
        var result = EnergyScoreWithModifiers(
            score: scientificScore,
            tcmBase: tcmBase,
            modifiers: modifiers,
            confidence: 1.0,
            metadata: EnergyCalculationMetadata(calculationMethod: "Scientific-3-Pillar", processingTimeMs: 0)
        )
        
        return result
    }
}
