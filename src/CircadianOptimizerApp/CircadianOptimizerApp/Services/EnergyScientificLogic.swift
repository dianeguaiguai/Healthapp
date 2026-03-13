//
//  EnergyScientificLogic.swift
//  CircadianOptimizerApp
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
    ) -> (score: Double, breakdown: ScientificPillarBreakdown) {
        
        let w = weights ?? CrossTalkWeights()
        
        // --- 1. PILLAR 1: CLOCK (Timing) ---
        var drive = tcmBase
        
        // Light Amplification (Morning light sharpens the curve)
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: context.targetTime)
        let targetDate = calendar.startOfDay(for: context.targetTime)
        
        // Get light exposure data
        // ✅ FIX: For current mode, always use real light exposure data, not temporary data
        // Only use temporary data light exposure for onboarding (historical mode)
        var morningLightMinutes: Int = 0
        let isOnboardingMode = context.mode == .historical && context.temporaryData != nil
        
        if isOnboardingMode, let light = context.temporaryData?.lightExposure {
            // Onboarding mode - use temporary data
            morningLightMinutes = light.morningLightMinutes
        } else {
            // Real data mode (current or future) - always use real light exposure
            // Get today's light exposure from storage cache (synchronous access)
            // Find record for target date in cached records
            let manager = LightExposureStorageManager.shared
            let todaysRecord = manager.cachedRecords.first { record in
                calendar.isDate(record.date, inSameDayAs: targetDate)
            }
            morningLightMinutes = todaysRecord?.exposure.morningLightMinutes ?? 0
        }
        
        // ✅ FIX: For onboarding, if no light data, use a default based on typical patterns
        // This ensures the light amplification still works during onboarding
        // Note: In current mode, if no light data exists, morningLightMinutes stays 0 (no default)
        if morningLightMinutes == 0 && isOnboardingMode {
            // During onboarding with no light data, assume moderate morning light
            // This is a reasonable default for the comparison chart
            morningLightMinutes = 15 // Default moderate morning light
        }
        
        let lightAmplification: Double
        if hour >= 6 && hour <= 10 && morningLightMinutes > 0 {
            // Continuous amplification: 0 min → 1.0×, 30 min → 1.20× (max boost)
            // This correctly differentiates e.g. 11 min vs 30 min rather than binary threshold
            let lightRatio = min(1.0, Double(morningLightMinutes) / 30.0)
            lightAmplification = 1.0 + (0.20 * lightRatio)
            drive *= lightAmplification
        } else {
            lightAmplification = 1.0
        }
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC] 📊 PILLAR 1 (CLOCK):", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - TCM Base: \(String(format: "%.2f", tcmBase))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Morning Light: \(morningLightMinutes) min (source: \(isOnboardingMode ? "onboarding" : "real data"))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Light Amplification: \(String(format: "%.2f", lightAmplification))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Drive (after light): \(String(format: "%.2f", drive))", category: .energy)
        }
        #endif
        
        // --- 2. PILLAR 2: BATTERY (Capacity) ---
        // A. Pressure
        // Get wake time for the target date (not just current)
        let wakeTime: Date
        // ✅ FIX: Only use onboarding mode if we're explicitly in onboarding (historical mode with temporaryData)
        // For current mode, always use real wake time data even if temporaryData exists
        if isOnboardingMode {
            // Onboarding mode - use user preferences
            // ✅ FIX: Align wake time to the target date's day
            let userWakeTime = UserPreferencesManager.shared.wakeTime
            let wakeHour = calendar.component(.hour, from: userWakeTime)
            let wakeMinute = calendar.component(.minute, from: userWakeTime)
            // Align wake time to the target date
            wakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: targetDate) ?? userWakeTime
            
            #if DEBUG
            if EnergyLogConfig.shared.logPillarBreakdown {
                AppLogger.info("🔬 [SCIENTIFIC] Using onboarding wake time: \(DateFormatterCache.shortTime.string(from: wakeTime)) (user preference)", category: .energy)
            }
            #endif
        } else {
            // Real data mode (current or future) - always use real wake time
            // ✅ FIX: Use getWakeTimeForDate for historical/future dates to get correct wake time for that specific day
            let retrievedWakeTime = HealthKitManager.shared.getWakeTimeForDate(targetDate)
            
            // ✅ FIX: Align wake time to target date to ensure correct hours awake calculation
            // If wake time is from today (early morning) but stored with yesterday's date,
            // we need to align it to today's date for accurate calculation
            let wakeHour = calendar.component(.hour, from: retrievedWakeTime)
            let wakeMinute = calendar.component(.minute, from: retrievedWakeTime)
            wakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: targetDate) ?? retrievedWakeTime
            
            #if DEBUG
            if EnergyLogConfig.shared.logPillarBreakdown {
                let retrievedDate = calendar.startOfDay(for: retrievedWakeTime)
                let alignedDate = calendar.startOfDay(for: wakeTime)
                let targetDateStart = calendar.startOfDay(for: targetDate)
                AppLogger.info("🔬 [SCIENTIFIC] Retrieved wake time: \(DateFormatterCache.shortDateTime.string(from: retrievedWakeTime)) (date: \(DateFormatterCache.shortDate.string(from: retrievedDate)))", category: .energy)
                AppLogger.info("🔬 [SCIENTIFIC] Aligned wake time: \(DateFormatterCache.shortDateTime.string(from: wakeTime)) (date: \(DateFormatterCache.shortDate.string(from: alignedDate))), target date: \(DateFormatterCache.shortDate.string(from: targetDateStart))", category: .energy)
            }
            #endif
        }
        
        // ✅ FIX: Calculate hours awake properly, handling hours before wake time
        let targetHour = calendar.component(.hour, from: context.targetTime)
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Check if target time is before wake time (still sleeping or just woke up)
        let isBeforeWake: Bool
        if calendar.isDate(context.targetTime, inSameDayAs: wakeTime) {
            // Same day - simple hour comparison
            isBeforeWake = targetHour < wakeHour
        } else {
            // Different days - use time interval
            isBeforeWake = context.targetTime < wakeTime
        }
        
        let hoursAwake: Double
        if isBeforeWake {
            // Hours before wake: person is still sleeping
            // During sleep, homeostatic pressure resets, so we use a minimal value
            // The TCM base score already handles low energy during sleep hours
            let hoursUntilWake = (wakeTime.timeIntervalSince(context.targetTime) / 3600.0)
            
            if hoursUntilWake > 6.0 {
                // Deep sleep (more than 6 hours before wake)
                // Pressure is minimal (they're sleeping, pressure reset)
                hoursAwake = 0.1
            } else {
                // Approaching wake (less than 6 hours before wake)
                // Pressure starts building as they approach wake time
                // Use a small value that increases as they get closer to wake
                // Formula: small value (0.1-0.5) that increases as hoursUntilWake decreases
                // When 6h before wake: 0.1, when 0h before wake: 0.5
                // This reflects minimal pressure buildup before waking (they're still asleep)
                let normalizedProximity = (6.0 - hoursUntilWake) / 6.0 // 0.0 to 1.0
                hoursAwake = 0.1 + (normalizedProximity * 0.4) // Range: 0.1 to 0.5
            }
        } else {
            // Normal calculation: hours since wake
            hoursAwake = max(0, context.targetTime.timeIntervalSince(wakeTime) / 3600.0)
        }
        
        // Get sleep debt
        // ✅ FIX: For scenario analysis, allow sleep debt to be passed via HealthKitManager
        // even when temporary data is present (for sleep scenario comparisons)
        let rawSleepDebt: Double
        if context.temporaryData != nil {
            // For scenario analysis: check if HealthKitManager has a specific sleep debt set
            // This allows sleep scenarios to show the difference between actual and optimal sleep
            let healthKitSleepDebt = HealthKitManager.shared.sleepDebtHours
            // If sleep debt is explicitly set (non-zero or was intentionally set to 0), use it
            // Otherwise default to 0 for onboarding baseline/optimal calculations
            rawSleepDebt = healthKitSleepDebt
        } else {
            // ✅ FIX: For historical/current/future calculations, determine sleep debt based on target time
            // This ensures historical calculations use the correct sleep debt for that specific time
            // Key insight: Sleep debt should be consistent for all hours of the same day
            // - Before wake time: Use yesterday's sleep (today's sleep isn't complete yet)
            // - After wake time: Use today's sleep (the sleep that ended this morning)
            let today = calendar.startOfDay(for: Date())
            // ✅ FIX: Convert targetSleep from seconds to hours (AppConstants.Sleep.targetHours is in seconds)
            let targetSleepHours = AppConstants.Sleep.targetHours / 3600.0
            
            // Check if target time is before wake time (sleep might be ongoing)
            let targetWakeTime = HealthKitManager.shared.getWakeTimeForDate(targetDate)
            let isTargetBeforeWake = context.targetTime < targetWakeTime
            
            // Determine which sleep data to use
            if isTargetBeforeWake && calendar.isDate(targetDate, inSameDayAs: today) {
                // Target time is before wake time on today - use yesterday's sleep data
                // (because today's sleep isn't complete yet at that time)
                // Example: At 4:00 AM, we use yesterday's sleep (2.90h debt) because today's sleep isn't done
                if let yesterday = calendar.date(byAdding: .day, value: -1, to: targetDate),
                   let yesterdayRecord = HealthKitManager.shared.dailySleepData.first(where: { 
                       calendar.isDate($0.date, inSameDayAs: yesterday) && $0.duration > 0 
                   }) {
                    let hoursSlept = yesterdayRecord.duration / 3600.0
                    rawSleepDebt = max(0, targetSleepHours - hoursSlept)
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] Using yesterday's sleep debt for pre-wake hour: \(String(format: "%.2f", rawSleepDebt))h (yesterday slept \(String(format: "%.2f", hoursSlept))h)", category: .energy)
                    }
                    #endif
                } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: targetDate),
                          let manualEntry = ManualSleepManager.shared.getSleepEntry(for: yesterday) {
                    // Try manual entry for yesterday
                    let hoursSlept = manualEntry.sleepDuration / 3600.0
                    rawSleepDebt = max(0, targetSleepHours - hoursSlept)
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] Using yesterday's manual sleep debt for pre-wake hour: \(String(format: "%.2f", rawSleepDebt))h", category: .energy)
                    }
                    #endif
                } else {
                    // No yesterday's data - fallback to current sleep debt
                    rawSleepDebt = HealthKitManager.shared.sleepDebtHours
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] No yesterday's sleep data, using current sleep debt: \(String(format: "%.2f", rawSleepDebt))h", category: .energy)
                    }
                    #endif
                }
            } else {
                // Target time is after wake time, or it's a different day
                // Use sleep data for the target date (the sleep that ended on that date's morning)
                // Example: At 15:00 and 23:00, we use today's sleep (1.04h debt) that ended this morning
                if let targetRecord = HealthKitManager.shared.dailySleepData.first(where: { 
                    calendar.isDate($0.date, inSameDayAs: targetDate) && $0.duration > 0 
                }) {
                    let hoursSlept = targetRecord.duration / 3600.0
                    rawSleepDebt = max(0, targetSleepHours - hoursSlept)
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] Using target date's sleep debt: \(String(format: "%.2f", rawSleepDebt))h (slept \(String(format: "%.2f", hoursSlept))h on \(DateFormatterCache.shortDate.string(from: targetDate)))", category: .energy)
                    }
                    #endif
                } else if let manualEntry = ManualSleepManager.shared.getSleepEntry(for: targetDate) {
                    // Try manual entry for target date
                    let hoursSlept = manualEntry.sleepDuration / 3600.0
                    rawSleepDebt = max(0, targetSleepHours - hoursSlept)
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] Using target date's manual sleep debt: \(String(format: "%.2f", rawSleepDebt))h", category: .energy)
                    }
                    #endif
                } else {
                    // No data for target date - use current sleep debt as fallback
                    rawSleepDebt = HealthKitManager.shared.sleepDebtHours
                    
                    #if DEBUG
                    if EnergyLogConfig.shared.logPillarBreakdown {
                        AppLogger.info("🔬 [SCIENTIFIC] No sleep data for target date, using current sleep debt: \(String(format: "%.2f", rawSleepDebt))h", category: .energy)
                    }
                    #endif
                }
            }
        }
        
        // ✅ FIX: During sleep (before wake time), sleep debt shouldn't affect energy
        // The user is actively recovering, so sleep debt penalties don't apply
        // Sleep debt only affects energy when the user is awake
        let sleepDebt: Double = isBeforeWake ? 0.0 : rawSleepDebt
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown && isBeforeWake && rawSleepDebt > 0 {
            AppLogger.info("🔬 [SCIENTIFIC] User is sleeping (before wake time) - sleep debt set to 0 (was \(String(format: "%.2f", rawSleepDebt))h)", category: .energy)
        }
        #endif
        
        let actualSleepHours = HealthKitManager.shared.lastNightSleep / 3600.0
        let hkDeep = HealthKitManager.shared.deepSleepPercent
        let hkREM  = HealthKitManager.shared.remSleepPercent
        let hkEfficiencyRaw = HealthKitManager.shared.sleepEfficiency
        let hkEfficiency = (hkEfficiencyRaw.isFinite && hkEfficiencyRaw > 0.0) ? hkEfficiencyRaw : 0.85

        // Legacy pressure (deep-only SQI, neutral REM = 0.20 → fREM = 1.0, no change vs old formula)
        let legacyPressure = HomeostaticPressureCalculator.calculatePressure(
            hoursAwake: hoursAwake,
            sleepDebt: sleepDebt,
            actualSleepHours: actualSleepHours,
            deepSleepPercent: hkDeep,
            remSleepPercent: 0.20,  // neutral: REM contributes no delta in legacy path
            sleepEfficiency: hkEfficiency
        )

        let rawPressure: Double
        switch HomeostaticPressureCalculator.rolloutMode {
        case .shadow:
            // Compute new score for logging only; output is unchanged.
            let newPressure = HomeostaticPressureCalculator.calculatePressure(
                hoursAwake: hoursAwake,
                sleepDebt: sleepDebt,
                actualSleepHours: actualSleepHours,
                deepSleepPercent: hkDeep,
                remSleepPercent: hkREM,
                sleepEfficiency: hkEfficiency
            )
            AppLogger.info("[SQI_SHADOW] legacy=\(String(format: "%.4f", legacyPressure)) new=\(String(format: "%.4f", newPressure)) delta=\(String(format: "%+.4f", newPressure - legacyPressure)) deep=\(String(format: "%.1f", hkDeep * 100))% rem=\(String(format: "%.1f", hkREM * 100))% continuity=\(String(format: "%.1f", hkEfficiency * 100))%", category: .energy)
            rawPressure = legacyPressure
        case .blended:
            let newPressure = HomeostaticPressureCalculator.calculatePressure(
                hoursAwake: hoursAwake,
                sleepDebt: sleepDebt,
                actualSleepHours: actualSleepHours,
                deepSleepPercent: hkDeep,
                remSleepPercent: hkREM,
                sleepEfficiency: hkEfficiency
            )
            rawPressure = 0.7 * legacyPressure + 0.3 * newPressure
        case .full:
            rawPressure = HomeostaticPressureCalculator.calculatePressure(
                hoursAwake: hoursAwake,
                sleepDebt: sleepDebt,
                actualSleepHours: actualSleepHours,
                deepSleepPercent: hkDeep,
                remSleepPercent: hkREM,
                sleepEfficiency: hkEfficiency
            )
        }
        
        // B. Blockade
        let blockade = EnergyModifierCalculatorsScientific.calculateAdenosineBlockade(context: context)
        
        // ✅ NEW: C. Recovery Relief (Physiological Recovery)
        // Meditation and Mindful Breathing reduce "perceived" sleep pressure
        // Formula: NetPressure = RawPressure * (1.0 - RecoveryRelief)
        let recoveryRelief = RecoveryReliefCalculator.shared.calculateRecoveryRelief(context: context)
        
        // D. Net Pressure (Interference)
        // Apply both caffeine blockade AND recovery relief
        let netPressure = rawPressure * (1.0 - blockade) * (1.0 - recoveryRelief)
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC] 📊 PILLAR 2 (BATTERY) - PRESSURE:", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Wake Time: \(DateFormatterCache.shortTime.string(from: wakeTime))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Hours Awake: \(String(format: "%.2f", hoursAwake))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Sleep Debt: \(String(format: "%.2f", sleepDebt))h", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Raw Pressure: \(String(format: "%.3f", rawPressure))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Caffeine Blockade: \(String(format: "%.3f", blockade)) (\(Int(blockade*100))%)", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Recovery Relief: \(String(format: "%.3f", recoveryRelief)) (\(Int(recoveryRelief*100))%)", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Net Pressure: \(String(format: "%.3f", netPressure))", category: .energy)
        }
        #endif
        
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
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC] 📊 PILLAR 2 (BATTERY) - METABOLISM:", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Base Fuel: \(String(format: "%.3f", baseFuel))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Adjusted Fuel: \(String(format: "%.3f", fuel))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Digestion Tax: \(String(format: "%.3f", tax))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Adjusted Tax: \(String(format: "%.3f", adjustedTax))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Hydration Efficiency: \(String(format: "%.3f", hydration))", category: .energy)
        }
        #endif
        
        // --- 3. PILLAR 3: SPARK (Motivation) ---
        // Load user's dopamine sensitivity profile
        let dopamineBaseline = UserPreferencesManager.shared.getDopamineBaseline()
        let sensitivityProfile = dopamineBaseline.map { DopamineSensitivityProfile(from: $0) } ?? DopamineSensitivityProfile.default
        
        var dopamine = DopamineMultiplierCalculator.shared.calculateMultiplier(
            context: context,
            userProfile: sensitivityProfile
        )
        
        // Apply Adaptive Weights to Dopamine
        if w.lightDopamineWeight > 1.0 {
            let boost = dopamine - 1.0
            dopamine = 1.0 + (boost * w.lightDopamineWeight)
        }
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC] 📊 PILLAR 3 (SPARK):", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   - Dopamine Multiplier: \(String(format: "%.3f", dopamine))", category: .energy)
        }
        #endif
        
        // --- 4. THE EQUATION ---
        // ✅ CALIBRATION v2: Reduced pressure scaling from 3.0 → 1.8
        // Previously, 1.0 pressure (max after ~18h awake) cost 3.0 score points — half the 6.0 range.
        // At 8h awake with mild debt, pressure ~0.38 cost 1.15 points (38% of drive=3.0).
        // New scaling: 1.0 pressure costs 1.8 points, and 0.38 pressure costs 0.68 points.
        // This aligns with Borbély model where Process C (circadian) counteracts Process S (pressure)
        // during the biological day, so pressure shouldn't overwhelm drive until late evening.
        let pressureScaling = 1.8
        var physicalEnergy = drive - (netPressure * pressureScaling)
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC] 📊 CALCULATION STEPS:", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]   Step 1: physicalEnergy = drive - (netPressure × \(String(format: "%.1f", pressureScaling)))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", drive)) - (\(String(format: "%.3f", netPressure)) × \(String(format: "%.1f", pressureScaling)))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", drive)) - \(String(format: "%.2f", netPressure * pressureScaling))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergy))", category: .energy)
        }
        #endif
        
        // Apply Metabolic Constraints
        let physicalEnergyBeforeTax = physicalEnergy * fuel
        physicalEnergy = physicalEnergyBeforeTax - adjustedTax
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC]   Step 2: physicalEnergy = (physicalEnergy × fuel) - adjustedTax", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = (\(String(format: "%.2f", physicalEnergy + adjustedTax)) × \(String(format: "%.3f", fuel))) - \(String(format: "%.3f", adjustedTax))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergyBeforeTax)) - \(String(format: "%.2f", adjustedTax))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergy))", category: .energy)
        }
        #endif
        
        let physicalEnergyBeforeHydration = physicalEnergy
        physicalEnergy *= hydration

        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC]   Step 3: physicalEnergy = physicalEnergy × hydration", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergyBeforeHydration)) × \(String(format: "%.3f", hydration))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergy))", category: .energy)
        }
        #endif

        // --- LUTEAL PHASE TAX ---
        let lutealMultiplier = EnergyModifierCalculatorsScientific.calculateLutealMultiplier(context: context)
        physicalEnergy *= lutealMultiplier

        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown && lutealMultiplier < 1.0 {
            AppLogger.info("🔬 [SCIENTIFIC]   Step 3b: physicalEnergy × lutealMultiplier = \(String(format: "%.2f", physicalEnergy))", category: .energy)
        }
        #endif

        // Apply Spark (Dopamine Multiplier)
        var finalScore = physicalEnergy * dopamine
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC]   Step 4: finalScore = physicalEnergy × dopamine", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", physicalEnergy)) × \(String(format: "%.3f", dopamine))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC]          = \(String(format: "%.2f", finalScore))", category: .energy)
        }
        #endif
        
        // ✅ CALIBRATION v2: REMOVED Sleep Debt Capacity Cap (was double-counting)
        // Sleep debt is already accounted for in HomeostaticPressureCalculator.calculatePressure()
        // via the debtFactor multiplier (1.0 + sleepDebt × 0.08). Having BOTH a pressure
        // debt factor AND a separate capacity reduction was double-penalizing sleep debt,
        // causing scores that were ~25% too low for 2h of debt (research shows ~10-15% impact).
        // Reference: Van Dongen et al. 2003, Belenky et al. 2003
        
        #if DEBUG
        if EnergyLogConfig.shared.logPillarBreakdown {
            AppLogger.info("🔬 [SCIENTIFIC]   Final Raw Score: \(String(format: "%.2f", finalScore))", category: .energy)
        }
        #endif

        let breakdown = ScientificPillarBreakdown(
            circadianDrive: drive,
            metabolicEfficiency: fuel * hydration,
            neuralMultiplier: dopamine,
            sleepPressure: netPressure,
            caffeineBlockade: blockade
        )

        // Return raw score without clamping for honest energy feedback
        return (finalScore, breakdown)
    }

    // MARK: - Pillar Percentage Calculations for UI Display

    /// Calculate pillar percentages for user-friendly display
    /// Returns percentages that can be shown with progress bars and clear messaging
    static func calculatePillarPercentages(breakdown: ScientificPillarBreakdown) -> PillarPercentages {

        // 🕐 TIMING (Circadian): How close to peak circadian energy
        // ✅ CALIBRATION v2: Updated range to match new TCM base curve
        // Range: 0.5 (sleep) to 5.5 (peak, or 6.3 with light amplification)
        let timingPercentage = max(0, min(100, (breakdown.circadianDrive - 0.5) / (5.5 - 0.5) * 100))

        // 🔋 BATTERY (Energy Reserve): Combined sleep pressure + metabolic depletion
        // ✅ CALIBRATION v2: Rebalanced weights. With reduced pressure scaling (1.8 vs 3.0),
        // sleep pressure's role in the final score is more moderate, so we balance the weights.
        // Metabolic efficiency now ranges higher by default (neutral when no data logged).
        //
        // sleepDrain: 0.0 = no pressure (fresh), 1.0 = maximum pressure (exhausted)
        // metabolicDrain: 0.0 = optimal fuel+hydration, 1.0 = fully depleted
        let sleepDrain = breakdown.sleepPressure  // already 0.0–1.0
        let metabolicDrain = max(0, min(1.0, (1.1 - breakdown.metabolicEfficiency) / (1.1 - 0.85)))

        // Weighted blend: sleep pressure 65%, metabolic 35%
        let combinedDrain = (sleepDrain * 0.65) + (metabolicDrain * 0.35)
        let batteryDepletion = max(0, min(100, combinedDrain * 100))

        // ⚡ SPARK (Motivation): How much above baseline dopamine
        // Range: 1.0 (baseline) to 1.5 (maximum boost, hard cap in DopamineMultiplierCalculator)
        // 0% = baseline, 100% = maximum possible boost
        let sparkPercentage = max(0, min(100, (breakdown.neuralMultiplier - 1.0) / (1.5 - 1.0) * 100))

        return PillarPercentages(
            timingPercentage: timingPercentage,
            batteryDepletion: batteryDepletion,
            sparkPercentage: sparkPercentage
        )
    }
}

// MARK: - Pillar Percentage Data Model

/// User-friendly pillar percentages for display
struct PillarPercentages {
    let timingPercentage: Double    // 0-100%: How close to peak circadian
    let batteryDepletion: Double    // 0-100%: How drained (sleep pressure + metabolic)
    let sparkPercentage: Double     // 0-100%: How much above baseline dopamine

    /// Generate user-friendly messages for each pillar
    func getTimingMessage() -> String {
        switch timingPercentage {
        case 80...100: return "\(Int(timingPercentage))% peak circadian"
        case 60..<80: return "\(Int(timingPercentage))% good timing"
        case 40..<60: return "\(Int(timingPercentage))% moderate timing"
        case 20..<40: return "\(Int(timingPercentage))% low timing"
        default: return "\(Int(timingPercentage))% poor timing"
        }
    }

    func getBatteryMessage() -> String {
        let remaining = Int(100 - batteryDepletion)
        switch remaining {
        case 80...100: return "\(remaining)% fully charged"
        case 60..<80: return "\(remaining)% good reserve"
        case 40..<60: return "\(remaining)% moderately drained"
        case 20..<40: return "\(remaining)% low reserve"
        default: return "\(remaining)% critically drained"
        }
    }

    func getSparkMessage() -> String {
        if sparkPercentage <= 5 {
            return "baseline motivation"
        } else {
            return "\(Int(sparkPercentage))% above baseline"
        }
    }
}

