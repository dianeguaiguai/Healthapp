import Foundation
import HealthKit
import SwiftUI

// MARK: - Workout Sync Service
/// Automatically syncs HealthKit workout data with focus blocks
/// Creates exercise focus blocks for workouts completed outside the app
class WorkoutSyncService: ObservableObject {

    // MARK: - Dependencies
    private weak var healthKitManager: HealthKitManager?
    private weak var focusBlockManager: FocusBlockManager?

    // MARK: - Published Properties
    @Published var lastSyncDate: Date = Date.distantPast
    @Published var pendingWorkouts: [DetectedWorkout] = []
    @Published var syncedWorkoutsCount: Int = 0

    // MARK: - Constants
    private let syncLookbackDays: Int = 7 // Look back 7 days for unsynced workouts
    
    // MARK: - Throttling (similar to HealthKitManager)
    private var lastSyncTime: Date?
    private let minimumSyncInterval: TimeInterval = 60 // 1 minute between syncs

    // MARK: - Initialization
    init(healthKitManager: HealthKitManager? = nil, focusBlockManager: FocusBlockManager? = nil) {
        self.healthKitManager = healthKitManager
        self.focusBlockManager = focusBlockManager
        AppLogger.info("[WORKOUT_SYNC] WorkoutSyncService initialized", category: .health)
    }

    func setDependencies(healthKitManager: HealthKitManager, focusBlockManager: FocusBlockManager) {
        self.healthKitManager = healthKitManager
        self.focusBlockManager = focusBlockManager
        AppLogger.info("[WORKOUT_SYNC] Dependencies set", category: .health)
    }

    // MARK: - Public Methods

    /// Sync recent HealthKit workouts with focus blocks
    /// Creates missing exercise focus blocks for completed workouts
    /// Automatically throttled to prevent redundant syncs
    func syncRecentWorkouts() async {
        // Throttle sync requests to prevent redundant HealthKit queries
        let now = Date()
        if let lastSync = lastSyncTime, now.timeIntervalSince(lastSync) < minimumSyncInterval {
            let secondsSinceLastSync = Int(now.timeIntervalSince(lastSync))
            AppLogger.debug("[WORKOUT_SYNC] 🚫 Throttling sync - last sync \(secondsSinceLastSync)s ago (minimum: \(Int(minimumSyncInterval))s)", category: .health)
            return
        }
        
        lastSyncTime = now
        AppLogger.info("[WORKOUT_SYNC] 🔄 Starting workout sync process", category: .health)

        guard let healthKit = healthKitManager,
              let focusManager = focusBlockManager else {
            AppLogger.error("[WORKOUT_SYNC] ❌ Missing dependencies", category: .health)
            return
        }

        // Get recent workouts from HealthKit
        let recentWorkouts = await fetchRecentWorkouts()

        guard !recentWorkouts.isEmpty else {
            AppLogger.info("[WORKOUT_SYNC] ℹ️ No recent workouts found", category: .health)
            await MainActor.run {
                self.lastSyncDate = Date()
            }
            return
        }

        AppLogger.info("[WORKOUT_SYNC] 📊 Found \(recentWorkouts.count) recent workouts", category: .health)

        // Get existing exercise focus blocks
        let existingExerciseBlocks = focusManager.focusBlocks.filter { $0.type == .exercise }

        // Find workouts that don't have corresponding focus blocks
        let unsyncedWorkouts = findUnsyncedWorkouts(
            workouts: recentWorkouts,
            existingBlocks: existingExerciseBlocks
        )

        await MainActor.run {
            self.pendingWorkouts = unsyncedWorkouts
        }

        guard !unsyncedWorkouts.isEmpty else {
            AppLogger.info("[WORKOUT_SYNC] ✅ All workouts already synced", category: .health)
            await MainActor.run {
                self.lastSyncDate = Date()
            }
            return
        }

        AppLogger.info("[WORKOUT_SYNC] 🎯 Found \(unsyncedWorkouts.count) unsynced workouts", category: .health)

        // Create focus blocks for unsynced workouts
        await createFocusBlocksForWorkouts(unsyncedWorkouts)

        await MainActor.run {
            self.lastSyncDate = Date()
            self.syncedWorkoutsCount += unsyncedWorkouts.count
            self.pendingWorkouts.removeAll()
        }

        AppLogger.success("[WORKOUT_SYNC] ✅ Workout sync completed - created \(unsyncedWorkouts.count) focus blocks", category: .health)
    }
    
    /// Force sync workout data (bypasses throttling)
    /// Use this when workout data truly needs to be refreshed (e.g., on app restart)
    func syncRecentWorkoutsOnAppRestart() async {
        // Reset throttle to allow immediate sync
        lastSyncTime = nil
        AppLogger.info("[WORKOUT_SYNC] 🚀 Forcing workout sync on app restart - bypassing throttle", category: .health)
        await syncRecentWorkouts()
    }

    /// Check if a specific workout should trigger automatic focus block creation
    func shouldCreateFocusBlockForWorkout(_ workout: DetectedWorkout) -> Bool {
        // Only create focus blocks for workouts longer than 10 minutes
        guard workout.duration >= 10 * 60 else {
            AppLogger.debug("[WORKOUT_SYNC] Skipping short workout (\(Int(workout.duration/60))min)", category: .health)
            return false
        }

        // Don't create blocks for very old workouts (older than 7 days)
        let sevenDaysAgo = Date().addingTimeInterval(-7 * 24 * 60 * 60)
        guard workout.endDate > sevenDaysAgo else {
            AppLogger.debug("[WORKOUT_SYNC] Skipping old workout (\(workout.endDate))", category: .health)
            return false
        }

        return true
    }

    // MARK: - Private Methods

    /// Fetch recent workouts from HealthKit
    private func fetchRecentWorkouts() async -> [DetectedWorkout] {
        guard let healthKit = healthKitManager else {
            AppLogger.error("[WORKOUT_SYNC] ❌ HealthKitManager not available", category: .health)
            return []
        }

        return await withCheckedContinuation { continuation in
            guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
                AppLogger.error("[WORKOUT_SYNC] ❌ Failed to create workout type", category: .health)
                continuation.resume(returning: [])
                return
            }

            // Check authorization status (for logging only)
            // iOS 18 bug: Authorization status is unreliable - we'll attempt query regardless
            // If permissions are actually denied, the query will fail with a clear error
            let authStatus = healthKit.authorizationStatus(for: workoutType)
            AppLogger.info("[WORKOUT_SYNC] 📊 Workout authorization status: \(authStatus.rawValue) (\(authStatus == .notDetermined ? "notDetermined" : authStatus == .sharingDenied ? "denied" : "authorized"))", category: .health)
            
            // iOS 18 bug: Authorization status can be unreliable (shows notDetermined even when granted)
            // Only skip if explicitly denied - otherwise attempt the query to test actual access
            if authStatus == .sharingDenied {
                AppLogger.warning("[WORKOUT_SYNC] ⚠️ Skipping sync - workout permissions explicitly denied", category: .health)
                continuation.resume(returning: [])
                return
            }
            
            // Attempt query even if status says "notDetermined" (iOS 18 bug workaround)
            // Similar to how sleep data handles unreliable authorization status
            if authStatus == .notDetermined {
                AppLogger.info("[WORKOUT_SYNC] ⚠️ Authorization shows notDetermined, but will attempt query (iOS authorization status is often incorrect)", category: .health)
            }

            let now = Date()
            let lookbackDate = Calendar.current.date(byAdding: .day, value: -syncLookbackDays, to: now) ?? now
            let predicate = HKQuery.predicateForSamples(withStart: lookbackDate, end: now, options: .strictStartDate)
            let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

            AppLogger.info("[WORKOUT_SYNC] 📅 Querying workouts from \(lookbackDate) to \(now) (last \(syncLookbackDays) days)", category: .health)

            // Optimize: Limit query to 50 workouts max (more than enough for 7 days)
            // This reduces CPU and memory usage significantly
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: 50,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in

                if let error = error {
                    AppLogger.error("[WORKOUT_SYNC] ❌ Error fetching workouts: \(error.localizedDescription)", category: .health)
                    
                    // Check if this is a permission error
                    let errorMessage = error.localizedDescription.lowercased()
                    if errorMessage.contains("authorization") || errorMessage.contains("permission") || errorMessage.contains("not determined") {
                        AppLogger.error("[WORKOUT_SYNC] 🚨 Permission error - Workout data access denied or not granted. Error: \(error.localizedDescription)", category: .health)
                        AppLogger.info("[WORKOUT_SYNC] 💡 To enable: Ensure HealthKit permissions are granted in iOS Settings > Health > Data Access & Devices > CircadianOptimizer", category: .health)
                    } else {
                        AppLogger.warning("[WORKOUT_SYNC] ⚠️ Non-permission error (may indicate other issues): \(error.localizedDescription)", category: .health)
                    }
                    
                    continuation.resume(returning: [])
                    return
                }

                guard let workouts = samples as? [HKWorkout] else {
                    AppLogger.info("[WORKOUT_SYNC] ℹ️ No workouts found in HealthKit (samples: \(samples?.count ?? 0))", category: .health)
                    continuation.resume(returning: [])
                    return
                }

                AppLogger.info("[WORKOUT_SYNC] ✅ Found \(workouts.count) workouts in HealthKit", category: .health)
                
                // Log workout details for debugging
                for workout in workouts.prefix(5) {
                    let duration = Int(workout.duration / 60)
                    let activityName = DetectedWorkout(
                        id: workout.uuid.uuidString,
                        activityType: workout.workoutActivityType,
                        startDate: workout.startDate,
                        endDate: workout.endDate,
                        duration: workout.duration,
                        totalEnergyBurned: nil,
                        sourceApp: nil
                    ).activityTypeName
                    AppLogger.debug("[WORKOUT_SYNC] 📋 Workout: \(activityName) - \(duration)min - Started: \(workout.startDate), Ended: \(workout.endDate)", category: .health)
                }

                let detectedWorkouts = workouts.map { workout in
                    DetectedWorkout(
                        id: workout.uuid.uuidString,
                        activityType: workout.workoutActivityType,
                        startDate: workout.startDate,
                        endDate: workout.endDate,
                        duration: workout.duration,
                        totalEnergyBurned: workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()),
                        sourceApp: workout.sourceRevision.source.name
                    )
                }

                AppLogger.info("[WORKOUT_SYNC] ✅ Mapped \(detectedWorkouts.count) workouts to DetectedWorkout objects", category: .health)
                continuation.resume(returning: detectedWorkouts)
            }

            AppLogger.info("[WORKOUT_SYNC] 🚀 Executing HealthKit workout query", category: .health)
            healthKit.executeQuery(query)
        }
    }

    /// Find workouts that don't have corresponding focus blocks
    private func findUnsyncedWorkouts(
        workouts: [DetectedWorkout],
        existingBlocks: [FocusBlock]
    ) -> [DetectedWorkout] {
        AppLogger.info("[WORKOUT_SYNC] 🔍 Filtering \(workouts.count) workouts against \(existingBlocks.count) existing exercise blocks", category: .health)
        
        let unsynced = workouts.filter { workout in
            // Check if workout meets criteria
            guard shouldCreateFocusBlockForWorkout(workout) else {
                AppLogger.debug("[WORKOUT_SYNC] ⏭️ Skipping workout: \(workout.activityTypeName) - doesn't meet criteria (duration: \(Int(workout.duration/60))min)", category: .health)
                return false
            }

            // Check if we already have a focus block that overlaps with this workout
            let hasMatchingBlock = existingBlocks.contains { block in
                // Check by healthKitWorkoutId first (most reliable)
                if let blockWorkoutId = block.healthKitWorkoutId, blockWorkoutId == workout.id {
                    AppLogger.debug("[WORKOUT_SYNC] ✅ Found matching block by workout ID: \(workout.id)", category: .health)
                    return true
                }
                
                // Consider it a match if the focus block overlaps significantly with the workout
                let workoutRange = workout.startDate...workout.endDate
                let blockRange = block.startTime...block.actualEndTime

                // Check for overlap
                let overlap = max(workoutRange.lowerBound, blockRange.lowerBound) < min(workoutRange.upperBound, blockRange.upperBound)

                if overlap {
                    // Calculate overlap percentage
                    let overlapStart = max(workoutRange.lowerBound, blockRange.lowerBound)
                    let overlapEnd = min(workoutRange.upperBound, blockRange.upperBound)
                    let overlapDuration = overlapEnd.timeIntervalSince(overlapStart)
                    let workoutDuration = workout.endDate.timeIntervalSince(workout.startDate)
                    let overlapPercentage = overlapDuration / workoutDuration

                    // Consider it synced if there's >50% overlap
                    if overlapPercentage > 0.5 {
                        AppLogger.debug("[WORKOUT_SYNC] ✅ Found matching block by overlap: \(Int(overlapPercentage * 100))% overlap", category: .health)
                        return true
                    }
                }

                return false
            }

            if hasMatchingBlock {
                AppLogger.debug("[WORKOUT_SYNC] ⏭️ Skipping workout: \(workout.activityTypeName) - already has matching focus block", category: .health)
            } else {
                AppLogger.info("[WORKOUT_SYNC] ✅ Workout needs sync: \(workout.activityTypeName) - \(Int(workout.duration/60))min", category: .health)
            }

            return !hasMatchingBlock
        }
        
        AppLogger.info("[WORKOUT_SYNC] 📊 Filtered to \(unsynced.count) unsynced workouts out of \(workouts.count) total", category: .health)
        return unsynced
    }

    /// Create focus blocks for detected workouts
    private func createFocusBlocksForWorkouts(_ workouts: [DetectedWorkout]) async {
        guard let focusManager = focusBlockManager else {
            AppLogger.error("[WORKOUT_SYNC] FocusBlockManager not available", category: .health)
            return
        }

        for workout in workouts {
            await createFocusBlockForWorkout(workout, focusManager: focusManager)
        }
    }

    /// Create a single focus block for a workout
    /// IMPORTANT: This only creates COMPLETED workout blocks from HealthKit data
    /// It does NOT start new active workouts - that's handled by startWorkout() in ExerciseFAB
    private func createFocusBlockForWorkout(_ workout: DetectedWorkout, focusManager: FocusBlockManager) async {
        AppLogger.info("[WORKOUT_SYNC] 🏃‍♂️ Creating COMPLETED focus block for \(workout.activityTypeName) workout (ended: \(workout.endDate))", category: .health)
        
        // Ensure workout is actually completed (endDate is in the past)
        let now = Date()
        guard workout.endDate <= now else {
            AppLogger.warning("[WORKOUT_SYNC] ⚠️ Skipping workout with future end date - this should not happen", category: .health)
            return
        }

        let focusBlock = FocusBlock(
            id: UUID(),
            title: generateWorkoutTitle(for: workout),
            type: .exercise,
            startTime: workout.startDate,
            duration: workout.duration,
            status: .completed, // Workout already completed
            isCompleted: true,
            actualStartTime: workout.startDate,
            actualEndTime: workout.endDate,
            actualDuration: workout.duration,
            completedAt: workout.endDate,
            creationSource: .healthKitSync, // Track that this was auto-generated
            healthKitWorkoutId: workout.id,
            notes: generateWorkoutNotes(for: workout)
        )

        do {
            try await MainActor.run {
                try focusManager.addFocusBlock(focusBlock)
            }
            AppLogger.success("[WORKOUT_SYNC] ✅ Created focus block for workout: \(focusBlock.title)", category: .health)

            // Classify intensity and store in ExerciseTrackingManager
            await classifyAndStoreWorkoutIntensity(workout: workout)

            // Trigger feedback for this workout block
            await triggerWorkoutFeedback(for: focusBlock)

        } catch {
            AppLogger.error("[WORKOUT_SYNC] ❌ Failed to create focus block: \(error.localizedDescription)", category: .health)
        }
    }

    /// Generate appropriate title for workout focus block
    private func generateWorkoutTitle(for workout: DetectedWorkout) -> String {
        let activityName = workout.activityTypeName
        let duration = Int(workout.duration / 60) // Convert to minutes

        if duration >= 60 {
            let hours = duration / 60
            let minutes = duration % 60
            if minutes > 0 {
                return "\(activityName) (\(hours)h \(minutes)m)"
            } else {
                return "\(activityName) (\(hours)h)"
            }
        } else {
            return "\(activityName) (\(duration)m)"
        }
    }

    /// Generate notes for workout focus block
    private func generateWorkoutNotes(for workout: DetectedWorkout) -> String {
        var notes = "Workout automatically synced from HealthKit"

        if let sourceApp = workout.sourceApp, sourceApp != "Health" {
            notes += "\nRecorded by: \(sourceApp)"
        }

        if let calories = workout.totalEnergyBurned {
            notes += "\nCalories burned: \(Int(calories))"
        }

        return notes
    }

    /// Classify workout intensity and store in ExerciseTrackingManager
    private func classifyAndStoreWorkoutIntensity(workout: DetectedWorkout) async {
        guard let healthKit = healthKitManager,
              let userAge = UserPreferencesManager.shared.userAge else {
            AppLogger.warning("[WORKOUT_SYNC] ⚠️ Cannot classify intensity - missing healthKitManager or userAge", category: .health)
            return
        }
        
        // Check if we already have this workout stored
        let trackingManager = ExerciseTrackingManager.shared
        let existingSessions = trackingManager.getAllSessions()
        if existingSessions.contains(where: { $0.healthKitWorkoutId == workout.id }) {
            AppLogger.debug("[WORKOUT_SYNC] ⏭️ Workout \(workout.id) already classified and stored", category: .health)
            return
        }
        
        // Fetch the HKWorkout to get heart rate data
        guard let hkWorkout = await fetchHKWorkout(byId: workout.id) else {
            AppLogger.warning("[WORKOUT_SYNC] ⚠️ Could not fetch HKWorkout for \(workout.id)", category: .health)
            // Store with unknown intensity
            let session = ExerciseSession(
                startDate: workout.startDate,
                duration: workout.duration,
                intensity: .unknown,
                averageHeartRate: nil,
                activityType: workout.activityTypeName,
                source: .healthKit,
                healthKitWorkoutId: workout.id,
                moderateDuration: 0,
                vigorousDuration: 0
            )
            await MainActor.run {
                trackingManager.addExerciseSession(session)
            }
            return
        }
        
        // ✅ FIX: Get heart rate samples (not just average)
        let heartRateSamples = await healthKit.getHeartRateSamplesDuringWorkout(workout: hkWorkout)
        
        // Calculate intensity durations from samples
        let (moderateDuration, vigorousDuration) = healthKit.calculateIntensityDurations(
            from: heartRateSamples,
            age: userAge
        )
        
        // Calculate average heart rate for display
        let averageHeartRate: Double?
        if !heartRateSamples.isEmpty {
            let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
            let totalHeartRate = heartRateSamples.reduce(0.0) { sum, sample in
                sum + sample.quantity.doubleValue(for: heartRateUnit)
            }
            averageHeartRate = totalHeartRate / Double(heartRateSamples.count)
        } else {
            averageHeartRate = nil
        }
        
        // Determine dominant intensity (for backward compatibility)
        let calculator = HeartRateZoneCalculator.shared
        let intensity: ExerciseIntensity
        if let heartRate = averageHeartRate {
            intensity = calculator.classifyIntensity(averageHeartRate: heartRate, age: userAge)
            AppLogger.info("[WORKOUT_SYNC] 📊 Classified workout \(workout.id): Moderate=\(Int(moderateDuration/60))m, Vigorous=\(Int(vigorousDuration/60))m, HR=\(String(format: "%.1f", heartRate)) bpm, Intensity=\(intensity.displayName)", category: .health)
        } else {
            intensity = .unknown
            AppLogger.info("[WORKOUT_SYNC] ⚠️ No heart rate data for workout \(workout.id), intensity=unknown", category: .health)
        }
        
        // Create and store exercise session with intensity durations
        let session = ExerciseSession(
            startDate: workout.startDate,
            duration: workout.duration,
            intensity: intensity,
            averageHeartRate: averageHeartRate,
            activityType: workout.activityTypeName,
            source: .healthKit,
            healthKitWorkoutId: workout.id,
            moderateDuration: moderateDuration,
            vigorousDuration: vigorousDuration
        )
        
        await MainActor.run {
            trackingManager.addExerciseSession(session)
        }
        
        AppLogger.success("[WORKOUT_SYNC] ✅ Stored exercise session for workout \(workout.id)", category: .health)
    }
    
    /// Fetch HKWorkout by UUID string
    private func fetchHKWorkout(byId idString: String) async -> HKWorkout? {
        guard let healthKit = healthKitManager,
              let workoutUUID = UUID(uuidString: idString) else {
            return nil
        }
        
        return await withCheckedContinuation { continuation in
            guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
                continuation.resume(returning: nil)
                return
            }
            
            let predicate = HKQuery.predicateForObject(with: workoutUUID)
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: 1,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error = error {
                    AppLogger.warning("[WORKOUT_SYNC] ⚠️ Error fetching workout: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let workout = samples?.first as? HKWorkout else {
                    continuation.resume(returning: nil)
                    return
                }
                
                continuation.resume(returning: workout)
            }
            
            healthKit.healthStoreAccess.execute(query)
        }
    }

    /// Trigger feedback collection for workout focus block
    private func triggerWorkoutFeedback(for focusBlock: FocusBlock) async {
        // Add delay to allow UI to update before showing feedback
        try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds

        await MainActor.run {
            // Increment feedback trigger to show feedback sheet
            focusBlockManager?.feedbackTrigger += 1
            AppLogger.info("[WORKOUT_SYNC] 📝 Triggered feedback for workout: \(focusBlock.title)", category: .health)
        }
    }
}

// MARK: - Supporting Models

/// Represents a workout detected from HealthKit
struct DetectedWorkout: Identifiable, Hashable {
    let id: String
    let activityType: HKWorkoutActivityType
    let startDate: Date
    let endDate: Date
    let duration: TimeInterval
    let totalEnergyBurned: Double?
    let sourceApp: String?

    var activityTypeName: String {
        switch activityType {
        case .running: return "Running"
        case .walking: return "Walking"
        case .cycling: return "Cycling"
        case .swimming: return "Swimming"
        case .yoga: return "Yoga"
        case .functionalStrengthTraining: return "Strength Training"
        case .coreTraining: return "Core Training"
        case .flexibility: return "Stretching"
        case .mindAndBody: return "Mind & Body"
        case .dance: return "Dance"
        case .other: return "Workout"
        default: return "Exercise"
        }
    }
}

