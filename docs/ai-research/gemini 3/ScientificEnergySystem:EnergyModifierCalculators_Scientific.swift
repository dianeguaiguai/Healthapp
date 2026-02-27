//
//  ScientificEnergySystem:EnergyModifierCalculators_Scientific.swift
//  
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Pillar 2 Helpers: Modifiers
class EnergyModifierCalculatorsScientific {
    
    // --- CAFFEINE: THE SHIELD ---
    static func calculateAdenosineBlockade(context: EnergyCalculationContext) -> Double {
        let logs = context.temporaryData?.coffeeLogs ?? CoffeeManager.shared.coffeeLogs
        let targetTime = context.targetTime
        var totalBlockade = 0.0
        
        for log in logs {
            let hoursSince = targetTime.timeIntervalSince(log.timestamp) / 3600.0
            guard hoursSince > 0 else { continue }
            
            // Pharmacokinetics: 45m Peak, 5h Half-life
            let absorption = min(1.0, hoursSince / 0.75)
            let elimination = pow(0.5, hoursSince / 5.0)
            
            // Standard dose blocks ~30% receptors
            totalBlockade += (0.30 * absorption * elimination)
        }
        
        return min(0.80, totalBlockade) // Max 80% blockade
    }
    
    // --- METABOLISM: THE FUEL & TAX ---
    static func calculateMetabolicState(context: EnergyCalculationContext) -> (fuel: Double, tax: Double) {
        let meals = context.temporaryData?.meals ?? MealTrackingManager.shared.todaysMeals
        let targetTime = context.targetTime
        
        guard let lastMeal = meals.filter({ $0.timestamp <= targetTime }).max(by: { $0.timestamp < $1.timestamp }) else {
            return (0.85, 0.0) // Fasted state
        }
        
        let hoursSince = targetTime.timeIntervalSince(lastMeal.timestamp) / 3600.0
        
        // 1. Fuel Status (Capacity)
        var fuel = 1.0
        if hoursSince > 6.0 { fuel = 0.85 } // Hungry
        if hoursSince > 10.0 { fuel = 0.70 } // Depleted
        
        // 2. Digestion Tax (The Dip)
        var tax = 0.0
        if hoursSince < 2.0 {
            let intensity = (lastMeal.estimatedSize == .large) ? 0.25 : 0.15
            // Triangle wave peak at 1h
            let peakCurve = 1.0 - abs(hoursSince - 1.0)
            if peakCurve > 0 {
                tax = intensity * peakCurve
                if lastMeal.postMealMovement { tax *= 0.5 } // Walking halves the dip
            }
        }
        
        return (fuel, tax)
    }
    
    // --- HYDRATION: THE EFFICIENCY ---
    static func calculateHydrationEfficiency(context: EnergyCalculationContext) -> Double {
        let logs = context.temporaryData?.hydrationLogs ?? HydrationManager.shared.getHydrationLogs(for: context.targetTime)
        
        // Simple rolling 4h window check
        let windowStart = context.targetTime.addingTimeInterval(-4 * 3600)
        let volume = logs.filter { $0.timestamp >= windowStart && $0.timestamp <= context.targetTime }
                         .reduce(0) { $0 + $1.amount }
                         
        // Target 1000ml per 4 hours
        let status = min(1.0, Double(volume) / 1000.0)
        
        // Map 0-1 status to 0.85-1.0 efficiency
        return 0.85 + (0.15 * status)
    }
}
