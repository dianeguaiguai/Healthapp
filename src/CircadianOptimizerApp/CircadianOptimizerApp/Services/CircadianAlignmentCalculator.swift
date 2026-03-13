import Foundation
import HealthKit

// MARK: - Circadian Alignment Calculator

/// Calculates circadian alignment pillar score based on light exposure, sleep timing, and rhythm consistency
class CircadianAlignmentCalculator {

    // MARK: - Dependencies
    private let lightExposureEstimator: LightExposureEstimator
    private let healthKitManager: HealthKitManager
    private let userPreferencesManager: UserPreferencesManager
    private let sleepAnalysisService: SleepAnalysisService

    // MARK: - Configuration
    private struct CircadianConstants {
        static let optimalMorningLightMinutes: Double = 20.0
        static let minimumMorningLightMinutes: Double = 5.0
        static let eveningLightCutoffHours: Double = 3.0
        static let chronotypeFlexibilityHours: Double = 1.0

        // Component weights within circadian pillar
        static let lightExposureWeight: Double = 0.40      // Most critical
        static let sleepTimingWeight: Double = 0.25        // Bedtime/wake consistency
        static let sleepQualityWeight: Double = 0.20       // Sleep efficiency
        static let chronotypeAlignmentWeight: Double = 0.10 // Natural vs actual timing
        static let weeklyConsistencyWeight: Double = 0.05  // Weekend vs weekday
        
        // ✅ Compile-time validation: weights must sum to 1.0
        static let totalWeight: Double = {
            let sum = lightExposureWeight + sleepTimingWeight + sleepQualityWeight + 
                     chronotypeAlignmentWeight + weeklyConsistencyWeight
            assert(abs(sum - 1.0) < 0.001, "Circadian pillar weights must sum to 1.0, got \(sum)")
            return sum
        }()
    }

    init(
        lightExposureEstimator: LightExposureEstimator = LightExposureEstimator(),
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared,
        sleepAnalysisService: SleepAnalysisService = SleepAnalysisService.shared
    ) {
        self.lightExposureEstimator = lightExposureEstimator
        self.healthKitManager = healthKitManager
        self.userPreferencesManager = userPreferencesManager
        self.sleepAnalysisService = sleepAnalysisService
        
        // ✅ Trigger compile-time weight validation
        _ = CircadianConstants.totalWeight
    }

    // MARK: - Main Calculation

    /// Calculate circadian alignment score for today
    func calculateCircadianAlignment(simulatedTime: Date? = nil) async throws -> PillarScore {
        let currentTime = simulatedTime ?? Date()
        let startTime = currentTime

        AppLogger.debug("🌅 Starting circadian alignment calculation", category: .circadian)

        // Get today's data (use simulated time if provided)
        let today = Calendar.current.startOfDay(for: currentTime)
        let wakeTime = userPreferencesManager.wakeTime
        let sleepTime = userPreferencesManager.sleepTime

        AppLogger.debug("📊 [INPUT] Target schedule - Wake: \(DateFormatter.localizedString(from: wakeTime, dateStyle: .none, timeStyle: .short)), Sleep: \(DateFormatter.localizedString(from: sleepTime, dateStyle: .none, timeStyle: .short))", category: .circadian)

        // Calculate individual components
        AppLogger.debug("🔄 [PROCESS] Calculating light exposure component", category: .circadian)
        let lightExposure = await calculateLightExposureScore(for: today, wakeTime: wakeTime)
        AppLogger.debug("🔄 [PROCESS] Calculating sleep timing component", category: .circadian)
        let sleepTiming = await calculateSleepTimingScore(for: today, targetWake: wakeTime, targetSleep: sleepTime)
        AppLogger.debug("🔄 [PROCESS] Calculating sleep quality component", category: .circadian)
        let sleepQuality = await calculateSleepQualityScore(for: today)
        AppLogger.debug("🔄 [PROCESS] Calculating chronotype alignment component", category: .circadian)
        let chronotypeAlignment = calculateChronotypeAlignment(actualWake: wakeTime, actualSleep: sleepTime)
        AppLogger.debug("🔄 [PROCESS] Calculating weekly consistency component", category: .circadian)
        let weeklyConsistency = await calculateWeeklyConsistencyScore()

        AppLogger.debug("📊 Component scores - Light: \(String(format: "%.2f", lightExposure.value)), Timing: \(String(format: "%.2f", sleepTiming.value)), Quality: \(String(format: "%.2f", sleepQuality.value)), Chronotype: \(String(format: "%.2f", chronotypeAlignment.value)), Consistency: \(String(format: "%.2f", weeklyConsistency.value))", category: .circadian)

        // Create component scores
        let components: [ComponentScore] = [
            ComponentScore(
                name: "light_exposure",
                value: lightExposure.value,
                weight: CircadianConstants.lightExposureWeight,
                description: lightExposure.description,
                dataSource: "activity_inference"
            ),
            ComponentScore(
                name: "sleep_timing",
                value: sleepTiming.value,
                weight: CircadianConstants.sleepTimingWeight,
                description: sleepTiming.description,
                dataSource: "sleep_analysis"
            ),
            ComponentScore(
                name: "sleep_quality",
                value: sleepQuality.value,
                weight: CircadianConstants.sleepQualityWeight,
                description: sleepQuality.description,
                dataSource: "healthkit_sleep"
            ),
            ComponentScore(
                name: "chronotype_alignment",
                value: chronotypeAlignment.value,
                weight: CircadianConstants.chronotypeAlignmentWeight,
                description: chronotypeAlignment.description,
                dataSource: "user_preferences"
            ),
            ComponentScore(
                name: "weekly_consistency",
                value: weeklyConsistency.value,
                weight: CircadianConstants.weeklyConsistencyWeight,
                description: weeklyConsistency.description,
                dataSource: "sleep_pattern_analysis"
            )
        ]

        // ✅ Validate weight totals sum to 1.0
        let totalWeight = components.reduce(0.0) { $0 + $1.weight }
        assert(abs(totalWeight - 1.0) < 0.001, "Circadian pillar weights must sum to 1.0, got \(totalWeight)")
        if abs(totalWeight - 1.0) >= 0.001 {
            AppLogger.error("⚠️ [VALIDATION] Circadian pillar weights sum to \(String(format: "%.3f", totalWeight)), expected 1.0", category: .circadian)
        }
        
        // Calculate weighted score
        let rawScore = components.reduce(0) { $0 + ($1.value * $1.weight) }
        var clampedScore = clampToEnergyRange(rawScore)

        // ✅ REMOVED: Past bedtime penalty - energy score reflects actual circadian state
        // Being awake past bedtime may disrupt circadian rhythm, but if user is alert,
        // the energy score should reflect that actual state. Circadian disruption consequences
        // are tracked via sleep quality metrics, not energy score reduction.

        // Apply circadian pillar weight
        let weightedContribution = clampedScore * EnergyPillar.circadian.defaultWeight

        // Calculate confidence based on data availability
        let confidence = calculateConfidence(lightExposure: lightExposure, components: components)

        let processingTime = Date().timeIntervalSince(startTime) * 1000

        AppLogger.success("✅ [OUTPUT] Circadian alignment - Score: \(String(format: "%.2f", clampedScore)), Weighted: \(String(format: "%.3f", weightedContribution)), Confidence: \(String(format: "%.2f", confidence)) in \(String(format: "%.1f", processingTime))ms", category: .circadian)

        return PillarScore(
            rawScore: clampedScore,
            weightedContribution: weightedContribution,
            components: components,
            confidence: confidence,
            calculationMethod: "CIRCADIAN_ALIGNMENT_V2"
        )
    }

    // MARK: - Component Calculations

    /// Calculate light exposure score for circadian entrainment
    private func calculateLightExposureScore(for date: Date, wakeTime: Date) async -> (value: Double, description: String) {
        do {
            let lightExposure = try await lightExposureEstimator.estimateLightExposure(for: date)

            // Morning light score (most critical for circadian entrainment)
            let morningMinutes = Double(lightExposure.morningLightMinutes)
            let intensityMultiplier = lightExposure.morningLightIntensity.effectivenessMultiplier
            let effectiveMinutes = morningMinutes * intensityMultiplier

            var morningScore: Double = 0.0
            if effectiveMinutes >= CircadianConstants.optimalMorningLightMinutes {
                morningScore = 6.0
            } else if effectiveMinutes >= 15.0 {
                morningScore = 5.0
            } else if effectiveMinutes >= 10.0 {
                morningScore = 4.0
            } else if effectiveMinutes >= 5.0 {
                morningScore = 3.0
            } else {
                morningScore = 1.5
            }

            // Evening light penalty
            var eveningPenalty: Double = 0.0
            if let eveningCutoff = lightExposure.eveningLightCutoff {
                let bedtimeHour = userPreferencesManager.sleepTime
                let calendar = Calendar.current
                let bedtime = calendar.date(bySettingHour: calendar.component(.hour, from: bedtimeHour),
                                          minute: calendar.component(.minute, from: bedtimeHour),
                                          second: 0, of: date) ?? date

                let hoursBeforeBed = bedtime.timeIntervalSince(eveningCutoff) / 3600

                if hoursBeforeBed < 1.5 {
                    eveningPenalty = 2.0  // Severe penalty for late light
                } else if hoursBeforeBed < 2.5 {
                    eveningPenalty = 1.0  // Moderate penalty
                } else if hoursBeforeBed < 3.5 {
                    eveningPenalty = 0.5  // Minor penalty
                }
            }

            // Natural light bonus
            let naturalLightBonus = lightExposure.naturalLightHours >= 1.0 ? 0.5 : 0.0

            // Calculate final score with confidence weighting
            let baseScore = morningScore - eveningPenalty + naturalLightBonus
            let confidenceWeightedScore = baseScore * lightExposure.confidence
            let finalScore = clampToEnergyRange(confidenceWeightedScore)

            // Generate description
            let description: String
            let quality = lightExposure.qualityRating
            switch quality {
            case .excellent:
                description = "Excellent light exposure - optimal circadian entrainment"
            case .good:
                description = "Good morning light - supporting healthy rhythm"
            case .moderate:
                description = "Moderate light exposure - aim for 20+ minutes morning light"
            case .poor:
                description = "Poor light exposure - circadian rhythm may be disrupted"
            case .insufficient:
                description = "Insufficient light exposure - critical for energy regulation"
            }

            return (finalScore, description)

        } catch {
            return (2.0, "Light exposure data unavailable - using fallback estimate")
        }
    }

    /// Calculate sleep timing score based on consistency and optimal timing
    private func calculateSleepTimingScore(
        for date: Date,
        targetWake: Date,
        targetSleep: Date
    ) async -> (value: Double, description: String) {

        do {
            let sleepData = try await sleepAnalysisService.getSleepData(for: date)

            guard let actualBedtime = sleepData?.bedtime,
                  let actualWakeTime = sleepData?.wakeTime else {
                return (3.0, "Sleep timing data unavailable")
            }

            let calendar = Calendar.current

            // Calculate bedtime deviation
            let targetBedtimeHour = calendar.component(.hour, from: targetSleep)
            let targetBedtimeMinute = calendar.component(.minute, from: targetSleep)
            let actualBedtimeHour = calendar.component(.hour, from: actualBedtime)
            let actualBedtimeMinute = calendar.component(.minute, from: actualBedtime)

            let targetBedtimeMinutes = targetBedtimeHour * 60 + targetBedtimeMinute
            let actualBedtimeMinutes = actualBedtimeHour * 60 + actualBedtimeMinute

            let bedtimeDeviation = abs(Double(actualBedtimeMinutes - targetBedtimeMinutes)) / 60.0

            // Calculate wake time deviation
            let targetWakeHour = calendar.component(.hour, from: targetWake)
            let targetWakeMinute = calendar.component(.minute, from: targetWake)
            let actualWakeHour = calendar.component(.hour, from: actualWakeTime)
            let actualWakeMinute = calendar.component(.minute, from: actualWakeTime)

            let targetWakeMinutes = targetWakeHour * 60 + targetWakeMinute
            let actualWakeMinutes = actualWakeHour * 60 + actualWakeMinute

            let wakeDeviation = abs(Double(actualWakeMinutes - targetWakeMinutes)) / 60.0

            // Score based on deviation
            var timingScore: Double = 6.0

            // Bedtime consistency (more important)
            if bedtimeDeviation <= 0.5 {
                timingScore = 6.0
            } else if bedtimeDeviation <= 1.0 {
                timingScore = 5.0
            } else if bedtimeDeviation <= 1.5 {
                timingScore = 4.0
            } else if bedtimeDeviation <= 2.0 {
                timingScore = 3.0
            } else {
                timingScore = 2.0
            }

            // Wake time consistency adjustment
            if wakeDeviation <= 0.5 {
                // No penalty for consistent wake
            } else if wakeDeviation <= 1.0 {
                timingScore -= 0.5
            } else if wakeDeviation <= 2.0 {
                timingScore -= 1.0
            } else {
                timingScore -= 1.5
            }

            let finalScore = clampToEnergyRange(timingScore)

            let description: String
            if bedtimeDeviation <= 0.5 && wakeDeviation <= 0.5 {
                description = "Excellent sleep timing - perfect consistency"
            } else if bedtimeDeviation <= 1.0 && wakeDeviation <= 1.0 {
                description = "Good sleep timing - minor variations"
            } else if bedtimeDeviation <= 1.5 || wakeDeviation <= 1.5 {
                description = "Moderate sleep timing - room for consistency improvement"
            } else {
                description = "Poor sleep timing - significant schedule irregularity"
            }

            return (finalScore, description)

        } catch {
            return (3.0, "Sleep timing analysis failed - data unavailable")
        }
    }

    /// Calculate sleep quality score
    private func calculateSleepQualityScore(for date: Date) async -> (value: Double, description: String) {
        do {
            let sleepData = try await sleepAnalysisService.getSleepData(for: date)

            guard let sleepEfficiency = sleepData?.efficiency,
                  let deepSleepPercentage = sleepData?.deepSleepPercentage else {
                return (3.0, "Sleep quality data unavailable")
            }

            var qualityScore: Double = 3.0

            // Sleep efficiency component (70% weight)
            if sleepEfficiency >= 0.90 {
                qualityScore += 2.0
            } else if sleepEfficiency >= 0.85 {
                qualityScore += 1.5
            } else if sleepEfficiency >= 0.80 {
                qualityScore += 1.0
            } else if sleepEfficiency >= 0.75 {
                qualityScore += 0.5
            }

            // Stage quality component — dual-stage SQI (deep + REM when available).
            // SQI ∈ [0.30, 1.0]; map linearly to bonus ∈ [0.0, 1.0].
            let remPct = sleepData?.remSleepPercentage ?? 0.20  // neutral when absent
            let sqi = HomeostaticPressureCalculator.computeSQI(
                deepSleepPercent: deepSleepPercentage,
                remSleepPercent: remPct,
                sleepEfficiency: sleepEfficiency
            )
            qualityScore += (sqi - 0.3) / 0.7  // maps [0.30, 1.0] → [0.0, 1.0]

            let finalScore = clampToEnergyRange(qualityScore)

            let hasREM = sleepData?.remSleepPercentage != nil
            let description: String
            if sleepEfficiency >= 0.85 && deepSleepPercentage >= 0.15 {
                description = hasREM
                    ? "Excellent sleep quality - restorative, efficient, with strong deep and REM recovery"
                    : "Excellent sleep quality - restorative and efficient"
            } else if sleepEfficiency >= 0.80 {
                description = "Good sleep quality - minor room for improvement"
            } else if sleepEfficiency >= 0.75 {
                description = "Moderate sleep quality - focus on sleep hygiene"
            } else {
                description = "Poor sleep quality - consider sleep optimization"
            }

            return (finalScore, description)

        } catch {
            return (3.0, "Sleep quality analysis failed - data unavailable")
        }
    }

    /// Calculate chronotype alignment (natural vs actual timing)
    private func calculateChronotypeAlignment(
        actualWake: Date,
        actualSleep: Date
    ) -> (value: Double, description: String) {

        // For now, use a simplified assessment based on sleep/wake times
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: actualWake)
        let sleepHour = calendar.component(.hour, from: actualSleep)

        var alignmentScore: Double = 4.0 // Neutral baseline

        // Assess based on typical chronotype patterns
        // Early chronotype: Wake 5-7 AM, Sleep 9-11 PM
        // Neutral chronotype: Wake 6-8 AM, Sleep 10 PM-12 AM
        // Late chronotype: Wake 7-9 AM, Sleep 11 PM-1 AM

        if wakeHour >= 6 && wakeHour <= 8 && sleepHour >= 22 {
            alignmentScore = 5.5 // Good neutral alignment
        } else if wakeHour >= 5 && wakeHour <= 7 && sleepHour >= 21 && sleepHour <= 23 {
            alignmentScore = 5.0 // Early chronotype alignment
        } else if wakeHour >= 7 && wakeHour <= 9 && sleepHour >= 23 {
            alignmentScore = 4.5 // Late chronotype alignment
        } else if wakeHour < 5 || wakeHour > 9 {
            alignmentScore = 3.0 // Extreme timing
        }

        let description: String
        if alignmentScore >= 5.0 {
            description = "Good chronotype alignment - natural timing patterns"
        } else if alignmentScore >= 4.0 {
            description = "Moderate chronotype alignment - mostly natural"
        } else {
            description = "Poor chronotype alignment - consider adjusting schedule"
        }

        return (alignmentScore, description)
    }

    /// Calculate weekly sleep consistency score
    private func calculateWeeklyConsistencyScore() async -> (value: Double, description: String) {
        // Get last 7 days of sleep data
        let calendar = Calendar.current
        let endDate = Date()
        let startDate = calendar.date(byAdding: .day, value: -7, to: endDate) ?? endDate

        do {
            var sleepTimes: [Date] = []
            var wakeTimes: [Date] = []

            // Collect sleep data for the week
            for i in 0..<7 {
                if let dayDate = calendar.date(byAdding: .day, value: -i, to: endDate),
                   let sleepData = try await sleepAnalysisService.getSleepData(for: dayDate) {
                    if let bedtime = sleepData.bedtime {
                        sleepTimes.append(bedtime)
                    }
                    if let wakeTime = sleepData.wakeTime {
                        wakeTimes.append(wakeTime)
                    }
                }
            }

            guard sleepTimes.count >= 3 && wakeTimes.count >= 3 else {
                return (3.0, "Insufficient data for consistency analysis")
            }

            // Calculate standard deviations
            let sleepTimeVariance = calculateTimeVariance(sleepTimes)
            let wakeTimeVariance = calculateTimeVariance(wakeTimes)

            // Score based on consistency (lower variance = higher score)
            var consistencyScore: Double = 6.0

            if sleepTimeVariance > 2.0 {
                consistencyScore -= 1.5 // High bedtime variance
            } else if sleepTimeVariance > 1.0 {
                consistencyScore -= 0.8
            }

            if wakeTimeVariance > 2.0 {
                consistencyScore -= 1.0 // High wake time variance
            } else if wakeTimeVariance > 1.0 {
                consistencyScore -= 0.5
            }

            let finalScore = clampToEnergyRange(consistencyScore)

            let description: String
            if sleepTimeVariance <= 1.0 && wakeTimeVariance <= 1.0 {
                description = "Excellent sleep consistency - stable circadian rhythm"
            } else if sleepTimeVariance <= 1.5 && wakeTimeVariance <= 1.5 {
                description = "Good sleep consistency - minor variations"
            } else {
                description = "Poor sleep consistency - irregular schedule affecting rhythm"
            }

            return (finalScore, description)

        } catch {
            return (3.0, "Weekly consistency analysis failed")
        }
    }

    // MARK: - Helper Methods

    /// Calculate variance in sleep/wake times (in hours)
    private func calculateTimeVariance(_ times: [Date]) -> Double {
        guard times.count > 1 else { return 0.0 }

        let calendar = Calendar.current
        let timePoints = times.map { date -> Double in
            let hour = calendar.component(.hour, from: date)
            let minute = calendar.component(.minute, from: date)
            return Double(hour) + Double(minute) / 60.0
        }

        let mean = timePoints.reduce(0, +) / Double(timePoints.count)
        let squaredDeviations = timePoints.map { pow($0 - mean, 2) }
        let variance = squaredDeviations.reduce(0, +) / Double(timePoints.count)

        return sqrt(variance) // Return standard deviation
    }

    /// Calculate confidence based on data availability
    private func calculateConfidence(
        lightExposure: (value: Double, description: String),
        components: [ComponentScore]
    ) -> Double {
        var confidence: Double = 0.4 // Base confidence

        // Light exposure data boosts confidence significantly
        if lightExposure.value > 0 {
            confidence += 0.3
        }

        // Sleep data availability
        let sleepComponents = components.filter {
            $0.name.contains("sleep") || $0.name.contains("timing")
        }
        if !sleepComponents.isEmpty {
            confidence += 0.2
        }

        // Weekly consistency data
        if let consistencyComponent = components.first(where: { $0.name == "weekly_consistency" }),
           consistencyComponent.value > 0 {
            confidence += 0.1
        }

        return min(confidence, 1.0)
    }
}

// MARK: - Extensions

extension CircadianAlignmentCalculator {
    /// Generate circadian insights based on current alignment score
    func generateCircadianInsights(from pillarScore: PillarScore) -> [LightExposureInsight] {
        var insights: [LightExposureInsight] = []

        // Light exposure insights
        if let lightComponent = pillarScore.getComponent("light_exposure") {
            if lightComponent.value < 3.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .improvement,
                    title: "Boost Morning Light Exposure",
                    description: "Getting 20+ minutes of morning light is crucial for circadian rhythm entrainment.",
                    actionText: "Take a 15-minute morning walk outside",
                    priority: 1
                ))
            } else if lightComponent.value >= 5.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .positive,
                    title: "Excellent Light Habits!",
                    description: "Your morning light exposure is supporting optimal circadian rhythm.",
                    actionText: nil,
                    priority: 5
                ))
            }
        }

        // Sleep timing insights
        if let timingComponent = pillarScore.getComponent("sleep_timing") {
            if timingComponent.value < 3.5 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .improvement,
                    title: "Improve Sleep Schedule Consistency",
                    description: "Irregular sleep timing disrupts your natural circadian rhythm and energy levels.",
                    actionText: "Set a consistent bedtime within 30 minutes daily",
                    priority: 2
                ))
            }
        }

        // Sleep quality insights
        if let qualityComponent = pillarScore.getComponent("sleep_quality") {
            if qualityComponent.value < 3.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .improvement,
                    title: "Optimize Sleep Quality",
                    description: "Poor sleep quality affects both circadian rhythm and next-day energy.",
                    actionText: "Create a wind-down routine 1 hour before bed",
                    priority: 2
                ))
            }
        }

        return insights
    }
}

// MARK: - Supporting Types

/// Sleep data structure for circadian calculations
struct CircadianSleepData {
    let bedtime: Date?
    let wakeTime: Date?
    let efficiency: Double?
    let deepSleepPercentage: Double?
    let remSleepPercentage: Double?   // nil when no Apple Watch staged data available
    let duration: TimeInterval?
}