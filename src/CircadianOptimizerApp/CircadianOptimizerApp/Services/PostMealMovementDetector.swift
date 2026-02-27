import Foundation
import HealthKit
import CoreMotion

// MARK: - Post-Meal Movement Detector

/// Automatically detects post-meal movement using HealthKit step count and workout data
/// Helps estimate glucose response and metabolic stability
class PostMealMovementDetector {
    
    // MARK: - Dependencies
    
    private let healthKitManager: HealthKitManager
    private let lightExposureEstimator: LightExposureEstimator
    
    // MARK: - Configuration
    
    private struct DetectionConstants {
        static let postMealWindowMinutes: Int = 30  // Check for movement within 30 min of meal
        static let stepsPerMinute: Double = 100.0    // Same as light exposure: 100 steps = 1 minute
        static let workoutMovementMultiplier: Double = 2.0  // Workouts count as more movement
    }
    
    // MARK: - Initialization
    
    init(
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        lightExposureEstimator: LightExposureEstimator = LightExposureEstimator()
    ) {
        self.healthKitManager = healthKitManager
        self.lightExposureEstimator = lightExposureEstimator
    }
    
    // MARK: - Public API
    
    /// Detect movement after a specific timestamp within a time window
    func detectMovement(
        after timestamp: Date,
        windowMinutes: Int = DetectionConstants.postMealWindowMinutes,
        currentTime: Date = Date()
    ) async -> PostMealMovementData {
        let windowEnd = timestamp.addingTimeInterval(TimeInterval(windowMinutes * 60))
        
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] Starting movement detection", category: .health)
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] Meal time: \(DateFormatterCache.shortTime.string(from: timestamp))", category: .health)
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] Window: \(windowMinutes) minutes (\(DateFormatterCache.shortTime.string(from: timestamp)) - \(DateFormatterCache.shortTime.string(from: windowEnd)))", category: .health)

        // Don't check future windows
        guard windowEnd <= currentTime else {
            AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] ⏭️ Skipping future window (ends at \(DateFormatterCache.shortTime.string(from: windowEnd)))", category: .health)
            return PostMealMovementData(
                mealId: UUID(),  // Will be set by caller
                detectionMethod: .autoInferred,
                movementMinutes: 0,
                stepCount: nil,
                heartRateElevation: nil,
                detectedAt: currentTime
            )
        }
        
        // Query step count for the window using LightExposureEstimator's priority chain
        // Note: HealthKit data may have sync delays, so we try multiple sources
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📊 Querying step count (Priority: HealthKit -> CoreMotion -> Pedometer)...", category: .health)
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📅 Query window: \(DateFormatterCache.shortTime.string(from: timestamp)) to \(DateFormatterCache.shortTime.string(from: windowEnd))", category: .health)
        
        let stepCount: Int
        do {
            stepCount = try await lightExposureEstimator.getStepCount(from: timestamp, to: windowEnd)
            AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 👣 Query completed: Found \(stepCount) steps", category: .health)
        } catch {
            AppLogger.error("🚶‍♂️ [POST_MEAL_MOVEMENT] ❌ Failed to get step count: \(error.localizedDescription)", category: .health)
            stepCount = 0
        }
        
        // If we got 0 steps and the window just ended, HealthKit might not have synced yet
        // Log this for debugging
        if stepCount == 0 {
            let minutesSinceWindowEnd = currentTime.timeIntervalSince(windowEnd) / 60.0
            if minutesSinceWindowEnd < 5 {
                AppLogger.warning("🚶‍♂️ [POST_MEAL_MOVEMENT] ⚠️ Got 0 steps but window just ended (\(String(format: "%.1f", minutesSinceWindowEnd)) min ago) - HealthKit data may not be synced yet", category: .health)
            } else {
                AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] ℹ️ No steps detected in post-meal window (window ended \(String(format: "%.1f", minutesSinceWindowEnd)) min ago)", category: .health)
            }
        }

        // Check for workouts in the window
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 💪 Checking for workouts...", category: .health)
        let workoutDetected = await checkForWorkout(from: timestamp, to: windowEnd)
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 🏃‍♂️ Workout detected: \(workoutDetected)", category: .health)

        // Calculate movement minutes (simple conversion: 100 steps = 1 minute, like light exposure)
        let movementMinutes = calculateMovementMinutes(
            stepCount: stepCount,
            hasWorkout: workoutDetected
        )
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] ⏱️ Calculated movement minutes: \(movementMinutes)", category: .health)

        // Determine detection method - just check if steps > 0 (like light exposure)
        let detectionMethod: MovementDetectionMethod
        if workoutDetected {
            detectionMethod = .healthKitWorkout
            AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📱 Detection method: HealthKit Workout", category: .health)
        } else if stepCount > 0 {
            detectionMethod = .healthKitSteps
            AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📱 Detection method: Steps (HealthKit/CoreMotion/Pedometer)", category: .health)
        } else {
            detectionMethod = .autoInferred
            AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📱 Detection method: Auto Inferred (insufficient data)", category: .health)
        }
        
        let result = PostMealMovementData(
            mealId: UUID(),  // Will be set by caller
            detectionMethod: detectionMethod,
            movementMinutes: movementMinutes,
            stepCount: stepCount > 0 ? stepCount : nil,
            heartRateElevation: workoutDetected ? true : nil,
            detectedAt: currentTime
        )

        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] ✅ Movement detection complete", category: .health)
        AppLogger.info("🚶‍♂️ [POST_MEAL_MOVEMENT] 📈 Result: \(movementMinutes) minutes, quality: \(result.movementQuality.rawValue)", category: .health)

        return result
    }
    
    /// Check if there was significant movement after a meal
    func hasSignificantMovement(
        after timestamp: Date,
        windowMinutes: Int = DetectionConstants.postMealWindowMinutes
    ) async -> Bool {
        let movementData = await detectMovement(after: timestamp, windowMinutes: windowMinutes)
        return movementData.movementMinutes >= MealConstants.minimumMovementMinutes
    }
    
    // MARK: - Private Methods
    
    /// Check for workouts in the time window
    private func checkForWorkout(from startDate: Date, to endDate: Date) async -> Bool {
        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.warning("[POST_MEAL_MOVEMENT] Workout type not available", category: .health)
            return false
        }

        // Note: HealthKit authorization status is unreliable for read-only data
        // Attempt query regardless of status and handle errors gracefully
        let authStatus = healthKitManager.authorizationStatus(for: workoutType)
        AppLogger.info("[POST_MEAL_MOVEMENT] Workout authorization status: \(authStatus.rawValue), attempting query anyway", category: .health)
        
        return await withCheckedContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(
                withStart: startDate,
                end: endDate,
                options: .strictStartDate
            )
            
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error = error {
                    AppLogger.error("[POST_MEAL_MOVEMENT] ❌ Error querying workouts: \(error.localizedDescription)", category: .health)
                    AppLogger.info("[POST_MEAL_MOVEMENT] Assuming no workout due to query error", category: .health)
                    continuation.resume(returning: false)
                    return
                }

                guard let samples = samples else {
                    AppLogger.warning("[POST_MEAL_MOVEMENT] Workout query returned nil samples", category: .health)
                    continuation.resume(returning: false)
                    return
                }

                let hasWorkout = samples.count > 0
                if hasWorkout {
                    AppLogger.info("[POST_MEAL_MOVEMENT] ✅ Workout detected in post-meal window (\(samples.count) workout(s))", category: .health)
                } else {
                    AppLogger.info("[POST_MEAL_MOVEMENT] No workouts found in post-meal window", category: .health)
                }
                continuation.resume(returning: hasWorkout)
            }
            
            healthKitManager.executeQuery(query)
        }
    }
    
    /// Calculate movement minutes from step count and workout data
    /// Uses same logic as light exposure: 100 steps = 1 minute (simple conversion, no threshold)
    private func calculateMovementMinutes(stepCount: Int, hasWorkout: Bool) -> Int {
        if hasWorkout {
            // Workout = significant movement, estimate 15 minutes
            return 15
        }
        
        // Simple conversion: 100 steps = 1 minute (same as light exposure)
        if stepCount > 0 {
            let estimatedMinutes = Int(Double(stepCount) / DetectionConstants.stepsPerMinute)
            // Cap at window size
            return min(estimatedMinutes, DetectionConstants.postMealWindowMinutes)
        }
        
        return 0
    }
}
