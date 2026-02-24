import Foundation

// MARK: - Mitochondrial Energy Engine

/// The main orchestration engine for the 3-pillar mitochondrial energy model
/// Coordinates all calculators, applies cross-talk effects, and provides final energy scores
class MitochondrialEnergyEngine {

    // MARK: - Dependencies
    private let metabolicCalculator: MetabolicStabilityCalculator
    private let circadianCalculator: CircadianAlignmentCalculator
    private let neuralCalculator: NeuralResourceCalculator
    private let crossTalkEngine: CrossTalkEngine
    private let adaptiveLearningEngine: AdaptiveCrossTalkLearningEngine
    private let lightExposureEstimator: LightExposureEstimator
    private let mealDataService: MealDataServiceProtocol
    private let energyCache: MitochondrialEnergyCache
    private let lifecycleManager: EnergyDataLifecycleManager

    // MARK: - Configuration
    private struct EngineConstants {
        static let cacheExpirationMinutes: Double = 2.0  // Reduced from 15 to 2 minutes for sleep debt sensitivity
        static let fallbackEnergyScore: Double = 3.0
        static let confidenceThreshold: Double = 0.4
        static let maxProcessingTimeSeconds: Double = 5.0
    }

    // MARK: - State
    private var lastCalculation: CellularEnergyResult?
    private var lastCalculationTime: Date?
    private let processingQueue = DispatchQueue(label: "mitochondrial.energy.processing", qos: .userInitiated)

    init(
        metabolicCalculator: MetabolicStabilityCalculator = MetabolicStabilityCalculator(),
        circadianCalculator: CircadianAlignmentCalculator = CircadianAlignmentCalculator(),
        neuralCalculator: NeuralResourceCalculator? = nil,
        lightExposureEstimator: LightExposureEstimator = LightExposureEstimator(),
        mealDataService: MealDataServiceProtocol = MealDataService.shared,
        energyCache: MitochondrialEnergyCache = MitochondrialEnergyCache.shared,
        lifecycleManager: EnergyDataLifecycleManager = EnergyDataLifecycleManager.shared,
        recoveryTrackingService: RecoveryTrackingService? = nil,
        focusBlockManager: FocusBlockManager? = nil
    ) {
        self.metabolicCalculator = metabolicCalculator
        self.circadianCalculator = circadianCalculator
        
        // ✅ Create NeuralResourceCalculator with recoveryTrackingService and focusBlockManager if provided
        self.neuralCalculator = neuralCalculator ?? NeuralResourceCalculator(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager
        )
        self.lightExposureEstimator = lightExposureEstimator
        self.mealDataService = mealDataService
        self.energyCache = energyCache
        self.lifecycleManager = lifecycleManager

        // Initialize cross-talk engine with personalized weights
        self.adaptiveLearningEngine = AdaptiveCrossTalkLearningEngine()
        let personalizedWeights = adaptiveLearningEngine.getCurrentWeights()
        self.crossTalkEngine = CrossTalkEngine(weights: personalizedWeights)

        // Test log to verify logging is working
        AppLogger.success("🚀 MitochondrialEnergyEngine initialized with debug logging enabled!", category: .mitochondrial)
        
        // ✅ Log if recovery tracking is enabled
        if recoveryTrackingService != nil {
            AppLogger.info("🧘 RecoveryTrackingService injected - active recovery tracking enabled", category: .mitochondrial)
        } else {
            AppLogger.debug("⚠️ RecoveryTrackingService not provided - active recovery will use baseline scores", category: .mitochondrial)
        }
        
        // ✅ Log if focus block manager is enabled
        if focusBlockManager != nil {
            AppLogger.info("📦 FocusBlockManager injected - recovery focus blocks will be tracked", category: .mitochondrial)
        } else {
            AppLogger.debug("⚠️ FocusBlockManager not provided - recovery focus blocks won't be tracked", category: .mitochondrial)
        }
    }

    // MARK: - Main Interface

    /// Calculate current energy score using the 3-pillar mitochondrial model
    func calculateEnergyScore(forceRefresh: Bool = false, simulatedTime: Date? = nil) async throws -> CellularEnergyResult {
        let startTime = simulatedTime ?? Date()

        AppLogger.info("🎯 Starting mitochondrial energy calculation", category: .mitochondrial)
        AppLogger.debug("📊 [INPUT] forceRefresh: \(forceRefresh), currentTime: \(startTime)", category: .mitochondrial)

        // Check intelligent cache if not forcing refresh and not simulating
        if !forceRefresh && simulatedTime == nil {
            let mealData = try await mealDataService.getAllMeals()
            let sleepDebt = HealthKitManager.shared.sleepDebt
            let activityLevel = 5.0 // Default activity level for caching
            let focusSession = false // Would come from focus block manager

            if let cached = energyCache.getCachedResult(
                for: startTime,
                mealData: mealData,
                sleepDebt: sleepDebt,
                activityLevel: activityLevel,
                focusSession: focusSession
            ) {
                AppLogger.success("⚡ Intelligent cache hit - returning cached result", category: .mitochondrial)
                return cached
            }
        }

        AppLogger.debug("🔄 Cache miss - performing fresh calculation", category: .mitochondrial)

        do {
            // Calculate energy with timeout protection
            AppLogger.debug("⏱️ Starting calculation with \(EngineConstants.maxProcessingTimeSeconds)s timeout", category: .performance)
            let result = try await withThrowingTaskGroup(of: CellularEnergyResult.self) { group in
                group.addTask {
                    try await self.performEnergyCalculation(startTime: startTime, simulatedTime: simulatedTime)
                }

                // Add timeout task
                group.addTask {
                    try await Task.sleep(for: .seconds(EngineConstants.maxProcessingTimeSeconds))
                    throw MitochondrialEngineError.calculationTimeout
                }

                // Return first completed result
                let result = try await group.next()!
                group.cancelAll()
                return result
            }

            let totalTime = Date().timeIntervalSince(startTime) * 1000
            AppLogger.success("✅ [OUTPUT] Energy calculation complete - Score: \(String(format: "%.2f", result.totalScore)) (\(result.percentage)%) in \(String(format: "%.1f", totalTime))ms", category: .mitochondrial)
            AppLogger.success("🏆 3-PILLAR SUMMARY: M[\(String(format: "%.2f", result.pillarBreakdown.metabolic.rawScore))→\(String(format: "%.3f", result.pillarBreakdown.metabolic.weightedContribution))] + C[\(String(format: "%.2f", result.pillarBreakdown.circadian.rawScore))→\(String(format: "%.3f", result.pillarBreakdown.circadian.weightedContribution))] + N[\(String(format: "%.2f", result.pillarBreakdown.neural.rawScore))→\(String(format: "%.3f", result.pillarBreakdown.neural.weightedContribution))] + CrossTalk[\(String(format: "%.3f", result.crossTalkEffects.totalEffect))] = \(String(format: "%.2f", result.totalScore))", category: .mitochondrial)

            // Store result in intelligent cache and memory management
            let mealData = try await mealDataService.getAllMeals()
            let sleepDebt = HealthKitManager.shared.sleepDebt
            let activityLevel = 5.0
            let focusSession = false

            energyCache.storeCachedResult(
                result,
                for: startTime,
                mealData: mealData,
                sleepDebt: sleepDebt,
                activityLevel: activityLevel,
                focusSession: focusSession,
                calculationTimeMs: totalTime
            )

            // Store in lifecycle management
            lifecycleManager.storeData(
                result,
                category: .crossTalkResults,
                identifier: "energy_result_\(Int(startTime.timeIntervalSince1970))",
                priority: .normal
            )

            // Legacy cache for backward compatibility
            cacheResult(result)
            return result

        } catch {
            AppLogger.error("❌ Mitochondrial calculation failed: \(error.localizedDescription)", category: .mitochondrial)
            // Fall back to TCM model if mitochondrial calculation fails
            return try await fallbackToTCMModel(error: error, startTime: startTime)
        }
    }

    /// Get energy score as legacy EnergyResult for backward compatibility
    func getLegacyEnergyResult(forceRefresh: Bool = false) async throws -> EnergyResult {
        let cellularResult = try await calculateEnergyScore(forceRefresh: forceRefresh)
        return cellularResult.toEnergyResult()
    }

    /// Process user feedback for adaptive learning
    func processFeedback(_ feedback: MitochondrialFeedback) async throws {
        try await adaptiveLearningEngine.learnFromFeedback(feedback)

        // Update cross-talk engine with new learned weights
        let updatedWeights = adaptiveLearningEngine.getCurrentWeights()
        // Note: In a full implementation, we'd reinitialize crossTalkEngine with new weights
        // For now, weights would be applied in the next calculation cycle
    }

    /// Get detailed energy insights and recommendations
    func getEnergyInsights() async throws -> [LightExposureInsight] {
        let energyResult = try await calculateEnergyScore()
        var insights: [LightExposureInsight] = []

        // Generate insights from each pillar
        insights.append(contentsOf: metabolicCalculator.generateMetabolicInsights(from: energyResult.pillarBreakdown.metabolic))
        insights.append(contentsOf: circadianCalculator.generateCircadianInsights(from: energyResult.pillarBreakdown.circadian))
        insights.append(contentsOf: neuralCalculator.generateNeuralInsights(from: energyResult.pillarBreakdown.neural))

        // Generate cross-talk insights
        insights.append(contentsOf: crossTalkEngine.generateCrossTalkInsights(from: energyResult.crossTalkEffects))

        // Sort by priority and return top insights
        return Array(insights.sorted { $0.priority < $1.priority }.prefix(5))
    }
    
    // MARK: - Simulated Time Calculation (For Baseline Generation)
    
    /// Calculate energy score for a simulated time with provided health data
    /// Used for baseline/optimal profile generation during onboarding
    /// This method temporarily injects data into managers, calculates, then restores
    /// - Parameters:
    ///   - simulatedTime: The time to simulate the calculation for
    ///   - meals: Meals that would exist up to this time
    ///   - coffeeLogs: Coffee logs up to this time
    ///   - hydrationLogs: Hydration logs up to this time
    ///   - exerciseSessions: Exercise sessions up to this time
    ///   - sleepDebt: Sleep debt at this time
    ///   - lightExposure: Light exposure for this day
    func calculateEnergyScoreForSimulatedTime(
        simulatedTime: Date,
        meals: [EnhancedMealEntry],
        coffeeLogs: [CoffeeLog],
        hydrationLogs: [HydrationLog],
        exerciseSessions: [ExerciseSession],
        sleepDebt: TimeInterval,
        lightExposure: LightExposure?
    ) async throws -> CellularEnergyResult {
        AppLogger.info("🎯 [SIMULATED] Calculating energy for simulated time: \(simulatedTime)", category: .mitochondrial)
        
        // Store original data from managers
        let originalMeals = try await mealDataService.getAllMeals()
        let originalCoffeeLogs = CoffeeManager.shared.coffeeLogs
        let originalHydrationLogs = HydrationManager.shared.hydrationLogs
        let originalSleepDebt = HealthKitManager.shared.sleepDebt
        
        // Temporarily inject provided data into managers
        // Note: This uses internal methods that may need to be made public or we use a different approach
        await injectTemporaryData(
            meals: meals,
            coffeeLogs: coffeeLogs,
            hydrationLogs: hydrationLogs,
            sleepDebt: sleepDebt
        )
        
        // Create temporary meal service with provided meals
        let tempMealService = TemporaryMealDataService(meals: meals)
        
        // Create temporary calculators with temporary meal service
        let tempMetabolicCalculator = MetabolicStabilityCalculator(
            mealDataService: tempMealService,
            healthKitManager: HealthKitManager.shared,
            userPreferencesManager: UserPreferencesManager.shared
        )
        
        // Create temporary engine with temporary services
        let tempEngine = MitochondrialEnergyEngine(
            metabolicCalculator: tempMetabolicCalculator,
            circadianCalculator: CircadianAlignmentCalculator(),
            neuralCalculator: NeuralResourceCalculator(),
            lightExposureEstimator: lightExposureEstimator,
            mealDataService: tempMealService,
            recoveryTrackingService: nil,
            focusBlockManager: nil
        )
        
        // Calculate with temporary data, passing simulated time to neural calculator
        let result = try await tempEngine.calculateEnergyScore(
            forceRefresh: true,
            simulatedTime: simulatedTime
        )
        
        // Restore original data
        await restoreOriginalData(
            originalMeals: originalMeals,
            originalCoffeeLogs: originalCoffeeLogs,
            originalHydrationLogs: originalHydrationLogs,
            originalSleepDebt: originalSleepDebt
        )
        
        AppLogger.info("🎯 [SIMULATED] Calculated energy: \(String(format: "%.2f", result.totalScore)) for simulated time", category: .mitochondrial)
        
        return result
    }
    
    /// Temporarily inject data into managers for simulation
    /// Note: Currently only meals are fully supported via TemporaryMealDataService
    /// Coffee, hydration, and sleep debt use current manager state (limitation for MVP)
    private func injectTemporaryData(
        meals: [EnhancedMealEntry],
        coffeeLogs: [CoffeeLog],
        hydrationLogs: [HydrationLog],
        sleepDebt: TimeInterval
    ) async {
        // Meals are handled via TemporaryMealDataService (passed to engine)
        // Coffee, hydration, and sleep debt currently use manager state
        // TODO: Add proper setters to managers or use UserDefaults workaround
        
        // Temporarily set sleep debt if possible
        // Note: HealthKitManager.sleepDebt is @Published, so we can set it directly
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        healthKitManager.sleepDebt = sleepDebt
        
        AppLogger.debug("[SIMULATED] Temporarily set sleep debt to \(sleepDebt/3600)h", category: .mitochondrial)
    }
    
    /// Restore original data to managers
    private func restoreOriginalData(
        originalMeals: [EnhancedMealEntry],
        originalCoffeeLogs: [CoffeeLog],
        originalHydrationLogs: [HydrationLog],
        originalSleepDebt: TimeInterval
    ) async {
        // Restore sleep debt
        HealthKitManager.shared.sleepDebt = originalSleepDebt
        AppLogger.debug("[SIMULATED] Restored sleep debt to \(originalSleepDebt/3600)h", category: .mitochondrial)
        
        // Note: Coffee and hydration managers don't have public setters
        // For MVP, we accept this limitation
    }

    /// Get personalization progress and patterns
    func getPersonalizationStatus() async throws -> PersonalizationStatus {
        let learningMetrics = try await adaptiveLearningEngine.getLearningMetrics()
        let patterns = try await adaptiveLearningEngine.identifyPersonalizationPatterns()

        return PersonalizationStatus(
            learningProgress: learningMetrics.convergenceStatus,
            confidenceLevel: learningMetrics.confidenceLevel,
            totalFeedbackCount: learningMetrics.totalFeedbackCount,
            identifiedPatterns: patterns.identifiedPatterns,
            personalizedRecommendations: patterns.personalizedRecommendations,
            dataQuality: patterns.dataQuality,
            lastUpdated: learningMetrics.lastUpdated
        )
    }

    // MARK: - Core Calculation Logic

    /// Perform the complete mitochondrial energy calculation
    private func performEnergyCalculation(startTime: Date, simulatedTime: Date? = nil) async throws -> CellularEnergyResult {
        let currentTime = simulatedTime ?? Date()
        
        // ✅ FIX: Check if current time is during sleep hours - return low baseline energy
        // During sleep, energy should be low regardless of coffee/meals consumed earlier
        if isDuringSleepHours(time: currentTime) {
            AppLogger.debug("😴 [SIMULATED] Time is during sleep hours - returning low baseline energy", category: .mitochondrial)
            
            // Return low energy during sleep (0.5-1.0 range)
            let sleepEnergyScore = 0.5
            let sleepPercentage = EnergyScoringEngine.convertEnergyScoreToPercentage(sleepEnergyScore)
            
            // Create minimal pillar breakdown for sleep state
            let sleepPillarScore = PillarScore(
                rawScore: sleepEnergyScore,
                weightedContribution: sleepEnergyScore / 3.0,
                components: [
                    ComponentScore(
                        name: "sleep_state",
                        value: sleepEnergyScore,
                        weight: 1.0,
                        description: "User is sleeping - low energy state",
                        dataSource: "sleep_hours_detection"
                    )
                ],
                confidence: 1.0,
                calculationMethod: "SLEEP_STATE"
            )
            
            let pillarBreakdown = PillarBreakdown(
                metabolic: sleepPillarScore,
                circadian: sleepPillarScore,
                neural: sleepPillarScore
            )
            
            let metadata = CalculationMetadata(
                calculationMethod: "MITOCHONDRIAL_3PILLAR_SLEEP",
                processingTimeMs: Date().timeIntervalSince(startTime) * 1000,
                dataSourcesUsed: ["sleep_hours_detection"],
                appliedEffects: ["sleep_state_baseline"]
            )
            
            return CellularEnergyResult(
                totalScore: sleepEnergyScore,
                percentage: sleepPercentage,
                pillarBreakdown: pillarBreakdown,
                crossTalkEffects: CrossTalkEffects.none,
                calculationMetadata: metadata
            )
        }

        AppLogger.debug("🔄 [PROCESS] Starting 3-pillar calculation in parallel", category: .mitochondrial)

        // 1. Calculate individual pillar scores in parallel
        let (metabolicScore, circadianScore, neuralScore) = try await withThrowingTaskGroup(
            of: (PillarScore?, PillarScore?, PillarScore?).self
        ) { group in
            var metabolic: PillarScore?
            var circadian: PillarScore?
            var neural: PillarScore?

            group.addTask {
                return (try await self.metabolicCalculator.calculateMetabolicStability(simulatedTime: simulatedTime), nil, nil)
            }
            group.addTask {
                return (nil, try await self.circadianCalculator.calculateCircadianAlignment(simulatedTime: simulatedTime), nil)
            }
            group.addTask {
                return (nil, nil, try await self.neuralCalculator.calculateNeuralResources(simulatedTime: simulatedTime))
            }

            for try await result in group {
                if let m = result.0 { metabolic = m }
                if let c = result.1 { circadian = c }
                if let n = result.2 { neural = n }
            }

            guard let metabolicScore = metabolic,
                  let circadianScore = circadian,
                  let neuralScore = neural else {
                throw MitochondrialEngineError.pillarCalculationFailed
            }

            return (metabolicScore, circadianScore, neuralScore)
        }

        let pillarTime = Date().timeIntervalSince(startTime) * 1000
        AppLogger.debug("⚡ Pillar calculations complete in \(String(format: "%.1f", pillarTime))ms", category: .performance)
        AppLogger.debug("📊 Raw pillar scores - M: \(String(format: "%.2f", metabolicScore.rawScore)) (conf: \(String(format: "%.2f", metabolicScore.confidence))), C: \(String(format: "%.2f", circadianScore.rawScore)) (conf: \(String(format: "%.2f", circadianScore.confidence))), N: \(String(format: "%.2f", neuralScore.rawScore)) (conf: \(String(format: "%.2f", neuralScore.confidence)))", category: .mitochondrial)

        // 2. Get supporting data for cross-talk calculations
        let today = Calendar.current.startOfDay(for: Date())
        AppLogger.debug("🔄 [PROCESS] Gathering supporting data for cross-talk calculations", category: .crossTalk)
        
        // ✅ FIX: Wait for all critical data before calculating cross-talk
        // This ensures accurate cross-talk effects and prevents incorrect energy scores
        
        // Get light exposure - wait for it to be ready (don't use nil)
        let lightExposure: LightExposure
        do {
            // Try to get cached/estimated record first (faster if available)
            let lightRecord = try await LightExposureStorageManager.shared.getOrEstimateRecord(for: today)
            lightExposure = lightRecord.exposure
            AppLogger.debug("📊 Cross-talk inputs - LightExposure: ✓ (morning: \(lightExposure.morningLightMinutes) min, quality: \(lightExposure.qualityRating.rawValue))", category: .crossTalk)
        } catch {
            // If estimation fails, use a reasonable default instead of nil
            // This prevents cross-talk penalties from missing data
            AppLogger.warning("⚠️ Light exposure estimation failed, using default: \(error.localizedDescription)", category: .crossTalk)
            let wakeTime = UserPreferencesManager.shared.wakeTime
            lightExposure = LightExposure.fallback(for: today, wakeTime: wakeTime)
            AppLogger.debug("📊 Cross-talk inputs - LightExposure: ⚠️ (using default fallback)", category: .crossTalk)
        }
        
        // Get meals - already async, but ensure it completes
        let recentMeals: [EnhancedMealEntry]
        do {
            recentMeals = try await mealDataService.getMeals(for: today)
            AppLogger.debug("📊 Cross-talk inputs - Meals: \(recentMeals.count)", category: .crossTalk)
        } catch {
            AppLogger.warning("⚠️ Meal data loading failed, using empty array: \(error.localizedDescription)", category: .crossTalk)
            recentMeals = []
        }

        // 3. Calculate cross-talk effects (now with guaranteed data)
        AppLogger.debug("🔄 [PROCESS] Calculating biological cross-talk effects", category: .crossTalk)
        let crossTalkEffects = crossTalkEngine.calculateCrossTalkEffects(
            metabolicScore: metabolicScore,
            circadianScore: circadianScore,
            neuralScore: neuralScore,
            lightExposure: lightExposure,  // Never nil now
            recentMeals: recentMeals       // Always available
        )

        AppLogger.debug("🧬 Cross-talk breakdown - MN: \(String(format: "%.3f", crossTalkEffects.metabolicNeural)), CM: \(String(format: "%.3f", crossTalkEffects.circadianMetabolic)), NC: \(String(format: "%.3f", crossTalkEffects.neuralCircadian)), LD: \(String(format: "%.3f", crossTalkEffects.lightDopamine))", category: .crossTalk)

        // 4. Create pillar breakdown
        let pillarBreakdown = PillarBreakdown(
            metabolic: metabolicScore,
            circadian: circadianScore,
            neural: neuralScore
        )

        // 5. Calculate final weighted score with cross-talk
        let baseScore = pillarBreakdown.totalWeightedScore
        
        // ✅ FIX: Cap cross-talk effects to prevent excessive penalties
        // Limit negative cross-talk to max 40% of base score to prevent unrealistic energy drops
        // This ensures individual pillars remain visible even when cross-talk is negative
        let rawCrossTalk = crossTalkEffects.totalEffect
        let maxNegativeCrossTalk = -baseScore * 0.4 // Max 40% reduction
        let cappedCrossTalk = max(rawCrossTalk, maxNegativeCrossTalk)
        
        let finalScore = clampToEnergyRange(baseScore + cappedCrossTalk)

        // ✅ REMOVED: Global bedtime penalty - energy score reflects actual biological state
        // Being awake past bedtime may be problematic, but if user is alert (from coffee, activities, etc.),
        // the energy score should reflect that actual capacity. Health consequences (poor sleep quality,
        // circadian disruption) are tracked separately via sleep metrics and health reports.
        let finalScoreWithBedtimePenalty = finalScore

        // Enhanced 3-Pillar Debug Logging
        AppLogger.debug("🏛️ ========== 3-PILLAR MITOCHONDRIAL MODEL BREAKDOWN ==========", category: .mitochondrial)
        AppLogger.debug("🧮 [PILLAR SCORES] Individual pillar contributions:", category: .mitochondrial)
        AppLogger.debug("   • 🍎 METABOLIC (40% weight): Score \(String(format: "%.2f", metabolicScore.rawScore))/6 → Weighted \(String(format: "%.3f", metabolicScore.weightedContribution)) [Conf: \(String(format: "%.2f", metabolicScore.confidence))]", category: .mitochondrial)
        AppLogger.debug("   • 🌅 CIRCADIAN (35% weight): Score \(String(format: "%.2f", circadianScore.rawScore))/6 → Weighted \(String(format: "%.3f", circadianScore.weightedContribution)) [Conf: \(String(format: "%.2f", circadianScore.confidence))]", category: .mitochondrial)
        AppLogger.debug("   • 🧠 NEURAL (25% weight): Score \(String(format: "%.2f", neuralScore.rawScore))/6 → Weighted \(String(format: "%.3f", neuralScore.weightedContribution)) [Conf: \(String(format: "%.2f", neuralScore.confidence))]", category: .mitochondrial)
        AppLogger.debug("🧮 [BASE CALCULATION] Sum of weighted pillars: \(String(format: "%.3f", baseScore))", category: .mitochondrial)
        AppLogger.debug("🧬 [CROSS-TALK] Raw biological interactions: \(String(format: "%.3f", rawCrossTalk))", category: .mitochondrial)
        if rawCrossTalk < maxNegativeCrossTalk {
            AppLogger.debug("⚠️ [CROSS-TALK] Capped excessive penalty from \(String(format: "%.3f", rawCrossTalk)) to \(String(format: "%.3f", cappedCrossTalk)) (max 40% of base score)", category: .mitochondrial)
        }
        AppLogger.debug("🧬 [CROSS-TALK] Applied cross-talk effect: \(String(format: "%.3f", cappedCrossTalk))", category: .mitochondrial)
        AppLogger.debug("⚡ [FINAL SCORE] Base + CrossTalk = \(String(format: "%.3f", finalScore)) (clamped 0-6 range)", category: .mitochondrial)
        // ✅ REMOVED: Bedtime penalty debug log (penalty removed - energy score reflects actual state)
        // ✅ Use linear conversion for consistency
        let percentage = EnergyScoringEngine.convertEnergyScoreToPercentage(finalScoreWithBedtimePenalty)
        AppLogger.debug("📊 [PERCENTAGE] Energy level: \(percentage)% (linear conversion)", category: .mitochondrial)
        AppLogger.debug("🏛️ ========================================================", category: .mitochondrial)

        // 7. Create calculation metadata
        let processingTime = Date().timeIntervalSince(startTime) * 1000
        let dataSourcesUsed = gatherDataSources(
            metabolic: metabolicScore,
            circadian: circadianScore,
            neural: neuralScore,
            lightExposure: lightExposure
        )

        let metadata = CalculationMetadata(
            calculationMethod: "MITOCHONDRIAL_3PILLAR",
            processingTimeMs: processingTime,
            dataSourcesUsed: dataSourcesUsed,
            appliedEffects: generateAppliedEffectsList(crossTalkEffects)
        )

        // 8. Return complete result
        return CellularEnergyResult(
            totalScore: finalScoreWithBedtimePenalty,
            percentage: percentage,
            pillarBreakdown: pillarBreakdown,
            crossTalkEffects: crossTalkEffects,
            calculationMetadata: metadata
        )
    }

    /// Fallback to Traditional Chinese Medicine model when mitochondrial calculation fails
    private func fallbackToTCMModel(error: Error, startTime: Date) async throws -> CellularEnergyResult {
        AppLogger.warning("⚠️ Falling back to TCM model due to: \(error.localizedDescription)", category: .tcm)

        // Use existing TCM-based calculation as fallback
        let tcmScore = await calculateTCMFallbackScore()

        AppLogger.debug("📊 [FALLBACK OUTPUT] TCM score: \(String(format: "%.2f", tcmScore)) (\(energyToPercentage(tcmScore))%)", category: .tcm)

        let fallbackMetadata = CalculationMetadata(
            calculationMethod: "TCM_FALLBACK",
            errorReason: error.localizedDescription,
            processingTimeMs: Date().timeIntervalSince(startTime) * 1000
        )

        // Create minimal pillar breakdown with equal weights
        let fallbackPillarScore = PillarScore(
            rawScore: tcmScore,
            weightedContribution: tcmScore / 3.0,
            components: [
                ComponentScore(
                    name: "tcm_fallback",
                    value: tcmScore,
                    weight: 1.0,
                    description: "Traditional Chinese Medicine fallback calculation",
                    dataSource: "tcm_organ_cycles"
                )
            ],
            confidence: 0.6,
            calculationMethod: "TCM_ORGAN_CYCLES"
        )

        let pillarBreakdown = PillarBreakdown(
            metabolic: fallbackPillarScore,
            circadian: fallbackPillarScore,
            neural: fallbackPillarScore
        )

        return CellularEnergyResult(
            totalScore: tcmScore,
            percentage: energyToPercentage(tcmScore),
            pillarBreakdown: pillarBreakdown,
            crossTalkEffects: CrossTalkEffects.none,
            calculationMetadata: fallbackMetadata
        )
    }

    /// Calculate TCM-based energy score for fallback
    private func calculateTCMFallbackScore() async -> Double {
        // This would implement the existing TCM organ cycle logic
        // For now, return a time-based estimate
        let hour = Calendar.current.component(.hour, from: Date())

        switch hour {
        case 6...8:   return 4.5  // Stomach time - rising energy
        case 9...11:  return 5.5  // Spleen time - peak digestion
        case 12...14: return 5.0  // Heart time - peak energy
        case 15...17: return 4.0  // Bladder time - afternoon dip
        case 18...20: return 3.5  // Kidney time - evening decline
        case 21...23: return 2.5  // Pericardium time - wind down
        default:      return 2.0  // Night/early morning
        }
    }

    // MARK: - Caching

    /// Get cached result if still valid
    private func getCachedResult() -> CellularEnergyResult? {
        guard let lastResult = lastCalculation,
              let lastTime = lastCalculationTime else {
            return nil
        }

        let minutesSinceCalculation = Date().timeIntervalSince(lastTime) / 60.0
        return minutesSinceCalculation < EngineConstants.cacheExpirationMinutes ? lastResult : nil
    }

    /// Cache the calculation result
    private func cacheResult(_ result: CellularEnergyResult) {
        lastCalculation = result
        lastCalculationTime = Date()
    }

    // MARK: - Helper Methods
    
    /// Check if a given time is during sleep hours based on user preferences
    private func isDuringSleepHours(time: Date) -> Bool {
        let calendar = Calendar.current
        let userPreferences = UserPreferencesManager.shared
        let sleepTime = userPreferences.sleepTime
        let wakeTime = userPreferences.wakeTime
        
        let currentHour = calendar.component(.hour, from: time)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Handle sleep window that crosses midnight
        if sleepHour < wakeHour {
            // Normal case: sleep 22:00, wake 6:00
            return currentHour >= sleepHour && currentHour < wakeHour
        } else {
            // Sleep window crosses midnight: sleep 23:00, wake 7:00
            return currentHour >= sleepHour || currentHour < wakeHour
        }
    }

    /// Gather data sources used in calculation
    private func gatherDataSources(
        metabolic: PillarScore,
        circadian: PillarScore,
        neural: PillarScore,
        lightExposure: LightExposure?
    ) -> [String] {
        var sources: Set<String> = []

        sources.formUnion(Set(metabolic.components.map { $0.dataSource }))
        sources.formUnion(Set(circadian.components.map { $0.dataSource }))
        sources.formUnion(Set(neural.components.map { $0.dataSource }))

        if lightExposure != nil {
            sources.insert("light_exposure_estimation")
        }

        return Array(sources)
    }

    /// Generate list of applied cross-talk effects
    private func generateAppliedEffectsList(_ effects: CrossTalkEffects) -> [String] {
        var appliedEffects: [String] = []

        if abs(effects.metabolicNeural) > 0.1 {
            appliedEffects.append("metabolic_neural_interaction")
        }
        if abs(effects.circadianMetabolic) > 0.1 {
            appliedEffects.append("circadian_metabolic_interaction")
        }
        if abs(effects.neuralCircadian) > 0.1 {
            appliedEffects.append("neural_circadian_interaction")
        }
        if abs(effects.lightDopamine) > 0.1 {
            appliedEffects.append("light_dopamine_pathway")
        }

        return appliedEffects
    }
}

// MARK: - Extensions

extension MitochondrialEnergyEngine {
    /// Get detailed debugging information about the last calculation
    func getCalculationDebugInfo() async throws -> CalculationDebugInfo {
        guard let lastResult = lastCalculation else {
            throw MitochondrialEngineError.noCalculationAvailable
        }

        let personalizedWeights = adaptiveLearningEngine.getCurrentWeights()
        let crossTalkBreakdown = crossTalkEngine.getDetailedCrossTalkBreakdown(
            metabolicScore: lastResult.pillarBreakdown.metabolic,
            circadianScore: lastResult.pillarBreakdown.circadian,
            neuralScore: lastResult.pillarBreakdown.neural,
            lightExposure: nil, // Would need to store this in lastCalculation
            recentMeals: []     // Would need to store this in lastCalculation
        )

        return CalculationDebugInfo(
            lastCalculation: lastResult,
            personalizedWeights: personalizedWeights,
            crossTalkBreakdown: crossTalkBreakdown,
            calculationTimestamp: lastCalculationTime ?? Date()
        )
    }

    /// Force recalculation with fresh data
    func recalculateWithFreshData() async throws -> CellularEnergyResult {
        // Clear cache and force refresh
        lastCalculation = nil
        lastCalculationTime = nil
        return try await calculateEnergyScore(forceRefresh: true)
    }
}

// MARK: - Supporting Types

struct PersonalizationStatus {
    let learningProgress: ConvergenceStatus
    let confidenceLevel: Double
    let totalFeedbackCount: Int
    let identifiedPatterns: [String]
    let personalizedRecommendations: [String]
    let dataQuality: DataQuality
    let lastUpdated: Date
}

struct CalculationDebugInfo {
    let lastCalculation: CellularEnergyResult
    let personalizedWeights: CrossTalkWeights
    let crossTalkBreakdown: [String: Any]
    let calculationTimestamp: Date
}

enum MitochondrialEngineError: Error {
    case pillarCalculationFailed
    case calculationTimeout
    case noCalculationAvailable
    case insufficientData

    var localizedDescription: String {
        switch self {
        case .pillarCalculationFailed:
            return "One or more pillar calculations failed"
        case .calculationTimeout:
            return "Energy calculation timed out"
        case .noCalculationAvailable:
            return "No calculation results available"
        case .insufficientData:
            return "Insufficient data for calculation"
        }
    }
}

// MARK: - Backward Compatibility

extension MitochondrialEnergyEngine {
    /// Legacy interface for existing code that expects simple energy score
    func getCurrentEnergyLevel() async throws -> Double {
        let result = try await calculateEnergyScore()
        return result.totalScore
    }

    /// Legacy interface for existing percentage-based displays
    func getCurrentEnergyPercentage() async throws -> Int {
        let result = try await calculateEnergyScore()
        return result.percentage
    }

    /// Synchronous interface that returns cached result or defaults to legacy calculation
    /// Used by UnifiedEnergyService for backward compatibility with synchronous UI components
    func getCachedEnergyScore() -> Double {
        if let cached = getCachedResult() {
            AppLogger.debug("🔄 [SYNC] Using cached mitochondrial result: \(String(format: "%.2f", cached.totalScore))", category: .mitochondrial)
            return cached.totalScore
        }

        // Fallback to simple TCM calculation if no cache available
        let hour = Calendar.current.component(.hour, from: Date())
        let tcmScore = calculateTCMFallbackScore()
        AppLogger.debug("🔄 [SYNC] No cache - using TCM fallback for hour \(hour): \(String(format: "%.2f", tcmScore))", category: .mitochondrial)
        return tcmScore
    }

    /// Synchronous helper that mimics async TCM fallback logic
    private func calculateTCMFallbackScore() -> Double {
        let hour = Calendar.current.component(.hour, from: Date())

        // TCM organ cycle mapping (simplified version)
        let tcmScore: Double
        switch hour {
        case 23, 0, 1:    tcmScore = 2.0  // Gallbladder (11pm-1am)
        case 2, 3:        tcmScore = 1.5  // Liver (1am-3am)
        case 4, 5:        tcmScore = 2.0  // Lung (3am-5am)
        case 6, 7:        tcmScore = 3.5  // Large Intestine (5am-7am)
        case 8, 9:        tcmScore = 4.5  // Stomach (7am-9am)
        case 10, 11:      tcmScore = 5.5  // Spleen (9am-11am)
        case 12, 13:      tcmScore = 6.0  // Heart (11am-1pm)
        case 14, 15:      tcmScore = 5.5  // Small Intestine (1pm-3pm)
        case 16, 17:      tcmScore = 4.0  // Bladder (3pm-5pm)
        case 18, 19:      tcmScore = 3.0  // Kidney (5pm-7pm)
        case 20, 21:      tcmScore = 2.5  // Pericardium (7pm-9pm)
        case 22:          tcmScore = 2.0  // Triple Heater (9pm-11pm)
        default:          tcmScore = 4.0
        }

        return tcmScore
    }
}