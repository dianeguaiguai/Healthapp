import Foundation
import HealthKit

// MARK: - Permission Data Analyzer
/// Analyzes 30 days of health data to show insights after permission is granted
/// Reuses query logic from OnboardingHealthReportGenerator and OnboardingDataPreloader

class PermissionDataAnalyzer {
    static let shared = PermissionDataAnalyzer()
    
    private let healthKitManager = HealthKitManager.shared
    private let exerciseTrackingManager = ExerciseTrackingManager.shared
    private let mealTrackingManager = MealTrackingManager.shared
    private let lightExposureStorage = LightExposureStorageManager.shared
    private let calendar = Calendar.current
    
    private init() {}
    
    // MARK: - HealthKit Analysis (30 days)
    
    /// Analyze 30 days of sleep data
    func analyzeSleep30Days() async -> Sleep30DayAnalysis {
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return Sleep30DayAnalysis(
                medianHours: 0.0,
                averageWakeTime: nil,
                averageBedtime: nil,
                qualityScore: nil,
                deepSleepPercent: nil,
                remSleepPercent: nil,
                sleepContinuityPercent: nil,
                hasData: false
            )
        }

        // Query sleep data and sleep stages in parallel (single stage query covers both deep + REM)
        async let sleepDataResult = querySleepData(from: thirtyDaysAgo, to: now)
        async let sleepStagesResult = querySleepStagePercents(from: thirtyDaysAgo, to: now)

        let sleepData = await sleepDataResult
        let sleepStages = await sleepStagesResult

        guard !sleepData.isEmpty else {
            return Sleep30DayAnalysis(
                medianHours: 0.0,
                averageWakeTime: nil,
                averageBedtime: nil,
                qualityScore: nil,
                deepSleepPercent: nil,
                remSleepPercent: nil,
                sleepContinuityPercent: nil,
                hasData: false
            )
        }

        // ✅ FIX: Calculate median sleep hours (more robust to outliers than average)
        let hours = sleepData.map { $0.durationHours }.sorted()
        let medianHours = calculateMedian(hours)

        // ✅ FIX: Use same approach as sleep FAB analysis - use circular time averaging
        // This properly handles times that cross midnight (e.g., 11:30 PM bedtime, 7:00 AM wake)
        let wakeTimes = sleepData.compactMap { $0.wakeTime }
        let averageWakeTime = calculateCircularAverageTime(from: wakeTimes)

        // ✅ FIX: Use same approach for bedtime
        let bedtimes = sleepData.compactMap { $0.bedtime }
        let averageBedtime = calculateCircularAverageTime(from: bedtimes)

        // Calculate sleep quality score based on median hours
        let qualityScore = calculateSleepQualityScore(medianHours: medianHours)
        let continuityValues = sleepData.compactMap { record -> Double? in
            guard let efficiency = record.efficiency, efficiency.isFinite, efficiency > 0 else { return nil }
            return min(1.0, max(0.0, efficiency))
        }.sorted()
        let medianContinuity = continuityValues.isEmpty ? nil : calculateMedian(continuityValues)

        return Sleep30DayAnalysis(
            medianHours: medianHours,
            averageWakeTime: averageWakeTime,
            averageBedtime: averageBedtime,
            qualityScore: qualityScore,
            deepSleepPercent: sleepStages?.deep,
            remSleepPercent: sleepStages?.rem,
            sleepContinuityPercent: medianContinuity,
            hasData: true
        )
    }
    
    /// Analyze 30 days of exercise data
    func analyzeExercise30Days() async -> Exercise30DayAnalysis {
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return Exercise30DayAnalysis(
                averageWorkoutsPerWeek: 0.0,
                averageModerateMinutesPerWeek: 0.0,
                averageVigorousMinutesPerWeek: 0.0,
                averageWorkoutHour: nil,
                hasData: false
            )
        }
        
        let workouts = await queryWorkouts(from: thirtyDaysAgo, to: now)
        
        guard !workouts.isEmpty else {
            let allSessions = exerciseTrackingManager.getAllSessions()
            let sessionsInRange = allSessions.filter { session in
                session.startDate >= thirtyDaysAgo && session.startDate <= now
            }
            
            if sessionsInRange.isEmpty {
                return Exercise30DayAnalysis(
                    averageWorkoutsPerWeek: 0.0,
                    averageModerateMinutesPerWeek: 0.0,
                    averageVigorousMinutesPerWeek: 0.0,
                    averageWorkoutHour: nil,
                    hasData: false
                )
            }
            
            let weeks = 30.0 / 7.0
            let averageWorkoutsPerWeek = Double(sessionsInRange.count) / weeks
            let totalModerateMinutes = sessionsInRange.reduce(0) { $0 + $1.moderateDurationMinutes }
            let totalVigorousMinutes = sessionsInRange.reduce(0) { $0 + $1.vigorousDurationMinutes }
            let averageModerateMinutesPerWeek = Double(totalModerateMinutes) / weeks
            let averageVigorousMinutesPerWeek = Double(totalVigorousMinutes) / weeks
            
            let avgHour = computeAverageWorkoutHour(from: sessionsInRange.map { $0.startDate })
            
            return Exercise30DayAnalysis(
                averageWorkoutsPerWeek: averageWorkoutsPerWeek,
                averageModerateMinutesPerWeek: averageModerateMinutesPerWeek,
                averageVigorousMinutesPerWeek: averageVigorousMinutesPerWeek,
                averageWorkoutHour: avgHour,
                hasData: true
            )
        }
        
        let avgWorkoutHour = computeAverageWorkoutHour(from: workouts.map { $0.startDate })
        
        var userAge = UserPreferencesManager.shared.userAge
        if userAge == nil {
            if let ageFromHealthKit = await healthKitManager.getAgeFromHealthKit() {
                await MainActor.run {
                    UserPreferencesManager.shared.userAge = ageFromHealthKit
                }
                userAge = ageFromHealthKit
            }
        }
        
        guard let finalUserAge = userAge else {
            AppLogger.warning("[PERMISSION_ANALYZER] User age not available - cannot calculate intensity durations accurately", category: .health)
            var result = analyzeExerciseWithSimplifiedClassification(workouts: workouts)
            result = Exercise30DayAnalysis(
                averageWorkoutsPerWeek: result.averageWorkoutsPerWeek,
                averageModerateMinutesPerWeek: result.averageModerateMinutesPerWeek,
                averageVigorousMinutesPerWeek: result.averageVigorousMinutesPerWeek,
                averageWorkoutHour: avgWorkoutHour,
                hasData: result.hasData
            )
            return result
        }
        
        var totalModerateMinutes = 0
        var totalVigorousMinutes = 0
        
        for workout in workouts {
            let heartRateSamples = await healthKitManager.getHeartRateSamplesDuringWorkout(workout: workout)
            let (moderateDuration, vigorousDuration) = healthKitManager.calculateIntensityDurations(
                from: heartRateSamples,
                age: finalUserAge
            )
            totalModerateMinutes += Int(moderateDuration / 60.0)
            totalVigorousMinutes += Int(vigorousDuration / 60.0)
        }
        
        let weeks = 30.0 / 7.0
        let averageWorkoutsPerWeek = Double(workouts.count) / weeks
        let averageModerateMinutesPerWeek = Double(totalModerateMinutes) / weeks
        let averageVigorousMinutesPerWeek = Double(totalVigorousMinutes) / weeks
        
        AppLogger.info("[PERMISSION_ANALYZER] Exercise analysis: \(workouts.count) workouts, \(totalModerateMinutes) moderate min, \(totalVigorousMinutes) vigorous min, avgHour=\(avgWorkoutHour.map { String($0) } ?? "nil")", category: .health)
        
        return Exercise30DayAnalysis(
            averageWorkoutsPerWeek: averageWorkoutsPerWeek,
            averageModerateMinutesPerWeek: averageModerateMinutesPerWeek,
            averageVigorousMinutesPerWeek: averageVigorousMinutesPerWeek,
            averageWorkoutHour: avgWorkoutHour,
            hasData: true
        )
    }
    
    /// Compute the average hour-of-day that workouts start at
    private func computeAverageWorkoutHour(from dates: [Date]) -> Int? {
        guard !dates.isEmpty else { return nil }
        let totalHour = dates.reduce(0) { sum, date in
            sum + calendar.component(.hour, from: date)
        }
        return totalHour / dates.count
    }
    
    /// Check if user does post-meal exercise
    func analyzePostMealExercise() async -> PostMealExerciseAnalysis {
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return PostMealExerciseAnalysis(hasPostMealExercise: false, activeMealCount: 0, totalMealCount: 0)
        }
        
        // Get all meals from MealDataService
        do {
            let allMeals = try await MealDataService.shared.getAllMeals()
            
            // Filter meals from past 30 days
            let mealsInRange = allMeals.filter { meal in
                meal.timestamp >= thirtyDaysAgo && meal.timestamp <= now
            }
            
            guard !mealsInRange.isEmpty else {
                return PostMealExerciseAnalysis(hasPostMealExercise: false, activeMealCount: 0, totalMealCount: 0)
            }
            
            // Count meals with post-meal movement
            let activeMeals = mealsInRange.filter { $0.postMealMovement && $0.movementMinutes > 0 }
            
            return PostMealExerciseAnalysis(
                hasPostMealExercise: !activeMeals.isEmpty,
                activeMealCount: activeMeals.count,
                totalMealCount: mealsInRange.count
            )
        } catch {
            AppLogger.warning("[PERMISSION_ANALYZER] Failed to get meals: \(error)", category: .health)
            return PostMealExerciseAnalysis(hasPostMealExercise: false, activeMealCount: 0, totalMealCount: 0)
        }
    }
    
    // MARK: - Location Analysis (30 days)
    
    /// Analyze 30 days of light exposure data
    /// ✅ FIX: Query HealthKit directly for wake times and step data (same approach as onboarding analysis)
    func analyzeLightExposure30Days() async -> LightExposure30DayAnalysis {
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return LightExposure30DayAnalysis(averageMorningMinutes: 0.0, hasData: false)
        }

        // Query sleep data to get wake times for morning-window light estimate
        let sleepData = await querySleepData(from: thirtyDaysAgo, to: now)

        guard !sleepData.isEmpty else {
            AppLogger.warning("[PERMISSION_ANALYZER] No sleep data found for light exposure analysis", category: .health)
            return LightExposure30DayAnalysis(averageMorningMinutes: 0.0, hasData: false)
        }

        // For each day with sleep data, query morning-window light (wake to wake+2h)
        var morningLightMinutes: [Double] = []

        for sleepRecord in sleepData {
            guard let wakeTime = sleepRecord.wakeTime,
                  let windowEnd = calendar.date(byAdding: .hour, value: 2, to: wakeTime) else { continue }
            var lightMinutes: Double = 0
            var source = "none"
            if #available(iOS 17.0, *) {
                lightMinutes = await queryTimeInDaylightForWindow(from: wakeTime, to: windowEnd)
                if lightMinutes > 0 { source = "timeInDaylight" }
            }
            if lightMinutes == 0 {
                let steps = await queryStepCount(from: wakeTime, to: windowEnd)
                lightMinutes = min(Double(steps) * 0.004, 120.0)  // 250 steps/min (conservative: many steps indoors)
                if lightMinutes > 0 { source = "steps(\(steps))" }
            }
            let dateStr = DateFormatterCache.shortDate.string(from: wakeTime)
            AppLogger.debug("[PERMISSION_ANALYZER] 🌅 \(dateStr) wake=\(DateFormatterCache.shortTime.string(from: wakeTime)) → \(String(format: "%.1f", lightMinutes)) min [\(source)]", category: .health)
            if lightMinutes > 0 { morningLightMinutes.append(lightMinutes) }
        }

        guard !morningLightMinutes.isEmpty else {
            AppLogger.warning("[PERMISSION_ANALYZER] No morning light exposure data calculated", category: .health)
            return LightExposure30DayAnalysis(averageMorningMinutes: 0.0, hasData: false)
        }

        let averageMorningMins = morningLightMinutes.reduce(0.0, +) / Double(morningLightMinutes.count)
        AppLogger.info("[PERMISSION_ANALYZER] ✅ Morning light avg: \(String(format: "%.1f", averageMorningMins)) min from \(morningLightMinutes.count) days", category: .health)

        return LightExposure30DayAnalysis(
            averageMorningMinutes: averageMorningMins,
            hasData: true
        )
    }

    @available(iOS 17.0, *)
    private func queryTimeInDaylightForWindow(from startTime: Date, to endTime: Date) async -> Double {
        guard let type = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) else { return 0 }
        let healthStore = healthKitManager.healthStoreAccess

        let predicate = HKQuery.predicateForSamples(withStart: startTime, end: endTime, options: .strictStartDate)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    AppLogger.debug("[PERMISSION_ANALYZER] ☀️ timeInDaylight query error: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: 0)
                    return
                }
                let mins = result?.sumQuantity()?.doubleValue(for: HKUnit.second()) ?? 0
                if mins == 0 {
                    AppLogger.debug("[PERMISSION_ANALYZER] ☀️ timeInDaylight: no data for window", category: .health)
                }
                continuation.resume(returning: mins / 60.0)
            }
            healthStore.execute(query)
        }
    }

    /// Query step count from HealthKit for a time range
    private func queryStepCount(from startTime: Date, to endTime: Date) async -> Int {
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            return 0
        }
        
        let healthStore = healthKitManager.healthStoreAccess
        let predicate = HKQuery.predicateForSamples(
            withStart: startTime,
            end: endTime,
            options: .strictStartDate
        )
        
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    AppLogger.debug("[PERMISSION_ANALYZER] Step count no data: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: 0)
                    return
                }
                
                guard let result = result,
                      let sumQuantity = result.sumQuantity() else {
                    continuation.resume(returning: 0)
                    return
                }
                
                let steps = Int(sumQuantity.doubleValue(for: HKUnit.count()))
                continuation.resume(returning: steps)
            }
            
            healthStore.execute(query)
        }
    }
    
    // MARK: - Private Helper Methods
    
    /// Returns average deep and REM percentages over the date range in a single HealthKit query.
    /// Returns nil if the user has no Apple Watch staged sleep data (iOS 16+ required).
    private func querySleepStagePercents(from startDate: Date, to endDate: Date) async -> (deep: Double, rem: Double)? {
        guard #available(iOS 16.0, *),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let healthStore = healthKitManager.healthStoreAccess
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                guard let samples = samples as? [HKCategorySample], error == nil else {
                    continuation.resume(returning: nil)
                    return
                }

                // asleepUnspecified=1, asleepCore=3, asleepDeep=4, asleepREM=5
                let asleepValues: Set<Int> = [1, 3, 4, 5]
                let deepValue = 4
                let remValue  = 5

                let asleepSamples = samples.filter { asleepValues.contains($0.value) }
                let deepSamples   = samples.filter { $0.value == deepValue }

                // Require staged data (deep must be present; REM may be 0 on older Watches)
                guard !asleepSamples.isEmpty, !deepSamples.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }

                let totalAsleep = asleepSamples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                guard totalAsleep > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                let totalDeep = deepSamples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                let remSamples = samples.filter { $0.value == remValue }
                let totalREM   = remSamples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }

                continuation.resume(returning: (
                    deep: (totalDeep / totalAsleep) * 100.0,
                    rem:  (totalREM  / totalAsleep) * 100.0
                ))
            }
            healthStore.execute(query)
        }
    }

    private func querySleepData(from startDate: Date, to endDate: Date) async -> [DailySleepRecord] {
        // Use HealthKitManager's existing sleep data
        // The dailySleepData property contains last 7 days, but we need 30 days
        // We'll need to query HealthKit directly for 30 days
        
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return []
        }
        
        let healthStore = healthKitManager.healthStoreAccess
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: [])
        
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                guard let samples = samples as? [HKCategorySample], error == nil else {
                    continuation.resume(returning: [])
                    return
                }
                
                // Group samples by date and create DailySleepRecord
                let grouped = Dictionary(grouping: samples) { sample in
                    self.calendar.startOfDay(for: sample.endDate)
                }
                
                var records: [DailySleepRecord] = []
                for (date, daySamples) in grouped.sorted(by: { $0.key < $1.key }) {
                    // Calculate sleep-only duration for the day (exclude inBed/awake from sleep total)
                    let asleepSamples = daySamples.filter { self.isAsleepSample($0) }
                    let totalDuration = self.calculateUnionOfIntervals(
                        intervals: asleepSamples.map { (start: $0.startDate, end: $0.endDate) }
                    )
                    guard totalDuration > 0 else { continue }
                    
                    // ✅ FIX: Use HealthKitManager.getWakeTimeForDate() as primary method
                    // This ensures we get the actual wake time with proper prioritization logic
                    // (actual HealthKit wake time > manual entry > user preferences)
                    let calendar = Calendar.current
                    let sortedSamples = asleepSamples.sorted { $0.startDate < $1.startDate }
                    let bedtime = sortedSamples.first?.startDate

                    // Only treat samples ending 3am–noon as wake candidates; avoids evening sleep fragments.
                    // No fallback: days with only pre-midnight fragments produce nil (treated as no-data).
                    let morningSamples = sortedSamples.filter { sample in
                        let hour = calendar.component(.hour, from: sample.endDate)
                        return hour >= 3 && hour < 12
                    }
                    let wakeTime = morningSamples.last?.endDate
                    let dayEfficiency = self.calculateDailyEfficiency(daySamples: daySamples, actualSleepDuration: totalDuration)
                    
                    let record = DailySleepRecord(
                        date: date,
                        duration: totalDuration,
                        bedtime: bedtime,
                        wakeTime: wakeTime,
                        efficiency: dayEfficiency,
                        deepSleepPercent: nil,
                        remSleepPercent: nil,
                        source: .healthKit
                    )
                    records.append(record)
                }
                
                continuation.resume(returning: records)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Query workouts from HealthKit for a date range
    private func queryWorkouts(from startDate: Date, to endDate: Date) async -> [HKWorkout] {
        let workoutType = HKObjectType.workoutType()
        let healthStore = healthKitManager.healthStoreAccess
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: endDate, options: .strictStartDate)
        
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
            ) { _, samples, error in
                guard let workouts = samples as? [HKWorkout], error == nil else {
                    continuation.resume(returning: [])
                    return
                }
                continuation.resume(returning: workouts)
            }
            
            healthStore.execute(query)
        }
    }
    
    /// Fallback: Analyze exercise with simplified classification (when user age is unavailable)
    private func analyzeExerciseWithSimplifiedClassification(workouts: [HKWorkout]) -> Exercise30DayAnalysis {
        let weeks = 30.0 / 7.0
        let averageWorkoutsPerWeek = Double(workouts.count) / weeks
        
        // Simplified classification based on activity type
        var totalModerateMinutes = 0
        var totalVigorousMinutes = 0
        
        for workout in workouts {
            let durationMinutes = Int(workout.duration / 60.0)
            let activityType = workout.workoutActivityType
            
            // Simplified classification (less accurate than heart rate-based)
            switch activityType {
            case .running, .highIntensityIntervalTraining, .crossTraining, .boxing, .kickboxing, .martialArts:
                // High-intensity activities - assume vigorous
                totalVigorousMinutes += durationMinutes
            case .cycling, .swimming, .rowing:
                // Can be moderate or vigorous - assume moderate for simplicity
                totalModerateMinutes += durationMinutes
            case .walking, .yoga, .pilates, .flexibility, .mindAndBody:
                // Light activities don't count toward moderate/vigorous
                break
            default:
                // Default to moderate for unknown types
                totalModerateMinutes += durationMinutes
            }
        }
        
        let averageModerateMinutesPerWeek = Double(totalModerateMinutes) / weeks
        let averageVigorousMinutesPerWeek = Double(totalVigorousMinutes) / weeks
        
        return Exercise30DayAnalysis(
            averageWorkoutsPerWeek: averageWorkoutsPerWeek,
            averageModerateMinutesPerWeek: averageModerateMinutesPerWeek,
            averageVigorousMinutesPerWeek: averageVigorousMinutesPerWeek,
            averageWorkoutHour: computeAverageWorkoutHour(from: workouts.map { $0.startDate }),
            hasData: true
        )
    }
    
    private func calculateUnionOfIntervals(intervals: [(start: Date, end: Date)]) -> TimeInterval {
        guard !intervals.isEmpty else { return 0 }
        
        let sorted = intervals.sorted { $0.start < $1.start }
        var total: TimeInterval = 0
        var currentStart = sorted[0].start
        var currentEnd = sorted[0].end
        
        for interval in sorted.dropFirst() {
            if interval.start <= currentEnd {
                // Overlapping or adjacent - extend current interval
                currentEnd = max(currentEnd, interval.end)
            } else {
                // Non-overlapping - add current interval and start new one
                total += currentEnd.timeIntervalSince(currentStart)
                currentStart = interval.start
                currentEnd = interval.end
            }
        }
        
        // Add the last interval
        total += currentEnd.timeIntervalSince(currentStart)
        
        return total
    }
    
    private func isAsleepSample(_ sample: HKCategorySample) -> Bool {
        if #available(iOS 16.0, *) {
            return sample.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                   sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                   sample.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue ||
                   sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
        } else {
            return sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue
        }
    }
    
    private func isInBedSample(_ sample: HKCategorySample) -> Bool {
        sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue
    }
    
    private func isAwakeSample(_ sample: HKCategorySample) -> Bool {
        sample.value == HKCategoryValueSleepAnalysis.awake.rawValue
    }
    
    private func calculateDailyEfficiency(daySamples: [HKCategorySample], actualSleepDuration: TimeInterval) -> Double? {
        guard actualSleepDuration > 0 else { return nil }
        
        let inBedDuration = calculateUnionOfIntervals(
            intervals: daySamples
                .filter { isInBedSample($0) }
                .map { (start: $0.startDate, end: $0.endDate) }
        )
        if inBedDuration > 0 {
            return min(1.0, max(0.0, actualSleepDuration / inBedDuration))
        }
        
        // Fallback to interruption-derived continuity if in-bed samples are unavailable.
        let awakeDuration = calculateUnionOfIntervals(
            intervals: daySamples
                .filter { isAwakeSample($0) }
                .map { (start: $0.startDate, end: $0.endDate) }
        )
        if awakeDuration > 0 {
            let estimatedInBed = actualSleepDuration + awakeDuration
            return min(1.0, max(0.0, actualSleepDuration / estimatedInBed))
        }
        
        return nil
    }
    
    // ✅ FIX: Calculate circular average time (handles times crossing midnight)
    // Uses same approach as sleep FAB analysis - treats time as circular (24-hour cycle)
    // This ensures accurate averaging for bedtimes (e.g., 11:30 PM) and wake times (e.g., 7:00 AM)
    private func calculateCircularAverageTime(from times: [Date]) -> Date? {
        guard !times.isEmpty else { return nil }
        
        // Convert times to angles on a 24-hour circle (0-2π)
        let angles = times.map { time in
            let components = self.calendar.dateComponents([.hour, .minute], from: time)
            let hours = Double(components.hour ?? 0)
            let minutes = Double(components.minute ?? 0)
            let totalMinutes = hours * 60.0 + minutes
            // Convert to angle: 0 minutes = 0°, 1440 minutes (24h) = 360°
            return (totalMinutes / 1440.0) * 2.0 * .pi
        }
        
        // Calculate average angle using circular statistics
        let sinSum = angles.map { sin($0) }.reduce(0, +)
        let cosSum = angles.map { cos($0) }.reduce(0, +)
        let avgAngle = atan2(sinSum / Double(angles.count), cosSum / Double(angles.count))
        
        // Convert angle back to time
        let normalizedAngle = avgAngle < 0 ? avgAngle + 2.0 * .pi : avgAngle
        let totalMinutes = Int((normalizedAngle / (2.0 * .pi)) * 1440.0)
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        
        return self.calendar.date(bySettingHour: hours, minute: minutes, second: 0, of: Date())
    }
    
    // Keep old function name for backward compatibility, but use circular average
    private func calculateAverageTime(from times: [Date]) -> Date? {
        // Use circular average for better accuracy (handles times crossing midnight)
        return calculateCircularAverageTime(from: times)
    }
    
    // ✅ NEW: Calculate median from sorted values
    private func calculateMedian<T: FloatingPoint>(_ sortedValues: [T]) -> T {
        guard !sortedValues.isEmpty else {
            return T(0)
        }
        
        let count = sortedValues.count
        if count % 2 == 0 {
            // Even number of elements - average of two middle values
            let mid1 = sortedValues[count / 2 - 1]
            let mid2 = sortedValues[count / 2]
            return (mid1 + mid2) / T(2)
        } else {
            // Odd number of elements - middle value
            return sortedValues[count / 2]
        }
    }
    
    // ✅ NEW: Calculate sleep quality score based on median hours
    private func calculateSleepQualityScore(medianHours: Double) -> String {
        if medianHours >= 8.0 {
            return "Excellent"
        } else if medianHours >= 7.0 {
            return "Good"
        } else if medianHours >= 6.0 {
            return "Fair"
        } else if medianHours >= 4.0 {
            return "Poor"
        } else if medianHours > 0 {
            return "Very Poor"
        } else {
            return "No Data"
        }
    }
    
    // MARK: - Dynamic Insights Generation
    
    /// Generate top 3 insights based on 30-day analysis data
    func generateTopInsights(
        sleepAnalysis: Sleep30DayAnalysis,
        exerciseAnalysis: Exercise30DayAnalysis,
        lightExposureAnalysis: LightExposure30DayAnalysis,
        postMealAnalysis: PostMealExerciseAnalysis
    ) -> [TopInsight] {
        var insights: [TopInsight] = []
        let prefs = UserPreferencesManager.shared
        
        // 1. Sleep Insight (Priority 1 - most important)
        if sleepAnalysis.hasData {
            if sleepAnalysis.medianHours < 7.0 || sleepAnalysis.qualityScore == "Poor" || sleepAnalysis.qualityScore == "Very Poor" {
                let hours = Int(sleepAnalysis.medianHours)
                let minutes = Int((sleepAnalysis.medianHours - Double(hours)) * 60)
                let sleepText = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
                insights.append(TopInsight(
                    icon: "😴",
                    title: "Sleep Optimizer",
                    description: "Your \(sleepText) sleep needs improvement. Aim for 7-9 hours for optimal energy.",
                    category: .sleep,
                    priority: 1
                ))
            } else if sleepAnalysis.medianHours >= 7.0 && sleepAnalysis.medianHours <= 9.0 {
                let hours = Int(sleepAnalysis.medianHours)
                let minutes = Int((sleepAnalysis.medianHours - Double(hours)) * 60)
                let sleepText = hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
                insights.append(TopInsight(
                    icon: "😴",
                    title: "Sleep Champion",
                    description: "Your \(sleepText) sleep gives you a strong foundation for energy.",
                    category: .sleep,
                    priority: 3
                ))
            }
        }
        
        // 2. Light Exposure Insight (Priority 2)
        if lightExposureAnalysis.hasData {
            if lightExposureAnalysis.averageMorningMinutes < 20.0 {
                let minutes = Int(lightExposureAnalysis.averageMorningMinutes)
                // Get peak energy time from user preferences
                let peakHours = prefs.personalEnergyPeaks.sorted()
                let peakTimeText: String
                if let firstPeak = peakHours.first {
                    let hour = firstPeak
                    let minute = 0
                    let formatter = DateFormatter()
                    formatter.dateFormat = "h:mm a"
                    if let date = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) {
                        peakTimeText = formatter.string(from: date)
                    } else {
                        peakTimeText = "\(hour):00"
                    }
                } else {
                    peakTimeText = "9-11 AM"
                }
                insights.append(TopInsight(
                    icon: "🌅",
                    title: "Morning Optimizer",
                    description: "Your peak energy is \(peakTimeText). Get 20-30 min of morning light to boost it further.",
                    category: .lightExposure,
                    priority: 2
                ))
            } else {
                let minutes = Int(lightExposureAnalysis.averageMorningMinutes)
                insights.append(TopInsight(
                    icon: "🌅",
                    title: "Morning Optimizer",
                    description: "Great! You're getting \(minutes) min of morning light. Your peak energy times are optimized.",
                    category: .lightExposure,
                    priority: 4
                ))
            }
        }
        
        // 3. Exercise Insight (Priority 3)
        if exerciseAnalysis.hasData {
            if exerciseAnalysis.averageWorkoutsPerWeek < 3.0 {
                let workouts = String(format: "%.1f", exerciseAnalysis.averageWorkoutsPerWeek)
                insights.append(TopInsight(
                    icon: "💪",
                    title: "Exercise Warrior",
                    description: "You're averaging \(workouts) workouts per week. Aim for 3-5 for optimal energy.",
                    category: .exercise,
                    priority: 3
                ))
            } else {
                let workouts = String(format: "%.1f", exerciseAnalysis.averageWorkoutsPerWeek)
                insights.append(TopInsight(
                    icon: "💪",
                    title: "Exercise Warrior",
                    description: "Excellent! \(workouts) workouts per week keeps your energy high and metabolism active.",
                    category: .exercise,
                    priority: 5
                ))
            }
        }
        
        // 4. Post-Meal Activity Insight (Priority 4)
        if !postMealAnalysis.hasPostMealExercise && postMealAnalysis.totalMealCount > 0 {
            let percentage = Int((Double(postMealAnalysis.activeMealCount) / Double(postMealAnalysis.totalMealCount)) * 100)
            insights.append(TopInsight(
                icon: "🚶",
                title: "Metabolic Optimizer",
                description: "Only \(percentage)% of your meals include movement. Add 10-min walks after meals to boost metabolism.",
                category: .postMeal,
                priority: 4
            ))
        }
        
        // 5. Hydration Insight (Priority 5 - always include if no critical issues)
        if insights.isEmpty || insights.allSatisfy({ $0.priority >= 3 }) {
            insights.append(TopInsight(
                icon: "💧",
                title: "Hydration Warrior",
                description: "Drinking water mid-morning boosts your focus by 23%. Stay hydrated throughout the day.",
                category: .hydration,
                priority: 5
            ))
        }
        
        // Sort by priority and return top 3
        return Array(insights.sorted { $0.priority < $1.priority }.prefix(3))
    }
    
    // MARK: - Generate OnboardingHealthReport from 30-Day Data
    
    /// Generate OnboardingHealthReport from 30-day analysis data
    /// This uses the same analysis approach as OnboardingHealthReportGenerator but with 30-day data
    func generate30DayHealthReport(lightExposure: LightExposure30DayAnalysis? = nil) async -> OnboardingHealthReport? {
        let healthKitManager = HealthKitManager.shared
        let lightExposureStorage = LightExposureStorageManager.shared
        let exerciseTrackingManager = ExerciseTrackingManager.shared
        let mealTrackingManager = MealTrackingManager.shared
        
        // Get 30-day sleep data
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return nil
        }
        
        // Query sleep data for 30 days
        let sleepData = await querySleepData(from: thirtyDaysAgo, to: now)
        
        // Get 30-day light exposure data — reuse pre-computed value if caller already has it
        let lightExposureAnalysisResult: LightExposure30DayAnalysis
        if let precomputed = lightExposure {
            lightExposureAnalysisResult = precomputed
        } else {
            lightExposureAnalysisResult = await analyzeLightExposure30Days()
        }
        
        // Get post-meal analysis (already analyzed in analyzePostMealExercise)
        let postMealAnalysisResult = await analyzePostMealExercise()
        
        // ✅ FIX: Query HealthKit directly for workouts (same approach as analyzeExercise30Days)
        // This ensures consistency with the HealthKit permission view
        let workouts = await queryWorkouts(from: thirtyDaysAgo, to: now)
        
        // Convert HKWorkout to ExerciseSession format for analyzeExercise30DaysForReport
        var exerciseSessions: [ExerciseSession] = []
        
        if !workouts.isEmpty {
            // Get user age for heart rate zone calculation
            var userAge = UserPreferencesManager.shared.userAge
            if userAge == nil {
                if let ageFromHealthKit = await healthKitManager.getAgeFromHealthKit() {
                    await MainActor.run {
                        UserPreferencesManager.shared.userAge = ageFromHealthKit
                    }
                    userAge = ageFromHealthKit
                }
            }
            
            // Process workouts to create ExerciseSession objects
            for workout in workouts {
                // Get heart rate samples during workout
                let heartRateSamples = await healthKitManager.getHeartRateSamplesDuringWorkout(workout: workout)
                
                // Calculate intensity durations from heart rate samples
                let (moderateDuration, vigorousDuration) = healthKitManager.calculateIntensityDurations(
                    from: heartRateSamples,
                    age: userAge ?? 30 // Default age if unavailable
                )
                
                // Determine dominant intensity
                let dominantIntensity: ExerciseIntensity
                if vigorousDuration > moderateDuration {
                    dominantIntensity = .vigorous
                } else if moderateDuration > 0 {
                    dominantIntensity = .moderate
                } else {
                    dominantIntensity = .light
                }
                
                // Get average heart rate if available
                let avgHeartRate: Double?
                if !heartRateSamples.isEmpty {
                    let heartRateUnit = HKUnit.count().unitDivided(by: HKUnit.minute())
                    let totalHeartRate = heartRateSamples.reduce(0.0) { sum, sample in
                        sum + sample.quantity.doubleValue(for: heartRateUnit)
                    }
                    avgHeartRate = totalHeartRate / Double(heartRateSamples.count)
                } else {
                    avgHeartRate = nil
                }
                
                // Get activity type name
                let activityTypeName = getWorkoutActivityTypeName(workout.workoutActivityType)
                
                // Create ExerciseSession from HKWorkout
                let session = ExerciseSession(
                    id: workout.uuid,
                    startDate: workout.startDate,
                    duration: workout.duration,
                    intensity: dominantIntensity,
                    averageHeartRate: avgHeartRate,
                    activityType: activityTypeName,
                    source: .healthKit,
                    healthKitWorkoutId: workout.uuid.uuidString,
                    moderateDuration: moderateDuration,
                    vigorousDuration: vigorousDuration
                )
                exerciseSessions.append(session)
            }
            
            AppLogger.info("[PERMISSION_ANALYZER] ✅ Queried \(workouts.count) workouts from HealthKit, created \(exerciseSessions.count) exercise sessions", category: .health)
        } else {
            // Fallback: Check ExerciseTrackingManager if HealthKit query returned nothing
            let allSessions = exerciseTrackingManager.getAllSessions()
            exerciseSessions = allSessions.filter { $0.startDate >= thirtyDaysAgo }
            AppLogger.info("[PERMISSION_ANALYZER] ⚠️ No HealthKit workouts found, using \(exerciseSessions.count) sessions from ExerciseTrackingManager", category: .health)
        }
        
        // Generate analyses using same logic as OnboardingHealthReportGenerator
        let sleepAnalysis = analyzeSleep30DaysForReport(sleepData: sleepData)
        
        // Use the analysis result directly (same method as location permission view)
        // This ensures consistency between location permission view and completion view
        let lightExposureAnalysis: LightExposureAnalysis
        if lightExposureAnalysisResult.hasData {
            // Use the same calculation as location permission view
            let quality: String
            if lightExposureAnalysisResult.averageMorningMinutes >= 20.0 {
                quality = "excellent"
            } else if lightExposureAnalysisResult.averageMorningMinutes >= 15.0 {
                quality = "good"
            } else if lightExposureAnalysisResult.averageMorningMinutes >= 10.0 {
                quality = "moderate"
            } else if lightExposureAnalysisResult.averageMorningMinutes >= 5.0 {
                quality = "poor"
            } else {
                quality = "insufficient"
            }
            
            var recommendations: [String] = []
            if lightExposureAnalysisResult.averageMorningMinutes < 20.0 {
                recommendations.append("You're getting \(String(format: "%.0f", lightExposureAnalysisResult.averageMorningMinutes)) minutes of morning light typically. Research suggests 20-30 minutes for optimal circadian alignment.")
            } else {
                recommendations.append("Excellent! You're getting \(String(format: "%.0f", lightExposureAnalysisResult.averageMorningMinutes)) minutes of morning light typically. Keep up the great work!")
            }
            
            lightExposureAnalysis = LightExposureAnalysis(
                averageMorningMinutes: lightExposureAnalysisResult.averageMorningMinutes,
                quality: quality,
                consistency: 0.7, // Default consistency
                recommendations: recommendations
            )
        } else {
            // Fallback: try to get stored records if direct analysis failed
            let lightExposureRecords = await lightExposureStorage.getRecords(from: thirtyDaysAgo, to: now)
            lightExposureAnalysis = analyzeLightExposure30DaysForReport(records: lightExposureRecords)
        }
        let postMealActivityAnalysis = analyzePostMealActivity30DaysForReport(postMealResult: postMealAnalysisResult)
        let exerciseAnalysis = analyzeExercise30DaysForReport(sessions: exerciseSessions)
        
        // Generate suggestions
        let suggestions = generateSuggestions30Days(
            sleepAnalysis: sleepAnalysis,
            lightExposureAnalysis: lightExposureAnalysis,
            postMealAnalysis: postMealActivityAnalysis,
            exerciseAnalysis: exerciseAnalysis
        )
        
        return OnboardingHealthReport(
            sleepAnalysis: sleepAnalysis,
            lightExposureAnalysis: lightExposureAnalysis,
            postMealAnalysis: postMealActivityAnalysis,
            exerciseAnalysis: exerciseAnalysis,
            suggestions: suggestions
        )
    }
    
    // MARK: - 30-Day Analysis Methods (matching OnboardingHealthReportGenerator logic)
    
    private func analyzeSleep30DaysForReport(sleepData: [DailySleepRecord]) -> SleepAnalysis {
        guard !sleepData.isEmpty else {
            return SleepAnalysis(
                averageHours: 0.0,
                consistency: 0.0,
                quality: "needs improvement",
                sleepContinuityPercent: nil,
                recommendations: [
                    "Aim for 7-9 hours of sleep per night for optimal energy",
                    "Try to maintain a consistent sleep schedule"
                ]
            )
        }
        
        let hours = sleepData.map { $0.durationHours }.sorted()
        let medianHours = calculateMedian(hours)
        let continuityValues = sleepData.compactMap { record -> Double? in
            guard let efficiency = record.efficiency, efficiency.isFinite, efficiency > 0 else { return nil }
            return min(1.0, max(0.0, efficiency))
        }.sorted()
        let medianContinuity = continuityValues.isEmpty ? nil : calculateMedian(continuityValues)
        
        // Calculate consistency using median absolute deviation (MAD)
        let mad = calculateMAD(values: hours, median: medianHours)
        let consistency = max(0.0, min(1.0, 1.0 - (mad / 2.0)))
        
        // Determine quality
        let quality: String
        if medianHours >= 7.0 && medianHours <= 9.0 && consistency > 0.7 {
            quality = "good"
        } else if medianHours >= 6.0 && medianHours <= 10.0 {
            quality = "moderate"
        } else {
            quality = "needs improvement"
        }
        
        // Generate recommendations
        var recommendations: [String] = []
        if medianHours < 7.0 {
            recommendations.append("Your typical sleep is \(String(format: "%.1f", medianHours)) hours. Aim for 7-9 hours for optimal energy and recovery.")
        } else if medianHours > 9.0 {
            recommendations.append("You're getting \(String(format: "%.1f", medianHours)) hours of sleep. While adequate, 7-9 hours is typically optimal.")
        } else {
            recommendations.append("Great! Your typical sleep is \(String(format: "%.1f", medianHours)) hours, which is in the optimal range.")
        }
        
        if consistency < 0.6 {
            recommendations.append("Your sleep schedule varies significantly. Try to maintain consistent bed and wake times.")
        }
        
        if let continuity = medianContinuity {
            if continuity < 0.85 {
                recommendations.append("Your sleep continuity is \(Int(round(continuity * 100)))%. Focus on reducing nighttime interruptions.")
            } else {
                recommendations.append("Great sleep continuity at \(Int(round(continuity * 100)))%, which supports recovery quality.")
            }
        }
        
        return SleepAnalysis(
            averageHours: medianHours,
            consistency: consistency,
            quality: quality,
            sleepContinuityPercent: medianContinuity,
            recommendations: recommendations
        )
    }
    
    private func analyzeLightExposure30DaysForReport(records: [DailyLightRecord]) -> LightExposureAnalysis {
        guard !records.isEmpty else {
            return LightExposureAnalysis(
                averageMorningMinutes: 0.0,
                quality: "insufficient",
                consistency: 0.0,
                recommendations: [
                    "Aim for 20-30 minutes of morning light exposure within 60 minutes of waking",
                    "Morning light helps regulate your circadian rhythm and boost energy"
                ]
            )
        }
        
        let morningMinutes = records.map { Double($0.exposure.morningLightMinutes) }.sorted()
        let medianMorningMinutes = calculateMedian(morningMinutes)
        
        // Calculate consistency using MAD
        let mad = calculateMAD(values: morningMinutes, median: medianMorningMinutes)
        let consistency = max(0.0, min(1.0, 1.0 - (mad / 20.0)))
        
        // Determine quality
        let quality: String
        if medianMorningMinutes >= 20.0 {
            quality = "excellent"
        } else if medianMorningMinutes >= 15.0 {
            quality = "good"
        } else if medianMorningMinutes >= 10.0 {
            quality = "moderate"
        } else if medianMorningMinutes >= 5.0 {
            quality = "poor"
        } else {
            quality = "insufficient"
        }
        
        // Generate recommendations
        var recommendations: [String] = []
        if medianMorningMinutes < 20.0 {
            recommendations.append("You're getting \(String(format: "%.0f", medianMorningMinutes)) minutes of morning light typically. Research suggests 20-30 minutes for optimal circadian alignment.")
        } else {
            recommendations.append("Excellent! You're getting \(String(format: "%.0f", medianMorningMinutes)) minutes of morning light typically. Keep up the great work!")
        }
        
        if consistency < 0.6 {
            recommendations.append("Your morning light exposure varies. Try to maintain consistency for better circadian rhythm regulation.")
        }
        
        return LightExposureAnalysis(
            averageMorningMinutes: medianMorningMinutes,
            quality: quality,
            consistency: consistency,
            recommendations: recommendations
        )
    }
    
    private func analyzePostMealActivity30DaysForReport(postMealResult: PostMealExerciseAnalysis) -> PostMealActivityAnalysis {
        let dominantBehavior: PostMealBehaviorType = postMealResult.hasPostMealExercise ? .active : .sedentary
        
        var recommendations: [String] = []
        if !postMealResult.hasPostMealExercise {
            recommendations.append("After meals, you tend to be sedentary. Try a 10-minute walk after eating to improve glucose metabolism.")
        } else {
            recommendations.append("Great! You're active after meals, which supports healthy glucose metabolism.")
        }
        
        return PostMealActivityAnalysis(
            averageStepRatio: postMealResult.hasPostMealExercise ? 1.2 : 0.8,
            dominantBehavior: dominantBehavior,
            activeMealCount: postMealResult.activeMealCount,
            recommendations: recommendations
        )
    }
    
    private func analyzeExercise30DaysForReport(sessions: [ExerciseSession]) -> ExerciseAnalysis {
        guard !sessions.isEmpty else {
            return ExerciseAnalysis(
                weeklyFrequency: 0,
                averageIntensity: "none",
                recommendations: [
                    "Aim for at least 150 minutes of moderate exercise per week",
                    "Regular exercise improves energy levels and metabolic health"
                ]
            )
        }
        
        // Calculate average weekly frequency (sessions in 30 days / 4.3 weeks)
        let weeklyFrequency = Int(round(Double(sessions.count) / 4.3))
        
        // Calculate total time spent in each intensity zone
        let totalModerateMinutes = sessions.reduce(0) { $0 + $1.moderateDurationMinutes }
        let totalVigorousMinutes = sessions.reduce(0) { $0 + $1.vigorousDurationMinutes }
        let totalLightMinutes = sessions.reduce(0) {
            $0 + max(0, $1.durationMinutes - $1.moderateDurationMinutes - $1.vigorousDurationMinutes)
        }
        
        // Determine average intensity
        // ✅ FIX: Don't show "vigorous" if frequency is very low (misleading for single sessions)
        let averageIntensity: String
        if weeklyFrequency < 2 {
            // For very low frequency, default to moderate or light to avoid misleading labels
            if totalModerateMinutes > totalLightMinutes {
                averageIntensity = "moderate"
            } else if totalLightMinutes > 0 {
                averageIntensity = "light"
            } else {
                averageIntensity = "moderate" // Default
            }
        } else if totalVigorousMinutes > totalModerateMinutes && totalVigorousMinutes > totalLightMinutes {
            averageIntensity = "vigorous"
        } else if totalModerateMinutes > totalLightMinutes {
            averageIntensity = "moderate"
        } else if totalLightMinutes > 0 {
            averageIntensity = "light"
        } else {
            averageIntensity = "unknown"
        }
        
        // Generate recommendations
        var recommendations: [String] = []
        
        if weeklyFrequency < 3 {
            recommendations.append("You average \(weeklyFrequency) workout\(weeklyFrequency == 1 ? "" : "s") per week. Aim for at least 3-5 sessions per week for optimal energy.")
        } else {
            recommendations.append("Great! You average \(weeklyFrequency) workout\(weeklyFrequency == 1 ? "" : "s") per week. Keep up the consistent exercise!")
        }
        
        let avgWeeklyModerateVigorous = Double(totalModerateMinutes + totalVigorousMinutes) / 4.3
        if avgWeeklyModerateVigorous < 150 {
            let minutesNeeded = 150.0 - avgWeeklyModerateVigorous
            recommendations.append("You average \(Int(avgWeeklyModerateVigorous)) minutes of moderate/vigorous exercise per week. Aim for at least 150 minutes per week (you need \(Int(minutesNeeded)) more minutes).")
        } else {
            recommendations.append("Excellent! You meet the weekly goal of 150 minutes of moderate/vigorous exercise (\(Int(avgWeeklyModerateVigorous)) minutes average).")
        }
        
        return ExerciseAnalysis(
            weeklyFrequency: weeklyFrequency,
            averageIntensity: averageIntensity,
            recommendations: recommendations
        )
    }
    
    private func generateSuggestions30Days(
        sleepAnalysis: SleepAnalysis,
        lightExposureAnalysis: LightExposureAnalysis,
        postMealAnalysis: PostMealActivityAnalysis,
        exerciseAnalysis: ExerciseAnalysis
    ) -> [HealthActionSuggestion] {
        var suggestions: [HealthActionSuggestion] = []
        
        // Sleep suggestions
        if sleepAnalysis.averageHours < 7.0 {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Increase Sleep Duration",
                description: sleepAnalysis.recommendations.first ?? "Aim for 7-9 hours of sleep",
                priority: 1,
                expectedImpact: "Higher energy levels, better focus",
                icon: "bed.double.fill",
                color: "blue"
            ))
        } else if sleepAnalysis.consistency < 0.6 {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Improve Sleep Consistency",
                description: "Maintain consistent bed and wake times",
                priority: 2,
                expectedImpact: "Better circadian rhythm alignment",
                icon: "bed.double.fill",
                color: "blue"
            ))
        }
        
        // Light exposure suggestions
        if lightExposureAnalysis.averageMorningMinutes < 20.0 {
            suggestions.append(HealthActionSuggestion(
                category: .lightExposure,
                title: "Increase Morning Light",
                description: lightExposureAnalysis.recommendations.first ?? "Get 20-30 minutes of morning light",
                priority: lightExposureAnalysis.averageMorningMinutes < 10.0 ? 1 : 2,
                expectedImpact: "Better circadian alignment, higher energy",
                icon: "sun.max.fill",
                color: "yellow"
            ))
        }
        
        // Post-meal activity suggestions
        if postMealAnalysis.dominantBehavior == .sedentary {
            suggestions.append(HealthActionSuggestion(
                category: .postMealActivity,
                title: "Add Post-Meal Movement",
                description: postMealAnalysis.recommendations.first ?? "Take a 10-minute walk after meals",
                priority: 2,
                expectedImpact: "Improved glucose metabolism",
                icon: "figure.walk",
                color: "green"
            ))
        }
        
        // Exercise suggestions
        if exerciseAnalysis.weeklyFrequency < 3 {
            suggestions.append(HealthActionSuggestion(
                category: .exercise,
                title: "Increase Exercise Frequency",
                description: exerciseAnalysis.recommendations.first ?? "Aim for 3-5 workouts per week",
                priority: exerciseAnalysis.weeklyFrequency == 0 ? 1 : 3,
                expectedImpact: "Higher energy, better metabolic health",
                icon: "figure.run",
                color: "purple"
            ))
        }
        
        // If no critical issues, add positive reinforcement
        if suggestions.isEmpty {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Keep Up the Great Work!",
                description: "Your health patterns look good. Continue maintaining these habits.",
                priority: 5,
                actionable: false,
                expectedImpact: "Sustained energy and well-being",
                icon: "star.fill",
                color: "green"
            ))
        }
        
        return suggestions
    }
    
    // MARK: - Helper Methods for Analysis
    
    /// Convert HKWorkoutActivityType to display name string
    private func getWorkoutActivityTypeName(_ activityType: HKWorkoutActivityType) -> String {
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
    
    private func calculateMAD<T: FloatingPoint>(values: [T], median: T) -> T {
        guard !values.isEmpty else {
            return T(0)
        }

        // Calculate absolute deviations from median
        let deviations = values.map { abs($0 - median) }
        let sortedDeviations = deviations.sorted()

        // MAD is the median of absolute deviations
        return calculateMedian(sortedDeviations)
    }

    // MARK: - Post-Meal Walk Analysis (Onboarding)

    /// Checks step count in the 30 minutes after each typical meal time over the past 30 days.
    /// Used during onboarding to auto-populate the "Do you walk after meals?" toggle.
    func analyzePostMealWalks30Days(
        breakfastHour: Int, lunchHour: Int, dinnerHour: Int
    ) async -> PostMealWalkAnalysis {
        let now = Date()
        guard let thirtyDaysAgo = calendar.date(byAdding: .day, value: -30, to: now) else {
            return PostMealWalkAnalysis(walkRate: 0, hasData: false)
        }

        let mealHours = [breakfastHour, lunchHour, dinnerHour]
        var walkingSlots = 0
        var totalSlots = 0

        var date = thirtyDaysAgo
        while date < now {
            for hour in mealHours {
                guard let mealTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date),
                      let windowEnd = calendar.date(byAdding: .minute, value: 30, to: mealTime),
                      windowEnd <= now
                else { continue }
                let steps = await queryStepCount(from: mealTime, to: windowEnd)
                totalSlots += 1
                if steps >= 500 { walkingSlots += 1 }  // ~5 min at 100 steps/min
            }
            date = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        }

        guard totalSlots > 0 else {
            return PostMealWalkAnalysis(walkRate: 0, hasData: false)
        }
        let walkRate = Double(walkingSlots) / Double(totalSlots)
        AppLogger.info("[PERMISSION_ANALYZER] 🚶 Post-meal walk rate: \(String(format: "%.0f", walkRate * 100))% (\(walkingSlots)/\(totalSlots))", category: .health)
        return PostMealWalkAnalysis(walkRate: walkRate, hasData: true)
    }

}

// MARK: - Data Models

struct Sleep30DayAnalysis {
    let medianHours: Double
    let averageWakeTime: Date?
    let averageBedtime: Date?
    let qualityScore: String? // "Excellent", "Good", "Fair", "Poor", "Very Poor"
    let deepSleepPercent: Double? // nil if no Apple Watch staged data
    let remSleepPercent: Double?  // nil if no Apple Watch staged data
    let sleepContinuityPercent: Double? // Fraction (0...1), nil if unavailable
    let hasData: Bool
}

struct Exercise30DayAnalysis {
    let averageWorkoutsPerWeek: Double
    let averageModerateMinutesPerWeek: Double
    let averageVigorousMinutesPerWeek: Double
    let averageWorkoutHour: Int?
    let hasData: Bool
}

struct PostMealExerciseAnalysis {
    let hasPostMealExercise: Bool
    let activeMealCount: Int
    let totalMealCount: Int
}

struct PostMealWalkAnalysis {
    let walkRate: Double   // 0.0–1.0 fraction of meal slots with ≥500 steps detected
    let hasData: Bool
    var doesWalk: Bool { walkRate >= 0.4 }  // ≥40% of meals = habitual walker
}

struct LightExposure30DayAnalysis {
    let averageMorningMinutes: Double
    let hasData: Bool
}

// MARK: - Top Insight Model
struct TopInsight: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let description: String
    let category: InsightCategory
    let priority: Int // Lower number = higher priority
    
    enum InsightCategory {
        case sleep
        case lightExposure
        case exercise
        case postMeal
        case hydration
    }
}

