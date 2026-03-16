import Foundation
import SwiftUI

// MARK: - Solo Mode Data Service
/// Aggregates weekly and monthly data from various managers for Solo mode insights
class SoloModeDataService {
    static let shared = SoloModeDataService()
    
    private let calendar = Calendar.current
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter
    }()
    
    private let dayNameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter
    }()
    
    private let emojiFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "d"
        return formatter
    }()
    
    private init() {}
    
    // MARK: - Week Data
    
    /// Get week data starting from the specified date
    /// - Parameter includeAllDays: If true, includes all days in the week even if they have no data (for monthly view)
    func getWeekData(startDate: Date, includeAllDays: Bool = false) async -> WeekData {
        let endDate = calendar.date(byAdding: .day, value: 6, to: startDate) ?? startDate
        
        var days: [DayData] = []
        
        let today = calendar.startOfDay(for: Date())
        
        for dayOffset in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: dayOffset, to: startDate) else { continue }
            let dayStart = calendar.startOfDay(for: date)
            
            // ✅ FIX: Don't include future dates (after today)
            if dayStart > today {
                continue // Skip future dates
            }
            
            // ✅ FIX: Always process days (even if no local data) to check CloudKit
            // CloudKit sync happens in background, so we should still try to load data
            // This ensures we show all historical data from iCloud, not just local data
            let dayData = await getDayData(for: dayStart)
            
            // ✅ FIX: Only show days with actual stored scores in iCloud, not recalculated fallback values
            let hasStoredScores = !HistoricalEnergyScoreManager.shared.getScores(for: dayStart).isEmpty
            
            // ✅ FIX: For monthly view, include ALL days (even without data) so calendar shows complete month
            // For weekly view, only include days with real data or today
            if includeAllDays {
                // For monthly view: only include if it has stored scores (not recalculated fallback)
                if hasStoredScores {
                    days.append(dayData)
                } else {
                    let dateFormatter = DateFormatter()
                    dateFormatter.dateFormat = "yyyy-MM-dd"
                    dateFormatter.timeZone = TimeZone.current
                    let dateKey = dateFormatter.string(from: dayStart)
                    AppLogger.debug("⚠️ [WEEKLY] Filtering out \(dateKey) from monthly view - no stored scores in iCloud", category: .energy)
                }
            } else {
                // For weekly view: only include if it has stored scores AND (real data or today)
                let hasRealEnergyData = dayData.energyData.contains { $0.energy != 50.0 } || !dayData.actions.isEmpty
                let isToday = calendar.isDate(dayStart, inSameDayAs: today)
                
                if hasStoredScores && (hasRealEnergyData || isToday) {
                    days.append(dayData)
                } else if !hasStoredScores {
                    let dateFormatter = DateFormatter()
                    dateFormatter.dateFormat = "yyyy-MM-dd"
                    dateFormatter.timeZone = TimeZone.current
                    let dateKey = dateFormatter.string(from: dayStart)
                    AppLogger.debug("⚠️ [WEEKLY] Filtering out \(dateKey) from weekly view - no stored scores in iCloud", category: .energy)
                }
            }
        }
        
        // If no days have data, still return at least today's data
        if days.isEmpty && !includeAllDays {
            let today = calendar.startOfDay(for: Date())
            if today >= startDate && today <= endDate {
                let todayData = await getDayData(for: today)
                days.append(todayData)
            }
        }
        
        let weekAverage = calculateWeekAverage(days: days)
        let bestDay = calculateBestDay(days: days)
        let totalWaterIntake = days.map { $0.waterCount }.reduce(0, +)
        let activeDays = days.filter { $0.workoutCount > 0 }.count
        
        return WeekData(
            startDate: startDate,
            endDate: endDate,
            days: days,
            weekAverage: weekAverage,
            bestDay: bestDay,
            totalWaterIntake: totalWaterIntake,
            activeDays: activeDays
        )
    }
    
    // MARK: - Day Data
    
    /// Get data for a specific day
    func getDayData(for date: Date) async -> DayData {
        // Get energy data
        let energyData = await getEnergyData(for: date)
        
        // Get health actions
        let actions = await getHealthActions(for: date)
        
        // Calculate metrics - prioritize CloudKit actions for historical data consistency
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let isToday = calendar.isDate(date, inSameDayAs: Date())

        // Water: Calculate from merged actions (already deduplicated)
        let waterCount: Int
        if !isToday && !actions.isEmpty {
            // ✅ FIX: For historical dates, read actual amount from CloudKit metadata
            // Get HistoricalHealthAction to access metadata
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: dayStart)
            let waterActions = cloudKitActions.filter { $0.type == .water }
            
            var totalWater = 0
            for action in waterActions {
                if let metadata = action.metadata,
                   let amountString = metadata["amount"],
                   let amount = Int(amountString) {
                    totalWater += amount
                } else {
                    // Fallback: estimate 250ml per action (for old data without amount)
                    totalWater += 250
                }
            }
            waterCount = totalWater
            AppLogger.debug("🔍 [SoloModeDataService] Using CloudKit water actions (\(waterActions.count)) = \(waterCount)ml", category: .energy)
        } else {
            // ✅ FIX: For today, use merged actions as base, then add only new manager data
            // Get HistoricalHealthAction to access metadata
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: dayStart)
            let cloudKitWaterActions = cloudKitActions.filter { $0.type == .water }
            
            // ✅ FIX: Read actual amount from CloudKit metadata
            var cloudKitWater = 0
            for action in cloudKitWaterActions {
                if let metadata = action.metadata,
                   let amountString = metadata["amount"],
                   let amount = Int(amountString) {
                    cloudKitWater += amount
                } else {
                    // Fallback: estimate 250ml per action (for old data without amount)
                    cloudKitWater += 250
                }
            }
            
            // Check manager for logs that don't exist in CloudKit actions (timestamp matching)
            let hydrationLogs = HydrationManager.shared.hydrationLogs.filter { log in
                log.timestamp >= dayStart && log.timestamp < dayEnd
            }
            
            var newManagerWater = 0
            for log in hydrationLogs {
                // Check if this log already exists in CloudKit actions (within 1 minute tolerance)
                let logExistsInCloudKit = cloudKitWaterActions.contains { cloudKitAction in
                    abs(cloudKitAction.timestamp.timeIntervalSince(log.timestamp)) < 60.0 // 1 minute tolerance
                }
                
                if !logExistsInCloudKit {
                    // This is a new log not yet in CloudKit - add its actual amount
                    newManagerWater += log.amount
                }
            }
            
            waterCount = cloudKitWater + newManagerWater
            AppLogger.debug("🔍 [SoloModeDataService] Merged water for today: \(cloudKitWater)ml CloudKit + \(newManagerWater)ml manager (new) = \(waterCount)ml total", category: .energy)
        }

        // Meals: Calculate from merged actions (already deduplicated)
        let mealCount: Int
        if !isToday && !actions.isEmpty {
            // For historical dates with CloudKit actions, use action count directly
            mealCount = actions.filter { $0.type == .meals }.count
            AppLogger.debug("🔍 [SoloModeDataService] Using CloudKit meal actions = \(mealCount)", category: .energy)
        } else {
            // ✅ FIX: For today, use merged actions as base, then add only new manager data
            // The actions array already contains CloudKit + manager data with hour-level deduplication
            // But we need to check timestamp-level to avoid double-counting
            let mealActions = actions.filter { $0.type == .meals }
            let cloudKitMeals = mealActions.count
            
            // Check manager for meals that don't exist in CloudKit actions (timestamp matching)
            do {
                let meals = try await MealDataService.shared.getMeals(for: date)
                var newManagerMeals = 0
                for meal in meals {
                    // Check if this meal already exists in CloudKit actions (within 1 minute tolerance)
                    let mealExistsInCloudKit = mealActions.contains { action in
                        abs(action.timestamp.timeIntervalSince(meal.timestamp)) < 60.0 // 1 minute tolerance
                    }
                    
                    if !mealExistsInCloudKit {
                        // This is a new meal not yet in CloudKit
                        newManagerMeals += 1
                    }
                }
                
                mealCount = cloudKitMeals + newManagerMeals
                AppLogger.debug("🔍 [SoloModeDataService] Merged meals for today: \(cloudKitMeals) CloudKit + \(newManagerMeals) manager (new) = \(mealCount) total", category: .energy)
            } catch {
                mealCount = cloudKitMeals
                AppLogger.debug("🔍 [SoloModeDataService] MealDataService failed, using CloudKit only = \(mealCount)", category: .energy)
            }
        }

        // Exercise: Use CloudKit actions if available, fallback to ExerciseTrackingManager for today
        let workoutCount: Int
        if !isToday && !actions.isEmpty {
            // For historical dates with CloudKit actions, use action count directly
            workoutCount = actions.filter { $0.type == .exercise }.count
            AppLogger.debug("🔍 [SoloModeDataService] Using CloudKit exercise actions = \(workoutCount)", category: .energy)
        } else {
            // For today or when no actions available, use ExerciseTrackingManager
            let exerciseSessions = ExerciseTrackingManager.shared.exerciseSessions.filter { session in
                session.startDate >= dayStart && session.startDate < dayEnd
            }
            workoutCount = exerciseSessions.count
            AppLogger.debug("🔍 [SoloModeDataService] Using ExerciseTrackingManager = \(workoutCount)", category: .energy)
        }
        
        // Calculate avgEnergy using weightedEnergyEfficiency (AUC for active hours)
        let avgEnergy = energyData.isEmpty ? 0.0 : {
            let activeHours = Array(6..<22) // 6 AM to 10 PM
            let activeEnergies = energyData.filter { activeHours.contains($0.hour) }.map { $0.energy }
            if !activeEnergies.isEmpty {
                let activeTotal = activeEnergies.reduce(0, +)
                let maxPossibleActiveCapacity = 100.0 * Double(activeHours.count)
                return (activeTotal / maxPossibleActiveCapacity) * 100.0
            }
            return 0.0
        }()
        
        let totalActions = actions.count
        
        // Format day name
        let dayName = dayNameFormatter.string(from: date)
        let emoji = getDayEmoji(for: date)
        
        return DayData(
            date: date,
            day: dayName,
            emoji: emoji,
            energyData: energyData,
            actions: actions,
            avgEnergy: avgEnergy,
            totalActions: totalActions,
            waterCount: waterCount,
            mealCount: mealCount,
            workoutCount: workoutCount
        )
    }
    
    // MARK: - Energy Data
    
    /// Get energy data for a specific date (24 hours)
    /// Converts energy scores (0-6) to percentages (0-100%) to match EnergyEvolutionChart
    /// For today, includes future predictions with dotted line styling
    /// ✅ FIX: Uses same fallback logic as EnergyEvolutionChart for consistency
    private func getEnergyData(for date: Date) async -> [EnergyPoint] {
        var energyPoints: [EnergyPoint] = []
        
        // ✅ FIX: Normalize date to start of day for consistent date matching
        let normalizedDate = calendar.startOfDay(for: date)
        
        // Helper to convert energy score (0-6) to percentage (0-100%)
        // Uses the same linear conversion as EnergyEvolutionChart
        func scoreToPercentage(_ score: Double) -> Double {
            return (score / 6.0) * 100.0
        }
        
        let today = calendar.startOfDay(for: Date())
        let isToday = calendar.isDate(normalizedDate, inSameDayAs: today)
        let isFuture = normalizedDate > today
        let currentHour = calendar.component(.hour, from: Date())
        
        // ✅ FIX: For future dates, return empty array (no data to show)
        if isFuture {
            return []
        }
        
        if isToday {
            // For today, get historical, current, and predicted scores (like EnergyEvolutionChart)
            let historicalScores = HistoricalEnergyScoreManager.shared.getScores(for: normalizedDate)
            let energyScoringEngine = await MainActor.run {
                EnergyScoringEngineManager.shared.getSharedEngine(
                    energyProfileManager: EnergyDataManager.shared,
                    healthKitManager: HealthKitManager.shared
                )
            }
            let energyService = await MainActor.run {
                PerformanceOptimizedUnifiedEnergyService.shared
            }
            
            for hour in 0..<24 {
                let energyScore: Double
                let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: normalizedDate) ?? normalizedDate
                
                if hour < currentHour {
                    // Historical (past hours today)
                    if let historical = historicalScores.first(where: { $0.hour == hour }) {
                        energyScore = historical.energyScore
                    } else {
                        // ✅ FIX: Only recalculate if we have real data, don't use fallback for today's past hours
                        // This ensures today shows actual data, not generic fallback
                        energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                    }
                } else if hour == currentHour {
                    // Current
                    energyScore = await energyService.getEnergyScore(for: hour, energyDisplayMode: true)
                } else {
                    // Predicted (future hours today) - only show for today, not future days
                    let currentMitochondrialScore = energyScoringEngine.getUserEnergyScore(for: currentHour)
                    // Use future hour calculation (pass nil with explicit type for generic parameter)
                    energyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                        hour: hour,
                        currentMitochondrialScore: currentMitochondrialScore,
                        currentPillarBreakdown: nil as PillarBreakdown?
                    )
                }
                
                let percentage = scoreToPercentage(energyScore)
                energyPoints.append(EnergyPoint(hour: hour, energy: percentage, timestamp: hourDate))
            }
        } else {
            // ✅ FIX: For historical dates (past dates only), use SAME logic as EnergyEvolutionChart
            // This ensures consistency: use stored scores when available, recalculate missing hours
            let historicalScores = HistoricalEnergyScoreManager.shared.getScores(for: normalizedDate)
            
            // ✅ DEBUG: Log if scores are found with consistent timezone
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy-MM-dd"
            dateFormatter.timeZone = TimeZone.current // Match the dateKey generation in HistoricalEnergyScore
            let dateKey = dateFormatter.string(from: normalizedDate)
            
            // ✅ FIX: Reduced logging for performance - only log when scores are found or in debug mode
            #if DEBUG
            if historicalScores.isEmpty {
                AppLogger.debug("🔍 [MONTHLY] No scores for \(dateKey)", category: .energy)
            } else {
                AppLogger.debug("🔍 [MONTHLY] Found \(historicalScores.count) scores for \(dateKey)", category: .energy)
            }
            #endif
            
            // Get energy scoring engine for fallback recalculation
            let energyScoringEngine = await MainActor.run {
                EnergyScoringEngineManager.shared.getSharedEngine(
                    energyProfileManager: EnergyDataManager.shared,
                    healthKitManager: HealthKitManager.shared
                )
            }
            
            // ✅ FIX: Always generate 24 hours of data (like EnergyEvolutionChart does)
            // Use stored scores when available, recalculate missing hours with historical context
            var storedCount = 0
            var recalculatedCount = 0
            for hour in 0..<24 {
                let energyScore: Double
                let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: normalizedDate) ?? normalizedDate
                
                // Try to use stored score first (same validation as EnergyEvolutionChart)
                if let storedScore = historicalScores.first(where: { 
                    $0.hour == hour && Calendar.current.isDate($0.date, inSameDayAs: normalizedDate)
                }) {
                    energyScore = storedScore.energyScore
                    storedCount += 1
                    AppLogger.debug("🔍 [SoloModeDataService] Using stored score for hour \(hour): \(String(format: "%.2f", energyScore))", category: .energy)
                } else {
                    // ✅ FIX: Recalculate missing hours using historical context (same as EnergyEvolutionChart)
                    // getUserEnergyScore detects past hours and uses historical calculation mode
                    energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                    recalculatedCount += 1
                    AppLogger.debug("🔍 [SoloModeDataService] Recalculating score for hour \(hour): \(String(format: "%.2f", energyScore)) (no stored score found)", category: .energy)
                }
                
                let percentage = scoreToPercentage(energyScore)
                energyPoints.append(EnergyPoint(hour: hour, energy: percentage, timestamp: hourDate))
            }
            
            AppLogger.debug("🔍 [SoloModeDataService] Energy data for \(dateKey): \(storedCount) stored, \(recalculatedCount) recalculated", category: .energy)
        }
        
        return energyPoints
    }
    
    // MARK: - Health Actions
    
    /// Get health actions for a specific date
    /// Uses the same data source and logic as EnergyEvolutionChart
    /// For historical dates, tries to get from storage first, then reconstructs if needed
    /// ✅ FIX: For today, also check CloudKit first to preserve water, recovery, focus blocks
    private func getHealthActions(for date: Date) async -> [HealthAction] {
        let dayStart = calendar.startOfDay(for: date)
        let isToday = calendar.isDate(date, inSameDayAs: Date())
        AppLogger.debug("🟠 [LOGBOOK_DEBUG] getHealthActions called isToday=\(isToday)", category: .energy)

        // Create date key for debug logging
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        dateFormatter.timeZone = TimeZone.current
        let dateKey = dateFormatter.string(from: dayStart)

        // ✅ FIX: Check CloudKit stored actions for BOTH today and historical dates
        // This ensures we preserve water, recovery, focus blocks that were stored in CloudKit
        let storedActions = HistoricalHealthDataManager.shared.getHealthActions(for: date)
        
        if !storedActions.isEmpty {
            // ✅ Enhanced debug logging to track action diversity
            let actionTypes = Set(storedActions.map { $0.type.rawValue }).sorted()
            let typeCounts = Dictionary(grouping: storedActions, by: { $0.type.rawValue }).mapValues { $0.count }
            AppLogger.debug("🔍 [SoloModeDataService] Found \(storedActions.count) stored CloudKit actions for \(dateKey) (isToday: \(isToday))", category: .energy)
            AppLogger.debug("🔍 [SoloModeDataService] - Types: \(actionTypes.joined(separator: ", "))", category: .energy)
            AppLogger.debug("🔍 [SoloModeDataService] - Counts: \(typeCounts)", category: .energy)

            // ✅ Check for missing common action types
            let expectedTypes: Set<String> = ["water", "meals", "coffee", "sleep"]
            let missingTypes = expectedTypes.subtracting(Set(actionTypes))
            if !missingTypes.isEmpty {
                AppLogger.warning("🔍 [SoloModeDataService] Missing expected action types for \(dateKey): \(missingTypes.sorted())", category: .energy)
            }

            if isToday {
                // ✅ FIX: For today, merge CloudKit data with manager data
                // This preserves CloudKit data (water, recovery, focus) while allowing new entries from managers
                AppLogger.debug("🔍 [SoloModeDataService] Today has CloudKit data - merging with manager data", category: .energy)
                let mergedActions = await mergeCloudKitWithManagerActions(cloudKitActions: storedActions, for: date)
                AppLogger.debug("🟠 [LOGBOOK_DEBUG] getHealthActions returning \(mergedActions.count) merged actions for today", category: .energy)
                return mergedActions.sorted { $0.time < $1.time }
            } else {
                // Historical: use CloudKit data directly
                AppLogger.debug("🔍 [SoloModeDataService] Using stored CloudKit actions (complete set)", category: .energy)
                AppLogger.debug("🟠 [LOGBOOK_DEBUG] getHealthActions returning \(storedActions.count) stored actions for historical date", category: .energy)
                return storedActions.sorted { $0.time < $1.time }
            }
        } else {
            AppLogger.debug("🔍 [SoloModeDataService] No stored CloudKit actions found for \(dateKey), will use managers", category: .energy)
        }
        
        var actions: [HealthAction] = []
        
        // Use HealthDataAdapter to get all health data (matching EnergyEvolutionChart)
        let healthData: HealthData
        if isToday {
            // For today, use HealthDataAdapter with focus and recovery managers
            // Create new instances (they're not singletons)
            let recoveryTrackingService = RecoveryTrackingService()
            let focusBlockManager = FocusBlockManager()
            healthData = HealthDataAdapter.shared.generateTodayHealthData(
                recoveryTrackingService: recoveryTrackingService,
                focusBlockManager: focusBlockManager,
                filterSleepForChart: true
            )
        } else {
            // For historical dates, reconstruct from managers
            healthData = await generateHistoricalHealthData(for: date)
        }
        
        // Convert hourly arrays to HealthAction objects (matching EnergyEvolutionChart logic)
        for hour in 0..<24 {
            // Water
            if healthData.water[hour] > 0 {
                actions.append(HealthAction(type: .water, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Meals - use meal quality emoji (matching EnergyEvolutionChart)
            if healthData.meals[hour] > 0 {
                let mealEmoji = getMealEmojiForHour(hour: hour, date: date)
                actions.append(HealthAction(type: .meals, time: Double(hour) + 0.5, icon: mealEmoji, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Coffee
            if healthData.coffee[hour] > 0 {
                actions.append(HealthAction(type: .coffee, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Exercise - only at start hour (matching EnergyEvolutionChart logic)
            if shouldShowExerciseAtHour(hour: hour, date: date, healthData: healthData) {
                actions.append(HealthAction(type: .exercise, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Sleep
            if healthData.sleep[hour] > 0 {
                actions.append(HealthAction(type: .sleep, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Light - only at start hour (matching EnergyEvolutionChart logic)
            if shouldShowLightAtHour(hour: hour, date: date, healthData: healthData) {
                actions.append(HealthAction(type: .light, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Recovery - only at first hour (matching EnergyEvolutionChart logic)
            if shouldShowRecoveryAtHour(hour: hour, date: date, healthData: healthData) {
                actions.append(HealthAction(type: .recovery, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            
            // Focus
            if healthData.focus[hour] > 0 {
                actions.append(HealthAction(type: .focus, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
        }
        
        // Store actions for historical dates (so we can retrieve them later)
        // ✅ FIX: Ensure precise time storage to prevent icon misalignment
        if !isToday && !actions.isEmpty {
            let historicalActions = actions.map { action in
                // ✅ FIX: Use precise time calculation to avoid rounding errors
                // action.time is in hours (e.g., 8.5 = 8 hours 30 minutes)
                let totalMinutes = action.time * 60.0
                let hour = Int(totalMinutes) / 60
                let minute = Int(totalMinutes) % 60
                
                return HistoricalHealthAction(
                    date: dayStart,
                    hour: hour,
                    minute: minute,
                    type: action.type,
                    icon: action.icon,
                    timestamp: action.timestamp
                )
            }
            HistoricalHealthDataManager.shared.storeActions(historicalActions, for: date)
        }
        
        return actions.sorted { $0.time < $1.time }
    }
    
    /// Merge CloudKit actions with manager actions for today
    /// Preserves CloudKit data (water, recovery, focus) while allowing new entries from managers
    private func mergeCloudKitWithManagerActions(cloudKitActions: [HealthAction], for date: Date) async -> [HealthAction] {
        let dayStart = calendar.startOfDay(for: date)
        
        // Get actions from managers (current state)
        var managerActions: [HealthAction] = []
        
        // Use HealthDataAdapter to get all health data
        let recoveryTrackingService = RecoveryTrackingService()
        let focusBlockManager = FocusBlockManager()
        let healthData = HealthDataAdapter.shared.generateTodayHealthData(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager,
            filterSleepForChart: true
        )
        
        // Convert hourly arrays to HealthAction objects
        for hour in 0..<24 {
            if healthData.water[hour] > 0 {
                managerActions.append(HealthAction(type: .water, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if healthData.meals[hour] > 0 {
                let mealEmoji = getMealEmojiForHour(hour: hour, date: date)
                managerActions.append(HealthAction(type: .meals, time: Double(hour) + 0.5, icon: mealEmoji, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if healthData.coffee[hour] > 0 {
                managerActions.append(HealthAction(type: .coffee, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if shouldShowExerciseAtHour(hour: hour, date: date, healthData: healthData) {
                managerActions.append(HealthAction(type: .exercise, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if healthData.sleep[hour] > 0 {
                managerActions.append(HealthAction(type: .sleep, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if shouldShowLightAtHour(hour: hour, date: date, healthData: healthData) {
                managerActions.append(HealthAction(type: .light, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if shouldShowRecoveryAtHour(hour: hour, date: date, healthData: healthData) {
                managerActions.append(HealthAction(type: .recovery, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
            if healthData.focus[hour] > 0 {
                managerActions.append(HealthAction(type: .focus, time: Double(hour) + 0.5, timestamp: calendar.date(bySettingHour: hour, minute: 30, second: 0, of: dayStart) ?? dayStart))
            }
        }
        
        // Merge strategy:
        // 1. Start with CloudKit actions (preserves water, recovery, focus blocks)
        // 2. For types that managers have but CloudKit doesn't, add from managers
        // 3. For types that exist in both, prefer CloudKit (it's the source of truth)
        var mergedActions: [HealthAction] = []
        
        // Build index of CloudKit actions by type and hour for quick lookup
        var cloudKitActionSet: Set<String> = []
        for action in cloudKitActions {
            let hour = Int(action.time)
            let key = "\(action.type.rawValue)_\(hour)"
            cloudKitActionSet.insert(key)
        }
        
        // Add all CloudKit actions first (preserves water, recovery, focus blocks)
        mergedActions.append(contentsOf: cloudKitActions)
        
        // Add manager actions that don't conflict with CloudKit
        // Only add if CloudKit doesn't have this type at this hour
        for managerAction in managerActions {
            let hour = Int(managerAction.time)
            let key = "\(managerAction.type.rawValue)_\(hour)"
            
            // Check if CloudKit already has this type at this hour
            if !cloudKitActionSet.contains(key) {
                // CloudKit doesn't have this - add from managers (new entries)
                mergedActions.append(managerAction)
                AppLogger.debug("🔍 [SoloModeDataService] Added new manager action: \(managerAction.type.rawValue) at hour \(hour)", category: .energy)
            } else {
                AppLogger.debug("🔍 [SoloModeDataService] Skipped manager action (CloudKit has it): \(managerAction.type.rawValue) at hour \(hour)", category: .energy)
            }
        }
        
        let cloudKitTypes = Set(cloudKitActions.map { $0.type.rawValue })
        let managerTypes = Set(managerActions.map { $0.type.rawValue })
        let mergedTypes = Set(mergedActions.map { $0.type.rawValue })
        
        AppLogger.info("🔍 [SoloModeDataService] Merged actions: \(cloudKitActions.count) CloudKit + \(managerActions.count) managers = \(mergedActions.count) total", category: .energy)
        AppLogger.debug("🔍 [SoloModeDataService] CloudKit types: \(cloudKitTypes.sorted().joined(separator: ", "))", category: .energy)
        AppLogger.debug("🔍 [SoloModeDataService] Manager types: \(managerTypes.sorted().joined(separator: ", "))", category: .energy)
        AppLogger.debug("🔍 [SoloModeDataService] Final merged types: \(mergedTypes.sorted().joined(separator: ", "))", category: .energy)
        
        return mergedActions
    }
    
    // MARK: - Helper Methods for Health Actions
    
    /// Generate historical health data for a specific date
    private func generateHistoricalHealthData(for date: Date) async -> HealthData {
        var healthData = HealthData()
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        
        // Water from HydrationManager
        let hydrationLogs = HydrationManager.shared.hydrationLogs.filter { log in
            log.timestamp >= dayStart && log.timestamp < dayEnd
        }
        for log in hydrationLogs {
            let hour = calendar.component(.hour, from: log.timestamp)
            if hour >= 0 && hour < 24 {
                healthData.water[hour] += Int(log.amount)
            }
        }
        
        // Meals from MealDataService
        do {
            let meals = try await MealDataService.shared.getMeals(for: date)
            for meal in meals {
                let hour = calendar.component(.hour, from: meal.timestamp)
                if hour >= 0 && hour < 24 {
                    healthData.meals[hour] += 1
                }
            }
        } catch {
            // Handle error silently
        }
        
        // Coffee from CoffeeManager
        let coffeeLogs = CoffeeManager.shared.coffeeLogs.filter { log in
            log.timestamp >= dayStart && log.timestamp < dayEnd
        }
        for log in coffeeLogs {
            let hour = calendar.component(.hour, from: log.timestamp)
            if hour >= 0 && hour < 24 {
                healthData.coffee[hour] += 1
            }
        }
        
        // Exercise from ExerciseTrackingManager
        let exerciseSessions = ExerciseTrackingManager.shared.exerciseSessions.filter { session in
            session.startDate >= dayStart && session.startDate < dayEnd
        }
        for session in exerciseSessions {
            let startHour = calendar.component(.hour, from: session.startDate)
            let durationMinutes = Int(session.duration / 60)
            if startHour >= 0 && startHour < 24 {
                healthData.exercise[startHour] += durationMinutes
            }
        }
        
        // Recovery from RecoveryTrackingService
        let recoveryTrackingService = RecoveryTrackingService()
        let recoverySessions = recoveryTrackingService.recoveryHistory.filter { session in
            guard let startTime = session.actualStartTime ?? session.respondedAt else { return false }
            return startTime >= dayStart && startTime < dayEnd && 
                   (session.userResponse == .started || session.userResponse == .completed)
        }
        for session in recoverySessions {
            if let startTime = session.actualStartTime ?? session.respondedAt {
                let hour = calendar.component(.hour, from: startTime)
                if hour >= 0 && hour < 24 {
                    healthData.recovery[hour] += 1
                }
            }
        }
        
        // Focus blocks from FocusBlockManager
        let focusBlockManager = FocusBlockManager()
        let focusBlocks = focusBlockManager.focusBlocks.filter { block in
            let blockStart = calendar.startOfDay(for: block.startTime)
            return calendar.isDate(blockStart, inSameDayAs: dayStart) && block.type != .recovery && block.type != .exercise
        }
        for block in focusBlocks {
            let startHour = calendar.component(.hour, from: block.startTime)
            if startHour >= 0 && startHour < 24 {
                healthData.focus[startHour] += 1
            }
        }
        
        // Sleep from HealthKitManager (priority) or ManualSleepManager (fallback)
        let healthKitManager = HealthKitManager.shared
        var sleepFound = false
        
        // Try HealthKit first (from dailySleepData for past 7 days)
        if let sleepRecord = healthKitManager.dailySleepData.first(where: { record in
            calendar.isDate(record.date, inSameDayAs: dayStart)
        }) {
            // Use HealthKit sleep data
            if let bedtime = sleepRecord.bedtime, let wakeTime = sleepRecord.wakeTime {
                let bedtimeHour = calendar.component(.hour, from: bedtime)
                let wakeHour = calendar.component(.hour, from: wakeTime)
                let sleepDuration = sleepRecord.duration / 60.0 // Convert to minutes
                
                // Distribute sleep across hours (same logic as HealthDataAdapter)
                if bedtimeHour > wakeHour {
                    // Sleep spans midnight
                    let hoursBeforeMidnight = 24 - bedtimeHour
                    let hoursAfterMidnight = wakeHour
                    let totalHours = Double(hoursBeforeMidnight + hoursAfterMidnight)
                    
                    if totalHours > 0 {
                        let minutesPerHour = Int(sleepDuration / totalHours)
                        // Hours before midnight
                        for hour in bedtimeHour..<24 {
                            healthData.sleep[hour] += minutesPerHour
                        }
                        // Hours after midnight
                        for hour in 0..<wakeHour {
                            healthData.sleep[hour] += minutesPerHour
                        }
                    }
                } else {
                    // Sleep within same day
                    let totalHours = Double(wakeHour - bedtimeHour)
                    if totalHours > 0 {
                        let minutesPerHour = Int(sleepDuration / totalHours)
                        for hour in bedtimeHour..<wakeHour {
                            healthData.sleep[hour] += minutesPerHour
                        }
                    }
                }
                sleepFound = true
            }
        }
        
        // Fallback to ManualSleepManager if no HealthKit data
        if !sleepFound {
            let sleepEntries = ManualSleepManager.shared.sleepEntries.filter { entry in
                calendar.isDate(entry.date, inSameDayAs: dayStart)
            }
            for entry in sleepEntries {
                let bedtimeHour = calendar.component(.hour, from: entry.bedtime)
                let wakeHour = calendar.component(.hour, from: entry.wakeTime)
                let sleepDuration = entry.sleepDurationHours * 60.0 // Convert to minutes
                
                // Same distribution logic as above
                if bedtimeHour > wakeHour {
                    let hoursBeforeMidnight = 24 - bedtimeHour
                    let hoursAfterMidnight = wakeHour
                    let totalHours = Double(hoursBeforeMidnight + hoursAfterMidnight)
                    
                    if totalHours > 0 {
                        let minutesPerHour = Int(sleepDuration / totalHours)
                        for hour in bedtimeHour..<24 {
                            healthData.sleep[hour] += minutesPerHour
                        }
                        for hour in 0..<wakeHour {
                            healthData.sleep[hour] += minutesPerHour
                        }
                    }
                } else {
                    let totalHours = Double(wakeHour - bedtimeHour)
                    if totalHours > 0 {
                        let minutesPerHour = Int(sleepDuration / totalHours)
                        for hour in bedtimeHour..<wakeHour {
                            healthData.sleep[hour] += minutesPerHour
                        }
                    }
                }
            }
        }
        
        // Light from LightExposureStorageManager
        // ✅ FIX: Try to get light exposure data for historical dates
        // Note: LightExposureStorageManager may not have records for all historical dates
        // If no record exists, light array will remain empty (no light icons will be shown)
        let lightRecords = await LightExposureStorageManager.shared.getRecords(from: dayStart, to: dayEnd)
        if let record = lightRecords.first {
            let morningMinutes = Int(record.exposure.morningLightMinutes)
            // Distribute across morning hours (6-10 AM) like HealthDataAdapter does
            let morningHours = Array(6..<10)
            if !morningHours.isEmpty && morningMinutes > 0 {
                let minutesPerHour = morningMinutes / morningHours.count
                let remainder = morningMinutes % morningHours.count
                for (index, hour) in morningHours.enumerated() {
                    healthData.light[hour] = minutesPerHour + (index < remainder ? 1 : 0)
                }
            }
        }
        
        return healthData
    }
    
    /// Get meal emoji for a specific hour (matching EnergyEvolutionChart logic)
    private func getMealEmojiForHour(hour: Int, date: Date) -> String {
        let mealTrackingManager = MealTrackingManager.shared
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        
        // Get meals for this hour
        let hourMeals = mealTrackingManager.todaysMeals.filter { meal in
            calendar.isDate(meal.timestamp, inSameDayAs: dayStart) &&
            calendar.component(.hour, from: meal.timestamp) == hour
        }
        
        // Get the most recent meal's quality emoji
        if let latestMeal = hourMeals.sorted(by: { $0.timestamp > $1.timestamp }).first {
            let mealQuality = MealQualityLevel(rawValue: latestMeal.mealQuality)
            return mealQuality?.emoji ?? HealthActionType.meals.icon
        }
        
        return HealthActionType.meals.icon
    }
    
    /// Check if exercise should be shown at this hour (matching EnergyEvolutionChart logic)
    private func shouldShowExerciseAtHour(hour: Int, date: Date, healthData: HealthData) -> Bool {
        guard hour >= 0 && hour < 24 else { return false }
        guard healthData.exercise[hour] > 0 else { return false }
        
        let isToday = calendar.isDate(date, inSameDayAs: Date())
        
        if isToday {
            // For today, use the same logic as EnergyEvolutionChart
            let healthKitManager = HealthKitManager.shared
            let today = calendar.startOfDay(for: Date())
            
            // Check if this is the start hour of today's workout
            if let workoutStart = healthKitManager.todayWorkoutStartTime,
               calendar.isDate(workoutStart, inSameDayAs: today) {
                let startHour = calendar.component(.hour, from: workoutStart)
                // Only show icon at the start hour, not for every hour with exercise minutes
                return hour == startHour && healthData.exercise[hour] > 0
            }
        }
        
        // For historical dates or if no workout start time, check if this is the first hour with exercise
        for checkHour in 0..<hour {
            if healthData.exercise[checkHour] > 0 {
                return false // Not the first hour with exercise
            }
        }
        
        return true // This is the first hour with exercise
    }
    
    private func shouldShowLightAtHour(hour: Int, date: Date, healthData: HealthData) -> Bool {
        guard hour >= 0 && hour < 24 else { return false }
        guard healthData.light[hour] > 0 else { return false }
        
        let isToday = calendar.isDate(date, inSameDayAs: Date())
        
        if isToday {
            // For today, use the same logic as EnergyEvolutionChart
            let insightsManager = LightExposureInsightsManager.shared
            let today = calendar.startOfDay(for: Date())
            
            // Check if this is the start hour of today's light exposure
            if let todaysRecord = insightsManager.todaysRecord,
               let lightStart = todaysRecord.exposure.morningLightTimestamp,
               calendar.isDate(lightStart, inSameDayAs: today) {
                let startHour = calendar.component(.hour, from: lightStart)
                // Only show icon at the start hour, not for every hour with light minutes
                return hour == startHour && healthData.light[hour] > 0
            }
        }
        
        // For historical dates or if no light start time, check if this is the first hour with light
        for checkHour in 0..<hour {
            if healthData.light[checkHour] > 0 {
                return false // Not the first hour with light
            }
        }
        
        return true // This is the first hour with light
    }
    
    private func shouldShowRecoveryAtHour(hour: Int, date: Date, healthData: HealthData) -> Bool {
        guard hour >= 0 && hour < 24 else { return false }
        guard healthData.recovery[hour] > 0 else { return false }
        
        // For recovery, simply check if this is the first hour with recovery data
        // This matches the simplified logic in EnergyEvolutionChart
        for checkHour in 0..<hour {
            if healthData.recovery[checkHour] > 0 {
                return false // Not the first hour with recovery
            }
        }
        
        return true // This is the first hour with recovery
    }
    
    // MARK: - Monthly Data
    
    /// Get monthly data for a specific month
    func getMonthlyData(month: Date) async -> MonthlyData {
        let calendar = Calendar.current
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: month)) ?? month
        
        // ✅ FIX: Get the actual last day of the month to ensure we include all days
        guard let monthRange = calendar.range(of: .day, in: .month, for: monthStart),
              let firstDay = calendar.date(from: calendar.dateComponents([.year, .month], from: monthStart)),
              let lastDay = calendar.date(byAdding: .day, value: monthRange.count - 1, to: firstDay) else {
            return MonthlyData(month: monthStart, weeks: [], monthlyAverage: 0.0, totalActions: 0, bestWeek: nil)
        }
        
        // Get all weeks that overlap with the month
        // Start from the first day of the month's week (might be in previous month)
        // ✅ FIX: Use Monday-based calculation to match iOS Calendar format
        let firstWeekday = calendar.component(.weekday, from: firstDay)
        // Convert to Monday-based (Monday = 0)
        // Formula: (weekday + 5) % 7
        // Sunday (1) -> 6, Monday (2) -> 0, Tuesday (3) -> 1, etc.
        let mondayBasedWeekday = (firstWeekday + 5) % 7
        let daysToSubtract = mondayBasedWeekday
        guard let firstWeekStart = calendar.date(byAdding: .day, value: -daysToSubtract, to: firstDay) else {
            return MonthlyData(month: monthStart, weeks: [], monthlyAverage: 0.0, totalActions: 0, bestWeek: nil)
        }
        
        var weeks: [WeekData] = []
        var currentWeekStart = firstWeekStart
        
        // Continue until we've covered all days in the month
        while currentWeekStart <= lastDay {
            // ✅ FIX: Include all days for monthly view so calendar shows complete month
            let weekData = await getWeekData(startDate: currentWeekStart, includeAllDays: true)
            weeks.append(weekData)
            
            // Move to next week
            currentWeekStart = calendar.date(byAdding: .day, value: 7, to: currentWeekStart) ?? currentWeekStart
            
            // Stop if we've gone past the last day of the month
            if currentWeekStart > lastDay {
                break
            }
        }
        
        let monthlyAverage = weeks.isEmpty ? 0.0 : weeks.map { $0.weekAverage }.reduce(0, +) / Double(weeks.count)
        let totalActions = weeks.flatMap { $0.days }.map { $0.totalActions }.reduce(0, +)
        let bestWeek = weeks.max(by: { $0.weekAverage < $1.weekAverage })
        
        return MonthlyData(
            month: monthStart,
            weeks: weeks,
            monthlyAverage: monthlyAverage,
            totalActions: totalActions,
            bestWeek: bestWeek
        )
    }
    
    // MARK: - Helper Methods
    
    private func calculateWeekAverage(days: [DayData]) -> Double {
        // Filter out days without energy data
        let daysWithData = days.filter { !$0.energyData.isEmpty }
        guard !daysWithData.isEmpty else { return 0.0 }
        return daysWithData.map { $0.avgEnergy }.reduce(0, +) / Double(daysWithData.count)
    }
    
    private func calculateBestDay(days: [DayData]) -> DayData? {
        // Filter out days without energy data
        let daysWithData = days.filter { !$0.energyData.isEmpty }
        return daysWithData.max(by: { $0.avgEnergy < $1.avgEnergy })
    }
    
    private func getDayEmoji(for date: Date) -> String {
        let dayOfWeek = calendar.component(.weekday, from: date)
        let emojis = ["", "🌅", "☀️", "🌤️", "⛅", "🌦️", "🌈", "🌙"]
        if dayOfWeek >= 0 && dayOfWeek < emojis.count {
            return emojis[dayOfWeek]
        }
        return "📅"
    }
}

