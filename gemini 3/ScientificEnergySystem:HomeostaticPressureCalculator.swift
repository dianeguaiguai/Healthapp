//
//  ScientificEnergySystem:HomeostaticPressureCalculator.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Pillar 2: Homeostatic Pressure
/// Calculates Process S (Sleep Pressure) based on the Borbély Two-Process Model.
class HomeostaticPressureCalculator {
    
    /// Calculate raw sleep pressure (0.0 to ~1.0)
    /// - Parameters:
    ///   - hoursAwake: Time continuously awake
    ///   - sleepDebt: Chronic sleep debt in hours
    static func calculatePressure(hoursAwake: Double, sleepDebt: Double) -> Double {
        // 1. Acute Accumulation (Exponential Saturation)
        // Rate 0.055 fits biological data (asymptote ~18h)
        let rateConstant = 0.055
        let acutePressure = 1.0 - exp(-rateConstant * max(0, hoursAwake))
        
        // 2. Chronic Multiplier
        // Sleep debt upregulates adenosine receptors
        let debtFactor = 1.0 + (max(0, sleepDebt) * 0.05)
        
        return acutePressure * debtFactor
    }
}
