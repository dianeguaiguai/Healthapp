import Foundation

// MARK: - Health Data Adapter
/// Converts manager data to hourly HealthData format for timeline visualization
/// This is a read-only adapter that doesn't modify any managers
class HealthDataAdapter {
    static let shared = HealthDataAdapter()
    
    private init() {}
    
    /// Generate HealthData from all managers for today
    /// - Parameter filterSleepForChart: If true, only shows today's sleep hours (0:00-24:00) for chart visualization.
    ///                                  If false, shows full last night sleep (e.g., 11 PM yesterday to 7 AM today) for FAB timeline.
    func generateTodayHealthData(
        recoveryTrackingService: RecoveryTrackingService? = nil,
        focusBlockManager: FocusBlockManager? = nil,
        filterSleepForChart: Bool = false
    ) -> HealthData {
        var healthData = HealthData()
        
        // Extract data from each manager
        healthData.water = extractWaterData()
        healthData.meals = extractMealData()
        healthData.coffee = extractCoffeeData()
        healthData.exercise = extractExerciseData(focusBlockManager: focusBlockManager)
        // Use filtered version for chart, full version for FAB timeline
        healthData.sleep = filterSleepForChart ? extractSleepDataForChart() : extractSleepData()
        healthData.light = extractLightData()
        healthData.recovery = extractRecoveryData(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager
        )
        healthData.focus = extractFocusBlockData(focusBlockManager: focusBlockManager)
        
        return healthData
    }
    
    // MARK: - Water Data Extraction
    
    private func extractWaterData() -> [Int] {
        let hydrationManager = HydrationManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // ✅ FIX: Always load CloudKit data first (base data from reinstall)
        let historicalManager = HistoricalHealthDataManager.shared
        // ✅ FIX: Use getActions() to access metadata
        let cloudKitActions = historicalManager.getActions(for: today)
        let waterActions = cloudKitActions.filter { $0.type == .water }
        
        // ✅ FIX: Read actual amount from metadata instead of estimating
        for action in waterActions {
            let hour = action.hour // HistoricalHealthAction uses hour, not time
            if hour >= 0 && hour < 24 {
                if let metadata = action.metadata,
                   let amountString = metadata["amount"],
                   let amount = Int(amountString) {
                    hourlyData[hour] += amount
                } else {
                    // Fallback: estimate 250ml per action (for old data without amount)
                    hourlyData[hour] += 250
                }
            }
        }
        
        // ✅ FIX: Only add manager data that doesn't already exist in CloudKit
        // Check each manager log against CloudKit actions by timestamp (within 1 minute tolerance)
        let todayLogs = hydrationManager.hydrationLogs.filter { log in
            calendar.isDate(log.timestamp, inSameDayAs: today)
        }
        
        var newManagerTotal = 0
        for log in todayLogs {
            // Check if this log already exists in CloudKit (within 1 minute tolerance)
            let logExistsInCloudKit = waterActions.contains { cloudKitAction in
                abs(cloudKitAction.timestamp.timeIntervalSince(log.timestamp)) < 60.0 // 1 minute tolerance
            }
            
            if !logExistsInCloudKit {
                // This is a new log not yet in CloudKit - add it
                let hour = calendar.component(.hour, from: log.timestamp)
                hourlyData[hour] += log.amount
                newManagerTotal += log.amount
            }
        }
        
        // Log merge result
        let cloudKitTotal = waterActions.reduce(0) { total, action in
            if let metadata = action.metadata,
               let amountString = metadata["amount"],
               let amount = Int(amountString) {
                return total + amount
            } else {
                return total + 250
            }
        }
        if cloudKitTotal > 0 || newManagerTotal > 0 {
            AppLogger.debug("[HealthDataAdapter] Merged water: \(cloudKitTotal)ml CloudKit + \(newManagerTotal)ml manager (new) = \(hourlyData.reduce(0, +))ml total", category: .energy)
        }
        
        return hourlyData
    }
    
    // MARK: - Meal Data Extraction
    
    private func extractMealData() -> [Int] {
        let mealTrackingManager = MealTrackingManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // ✅ FIX: Always load CloudKit data first (base data from reinstall)
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let mealActions = cloudKitActions.filter { $0.type == .meals }
        
        // Add CloudKit meal actions to hourly array
        for action in mealActions {
            let hour = Int(action.time)
            if hour >= 0 && hour < 24 {
                hourlyData[hour] += 1
            }
        }
        
        // ✅ FIX: Only add manager data that doesn't already exist in CloudKit
        // Check each manager meal against CloudKit actions by timestamp (within 1 minute tolerance)
        let todayMeals = mealTrackingManager.todaysMeals.filter { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: today)
        }
        
        var newManagerCount = 0
        for meal in todayMeals {
            // Check if this meal already exists in CloudKit (within 1 minute tolerance)
            let mealExistsInCloudKit = mealActions.contains { cloudKitAction in
                abs(cloudKitAction.timestamp.timeIntervalSince(meal.timestamp)) < 60.0 // 1 minute tolerance
            }
            
            if !mealExistsInCloudKit {
                // This is a new meal not yet in CloudKit - add it
                let hour = calendar.component(.hour, from: meal.timestamp)
                hourlyData[hour] += 1
                newManagerCount += 1
            }
        }
        
        // Log merge result
        let cloudKitCount = mealActions.count
        if cloudKitCount > 0 || newManagerCount > 0 {
            AppLogger.debug("[HealthDataAdapter] Merged meals: \(cloudKitCount) CloudKit + \(newManagerCount) manager (new) = \(hourlyData.reduce(0, +)) total", category: .energy)
        }
        
        return hourlyData
    }
    
    // MARK: - Coffee Data Extraction
    
    private func extractCoffeeData() -> [Int] {
        let coffeeManager = CoffeeManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // ✅ FIX: Always load CloudKit data first (base data from reinstall)
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let coffeeActions = cloudKitActions.filter { $0.type == .coffee }
        
        // Add CloudKit coffee actions to hourly array
        for action in coffeeActions {
            let hour = Int(action.time)
            if hour >= 0 && hour < 24 {
                hourlyData[hour] += 1
            }
        }
        
        // ✅ FIX: Only add manager data that doesn't already exist in CloudKit
        // Check each manager coffee log against CloudKit actions by timestamp (within 1 minute tolerance)
        let todayLogs = coffeeManager.getCoffeeLogs(for: today)
        
        var newManagerCount = 0
        for log in todayLogs {
            // Check if this coffee log already exists in CloudKit (within 1 minute tolerance)
            let logExistsInCloudKit = coffeeActions.contains { cloudKitAction in
                abs(cloudKitAction.timestamp.timeIntervalSince(log.timestamp)) < 60.0 // 1 minute tolerance
            }
            
            if !logExistsInCloudKit {
                // This is a new coffee log not yet in CloudKit - add it
                let hour = calendar.component(.hour, from: log.timestamp)
                hourlyData[hour] += 1
                newManagerCount += 1
            }
        }
        
        // Log merge result
        let cloudKitCount = coffeeActions.count
        if cloudKitCount > 0 || newManagerCount > 0 {
            AppLogger.debug("[HealthDataAdapter] Merged coffee: \(cloudKitCount) CloudKit + \(newManagerCount) manager (new) = \(hourlyData.reduce(0, +)) total", category: .energy)
        }
        
        return hourlyData
    }
    
    // MARK: - Exercise Data Extraction
    
    private func extractExerciseData(focusBlockManager: FocusBlockManager? = nil) -> [Int] {
        let healthKitManager = HealthKitManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // First, add exercise from HealthKit workouts
        let healthKitMinutes = Int(healthKitManager.todayExerciseDuration / 60)
        
        if healthKitMinutes > 0 {
            // ✅ FIX: Use actual workout start/end times instead of placeholder distribution
            // This ensures exercise appears at the correct time on the timeline
            if let workoutStart = healthKitManager.todayWorkoutStartTime,
               let workoutEnd = healthKitManager.todayWorkoutEndTime {
                
                // ✅ FIX: Validate that workout times are actually from today
                // This prevents showing yesterday's workout on today's timeline
                let isStartToday = calendar.isDate(workoutStart, inSameDayAs: today)
                let isEndToday = calendar.isDate(workoutEnd, inSameDayAs: today)
                
                if isStartToday && isEndToday {
                    // Workout times are valid - use them
                    let startHour = calendar.component(.hour, from: workoutStart)
                    let endHour = calendar.component(.hour, from: workoutEnd)
                    let durationMinutes = healthKitMinutes
                
                    // Place exercise in the correct hour(s) based on actual workout times
                    if startHour == endHour {
                        // Workout fits within a single hour
                        hourlyData[startHour] += durationMinutes
                    } else {
                        // Workout spans multiple hours - distribute proportionally
                        let totalHours = endHour > startHour ? (endHour - startHour) : (24 - startHour + endHour)
                        if totalHours > 0 {
                            let minutesPerHour = durationMinutes / totalHours
                            let remainder = durationMinutes % totalHours
                            
                            var currentHour = startHour
                            var hoursProcessed = 0
                            
                            while hoursProcessed < totalHours {
                                hourlyData[currentHour] += minutesPerHour + (hoursProcessed < remainder ? 1 : 0)
                                currentHour = (currentHour + 1) % 24
                                hoursProcessed += 1
                            }
                        }
                    }
                } else {
                    // Workout times are not from today - use placeholder distribution
                    // This can happen if loadWorkoutData() hasn't been called on day change
                    AppLogger.warning("[EXERCISE_DATA] ⚠️ Workout times are not from today (start: \(workoutStart), end: \(workoutEnd)) - using placeholder", category: .health)
                    let activeHours = Array(6..<22) // 6 AM to 10 PM
                    if !activeHours.isEmpty {
                        let minutesPerHour = healthKitMinutes / activeHours.count
                        let remainder = healthKitMinutes % activeHours.count
                        
                        for (index, hour) in activeHours.enumerated() {
                            hourlyData[hour] = minutesPerHour + (index < remainder ? 1 : 0)
                        }
                    }
                }
            } else {
                // Fallback: If workout times not available, use placeholder distribution
                // (This shouldn't happen, but keep as safety net)
                let activeHours = Array(6..<22) // 6 AM to 10 PM
                if !activeHours.isEmpty {
                    let minutesPerHour = healthKitMinutes / activeHours.count
                    let remainder = healthKitMinutes % activeHours.count
                    
                    for (index, hour) in activeHours.enumerated() {
                        hourlyData[hour] = minutesPerHour + (index < remainder ? 1 : 0)
                    }
                }
            }
        }
        
        // Add exercise from scheduled FocusBlocks (user-scheduled exercise sessions)
        // Uses actualDuration when available (for completed exercises)
        if let focusBlockManager = focusBlockManager {
            let todayExerciseBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: today) &&
                block.type == .exercise
            }
            
            for block in todayExerciseBlocks {
                let startHour = calendar.component(.hour, from: block.startTime)
                
                // Use actualDuration if available (completed early/late), otherwise use planned duration
                let durationMinutes = Int((block.actualDuration ?? block.duration) / 60)
                
                // Distribute the block's duration across the hours it spans
                // Use actualEndTime which correctly handles early completion
                let endTime = block.actualEndTime
                let endHour = calendar.component(.hour, from: endTime)
                
                if startHour == endHour {
                    // Block fits within a single hour
                    hourlyData[startHour] += durationMinutes
                } else {
                    // Block spans multiple hours - distribute proportionally
                    let totalHours = endHour > startHour ? (endHour - startHour) : (24 - startHour + endHour)
                    if totalHours > 0 {
                        let minutesPerHour = durationMinutes / totalHours
                        let remainder = durationMinutes % totalHours
                        
                        var currentHour = startHour
                        var hoursProcessed = 0
                        
                        while hoursProcessed < totalHours {
                            hourlyData[currentHour] += minutesPerHour + (hoursProcessed < remainder ? 1 : 0)
                            currentHour = (currentHour + 1) % 24
                            hoursProcessed += 1
                        }
                    }
                }
            }
        }
        
        return hourlyData
    }
    
    // MARK: - Sleep Data Extraction
    
    /// Extract full last night sleep data (for FAB timeline)
    /// Shows complete sleep session, e.g., 11 PM yesterday to 7 AM today appears as hours 23-7 on timeline
    private func extractSleepData() -> [Int] {
        let healthKitManager = HealthKitManager.shared
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // Get last night's sleep data
        guard let bedtime = healthKitManager.lastNightBedtime,
              let wakeTime = healthKitManager.todayWakeTime else {
            // ✅ FIX: If data not loaded yet (app restart scenario), try to trigger load
            // This helps ensure sleep data is available when FAB renders
            healthKitManager.loadHealthData()
            return hourlyData
        }
        
        // ✅ FIX: Validate that wake time is actually from today or yesterday (for last night's sleep)
        // This prevents showing stale sleep data from previous days
        let wakeTimeDay = calendar.startOfDay(for: wakeTime)
        let isWakeTimeToday = calendar.isDate(wakeTimeDay, inSameDayAs: today)
        let isWakeTimeYesterday = calendar.isDate(wakeTimeDay, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        
        if !isWakeTimeToday && !isWakeTimeYesterday {
            // Wake time is from more than 1 day ago - stale data, don't show
            AppLogger.warning("[SLEEP_DATA] ⚠️ Wake time is not from today or yesterday (wake: \(wakeTime)) - skipping stale data", category: .health)
            return hourlyData
        }
        
        // ✅ FIX: Check if wake time is in the future - if so, don't show ANY sleep data
        // This prevents showing predicted/scheduled sleep when the user hasn't actually slept yet
        if wakeTime > now {
            // Wake time is in the future - return empty array (no sleep data to show)
            return hourlyData
        }
        
        let bedtimeHour = calendar.component(.hour, from: bedtime)
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Calculate sleep duration in minutes
        let sleepDuration = healthKitManager.lastNightActualSleep / 60.0 // Convert to minutes
        
        // Handle sleep that spans midnight - show full sleep on timeline
        if bedtimeHour > wakeHour {
            // Sleep spans midnight (e.g., 11 PM yesterday to 7 AM today)
            // Show sleep from bedtime hour to 24, then 0 to wake hour
            let hoursBeforeMidnight = 24 - bedtimeHour
            let hoursAfterMidnight = wakeHour
            let totalHours = hoursBeforeMidnight + hoursAfterMidnight
            
            if totalHours > 0 {
                let minutesPerHour = Int(sleepDuration / Double(totalHours))
                
                // Hours before midnight (yesterday evening)
                for hour in bedtimeHour..<24 {
                    hourlyData[hour] = minutesPerHour
                }
                
                // Hours after midnight (today morning)
                for hour in 0..<wakeHour {
                    hourlyData[hour] = minutesPerHour
                }
            }
        } else {
            // Sleep within same day (unusual but possible)
            let totalHours = Double(wakeHour - bedtimeHour)
            if totalHours > 0 {
                let minutesPerHour = Int(sleepDuration / totalHours)
                for hour in bedtimeHour..<wakeHour {
                    hourlyData[hour] = minutesPerHour
                }
            }
        }
        
        return hourlyData
    }
    
    /// Extract filtered sleep data for chart visualization (only today's hours 0:00-24:00)
    /// Sleep from yesterday (before midnight) is excluded from chart
    private func extractSleepDataForChart() -> [Int] {
        let healthKitManager = HealthKitManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let now = Date()
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // Get last night's sleep data
        guard let bedtime = healthKitManager.lastNightBedtime,
              let wakeTime = healthKitManager.todayWakeTime else {
            return hourlyData
        }
        
        // ✅ FIX: Check if wake time is in the future - if so, don't show ANY sleep data
        // This prevents showing predicted/scheduled sleep when the user hasn't actually slept yet
        if wakeTime > now {
            // Wake time is in the future - return empty array (no sleep data to show)
            return hourlyData
        }

        // ✅ FIX: Reject stale wake time (mirrors extractSleepData guard)
        let wakeTimeDay = calendar.startOfDay(for: wakeTime)
        let isWakeTimeToday = calendar.isDate(wakeTimeDay, inSameDayAs: today)
        let isWakeTimeYesterday = calendar.isDate(wakeTimeDay, inSameDayAs: calendar.date(byAdding: .day, value: -1, to: today) ?? today)
        if !isWakeTimeToday && !isWakeTimeYesterday {
            return hourlyData
        }

        let bedtimeHour = calendar.component(.hour, from: bedtime)
        let wakeHour = calendar.component(.hour, from: wakeTime)

        // Check if bedtime is from yesterday (before today's midnight)
        let isBedtimeYesterday = calendar.compare(bedtime, to: today, toGranularity: .day) == .orderedAscending

        // Calculate sleep duration in minutes
        let sleepDuration = healthKitManager.lastNightActualSleep / 60.0 // Convert to minutes

        // Handle sleep that spans midnight
        if bedtimeHour > wakeHour || isBedtimeYesterday {
            // Sleep spans midnight (e.g., 11 PM yesterday to 7 AM today)
            // ✅ FIX: Cap hours-after-midnight using actual sleep duration, not raw wakeHour
            // Prevents stale/incorrect todayWakeTime from flooding the chart with sleep icons
            let minutesBeforeMidnight = max(0.0, today.timeIntervalSince(bedtime) / 60.0)
            let minutesAfterMidnight = max(0.0, sleepDuration - minutesBeforeMidnight)
            let calculatedWakeHour = Int(minutesAfterMidnight / 60.0)
            let hoursAfterMidnight = min(wakeHour, calculatedWakeHour)

            if hoursAfterMidnight > 0 {
                let minutesPerHour = Int(sleepDuration / Double(hoursAfterMidnight))
                for hour in 0..<hoursAfterMidnight {
                    hourlyData[hour] = minutesPerHour
                }
            }
        } else {
            // Sleep within same day (unusual but possible)
            let totalHours = Double(wakeHour - bedtimeHour)
            if totalHours > 0 {
                let minutesPerHour = Int(sleepDuration / totalHours)
                for hour in bedtimeHour..<wakeHour {
                    hourlyData[hour] = minutesPerHour
                }
            }
        }
        
        return hourlyData
    }
    
    // MARK: - Light Exposure Data Extraction
    
    private func extractLightData() -> [Int] {
        let insightsManager = LightExposureInsightsManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // Get today's light exposure record
        if let todaysRecord = insightsManager.todaysRecord {
            let morningMinutes = Int(todaysRecord.exposure.morningLightMinutes)
            
            // Distribute morning light exposure across optimal morning hours (6-10 AM)
            // This is an estimate - actual hourly data would require more detailed tracking
            let morningHours = Array(6..<10) // 6 AM to 10 AM
            if !morningHours.isEmpty && morningMinutes > 0 {
                let minutesPerHour = morningMinutes / morningHours.count
                let remainder = morningMinutes % morningHours.count
                
                for (index, hour) in morningHours.enumerated() {
                    hourlyData[hour] = minutesPerHour + (index < remainder ? 1 : 0)
                }
            }
        }
        
        return hourlyData
    }
    
    // MARK: - Recovery Data Extraction
    
    private func extractRecoveryData(
        recoveryTrackingService: RecoveryTrackingService? = nil,
        focusBlockManager: FocusBlockManager? = nil
    ) -> [Int] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var hourlyData = Array(repeating: 0, count: 24)
        
        // ✅ FIX: Always load CloudKit data first (base data from reinstall)
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let recoveryActions = cloudKitActions.filter { $0.type == .recovery }
        
        // Add CloudKit recovery actions to hourly array
        for action in recoveryActions {
            let hour = Int(action.time)
            if hour >= 0 && hour < 24 {
                hourlyData[hour] += 1
            }
        }
        
        // ✅ FIX: Only add manager data that doesn't already exist in CloudKit
        // Get today's recovery sessions from RecoveryTrackingService
        if let recoveryService = recoveryTrackingService {
            let todaySessions = recoveryService.recoveryHistory.filter { session in
                // ✅ FIX: Check both suggestedAt and actualStartTime for today
                let sessionDate = session.actualStartTime ?? session.suggestedAt
                return calendar.isDate(sessionDate, inSameDayAs: today) &&
                       (session.userResponse == .started || session.userResponse == .completed)
            }
            
            // Count recovery sessions per hour (only if not already in CloudKit)
            for session in todaySessions {
                let timestamp = session.actualStartTime ?? session.suggestedAt
                
                // Check if this session already exists in CloudKit (within 1 minute tolerance)
                let sessionExistsInCloudKit = recoveryActions.contains { cloudKitAction in
                    abs(cloudKitAction.timestamp.timeIntervalSince(timestamp)) < 60.0 // 1 minute tolerance
                }
                
                if !sessionExistsInCloudKit {
                    // This is a new session not yet in CloudKit - add it
                    let hour = calendar.component(.hour, from: timestamp)
                    hourlyData[hour] += 1
                }
            }
        }
        
        // Add recovery sessions from scheduled FocusBlocks (user-scheduled recovery sessions)
        // Uses actualDuration when available (for completed recovery sessions)
        if let focusBlockManager = focusBlockManager {
            let todayRecoveryBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: today) &&
                block.type == .recovery
            }
            
            // Count recovery FocusBlocks per hour (only if not already in CloudKit)
            for block in todayRecoveryBlocks {
                // Check if this block already exists in CloudKit (within 1 minute tolerance)
                let blockExistsInCloudKit = recoveryActions.contains { cloudKitAction in
                    abs(cloudKitAction.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
                }
                
                if !blockExistsInCloudKit {
                    // This is a new block not yet in CloudKit - add it
                    let startHour = calendar.component(.hour, from: block.startTime)
                    
                    // Use actualEndTime which correctly handles early completion
                    let endTime = block.actualEndTime
                    let endHour = calendar.component(.hour, from: endTime)
                    
                    // Mark all hours covered by the recovery session
                    if startHour == endHour {
                        hourlyData[startHour] += 1
                    } else {
                        // Recovery spans multiple hours - mark each hour
                        var currentHour = startHour
                        let totalHours = endHour > startHour ? (endHour - startHour + 1) : (24 - startHour + endHour + 1)
                        var hoursProcessed = 0
                        
                        while hoursProcessed < totalHours {
                            hourlyData[currentHour] += 1
                            currentHour = (currentHour + 1) % 24
                            hoursProcessed += 1
                        }
                    }
                }
            }
        }
        
        // Log merge result
        let cloudKitCount = recoveryActions.count
        let managerCount = hourlyData.reduce(0, +) - cloudKitCount
        if cloudKitCount > 0 || managerCount > 0 {
            AppLogger.debug("[HealthDataAdapter] Merged recovery: \(cloudKitCount) CloudKit + \(managerCount) manager (new) = \(hourlyData.reduce(0, +)) total", category: .energy)
        }
        
        return hourlyData
    }
    
    // MARK: - Focus Block Data Extraction
    
    private func extractFocusBlockData(focusBlockManager: FocusBlockManager?) -> [Int] {
        var hourlyData = Array(repeating: 0, count: 24)
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // ✅ FIX: Always load CloudKit data first (base data from reinstall)
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let focusActions = cloudKitActions.filter { $0.type == .focus }
        
        // Add CloudKit focus actions to hourly array
        for action in focusActions {
            let hour = Int(action.time)
            if hour >= 0 && hour < 24 {
                hourlyData[hour] += 1
            }
        }
        
        // ✅ FIX: Only add manager data that doesn't already exist in CloudKit
        if let manager = focusBlockManager {
            // Get today's focus blocks (excluding exercise and recovery, which are tracked separately)
            let todayBlocks = manager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: today) &&
                block.type != .exercise && // Exercise is tracked separately
                block.type != .recovery    // Recovery is tracked separately
            }
            
            // Count focus blocks per hour (only if not already in CloudKit)
            for block in todayBlocks {
                // Check if this block already exists in CloudKit (within 1 minute tolerance)
                let blockExistsInCloudKit = focusActions.contains { cloudKitAction in
                    abs(cloudKitAction.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
                }
                
                if !blockExistsInCloudKit {
                    // This is a new block not yet in CloudKit - add it
                    let hour = calendar.component(.hour, from: block.startTime)
                    if hour >= 0 && hour < 24 {
                        hourlyData[hour] += 1
                    }
                }
            }
        }
        
        // Log merge result
        let cloudKitCount = focusActions.count
        let managerCount = hourlyData.reduce(0, +) - cloudKitCount
        if cloudKitCount > 0 || managerCount > 0 {
            AppLogger.debug("[HealthDataAdapter] Merged focus: \(cloudKitCount) CloudKit + \(managerCount) manager (new) = \(hourlyData.reduce(0, +)) total", category: .energy)
        }
        
        return hourlyData
    }
}

