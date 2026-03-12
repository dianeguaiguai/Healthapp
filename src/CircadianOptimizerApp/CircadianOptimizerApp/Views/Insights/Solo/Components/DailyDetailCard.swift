import SwiftUI

// MARK: - Daily Detail Card
/// Detailed view for a single day with energy curve and actions
struct DailyDetailCard: View {
    let day: DayData
    
    private var energyColor: Color {
        if day.avgEnergy >= 65 {
            return Color(red: 0.06, green: 0.73, blue: 0.51) // Green
        } else if day.avgEnergy >= 50 {
            return Color(red: 0.96, green: 0.62, blue: 0.04) // Orange
        } else {
            return Color(red: 0.94, green: 0.27, blue: 0.27) // Red
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(day.day)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.primary)
                            
                            Text("You")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.purple)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.purple.opacity(0.1))
                                .cornerRadius(8)
                        }
                        
                        Text("\(day.totalActions) activities today")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
            }
            
            // Three Energy Metrics
            if day.energyData.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No Energy Data")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let metrics = calculateMetrics() {
                VStack(alignment: .leading, spacing: 16) {
                    // Metric 1: Focus Energy
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Focus Energy")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.primary)
                                Text("How aligned your work hours are with your body clock's peak")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(metrics.workEnergyIsPeak ? "100%+" : "\(metrics.workEnergyPercentage)%")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(metrics.workEnergyPercentage > 0 ? .purple : .gray)
                                if metrics.workEnergyIsPeak {
                                    Text("Peak Performance")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.purple)
                                } else if metrics.workEnergyPercentage == 0 {
                                    Text("No data")
                                        .font(.system(size: 9))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        // Additional explanation for 0%
                        if metrics.workEnergyPercentage == 0 {
                            Text("Set your work hours in Profile to see how well they align with your body clock's peak energy window.")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                        }
                    }
                    
                    Divider()
                    
                    // Metric 2: Peak Hours
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Peak Hours")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.primary)
                                Text("Number of hours with energy above 50%")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(metrics.peakHoursCount)h")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(metrics.peakHoursCount > 0 ? .blue : .gray)
                                if metrics.peakHoursCount == 0 {
                                    Text("No data")
                                        .font(.system(size: 9))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        // Additional explanation for 0%
                        if metrics.peakHoursCount == 0 {
                            Text("Peak hours count how many hours in the day you had energy above 50%. This helps identify your high-energy periods.")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                                .padding(.top, 4)
                        }
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemGray6).opacity(0.5))
                )
            }
            
            // Canvas energy curve with actions
            if day.energyData.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("No energy data available")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                .frame(height: 64)
                .frame(maxWidth: .infinity)
            } else {
                EnergyCurveWithActionsCanvas(
                    energyData: day.energyData,
                    actions: day.actions,
                    color: .blue // Always use blue to match EnergyEvolutionChart
                )
            }
            
            // Daily metrics (matching This Week's Insights format)
            VStack(alignment: .leading, spacing: 12) {
                Text("Today's Summary")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    // Water (ml or L) — live from HydrationManager for today
                    DailyMetricRow(
                        emoji: "💧",
                        title: "Water",
                        value: formatWaterDisplay(),
                        color: .blue
                    )

                    // Coffee (cups) — live from CoffeeManager for today
                    DailyMetricRow(
                        emoji: "☕",
                        title: "Coffee",
                        value: "\(todayCoffeeCount()) cups",
                        color: .brown
                    )

                    // Meals (count) — live from MealTrackingManager for today
                    DailyMetricRow(
                        emoji: "🍽️",
                        title: "Meals",
                        value: "\(todayMealCount()) meals",
                        color: .orange
                    )
                    
                    // Exercise (hours/minutes)
                    DailyMetricRow(
                        emoji: "💪",
                        title: "Exercise",
                        value: formatExerciseDuration(),
                        color: .purple
                    )
                    
                    // Sleep (hours/minutes)
                    DailyMetricRow(
                        emoji: "😴",
                        title: "Sleep",
                        value: formatSleepDuration(),
                        color: .indigo
                    )
                    
                    // Light (minutes)
                    DailyMetricRow(
                        emoji: "☀️",
                        title: "Light",
                        value: formatLightDuration(),
                        color: .orange
                    )
                    
                    // Recovery (hours/minutes)
                    DailyMetricRow(
                        emoji: "☘️",
                        title: "Recovery",
                        value: formatRecoveryDuration(),
                        color: .green
                    )
                    
                    // Focus (hours/minutes)
                    DailyMetricRow(
                        emoji: "🎯",
                        title: "Focus",
                        value: formatFocusDuration(),
                        color: .red
                    )
                }
            }
            .padding(.top, 8)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.purple.opacity(0.3), lineWidth: 2)
                )
        )
    }
    
    // MARK: - Helper Methods
    
    /// Calculate daily energy metrics from day's energy data
    private func calculateMetrics() -> DailyEnergyMetrics? {
        guard !day.energyData.isEmpty else { 
            AppLogger.debug("[DailyDetailCard] No energy data for date: \(day.date)", category: .energy)
            return nil 
        }
        
        // Convert EnergyPoint array (0-100% scale) to 24-element array (0-6 scale)
        // Create array for all 24 hours, filling missing hours with 0
        var scores: [Double] = Array(repeating: 0.0, count: 24)
        
        for point in day.energyData {
            if point.hour >= 0 && point.hour < 24 {
                // Convert percentage (0-100) back to score (0-6)
                scores[point.hour] = (point.energy / 100.0) * 6.0
            }
        }
        
        // ✅ FIX: Check if we have any valid (non-zero) energy data
        let hasValidData = scores.contains { $0 > 0.0 }
        if !hasValidData {
            AppLogger.debug("[DailyDetailCard] All energy scores are zero for date: \(day.date), energyData count: \(day.energyData.count)", category: .energy)
            // Still calculate metrics even if all zeros (might be valid low energy day)
            // But log it for debugging
        }
        
        // Calculate metrics using EnergyAnalyticsManager
        let metrics = EnergyAnalyticsManager.shared.calculateDailyMetrics(
            from: scores,
            date: day.date
        )
        
        if let metrics = metrics {
            AppLogger.debug("[DailyDetailCard] Calculated metrics for \(day.date): workEnergy=\(metrics.workEnergyPercentage)%, peakHours=\(metrics.peakHoursCount)h", category: .energy)
        } else {
            AppLogger.warning("[DailyDetailCard] Failed to calculate metrics for date: \(day.date)", category: .energy)
        }
        
        return metrics
    }
    
    // MARK: - Live-data helpers for today (match Home tab direct-manager approach)

    /// Water: reads HydrationManager directly for today (same source as Home WaterBottleFAB),
    /// falls back to pre-computed DayData for historical days.
    private func formatWaterDisplay() -> String {
        let ml = Calendar.current.isDateInToday(day.date)
            ? HydrationManager.shared.dailyTotal
            : day.waterCount
        return ml >= 1000 ? String(format: "%.1fL", Double(ml) / 1000.0) : "\(ml)ml"
    }

    /// Coffee: reads CoffeeManager directly for today (same source as Home CoffeeFAB),
    /// falls back to pre-computed action count for historical days.
    private func todayCoffeeCount() -> Int {
        if Calendar.current.isDateInToday(day.date) {
            return CoffeeManager.shared.todayCount
        }
        return day.actions.filter { $0.type == .coffee }.count
    }

    /// Meals: reads MealTrackingManager directly for today (same source as Home),
    /// falls back to pre-computed DayData for historical days.
    private func todayMealCount() -> Int {
        if Calendar.current.isDateInToday(day.date) {
            return MealTrackingManager.shared.todaysMeals.count
        }
        return day.mealCount
    }

    // Format exercise duration (use available data sources)
    private func formatExerciseDuration() -> String {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day.date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())

        var totalMinutes = 0

        // ✅ FIX: For today, check HealthKit manager's todayExerciseDuration
        if isToday {
            let healthKitManager = HealthKitManager.shared
            totalMinutes = Int(healthKitManager.todayExerciseDuration / 60.0)
            if totalMinutes > 0 {
                AppLogger.debug("[DailyDetailCard] Using HealthKit today exercise = \(totalMinutes)min", category: .energy)
                return formatMinutesToHours(totalMinutes)
            }
        }

        // Use ExerciseTrackingManager for both today (fallback) and historical data
        let exerciseSessions = ExerciseTrackingManager.shared.exerciseSessions.filter { session in
            session.startDate >= dayStart && session.startDate < dayEnd
        }
        totalMinutes = exerciseSessions.reduce(0) { total, session in
            total + Int(session.duration / 60)
        }

        // If no data from managers, check CloudKit actions for historical estimation
        if totalMinutes == 0 && !isToday && !day.actions.isEmpty {
            let exerciseActions = day.actions.filter { $0.type == .exercise }
            if !exerciseActions.isEmpty {
                // Use conservative estimation since we can't access metadata directly
                totalMinutes = exerciseActions.count * 35 // 35 minutes per session
                AppLogger.debug("[DailyDetailCard] Using CloudKit exercise actions (\(exerciseActions.count)) = \(totalMinutes)min", category: .energy)
                return formatMinutesToHours(totalMinutes)
            }
        }

        if totalMinutes == 0 {
            AppLogger.debug("[DailyDetailCard] No exercise data found for \(day.date)", category: .energy)
        } else {
            AppLogger.debug("[DailyDetailCard] Using ExerciseTrackingManager = \(totalMinutes)min", category: .energy)
        }

        return formatMinutesToHours(totalMinutes)
    }
    
    // Format sleep duration (use actual data sources instead of hard-coded estimates)
    private func formatSleepDuration() -> String {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day.date)
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())

        // ✅ FIX: Check dailySleepData FIRST (has correct priority: HealthKit > Manual > Persisted)
        // This ensures we use the same data source priority as calculateSleepStatistics()
        let healthKitManager = HealthKitManager.shared
        if let sleepRecord = healthKitManager.dailySleepData.first(where: { record in
            calendar.isDate(record.date, inSameDayAs: dayStart)
        }) {
            let minutes = Int(sleepRecord.duration / 60.0)

            // ✅ Validation: Check for reasonable sleep duration (1-16 hours)
            if minutes < 60 || minutes > 960 { // 1 hour to 16 hours
                AppLogger.warning("[DailyDetailCard] Invalid sleep duration (\(minutes)min) for \(day.date) - outside 1-16h range, source: \(sleepRecord.source)", category: .energy)
                // Continue to fallback data sources
            } else {
                let sourceStr = sleepRecord.source == .healthKit ? "HealthKit" : (sleepRecord.source == .manual ? "Manual" : "Persisted")
                AppLogger.debug("[DailyDetailCard] Using dailySleepData = \(minutes)min (\(String(format: "%.1f", Double(minutes)/60.0))h), source: \(sourceStr)", category: .energy)
                return formatMinutesToHours(minutes)
            }
        }

        // Fallback: If no data in dailySleepData, check ManualSleepManager directly
        // This handles edge cases where dailySleepData hasn't been populated yet
        if let manualEntry = ManualSleepManager.shared.getLastNightSleep(for: dayStart) {
            let minutes = Int(manualEntry.sleepDuration / 60.0)

            // ✅ Validation: Check for reasonable sleep duration (1-16 hours)
            if minutes < 60 || minutes > 960 { // 1 hour to 16 hours
                AppLogger.warning("[DailyDetailCard] Invalid ManualSleepManager duration (\(minutes)min) for \(day.date) - outside 1-16h range", category: .energy)
                // Continue to final no-data state
            } else {
                AppLogger.debug("[DailyDetailCard] Using ManualSleepManager fallback = \(minutes)min (\(String(format: "%.1f", Double(minutes)/60.0))h)", category: .energy)
                return formatMinutesToHours(minutes)
            }
        }

        // For today only, also try getLastNightSleep as additional fallback
        if isToday {
            if let lastNightSleep = ManualSleepManager.shared.getLastNightSleep() {
                let minutes = Int(lastNightSleep.sleepDuration / 60.0)

                // ✅ Validation: Check for reasonable getLastNightSleep duration
                if minutes < 60 || minutes > 960 { // 1 hour to 16 hours
                    AppLogger.warning("[DailyDetailCard] Invalid getLastNightSleep duration (\(minutes)min) for \(day.date) - outside 1-16h range", category: .energy)
                    // Continue to final no-data state
                } else {
                    AppLogger.debug("[DailyDetailCard] Using ManualSleepManager.getLastNightSleep fallback = \(minutes)min (\(String(format: "%.1f", Double(minutes)/60.0))h)", category: .energy)
                    return formatMinutesToHours(minutes)
                }
            }
        }

        AppLogger.debug("[DailyDetailCard] No sleep data found for \(day.date)", category: .energy)
        return "0h"
    }
    
    // Format light duration (use actual stored duration data)
    private func formatLightDuration() -> String {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day.date)
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())

        // ✅ FIX: For historical dates, extract actual duration from CloudKit actions metadata
        if !isToday && !day.actions.isEmpty {
            let lightActions = day.actions.filter { $0.type == .light }
            if !lightActions.isEmpty {
                // Note: HealthAction doesn't expose metadata directly, but the original
                // CloudKit actions should contain duration in metadata. Since we can't
                // access that here, we need to fall back to LightExposureStorageManager
                // which should have the actual data.
                AppLogger.debug("[DailyDetailCard] Found \(lightActions.count) CloudKit light actions, checking LightExposureStorageManager for actual duration", category: .energy)

                // Fall through to LightExposureStorageManager check below
            }
        }

        // ✅ FIX: Always try LightExposureStorageManager first for actual recorded minutes
        let lightStorage = LightExposureStorageManager.shared
        let cachedRecords = lightStorage.cachedRecords.filter { record in
            calendar.isDate(record.date, inSameDayAs: dayStart)
        }

        if let record = cachedRecords.first {
            let minutes = record.exposure.morningLightMinutes
            AppLogger.debug("[DailyDetailCard] Using LightExposureStorageManager actual data = \(minutes)min", category: .energy)
            return "\(minutes)min"
        }

        // Final fallback: if no actual data, estimate from CloudKit actions count
        if !day.actions.isEmpty {
            let lightActions = day.actions.filter { $0.type == .light }
            if !lightActions.isEmpty {
                let estimatedMinutes = lightActions.count * 20 // Conservative estimate
                AppLogger.debug("[DailyDetailCard] Using CloudKit light action estimation (\(lightActions.count) actions) = \(estimatedMinutes)min", category: .energy)
                return "\(estimatedMinutes)min"
            }
        }

        AppLogger.debug("[DailyDetailCard] No light data found for \(day.date)", category: .energy)
        return "0min"
    }
    
    // Format recovery duration (prioritize CloudKit actions for historical data)
    private func formatRecoveryDuration() -> String {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day.date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())

        // For historical dates, use CloudKit only (no new logging possible)
        if !isToday {
            // Get HistoricalHealthAction to access metadata
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: day.date)
            let recoveryActions = cloudKitActions.filter { $0.type == .recovery }
            if !recoveryActions.isEmpty {
                // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
                var estimatedMinutes = 0
                for action in recoveryActions {
                    // Check if duration is stored in metadata
                    if let metadata = action.metadata,
                       let durationString = metadata["duration"],
                       let duration = Int(durationString) {
                        // Use actual duration from CloudKit metadata
                        estimatedMinutes += duration
                    } else {
                        // Fallback: estimate 25 min per session (for old data without duration)
                        estimatedMinutes += 25
                    }
                }
                AppLogger.debug("[DailyDetailCard] Using CloudKit recovery actions (\(recoveryActions.count)) = \(estimatedMinutes)min", category: .energy)
                return formatMinutesToHours(estimatedMinutes)
            }
        }

        // ✅ FIX: For today, always merge CloudKit + manager
        // Start with CloudKit data (base data from reinstall)
        var totalMinutes = 0
        // Get HistoricalHealthAction to access metadata
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getActions(for: day.date)
        let allRecoveryActions = cloudKitActions.filter { $0.type == .recovery }
        
        // ✅ FIX: Deduplicate CloudKit actions by timestamp (within 1 second tolerance)
        // Group actions by timestamp to handle duplicates created by multiple storage calls
        var deduplicatedRecoveryActions: [HistoricalHealthAction] = []
        var seenTimestamps: Set<String> = []
        
        for action in allRecoveryActions {
            // Round timestamp to nearest second for deduplication
            let timestampKey = String(format: "%.0f", action.timestamp.timeIntervalSince1970)
            if !seenTimestamps.contains(timestampKey) {
                deduplicatedRecoveryActions.append(action)
                seenTimestamps.insert(timestampKey)
            }
        }
        
        let recoveryActions = deduplicatedRecoveryActions
        if allRecoveryActions.count != deduplicatedRecoveryActions.count {
            AppLogger.warning("[DailyDetailCard] ⚠️ Deduplicated \(allRecoveryActions.count) recovery actions to \(deduplicatedRecoveryActions.count) unique actions", category: .energy)
        }
        
        if !recoveryActions.isEmpty {
            // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
            var cloudKitMinutes = 0
            for action in recoveryActions {
                // Check if duration is stored in metadata
                if let metadata = action.metadata,
                   let durationString = metadata["duration"],
                   let duration = Int(durationString) {
                    // Use actual duration from CloudKit metadata
                    cloudKitMinutes += duration
                } else {
                    // Fallback: estimate 25 min per session (for old data without duration)
                    cloudKitMinutes += 25
                }
            }
            totalMinutes += cloudKitMinutes
            AppLogger.debug("[DailyDetailCard] CloudKit recovery: \(recoveryActions.count) unique actions = \(cloudKitMinutes)min", category: .energy)
        }

        // ✅ FIX: Then ADD manager data on top (new actions from FAB)
        let recoveryTrackingService = RecoveryTrackingService()
        var managerMinutes = recoveryTrackingService.recoveryHistory
            .filter { session in
                guard let startTime = session.actualStartTime ?? session.respondedAt else { return false }
                return startTime >= dayStart && startTime < dayEnd &&
                       (session.userResponse == .started || session.userResponse == .completed)
            }
            .reduce(0) { total, session in
                if let actualDuration = session.actualDuration {
                    return total + Int(actualDuration / 60.0)
                } else if let startTime = session.actualStartTime ?? session.respondedAt,
                          let completedAt = session.completedAt {
                    let duration = completedAt.timeIntervalSince(startTime)
                    return total + Int(duration / 60.0)
                }
                return total + 20 // Default 20 min
            }

        // ✅ FIX: Add recovery from FocusBlocks (only if not already in CloudKit)
        let focusBlockManager = FocusBlockManager()
        let recoveryBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= dayStart && block.startTime < dayEnd && block.type == .recovery
        }
        
        // Only count recovery blocks that don't already exist in CloudKit, or replace with actualDuration
        for block in recoveryBlocks {
            // ✅ FIX: Find ALL matching CloudKit actions to handle duplicates
            let matchingCloudKitActions = recoveryActions.filter { action in
                abs(action.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
            }
            
            if !matchingCloudKitActions.isEmpty {
                // Block exists in CloudKit - calculate total duration from ALL matching actions
                let totalCloudKitDuration = matchingCloudKitActions.reduce(0) { total, action in
                    let duration = action.metadata?["duration"].flatMap { Int($0) } ?? 25
                    return total + duration
                }
                
                // Block exists in CloudKit - use actualDuration if available (more accurate than CloudKit)
                if let actualDuration = block.actualDuration {
                    // Block was stopped early/late - replace ALL matching CloudKit durations with actual duration
                    let actualMinutes = Int(actualDuration / 60.0)
                    // Replace: subtract ALL matching CloudKit durations, add actual duration once
                    totalMinutes = totalMinutes - totalCloudKitDuration + actualMinutes
                    AppLogger.debug("[DailyDetailCard] Using actual duration \(actualMinutes)min instead of CloudKit \(totalCloudKitDuration)min (from \(matchingCloudKitActions.count) action(s)) for recovery block", category: .energy)
                } else {
                    // No actualDuration - CloudKit duration is already counted, but handle duplicates
                    if matchingCloudKitActions.count > 1 {
                        // Multiple duplicates - subtract extras
                        let extraDuration = totalCloudKitDuration - (matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 25)
                        totalMinutes = totalMinutes - extraDuration
                        AppLogger.debug("[DailyDetailCard] Removing \(extraDuration)min from duplicate recovery actions", category: .energy)
                    }
                    // If single match or no actualDuration, CloudKit duration is already counted above
                }
            } else {
                // This is a new block not yet in CloudKit - add it
                let duration = (block.actualDuration ?? block.duration) / 60.0
                managerMinutes += Int(duration)
            }
        }
        
        totalMinutes += managerMinutes
        
        // Log merge result
        let cloudKitMinutes = totalMinutes - managerMinutes
        if cloudKitMinutes > 0 || managerMinutes > 0 {
            AppLogger.debug("[DailyDetailCard] Merged recovery: \(cloudKitMinutes)min CloudKit + \(managerMinutes)min manager = \(totalMinutes)min total", category: .energy)
        }
        
        return formatMinutesToHours(totalMinutes)
    }
    
    // Format focus duration (prioritize CloudKit actions for historical data)
    private func formatFocusDuration() -> String {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day.date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let isToday = calendar.isDate(day.date, inSameDayAs: Date())

        // For historical dates, use CloudKit only (no new logging possible)
        if !isToday {
            // Get HistoricalHealthAction to access metadata
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: day.date)
            let focusActions = cloudKitActions.filter { $0.type == .focus }
            if !focusActions.isEmpty {
                // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
                var estimatedMinutes = 0
                for action in focusActions {
                    // Check if duration is stored in metadata
                    if let metadata = action.metadata,
                       let durationString = metadata["duration"],
                       let duration = Int(durationString) {
                        // Use actual duration from CloudKit metadata
                        estimatedMinutes += duration
                    } else {
                        // Fallback: estimate 35 min per session (for old data without duration)
                        estimatedMinutes += 35
                    }
                }
                AppLogger.debug("[DailyDetailCard] Using CloudKit focus actions (\(focusActions.count)) = \(estimatedMinutes)min", category: .energy)
                return formatMinutesToHours(estimatedMinutes)
            }
        }

        // ✅ FIX: For today, always merge CloudKit + manager
        // Start with CloudKit data (base data from reinstall)
        var totalMinutes = 0
        // Get HistoricalHealthAction to access metadata
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getActions(for: day.date)
        let allFocusActions = cloudKitActions.filter { $0.type == .focus }
        
        // ✅ FIX: Deduplicate CloudKit actions by timestamp (within 1 second tolerance)
        // Group actions by timestamp to handle duplicates created by multiple storage calls
        var deduplicatedFocusActions: [HistoricalHealthAction] = []
        var seenTimestamps: Set<String> = []
        
        for action in allFocusActions {
            // Round timestamp to nearest second for deduplication
            let timestampKey = String(format: "%.0f", action.timestamp.timeIntervalSince1970)
            if !seenTimestamps.contains(timestampKey) {
                deduplicatedFocusActions.append(action)
                seenTimestamps.insert(timestampKey)
            }
        }
        
        let focusActions = deduplicatedFocusActions
        if allFocusActions.count != deduplicatedFocusActions.count {
            AppLogger.warning("[DailyDetailCard] ⚠️ Deduplicated \(allFocusActions.count) focus actions to \(deduplicatedFocusActions.count) unique actions", category: .energy)
        }
        
        if !focusActions.isEmpty {
            // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
            var cloudKitMinutes = 0
            for action in focusActions {
                // Check if duration is stored in metadata
                if let metadata = action.metadata,
                   let durationString = metadata["duration"],
                   let duration = Int(durationString) {
                    // Use actual duration from CloudKit metadata
                    cloudKitMinutes += duration
                } else {
                    // Fallback: estimate 35 min per session (for old data without duration)
                    cloudKitMinutes += 35
                }
            }
            totalMinutes += cloudKitMinutes
            AppLogger.debug("[DailyDetailCard] CloudKit focus: \(focusActions.count) unique actions = \(cloudKitMinutes)min", category: .energy)
        }

        // ✅ FIX: Then ADD manager data on top (new actions from FAB)
        let focusBlockManager = FocusBlockManager()
        let focusBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= dayStart && block.startTime < dayEnd &&
            block.type != .recovery && block.type != .exercise
        }
        
        // Only count focus blocks that don't already exist in CloudKit, or replace with actualDuration
        var managerMinutes = 0
        for block in focusBlocks {
            // ✅ FIX: Find ALL matching CloudKit actions to handle duplicates
            let matchingCloudKitActions = focusActions.filter { action in
                abs(action.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
            }
            
            if !matchingCloudKitActions.isEmpty {
                // Block exists in CloudKit - calculate total duration from ALL matching actions
                let totalCloudKitDuration = matchingCloudKitActions.reduce(0) { total, action in
                    let duration = action.metadata?["duration"].flatMap { Int($0) } ?? 35
                    return total + duration
                }
                
                // Block exists in CloudKit - use actualDuration if available (more accurate than CloudKit)
                if let actualDuration = block.actualDuration {
                    // Block was stopped early/late - replace ALL matching CloudKit durations with actual duration
                    let actualMinutes = Int(actualDuration / 60.0)
                    // Replace: subtract ALL matching CloudKit durations, add actual duration once
                    totalMinutes = totalMinutes - totalCloudKitDuration + actualMinutes
                    AppLogger.debug("[DailyDetailCard] Using actual duration \(actualMinutes)min instead of CloudKit \(totalCloudKitDuration)min (from \(matchingCloudKitActions.count) action(s)) for focus block", category: .energy)
                } else {
                    // No actualDuration - CloudKit duration is already counted, but handle duplicates
                    if matchingCloudKitActions.count > 1 {
                        // Multiple duplicates - subtract extras
                        let extraDuration = totalCloudKitDuration - (matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 35)
                        totalMinutes = totalMinutes - extraDuration
                        AppLogger.debug("[DailyDetailCard] Removing \(extraDuration)min from duplicate focus actions", category: .energy)
                    }
                    // If single match or no actualDuration, CloudKit duration is already counted above
                }
            } else {
                // This is a new block not yet in CloudKit - add it
                let duration = (block.actualDuration ?? block.duration) / 60.0
                managerMinutes += Int(duration)
            }
        }
        
        totalMinutes += managerMinutes
        
        // Log merge result
        let cloudKitMinutes = totalMinutes - managerMinutes
        if cloudKitMinutes > 0 || managerMinutes > 0 {
            AppLogger.debug("[DailyDetailCard] Merged focus: \(cloudKitMinutes)min CloudKit + \(managerMinutes)min manager = \(totalMinutes)min total", category: .energy)
        }
        
        return formatMinutesToHours(totalMinutes)
    }
    
    // Helper to format minutes to hours (matching This Week's Insights)
    private func formatMinutesToHours(_ minutes: Int) -> String {
        if minutes < 60 {
            return "\(minutes)m"
        } else {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            if remainingMinutes == 0 {
                return "\(hours)h"
            } else {
                return "\(hours)h \(remainingMinutes)m"
            }
        }
    }
}

// MARK: - Daily Metric Row Component
struct DailyMetricRow: View {
    let emoji: String
    let title: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 8) {
            Text(emoji)
                .font(.system(size: 20))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(color)
            }
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray6).opacity(0.5))
        )
    }
}

// MARK: - Preview
struct DailyDetailCard_Previews: PreviewProvider {
    static var previews: some View {
        DailyDetailCard(day: WeekData.mockData().days[0])
            .padding()
            .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}

