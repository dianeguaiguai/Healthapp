//
//  ScientificEnergySystem:DopamineManager.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Pillar 3: The Spark
/// Manages the neuromodulatory "Motivation Multiplier"
class DopamineManager {
    static let shared = DopamineManager()
    
    /// Calculate the Dopamine Multiplier (1.0 = Baseline)
    func calculateMultiplier(context: EnergyCalculationContext) -> Double {
        var multiplier = 1.0
        let targetTime = context.targetTime
        
        // 1. Exercise (Runner's High - 2h window)
        // Checks temporary data (Onboarding) or real data (Current/Future)
        let sessions = context.temporaryData?.exerciseSessions ?? ExerciseTrackingManager.shared.getAllSessions()
        
        if let lastExercise = sessions.filter({ $0.startDate < targetTime }).max(by: { $0.startDate < $1.startDate }) {
            let hoursSince = targetTime.timeIntervalSince(lastExercise.endDate ?? lastExercise.startDate) / 3600.0
            if hoursSince < 2.0 {
                // Peak dopamine boost (+20%) decaying over 2 hours
                multiplier += 0.20 * (1.0 - (hoursSince / 2.0))
            }
        }
        
        // 2. Winner Effect (Focus Block Completion - 30m window)
        // (Placeholder: Hook into FocusBlockManager if available in context)
        // multiplier += 0.10
        
        // 3. Caffeine Neural Drive (Distinct from Adenosine Blocking)
        // Caffeine upregulates D2 receptors for ~4 hours
        let coffeeLogs = context.temporaryData?.coffeeLogs ?? CoffeeManager.shared.coffeeLogs
        if let lastCoffee = coffeeLogs.filter({ $0.timestamp < targetTime }).max(by: { $0.timestamp < $1.timestamp }) {
            if targetTime.timeIntervalSince(lastCoffee.timestamp) < 4 * 3600 {
                multiplier += 0.05 // 5% Neural Drive
            }
        }
        
        return multiplier
    }
}
