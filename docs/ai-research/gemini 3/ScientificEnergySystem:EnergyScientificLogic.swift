//
//  ScientificEnergySystem:EnergyScientificLogic.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - The Scientific Energy Logic
/// Encapsulates the "Interference Model" math.
/// Pure logic, no side effects.
class EnergyScientificLogic {
    
    static func calculate(
        tcmBase: Double,
        context: EnergyCalculationContext,
        weights: CrossTalkWeights? = nil // Adaptive Learning Weights
    ) -> (score: Double, breakdown: PillarBreakdown) {
        
        let w = weights ?? CrossTalkWeights()
        
        // --- 1. PILLAR 1: CLOCK (Timing) ---
        var drive = tcmBase
        
        // Light Amplification (Morning light sharpens the curve)
        let light = context.temporaryData?.lightExposure ?? LightExposureInsightsManager.shared.getRecentExposure()
        let hour = Calendar.current.component(.hour, from: context.targetTime)
        
        if let light = light, light.morningLightMinutes > 10, hour >= 6 && hour <= 10 {
            drive *= 1.15 // 15% Amplitude Boost
        }
        
        // --- 2. PILLAR 2: BATTERY (Capacity) ---
        // A. Pressure
        let wakeTime = context.temporaryData != nil ? UserPreferencesManager.shared.wakeTime : HealthKitManager.shared.getEffectiveWakeTime()
        let hoursAwake = context.targetTime.timeIntervalSince(wakeTime) / 3600.0
        let sleepDebt = context.temporaryData != nil ? 0 : HealthKitManager.shared.sleepDebtHours
        
        let rawPressure = HomeostaticPressureCalculator.calculatePressure(hoursAwake: max(0, hoursAwake), sleepDebt: sleepDebt)
        
        // B. Blockade
        let blockade = EnergyModifierCalculatorsScientific.calculateAdenosineBlockade(context: context)
        
        // C. Net Pressure (Interference)
        let netPressure = rawPressure * (1.0 - blockade)
        
        // D. Metabolic Factors
        let (baseFuel, tax) = EnergyModifierCalculatorsScientific.calculateMetabolicState(context: context)
        let hydration = EnergyModifierCalculatorsScientific.calculateHydrationEfficiency(context: context)
        
        // Apply Adaptive Weights to Metabolism
        var fuel = baseFuel
        if w.metabolicNeuralWeight > 1.0 && baseFuel < 1.0 {
             // "Hangry" Factor: Low fuel hurts more if sensitive
             fuel = 1.0 - ((1.0 - baseFuel) * w.metabolicNeuralWeight)
        }
        
        var adjustedTax = tax
        if w.circadianMetabolicWeight > 1.0 {
            adjustedTax *= w.circadianMetabolicWeight
        }
        
        // --- 3. PILLAR 3: SPARK (Motivation) ---
        var dopamine = DopamineManager.shared.calculateMultiplier(context: context)
        
        // Apply Adaptive Weights to Dopamine
        if w.lightDopamineWeight > 1.0 {
            let boost = dopamine - 1.0
            dopamine = 1.0 + (boost * w.lightDopamineWeight)
        }
        
        // --- 4. THE EQUATION ---
        // Scale Pressure to Score impact (1.0 Pressure ~= -3.0 Score)
        var physicalEnergy = drive - (netPressure * 3.0)
        
        // Apply Metabolic Constraints
        physicalEnergy = (physicalEnergy * fuel) - adjustedTax
        physicalEnergy *= hydration
        
        // Apply Spark
        let finalScore = physicalEnergy * dopamine
        
        let breakdown = PillarBreakdown(
            circadianDrive: drive,
            metabolicEfficiency: fuel * hydration,
            neuralMultiplier: dopamine,
            sleepPressure: netPressure,
            caffeineBlockade: blockade
        )
        
        return (max(0.5, min(6.0, finalScore)), breakdown)
    }
}
