import Foundation

// MARK: - Cross-Talk Engine

/// Models biological interactions between the three energy pillars (metabolic, circadian, neural)
/// Based on scientific research of how these systems influence each other
class CrossTalkEngine {

    // MARK: - Configuration
    private struct CrossTalkConstants {
        // Metabolic ↔ Neural interactions (glucose-dopamine coupling)
        static let glucoseOptimalRange: ClosedRange<Double> = 85.0...105.0
        static let glucoseDopamineMultiplier: Double = 1.5
        static let hypoglycemiaPenalty: Double = -1.0
        static let hyperglycemiaPenalty: Double = -0.8

        // Circadian ↔ Metabolic interactions (meal timing effects)
        static let optimalMealTimingWindow: Double = 2.0 // hours from wake
        static let lateEatingPenalty: Double = -1.2
        static let chronotypeVariability: Double = 1.0 // hours flexibility

        // Neural ↔ Circadian interactions (cognitive capacity modulation)
        static let peakCognitiveDuration: Double = 4.0 // hours of peak capacity
        static let circadianCognitiveBonus: Double = 1.0
        static let misalignmentPenalty: Double = -0.8

        // Light → Dopamine pathway (Huberman Lab research)
        static let morningLightDopamineBonus: Double = 0.8
        static let optimalLightDopamineMinutes: Double = 20.0
        static let eveningLightDopaminePenalty: Double = -0.5

        // Cross-talk strength multipliers
        static let metabolicNeuralStrength: Double = 0.6
        static let circadianMetabolicStrength: Double = 0.7
        static let neuralCircadianStrength: Double = 0.5
        static let lightDopamineStrength: Double = 0.4
    }

    // MARK: - Dependencies
    private let weights: CrossTalkWeights

    init(weights: CrossTalkWeights = CrossTalkWeights()) {
        self.weights = weights
    }

    // MARK: - Main Cross-Talk Calculation

    /// Calculate all cross-talk effects between energy pillars
    func calculateCrossTalkEffects(
        metabolicScore: PillarScore,
        circadianScore: PillarScore,
        neuralScore: PillarScore,
        lightExposure: LightExposure?,
        recentMeals: [EnhancedMealEntry]
    ) -> CrossTalkEffects {

        AppLogger.debug("🧬 Starting cross-talk calculations", category: .crossTalk)
        AppLogger.debug("📊 [INPUT] Pillar scores for cross-talk - M: \(String(format: "%.2f", metabolicScore.rawScore)), C: \(String(format: "%.2f", circadianScore.rawScore)), N: \(String(format: "%.2f", neuralScore.rawScore))", category: .crossTalk)

        // 1. Metabolic ↔ Neural Cross-Talk (Glucose-Dopamine Coupling)
        AppLogger.debug("🔄 [PROCESS] Calculating metabolic ↔ neural cross-talk (glucose-dopamine coupling)", category: .crossTalk)
        let metabolicNeural = calculateMetabolicNeuralCrossTalk(
            metabolicScore: metabolicScore,
            neuralScore: neuralScore,
            recentMeals: recentMeals
        )

        // 2. Circadian ↔ Metabolic Cross-Talk (Meal Timing Effects)
        AppLogger.debug("🔄 [PROCESS] Calculating circadian ↔ metabolic cross-talk (meal timing effects)", category: .crossTalk)
        let circadianMetabolic = calculateCircadianMetabolicCrossTalk(
            circadianScore: circadianScore,
            metabolicScore: metabolicScore,
            recentMeals: recentMeals
        )

        // 3. Neural ↔ Circadian Cross-Talk (Cognitive Rhythm Modulation)
        AppLogger.debug("🔄 [PROCESS] Calculating neural ↔ circadian cross-talk (cognitive rhythm modulation)", category: .crossTalk)
        let neuralCircadian = calculateNeuralCircadianCrossTalk(
            neuralScore: neuralScore,
            circadianScore: circadianScore
        )

        // 4. Light → Dopamine Pathway (Direct neurochemical boost)
        AppLogger.debug("🔄 [PROCESS] Calculating light → dopamine cross-talk (neurochemical pathway)", category: .crossTalk)
        let lightDopamine = calculateLightDopamineCrossTalk(
            lightExposure: lightExposure,
            neuralScore: neuralScore
        )

        AppLogger.debug("📊 Raw cross-talk effects - MN: \(String(format: "%.3f", metabolicNeural)), CM: \(String(format: "%.3f", circadianMetabolic)), NC: \(String(format: "%.3f", neuralCircadian)), LD: \(String(format: "%.3f", lightDopamine))", category: .crossTalk)

        // Apply individual user sensitivities (learned weights)
        AppLogger.debug("🔄 [PROCESS] Applying personalized weights", category: .crossTalk)
        let weightedMetabolicNeural = metabolicNeural * weights.metabolicNeuralWeight
        let weightedCircadianMetabolic = circadianMetabolic * weights.circadianMetabolicWeight
        let weightedNeuralCircadian = neuralCircadian * weights.neuralCircadianWeight
        let weightedLightDopamine = lightDopamine * weights.lightDopamineWeight

        AppLogger.debug("⚖️ Personalized weights - MN: \(String(format: "%.2f", weights.metabolicNeuralWeight)), CM: \(String(format: "%.2f", weights.circadianMetabolicWeight)), NC: \(String(format: "%.2f", weights.neuralCircadianWeight)), LD: \(String(format: "%.2f", weights.lightDopamineWeight))", category: .crossTalk)

        let finalEffects = CrossTalkEffects.calculateTotal(
            metabolicNeural: weightedMetabolicNeural,
            circadianMetabolic: weightedCircadianMetabolic,
            neuralCircadian: weightedNeuralCircadian,
            lightDopamine: weightedLightDopamine
        )

        AppLogger.success("✅ [OUTPUT] Final cross-talk effects - Weighted MN: \(String(format: "%.3f", weightedMetabolicNeural)), CM: \(String(format: "%.3f", weightedCircadianMetabolic)), NC: \(String(format: "%.3f", weightedNeuralCircadian)), LD: \(String(format: "%.3f", weightedLightDopamine)), Total: \(String(format: "%.3f", finalEffects.totalEffect))", category: .crossTalk)

        return finalEffects
    }

    // MARK: - Individual Cross-Talk Calculations

    /// Calculate metabolic ↔ neural cross-talk (glucose-dopamine coupling)
    private func calculateMetabolicNeuralCrossTalk(
        metabolicScore: PillarScore,
        neuralScore: PillarScore,
        recentMeals: [EnhancedMealEntry]
    ) -> Double {

        var crossTalkEffect: Double = 0.0
        var interactions: [String] = []

        // 1. Glucose Stability → Dopamine Function
        if let glucoseComponent = metabolicScore.getComponent("glucose_stability") {
            let glucoseScore = glucoseComponent.value

            // High glucose stability supports dopamine function
            if glucoseScore >= 5.0 {
                let effect = 0.8 * CrossTalkConstants.metabolicNeuralStrength
                crossTalkEffect += effect
                interactions.append("high_glucose_stability→dopamine_boost(\(String(format: "%.3f", effect)))")
            } else if glucoseScore >= 4.0 {
                let effect = 0.4 * CrossTalkConstants.metabolicNeuralStrength
                crossTalkEffect += effect
                interactions.append("moderate_glucose_stability→mild_dopamine_boost(\(String(format: "%.3f", effect)))")
            } else if glucoseScore <= 2.5 {
                let effect = -0.6 * CrossTalkConstants.metabolicNeuralStrength
                crossTalkEffect += effect
                interactions.append("poor_glucose_stability→dopamine_impairment(\(String(format: "%.3f", effect)))")
            }
        }

        // 2. Post-Meal Glucose Spikes → Cognitive Performance
        if !recentMeals.isEmpty {
            let recentMeal = recentMeals.first! // Most recent meal
            let timeSinceMeal = Date().timeIntervalSince(recentMeal.timestamp) / 3600

            if timeSinceMeal <= 2.0 { // Within 2 hours of eating
                // Poor quality meals create glucose spikes that impair cognition
                let mealQualityEffect = (Double(recentMeal.mealQuality) - 3.0) / 2.0 * 0.6
                crossTalkEffect += mealQualityEffect * CrossTalkConstants.metabolicNeuralStrength

                // Large meals create bigger glucose responses
                let sizeMultiplier: Double
                switch recentMeal.estimatedSize {
                case .small: sizeMultiplier = 0.8
                case .medium: sizeMultiplier = 1.0
                case .large: sizeMultiplier = 1.3
                }

                if recentMeal.mealQuality <= 2 {
                    crossTalkEffect -= (0.8 * sizeMultiplier) * CrossTalkConstants.metabolicNeuralStrength
                }
            }
        }

        // 3. Neural Demand → Metabolic Stress
        if let cognitiveLoad = neuralScore.getComponent("cognitive_load") {
            // High cognitive load increases glucose demand
            if cognitiveLoad.value <= 2.5 {
                // Cognitive overload depletes glucose and creates metabolic stress
                crossTalkEffect -= 0.5 * CrossTalkConstants.metabolicNeuralStrength
            }
        }

        // 4. Dopamine State → Metabolic Motivation
        if let dopamineComponent = neuralScore.getComponent("dopamine_state") {
            // High dopamine supports metabolic behaviors (exercise, good food choices)
            if dopamineComponent.value >= 5.0 {
                crossTalkEffect += 0.3 * CrossTalkConstants.metabolicNeuralStrength
            } else if dopamineComponent.value <= 2.5 {
                crossTalkEffect -= 0.3 * CrossTalkConstants.metabolicNeuralStrength
            }
        }

        let finalEffect = clamp(crossTalkEffect, min: -2.0, max: 2.0)

        if !interactions.isEmpty {
            AppLogger.debug("🧬 Metabolic↔Neural interactions: \(interactions.joined(separator: ", "))", category: .crossTalk)
        }

        return finalEffect
    }

    /// Calculate circadian ↔ metabolic cross-talk (meal timing effects)
    private func calculateCircadianMetabolicCrossTalk(
        circadianScore: PillarScore,
        metabolicScore: PillarScore,
        recentMeals: [EnhancedMealEntry]
    ) -> Double {

        var crossTalkEffect: Double = 0.0

        // 1. Meal Timing → Circadian Disruption
        if let mealTiming = metabolicScore.getComponent("meal_timing") {
            // Good meal timing supports circadian rhythm
            if mealTiming.value >= 5.0 {
                crossTalkEffect += 0.8 * CrossTalkConstants.circadianMetabolicStrength
            } else if mealTiming.value <= 2.5 {
                crossTalkEffect -= 0.8 * CrossTalkConstants.circadianMetabolicStrength
            }
        }

        // 2. Late Eating → Sleep Quality Disruption
        if !recentMeals.isEmpty {
            let tonightMeals = recentMeals.filter { meal in
                let hoursSinceEating = Date().timeIntervalSince(meal.timestamp) / 3600
                return hoursSinceEating <= 6.0 // Meals in last 6 hours affect tonight's sleep
            }

            for _ in tonightMeals {
                let hoursUntilBedtime = estimatedHoursUntilBedtime()
                if hoursUntilBedtime <= 3.0 {
                    // Late eating disrupts sleep quality
                    let lateEatingPenalty = (3.0 - hoursUntilBedtime) / 3.0 * 0.8
                    crossTalkEffect -= lateEatingPenalty * CrossTalkConstants.circadianMetabolicStrength
                }
            }
        }

        // 3. Circadian Alignment → Metabolic Efficiency
        if let sleepTiming = circadianScore.getComponent("sleep_timing") {
            // Good sleep timing improves metabolic function
            if sleepTiming.value >= 5.0 {
                crossTalkEffect += 0.6 * CrossTalkConstants.circadianMetabolicStrength
            } else if sleepTiming.value <= 3.0 {
                crossTalkEffect -= 0.4 * CrossTalkConstants.circadianMetabolicStrength
            }
        }

        // 4. Light Exposure → Metabolic Hormones
        if let lightExposureComponent = circadianScore.getComponent("light_exposure") {
            // Morning light exposure optimizes metabolic hormones
            if lightExposureComponent.value >= 5.0 {
                crossTalkEffect += 0.5 * CrossTalkConstants.circadianMetabolicStrength
            } else if lightExposureComponent.value <= 2.5 {
                crossTalkEffect -= 0.3 * CrossTalkConstants.circadianMetabolicStrength
            }
        }

        // 5. Fasting Rhythm → Circadian Reinforcement
        if let fastingRhythm = metabolicScore.getComponent("fasting_rhythm") {
            // Good fasting patterns reinforce circadian rhythm
            if fastingRhythm.value >= 5.0 {
                crossTalkEffect += 0.4 * CrossTalkConstants.circadianMetabolicStrength
            }
        }

        return clamp(crossTalkEffect, min: -2.0, max: 2.0)
    }

    /// Calculate neural ↔ circadian cross-talk (cognitive rhythm modulation)
    private func calculateNeuralCircadianCrossTalk(
        neuralScore: PillarScore,
        circadianScore: PillarScore
    ) -> Double {

        var crossTalkEffect: Double = 0.0

        // 1. Circadian Rhythm → Cognitive Performance
        if let sleepQuality = circadianScore.getComponent("sleep_quality") {
            // Good sleep quality enhances cognitive performance
            if sleepQuality.value >= 5.0 {
                crossTalkEffect += 0.8 * CrossTalkConstants.neuralCircadianStrength
            } else if sleepQuality.value <= 3.0 {
                crossTalkEffect -= 0.8 * CrossTalkConstants.neuralCircadianStrength
            }
        }

        // 2. Chronotype Alignment → Peak Cognitive Windows
        let currentHour = Calendar.current.component(.hour, from: Date())
        let isInOptimalCognitiveWindow = isCurrentlyInPeakCognitiveWindow(hour: currentHour)

        if let chronotypeAlignment = circadianScore.getComponent("chronotype_alignment") {
            if isInOptimalCognitiveWindow && chronotypeAlignment.value >= 4.0 {
                crossTalkEffect += 0.6 * CrossTalkConstants.neuralCircadianStrength
            } else if !isInOptimalCognitiveWindow {
                crossTalkEffect -= 0.3 * CrossTalkConstants.neuralCircadianStrength
            }
        }

        // 3. Cognitive Load → Sleep Need
        if let cognitiveLoad = neuralScore.getComponent("cognitive_load") {
            // High cognitive load increases sleep pressure
            if cognitiveLoad.value <= 2.5 {
                // Cognitive overload makes it harder to wind down
                crossTalkEffect -= 0.4 * CrossTalkConstants.neuralCircadianStrength
            }
        }

        // 4. Weekly Consistency → Neural Recovery
        if let weeklyConsistency = circadianScore.getComponent("weekly_consistency") {
            // Consistent sleep schedule optimizes neural recovery cycles
            if weeklyConsistency.value >= 5.0 {
                crossTalkEffect += 0.5 * CrossTalkConstants.neuralCircadianStrength
            } else if weeklyConsistency.value <= 3.0 {
                crossTalkEffect -= 0.3 * CrossTalkConstants.neuralCircadianStrength
            }
        }

        // 5. Focus Sessions → Sleep Drive
        if let focusCapacity = neuralScore.getComponent("focus_capacity") {
            // Good focus sessions during the day improve sleep drive
            if focusCapacity.value >= 5.0 {
                crossTalkEffect += 0.3 * CrossTalkConstants.neuralCircadianStrength
            }
        }

        return clamp(crossTalkEffect, min: -2.0, max: 2.0)
    }

    /// Calculate light → dopamine cross-talk (direct neurochemical pathway)
    private func calculateLightDopamineCrossTalk(
        lightExposure: LightExposure?,
        neuralScore: PillarScore
    ) -> Double {

        guard let lightExposure = lightExposure else {
            return -0.3 * CrossTalkConstants.lightDopamineStrength // Penalty for no light data
        }

        var crossTalkEffect: Double = 0.0

        // 1. Morning Light → Dopamine Boost (Huberman Lab research)
        let morningMinutes = Double(lightExposure.morningLightMinutes)
        let intensityMultiplier = lightExposure.morningLightIntensity.effectivenessMultiplier
        let effectiveMorningLight = morningMinutes * intensityMultiplier

        if effectiveMorningLight >= CrossTalkConstants.optimalLightDopamineMinutes {
            crossTalkEffect += CrossTalkConstants.morningLightDopamineBonus * CrossTalkConstants.lightDopamineStrength
        } else if effectiveMorningLight >= 10.0 {
            let partialBonus = (effectiveMorningLight / CrossTalkConstants.optimalLightDopamineMinutes) *
                               CrossTalkConstants.morningLightDopamineBonus
            crossTalkEffect += partialBonus * CrossTalkConstants.lightDopamineStrength
        }

        // 2. Natural Light → Enhanced Dopamine Sensitivity
        if lightExposure.naturalLightHours >= 1.0 {
            crossTalkEffect += 0.3 * CrossTalkConstants.lightDopamineStrength
        }

        // 3. Evening Light → Dopamine Disruption
        if lightExposure.eveningLightCutoff != nil {
            let hoursBeforeBedtime = estimatedHoursUntilBedtime()
            if hoursBeforeBedtime <= 2.0 {
                crossTalkEffect += CrossTalkConstants.eveningLightDopaminePenalty * CrossTalkConstants.lightDopamineStrength
            }
        }

        // 4. Light Quality → Dopamine Response
        switch lightExposure.morningLightIntensity {
        case .natural:
            crossTalkEffect += 0.2 * CrossTalkConstants.lightDopamineStrength
        case .bright:
            crossTalkEffect += 0.1 * CrossTalkConstants.lightDopamineStrength
        case .moderate, .dim:
            crossTalkEffect -= 0.1 * CrossTalkConstants.lightDopamineStrength
        }

        // Apply confidence weighting
        crossTalkEffect *= lightExposure.confidence

        return clamp(crossTalkEffect, min: -1.5, max: 1.5)
    }

    // MARK: - Helper Methods

    /// Estimate hours until bedtime based on user preferences
    private func estimatedHoursUntilBedtime() -> Double {
        let now = Date()
        let calendar = Calendar.current

        // For simplicity, assume 22:00 bedtime (would use UserPreferencesManager in full implementation)
        let bedtimeHour = 22
        let bedtimeMinute = 0

        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)

        let currentMinutes = currentHour * 60 + currentMinute
        let bedtimeMinutes = bedtimeHour * 60 + bedtimeMinute

        var hoursUntilBedtime: Double

        if currentMinutes <= bedtimeMinutes {
            hoursUntilBedtime = Double(bedtimeMinutes - currentMinutes) / 60.0
        } else {
            // Past bedtime - calculate until next day's bedtime
            hoursUntilBedtime = Double(24 * 60 - currentMinutes + bedtimeMinutes) / 60.0
        }

        return hoursUntilBedtime
    }

    /// Check if current time is in peak cognitive performance window
    private func isCurrentlyInPeakCognitiveWindow(hour: Int) -> Bool {
        // Most people have peak cognitive performance 9 AM - 1 PM and 3 PM - 5 PM
        return (hour >= 9 && hour <= 13) || (hour >= 15 && hour <= 17)
    }

    /// Apply individual user sensitivity multipliers
    func applySensitivityMultipliers(_ baseCrossTalk: CrossTalkEffects, using weights: CrossTalkWeights) -> CrossTalkEffects {
        return CrossTalkEffects.calculateTotal(
            metabolicNeural: baseCrossTalk.metabolicNeural * weights.metabolicNeuralWeight,
            circadianMetabolic: baseCrossTalk.circadianMetabolic * weights.circadianMetabolicWeight,
            neuralCircadian: baseCrossTalk.neuralCircadian * weights.neuralCircadianWeight,
            lightDopamine: baseCrossTalk.lightDopamine * weights.lightDopamineWeight
        )
    }
}

// MARK: - Extensions

extension CrossTalkEngine {
    /// Generate insights about cross-talk effects
    func generateCrossTalkInsights(from effects: CrossTalkEffects) -> [LightExposureInsight] {
        var insights: [LightExposureInsight] = []

        // Strong positive metabolic-neural interaction
        if effects.metabolicNeural >= 0.8 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Glucose-Dopamine Synergy!",
                description: "Your stable glucose levels are supporting excellent cognitive performance.",
                actionText: nil,
                priority: 4
            ))
        }

        // Strong negative metabolic-neural interaction
        if effects.metabolicNeural <= -0.8 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .warning,
                title: "Glucose-Cognitive Disruption",
                description: "Poor glucose stability is impairing your cognitive performance.",
                actionText: "Focus on meal quality and timing for better focus",
                priority: 2
            ))
        }

        // Strong positive circadian-metabolic interaction
        if effects.circadianMetabolic >= 0.8 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Perfect Metabolic Rhythm!",
                description: "Your meal timing is perfectly aligned with your circadian rhythm.",
                actionText: nil,
                priority: 4
            ))
        }

        // Strong negative circadian-metabolic interaction
        if effects.circadianMetabolic <= -0.8 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Meal Timing Disrupting Sleep",
                description: "Late eating is likely affecting your sleep quality tonight.",
                actionText: "Eat dinner 3+ hours before bedtime",
                priority: 2
            ))
        }

        // Strong light-dopamine boost
        if effects.lightDopamine >= 0.6 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Light-Dopamine Boost Active!",
                description: "Morning light exposure is enhancing your dopamine function.",
                actionText: nil,
                priority: 4
            ))
        }

        // Poor light-dopamine interaction
        if effects.lightDopamine <= -0.5 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Missing Light-Dopamine Connection",
                description: "Insufficient morning light exposure is limiting your dopamine function.",
                actionText: "Get 20+ minutes of morning sunlight",
                priority: 2
            ))
        }

        return insights
    }
}

// MARK: - Debug Extensions

extension CrossTalkEngine {
    /// Get detailed breakdown of cross-talk calculations for debugging
    func getDetailedCrossTalkBreakdown(
        metabolicScore: PillarScore,
        circadianScore: PillarScore,
        neuralScore: PillarScore,
        lightExposure: LightExposure?,
        recentMeals: [EnhancedMealEntry]
    ) -> [String: Any] {

        return [
            "metabolic_neural_details": [
                "glucose_stability_effect": metabolicScore.getComponent("glucose_stability")?.value ?? 0,
                "recent_meal_quality": recentMeals.first?.mealQuality ?? 0,
                "cognitive_load_impact": neuralScore.getComponent("cognitive_load")?.value ?? 0
            ],
            "circadian_metabolic_details": [
                "meal_timing_score": metabolicScore.getComponent("meal_timing")?.value ?? 0,
                "sleep_timing_effect": circadianScore.getComponent("sleep_timing")?.value ?? 0,
                "light_exposure_impact": circadianScore.getComponent("light_exposure")?.value ?? 0
            ],
            "neural_circadian_details": [
                "sleep_quality_effect": circadianScore.getComponent("sleep_quality")?.value ?? 0,
                "cognitive_window_alignment": isCurrentlyInPeakCognitiveWindow(hour: Calendar.current.component(.hour, from: Date())),
                "weekly_consistency": circadianScore.getComponent("weekly_consistency")?.value ?? 0
            ],
            "light_dopamine_details": [
                "morning_light_minutes": lightExposure?.morningLightMinutes ?? 0,
                "light_intensity": lightExposure?.morningLightIntensity.rawValue ?? "none",
                "natural_light_hours": lightExposure?.naturalLightHours ?? 0,
                "evening_cutoff_hours": lightExposure != nil ? estimatedHoursUntilBedtime() : 0
            ]
        ]
    }
}