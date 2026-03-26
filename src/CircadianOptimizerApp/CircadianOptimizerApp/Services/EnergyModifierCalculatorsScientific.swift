//
//  EnergyModifierCalculatorsScientific.swift
//  CircadianOptimizerApp
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Pillar 2 Helpers: Modifiers
class EnergyModifierCalculatorsScientific {
    
    // --- CAFFEINE: THE SHIELD ---
    /// Calculates adenosine receptor blockade from caffeine
    /// Returns 0.0-0.8 (max 80% blockade)
    static func calculateAdenosineBlockade(context: EnergyCalculationContext) -> Double {
        // ✅ FIX: Use the same merged/deduplicated coffee logs as HomeView FAB
        // This ensures consistency between scientific calculation and UI display
        let logs: [CoffeeLog]
        if let temporaryData = context.temporaryData, let tempLogs = temporaryData.coffeeLogs {
            logs = tempLogs
        } else {
            // Merge CloudKit + manager coffee logs (same logic as HealthDataAdapter.extractCoffeeData)
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: context.targetTime)
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getHealthActions(for: today)
            let coffeeActions = cloudKitActions.filter { $0.type == .coffee }
            
            // ✅ DEBUG: Log what getHealthActions returned (only if verbose logging enabled)
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC] getHealthActions returned \(coffeeActions.count) coffee action(s):", category: .energy)
                for (index, action) in coffeeActions.enumerated() {
                    AppLogger.info("🔬 [SCIENTIFIC]   - CloudKit Coffee \(index + 1): \(DateFormatterCache.shortTime.string(from: action.timestamp))", category: .energy)
                }
            }
            #endif
            
            // Get manager coffee logs
            let managerLogs = CoffeeManager.shared.getCoffeeLogs(for: today)
            
            // ✅ DEBUG: Log what CoffeeManager returned (only if verbose logging enabled)
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC] CoffeeManager returned \(managerLogs.count) coffee log(s):", category: .energy)
                for (index, log) in managerLogs.enumerated() {
                    AppLogger.info("🔬 [SCIENTIFIC]   - Manager Coffee \(index + 1): \(DateFormatterCache.shortTime.string(from: log.timestamp))", category: .energy)
                }
            }
            #endif
            
            // Merge and deduplicate (same logic as HealthDataAdapter.extractCoffeeData)
            var mergedLogs: [CoffeeLog] = []
            
            // Add CloudKit coffees (convert to CoffeeLog)
            for action in coffeeActions {
                mergedLogs.append(CoffeeLog(timestamp: action.timestamp))
            }
            
            // Add manager coffees that don't exist in CloudKit (within 1 minute tolerance)
            for log in managerLogs {
                let logExistsInCloudKit = coffeeActions.contains { cloudKitAction in
                    abs(cloudKitAction.timestamp.timeIntervalSince(log.timestamp)) < 60.0
                }
                if !logExistsInCloudKit {
                    mergedLogs.append(log)
                    #if DEBUG
                    if EnergyLogConfig.shared.logFullInputData {
                        AppLogger.info("🔬 [SCIENTIFIC]   - Added manager coffee (not in CloudKit): \(DateFormatterCache.shortTime.string(from: log.timestamp))", category: .energy)
                    }
                    #endif
                } else {
                    #if DEBUG
                    if EnergyLogConfig.shared.logFullInputData {
                        AppLogger.info("🔬 [SCIENTIFIC]   - Skipped manager coffee (exists in CloudKit): \(DateFormatterCache.shortTime.string(from: log.timestamp))", category: .energy)
                    }
                    #endif
                }
            }
            
            // ✅ DEBUG: Log final merged result (only if verbose logging enabled)
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC] Final merged coffee logs: \(mergedLogs.count) total", category: .energy)
                for (index, log) in mergedLogs.enumerated() {
                    AppLogger.info("🔬 [SCIENTIFIC]   - Merged Coffee \(index + 1): \(DateFormatterCache.shortTime.string(from: log.timestamp))", category: .energy)
                }
            }
            #endif
            
            logs = mergedLogs
        }
        
        let targetTime = context.targetTime

        // Michaelis-Menten constants (calibrated to PET scan adenosine receptor occupancy data)
        // Source: ~450 mg caffeine occupies ~50% of A1 receptors (PubMed PET data)
        // K_m = 300 mg → 100 mg (1 cup) ≈ 20% blockade; 450 mg (4-5 cups) ≈ 48% blockade
        let caffeinePerCup = 100.0  // mg per standard cup
        let bMax           = 0.80   // maximum receptor occupancy (80%)
        let km             = 300.0  // half-saturation constant (mg)

        // ✅ FIX: Filter logs that could affect target time (within 10 hours)
        // This handles cross-day scenarios (e.g., coffee at 23:39 affecting hour 0)
        let coffeeEffectWindow: Double = 10.0
        let windowStart = targetTime.addingTimeInterval(-coffeeEffectWindow * 3600)

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            let relevantLogs = logs.filter { $0.timestamp <= targetTime && $0.timestamp >= windowStart }
            AppLogger.info("🔬 [SCIENTIFIC] ☕ CAFFEINE INPUT: \(relevantLogs.count) coffee log(s) affecting target time (within \(Int(coffeeEffectWindow))h window)", category: .energy)
            for (index, log) in relevantLogs.enumerated() {
                let hoursSince = targetTime.timeIntervalSince(log.timestamp) / 3600.0
                AppLogger.info("🔬 [SCIENTIFIC]   - Coffee \(index + 1): \(String(format: "%.2f", hoursSince))h ago (logged at \(DateFormatterCache.shortTime.string(from: log.timestamp)))", category: .energy)
            }
        }
        #endif

        // Sum active caffeine concentration across all cups (pharmacokinetics per cup)
        var totalCaffeineMg = 0.0
        for log in logs {
            guard log.timestamp <= targetTime && log.timestamp >= windowStart else { continue }
            let hoursSince = targetTime.timeIntervalSince(log.timestamp) / 3600.0
            guard hoursSince > 0 else { continue }

            let absorption  = min(1.0, hoursSince / 0.75) // ramp to peak at 45 min
            let elimination = pow(0.5, hoursSince / 5.0)  // 5-hour half-life
            totalCaffeineMg += caffeinePerCup * absorption * elimination
        }

        // Michaelis-Menten saturation — naturally prevents over-estimation from multiple cups.
        // Unlike linear summation, doubling cups does not double blockade.
        return (bMax * totalCaffeineMg) / (km + totalCaffeineMg)
    }
    
    // --- METABOLISM: THE FUEL & TAX ---
    /// Calculates metabolic fuel availability and digestion tax
    /// Returns (fuel: 0.7-1.05, tax: 0.0-0.25)
    static func calculateMetabolicState(context: EnergyCalculationContext) -> (fuel: Double, tax: Double) {
        let meals: [EnhancedMealEntry]
        if let tempMeals = context.temporaryData?.meals {
            meals = tempMeals
        } else {
            // ✅ FIX: Use MealTrackingManager for immediate optimistic updates (includes auto-logged meals)
            // MealDataService.cachedMeals is updated asynchronously and may miss recent auto-logged meals
            // This handles cross-day scenarios (e.g., meal at 23:00 affecting hour 0)
            meals = MealTrackingManager.shared.todaysMeals
        }
        
        let targetTime = context.targetTime
        
        // ✅ FIX: Filter meals that could affect target time
        // For fuel: within 10 hours (affects fuel availability)
        // For tax: within 2 hours (affects digestion tax)
        // This handles cross-day scenarios (e.g., meal at 23:00 affecting hour 0)
        let fuelWindow: Double = 10.0 // Fuel affected by meals within 10 hours
        let windowStart = targetTime.addingTimeInterval(-fuelWindow * 3600)
        
        let relevantMeals = meals.filter { meal in
            meal.timestamp <= targetTime && meal.timestamp >= windowStart
        }
        
        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC] 🍽️ METABOLIC INPUT: \(relevantMeals.count) meal(s) affecting target time (within \(Int(fuelWindow))h window)", category: .energy)
        }
        #endif
        
        guard let lastMeal = relevantMeals.max(by: { $0.timestamp < $1.timestamp }) else {
            // No meals logged — assume average nutritional state, not near-optimal.
            // Unknown nutrition ≠ great nutrition. 10% uncertainty penalty is mild
            // but creates visible differentiation when user logs a good meal.
            // Gailliot et al. 2007: glucose depletion → 15-25% cognitive decline.
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC]   - No meals found → Average assumption (fuel=0.90, tax=0.0)", category: .energy)
            }
            #endif
            return (0.90, 0.0)
        }
        
        let hoursSince = targetTime.timeIntervalSince(lastMeal.timestamp) / 3600.0
        
        // Convert meal quality to MealQualityLevel (used in multiple places)
        let qualityLevel = MealQualityLevel(rawValue: lastMeal.mealQuality) ?? .minimallyProcessed
        
        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC]   - Last meal: \(String(format: "%.1f", hoursSince))h ago", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]     quality=\(qualityLevel), size=\(lastMeal.estimatedSize.rawValue), postMealMovement=\(lastMeal.postMealMovement)", category: .energy)
        }
        #endif
        
        // 1. Fuel Status (Capacity) - based on time since last meal
        // ✅ CALIBRATION FIX: Reduced penalties. Old values (0.70/0.85) were too harsh.
        // Most people eat regularly; a logged meal >6h ago shouldn't tank the score.
        var fuel = 1.0
        if hoursSince > 10.0 {
            fuel = 0.80 // Extended fasting — hepatic glycogen depleted, ~20% fuel reduction
        } else if hoursSince > 6.0 {
            fuel = 0.88 // Getting hungry — postprandial glucose exhausted, mild reduction
        }

        if lastMeal.macroFocus != nil {
            // --- New 3-input model: fuel from isProcessed only ---
            fuel *= lastMeal.isProcessed ? 0.9 : 1.0
        } else {
            // --- Legacy quality-based fuel ---
            // High quality meals provide better sustained fuel
            // ✅ INCREASED: Based on scientific research, whole foods provide 10-15% better glucose stability
            let qualityMultiplier: Double
            switch qualityLevel {
            case .nutrientDense, .wholeFoods:
                qualityMultiplier = 1.10 // 10% better fuel (increased from 1.05)
            case .minimallyProcessed:
                qualityMultiplier = 1.0
            case .processed:
                qualityMultiplier = 0.95
            case .ultraProcessed:
                qualityMultiplier = 0.82 // 18% less efficient fuel — high GI spike + crash
            }
            fuel *= qualityMultiplier
        }
        fuel = min(1.05, fuel) // Allow small bonus for optimal nutrition (whole foods + good timing)

        // 2. Digestion Tax (The Dip)
        var tax = 0.0
        if let macroFocus = lastMeal.macroFocus {
            // --- New 3-input model: triangle wave per spec ---
            let baseTax: Double
            switch lastMeal.estimatedSize {
            case .small:  baseTax = 0.10
            case .medium: baseTax = 0.15
            case .large:  baseTax = 0.25
            }
            let peakTax    = baseTax * macroFocus.intensityMultiplier * (lastMeal.isProcessed ? 1.3 : 1.0)
            let peakTime   = lastMeal.isProcessed ? 1.5 : 1.0
            let windowEnd  = lastMeal.isProcessed ? 3.0 : 2.0
            if hoursSince >= 0 && hoursSince < windowEnd {
                let taxIntensity = min(
                    hoursSince / peakTime,
                    (windowEnd - hoursSince) / (windowEnd - peakTime)
                )
                tax = peakTax * max(0, taxIntensity)
            }
        } else {
            // --- Legacy quality-based tax: occurs 0-2 hours after meal ---
            if hoursSince < 2.0 {
                let intensity: Double
                switch lastMeal.estimatedSize {
                case .small:  intensity = 0.10
                case .medium: intensity = 0.15
                case .large:  intensity = 0.25
                }

                // Triangle wave peak at 1h
                let peakCurve = 1.0 - abs(hoursSince - 1.0)
                if peakCurve > 0 {
                    tax = intensity * peakCurve

                    // Meal quality affects tax (better quality = less tax)
                    let qualityReduction: Double
                    switch qualityLevel {
                    case .nutrientDense, .wholeFoods:
                        qualityReduction = 0.7  // 30% reduction
                    case .minimallyProcessed:
                        qualityReduction = 0.85 // 15% reduction
                    case .processed:
                        qualityReduction = 0.95 // 5% reduction
                    case .ultraProcessed:
                        qualityReduction = 1.0  // No reduction
                    }
                    tax *= qualityReduction

                    // Post-meal movement reduces the dip significantly
                    // ✅ INCREASED: Research shows 15-30% glucose reduction, translating to 60% tax reduction
                    if lastMeal.postMealMovement {
                        tax *= 0.4 // 60% reduction (increased from 0.5 = 50% reduction)
                    }
                }
            }
        }

        // 3. Focus Block Energy Cost (Glucose Depletion)
        // Active focus blocks consume glucose in the prefrontal cortex
        // Research shows 15-25% increased brain glucose consumption during sustained attention
        let focusBlockCost = calculateFocusBlockEnergyCost(context: context)
        tax += focusBlockCost

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            if focusBlockCost > 0 {
                AppLogger.info("🔬 [SCIENTIFIC]   - Focus Block Energy Cost: +\(String(format: "%.3f", focusBlockCost))", category: .energy)
            }
            AppLogger.info("🔬 [SCIENTIFIC]   - Total Tax (digestion + focus): \(String(format: "%.3f", tax))", category: .energy)
        }
        #endif

        return (fuel, tax)
    }

    // --- FOCUS BLOCKS: THE COGNITIVE LOAD ---
    /// Calculates energy cost of active focus blocks
    /// Returns additional tax (0.0-0.25) based on glucose depletion during sustained attention
    static func calculateFocusBlockEnergyCost(context: EnergyCalculationContext) -> Double {
        let targetTime = context.targetTime
        
        // ✅ FIX: Check temporary data first (for optimization scenarios)
        if let temporaryData = context.temporaryData,
           let tempFocusBlocks = temporaryData.focusBlocks {
            // Check if there's an active (not completed) focus block at target time
            if let activeBlock = tempFocusBlocks.first(where: { block in
                // Block is active if target time is within its duration
                let isActive = targetTime >= block.startTime && targetTime <= block.actualEndTime
                // Block is NOT completed yet (or completed after target time)
                let isNotCompleted = !block.isCompleted || (block.completedAt != nil && targetTime < block.completedAt!)
                return isActive && isNotCompleted
            }) {
                // Calculate energy cost for active temporary block
                let baseCost: Double
                switch activeBlock.type {
                case .deepWork: baseCost = 0.25
                case .learning: baseCost = 0.22
                case .creative: baseCost = 0.18
                case .meeting: baseCost = 0.15
                case .admin: baseCost = 0.10
                case .exercise: baseCost = 0.08
                case .recovery: baseCost = 0.0
                }
                
                // Time-based scaling (more cost as block progresses)
                let timeInBlock = targetTime.timeIntervalSince(activeBlock.startTime)
                let progress = min(1.0, timeInBlock / activeBlock.duration)
                let scaledCost = baseCost * (0.5 + 0.5 * progress) // 50-100% of base cost
                
                #if DEBUG
                if EnergyLogConfig.shared.logFullInputData {
                    AppLogger.info("🔬 [SCIENTIFIC] 🧠 TEMP FOCUS BLOCK COST: \(activeBlock.type.rawValue), Cost=\(String(format: "%.3f", scaledCost))", category: .energy)
                }
                #endif
                
                return scaledCost
            }
        }
        
        // Fallback to manager blocks (for real-time calculations)
        guard let focusBlockManager = DopamineMultiplierCalculator.shared.focusBlockManager else {
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC] 🧠 No FocusBlockManager available for energy cost calculation", category: .energy)
            }
            #endif
            return 0.0
        }

        // Check if there's an active focus block at target time
        guard let activeBlock = focusBlockManager.focusBlocks.first(where: { block in
            // Block is active if target time is within its duration
            targetTime >= block.startTime && targetTime <= block.actualEndTime
        }) else {
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC] 🧠 No active focus block at target time", category: .energy)
            }
            #endif
            return 0.0
        }

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC] 🧠 FOCUS BLOCK COST INPUT: Active block found", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Block: \(activeBlock.title) (\(activeBlock.type.rawValue))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Duration: \(Int(activeBlock.duration / 60))min", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Time in block: \(Int(targetTime.timeIntervalSince(activeBlock.startTime) / 60))min", category: .energy)
        }
        #endif

        // Calculate base cognitive load based on activity type
        let baseCost: Double
        switch activeBlock.type {
        case .deepWork:
            baseCost = 0.25 // Highest cognitive load (sustained System 2 thinking)
        case .learning:
            baseCost = 0.22 // High memory encoding cost
        case .creative:
            baseCost = 0.18 // High cognitive but flow-accessible
        case .meeting:
            baseCost = 0.15 // Social cognitive load
        case .admin:
            baseCost = 0.10 // Moderate cognitive load
        case .exercise:
            baseCost = 0.08 // Physical more than cognitive
        case .recovery:
            baseCost = 0.0  // Restorative, no cost
        }

        // Time-based fatigue: Cost increases with duration in block
        let minutesInBlock = targetTime.timeIntervalSince(activeBlock.startTime) / 60.0
        let fatigueMultiplier: Double

        if minutesInBlock <= 30 {
            fatigueMultiplier = 1.0 // No fatigue yet
        } else if minutesInBlock <= 60 {
            fatigueMultiplier = 1.2 // 20% increase after 30min
        } else if minutesInBlock <= 90 {
            fatigueMultiplier = 1.4 // 40% increase after 60min
        } else {
            fatigueMultiplier = 1.6 // 60% increase after 90min
        }

        // Check if user selected this activity as high-energy in onboarding
        // This increases the cost for activities the user finds particularly demanding
        let personalizedMultiplier: Double
        let activityId: String
        switch activeBlock.type {
        case .deepWork: activityId = "deepWork"
        case .creative: activityId = "creative"
        case .learning: activityId = "learning"
        case .meeting: activityId = "meeting"
        case .admin: activityId = "admin"
        case .exercise: activityId = "exercise"
        case .recovery: activityId = "recovery"
        }

        if UserPreferencesManager.shared.highEnergyActivities.contains(activityId) {
            personalizedMultiplier = 1.3 // 30% higher cost for user's high-energy activities
        } else {
            personalizedMultiplier = 1.0
        }

        let finalCost = baseCost * fatigueMultiplier * personalizedMultiplier

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC]   - Base cost: \(String(format: "%.3f", baseCost))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Fatigue multiplier: \(String(format: "%.2f", fatigueMultiplier))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Personalized multiplier: \(String(format: "%.2f", personalizedMultiplier))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Final focus cost: \(String(format: "%.3f", finalCost))", category: .energy)
        }
        #endif

        return finalCost
    }

    // --- HYDRATION: THE EFFICIENCY ---
    /// Calculates hydration efficiency multiplier (0.82-1.0)
    static func calculateHydrationEfficiency(context: EnergyCalculationContext) -> Double {
        let allLogs: [HydrationLog]
        if let tempLogs = context.temporaryData?.hydrationLogs {
            allLogs = tempLogs
        } else {
            // ✅ FIX: Use all hydration logs (not just today's) to handle cross-day scenarios
            // HydrationManager.shared.hydrationLogs contains all logs (up to 30 days)
            allLogs = HydrationManager.shared.hydrationLogs
        }
        
        // Rolling 4h window check for recent hydration
        // ✅ FIX: Filter logs that could affect target time (within 4 hours)
        // This handles cross-day scenarios (e.g., water at 23:00 affecting hour 0)
        let windowStart = context.targetTime.addingTimeInterval(-4 * 3600)
        let logs = allLogs.filter { log in
            log.timestamp <= context.targetTime && log.timestamp >= windowStart
        }
        let recentVolume = logs.reduce(0) { $0 + $1.amount }
        
        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC] 💧 HYDRATION INPUT: \(recentVolume)ml in last 4h (target: 1000ml)", category: .energy)
        }
        #endif
        
        // No hydration logs — assume average hydration, not perfect.
        // Ganio et al. 2011: 1-2% dehydration → measurable cognitive decline.
        // 4% uncertainty penalty is mild but creates visible reward for logging.
        guard recentVolume > 0 else {
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [SCIENTIFIC]   - No hydration logs → Average assumption (0.960)", category: .energy)
            }
            #endif
            return 0.96
        }
        
        // Target 500ml per 4 hours (pro-rated from 2000ml/day over 16 waking hours)
        let status = min(1.0, Double(recentVolume) / 500.0)

        // Map 0-1 status to 0.82-1.0 efficiency
        // 18% max penalty widens the gap between hydrated and dehydrated states
        let efficiency = 0.82 + (0.18 * status)
        
        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC]   - Hydration status: \(String(format: "%.1f", status * 100))% → Efficiency: \(String(format: "%.3f", efficiency))", category: .energy)
        }
        #endif
        
        return efficiency
    }

    // --- LUTEAL PHASE: THE HORMONAL FLOOR ---
    /// Returns 0.9 during cycle days 20–28 (Luteal phase), 1.0 otherwise.
    /// Only active when user has enabled cycle tracking and set a last-period start date.
    static func calculateLutealMultiplier(context: EnergyCalculationContext) -> Double {
        guard let cycleDay = UserPreferencesManager.shared.currentCycleDay(for: context.targetTime)
        else { return 1.0 }

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC] 🌙 LUTEAL INPUT: Cycle day \(cycleDay)", category: .energy)
        }
        #endif

        let multiplier = (20...28).contains(cycleDay) ? 0.9 : 1.0

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [SCIENTIFIC]   - Luteal multiplier: \(multiplier)", category: .energy)
        }
        #endif

        return multiplier
    }
}
