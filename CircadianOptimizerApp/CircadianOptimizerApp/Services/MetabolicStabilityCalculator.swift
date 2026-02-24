import Foundation
import HealthKit

// MARK: - Metabolic Stability Calculator

/// Calculates metabolic stability pillar score based on meal patterns, glucose estimation, and metabolic rhythms
class MetabolicStabilityCalculator {

    // MARK: - Dependencies
    private let mealDataService: MealDataServiceProtocol
    private let healthKitManager: HealthKitManager
    private let userPreferencesManager: UserPreferencesManager

    // MARK: - Configuration
    private struct MetabolicConstants {
        static let baselineGlucose: Double = 90.0  // mg/dL baseline
        static let maxGlucoseSpike: Double = 140.0 // mg/dL danger zone
        static let idealMealGap: Double = 3.0      // hours between meals
        static let maxMealGap: Double = 6.0        // hours max gap
        static let digestiveWindow: Double = 2.0   // hours for glucose spike
        static let metabolicFastingBonus: Double = 12.0 // hours for fasting bonus

        // Hydration constants
        static let optimalHydrationTarget: Double = 2000.0 // ml per day baseline
        static let minHydrationTarget: Double = 1500.0     // ml minimum
        static let maxHydrationTarget: Double = 3500.0     // ml maximum healthy
        
        // Exercise constants
        static let optimalExerciseMinutes: Double = 30.0   // minutes per day
        static let minExerciseMinutes: Double = 20.0       // minimum effective dose

        // Component weights within metabolic pillar (adjusted to include hydration & exercise)
        static let glucoseStabilityWeight: Double = 0.30   // Reduced from 0.35
        static let mealTimingWeight: Double = 0.20         // Reduced from 0.25
        static let mealQualityWeight: Double = 0.15        // Reduced from 0.20
        static let fastingRhythmWeight: Double = 0.15      // Same
        static let hydrationWeight: Double = 0.10          // NEW: Hydration impact
        static let postMealMovementWeight: Double = 0.10   // Increased from 0.05 (now includes exercise)
        
        // ✅ Compile-time validation: weights must sum to 1.0
        static let totalWeight: Double = {
            let sum = glucoseStabilityWeight + mealTimingWeight + mealQualityWeight + 
                     fastingRhythmWeight + hydrationWeight + postMealMovementWeight
            assert(abs(sum - 1.0) < 0.001, "Metabolic pillar weights must sum to 1.0, got \(sum)")
            return sum
        }()
    }

    init(
        mealDataService: MealDataServiceProtocol = MealDataService.shared,
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared
    ) {
        self.mealDataService = mealDataService
        self.healthKitManager = healthKitManager
        self.userPreferencesManager = userPreferencesManager
        
        // ✅ Trigger compile-time weight validation
        _ = MetabolicConstants.totalWeight
    }

    // MARK: - Main Calculation

    /// Calculate metabolic stability score for today or simulated time
    /// - Parameter simulatedTime: Optional time to simulate calculation for. If nil, uses current time.
    func calculateMetabolicStability(simulatedTime: Date? = nil) async throws -> PillarScore {
        let currentTime = simulatedTime ?? Date()
        let startTime = currentTime

        AppLogger.debug("🍽️ Starting metabolic stability calculation", category: .metabolic)

        // Get today's meal data (use simulated time if provided)
        let today = Calendar.current.startOfDay(for: currentTime)
        let meals = try await mealDataService.getMeals(for: today)

        // Get user's circadian rhythm preferences
        let wakeTime = userPreferencesManager.wakeTime
        let sleepTime = userPreferencesManager.sleepTime

        AppLogger.debug("📊 [INPUT] Meals today: \(meals.count), Wake: \(DateFormatter.localizedString(from: wakeTime, dateStyle: .none, timeStyle: .short)), Sleep: \(DateFormatter.localizedString(from: sleepTime, dateStyle: .none, timeStyle: .short))", category: .metabolic)

        // Calculate individual components (pass simulated time for time-dependent calculations)
        AppLogger.debug("🔄 [PROCESS] Calculating glucose stability component", category: .metabolic)
        let glucoseStability = await calculateGlucoseStability(meals: meals, currentTime: currentTime)
        AppLogger.debug("🔄 [PROCESS] Calculating meal timing component", category: .metabolic)
        let mealTiming = calculateMealTiming(meals: meals, wakeTime: wakeTime, sleepTime: sleepTime, currentTime: currentTime)
        AppLogger.debug("🔄 [PROCESS] Calculating meal quality component", category: .metabolic)
        let mealQuality = calculateMealQuality(meals: meals)
        AppLogger.debug("🔄 [PROCESS] Calculating fasting rhythm component", category: .metabolic)
        let fastingRhythm = calculateFastingRhythm(meals: meals, wakeTime: wakeTime, sleepTime: sleepTime, currentTime: currentTime)
        AppLogger.debug("🔄 [PROCESS] Calculating hydration component", category: .metabolic)
        let hydration = calculateHydration(wakeTime: wakeTime, sleepTime: sleepTime, currentTime: currentTime)
        AppLogger.debug("🔄 [PROCESS] Calculating post-meal movement & exercise component", category: .metabolic)
        let postMealMovement = await calculatePostMealMovementAndExercise(meals: meals, currentTime: currentTime)

        AppLogger.debug("📊 Component scores - Glucose: \(String(format: "%.2f", glucoseStability.value)), Timing: \(String(format: "%.2f", mealTiming.value)), Quality: \(String(format: "%.2f", mealQuality.value)), Fasting: \(String(format: "%.2f", fastingRhythm.value)), Hydration: \(String(format: "%.2f", hydration.value)), Movement: \(String(format: "%.2f", postMealMovement.value))", category: .metabolic)

        // Create component scores
        let components: [ComponentScore] = [
            ComponentScore(
                name: "glucose_stability",
                value: glucoseStability.value,
                weight: MetabolicConstants.glucoseStabilityWeight,
                description: glucoseStability.description,
                dataSource: "meal_analysis"
            ),
            ComponentScore(
                name: "meal_timing",
                value: mealTiming.value,
                weight: MetabolicConstants.mealTimingWeight,
                description: mealTiming.description,
                dataSource: "meal_timestamps"
            ),
            ComponentScore(
                name: "meal_quality",
                value: mealQuality.value,
                weight: MetabolicConstants.mealQualityWeight,
                description: mealQuality.description,
                dataSource: "meal_quality_ratings"
            ),
            ComponentScore(
                name: "fasting_rhythm",
                value: fastingRhythm.value,
                weight: MetabolicConstants.fastingRhythmWeight,
                description: fastingRhythm.description,
                dataSource: "meal_gap_analysis"
            ),
            ComponentScore(
                name: "hydration",
                value: hydration.value,
                weight: MetabolicConstants.hydrationWeight,
                description: hydration.description,
                dataSource: "hydration_tracking"
            ),
            ComponentScore(
                name: "post_meal_movement",
                value: postMealMovement.value,
                weight: MetabolicConstants.postMealMovementWeight,
                description: postMealMovement.description,
                dataSource: "activity_data"
            )
        ]

        // ✅ Validate weight totals sum to 1.0
        let totalWeight = components.reduce(0.0) { $0 + $1.weight }
        assert(abs(totalWeight - 1.0) < 0.001, "Metabolic pillar weights must sum to 1.0, got \(totalWeight)")
        if abs(totalWeight - 1.0) >= 0.001 {
            AppLogger.error("⚠️ [VALIDATION] Metabolic pillar weights sum to \(String(format: "%.3f", totalWeight)), expected 1.0", category: .metabolic)
        }
        
        // Calculate weighted score
        let rawScore = components.reduce(0) { $0 + ($1.value * $1.weight) }
        var clampedScore = clampToEnergyRange(rawScore)

        // ✅ REMOVED: Past bedtime penalty - energy score reflects actual metabolic state
        // Late-night eating may be problematic for sleep, but if user has eaten, metabolic processes
        // are active. The problematic nature is tracked via sleep quality metrics, not energy score reduction.

        // Apply metabolic pillar weight
        let weightedContribution = clampedScore * EnergyPillar.metabolic.defaultWeight

        // Calculate confidence based on data availability
        let confidence = calculateConfidence(meals: meals, components: components)

        let processingTime = Date().timeIntervalSince(startTime) * 1000

        AppLogger.success("✅ [OUTPUT] Metabolic stability - Score: \(String(format: "%.2f", clampedScore)), Weighted: \(String(format: "%.3f", weightedContribution)), Confidence: \(String(format: "%.2f", confidence)) in \(String(format: "%.1f", processingTime))ms", category: .metabolic)

        return PillarScore(
            rawScore: clampedScore,
            weightedContribution: weightedContribution,
            components: components,
            confidence: confidence,
            calculationMethod: "METABOLIC_STABILITY_V2"
        )
    }

    // MARK: - Component Calculations

    /// Calculate glucose stability based on estimated glucose responses
    private func calculateGlucoseStability(meals: [EnhancedMealEntry], currentTime: Date) async -> (value: Double, description: String) {
        guard !meals.isEmpty else {
            return (2.0, "No meals today - using baseline glucose assumption")
        }
        var totalGlucoseScore: Double = 0.0
        var totalWeight: Double = 0.0
        var maxSpike: Double = 0.0

        for meal in meals {
            let glucoseResponse = estimateGlucoseResponse(for: meal)
            let spikeScore = calculateSpikeScore(glucoseResponse.peakSpike)
            
        // ✅ RESEARCH-BASED: Weight recent meals based on glucose spike/crash timeline
        // Research: Glucose spikes 30-60min post-meal, peak fatigue 1-2h post-meal, recovery 2-3h
        // This models the actual energy impact timeline from meal consumption
        let hoursSinceMeal = currentTime.timeIntervalSince(meal.timestamp) / 3600
        let recencyWeight: Double
        if hoursSinceMeal <= 0.5 {
            recencyWeight = 5.0  // Very recent (within 30 min) - 5x weight (glucose spike beginning)
        } else if hoursSinceMeal <= 1.0 {
            recencyWeight = 4.5  // Recent (30-60 min) - 4.5x weight (peak glucose spike)
        } else if hoursSinceMeal <= 2.0 {
            recencyWeight = 3.5  // Recent (1-2 hours) - 3.5x weight (peak fatigue window, insulin response)
        } else if hoursSinceMeal <= 3.0 {
            recencyWeight = 2.0  // Somewhat recent (2-3 hours) - 2x weight (recovery phase)
        } else {
            recencyWeight = 1.0  // Older meals (>3 hours) - normal weight (back to baseline)
        }
            
            let weightedScore = spikeScore * recencyWeight
            totalGlucoseScore += weightedScore
            totalWeight += recencyWeight
            
            // ✅ Log post-meal movement impact for recent meals
            if meal.postMealMovement && hoursSinceMeal <= 2.0 {
                let spikeWithoutMovement = glucoseResponse.peakSpike / 0.75  // Reverse the 25% reduction
                AppLogger.debug("🍽️ [ENERGY_CACHE] [Metabolic] Post-meal walk detected for recent meal (within \(String(format: "%.1f", hoursSinceMeal))h) → Reduced glucose spike from \(String(format: "%.1f", spikeWithoutMovement)) to \(String(format: "%.1f", glucoseResponse.peakSpike)) mg/dL", category: .metabolic)
            }
            
            maxSpike = max(maxSpike, glucoseResponse.peakSpike)
        }

        let weightedAverageScore = totalWeight > 0 ? totalGlucoseScore / totalWeight : 3.0
        
        AppLogger.debug("🍽️ [ENERGY_CACHE] [Metabolic] Glucose stability: weighted avg=\(String(format: "%.2f", weightedAverageScore)), maxSpike=\(String(format: "%.1f", maxSpike)) mg/dL from \(meals.count) meals (recent meals weighted more heavily)", category: .metabolic)

        let description: String
        if maxSpike < 120 {
            description = "Excellent glucose stability - minimal spikes"
        } else if maxSpike < 130 {
            description = "Good glucose control - moderate responses"
        } else if maxSpike < 140 {
            description = "Acceptable glucose responses - room for improvement"
        } else {
            description = "High glucose spikes detected - consider meal timing/quality"
        }

        return (clampToEnergyRange(weightedAverageScore), description)
    }

    /// Calculate meal timing score based on circadian rhythm
    private func calculateMealTiming(
        meals: [EnhancedMealEntry],
        wakeTime: Date,
        sleepTime: Date,
        currentTime: Date
    ) -> (value: Double, description: String) {

        guard !meals.isEmpty else {
            return (2.0, "No meals today - timing score unavailable")
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        let todayWake = calendar.date(bySettingHour: calendar.component(.hour, from: wakeTime),
                                    minute: calendar.component(.minute, from: wakeTime),
                                    second: 0, of: today) ?? today
        let todaySleep = calendar.date(bySettingHour: calendar.component(.hour, from: sleepTime),
                                     minute: calendar.component(.minute, from: sleepTime),
                                     second: 0, of: today) ?? today.addingTimeInterval(22 * 3600)

        var timingScore: Double = 6.0
        var issues: [String] = []

        // Check first meal timing (should be within 2 hours of wake)
        if let firstMeal = meals.first {
            let hoursAfterWake = firstMeal.timestamp.timeIntervalSince(todayWake) / 3600
            if hoursAfterWake < 0.5 {
                timingScore -= 0.5 // Too soon after waking
                issues.append("first meal too early")
            } else if hoursAfterWake > 3.0 {
                timingScore -= 1.0 // Delayed eating
                issues.append("delayed first meal")
            }
        }

        // Check last meal timing (should be 3+ hours before sleep)
        if let lastMeal = meals.last {
            let hoursBeforeSleep = todaySleep.timeIntervalSince(lastMeal.timestamp) / 3600
            
            // ✅ FIX: Check if meal is AFTER bedtime - severe penalty
            if hoursBeforeSleep < 0 {
                // Meal is AFTER bedtime - severe circadian disruption
                let minutesAfterBedtime = abs(hoursBeforeSleep * 60)
                if minutesAfterBedtime <= 30 {
                    timingScore -= 2.0 // Meal within 30 min of bedtime
                    issues.append("meal after bedtime - disrupts circadian rhythm")
                } else if minutesAfterBedtime <= 60 {
                    timingScore -= 2.5 // Meal 30-60 min after bedtime
                    issues.append("meal well after bedtime - severe circadian disruption")
                } else {
                    timingScore -= 3.0 // Meal 60+ min after bedtime
                    issues.append("meal very late after bedtime - major circadian disruption")
                }
            } else if hoursBeforeSleep < 2.0 {
                timingScore -= 1.5 // Late eating penalty (within 2 hours of bedtime)
                issues.append("late dinner")
            } else if hoursBeforeSleep > 6.0 {
                timingScore -= 0.5 // Very early dinner
                issues.append("very early dinner")
            }
        }

        // Check meal spacing (3-4 hours ideal)
        if meals.count > 1 {
            for i in 1..<meals.count {
                let gap = meals[i].timestamp.timeIntervalSince(meals[i-1].timestamp) / 3600
                if gap < 2.0 {
                    timingScore -= 0.3 // Too frequent eating
                    issues.append("meals too close")
                } else if gap > 6.0 {
                    timingScore -= 0.4 // Too much gap
                    issues.append("long meal gaps")
                }
            }
        }

        let finalScore = clampToEnergyRange(timingScore)

        let description: String
        if issues.isEmpty {
            description = "Excellent meal timing - well-aligned with circadian rhythm"
        } else {
            description = "Meal timing issues: \(issues.joined(separator: ", "))"
        }

        return (finalScore, description)
    }

    /// Calculate meal quality score
    private func calculateMealQuality(meals: [EnhancedMealEntry]) -> (value: Double, description: String) {
        guard !meals.isEmpty else {
            return (3.0, "No meals today - quality score unavailable")
        }

        let qualityScores = meals.map { Double($0.mealQuality) }
        let averageQuality = qualityScores.reduce(0, +) / Double(qualityScores.count)

        // Convert 1-5 scale to 0-6 energy scale
        let energyScore = (averageQuality - 1.0) * (6.0 / 4.0)

        let description: String
        if averageQuality >= 4.5 {
            description = "Excellent meal quality - nutrient-dense choices"
        } else if averageQuality >= 3.5 {
            description = "Good meal quality - mostly healthy choices"
        } else if averageQuality >= 2.5 {
            description = "Moderate meal quality - room for improvement"
        } else {
            description = "Poor meal quality - focus on nutrient density"
        }

        return (clampToEnergyRange(energyScore), description)
    }

    /// Calculate fasting rhythm score
    private func calculateFastingRhythm(
        meals: [EnhancedMealEntry],
        wakeTime: Date,
        sleepTime: Date,
        currentTime: Date
    ) -> (value: Double, description: String) {

        guard meals.count >= 2 else {
            return (3.0, "Insufficient meals to assess fasting rhythm")
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        let _ = calendar.date(bySettingHour: calendar.component(.hour, from: wakeTime),
                                    minute: calendar.component(.minute, from: wakeTime),
                                    second: 0, of: today) ?? today

        let firstMeal = meals.first!.timestamp
        let lastMeal = meals.last!.timestamp

        // Calculate overnight fast
        let yesterdayLastMeal = lastMeal.addingTimeInterval(-24 * 3600) // Estimate
        let overnightFast = firstMeal.timeIntervalSince(yesterdayLastMeal) / 3600

        // Calculate eating window
        let eatingWindow = lastMeal.timeIntervalSince(firstMeal) / 3600

        var fastingScore: Double = 3.0

        // Overnight fasting bonus
        if overnightFast >= 12 {
            fastingScore += 1.5
        } else if overnightFast >= 10 {
            fastingScore += 0.8
        }

        // Eating window assessment
        if eatingWindow <= 8 {
            fastingScore += 1.0 // Time-restricted eating bonus
        } else if eatingWindow <= 12 {
            fastingScore += 0.5
        } else if eatingWindow > 16 {
            fastingScore -= 0.5 // Extended eating window
        }

        let description: String
        if overnightFast >= 12 && eatingWindow <= 10 {
            description = "Excellent fasting rhythm - optimal metabolic windows"
        } else if overnightFast >= 10 {
            description = "Good fasting patterns - supporting metabolic health"
        } else {
            description = "Consider extending overnight fast for better metabolic rhythm"
        }

        return (clampToEnergyRange(fastingScore), description)
    }

    /// Calculate hydration score based on water intake
    private func calculateHydration(wakeTime: Date, sleepTime: Date, currentTime: Date) -> (value: Double, description: String) {
        let hydrationManager = HydrationManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        // ✅ FIX: Calculate total intake up to the simulated time, not the entire day
        // This ensures that when calculating for hour 2 (2 AM), we don't include hydration from hour 8 (8 AM)
        let allLogs = hydrationManager.getHydrationLogs(for: today)
        let logsUpToTime = allLogs.filter { $0.timestamp <= currentTime }
        let totalIntake = Double(logsUpToTime.reduce(0) { $0 + $1.amount }) // in ml
        
        // Calculate optimal target based on wake hours (more hours = more water needed)
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let wakeHours = sleepHour > wakeHour ? Double(sleepHour - wakeHour) : Double(24 - wakeHour + sleepHour)
        
        // Adjust target based on wake hours (assume 125ml per wake hour as baseline)
        let dynamicTarget = max(MetabolicConstants.minHydrationTarget, min(wakeHours * 125.0, MetabolicConstants.maxHydrationTarget))
        
        // ✅ RESEARCH-BASED: Progressive dehydration penalty model
        // Research: 1% dehydration = reduced alertness, 2% = significant cognitive decline, 3%+ = severe fatigue
        // Model: Estimate dehydration % based on intake vs target, apply progressive penalty
        let hydrationPercent = totalIntake / dynamicTarget
        var hydrationScore: Double = 3.0
        
        if hydrationPercent >= 1.0 {
            // Optimal hydration (100%+)
            hydrationScore = 6.0
        } else if hydrationPercent >= 0.9 {
            // Excellent hydration (90-100%) - minimal impact
            hydrationScore = 5.5
        } else if hydrationPercent >= 0.75 {
            // Good hydration (75-90%) - slight impact
            hydrationScore = 5.0
        } else if hydrationPercent >= 0.50 {
            // Moderate hydration (50-75%) - ~1% dehydration equivalent, reduced alertness
            hydrationScore = 4.0
        } else if hydrationPercent >= 0.25 {
            // Low hydration (25-50%) - ~2% dehydration equivalent, significant cognitive decline
            hydrationScore = 2.5
        } else {
            // Critical low hydration (<25%) - ~3%+ dehydration equivalent, severe fatigue
            hydrationScore = 1.5
        }
        
        // Bonus for consistent hydration (multiple small drinks vs chugging)
        let logsUpToTimeCount = logsUpToTime.count
        if logsUpToTimeCount >= 6 && totalIntake >= dynamicTarget * 0.75 {
            hydrationScore += 0.5 // Consistent sipping bonus
        }
        
        // Calculate progress percentage based on intake vs target (hydrationPercent already calculated above)
        let progressPercent = Int(hydrationPercent * 100)
        
        let description: String
        if totalIntake >= dynamicTarget {
            description = "Excellent hydration (\(progressPercent)%) - optimal metabolic function"
        } else if totalIntake >= dynamicTarget * 0.75 {
            description = "Good hydration (\(progressPercent)%) - supporting metabolism"
        } else if totalIntake >= dynamicTarget * 0.50 {
            description = "Moderate hydration (\(progressPercent)%) - drink more water"
        } else {
            description = "⚠️ Low hydration (\(progressPercent)%) - affects glucose metabolism & cognition"
        }
        
        return (clampToEnergyRange(hydrationScore), description)
    }
    
    /// Calculate post-meal movement and exercise score (combines both)
    private func calculatePostMealMovementAndExercise(meals: [EnhancedMealEntry], currentTime: Date) async -> (value: Double, description: String) {
        var totalScore: Double = 0.0
        var components = 0
        
        // Component 1: Post-meal movement (40% of this component)
        if !meals.isEmpty {
        var totalMovementScore: Double = 0.0
        var assessedMeals = 0

        for meal in meals {
            if meal.postMealMovement {
                    totalMovementScore += 6.0 // Good manual tracking
                assessedMeals += 1
            } else {
                    // Check HealthKit for activity within 30 minutes post-meal
                let movementDetected = await checkPostMealActivity(mealTime: meal.timestamp)
                if movementDetected {
                        totalMovementScore += 5.0 // Detected movement
                } else {
                        totalMovementScore += 2.0 // No movement
                }
                assessedMeals += 1
            }
        }

            let postMealScore = assessedMeals > 0 ? totalMovementScore / Double(assessedMeals) : 3.0
            totalScore += postMealScore * 0.4
            components += 1
        }
        
        // Component 2: Overall daily exercise (60% of this component)
        let exerciseScore = await calculateExerciseScore()
        totalScore += exerciseScore.value * 0.6
        components += 1
        
        let averageScore = components > 0 ? totalScore / Double(components) : 3.0
        
        // Generate description
        let description: String
        let movementMeals = meals.filter { $0.postMealMovement }.count
        let exerciseMinutes = Int(healthKitManager.todayExerciseDuration / 60)
        
        if movementMeals >= meals.count && exerciseMinutes >= Int(MetabolicConstants.optimalExerciseMinutes) {
            description = "Excellent activity - post-meal movement (\(movementMeals)/\(meals.count)) + \(exerciseMinutes)min exercise"
        } else if exerciseMinutes >= Int(MetabolicConstants.minExerciseMinutes) {
            description = "Good activity - \(exerciseMinutes)min exercise, consider more post-meal walks"
        } else if movementMeals >= meals.count / 2 {
            description = "Good post-meal movement (\(movementMeals)/\(meals.count)), add structured exercise"
        } else {
            description = "⚠️ Low activity - add post-meal walks and daily exercise for glucose control"
        }

        return (clampToEnergyRange(averageScore), description)
    }
    
    /// Calculate exercise score from HealthKit and FocusBlocks
    private func calculateExerciseScore() async -> (value: Double, description: String) {
        let exerciseMinutes = healthKitManager.todayExerciseDuration / 60
        
        var score: Double = 3.0 // Baseline
        
        if exerciseMinutes >= MetabolicConstants.optimalExerciseMinutes {
            score = 6.0 // Optimal
        } else if exerciseMinutes >= MetabolicConstants.minExerciseMinutes {
            score = 5.0 // Good
        } else if exerciseMinutes >= 10 {
            score = 4.0 // Moderate
        } else if exerciseMinutes > 0 {
            score = 3.5 // Some activity
        } else {
            score = 2.0 // Sedentary
        }
        
        let description = "Exercise: \(Int(exerciseMinutes))min"
        return (score, description)
    }

    // MARK: - Helper Methods

    /// Estimate glucose response for a meal
    private func estimateGlucoseResponse(for meal: EnhancedMealEntry) -> GlucoseResponse {
        // Base spike estimation based on meal quality and size
        var baseSpike: Double = 100.0 // Start from baseline

        // Quality factor (lower quality = higher spike)
        let qualityMultiplier: Double
        switch meal.mealQuality {
        case 1: qualityMultiplier = 2.5  // Very processed/sugary
        case 2: qualityMultiplier = 2.0  // Processed
        case 3: qualityMultiplier = 1.5  // Mixed
        case 4: qualityMultiplier = 1.2  // Good
        case 5: qualityMultiplier = 1.0  // Excellent
        default: qualityMultiplier = 1.5
        }

        // Size factor
        let sizeMultiplier: Double
        switch meal.estimatedSize {
        case .small: sizeMultiplier = 0.8
        case .medium: sizeMultiplier = 1.0
        case .large: sizeMultiplier = 1.4
        }

        // Movement factor
        // ✅ INCREASED: Post-meal walks reduce glucose spikes by 25% (research shows 20-30% reduction)
        // This reflects the significant impact of post-meal movement on glucose metabolism
        let movementMultiplier = meal.postMealMovement ? 0.75 : 1.0  // 25% reduction (was 15%)

        let estimatedPeak = baseSpike + (40 * qualityMultiplier * sizeMultiplier * movementMultiplier)

        return GlucoseResponse(
            peakSpike: estimatedPeak, // Raw mg/dL value for spike score calculation
            currentLevel: 0.5, // Baseline level
            timeToBaseline: 3.0, // 3 hours to baseline
            movementEffect: meal.postMealMovement ? 0.25 : 0.0 // ✅ UPDATED: 25% reduction (was 15%)
        )
    }

    /// Calculate spike score (higher spike = lower score)
    private func calculateSpikeScore(_ spike: Double) -> Double {
        if spike <= 110 {
            return 6.0
        } else if spike <= 120 {
            return 5.0
        } else if spike <= 130 {
            return 4.0
        } else if spike <= 140 {
            return 3.0
        } else if spike <= 160 {
            return 2.0
        } else {
            return 1.0
        }
    }

    /// Calculate stability score from glucose spike
    private func calculateStabilityFromSpike(_ spike: Double) -> Double {
        return max(0.0, (160.0 - spike) / 60.0) // Normalized 0-1 scale
    }

    /// Check for post-meal activity using HealthKit data
    private func checkPostMealActivity(mealTime: Date) async -> Bool {
        // Check for steps in 30-minute window post-meal
        let endTime = mealTime.addingTimeInterval(30 * 60)

        // For now, assume no movement detection since HealthKit integration is not implemented
        // In full implementation, this would check HealthKit step data
        return false
    }

    /// Calculate confidence based on data availability
    private func calculateConfidence(meals: [EnhancedMealEntry], components: [ComponentScore]) -> Double {
        var confidence: Double = 0.3 // Base confidence

        if !meals.isEmpty {
            confidence += 0.3
        }

        if meals.count >= 3 {
            confidence += 0.2 // Full day of meals
        }

        if meals.allSatisfy({ $0.mealQuality > 0 }) {
            confidence += 0.1 // Quality data available
        }

        let movementMeals = meals.filter { $0.postMealMovement }.count
        if movementMeals > 0 {
            confidence += 0.1 // Movement tracking
        }

        return min(confidence, 1.0)
    }
}

// MARK: - Extensions

extension MetabolicStabilityCalculator {
    /// Get metabolic insights based on current stability score
    func generateMetabolicInsights(from pillarScore: PillarScore) -> [LightExposureInsight] {
        var insights: [LightExposureInsight] = []

        // Generate insights based on component scores
        for component in pillarScore.components {
            if component.value < 3.0 {
                let insight = createImprovementInsight(for: component)
                insights.append(insight)
            } else if component.value >= 5.0 {
                let insight = createPositiveInsight(for: component)
                insights.append(insight)
            }
        }

        return insights
    }

    private func createImprovementInsight(for component: ComponentScore) -> LightExposureInsight {
        switch component.name {
        case "glucose_stability":
            return LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Optimize Glucose Stability",
                description: "High glucose spikes detected. Consider meal quality improvements and post-meal movement.",
                actionText: "Try a 10-minute walk after meals",
                priority: 1
            )
        case "meal_timing":
            return LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Improve Meal Timing",
                description: "Meal timing could be better aligned with your circadian rhythm.",
                actionText: "Eat dinner 3+ hours before bedtime",
                priority: 2
            )
        case "meal_quality":
            return LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Enhance Meal Quality",
                description: "Focus on nutrient-dense, whole foods for better metabolic stability.",
                actionText: "Choose protein + fiber for next meal",
                priority: 1
            )
        default:
            return LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Metabolic Improvement Opportunity",
                description: component.description,
                actionText: nil,
                priority: 3
            )
        }
    }

    private func createPositiveInsight(for component: ComponentScore) -> LightExposureInsight {
        return LightExposureInsight(
            id: UUID(),
            type: .positive,
            title: "Great Metabolic Stability!",
            description: "Your \(component.name.replacingOccurrences(of: "_", with: " ")) is excellent. Keep it up!",
            actionText: nil,
            priority: 5
        )
    }
}