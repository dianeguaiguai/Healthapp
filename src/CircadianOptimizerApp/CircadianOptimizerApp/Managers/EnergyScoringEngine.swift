import Foundation
import SwiftUI
import Combine

// MARK: - Energy Scoring Engine

/// Calculates energy scores using TCM, onboarding data, sleep debt, and adaptive learning
///
/// Responsibilities:
/// - Calculate user energy scores (general and activity-specific)
/// - Apply TCM baseline calculations
/// - Integrate onboarding adjustments
/// - Apply sleep debt penalties
/// - Use adaptive learning algorithms
/// - Manage score caching for performance
class EnergyScoringEngine: ObservableObject {

    // MARK: - Dependencies

    private var energyProfileManager: EnergyDataManager
    private var healthKitManager: HealthKitManager?
    private var contextModifier: ContextEnergyModifier

    // Energy component managers
    private var attentionFatigueManager: AttentionFatigueManager?
    private var dopamineManager: DopamineManager?
    private var recoveryManager: RecoveryManager?
    private var focusBlockManager: FocusBlockManager?

    // Adaptive weight learning
    @Published var adaptiveWeightManager = AdaptiveWeightManager()

    // Energy score caching to prevent redundant calculations
    // Cache includes sleep debt to invalidate when sleep data changes
    private var energyScoreCache: [Int: (score: Double, timestamp: Date, sleepDebt: TimeInterval)] = [:]
    private var activityEnergyScoreCache: [String: (score: Double, timestamp: Date, sleepDebt: TimeInterval)] = [:]
    private let cacheValidityDuration: TimeInterval = 30 // Cache valid for 30 seconds (reduced for faster updates)

    // Adaptive learning system
    @Published var currentLearningStage: LearningStage = .unified
    private var cachedSystemMetrics: SystemMetrics?
    private var lastMetricsCalculation: Date?

    // Cache invalidation trigger for reactive UI updates
    @Published var cacheInvalidationTrigger: UUID = UUID()

    // Sleep debt observer for efficient cache invalidation
    private var sleepDebtObserver: AnyCancellable?
    private var lastObservedSleepDebt: TimeInterval = 0

    // Instance tracking for debugging energy consistency issues
    private let instanceId = UUID().uuidString.prefix(8)
    
    // Debouncing for same-second calls
    private var lastCallTime: Date?
    private var lastCallHour: Int?
    private var lastCallResult: Double?
    private var lastCallTimeKey: String?
    private var lastCallTimeResult: Double?
    private let debounceLock = NSLock()

    // Thread safety for cache operations
    private let cacheLock = NSLock()
    
    // MARK: - Feature Flags
    // ✅ PHASE 1: Removed useScientificEnergySystem flag - system always uses Scientific approach

    // MARK: - Initialization

    init(energyProfileManager: EnergyDataManager, healthKitManager: HealthKitManager? = nil) {
        self.energyProfileManager = energyProfileManager
        self.healthKitManager = healthKitManager
        self.contextModifier = ContextEnergyModifier()

        // Set up observer if healthKitManager is provided
        if let manager = healthKitManager {
            setupSleepDebtObserver(manager: manager)
        }
    }
    
    private func setupSleepDebtObserver(manager: HealthKitManager) {
        // Initialize with current sleep debt value
        lastObservedSleepDebt = manager.sleepDebt
        
        // Efficiently observe sleep debt changes (only invalidate cache when it actually changes)
        // Using minimal debounce for faster updates while preventing excessive cache clears
        sleepDebtObserver?.cancel()
        sleepDebtObserver = manager.$sleepDebt
            .removeDuplicates() // Only fire when value actually changes
            .debounce(for: .milliseconds(100), scheduler: DispatchQueue.main) // Reduced debounce for faster updates
            .sink { [weak self] newSleepDebt in
                guard let self = self else { return }
                // Only invalidate if sleep debt actually changed (not just published)
                if abs(newSleepDebt - self.lastObservedSleepDebt) > 0.1 { // 0.1 hour threshold
                    self.lastObservedSleepDebt = newSleepDebt
                    self.invalidateAllCaches()
                    #if DEBUG
                    AppLogger.debug("🔄 [EnergyScoringEngine] Sleep debt changed from \(String(format: "%.1f", self.lastObservedSleepDebt/3600))h to \(String(format: "%.1f", newSleepDebt/3600))h, cache invalidated", category: .energy)
                    #endif
                }
            }
    }

    // MARK: - Public Score Calculation

    /// Get user energy score for a specific hour (with adaptive learning)
    func getUserEnergyScore(for hour: Int) -> Double {
        // Debounce: If same hour called within same second, return cached result
        let now = Date()
        debounceLock.lock()
        if let lastTime = lastCallTime,
           let lastHour = lastCallHour,
           lastHour == hour,
           now.timeIntervalSince(lastTime) < 1.0,
           let lastResult = lastCallResult {
            debounceLock.unlock()
            return lastResult
        }
        debounceLock.unlock()
        
        // Get current sleep debt for cache validation
        let currentSleepDebt = healthKitManager?.sleepDebt ?? 0
        
        // Check cache first - validate both timestamp AND sleep debt
        cacheLock.lock()
        let cachedEntry = energyScoreCache[hour]
        cacheLock.unlock()

        if let cached = cachedEntry,
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration,
           abs(cached.sleepDebt - currentSleepDebt) < 0.1 { // Sleep debt hasn't changed
            // Update debounce tracking
            debounceLock.lock()
            lastCallTime = Date()
            lastCallHour = hour
            lastCallResult = cached.score
            debounceLock.unlock()
            return cached.score
        }

        // ✅ NEW: Use universal TCM-based modifier system
        // Detect if hour is past, current, or future to use appropriate mode
        // ✅ TIMEZONE FIX: Explicitly use current timezone
        let calendar = Calendar.current
        let timezone = TimeZone.current
        let currentHour = calendar.component(.hour, from: now)
        let today = calendar.startOfDay(for: now)
        
        #if DEBUG
        AppLogger.debug("🌍 [TIMEZONE] getUserEnergyScore - Timezone: \(timezone.identifier), UTC offset: \(timezone.secondsFromGMT() / 3600)h, Current time: \(now), Current hour: \(currentHour), Requested hour: \(hour)", category: .energy)
        #endif
        
        guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
            #if DEBUG
            AppLogger.warning("⚠️ [TIMEZONE] Failed to create date for hour \(hour) of today in timezone \(timezone.identifier)", category: .energy)
            #endif
            // Fallback to old method if date creation fails
            let finalScore = calculateEnhancedEnergyScore(for: hour)
            return finalScore
        }
        
        // ✅ TIMEZONE FIX: Verify hourDate is in correct timezone
        #if DEBUG
        let hourDateHour = calendar.component(.hour, from: hourDate)
        if hourDateHour != hour {
            AppLogger.warning("⚠️ [TIMEZONE] Hour mismatch: requested \(hour), got \(hourDateHour) from date \(hourDate) in timezone \(timezone.identifier)", category: .energy)
        }
        #endif
        
        // Determine calculation mode based on whether hour is past, current, or future
        let context: EnergyCalculationContext
        if hour < currentHour {
            // Past hour: use historical mode
            // ✅ FIX: Include auto-logged data for historical calculations
            // Pass ALL data and let Scientific calculation filter by time window
            let calendar = Calendar.current
            let targetDate = calendar.startOfDay(for: hourDate)
            
            // ✅ FIX: Get ALL meals/coffee/hydration (don't pre-filter by date)
            // The Scientific calculation will filter by time window (10h for meals/coffee, 4h for hydration)
            // This ensures meals/coffee from late yesterday (e.g., 23:00) are included when calculating early today (e.g., 0:00)
            // ✅ USE todaysMeals for immediate optimistic updates (includes auto-logged meals)
            // MealDataService.cachedMeals is updated asynchronously and may miss recent auto-logged meals
            let actualMeals = MealTrackingManager.shared.todaysMeals
            let actualCoffee = CoffeeManager.shared.coffeeLogs
            let actualHydration = HydrationManager.shared.hydrationLogs
            
            // Exercise from target date only (immediate effect)
            let actualExercise = ExerciseTrackingManager.shared.getAllSessions().filter { session in
                calendar.isDate(session.startDate, inSameDayAs: targetDate)
            }
            
            // Create temporary data with ALL logged data (Scientific calculation will filter by time window)
            let temporaryData = TemporaryHealthData(
                meals: actualMeals.isEmpty ? nil : actualMeals,
                coffeeLogs: actualCoffee.isEmpty ? nil : actualCoffee,
                hydrationLogs: actualHydration.isEmpty ? nil : actualHydration,
                exerciseSessions: actualExercise.isEmpty ? nil : actualExercise,
                lightExposure: nil,
                focusBlocks: nil
            )
            
            #if DEBUG
            AppLogger.debug("📊 [HISTORICAL] Calculating historical score for hour \(hour) with auto-logged data: \(actualMeals.count) total meals, \(actualCoffee.count) total coffee, \(actualHydration.count) total hydration", category: .energy)
            #endif
            context = EnergyCalculationContext.historical(
                at: hourDate,
                temporaryData: temporaryData
            )
        } else if hour == currentHour {
            // ✅ CURRENT HOUR: Use live calculation with optimal fallback
            // This ensures recently logged actions (coffee, meals, etc.) are included
            // ✅ Apply optimal data fallback: use optimal if no data, merge if some data
            let optimalFallback = OptimalDataFallbackService.shared
            let temporaryData = optimalFallback.getTemporaryDataForCalculation()
            
            context = EnergyCalculationContext.current(
                at: now,
                temporaryData: temporaryData
            )
        } else {
            // Future hour: use future mode
            context = EnergyCalculationContext.future(
                targetTime: hourDate,
                currentTime: now
            )
        }
        
        let result = calculateEnergyScoreWithModifiers(context: context)
        let finalScore = result.score

        // Apply adaptive learning to enhanced score if we have user feedback
        let adaptedScore: Double
        if let userProfile = energyProfileManager.energyProfiles[hour], userProfile.samples > 0 {
            // Get current learning stage
            let stage = getCurrentLearningStage()

            // Calculate user feedback score using stage-specific algorithm
            let userFeedbackScore = getUserFeedbackScore(profile: userProfile, stage: stage, hour: hour)

            // Dynamic blending ratio: start with 10% enhanced score, grow to 35% with more samples
            let maxUserWeight = 0.35
            let blendRatio = min(maxUserWeight, Double(userProfile.samples) / 20.0 * maxUserWeight)

            // Blend: Enhanced energy score + Stage-aware user feedback
            adaptedScore = (1.0 - blendRatio) * finalScore + blendRatio * userFeedbackScore
        } else {
            // No user feedback yet, return enhanced energy score
            adaptedScore = finalScore
        }

        // ✅ Apply circadian shift adjustment for travel scenarios (body clock approach)
        let jetLagAdjustedScore: Double
        let timezoneManager = TimezoneManager.shared
        
        switch timezoneManager.travelState {
        case .home, .adapted:
            // No adjustment needed - fully on local time
            jetLagAdjustedScore = adaptedScore
            
        case .traveling(let days, let hoursOffset):
            // Calculate body clock hour (what hour your body thinks it is)
            let calendar = Calendar.current
            let now = Date()
            let bodyClockHour = timezoneManager.getBodyClockHour(for: now)
            
            // Only blend if the requested hour matches current local hour
            // For historical/future hours, use normal calculation
            let currentLocalHour = calendar.component(.hour, from: now)
            
            if hour == currentLocalHour {
                // Calculate energy for body clock hour (shifted circadian rhythm)
                let bodyClockScore = calculateEnhancedEnergyScore(for: bodyClockHour)
                
                // Blend between body clock and local time based on adaptation
                jetLagAdjustedScore = timezoneManager.getBlendedEnergyScore(
                    bodyClockScore: bodyClockScore,
                    localTimeScore: adaptedScore
                )
                
                #if DEBUG
                let adaptationProgress = timezoneManager.getAdaptationProgress()
                AppLogger.debug("""
                    ✈️ [JET_LAG] Hour \(hour) (Day \(days + 1), \(hoursOffset)h offset):
                    • Local time: \(hour):00 → Score: \(String(format: "%.1f", adaptedScore))
                    • Body clock: \(bodyClockHour):00 → Score: \(String(format: "%.1f", bodyClockScore))
                    • Adaptation: \(Int(adaptationProgress * 100))%
                    • Blended: \(String(format: "%.1f", jetLagAdjustedScore)) (\(Int((1-adaptationProgress)*100))% body, \(Int(adaptationProgress*100))% local)
                    """, category: .energy)
                #endif
            } else {
                // For non-current hours, use the calculated score
                // This ensures historical data and future predictions work correctly
                jetLagAdjustedScore = adaptedScore
            }
        }
        
        // Cache the result with current sleep debt for validation
        cacheLock.lock()
        energyScoreCache[hour] = (jetLagAdjustedScore, Date(), currentSleepDebt)
        cacheLock.unlock()
        
        // Update debounce tracking
        debounceLock.lock()
        lastCallTime = Date()
        lastCallHour = hour
        lastCallResult = jetLagAdjustedScore
        debounceLock.unlock()

        return jetLagAdjustedScore
    }

    /// Get user energy score at a specific time (minute-level precision via interpolation)
    ///
    /// This method provides more granular energy predictions by interpolating between hourly values.
    /// Energy patterns in circadian rhythms change gradually, so linear interpolation provides
    /// accurate minute-level estimates without requiring 1440 data points per day.
    ///
    /// Example: At 14:30, returns the midpoint between 14:00 and 15:00 energy scores
    ///
    /// - Parameter time: The exact date/time for energy calculation
    /// - Returns: Interpolated energy score (0-6 scale)
    func getUserEnergyScore(at time: Date) -> Double {
        // Debounce for same-second calls
        let now = Date()
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)
        let second = calendar.component(.second, from: time)
        
        // Create a key for this exact second
        let timeKey = "\(hour):\(minute):\(second)"
        
        debounceLock.lock()
        if let lastTime = lastCallTime,
           let lastKey = lastCallTimeKey,
           lastKey == timeKey,
           now.timeIntervalSince(lastTime) < 1.0,
           let lastResult = lastCallTimeResult {
            debounceLock.unlock()
            return lastResult
        }
        debounceLock.unlock()

        // Get energy scores for current and next hour
        let currentHourScore = getUserEnergyScore(for: hour)
        let nextHour = (hour + 1) % 24
        let nextHourScore = getUserEnergyScore(for: nextHour)

        // Linear interpolation based on minutes
        // At minute 0: 100% current hour, 0% next hour
        // At minute 30: 50% current hour, 50% next hour
        // At minute 59: ~2% current hour, ~98% next hour
        let minuteFraction = Double(minute) / 60.0
        let interpolatedScore = currentHourScore + (nextHourScore - currentHourScore) * minuteFraction
        
        // Update debounce tracking
        debounceLock.lock()
        lastCallTime = now
        lastCallTimeKey = timeKey
        lastCallTimeResult = interpolatedScore
        debounceLock.unlock()

        return interpolatedScore
    }

    // MARK: - Context-Aware Scoring

    /// Get context-aware energy score for a specific time and activity
    /// - Parameters:
    ///   - activityType: Type of activity to score
    ///   - time: Specific time for scoring
    ///   - includeContext: Whether to apply context adjustments (default: true)
    /// - Returns: Context-adjusted energy score with detailed result
    func getContextAwareEnergyScore(
        for activityType: FocusBlockType,
        at time: Date,
        includeContext: Bool = true
    ) -> ContextAdjustedResult {
        // Get base energy score without context
        let baseScore = getUserActivityEnergyScore(for: activityType, at: time)

        guard includeContext else {
            // Return base score wrapped in result format
            return ContextAdjustedResult(
                originalScore: baseScore,
                adjustedScore: baseScore,
                totalAdjustment: 0.0,
                appliedModifiers: [],
                detectedTags: [],
                confidence: 1.0,
                activityType: activityType,
                calculationTime: time
            )
        }

        // Apply context adjustments
        let contextResult = contextModifier.calculateContextAdjustedScore(
            baseScore: baseScore,
            for: activityType,
            at: time
        )


        return contextResult
    }

    /// Get context-aware energy score for general energy (no specific activity)
    /// - Parameters:
    ///   - time: Specific time for scoring
    ///   - includeContext: Whether to apply context adjustments (default: true)
    /// - Returns: Context-adjusted general energy score
    func getContextAwareGeneralEnergyScore(
        at time: Date,
        includeContext: Bool = true
    ) -> ContextAdjustedResult {
        // Use deepWork as default activity type for general scoring (most sensitive to context)
        return getContextAwareEnergyScore(for: .deepWork, at: time, includeContext: includeContext)
    }

    /// Get context-aware match percentage for a focus block
    /// - Parameters:
    ///   - focusBlock: The focus block to calculate match for
    ///   - time: Time for calculation
    ///   - energyDisplayMode: Whether to use smart energy scoring
    ///   - includeContext: Whether to include context adjustments (default: true)
    /// - Returns: Match percentage (0-100) with context awareness
    func getContextAwareMatchPercentage(
        for focusBlock: FocusBlock,
        at time: Date,
        energyDisplayMode: Bool,
        includeContext: Bool = true
    ) -> Int {
        if energyDisplayMode && includeContext {
            // Use context-aware scoring
            let contextResult = getContextAwareEnergyScore(for: focusBlock.type, at: time)
            let energyScore = contextResult.adjustedScore

            let match = SmartRecommendationEngine.calculateActivityMatch(
                energyScore: energyScore,
                activityType: ActivityTypeMapper.activityType(for: focusBlock.type)
            )
            return Int(match * 100)
        } else {
            // Fall back to original method
            return getMatchPercentage(for: focusBlock, at: time, energyDisplayMode: energyDisplayMode)
        }
    }

    /// Get user activity energy score for a specific activity type and hour
    func getUserActivityEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double {
        // Get current sleep debt for cache validation
        let currentSleepDebt = healthKitManager?.sleepDebt ?? 0
        
        // Check cache first - validate both timestamp AND sleep debt
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        if let cached = activityEnergyScoreCache[cacheKey],
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration,
           abs(cached.sleepDebt - currentSleepDebt) < 0.1 { // Sleep debt hasn't changed
            return cached.score
        }

        // Calculate score
        // 1. Base TCM energy score
        let systemScore = getTCMEnergyScore(for: hour)

        // 2. Activity-specific onboarding adjustment
        let onboardingAdjustment = getOnboardingEnergyAdjustment(for: hour, activityType: activityType)
        var onboardingAdjustedScore = systemScore + (onboardingAdjustment * 0.50)

        // 3. ✅ Progressive sleep debt penalty (time-dependent)
        // Sleep debt affects ALL activities, with effects that increase throughout the day
        // Minimal in morning (cortisol masking), peak in afternoon (6-8h after wake)
        if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
            let sleepDebtHours = healthKit.sleepDebtHours
            let hoursAfterWake = getHoursAfterWake(for: hour)
            let sleepPenalty = calculateProgressiveSleepDebtPenalty(
                sleepDebtHours: sleepDebtHours,
                hoursAfterWake: hoursAfterWake
            )
            onboardingAdjustedScore = max(AppConstants.SleepDebt.minimumEnergyScore, onboardingAdjustedScore - sleepPenalty)
        }

        // 4. Blend with activity-specific user feedback
        let finalScore: Double
        if let userProfile = energyProfileManager.activityEnergyProfiles[activityType]?[hour], userProfile.samples > 0 {
            // For activity-specific, use simple blend for now (can enhance later)
            let blendRatio = min(0.35, Double(userProfile.samples) / 20.0 * 0.35)
            finalScore = (1.0 - blendRatio) * onboardingAdjustedScore + blendRatio * userProfile.avgReportedScore
        } else {
            // Fall back to general user energy score + onboarding adjustment
            // Note: General score already has sleep debt applied, so we use it directly
            finalScore = getUserEnergyScore(for: hour) + (onboardingAdjustment * 0.50)
        }

        // Cache the result with current sleep debt for validation (reuse variable declared at top)
        activityEnergyScoreCache[cacheKey] = (finalScore, Date(), currentSleepDebt)

        return finalScore
    }

    /// Get user activity energy score at a specific time (minute-level precision via interpolation)
    ///
    /// Provides minute-granular activity-specific energy predictions by interpolating between hourly values.
    ///
    /// - Parameters:
    ///   - activityType: The type of activity (e.g., deep work, exercise)
    ///   - time: The exact date/time for energy calculation
    /// - Returns: Interpolated activity energy score (0-6 scale)
    func getUserActivityEnergyScore(for activityType: FocusBlockType, at time: Date) -> Double {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)

        // Get energy scores for current and next hour
        let currentHourScore = getUserActivityEnergyScore(for: activityType, hour: hour)
        let nextHour = (hour + 1) % 24
        let nextHourScore = getUserActivityEnergyScore(for: activityType, hour: nextHour)

        // Linear interpolation based on minutes
        let minuteFraction = Double(minute) / 60.0
        let interpolatedScore = currentHourScore + (nextHourScore - currentHourScore) * minuteFraction

        return interpolatedScore
    }

    /// Invalidate cache for a specific hour
    func invalidateCache(for hour: Int) {
        energyScoreCache.removeValue(forKey: hour)
        // ✅ FIX: Trigger reactive UI updates when cache is invalidated
        // This ensures components listening to cacheInvalidationTrigger update immediately
        cacheInvalidationTrigger = UUID()
        AppLogger.info("🔴 [ENERGY_CACHE] Invalidated cache for hour \(hour) → UI refresh triggered", category: .energy)
    }

    /// Invalidate cache for a specific activity and hour
    func invalidateActivityCache(for activityType: FocusBlockType, hour: Int) {
        let cacheKey = "\(activityType.rawValue)_\(hour)"
        cacheLock.lock()
        activityEnergyScoreCache.removeValue(forKey: cacheKey)
        energyScoreCache.removeValue(forKey: hour)
        cacheLock.unlock()
        // ✅ FIX: Trigger reactive UI updates when cache is invalidated
        // This ensures components listening to cacheInvalidationTrigger update immediately
        cacheInvalidationTrigger = UUID()
        AppLogger.info("🔴 [ENERGY_CACHE] Invalidated activity cache for \(activityType.rawValue) @ hour \(hour) → UI refresh triggered", category: .energy)
    }

    /// Invalidate all caches (used when sleep data changes)
    /// Performance: O(n) where n is cache size, but cache is small (max 24 hours + activities)
    func invalidateAllCaches() {
        cacheLock.lock()
        energyScoreCache.removeAll()
        activityEnergyScoreCache.removeAll()
        cacheLock.unlock()
        // Trigger reactive UI updates
        cacheInvalidationTrigger = UUID()
        AppLogger.info("🔴 [ENERGY_CACHE] Invalidated ALL caches (sleep change) → UI refresh triggered", category: .energy)
    }

    // MARK: - TCM Energy Calculation

    /// Get raw TCM energy score (base circadian rhythm value)
    /// This returns the pure TCM base value without any sleep window detection or coffee/meal checks
    /// Used as the foundation for scientific energy calculations
    /// - Parameters:
    ///   - hour: The hour of day (0-23)
    ///   - targetDate: Optional target date to get actual wake/bed times for that date. If nil, uses user preferences.
    func getTCMEnergyScore(for hour: Int, targetDate: Date? = nil, anchoringShift: Double = 0.0) -> Double {
        return energyProfileManager.getTCMEnergyScore(for: hour, targetDate: targetDate, anchoringShift: anchoringShift)
    }
    
    // MARK: - Universal TCM-Based Modifier System
    
    /// Calculate energy score with modifiers using universal TCM-based approach
    /// This is the core method that all other energy calculations use
    /// - Parameter context: Calculation context with target time, mode, and optional temporary data
    /// - Returns: Energy score with modifier breakdown
    func calculateEnergyScoreWithModifiers(
        context: EnergyCalculationContext
    ) -> EnergyScoreWithModifiers {
        let startTime = Date()
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: context.targetTime)
        
        #if DEBUG
        // Only log TCM modifiers if verbose logging is enabled
        if EnergyLogConfig.shared.logTCMModifiers {
            AppLogger.debug("🎯 [TCM_MODIFIERS] Starting calculation for hour \(hour), mode: \(context.mode)", category: .energy)
            AppLogger.debug("🎯 [TCM_MODIFIERS] Target time: \(DateFormatterCache.shortTime.string(from: context.targetTime))", category: .energy)
            if context.mode == .future {
                AppLogger.debug("🎯 [TCM_MODIFIERS] Current time: \(DateFormatterCache.shortTime.string(from: context.currentTime))", category: .energy)
            }
        }

        // Only log full input data if verbose logging is enabled
        if EnergyLogConfig.shared.logFullInputData {
            if let tempData = context.temporaryData {
                AppLogger.info("🐛 [ENERGY_DEBUG] ═══ ENERGY CALCULATION INPUT DATA (Hour \(hour)) ═══", category: .energy)
                AppLogger.info("🐛 [ENERGY_DEBUG] Using TemporaryHealthData:", category: .energy)
                if let meals = tempData.meals {
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Meals (\(meals.count)):", category: .energy)
                    for (i, meal) in meals.enumerated() {
                        let mealHour = calendar.component(.hour, from: meal.timestamp)
                        AppLogger.info("🐛 [ENERGY_DEBUG]   \(i+1). \(mealHour):00 - Quality:\(meal.mealQuality) Size:\(meal.estimatedSize) Movement:\(meal.postMealMovement)", category: .energy)
                    }
                }
                if let coffee = tempData.coffeeLogs {
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Coffee (\(coffee.count)):", category: .energy)
                    for (i, log) in coffee.enumerated() {
                        let coffeeHour = calendar.component(.hour, from: log.timestamp)
                        AppLogger.info("🐛 [ENERGY_DEBUG]   \(i+1). \(coffeeHour):00", category: .energy)
                    }
                }
                if let hydration = tempData.hydrationLogs {
                    let totalMl = hydration.reduce(0) { $0 + $1.amount }
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Hydration: \(hydration.count) logs, Total: \(totalMl)ml", category: .energy)
                }
                if let exercise = tempData.exerciseSessions {
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Exercise: \(exercise.count) sessions", category: .energy)
                    for (i, session) in exercise.enumerated() {
                        let exerciseHour = calendar.component(.hour, from: session.startDate)
                        let durationMin = Int(session.duration / 60)
                        AppLogger.info("🐛 [ENERGY_DEBUG]   \(i+1). \(exerciseHour):00 - \(durationMin)min \(session.intensity) \(session.activityType ?? "Unknown")", category: .energy)
                    }
                }
                if let lightExposure = tempData.lightExposure {
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Light: \(lightExposure.morningLightMinutes)min morning", category: .energy)
                }
                if let focusBlocks = tempData.focusBlocks {
                    AppLogger.info("🐛 [ENERGY_DEBUG] • Focus Blocks: \(focusBlocks.count) blocks", category: .energy)
                    for (i, block) in focusBlocks.enumerated() {
                        let startHour = calendar.component(.hour, from: block.startTime)
                        let endHour = calendar.component(.hour, from: block.endTime)
                        let duration = Int(block.duration / 60)
                        AppLogger.info("🐛 [ENERGY_DEBUG]   \(i+1). \(startHour):00-\(endHour):00 (\(duration)min) Type:\(block.type.rawValue)", category: .energy)
                    }
                }
            } else {
                AppLogger.info("🐛 [ENERGY_DEBUG] ═══ ENERGY CALCULATION INPUT DATA (Hour \(hour)) ═══", category: .energy)
                AppLogger.info("🐛 [ENERGY_DEBUG] Using HealthKit/Manager data (no temporary data)", category: .energy)
            }
        }
        #endif
        
        // ✅ PHASE 1: Always use scientific energy system (removed TCM fallback)
        // The scientific system is now the only calculation method
        return self.calculateScientificScore(context: context)
    }
    
    // MARK: - Onboarding Integration

    private func getOnboardingEnergyAdjustment(for hour: Int, activityType: FocusBlockType) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.75
        }

        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.75
        }

        // ✅ FIX #1: Removed highEnergyActivities logic from energy score
        // This was backwards - activities requiring high energy should increase DEMAND, not energy score
        // The logic now lives in getPersonalizedActivityDemand() in SmartRecommendationEngine

        return max(-1.0, min(1.0, adjustment))
    }

    private func getOnboardingEnergyAdjustmentGeneral(for hour: Int) -> Double {
        let prefs = UserPreferencesManager.shared
        var adjustment: Double = 0.0

        // 1. Peak/Slug hours (direct user input)
        if prefs.personalEnergyPeaks.contains(hour) {
            adjustment += 0.5
        }

        if prefs.personalEnergySlugs.contains(hour) {
            adjustment -= 0.5
        }

        // 2. Time-of-day energy patterns (morning/afternoon/evening)
        let timeOfDayAdjustment = getTimeOfDayEnergyAdjustment(for: hour)
        adjustment += timeOfDayAdjustment

        return max(-1.0, min(1.0, adjustment))
    }
    
    /// Get energy adjustment based on morning/afternoon/evening patterns from onboarding
    private func getTimeOfDayEnergyAdjustment(for hour: Int) -> Double {
        let prefs = UserPreferencesManager.shared
        let energyPatterns = prefs.performanceProfile.energyPatterns
        
        // Define time-of-day windows
        let timeOfDay: (energyLevel: Int, scale: String)
        
        switch hour {
        case 6...11:
            // Morning: 6 AM - 11 AM
            timeOfDay = (energyPatterns.morningEnergy, "morning")
        case 12...17:
            // Afternoon: 12 PM - 5 PM
            timeOfDay = (energyPatterns.afternoonEnergy, "afternoon")
        case 18...23, 0...5:
            // Evening/Night: 6 PM - 5 AM
            timeOfDay = (energyPatterns.eveningEnergy, "evening")
        default:
            return 0.0
        }
        
        // Convert energy level (1-5 scale) to adjustment (-0.3 to +0.3)
        // 1 = Very Low → -0.3
        // 2 = Low → -0.15
        // 3 = Medium → 0.0 (no adjustment)
        // 4 = High → +0.15
        // 5 = Very High → +0.3
        let adjustment = (Double(timeOfDay.energyLevel) - 3.0) * 0.15
        
        return adjustment
    }

    // MARK: - Adaptive Learning System

    func getCurrentLearningStage() -> LearningStage {
        let shouldRecalculate: Bool
        if let lastCalculation = lastMetricsCalculation {
            shouldRecalculate = Date().timeIntervalSince(lastCalculation) > 300
        } else {
            shouldRecalculate = true
        }

        if shouldRecalculate {
            cachedSystemMetrics = LearningStageEngine.calculateMetrics(from: energyProfileManager.energyProfiles)
            lastMetricsCalculation = Date()

            let newStage = cachedSystemMetrics?.determineLearningStage() ?? .unified
            if newStage != currentLearningStage {
                currentLearningStage = newStage
                AppLogger.info("Learning stage upgraded to: \(newStage.displayName)", category: .energy)
            }
        }

        return currentLearningStage
    }

    func getSystemMetrics() -> SystemMetrics {
        if cachedSystemMetrics == nil {
            _ = getCurrentLearningStage()
        }
        return cachedSystemMetrics ?? SystemMetrics(
            totalSamples: 0,
            hoursCovered: 0,
            contextTagUsage: 0,
            avgSamplesPerHour: 0,
            focusBlockRatio: 0,
            recentActivityDays: 0
        )
    }

    func invalidateLearningStage() {
        lastMetricsCalculation = nil
    }

    private func getUserFeedbackScore(profile: EnergyProfile, stage: LearningStage, hour: Int) -> Double {
        let feedbackHistory = profile.feedbackHistory

        switch stage {
        case .unified:
            return AdaptiveLearningAlgorithms.calculateUnifiedScore(feedbackHistory: feedbackHistory)

        case .qualityWeighted:
            return AdaptiveLearningAlgorithms.calculateQualityWeightedScore(feedbackHistory: feedbackHistory)

        case .contextAware:
            let currentDayOfWeek = Calendar.current.component(.weekday, from: Date())
            return AdaptiveLearningAlgorithms.calculateContextAwareScore(
                feedbackHistory: feedbackHistory,
                currentDayOfWeek: currentDayOfWeek,
                hour: hour
            )
        }
    }

    // MARK: - Context Insights (Phase 3)

    /// Get significant context tag correlations from all feedback data
    func getContextInsights(minimumImpact: Double = 0.3) -> [TagCorrelation] {
        // Aggregate all feedback history from all hours
        var allFeedback: [FeedbackDataPoint] = []
        for (_, profile) in energyProfileManager.energyProfiles {
            allFeedback.append(contentsOf: profile.feedbackHistory)
        }

        guard !allFeedback.isEmpty else { return [] }

        return AdaptiveLearningAlgorithms.getSignificantTagCorrelations(
            feedbackHistory: allFeedback,
            minimumImpact: minimumImpact
        )
    }

    // MARK: - Dependency Updates

    func setHealthKitManager(_ manager: HealthKitManager) {
        self.healthKitManager = manager
        setupSleepDebtObserver(manager: manager)
    }

    func setAttentionFatigueManager(_ manager: AttentionFatigueManager) {
        self.attentionFatigueManager = manager
    }

    func setDopamineManager(_ manager: DopamineManager) {
        self.dopamineManager = manager
    }

    func setRecoveryManager(_ manager: RecoveryManager) {
        self.recoveryManager = manager
    }

    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }

    // MARK: - Enhanced Energy Calculation

    /// Calculate enhanced energy score using adaptive weighted component formula
    /// FocusScore = W1*Circadian + W2*Dopamine + W3*Recovery + W4*Caffeine + W5*AttentionFatigue
    /// Where W1-W5 are learned weights that adapt based on user feedback
    private func calculateEnhancedEnergyScore(for hour: Int) -> Double {
        // Get current adaptive weights
        let weights = adaptiveWeightManager.getCurrentWeights()

        // Calculate all component scores
        let circadianScore = calculateCircadianComponent(for: hour)
        let dopamineScore = calculateDopamineComponent()
        let recoveryScore = calculateRecoveryComponent()
        let caffeineScore = calculateCaffeineComponent()
        let attentionFatigueScore = calculateAttentionFatigueComponent()

        // Store component scores for potential learning
        let componentScores: [EnergyComponent: Double] = [
            .circadian: circadianScore,
            .dopamine: dopamineScore,
            .recovery: recoveryScore,
            .caffeine: caffeineScore,
            .attentionFatigue: attentionFatigueScore
        ]

        // Adaptive weighted sum
        let weightedScore = (circadianScore * weights.circadian) +
                           (dopamineScore * weights.dopamine) +
                           (recoveryScore * weights.recovery) +
                           (caffeineScore * weights.caffeine) +
                           (attentionFatigueScore * weights.attentionFatigue)

        let finalScore = max(0.0, min(6.0, weightedScore)) // Clamp to 0-6 range

        // ✅ DISABLED: Old energy system logging (replaced by Scientific 3-pillar system)
        // Enhanced debug logging for component breakdown removed to reduce log noise
        // The new system logs are in EnergyScientificLogic and calculateScientificScore
        
        #if false // Disabled logging block
        // Enhanced debug logging for component breakdown
        let currentHour = Calendar.current.component(.hour, from: Date())
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = currentHour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        let percentage = Self.convertEnergyScoreToPercentage(finalScore)
        let level = Self.convertEnergyScoreToLevel(finalScore)

        AppLogger.info("""
        ⚡ Enhanced Energy Breakdown (Hour: \(hour), \(hoursAfterWake)h after wake):
        • Circadian: \(String(format: "%.2f", circadianScore)) × \(String(format: "%.2f", weights.circadian)) = \(String(format: "%.2f", circadianScore * weights.circadian))
        • Dopamine: \(String(format: "%.2f", dopamineScore)) × \(String(format: "%.2f", weights.dopamine)) = \(String(format: "%.2f", dopamineScore * weights.dopamine))
        • Recovery: \(String(format: "%.2f", recoveryScore)) × \(String(format: "%.2f", weights.recovery)) = \(String(format: "%.2f", recoveryScore * weights.recovery))
        • Caffeine: \(String(format: "%.2f", caffeineScore)) × \(String(format: "%.2f", weights.caffeine)) = \(String(format: "%.2f", caffeineScore * weights.caffeine))
        • Attention: \(String(format: "%.2f", attentionFatigueScore)) × \(String(format: "%.2f", weights.attentionFatigue)) = \(String(format: "%.2f", attentionFatigueScore * weights.attentionFatigue))
        ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
        Total: \(String(format: "%.2f", weightedScore)) → Final: \(String(format: "%.2f", finalScore)) → \(percentage)% (\(level))
        """, category: .energy)

        // Validation warnings for unrealistic evening scores
        if hoursAfterWake >= 16 && percentage > 40 {
            AppLogger.warning("⚠️ HIGH EVENING ENERGY DETECTED: \(percentage)% at \(hoursAfterWake)h after wake - investigate component scaling", category: .energy)
        }

        if hoursAfterWake >= 20 && percentage > 25 {
            AppLogger.warning("⚠️ UNREALISTIC BEDTIME ENERGY: \(percentage)% at \(hoursAfterWake)h after wake - check sleep window detection", category: .energy)
        }
        #endif

        return finalScore
    }

    private func calculateCircadianComponent(for hour: Int) -> Double {
        // 1. Base TCM energy score
        let systemScore = getTCMEnergyScore(for: hour)

        // 2. Onboarding preferences adjustment (50% weight)
        let onboardingAdjustment = getOnboardingEnergyAdjustmentGeneral(for: hour)
        var adjustedScore = systemScore + (onboardingAdjustment * 0.50)

        // 3. Progressive sleep debt adjustment (from HealthKit)
        // Sleep debt effects are time-dependent: minimal in morning (cortisol masking),
        // peak in afternoon (6-8h after wake), and persist into evening
        if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
            let sleepDebtHours = healthKit.sleepDebtHours
            let hoursAfterWake = getHoursAfterWake(for: hour)
            let sleepPenalty = calculateProgressiveSleepDebtPenalty(
                sleepDebtHours: sleepDebtHours,
                hoursAfterWake: hoursAfterWake
            )
            adjustedScore = max(AppConstants.SleepDebt.minimumEnergyScore, adjustedScore - sleepPenalty)
        }

        // ✅ REMOVED: Past bedtime penalty - energy score reflects actual energy state
        // Being awake past bedtime may be problematic for sleep, but if user is alert,
        // the energy score should reflect that actual capacity. Health consequences are tracked separately.

        return max(0.5, adjustedScore) // Ensure minimum energy
    }

    private func calculateDopamineComponent() -> Double {
        // Get current hour for evening adjustment
        let currentHour = Calendar.current.component(.hour, from: Date())
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = currentHour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Adjust base dopamine for time of day - lower in evening
        let baselineAdjustment: Double
        switch hoursAfterWake {
        case 16...18: baselineAdjustment = -0.5  // Evening decline
        case 19...21: baselineAdjustment = -1.0  // Pre-bedtime wind down
        default: baselineAdjustment = -1.5       // Should be sleeping
        }

        guard let dopamineManager = dopamineManager else {
            return max(1.0, 3.0 + baselineAdjustment) // Adjusted default
        }

        // Get dopamine energy boost (0.0 = no boost, 1.0 = maximum boost)
        let dopamineBoost = dopamineManager.getDopamineEnergyBoost()

        // Convert to 0-6 scale: base 3.0 + evening adjustment + boost range of -1.5 to +2.5
        let score = 3.0 + baselineAdjustment + (dopamineBoost * 2.5) - 1.5
        return max(0.5, min(6.0, score)) // Clamp to valid range
    }

    private func calculateRecoveryComponent() -> Double {
        // 1. Existing recovery sessions effectiveness
        let recoverySessionBoost = recoveryManager?.getRecoveryEnergyBoost() ?? 0.0

        // 2. NEW: Biphasic exercise effects via focus block data
        let exerciseEffect = calculateExerciseEnergyEffect()

        // Combine both recovery sources (cap total at 1.0)
        let combinedRecovery = min(1.0, recoverySessionBoost + exerciseEffect)

        // Convert to 0-6 scale: base 3.0 + boost range of 0 to +3.0
        let finalScore = 3.0 + (combinedRecovery * 3.0)

        return finalScore
    }

    private func calculateExerciseEnergyEffect() -> Double {
        guard let focusBlockManager = focusBlockManager else { return 0.0 }

        let now = Date()
        let last24Hours = now.addingTimeInterval(-24 * 3600) // 24-hour window for exercise effects

        // Get recent exercise focus blocks (completed workouts from HealthKit or manual)
        let allBlocks = focusBlockManager.focusBlocks
        let exerciseBlocks = allBlocks.filter { $0.type == FocusBlockType.exercise }
        let completedExerciseBlocks = exerciseBlocks.filter { $0.isCompleted }
        let completedBlocksWithDate = completedExerciseBlocks.filter { $0.completedAt != nil }
        let recentExercise = completedBlocksWithDate.filter { block in
            let completionTime = block.completedAt ?? block.actualEndTime ?? now
            return completionTime >= last24Hours
        }

        guard !recentExercise.isEmpty else {
            return 0.0 // No recent exercise
        }

        var totalExerciseEffect: Double = 0.0

        for exercise in recentExercise {
            let exerciseEndTime = exercise.completedAt ?? exercise.actualEndTime ?? now
            let hoursSinceExercise = now.timeIntervalSince(exerciseEndTime) / 3600.0

            // Get exercise intensity estimate from duration (longer = more intense for energy impact)
            let durationHours = exercise.duration / 3600.0
            let intensityEstimate = min(1.0, durationHours / 1.5) // Cap at 1.5 hours = max intensity

            // Biphasic effect based on research findings
            if hoursSinceExercise <= 2.0 {
                // Phase 1: Immediate fatigue (0-2 hours) - negative energy impact
                let fatigueDepth = intensityEstimate * 0.8 // Max 0.8 fatigue impact
                let recoveryProgress = hoursSinceExercise / 2.0 // 0 to 1 over 2 hours
                let currentFatigue = fatigueDepth * (1.0 - recoveryProgress)
                totalExerciseEffect -= currentFatigue // Subtract fatigue from total effect

            } else if hoursSinceExercise <= 24.0 {
                // Phase 2: Cognitive boost (2-24 hours) - positive energy impact from UCL 2024 study
                let timeSince2Hours = hoursSinceExercise - 2.0
                let decay = max(0.0, 1.0 - (timeSince2Hours / 22.0)) // Decay over remaining 22 hours
                let boost = intensityEstimate * 0.6 * decay // Max 0.6 boost, diminishing over time
                totalExerciseEffect += boost // Add boost to total effect
            }
        }

        // Cap total effect within reasonable bounds (-0.5 to +0.8)
        totalExerciseEffect = max(-0.5, min(0.8, totalExerciseEffect))

        #if DEBUG
        AppLogger.debug("🏃‍♂️ Exercise effect calculation: \(recentExercise.count) recent workouts, total effect: \(String(format: "%.2f", totalExerciseEffect))", category: .energy)
        #endif

        return totalExerciseEffect
    }

    private func calculateCaffeineComponent() -> Double {
        // Get recent coffee logs from existing CoffeeManager
        let now = Date()
        let last10Hours = now.addingTimeInterval(-10 * 3600) // 10-hour window from research

        // Get today's coffee logs (CoffeeManager tracks by day)
        let todayCoffees = CoffeeManager.shared.getCoffeeLogs(for: now)

        // Filter to only coffees within the 10-hour effect window
        let activeCoffees = todayCoffees.filter { coffee in
            coffee.timestamp >= last10Hours
        }

        guard !activeCoffees.isEmpty else {
            return 3.0 // No active caffeine effect
        }

        // Calculate caffeine effect based on timing and amount
        var totalCaffeineEffect: Double = 0.0

        for coffee in activeCoffees {
            let hoursSinceConsumption = now.timeIntervalSince(coffee.timestamp) / 3600.0

            // Assume standard 150mg per coffee (aligns with Institute of Medicine research)
            let caffeineAmount: Double = 150.0

            // Research-based effect: 150mg effective for 10+ hours with linear decay
            if hoursSinceConsumption <= 10.0 {
                let baseEffect = caffeineAmount / 150.0 // Normalize to 1.0 for standard coffee
                let timeDecay = max(0.0, 1.0 - (hoursSinceConsumption / 10.0)) // Linear decay
                let coffeeEffect = baseEffect * timeDecay
                totalCaffeineEffect += coffeeEffect
            }
        }

        // Cap total effect at reasonable maximum (equivalent to ~4 coffees)
        totalCaffeineEffect = min(totalCaffeineEffect, 4.0)

        // Add evening metabolism decay - caffeine less effective in evening
        let currentHour = Calendar.current.component(.hour, from: Date())
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = currentHour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        let eveningDecay: Double
        switch hoursAfterWake {
        case 16...18: eveningDecay = 0.7  // 70% effectiveness in evening
        case 19...21: eveningDecay = 0.4  // 40% effectiveness pre-bedtime
        default: eveningDecay = 0.2       // 20% effectiveness during sleep hours
        }

        let adjustedCaffeineEffect = totalCaffeineEffect * eveningDecay

        // Convert to 0-6 scale: base 2.5 (lower default) + effect boost up to +2.5
        let finalScore = 2.5 + (adjustedCaffeineEffect * 0.625) // Max boost of +2.5

        #if DEBUG
        AppLogger.debug("☕ Caffeine calculation: \(activeCoffees.count) active coffees, total effect: \(String(format: "%.2f", totalCaffeineEffect)), evening decay: \(String(format: "%.2f", eveningDecay)), adjusted: \(String(format: "%.2f", adjustedCaffeineEffect)), score: \(String(format: "%.2f", finalScore))", category: .energy)
        #endif

        return finalScore
    }

    private func calculateAttentionFatigueComponent() -> Double {
        // Get current hour for time-based fatigue accumulation
        let currentHour = Calendar.current.component(.hour, from: Date())
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = currentHour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Base fatigue accumulation throughout the day (even without focus blocks)
        let baseFatigueByHour: Double
        switch hoursAfterWake {
        case 0...4: baseFatigueByHour = 0.1   // Fresh in morning
        case 5...8: baseFatigueByHour = 0.2   // Slight accumulation
        case 9...12: baseFatigueByHour = 0.3  // Mid-day fatigue
        case 13...15: baseFatigueByHour = 0.4 // Post-lunch dip
        case 16...18: baseFatigueByHour = 0.6 // Evening fatigue
        case 19...21: baseFatigueByHour = 0.8 // Pre-bedtime high fatigue
        default: baseFatigueByHour = 0.9      // Should be sleeping
        }

        guard let attentionFatigueManager = attentionFatigueManager else {
            // Without manager, use time-based fatigue only
            return max(1.0, 6.0 - (baseFatigueByHour * 4.0)) // Start at 6.0, reduce by up to 4 points
        }

        // Get fatigue impact from actual focus blocks (0.0 = no reduction, 1.0 = maximum reduction)
        let blockFatigueImpact = attentionFatigueManager.getFatigueEnergyImpact()

        // Combine time-based and block-based fatigue (weighted average)
        let combinedFatigue = (baseFatigueByHour * 0.4) + (blockFatigueImpact * 0.6)

        // Convert to 0-6 scale: start at 6.0 and reduce by combined fatigue
        return max(0.5, 6.0 - (combinedFatigue * 4.5)) // Max reduction of 4.5 points, minimum 0.5
    }

    // MARK: - Energy Presentation & UI Helpers
    // Merged from EnergyScoringEngine.swift

    /// Convert energy score (0-6) to human-readable level
    static func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 0..<1.0: return "Sleep"  // Sleep window (0.5 score)
        case 1.0..<1.5: return "Very Low"
        case 1.5..<2.5: return "Low"
        case 2.5..<3.5: return "Medium-Low"
        case 3.5..<4.5: return "Medium"
        case 4.5..<5.5: return "Medium-High"
        case 5.5...6.0: return "High"
        default: return "Medium"
        }
    }

    /// Convert energy score (0-6) to percentage (0-100%)
    /// Normalizes against the realistic waking range [0.5, 6.0] so that
    /// the low end of daytime scores doesn't waste percentage space.
    /// A raw score of 0.5 → 0%, 6.0 → 100%.
    static func convertEnergyScoreToPercentage(_ score: Double) -> Int {
        guard score.isFinite, score >= 0.0 else { return 0 }
        let minWaking = 0.5
        let maxWaking = 6.0
        let normalized = (score - minWaking) / (maxWaking - minWaking) * 100.0
        return Int(max(0, min(100.0, normalized)))
    }

    /// Convert energy score to chart display percentage using the configurable anchor.
    /// Matches DailyEnergyMetrics.workEnergyPercentage (Logbook) for app-wide consistency.
    /// AppConstants.EnergyScoring.chartNormalizationAnchor = 100%.
    static func convertEnergyScoreToChartPercentage(_ score: Double) -> Int {
        guard score.isFinite, score >= 0 else { return 0 }
        let anchor = AdaptiveChartAnchorService.shared.currentAnchor()
        let percentage = (score / anchor) * 100.0
        return Int(round(min(AppConstants.EnergyScoring.chartMaxPercentage, percentage)))
    }

    /// Convert energy score (0-6) to progress value (0.0-1.0) for UI components
    /// Consistent with convertEnergyScoreToPercentage: maps waking range [0.5, 6.0] to [0, 1].
    static func convertEnergyScoreToProgress(_ score: Double) -> Double {
        return max(0, min(1.0, (score - 0.5) / 5.5))
    }

    /// Get thermal color for Smart energy mode (based on score)
    /// @deprecated Use EnergyColorSystem.getEnergyColor(score:) instead
    static func getSmartEnergyColor(for score: Double) -> Color {
        return EnergyColorSystem.getEnergyColor(score: score)
    }

    /// Get thermal color for TCM energy mode (based on level string)
    /// @deprecated Use EnergyColorSystem.getEnergyColor(level:) instead
    static func getTCMEnergyColor(for energyLevel: String) -> Color {
        return EnergyColorSystem.getEnergyColor(level: energyLevel)
    }

    /// Get performance match color (traffic light system)
    static func getMatchColor(for percentage: Int) -> Color {
        switch percentage {
        case 80...100: return Color.emeraldGreen    // Excellent - Green
        case 40..<80: return .orange                // Good/Fair - Orange
        default: return .red                        // Poor - Red
        }
    }

    /// Get energy level for a specific time (respects display mode)
    func getEnergyLevel(for time: Date, energyDisplayMode: Bool) -> String {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = getUserEnergyScore(for: hour)
            return Self.convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional energy calculation
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
        }
    }

    /// Get energy color for a specific time (respects display mode)
    func getEnergyColor(for time: Date, energyDisplayMode: Bool) -> Color {
        let hour = Calendar.current.component(.hour, from: time)

        if energyDisplayMode {
            // Smart mode - thermal scale based on score
            let energyScore = getUserEnergyScore(for: hour)
            return Self.getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - thermal scale based on TCM level
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
            return Self.getTCMEnergyColor(for: energyLevel)
        }
    }

    /// Get match percentage for a focus block at a specific time
    func getMatchPercentage(for focusBlock: FocusBlock, at time: Date, energyDisplayMode: Bool) -> Int {
        let hour = Calendar.current.component(.hour, from: time)
        let energyScore = energyDisplayMode ?
            getUserActivityEnergyScore(for: focusBlock.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(
                SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
            )

        let match = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: energyScore,
            activityType: ActivityTypeMapper.activityType(for: focusBlock.type)
        )

        return Int(match)
    }

    // MARK: - Wake-Relative Activity Optimization
    // Merged from EnergyScoringEngine.swift

    /// Get optimal hours for an activity type (wake-relative)
    static func getOptimalTimeForActivity(_ activityType: ActivityType) -> [Int] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        switch activityType {
        case .deepWork:
            // 2-4 hours after wake (cortisol peak + rising body temp)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24]
        case .creative:
            // 2-4 hours OR 8-10 hours after wake (two creative peaks)
            return [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .administrative:
            // 4-6 hours after wake (sustained energy, post-peak)
            return [(wakeHour + 4) % 24, (wakeHour + 5) % 24]
        case .physical:
            // 8-10 hours after wake (afternoon peak for exercise)
            return [(wakeHour + 8) % 24, (wakeHour + 9) % 24]
        case .social:
            // 5-6 hours (lunch) OR 12-13 hours after wake (evening)
            return [(wakeHour + 5) % 24, (wakeHour + 12) % 24]
        case .learning:
            // 10-11 hours after wake (memory consolidation window)
            return [(wakeHour + 10) % 24, (wakeHour + 11) % 24]
        case .recovery:
            // 6-7 hours after wake (natural afternoon dip)
            return [(wakeHour + 6) % 24, (wakeHour + 7) % 24]
        }
    }

    /// Check if an activity is optimal for a given hour
    static func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool {
        let optimalHours = getOptimalTimeForActivity(activityType)
        return optimalHours.contains(hour) || optimalHours.contains(hour - 1) // Allow 1-hour window
    }

    /// Get energy mismatch warning for an activity scheduled at a suboptimal hour
    static func getEnergyMismatchWarning(
        for activityType: ActivityType,
        at hour: Int,
        energyProfileManager: EnergyDataManager?
    ) -> String? {
        let currentEnergyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
        let optimalEnergyLevel = activityType.optimalEnergyLevel

        if currentEnergyLevel != optimalEnergyLevel {
            let optimalTimes = getOptimalTimeForActivity(activityType)
            let timeStrings = optimalTimes.map { "\($0):00" }.joined(separator: " or ")

            switch activityType {
            case .deepWork:
                return "⚠️ Deep work is most effective during peak energy hours (\(timeStrings))"
            case .physical:
                return "⚠️ Exercise performs best during afternoon energy peak (\(timeStrings))"
            case .recovery:
                return "⚠️ Recovery activities are most beneficial during natural energy dips (\(timeStrings))"
            case .learning:
                return "⚠️ Learning is optimized during memory consolidation windows (\(timeStrings))"
            default:
                return nil
            }
        }

        return nil
    }

    // MARK: - Meal Timing (Wake-Relative)
    // Merged from EnergyScoringEngine.swift

    /// Get breakfast window (wake+1 to wake+3 hours)
    static func getBreakfastWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 1) % 24, wakeMinute),
            end: ((wakeHour + 3) % 24, wakeMinute)
        )
    }

    /// Get lunch window (wake+5 to wake+7 hours)
    static func getLunchWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 5) % 24, wakeMinute),
            end: ((wakeHour + 7) % 24, wakeMinute)
        )
    }

    /// Get dinner window (wake+11 to wake+13 hours)
    static func getDinnerWindow() -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        return (
            start: ((wakeHour + 11) % 24, wakeMinute),
            end: ((wakeHour + 13) % 24, wakeMinute)
        )
    }

    /// Check if current time is within a meal window
    static func isCurrentMealTime(
        _ startHour: Int,
        _ startMinute: Int,
        _ endHour: Int,
        _ endMinute: Int,
        currentTime: Date
    ) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    // MARK: - Caffeine Timing (Huberman Protocol)
    // Merged from EnergyScoringEngine.swift

    /// Get optimal caffeine window (wake+2.5h to sleep−10h).
    /// Opens after CAR has decayed ~25% (h≈2.5); closes 10h before sleep
    /// to respect caffeine's ~5h half-life and protect sleep onset.
    static func getCaffeineWindow() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        // CAR peaks at h=2.0; window opens when CAR has decayed ~25% (h≈2.5)
        let caffeineStart = calendar.date(byAdding: .minute, value: 150, to: wakeTime) ?? wakeTime
        // Caffeine half-life: close window 10h before sleep
        let caffeineEnd = calendar.date(byAdding: .hour, value: -10, to: sleepTime) ?? wakeTime
        return (start: caffeineStart, end: caffeineEnd)
    }

    /// Check if current time is within caffeine window
    static func isInCaffeineWindow(currentTime: Date) -> Bool {
        let window = getCaffeineWindow()
        return currentTime >= window.start && currentTime <= window.end
    }

    // MARK: - Activity-Specific Fatigue Calculation (Phase 1 Enhancement)

    /// Calculate fatigue specific to user's baseline for this activity
    /// Returns: 0.0 (no fatigue) to 1.0 (completely fatigued)
    func calculateActivitySpecificFatigue(
        for activityType: FocusBlockType,
        blocksCompletedToday: Int
    ) -> Double {
        let userPreferencesManager = UserPreferencesManager.shared
        let maxCapacity = userPreferencesManager.getMaxBlocksCapacity(for: activityType.rawValue)
        let fatigueMultiplier = userPreferencesManager.getFatigueMultiplier(for: activityType.rawValue)

        // Simple linear fatigue: (blocks completed / max capacity)
        let baseFatigue = Double(blocksCompletedToday) / Double(maxCapacity)
        let adjustedFatigue = baseFatigue * fatigueMultiplier

        #if DEBUG
        AppLogger.debug(
            "🔋 Activity-specific fatigue for \(activityType.displayName): " +
            "\(blocksCompletedToday) blocks / \(maxCapacity) capacity " +
            "× \(fatigueMultiplier) multiplier = \(adjustedFatigue)",
            category: .energy
        )
        #endif

        return min(1.0, adjustedFatigue)
    }

    /// Calculate cumulative attention fatigue across all activities today
    /// Returns: 0.0 to 1.0 (total mental fatigue)
    func calculateCumulativeAttentionFatigue(fatigueByActivity: [String: Double]) -> Double {
        // Weight more demanding activities higher
        let weights: [String: Double] = [
            FocusBlockType.deepWork.rawValue: 0.35,      // Most demanding
            FocusBlockType.learning.rawValue: 0.30,      // Also demanding
            FocusBlockType.meeting.rawValue: 0.15,       // Different fatigue
            FocusBlockType.creative.rawValue: 0.12,
            FocusBlockType.admin.rawValue: 0.05,         // Least demanding
            FocusBlockType.exercise.rawValue: 0.03
        ]

        var totalFatigue: Double = 0.0
        for (activityId, fatigue) in fatigueByActivity {
            let weight = weights[activityId] ?? 0.1
            totalFatigue += fatigue * weight
        }

        #if DEBUG
        AppLogger.debug(
            "📊 Cumulative attention fatigue: \(totalFatigue)",
            category: .energy
        )
        #endif

        return min(1.0, totalFatigue)
    }

    /// Enhanced activity energy calculation using personalized baselines
    /// This method augments the existing energy scoring with activity-specific fatigue
    func calculateEnhancedActivityEnergy(
        for activityType: FocusBlockType,
        blocksCompletedToday: Int
    ) -> Double {
        // Use personalized baseline instead of generic
        let activitySpecificFatigue = calculateActivitySpecificFatigue(
            for: activityType,
            blocksCompletedToday: blocksCompletedToday
        )

        // Apply existing energy scoring logic
        let baseEnergy = 100.0 * (1.0 - activitySpecificFatigue)

        // Apply other existing modifiers (sleep, circadian, etc.) - SAFE: uses existing methods
        let sleepAdjustment = healthKitManager?.sleepDebt != nil ?
            (1.0 - calculateSleepDebtPenalty()) : 1.0  // Safe fallback if no sleep data
        let circadianAdjustment = getUserEnergyScore(for: Calendar.current.component(.hour, from: Date())) / 100.0

        let finalEnergy = baseEnergy * sleepAdjustment * circadianAdjustment

        #if DEBUG
        AppLogger.debug(
            "⚡ Enhanced activity energy for \(activityType.displayName): " +
            "base=\(baseEnergy) × sleep=\(sleepAdjustment) × circadian=\(circadianAdjustment) = \(finalEnergy)",
            category: .energy
        )
        #endif

        return max(0, min(100, finalEnergy))
    }

    /// SAFE sleep debt calculation with permission checks
    private func calculateSleepDebtPenalty() -> Double {
        // SAFE: Check PermissionManagerV2 first before using HealthKit data
        guard PermissionManagerV2.shared.healthKitEnabled,
              PermissionManagerV2.shared.healthKitState == .granted else {
            #if DEBUG
            AppLogger.debug("⚠️ HealthKit not available - using default sleep penalty", category: .energy)
            #endif
            return 0.0  // No penalty if no data
        }

        // Use existing HealthKitManager patterns
        guard let sleepDebt = healthKitManager?.sleepDebt, sleepDebt > 0 else {
            return 0.0
        }

        let hoursOfDebt = sleepDebt / 3600.0

        switch hoursOfDebt {
        case 0..<0.5:
            return 0.0  // No penalty for < 30 min debt
        case 0.5..<1.0:
            return 0.2  // Light penalty
        case 1.0..<2.0:
            return 0.5  // Moderate penalty
        case 2.0..<3.0:
            return 1.0  // Significant penalty
        default:
            return 1.5  // Severe penalty for 3+ hours debt
        }
    }
    
    // MARK: - Progressive Sleep Debt Model
    
    /// Calculate hours after wake for a given hour
    /// Helper method to avoid code duplication
    private func getHoursAfterWake(for hour: Int) -> Int {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 {
            hoursAfterWake += 24
        }
        return hoursAfterWake
    }
    
    /// Calculate progressive sleep debt penalty based on hours awake
    ///
    /// Scientific basis:
    /// - Morning cortisol masks sleep debt (minimal penalty 0-2h after wake)
    /// - Adenosine accumulates throughout day (increasing penalty)
    /// - Peak impairment in afternoon (2-4pm window, ~6-8h after wake)
    /// - Effects persist into evening
    ///
    /// - Parameters:
    ///   - sleepDebtHours: Hours of sleep debt
    ///   - hoursAfterWake: Hours since wake time
    /// - Returns: Progressive sleep debt penalty (0-6 scale)
    private func calculateProgressiveSleepDebtPenalty(
        sleepDebtHours: Double,
        hoursAfterWake: Int
    ) -> Double {
        // Base penalty per hour of sleep debt
        let basePenaltyPerHour = AppConstants.SleepDebt.energyPenaltyPerHour // 0.625
        
        // Time-of-day multiplier based on hours awake
        // This models the progressive nature of sleep debt effects
        let timeMultiplier: Double
        
        switch hoursAfterWake {
        case 0..<2:
            // Early morning: Cortisol masking effect
            // Minimal penalty (20% of base) - user feels relatively okay
            timeMultiplier = 0.2
            
        case 2..<4:
            // Morning: Cortisol declining, adenosine starting to show
            // Moderate penalty (40% of base)
            timeMultiplier = 0.4
            
        case 4..<6:
            // Mid-morning: Sleep debt becoming more apparent
            // Increased penalty (60% of base)
            timeMultiplier = 0.6
            
        case 6..<8:
            // Afternoon: Peak impairment window (2-4pm typical)
            // Maximum penalty (100% of base) - this is when you feel worst
            timeMultiplier = 1.0
            
        case 8..<10:
            // Late afternoon: Still high impairment
            // High penalty (90% of base)
            timeMultiplier = 0.9
            
        case 10..<12:
            // Early evening: Effects persist but slightly less
            // Moderate-high penalty (75% of base)
            timeMultiplier = 0.75
            
        case 12..<14:
            // Evening: Still elevated but circadian helps slightly
            // Moderate penalty (60% of base)
            timeMultiplier = 0.6
            
        default:
            // Late evening: Should be sleeping
            // High penalty (80% of base) - sleep debt makes it harder to stay awake
            timeMultiplier = 0.8
        }
        
        // Calculate progressive penalty
        let progressivePenalty = sleepDebtHours * basePenaltyPerHour * timeMultiplier
        
        // Additional: Exponential accumulation for severe sleep debt
        // If sleep debt > 3 hours, effects compound more rapidly
        let compoundingFactor: Double
        if sleepDebtHours > 3.0 {
            // Exponential increase: 1.2x for 3-4h, 1.5x for 4-5h, 2.0x for 5h+
            compoundingFactor = 1.0 + (sleepDebtHours - 3.0) * 0.3
        } else {
            compoundingFactor = 1.0
        }
        
        let finalPenalty = progressivePenalty * compoundingFactor
        
        #if DEBUG
        AppLogger.debug(
            "😴 Progressive sleep debt: \(String(format: "%.1f", sleepDebtHours))h debt, " +
            "\(hoursAfterWake)h awake → penalty: \(String(format: "%.2f", finalPenalty)) " +
            "(multiplier: \(String(format: "%.0f", timeMultiplier * 100))%, " +
            "compounding: \(String(format: "%.2f", compoundingFactor))x)",
            category: .energy
        )
        #endif
        
        return finalPenalty
    }

    // MARK: - Phase 2: Dopamine Tracking System

    /// Current dopamine state (persistent across app sessions)
    private var dopamineState = DopamineState(timestamp: Date())

    /// Calculate dopamine contribution to energy score
    /// Returns: -1.0 to +1.0 (negative = penalty, positive = boost)
    func calculateDopamineContribution(for activityType: FocusBlockType) -> Double {
        guard let dopamineProfile = UserPreferencesManager.shared.getDopamineProfile(for: activityType) else {
            #if DEBUG
            AppLogger.debug("⚠️ No dopamine profile found - using default", category: .energy)
            #endif
            return 0.0  // Neutral if no profile
        }

        // Calculate individual components
        let noveltyScore = calculateNoveltyScore(for: activityType, profile: dopamineProfile)
        let successBoost = calculateSuccessBoost(profile: dopamineProfile)
        let switchingPenalty = calculateTaskSwitchingPenalty(profile: dopamineProfile)

        // Weighted combination based on user's profile
        let dopamineContribution =
            (noveltyScore * dopamineProfile.noveltyWeight) +
            (successBoost * dopamineProfile.successWeight) -
            (switchingPenalty * dopamineProfile.taskSwitchingWeight)

        #if DEBUG
        AppLogger.debug(
            "🧠 Dopamine contribution for \(activityType.displayName): " +
            "novelty=\(noveltyScore) × \(dopamineProfile.noveltyWeight) + " +
            "success=\(successBoost) × \(dopamineProfile.successWeight) - " +
            "switching=\(switchingPenalty) × \(dopamineProfile.taskSwitchingWeight) = \(dopamineContribution)",
            category: .energy
        )
        #endif

        return max(-1.0, min(1.0, dopamineContribution))
    }

    /// Enhanced dopamine calculation with task/project/novelty info (Phase 2.5)
    func calculateEnhancedDopamineContribution(
        for activityType: FocusBlockType,
        taskName: String? = nil,
        projectName: String? = nil,
        userNoveltyRating: Double? = nil
    ) -> Double {
        guard let dopamineProfile = UserPreferencesManager.shared.getDopamineProfile(for: activityType) else {
            #if DEBUG
            AppLogger.debug("⚠️ No dopamine profile found - using basic calculation", category: .energy)
            #endif
            return calculateDopamineContribution(for: activityType)
        }

        // Calculate individual components with enhanced novelty
        let noveltyScore = calculateEnhancedNoveltyScore(
            for: activityType,
            taskName: taskName,
            projectName: projectName,
            userNoveltyRating: userNoveltyRating,
            profile: dopamineProfile
        )
        let successBoost = calculateSuccessBoost(profile: dopamineProfile)
        let switchingPenalty = calculateTaskSwitchingPenalty(profile: dopamineProfile)

        // Weighted combination based on user's profile
        let dopamineContribution =
            (noveltyScore * dopamineProfile.noveltyWeight) +
            (successBoost * dopamineProfile.successWeight) -
            (switchingPenalty * dopamineProfile.taskSwitchingWeight)

        #if DEBUG
        AppLogger.debug(
            "🧠 Enhanced dopamine contribution for \(activityType.displayName): " +
            "novelty=\(noveltyScore) × \(dopamineProfile.noveltyWeight) + " +
            "success=\(successBoost) × \(dopamineProfile.successWeight) - " +
            "switching=\(switchingPenalty) × \(dopamineProfile.taskSwitchingWeight) = \(dopamineContribution)" +
            (taskName != nil ? " (Task: \(taskName!))" : "") +
            (projectName != nil ? " (Project: \(projectName!))" : "") +
            (userNoveltyRating != nil ? " (User Novelty: \(userNoveltyRating!))" : ""),
            category: .energy
        )
        #endif

        return max(-1.0, min(1.0, dopamineContribution))
    }

    /// Calculate novelty score for activity type
    private func calculateNoveltyScore(for activityType: FocusBlockType, profile: DopamineProfile) -> Double {
        let noveltyScore = dopamineState.getNoveltyScore(for: activityType.rawValue)

        // Apply activity-specific modifier
        if profile.noveltyHelpsFocus {
            return noveltyScore  // Full novelty benefit
        } else {
            return noveltyScore * 0.3  // Reduced benefit (some activities need routine)
        }
    }

    /// Enhanced novelty calculation using task/project/user rating (Phase 2.5)
    private func calculateEnhancedNoveltyScore(
        for activityType: FocusBlockType,
        taskName: String? = nil,
        projectName: String? = nil,
        userNoveltyRating: Double? = nil,
        profile: DopamineProfile
    ) -> Double {
        let noveltyScore = dopamineState.getEnhancedNoveltyScore(
            for: activityType.rawValue,
            taskName: taskName,
            projectName: projectName,
            userNoveltyRating: userNoveltyRating
        )

        // Apply activity-specific modifier
        if profile.noveltyHelpsFocus {
            return noveltyScore  // Full novelty benefit
        } else {
            return noveltyScore * 0.3  // Reduced benefit (some activities need routine)
        }
    }

    /// Calculate success boost based on recent performance
    private func calculateSuccessBoost(profile: DopamineProfile) -> Double {
        let successBoost = dopamineState.getSuccessBoost()

        return profile.successDrivesEngagement ? successBoost : successBoost * 0.5
    }

    /// Calculate task switching penalty
    private func calculateTaskSwitchingPenalty(profile: DopamineProfile) -> Double {
        let switchingPenalty = dopamineState.getSwitchingPenalty()

        return switchingPenalty * profile.taskSwitchingCostMultiplier
    }

    /// Record activity completion for dopamine tracking
    func recordActivityCompletion(
        activityType: FocusBlockType,
        taskName: String? = nil,
        projectName: String? = nil,
        energyRating: Double? = nil
    ) {
        dopamineState.recordActivity(
            activityType.rawValue,
            taskName: taskName,
            projectName: projectName,
            rating: energyRating
        )

        var logMessage = "📝 Recorded activity: \(activityType.displayName)"
        if let task = taskName { logMessage += " (Task: \(task))" }
        if let project = projectName { logMessage += " (Project: \(project))" }
        if let rating = energyRating { logMessage += " with rating \(rating)" }

        #if DEBUG
        AppLogger.debug(logMessage, category: .energy)
        #endif
    }

    /// Record task switch for penalty calculation
    func recordTaskSwitch(from: FocusBlockType, to: FocusBlockType) {
        dopamineState.recordTaskSwitch(from: from.rawValue, to: to.rawValue)

        #if DEBUG
        AppLogger.debug(
            "🔄 Recorded task switch: \(from.displayName) → \(to.displayName)",
            category: .energy
        )
        #endif
    }

    /// Enhanced energy calculation with dopamine layer
    /// This is the new unified calculation method for Phase 2
    func calculateEnhancedEnergyWithDopamine(
        for activityType: FocusBlockType,
        blocksCompletedToday: Int,
        at time: Date = Date()
    ) -> Double {
        // Get base components (Phase 1)
        let circadianScore = Double(getUserEnergyScore(for: Calendar.current.component(.hour, from: time)))
        let sleepPenalty = calculateSleepDebtPenalty() * 100.0  // Convert to 0-100 scale
        let activityFatigue = calculateActivitySpecificFatigue(for: activityType, blocksCompletedToday: blocksCompletedToday) * 100.0

        // Get dopamine contribution (Phase 2)
        let dopamineContribution = calculateDopamineContribution(for: activityType) * 20.0  // Scale to 0-20 impact

        // Combine all factors
        let energyScore = circadianScore - sleepPenalty - activityFatigue + dopamineContribution

        #if DEBUG
        AppLogger.debug(
            "⚡ Enhanced energy score for \(activityType.displayName): " +
            "circadian=\(circadianScore) - sleep=\(sleepPenalty) - fatigue=\(activityFatigue) + dopamine=\(dopamineContribution) = \(energyScore)",
            category: .energy
        )
        #endif

        return max(0, min(100, energyScore))
    }

    /// Enhanced energy calculation with dopamine and task/project tracking (Phase 2.5)
    func calculateEnhancedEnergyWithDopamine(
        for activityType: FocusBlockType,
        blocksCompletedToday: Int,
        taskName: String? = nil,
        projectName: String? = nil,
        userNoveltyRating: Double? = nil,
        at time: Date = Date()
    ) -> Double {
        // Get base components (Phase 1)
        let circadianScore = Double(getUserEnergyScore(for: Calendar.current.component(.hour, from: time)))
        let sleepPenalty = calculateSleepDebtPenalty() * 100.0  // Convert to 0-100 scale
        let activityFatigue = calculateActivitySpecificFatigue(for: activityType, blocksCompletedToday: blocksCompletedToday) * 100.0

        // Get enhanced dopamine contribution (Phase 2.5)
        let dopamineContribution = calculateEnhancedDopamineContribution(
            for: activityType,
            taskName: taskName,
            projectName: projectName,
            userNoveltyRating: userNoveltyRating
        ) * 20.0  // Scale to 0-20 impact

        // Combine all factors
        let energyScore = circadianScore - sleepPenalty - activityFatigue + dopamineContribution

        #if DEBUG
        AppLogger.debug(
            "⚡ Enhanced energy score (Phase 2.5) for \(activityType.displayName): " +
            "circadian=\(circadianScore) - sleep=\(sleepPenalty) - fatigue=\(activityFatigue) + dopamine=\(dopamineContribution) = \(energyScore)" +
            (taskName != nil ? " (Task: \(taskName!))" : "") +
            (projectName != nil ? " (Project: \(projectName!))" : "") +
            (userNoveltyRating != nil ? " (User Novelty: \(userNoveltyRating!))" : ""),
            category: .energy
        )
        #endif

        return max(0, min(100, energyScore))
    }

    /// Get current dopamine state for debugging
    func getDopamineState() -> DopamineState {
        return dopamineState
    }

    /// Reset dopamine state (for testing or daily reset)
    func resetDopamineState() {
        dopamineState = DopamineState(timestamp: Date())
        AppLogger.info("🔄 Reset dopamine state", category: .energy)
    }
    
    // MARK: - Future Hour Calculation
    
    /// Get energy score for future hour using current mitochondrial score + time adjustments
    /// 
    /// This function calculates future energy by:
    /// 1. Starting with current mitochondrial score (includes all current context)
    /// 2. Adjusting for circadian rhythm shift (TCM base)
    /// 3. Applying time-decay factors (coffee, meals, exercise)
    /// 4. Adjusting for sleep debt progression and bedtime penalty
    ///
    /// - Parameters:
    ///   - hour: Target hour (0-23)
    ///   - currentMitochondrialScore: Current energy score from mitochondrial calculation
    ///   - currentPillarBreakdown: Current pillar breakdown (optional, for meal decay)
    /// - Returns: Predicted energy score for the future hour
    /// Note: This method accepts the old mitochondrial PillarBreakdown type (legacy parameter, not used in calculation)
    /// The parameter type is inferred from call sites which pass CellularEnergyResult.pillarBreakdown
    /// Using generic type to avoid PillarBreakdown ambiguity (method doesn't use this parameter anyway)
    func getUserEnergyScoreForFuture<T: Codable>(
        hour: Int,
        currentMitochondrialScore: Double,
        currentPillarBreakdown: T? = nil
    ) -> Double {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        guard let targetTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
            // Fallback to standard calculation
            return getUserEnergyScore(for: hour)
        }
        
        // ✅ NEW: Use universal TCM-based modifier system with future mode
        let context = EnergyCalculationContext.future(
            targetTime: targetTime,
            currentTime: now
        )
        let result = calculateEnergyScoreWithModifiers(context: context)
        
        return result.score
    }
    
    // MARK: - Time Decay Helper Functions
    
    /// Calculate coffee decay from current time to future time (5-hour half-life model)
    private func calculateCoffeeDecayToFutureTime(from currentTime: Date, to futureTime: Date) -> Double {
        let coffeeManager = CoffeeManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: currentTime)
        
        // Get today's coffee logs
        let todaysCoffee = coffeeManager.coffeeLogs.filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
        guard !todaysCoffee.isEmpty else { return 0.0 }
        
        var totalCaffeineEffectAtCurrent: Double = 0.0
        var totalCaffeineEffectAtFuture: Double = 0.0
        
        for coffeeLog in todaysCoffee {
            let hoursSinceCoffeeAtCurrent = currentTime.timeIntervalSince(coffeeLog.timestamp) / 3600
            let hoursSinceCoffeeAtFuture = futureTime.timeIntervalSince(coffeeLog.timestamp) / 3600
            
            // Calculate effect at current time (5-hour half-life model)
            let effectAtCurrent = calculateCaffeineEffect(hoursSince: hoursSinceCoffeeAtCurrent)
            totalCaffeineEffectAtCurrent += effectAtCurrent
            
            // Calculate effect at future time
            let effectAtFuture = calculateCaffeineEffect(hoursSince: hoursSinceCoffeeAtFuture)
            totalCaffeineEffectAtFuture += effectAtFuture
        }
        
        // Return the difference (decay from current to future)
        return totalCaffeineEffectAtFuture - totalCaffeineEffectAtCurrent
    }
    
    /// Calculate caffeine effect using 5-hour half-life model (from NeuralResourceCalculator)
    private func calculateCaffeineEffect(hoursSince: Double) -> Double {
        if hoursSince < 0 {
            return 0.0  // Future coffee
        } else if hoursSince < 0.5 {
            // Peak onset: 30 min (ramp up)
            return 1.5 * (hoursSince / 0.5)
        } else if hoursSince < 3.0 {
            // Peak effect: 30 min - 3 hours
            return 1.5
        } else if hoursSince < 5.0 {
            // First half-life: 3-5 hours (linear decay)
            let decayFactor = (5.0 - hoursSince) / 2.0
            return 1.5 * decayFactor
        } else if hoursSince < 10.0 {
            // Second half-life: 5-10 hours
            let decayFactor = (10.0 - hoursSince) / 5.0
            return 0.75 * decayFactor
        } else {
            // After 10 hours, negligible effect
            return 0.0
        }
    }
    
    /// Calculate exercise decay from current time to future time (biphasic model)
    private func calculateExerciseDecayToFutureTime(from currentTime: Date, to futureTime: Date) -> Double {
        guard let focusBlockManager = focusBlockManager else { return 0.0 }
        
        let last24Hours = currentTime.addingTimeInterval(-24 * 3600)
        let allBlocks = focusBlockManager.focusBlocks
        let exerciseBlocks = allBlocks.filter { $0.type == FocusBlockType.exercise }
        let completedExerciseBlocks = exerciseBlocks.filter { $0.isCompleted && $0.completedAt != nil }
        let recentExercise = completedExerciseBlocks.filter { block in
            let completionTime = block.completedAt ?? block.actualEndTime ?? currentTime
            return completionTime >= last24Hours
        }
        
        guard !recentExercise.isEmpty else { return 0.0 }
        
        var totalEffectAtCurrent: Double = 0.0
        var totalEffectAtFuture: Double = 0.0
        
        for exercise in recentExercise {
            let exerciseEndTime = exercise.completedAt ?? exercise.actualEndTime ?? currentTime
            let hoursSinceAtCurrent = currentTime.timeIntervalSince(exerciseEndTime) / 3600.0
            let hoursSinceAtFuture = futureTime.timeIntervalSince(exerciseEndTime) / 3600.0
            
            // Get exercise intensity estimate
            let durationHours = exercise.duration / 3600.0
            let intensityEstimate = min(1.0, durationHours / 1.5)
            
            // Calculate effect at current time (biphasic model)
            let effectAtCurrent = calculateExerciseBiphasicEffect(
                hoursSince: hoursSinceAtCurrent,
                intensity: intensityEstimate
            )
            totalEffectAtCurrent += effectAtCurrent
            
            // Calculate effect at future time
            let effectAtFuture = calculateExerciseBiphasicEffect(
                hoursSince: hoursSinceAtFuture,
                intensity: intensityEstimate
            )
            totalEffectAtFuture += effectAtFuture
            
            // Morning exercise bonus (if exercise happened 6 AM - 12 PM)
            let calendar = Calendar.current
            let exerciseHour = calendar.component(.hour, from: exerciseEndTime)
            if exerciseHour >= 6 && exerciseHour <= 12 {
                // Bonus applies to both current and future (doesn't decay)
                totalEffectAtCurrent += 0.3
                totalEffectAtFuture += 0.3
            }
        }
        
        // Return the difference (decay from current to future)
        return totalEffectAtFuture - totalEffectAtCurrent
    }
    
    /// Calculate exercise biphasic effect (from EnergyScoringEngine)
    private func calculateExerciseBiphasicEffect(hoursSince: Double, intensity: Double) -> Double {
        if hoursSince <= 2.0 {
            // Phase 1: Immediate fatigue (0-2 hours) - negative energy impact
            let fatigueDepth = intensity * 0.8
            let recoveryProgress = hoursSince / 2.0
            let currentFatigue = fatigueDepth * (1.0 - recoveryProgress)
            return -currentFatigue
        } else if hoursSince <= 24.0 {
            // Phase 2: Cognitive boost (2-24 hours) - positive energy impact
            let timeSince2Hours = hoursSince - 2.0
            let decay = max(0.0, 1.0 - (timeSince2Hours / 22.0))
            let boost = intensity * 0.6 * decay
            return boost
        } else {
            return 0.0
        }
    }
    
    /// Calculate meal decay from current time to future time
    /// Uses the same logic as ContextEnergyModifier's post-meal modifier
    private func calculateMealDecayToFutureTime(
        from currentTime: Date,
        to futureTime: Date,
        currentMetabolicScore: Double?
    ) -> Double {
        // Configuration matching ContextEnergyModifier
        let postMealPenalty: Double = -0.4  // Energy dip 30-120min after eating
        let postMealRecoveryHours: Double = 2.0  // When effect wears off
        let peakDipTime: Double = 1.0  // 1 hour post-meal
        
        // Get most recent meal timing from IntermittentFastingManager
        let meals = IntermittentFastingManager.shared.getMealsForToday()
        let twoHoursAgo = currentTime.addingTimeInterval(-postMealRecoveryHours * 3600)
        
        // Find most recent meal within the effect window
        guard let mostRecentMeal = meals.filter({ $0.timestamp >= twoHoursAgo }).max(by: { $0.timestamp < $1.timestamp }) else {
            // No recent meal - return 0 (no change)
            return 0.0
        }
        
        // Calculate time since meal at current and future times
        let hoursSinceAtCurrent = currentTime.timeIntervalSince(mostRecentMeal.timestamp) / 3600
        let hoursSinceAtFuture = futureTime.timeIntervalSince(mostRecentMeal.timestamp) / 3600
        
        // Calculate modifier at current time
        let modifierAtCurrent: Double
        if hoursSinceAtCurrent <= peakDipTime {
            // Building to peak dip
            let intensity = hoursSinceAtCurrent / peakDipTime
            modifierAtCurrent = postMealPenalty * intensity
        } else if hoursSinceAtCurrent <= postMealRecoveryHours {
            // Recovering from dip
            let recovery = (hoursSinceAtCurrent - peakDipTime) / (postMealRecoveryHours - peakDipTime)
            modifierAtCurrent = postMealPenalty * (1.0 - recovery)
        } else {
            // Fully recovered
            modifierAtCurrent = 0.0
        }
        
        // Calculate modifier at future time
        let modifierAtFuture: Double
        if hoursSinceAtFuture <= peakDipTime {
            // Building to peak dip
            let intensity = hoursSinceAtFuture / peakDipTime
            modifierAtFuture = postMealPenalty * intensity
        } else if hoursSinceAtFuture <= postMealRecoveryHours {
            // Recovering from dip
            let recovery = (hoursSinceAtFuture - peakDipTime) / (postMealRecoveryHours - peakDipTime)
            modifierAtFuture = postMealPenalty * (1.0 - recovery)
        } else {
            // Fully recovered
            modifierAtFuture = 0.0
        }
        
        // Return the difference (recovery from current to future)
        // Positive value means energy is recovering (less negative penalty)
        return modifierAtFuture - modifierAtCurrent
    }
    
    // MARK: - Scientific Engine Integration

    /// The V3 Calculation Method (Replaces logic inside calculateEnergyScoreWithModifiers)
    /// Call this from your main `calculateEnergyScoreWithModifiers` method.
    ///
    /// This implements the scientific interference model:
    /// - Clock (TCM base + light amplification)
    /// - Battery (Sleep pressure - caffeine blockade) * metabolic efficiency
    /// - Spark (Dopamine multiplier)
    func calculateScientificScore(context: EnergyCalculationContext) -> EnergyScoreWithModifiers {

        // 1. Get Base
        let hour = Calendar.current.component(.hour, from: context.targetTime)
        // ✅ FIX: Pass target date to use actual wake/bed times for Timing pillar
        let targetDate = Calendar.current.startOfDay(for: context.targetTime)
        let anchoringShift = context.temporaryData?.circadianAnchoringShift ?? 0.0
        let tcmBase = self.getTCMEnergyScore(for: hour, targetDate: targetDate, anchoringShift: anchoringShift)

        #if DEBUG
        // Only log per-hour details if verbose logging is enabled
        if EnergyLogConfig.shared.logPerHourDetails {
            AppLogger.info("🔬 [SCIENTIFIC] ========== CALCULATION START (Hour \(hour)) ==========", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC] Target Time: \(DateFormatterCache.shortTime.string(from: context.targetTime))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC] Mode: \(context.mode)", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC] 📊 INPUT: TCM Base = \(String(format: "%.2f", tcmBase))", category: .energy)
        }
        #endif

        // 2. Get Learned Weights (if available)
        // Try to get from AdaptiveCrossTalkLearningEngine if integrated
        let weights: CrossTalkWeights
        // Note: EnergyScoringEngine doesn't currently have adaptiveLearningEngine property
        // For now, use default weights. Can be enhanced later to inject the learning engine
        weights = CrossTalkWeights()

        // 3. Run Science Logic
        let (scientificScore, breakdown) = EnergyScientificLogic.calculate(
            tcmBase: tcmBase,
            context: context,
            weights: weights
        )

        // 4. Backward Compatibility Mapping
        // We map the new scientific factors into the old "Modifier" buckets
        // so your UI charts (which expect +0.5 Coffee, -0.2 Meal) still render something useful.

        // Map "Pressure Blocked" to "Coffee Modifier"
        // Coffee's effect is the blockade of sleep pressure
        let rawPressure = breakdown.sleepPressure / max(0.01, 1.0 - breakdown.caffeineBlockade)
        let coffeeBonus = (rawPressure * breakdown.caffeineBlockade) * 3.0

        // Map "Digestion Tax" to "Meal Modifier"
        let metabolicPenalty = (breakdown.metabolicEfficiency < 1.0) ?
            (1.0 - breakdown.metabolicEfficiency) * 0.3 : 0.0

        // Map "Dopamine Boost" to "Exercise Modifier"
        let exerciseBonus = (breakdown.neuralMultiplier - 1.0) * 3.0

        let modifiers = ModifierBreakdown(
            metabolic: EnergyMetabolicModifiers(
                meal: -metabolicPenalty,
                postMealMovement: 0, // Already factored into metabolic efficiency
                hydration: (breakdown.metabolicEfficiency - 1.0) * 0.2 // Hydration component
            ),
            neural: NeuralModifiers(
                coffee: coffeeBonus,
                exercise: exerciseBonus
            ),
            timeDecay: TimeDecayFactors() // Not needed, decay is implicit in scientific math
        )

        let result = EnergyScoreWithModifiers(
            score: scientificScore,
            tcmBase: tcmBase,
            modifiers: modifiers,
            confidence: 1.0,
            metadata: EnergyCalculationMetadata(
                calculationMethod: "Scientific-3-Pillar",
                processingTimeMs: 0
            ),
            pillarBreakdown: breakdown
        )

        #if DEBUG
        // Only log per-hour output details if verbose logging is enabled
        if EnergyLogConfig.shared.logPerHourDetails {
            AppLogger.info("🔬 [SCIENTIFIC] ✅ OUTPUT: Final Score = \(String(format: "%.2f", scientificScore)) (\(Int((scientificScore/6.0)*100))%)", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC] 📊 BREAKDOWN: Drive=\(String(format: "%.2f", breakdown.circadianDrive)), Pressure=\(String(format: "%.3f", breakdown.sleepPressure)), Fuel=\(String(format: "%.3f", breakdown.metabolicEfficiency)), Dopamine=\(String(format: "%.3f", breakdown.neuralMultiplier))", category: .energy)
            AppLogger.info("🔬 [SCIENTIFIC] ========== CALCULATION COMPLETE ==========", category: .energy)
        }
        #endif

        return result
    }
}

// MARK: - Energy Scoring Engine Manager

/// Manages shared instance of EnergyScoringEngine to prevent redundant calculations
/// Phase 2: Centralized instance management for performance optimization
class EnergyScoringEngineManager {
    static let shared = EnergyScoringEngineManager()
    
    private var sharedEngine: EnergyScoringEngine?
    private let lock = NSLock()
    
    private init() {}
    
    /// Get or create shared EnergyScoringEngine instance
    /// - Parameters:
    ///   - energyProfileManager: Required energy profile manager
    ///   - healthKitManager: Optional health kit manager
    /// - Returns: Shared EnergyScoringEngine instance
    func getSharedEngine(
        energyProfileManager: EnergyDataManager,
        healthKitManager: HealthKitManager? = nil
    ) -> EnergyScoringEngine {
        lock.lock()
        defer { lock.unlock() }
        
        if let existing = sharedEngine {
            // Update dependencies if needed
            if let healthKitManager = healthKitManager {
                existing.setHealthKitManager(healthKitManager)
            }
            return existing
        }
        
        let engine = EnergyScoringEngine(
            energyProfileManager: energyProfileManager,
            healthKitManager: healthKitManager
        )
        sharedEngine = engine
        return engine
    }
    
    /// Invalidate shared engine (useful for testing or when dependencies change significantly)
    func invalidateSharedEngine() {
        lock.lock()
        defer { lock.unlock() }
        sharedEngine = nil
    }
    
    /// ✅ PHASE 1: Deprecated - Scientific system is now always enabled
    /// This method is kept for backward compatibility but does nothing
    /// - Parameter enabled: Ignored - system always uses Scientific approach
    @available(*, deprecated, message: "Scientific system is always enabled. This method does nothing.")
    func setScientificEnergySystem(_ enabled: Bool) {
        #if DEBUG
        AppLogger.info("🔬 [SCIENTIFIC] setScientificEnergySystem() called but ignored - system always uses Scientific approach", category: .energy)
        #endif
    }
    
    /// ✅ PHASE 1: Always returns true - Scientific system is now the only approach
    /// - Returns: Always true (Scientific system is always enabled)
    func isScientificEnergySystemEnabled() -> Bool {
        return true
    }
}
