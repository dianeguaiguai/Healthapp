//
//  ScientificEnergySystem:EnergyCalculationModels_Scientific.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - 3-Pillar Breakdown
struct PillarBreakdown: Codable {
    let circadianDrive: Double // 0-6
    let metabolicEfficiency: Double // 0.0-1.0
    let neuralMultiplier: Double // 0.8-1.3
    let sleepPressure: Double // 0.0-1.0
    let caffeineBlockade: Double // 0.0-0.8
}

// Extension to your existing Result struct
extension EnergyScoreWithModifiers {
    // Add optional container for the new data
    // We use a private property wrapper pattern if we can't edit the original struct,
    // or you can just add this property to your original EnergyCalculationModels.swift
    // var pillarBreakdown: PillarBreakdown?
}
