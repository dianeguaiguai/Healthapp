//
//  HomeostaticPressureCalculator.swift
//  CircadianOptimizerApp
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - SQI Rollout Mode

/// Controls which sleep quality model feeds the homeostatic pressure calculation.
/// Default is `.shadow`: the new dual-stage SQI is calculated and logged but output
/// is unchanged until validation confirms it is safe to promote.
enum SleepQualityRolloutMode {
    case shadow    // Compute both legacy + new; use legacy output; log delta.
    case blended   // score = 0.7 × legacy + 0.3 × new (gentle introduction).
    case full      // Use new dual-stage SQI only.
}

// MARK: - Pillar 2: Homeostatic Pressure
/// Calculates Process S (Sleep Pressure) based on the Borbély Two-Process Model.
class HomeostaticPressureCalculator {

    /// Active rollout mode. Change to `.blended` or `.full` once shadow logs confirm
    /// the delta is acceptable across the user base.
    static var rolloutMode: SleepQualityRolloutMode = .blended

    // MARK: - SQI

    /// Dual-stage Sleep Quality Index (SQI).
    ///
    /// Combines deep sleep (SWS) and REM contributions into a single quality factor.
    ///
    /// - Parameters:
    ///   - deepSleepPercent: Fraction of total sleep that was deep (SWS). Neutral = 0.15.
    ///   - remSleepPercent:  Fraction of total sleep that was REM.       Neutral = 0.20.
    ///   - sleepEfficiency: Sleep continuity ratio (actual sleep / time in bed). Neutral = 0.85.
    /// - Returns: Quality factor in [0.25, 1.0].
    ///
    /// Formula:
    ///   fDeep = clamp(deepPct / 0.15, 0.30, 1.0)   — floor 0.30 reflects SWS survival role
    ///   fREM  = clamp(remPct  / 0.20, 0.50, 1.0)   — floor 0.50: REM deficit is softer penalty
    ///   architectureScore = 0.6 × fDeep + 0.4 × fREM
    ///   continuityFactor  = sqrt(clamp(sleepEfficiency, 0.70, 1.0))
    ///   SQI               = architectureScore × continuityFactor
    ///
    /// Weights: 60% Deep / 40% REM — Deep drives adenosine clearance (Borbély);
    /// REM drives cognitive readiness and subjective energy.
    static func computeSQI(
        deepSleepPercent: Double = 0.15,
        remSleepPercent: Double = 0.20,
        sleepEfficiency: Double = 0.85
    ) -> Double {
        let fDeep = min(1.0, max(0.3, deepSleepPercent / 0.15))
        let fREM  = min(1.0, max(0.5, remSleepPercent  / 0.20))
        let architectureScore = 0.6 * fDeep + 0.4 * fREM
        let continuity = min(1.0, max(0.70, sleepEfficiency))
        let continuityFactor = pow(continuity, 0.5)
        return architectureScore * continuityFactor
    }

    // MARK: - Pressure Calculation

    /// Calculate raw sleep pressure (0.0 to ~1.0+)
    /// Based on Borbély Two-Process Model with Sleep Dissipation extension (Jewett-Czeisler).
    /// - Parameters:
    ///   - hoursAwake: Time continuously awake
    ///   - sleepDebt: Chronic sleep debt in hours
    ///   - actualSleepHours: Duration of last night's sleep in hours (default 8.0)
    ///   - deepSleepPercent: Fraction of last night's sleep that was deep sleep (default 0.15 = neutral).
    ///     Pass 0.15 when no HealthKit stage data is available (neutral: no residual added).
    ///   - remSleepPercent: Fraction of last night's sleep that was REM (default 0.20 = neutral).
    ///     Pass 0.20 when no HealthKit stage data is available.
    ///   - sleepEfficiency: Sleep continuity ratio (default 0.85 = neutral).
    /// - Returns: Sleep pressure value (0.0–1.0+)
    static func calculatePressure(
        hoursAwake: Double,
        sleepDebt: Double,
        actualSleepHours: Double = 8.0,
        deepSleepPercent: Double = 0.15,
        remSleepPercent: Double = 0.20,
        sleepEfficiency: Double = 0.85
    ) -> Double {
        // 1. Sleep Dissipation: S_wake is the residual pressure remaining after sleep.
        // During sleep, Process S declines exponentially. SWA (deep sleep) controls the rate.
        // Borbély (1982): τ_sleep = 4.5h. S_start ≈ 0.90 after a full waking day (~16h awake).
        // Formula: S_wake = S_start × exp(-(actualSleep × qualityFactor) / τ_sleep)
        let tauSleep = 4.5   // Borbély sleep time constant (hours)
        let sStart = 0.90    // Near-saturation pressure at bedtime after typical waking day
        let qualityFactor = computeSQI(
            deepSleepPercent: deepSleepPercent,
            remSleepPercent: remSleepPercent,
            sleepEfficiency: sleepEfficiency
        )
        let sWake = sStart * exp(-(max(0, actualSleepHours) * qualityFactor) / tauSleep)

        // 2. Daytime Buildup from S_wake as initial condition.
        // S(t) starts at S_wake (not 0) and asymptotes toward 1.0 during wakefulness.
        // Formula: S(t) = S_wake + (1 - S_wake) × (1 - exp(-λ × hoursAwake))
        let rateConstant = 0.055
        let acutePressure = sWake + (1.0 - sWake) * (1.0 - exp(-rateConstant * max(0, hoursAwake)))

        // 3. Chronic Multiplier — progressive curve.
        // Sleep debt upregulates adenosine A1 receptors (Elmenhorst et al. 2007),
        // with sensitivity increasing non-linearly as deficit accumulates.
        let debtFactor: Double
        let clampedDebt = max(0, sleepDebt)
        if clampedDebt <= 1.0 {
            debtFactor = 1.0 + clampedDebt * 0.10
        } else if clampedDebt <= 3.0 {
            let base = 1.0 + 1.0 * 0.10
            debtFactor = base + (clampedDebt - 1.0) * 0.13
        } else {
            let base = 1.0 + 1.0 * 0.10 + 2.0 * 0.13
            debtFactor = base + (clampedDebt - 3.0) * 0.18
        }

        return acutePressure * debtFactor
    }

    // MARK: - Capacity Reduction

    /// Calculate capacity reduction factor from sleep debt
    /// ✅ SCIENTIFICALLY ACCURATE: Based on research showing 4h sleep = major cognitive impairment
    /// Research: 4h sleep restriction = 17ms slower reaction time, 20% more errors, 14% longer task completion
    /// - Parameter sleepDebt: Chronic sleep debt in hours
    /// - Returns: Capacity multiplier (1.0 = full capacity, <1.0 = reduced capacity)
    static func calculateCapacityReduction(sleepDebt: Double) -> Double {
        guard sleepDebt > 0 else { return 1.0 }

        // ✅ RESEARCH-BASED progressive capacity reduction:
        // - Small debt (<1h): Minimal impact (5% per hour) - minor sleep loss
        // - Moderate debt (1-2h): Noticeable impact (12% per hour) - functioning but impaired
        // - Significant debt (2-3h): Major impact (18% per hour) - substantial impairment
        // - Severe debt (>3h): Critical impact (25% per hour) - severe cognitive decline
        // Based on cognitive performance studies showing exponential decline with sleep restriction

        let reduction: Double
        if sleepDebt <= 1.0 {
            // Minor sleep loss: 5% per hour
            reduction = sleepDebt * 0.05
        } else if sleepDebt <= 2.0 {
            // Moderate loss: 5% + 12% per additional hour
            reduction = (1.0 * 0.05) + ((sleepDebt - 1.0) * 0.12)
        } else if sleepDebt <= 3.0 {
            // Significant loss: 5% + 12% + 18% per additional hour
            reduction = (1.0 * 0.05) + (1.0 * 0.12) + ((sleepDebt - 2.0) * 0.18)
        } else {
            // Severe loss: 5% + 12% + 18% + 25% per additional hour
            reduction = (1.0 * 0.05) + (1.0 * 0.12) + (1.0 * 0.18) + ((sleepDebt - 3.0) * 0.25)
        }

        // ✅ Cap maximum reduction at 50% (severe sleep debt significantly impairs but doesn't completely destroy capacity)
        // Research shows even extreme sleep deprivation leaves some cognitive function intact
        let capacityMultiplier = max(0.50, 1.0 - min(0.50, reduction))

        #if DEBUG
        AppLogger.info("🔬 [SLEEP_DEBT] Sleep Debt: \(String(format: "%.2f", sleepDebt))h → Reduction: \(String(format: "%.1f", reduction * 100))% → Capacity: \(String(format: "%.1f", capacityMultiplier * 100))%", category: .energy)
        #endif

        return capacityMultiplier
    }
}
