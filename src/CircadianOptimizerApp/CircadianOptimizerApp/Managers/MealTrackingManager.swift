import Foundation
import SwiftUI
import HealthKit

// MARK: - Meal Tracking Manager

/// Enhanced meal tracking manager with quality, size, and post-meal movement tracking
/// Integrates with HealthKit for automatic movement detection
class MealTrackingManager: ObservableObject {
    static let shared = MealTrackingManager()
    
    // MARK: - Published Properties
    
    @Published var todaysMeals: [EnhancedMealEntry] = []
    @Published var recentEnergyPatterns: [PostMealEnergyPattern] = []
    
    // MARK: - Dependencies
    
    private let mealDataService: MealDataService
    private let healthKitManager: HealthKitManager
    private let postMealMovementDetector: PostMealMovementDetector
    private let energyService = PerformanceOptimizedUnifiedEnergyService.shared
    
    // Track meals currently being monitored to prevent duplicate detection tasks
    private var mealsBeingMonitored: Set<UUID> = []
    private let monitoringLock = NSLock()
    
    // MARK: - Configuration
    
    private struct TrackingConstants {
        static let postMealWindowMinutes: Int = 30  // Window for post-meal movement detection
        static let minimumMovementMinutes: Int = 5   // Minimum movement to count
        static let energyPatternTrackingDays: Int = 7  // Track patterns for last 7 days
    }
    
    // MARK: - Initialization
    
    private init() {
        self.mealDataService = MealDataService.shared
        self.healthKitManager = HealthKitManager.shared
        self.postMealMovementDetector = PostMealMovementDetector(healthKitManager: healthKitManager)
        
        // Load today's meals on initialization
        Task {
            await loadTodaysMeals()
        }
    }
    
    // MARK: - Public API
    
    /// Record a new meal with quality, size, and input method
    func recordMeal(
        quality: Int,
        size: MealSize,
        method: MealQualityInputMethod,
        macroFocus: MacroFocus? = nil,
        isProcessed: Bool = false,
        timestamp: Date = Date(),
        photoURL: URL? = nil
    ) async throws {
        AppLogger.info("[MEAL_TRACKING] 🍽️ Starting meal recording...", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 📝 Parameters: quality=\(quality), size=\(size.rawValue), method=\(method.rawValue), timestamp=\(DateFormatterCache.shortTime.string(from: timestamp))", category: .energy)
        
        // Validate quality range
        guard (1...5).contains(quality) else {
            AppLogger.error("[MEAL_TRACKING] ❌ Invalid quality: \(quality)", category: .energy)
            throw MealTrackingError.invalidQuality(quality)
        }
        
        // Create meal entry
        let meal = EnhancedMealEntry(
            id: UUID(),
            timestamp: timestamp,
            mealQuality: quality,
            estimatedSize: size,
            postMealMovement: false,  // Will be detected automatically
            movementMinutes: 0,
            qualityInputMethod: method,
            photoURL: photoURL,
            macroFocus: macroFocus,
            isProcessed: isProcessed
        )
        
        AppLogger.info("[MEAL_TRACKING] ✅ Created meal entry with ID: \(meal.id)", category: .energy)
        
        // ✅ OPTIMISTIC UI: Update UI immediately before database write
        await MainActor.run {
            todaysMeals.append(meal)
            todaysMeals.sort { $0.timestamp > $1.timestamp }  // Most recent first
            AppLogger.info("[MEAL_TRACKING] 📊 Updated todaysMeals array (optimistic). Total meals today: \(todaysMeals.count)", category: .energy)
        }
        
        // Store in historical database with meal quality emoji
        let mealEmoji = MealQualityLevel(rawValue: quality)?.emoji ?? "🍽️"
        HistoricalHealthDataManager.shared.storeMealAction(date: timestamp, quality: "\(quality)", emoji: mealEmoji)
        
        // ✅ Invalidate energy cache immediately so energy score reflects new meal
        invalidateEnergyCache()
        
        // ✅ Store meal asynchronously in background (non-blocking)
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            do {
                try await self.mealDataService.storeMeal(meal)
                AppLogger.info("[MEAL_TRACKING] 💾 Meal stored successfully (background)", category: .energy)
            } catch {
                AppLogger.error("[MEAL_TRACKING] ❌ Failed to store meal: \(error)", category: .energy)
                // Rollback optimistic update on error
                await MainActor.run {
                    self.todaysMeals.removeAll { $0.id == meal.id }
                    AppLogger.warning("[MEAL_TRACKING] 🔄 Rolled back optimistic meal update due to storage error", category: .energy)
                }
                // Note: In production, you might want to show an error alert to the user
            }
        }
        
        // Start post-meal movement detection
        AppLogger.info("[MEAL_TRACKING] 🚀 Starting post-meal movement detection task for meal \(meal.id)", category: .energy)
        Task(priority: .userInitiated) { [weak self] in
            guard let self = self else {
                AppLogger.warning("[MEAL_TRACKING] ⚠️ MealTrackingManager deallocated, cancelling detection", category: .energy)
                return
            }
            AppLogger.info("[MEAL_TRACKING] ⏳ Detection task started, will begin checking in 5 minutes...", category: .energy)
            await self.detectPostMealMovement(for: meal.id)
        }
        
        AppLogger.info("[MEAL_TRACKING] ✅ Meal recording complete: quality=\(quality), size=\(size.rawValue), method=\(method.rawValue)", category: .energy)
    }
    
    /// Automatically detect post-meal movement for a specific meal
    /// Uses cumulative querying starting 10 minutes after meal for better HealthKit sync reliability
    func detectPostMealMovement(for mealId: UUID) async {
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] ========== detectPostMealMovement START ==========", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Meal ID: \(mealId.uuidString.prefix(8))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔍 detectPostMealMovement called for meal ID: \(mealId)", category: .energy)
        
        // Prevent duplicate monitoring tasks for the same meal
        monitoringLock.lock()
        let isAlreadyMonitored = mealsBeingMonitored.contains(mealId)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Already monitored? \(isAlreadyMonitored)", category: .energy)
        if isAlreadyMonitored {
            monitoringLock.unlock()
            AppLogger.warning("[MEAL_TRACKING] ⚠️ Meal \(mealId) is already being monitored - skipping duplicate", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] ========== detectPostMealMovement END (duplicate) ==========", category: .energy)
            return
        }
        mealsBeingMonitored.insert(mealId)
        monitoringLock.unlock()
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Added meal to monitoring set", category: .energy)
        
        // Ensure we remove the meal from monitoring set when done (even if cancelled)
        defer {
            monitoringLock.lock()
            mealsBeingMonitored.remove(mealId)
            monitoringLock.unlock()
            AppLogger.info("[MEAL_TRACKING] 🔓 Released monitoring lock for meal \(mealId)", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] ========== detectPostMealMovement END ==========", category: .energy)
        }
        
        AppLogger.info("[MEAL_TRACKING] 📊 Current todaysMeals count: \(todaysMeals.count)", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Searching for meal in todaysMeals...", category: .energy)
        
        guard let meal = todaysMeals.first(where: { $0.id == mealId }) else {
            AppLogger.warning("[MEAL_TRACKING] ❌ Meal not found for movement detection: \(mealId)", category: .energy)
            AppLogger.warning("[MEAL_TRACKING] 📋 Available meal IDs: \(todaysMeals.map { $0.id.uuidString.prefix(8) }.joined(separator: ", "))", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] ❌ Meal not found - aborting", category: .energy)
            return
        }
        
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] ✅ Meal found: time=\(DateFormatterCache.shortTime.string(from: meal.timestamp)), postMealMovement=\(meal.postMealMovement), movementMinutes=\(meal.movementMinutes)", category: .energy)
        
        let minutesSinceMeal = Date().timeIntervalSince(meal.timestamp) / 60.0
        AppLogger.info("[MEAL_TRACKING] 🔄 Detecting post-meal movement for meal logged at \(DateFormatterCache.shortTime.string(from: meal.timestamp))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] ⏱️ \(String(format: "%.1f", minutesSinceMeal)) minutes since meal", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Minutes since meal: \(String(format: "%.2f", minutesSinceMeal))", category: .energy)
        
        // Wait 30 minutes, then query once (simple approach, like light exposure)
        AppLogger.info("[MEAL_TRACKING] 🚀 Starting movement monitoring (will query after 30 minutes)", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] Calling monitorMovementContinuously...", category: .energy)

        // Start monitoring - will query once after 30 minutes
        await monitorMovementContinuously(mealId: mealId, mealTimestamp: meal.timestamp)
        AppLogger.info("[MEAL_TRACKING] 🔍 [DETECT_DEBUG] monitorMovementContinuously completed", category: .energy)
    }
    
    /// Get meals that are currently affecting energy
    func getCurrentlyImpactfulMeals(at time: Date = Date()) -> [EnhancedMealEntry] {
        return todaysMeals.currentlyImpactful(at: time)
    }
    
    /// Get recent meals within specified hours
    func getRecentMeals(within hours: Double) -> [EnhancedMealEntry] {
        let cutoffTime = Date().addingTimeInterval(-hours * 3600)
        return todaysMeals.filter { $0.timestamp >= cutoffTime }
    }
    
    /// Calculate average meal quality for today
    var todaysAverageQuality: Double {
        return todaysMeals.averageQuality
    }
    
    /// Get percentage of meals with post-meal movement today
    var todaysMovementPercentage: Double {
        return todaysMeals.movementPercentage
    }
    
    // MARK: - Private Methods
    
    /// Load today's meals from storage
    private func loadTodaysMeals() async {
        AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] ========== LOAD TODAY'S MEALS START ==========", category: .energy)
        do {
            let today = Calendar.current.startOfDay(for: Date())
            AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] Today's date: \(DateFormatterCache.dateKey.string(from: today))", category: .energy)
            
            let meals = try await mealDataService.getMeals(for: today)
            AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] Loaded \(meals.count) meals from storage", category: .energy)
            
            await MainActor.run {
                self.todaysMeals = meals.sorted { $0.timestamp > $1.timestamp }
                AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] Updated todaysMeals array: \(self.todaysMeals.count) meals", category: .energy)
            }
            
            AppLogger.info("[MEAL_TRACKING] Loaded \(meals.count) meals for today", category: .energy)
            
            // Resume movement detection for meals that still need it
            AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] Calling resumeMovementDetectionForPendingMeals...", category: .energy)
            await resumeMovementDetectionForPendingMeals()
            AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] resumeMovementDetectionForPendingMeals completed", category: .energy)
        } catch {
            AppLogger.error("[MEAL_TRACKING] Failed to load today's meals: \(error)", category: .energy)
            AppLogger.error("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] ❌ Error loading meals: \(error)", category: .energy)
        }
        AppLogger.info("[MEAL_TRACKING] 🔄 [LOAD_DEBUG] ========== LOAD TODAY'S MEALS END ==========", category: .energy)
    }
    
    /// Resume movement detection for meals that were logged but don't have movement detected yet
    /// This handles the case where the app was restarted before detection completed
    private func resumeMovementDetectionForPendingMeals() async {
        let now = Date()
        let postMealWindowMinutes = TrackingConstants.postMealWindowMinutes
        let postMealWindowSeconds = Double(postMealWindowMinutes * 60)
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] ========== RESUME MOVEMENT DETECTION START ==========", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] Current time: \(DateFormatterCache.shortDateTime.string(from: now))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] Total meals in todaysMeals: \(todaysMeals.count)", category: .energy)
        
        // Debug: Log all meals
        for (index, meal) in todaysMeals.enumerated() {
            let minutesSince = now.timeIntervalSince(meal.timestamp) / 60.0
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] Meal \(index+1): ID=\(meal.id.uuidString.prefix(8)), time=\(DateFormatterCache.shortTime.string(from: meal.timestamp)), postMealMovement=\(meal.postMealMovement), movementMinutes=\(meal.movementMinutes), minutesSince=\(String(format: "%.1f", minutesSince))", category: .energy)
        }
        
        // Find meals that don't have movement detected yet
        let pendingMeals = todaysMeals.filter { meal in
            !meal.postMealMovement && meal.movementMinutes == 0
        }
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] Found \(pendingMeals.count) pending meals (no movement detected)", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 Checking \(pendingMeals.count) meals for pending movement detection", category: .energy)
        
        if pendingMeals.isEmpty {
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] No pending meals to process", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] ========== RESUME MOVEMENT DETECTION END ==========", category: .energy)
            return
        }
        
        for (index, meal) in pendingMeals.enumerated() {
            let mealTimestamp = meal.timestamp
            let windowEnd = mealTimestamp.addingTimeInterval(postMealWindowSeconds)
            let minutesSinceMeal = now.timeIntervalSince(mealTimestamp) / 60.0
            let minutesSinceWindowEnd = now.timeIntervalSince(windowEnd) / 60.0
            
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] --- Processing Meal \(index+1) ---", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   Meal ID: \(meal.id.uuidString.prefix(8))", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   Meal time: \(DateFormatterCache.shortTime.string(from: mealTimestamp))", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   Window end: \(DateFormatterCache.shortTime.string(from: windowEnd))", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   Minutes since meal: \(String(format: "%.2f", minutesSinceMeal))", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   Minutes since window end: \(String(format: "%.2f", minutesSinceWindowEnd))", category: .energy)
            
            // ✅ FIX: Query all pending meals regardless of age - HealthKit data may still be available
            // Even old meals can be queried for historical data
            if minutesSinceMeal < Double(postMealWindowMinutes) {
                // Still within the 30-minute window - wait and then query
                AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   ✅ Status: Still in 30-min window - will wait and query", category: .energy)
                AppLogger.info("[MEAL_TRACKING] 🔄 Resuming movement detection for meal at \(DateFormatterCache.shortTime.string(from: mealTimestamp)) (logged \(String(format: "%.1f", minutesSinceMeal)) min ago, window ends in \(String(format: "%.1f", Double(postMealWindowMinutes) - minutesSinceMeal)) min)", category: .energy)
                Task(priority: .userInitiated) { [weak self] in
                    AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   🚀 Starting Task for meal \(meal.id.uuidString.prefix(8))", category: .energy)
                    await self?.detectPostMealMovement(for: meal.id)
                }
            } else {
                // Window has passed - query immediately (HealthKit data should be synced, even for old meals)
                AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   ✅ Status: Window passed - querying immediately (age: \(String(format: "%.1f", minutesSinceMeal)) min)", category: .energy)
                AppLogger.info("[MEAL_TRACKING] 🔄 Querying movement for meal at \(DateFormatterCache.shortTime.string(from: mealTimestamp)) (window ended \(String(format: "%.1f", minutesSinceWindowEnd)) min ago, meal is \(String(format: "%.1f", minutesSinceMeal)) min old)", category: .energy)
                Task(priority: .userInitiated) { [weak self] in
                    AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG]   🚀 Starting Task for meal \(meal.id.uuidString.prefix(8))", category: .energy)
                    await self?.detectPostMealMovement(for: meal.id)
                }
            }
        }
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [RESUME_DEBUG] ========== RESUME MOVEMENT DETECTION END ==========", category: .energy)
    }
    
    /// Monitor movement - query once after 30 minutes (simple approach, like light exposure)
    /// Each meal gets its own independent 30-minute window
    private func monitorMovementContinuously(mealId: UUID, mealTimestamp: Date) async {
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ========== MONITOR MOVEMENT START ==========", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Meal ID: \(mealId.uuidString.prefix(8))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Meal timestamp: \(DateFormatterCache.shortDateTime.string(from: mealTimestamp))", category: .energy)
        
        AppLogger.info("[MEAL_TRACKING] 🔄 Starting movement monitoring for meal \(mealId)", category: .energy)
        
        let postMealWindow = TrackingConstants.postMealWindowMinutes // 30 minutes
        let targetTime = mealTimestamp.addingTimeInterval(Double(postMealWindow) * 60)
        let now = Date()
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Post-meal window: \(postMealWindow) minutes", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Target time (window end): \(DateFormatterCache.shortDateTime.string(from: targetTime))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Current time: \(DateFormatterCache.shortDateTime.string(from: now))", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Target > Now? \(targetTime > now)", category: .energy)
        
        // Wait until 30 minutes have passed
        if targetTime > now {
            let waitTime = targetTime.timeIntervalSince(now)
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ⏳ Need to wait: \(String(format: "%.2f", waitTime/60)) minutes", category: .energy)
            AppLogger.info("[MEAL_TRACKING] ⏳ Waiting \(String(format: "%.1f", waitTime/60)) minutes until post-meal window ends...", category: .energy)
            
            // Use periodic checking (every minute) until target time
            var lastLoggedMinute = -1
            while Date() < targetTime {
                if Task.isCancelled {
                    AppLogger.warning("[MEAL_TRACKING] ⚠️ Task cancelled while waiting", category: .energy)
                    AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ❌ Task was cancelled", category: .energy)
                    return
                }
                
                let remainingTime = targetTime.timeIntervalSince(Date())
                let remainingMinutes = Int(remainingTime / 60.0)
                let remainingSeconds = Int(remainingTime.truncatingRemainder(dividingBy: 60))
                
                // Log every minute
                if remainingMinutes != lastLoggedMinute && remainingMinutes >= 0 {
                    lastLoggedMinute = remainingMinutes
                    if remainingMinutes > 0 {
                        AppLogger.info("[MEAL_TRACKING] ⏳ \(remainingMinutes) minutes remaining until query...", category: .energy)
                    } else {
                        AppLogger.info("[MEAL_TRACKING] ⏳ \(remainingSeconds) seconds remaining until query...", category: .energy)
                    }
                }
                
                // Sleep for 1 minute and check again
                let sleepDuration = min(60.0, max(1.0, remainingTime))
                if sleepDuration > 0 {
                    do {
                        try await Task.sleep(for: .seconds(sleepDuration))
                    } catch {
                        AppLogger.warning("[MEAL_TRACKING] ⚠️ Task sleep interrupted: \(error.localizedDescription)", category: .energy)
                        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ❌ Sleep interrupted: \(error)", category: .energy)
                        return
                    }
                }
            }
        } else {
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ✅ Window has passed - querying immediately", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Minutes since window end: \(String(format: "%.2f", now.timeIntervalSince(targetTime) / 60.0))", category: .energy)
        }
        
        AppLogger.info("[MEAL_TRACKING] ⏰ Post-meal window complete - querying movement data", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Querying movement from \(DateFormatterCache.shortTime.string(from: mealTimestamp)) to \(DateFormatterCache.shortTime.string(from: targetTime))", category: .energy)
        
        // Query once for the entire 30-minute window
        let movementData = await postMealMovementDetector.detectMovement(
            after: mealTimestamp,
            windowMinutes: postMealWindow
        )
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Query completed", category: .energy)
        
        let stepCount = movementData.stepCount ?? 0
        let movementMinutes = movementData.movementMinutes
        
        AppLogger.info("[MEAL_TRACKING] 📊 Final Results:", category: .energy)
        AppLogger.info("[MEAL_TRACKING]   👣 Total steps: \(stepCount)", category: .energy)
        AppLogger.info("[MEAL_TRACKING]   ⏱️ Movement minutes: \(movementMinutes)", category: .energy)
        AppLogger.info("[MEAL_TRACKING]   🏆 Quality: \(movementData.movementQuality.rawValue)", category: .energy)
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] Movement minutes > 0? \(movementMinutes > 0)", category: .energy)
        
        // Update meal with movement data if any movement detected (no minimum threshold)
        if movementMinutes > 0 {
            AppLogger.info("[MEAL_TRACKING] ✅ Movement detected! Updating meal with \(movementMinutes) minutes", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ✅ Updating meal with movement data", category: .energy)
            
            let finalMovementData = PostMealMovementData(
                mealId: mealId,
                detectionMethod: movementData.detectionMethod,
                movementMinutes: movementMinutes,
                stepCount: stepCount > 0 ? stepCount : nil,
                heartRateElevation: movementData.heartRateElevation,
                detectedAt: Date()
            )
            
            await updateMealMovement(mealId: mealId, movementData: finalMovementData)
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ✅ Meal update completed", category: .energy)
        } else {
            AppLogger.info("[MEAL_TRACKING] ⚠️ No movement detected in post-meal window", category: .energy)
            AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ⚠️ No movement - not updating meal", category: .energy)
        }
        
        AppLogger.info("[MEAL_TRACKING] 🔄 [MONITOR_DEBUG] ========== MONITOR MOVEMENT END ==========", category: .energy)
    }

    /// Update meal with post-meal movement data
    private func updateMealMovement(mealId: UUID, movementData: PostMealMovementData) async {
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ========== UPDATE MEAL MOVEMENT START ==========", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Meal ID: \(mealId.uuidString.prefix(8))", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] Starting meal movement update for ID: \(mealId)", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] Movement data: \(movementData.movementMinutes) min, quality: \(movementData.movementQuality.rawValue)", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Movement minutes: \(movementData.movementMinutes), stepCount: \(movementData.stepCount?.description ?? "nil")", category: .energy)

        guard let index = todaysMeals.firstIndex(where: { $0.id == mealId }) else {
            AppLogger.error("🚶‍♂️ [MEAL_TRACKING] ❌ Meal not found in today's meals: \(mealId)", category: .energy)
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ❌ Meal not found in todaysMeals array", category: .energy)
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Available meal IDs: \(todaysMeals.map { $0.id.uuidString.prefix(8) }.joined(separator: ", "))", category: .energy)
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ========== UPDATE MEAL MOVEMENT END (not found) ==========", category: .energy)
            return
        }

        let meal = todaysMeals[index]
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] Found meal at index \(index): \(DateFormatterCache.shortTime.string(from: meal.timestamp))", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ✅ Meal found at index \(index)", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Current state: postMealMovement=\(meal.postMealMovement), movementMinutes=\(meal.movementMinutes)", category: .energy)
        
        // Create updated meal entry (preserve new 3-input model fields)
        let updatedMeal = EnhancedMealEntry(
            id: meal.id,
            timestamp: meal.timestamp,
            mealQuality: meal.mealQuality,
            estimatedSize: meal.estimatedSize,
            postMealMovement: true,
            movementMinutes: movementData.movementMinutes,
            qualityInputMethod: meal.qualityInputMethod,
            photoURL: meal.photoURL,
            macroFocus: meal.macroFocus,
            isProcessed: meal.isProcessed
        )
        
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Created updated meal: postMealMovement=\(updatedMeal.postMealMovement), movementMinutes=\(updatedMeal.movementMinutes)", category: .energy)
        
        // Update local state
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] Updating UI state with movement data", category: .energy)
        await MainActor.run {
            todaysMeals[index] = updatedMeal
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ✅ Updated todaysMeals array at index \(index)", category: .energy)
        }

        // Update in storage
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] Persisting meal with movement to storage", category: .energy)
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] Calling mealDataService.storeMeal...", category: .energy)
        do {
            try await mealDataService.storeMeal(updatedMeal)
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] ✅ Successfully updated meal \(mealId) with movement: \(movementData.movementMinutes) min", category: .energy)
            AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ✅ Storage update successful", category: .energy)
        } catch {
            AppLogger.error("🚶‍♂️ [MEAL_TRACKING] ❌ Failed to update meal movement: \(error)", category: .energy)
            AppLogger.error("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ❌ Storage update failed: \(error)", category: .energy)
        }
        
        AppLogger.info("🚶‍♂️ [MEAL_TRACKING] 🔄 [UPDATE_DEBUG] ========== UPDATE MEAL MOVEMENT END ==========", category: .energy)
    }
    
    /// Clear all meals (for testing purposes)
    @MainActor
    func clearAllMeals() {
        todaysMeals.removeAll()
    }
    
    // MARK: - Energy Cache Invalidation
    
    /// Invalidate energy cache when meal data changes
    private func invalidateEnergyCache() {
        // Invalidate centralized state cache
        Task { @MainActor in
            // ✅ PHASE 3: Invalidate only Scientific energy caches (Scientific system is the only method)
            energyService.invalidateCache()

            // ✅ FIX: Also invalidate EnergyScoringEngine cache to trigger UI updates
            let hour = Calendar.current.component(.hour, from: Date())
            AppLogger.info("🍽️ [ENERGY_CACHE] Meal logged → Invalidating Scientific energy cache for hour \(hour)", category: .energy)
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: healthKitManager
            )
            energyScoringEngine.invalidateCache(for: hour)
        }

        AppLogger.debug("[MEAL_TRACKING] 🔄 Invalidated Scientific energy cache after meal log", category: .energy)
        
        // Trigger energy score refresh (non-blocking)
        Task {
            let _ = await energyService.getCurrentEnergyScore(energyDisplayMode: true)
        }
    }
    
    /// Analyze post-meal energy patterns
    func analyzeEnergyPatterns() async {
        // Get meals from last 7 days
        let calendar = Calendar.current
        var allMeals: [EnhancedMealEntry] = []
        
        for dayOffset in 0..<TrackingConstants.energyPatternTrackingDays {
            if let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) {
                let dayStart = calendar.startOfDay(for: date)
                do {
                    let meals = try await mealDataService.getMeals(for: dayStart)
                    allMeals.append(contentsOf: meals)
                } catch {
                    AppLogger.error("[MEAL_TRACKING] Failed to load meals for pattern analysis: \(error)", category: .energy)
                }
            }
        }
        
        // Analyze patterns (this would integrate with energy feedback data)
        // For now, just track the meals
        await MainActor.run {
            // This would be enhanced with actual energy feedback correlation
            recentEnergyPatterns = []
        }
    }
}

// MARK: - Post-Meal Energy Pattern

/// Pattern analysis of energy response after meals
struct PostMealEnergyPattern: Codable, Identifiable {
    let id: UUID
    let mealId: UUID
    let mealQuality: Int
    let postMealMovement: Bool
    let averageEnergyImpact: Double  // Average energy change 1-3 hours post-meal
    let sampleCount: Int             // Number of similar meals analyzed
    let confidence: Double            // Confidence in this pattern (0-1)
    let timestamp: Date
}

// MARK: - Errors

enum MealTrackingError: LocalizedError {
    case invalidQuality(Int)
    case mealNotFound(UUID)
    case storageError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidQuality(let quality):
            return "Invalid meal quality: \(quality). Must be between 1 and 5."
        case .mealNotFound(let id):
            return "Meal not found: \(id)"
        case .storageError(let error):
            return "Storage error: \(error.localizedDescription)"
        }
    }
}

