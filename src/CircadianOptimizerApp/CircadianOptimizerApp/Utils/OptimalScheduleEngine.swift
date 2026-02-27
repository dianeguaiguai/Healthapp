import Foundation
import EventKit

// MARK: - Optimal Schedule Engine
/// Generates full-day optimal schedules for planning mode
/// Used by SmartFocusBlockCreator to generate multiple blocks for today/tomorrow
///
/// **Active Use Cases:**
/// - Tomorrow planning: Generate full schedule for next day
/// - Today planning: Generate remaining schedule for current day
///
/// **How it works:**
/// - Scans hour-by-hour from current/start time to sleep time
/// - Finds best activity for each hour based on energy levels
/// - Groups consecutive hours with same activity into blocks
/// - Filters out conflicts with existing blocks and calendar events
/// - Returns list of optimal focus blocks for the day
struct OptimalScheduleEngine {

    // MARK: - Public Interface

    /// Generate optimal schedule for today with conflict awareness
    /// Used by SmartFocusBlockCreator's planning mode for today
    static func generateTodayOptimalSchedule(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool,
        maxSuggestions: Int = 3
    ) -> [SuggestedFocusBlock] {

        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil)
        
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        
        // Get wake and sleep times
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        
        // Check if current time is within wake-sleep window
        let isWithinWakeWindow: Bool
        if sleepHour > wakeHour {
            // Normal case: wake at 7am, sleep at 11pm
            isWithinWakeWindow = currentHour >= wakeHour && currentHour < sleepHour
        } else {
            // Crosses midnight: wake at 7am, sleep at 2am
            isWithinWakeWindow = currentHour >= wakeHour || currentHour < sleepHour
        }
        
        // If outside wake-sleep window, return empty array
        if !isWithinWakeWindow {
            return []
        }
        
        // Scan from current hour to sleep time
        let endHour = sleepHour > currentHour ? sleepHour : sleepHour + 24
        
        var schedule: [(activity: FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
        var currentBlock: (activity: FocusBlockType, startHour: Int, endHour: Int, score: Double)?
        
        for hour in currentHour..<endHour {
            let normalizedHour = hour % 24
            let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: currentTime)!
            
            // Skip if this hour is in the past (when current time is not at the beginning of the hour)
            if timeAt < currentTime {
                continue
            }
            
            let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt)!
            
            // Skip if conflicts with existing focus block (excluding completed blocks)
            let hasExistingBlock = focusBlockManager.focusBlocks.contains { block in
                // Skip completed blocks - they no longer occupy time
                guard block.status != .completed else { return false }

                // Use actualEndTime to properly handle blocks stopped early
                let blockStart = calendar.component(.hour, from: block.startTime)
                let blockEnd = calendar.component(.hour, from: block.actualEndTime)
                return normalizedHour >= blockStart && normalizedHour < blockEnd
            }

            if hasExistingBlock { continue }
            
            // Skip if conflicts with calendar event
            let hasCalendarConflict = calendarManager.todayEvents.contains { event in
                !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
            }
            
            if hasCalendarConflict { continue }
            
            // Find best activity for this hour
            var bestActivity: FocusBlockType = .recovery
            var bestScore: Double = 0
            
            for activity in FocusBlockType.allCases {
                // Apply meal window filtering
                if false { // Meal removed from focus blocks
                    let currentHour = calendar.component(.hour, from: timeAt)
                    let wakeTime = UserPreferencesManager.shared.wakeTime
                    let wakeHour = calendar.component(.hour, from: wakeTime)
                    
                    // Check if current hour is within meal windows
                    let breakfastStart = (wakeHour + 1) % 24
                    let breakfastEnd = (wakeHour + 3) % 24
                    let lunchStart = (wakeHour + 5) % 24  
                    let lunchEnd = (wakeHour + 7) % 24
                    let dinnerStart = (wakeHour + 11) % 24
                    let dinnerEnd = (wakeHour + 13) % 24
                    
                    let isInMealWindow = (currentHour >= breakfastStart && currentHour < breakfastEnd) ||
                                       (currentHour >= lunchStart && currentHour < lunchEnd) ||
                                       (currentHour >= dinnerStart && currentHour < dinnerEnd)
                    
                    if !isInMealWindow {
                        continue // Skip meal suggestions outside meal windows
                    }
                }
                
                let score = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: energyScoringEngine.getUserActivityEnergyScore(for: activity, at: timeAt),
                    activityType: ActivityTypeMapper.activityType(for: activity)
                )
                
                if score > bestScore {
                    bestScore = score
                    bestActivity = activity
                }
            }
            
            // Group consecutive hours with same activity
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    schedule.append(block)
                }
                currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
            }
        }
        
        if let block = currentBlock {
            schedule.append(block)
        }
        
        // Convert to SuggestedFocusBlock and limit results
        return schedule.prefix(maxSuggestions).map { block in
            // Ensure suggestions start at current time + 1 minute or later
            let blockStartTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: currentTime)!
            let minStartTime = calendar.date(byAdding: .minute, value: 1, to: currentTime) ?? currentTime
            let startTime = max(blockStartTime, minStartTime)
            
            // Calculate duration with limits (max 120 minutes)
            let blockDurationHours = block.endHour - block.startHour
            let maxDurationMinutes = 120 // Maximum 120 minutes per suggestion
            let maxDurationHours = Double(maxDurationMinutes) / 60.0 // Convert to hours
            let limitedDurationHours = min(Double(blockDurationHours), maxDurationHours)
            let duration = TimeInterval(limitedDurationHours * 3600)
            
            // If we limited the duration, adjust the start time to be current time + 1 minute or later
            let adjustedStartTime: Date
            if startTime < minStartTime {
                // If the original start time is in the past, start from current time + 1 minute
                adjustedStartTime = minStartTime
            } else {
                adjustedStartTime = startTime
            }
            
            return SuggestedFocusBlock(
                id: UUID(),
                title: "\(block.activity.rawValue) Block",
                startTime: adjustedStartTime,
                duration: duration,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour(block.startHour, energyProfileManager: nil),
                reason: "Optimal \(block.activity.rawValue.lowercased()) window (\(Int(block.score))% match)",
                status: .available,
                activityType: ActivityTypeMapper.activityType(for: block.activity)
            )
        }
    }
    
    /// Generate optimal schedule for tomorrow (planning mode)
    /// Used by SmartFocusBlockCreator for planning suggestions
    static func generateTomorrowOptimalSchedule(
        baseTime: Date,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SuggestedFocusBlock] {

        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil)
        
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: baseTime)!
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        
        // Scan from wake time to sleep time
        let endHour = sleepHour > wakeHour ? sleepHour : sleepHour + 24
        
        var schedule: [(activity: FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
        var currentBlock: (activity: FocusBlockType, startHour: Int, endHour: Int, score: Double)?
        
        for hour in wakeHour..<endHour {
            let normalizedHour = hour % 24
            let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: tomorrow)!
            let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt)!
            
            // Skip if conflicts with calendar event
            let hasCalendarConflict = calendarManager.tomorrowEvents.contains { event in
                !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
            }
            
            if hasCalendarConflict { continue }
            
            // Find best activity for this hour
            var bestActivity: FocusBlockType = .recovery
            var bestScore: Double = 0
            
            for activity in FocusBlockType.allCases {
                // Apply meal window filtering
                if false { // Meal removed from focus blocks
                    let currentHour = calendar.component(.hour, from: timeAt)
                    let wakeTime = UserPreferencesManager.shared.wakeTime
                    let wakeHour = calendar.component(.hour, from: wakeTime)

                    // Check if current hour is within meal windows
                    let breakfastStart = (wakeHour + 1) % 24
                    let breakfastEnd = (wakeHour + 3) % 24
                    let lunchStart = (wakeHour + 5) % 24
                    let lunchEnd = (wakeHour + 7) % 24
                    let dinnerStart = (wakeHour + 11) % 24
                    let dinnerEnd = (wakeHour + 13) % 24

                    let isInMealWindow = (currentHour >= breakfastStart && currentHour < breakfastEnd) ||
                                       (currentHour >= lunchStart && currentHour < lunchEnd) ||
                                       (currentHour >= dinnerStart && currentHour < dinnerEnd)

                    if !isInMealWindow {
                        continue // Skip meal suggestions outside meal windows
                    }
                }

                let score = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: energyScoringEngine.getUserActivityEnergyScore(for: activity, at: timeAt),
                    activityType: ActivityTypeMapper.activityType(for: activity)
                )

                if score > bestScore {
                    bestScore = score
                    bestActivity = activity
                }
            }

            // Group consecutive hours with same activity
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    schedule.append(block)
                }
                currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
            }
        }

        if let block = currentBlock {
            schedule.append(block)
        }

        // Convert to SuggestedFocusBlock
        return schedule.map { block in
            let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: tomorrow)!

            // Calculate duration with limits (max 120 minutes)
            let blockDurationHours = block.endHour - block.startHour
            let maxDurationMinutes = 120 // Maximum 120 minutes per suggestion
            let maxDurationHours = Double(maxDurationMinutes) / 60.0 // Convert to hours
            let limitedDurationHours = min(Double(blockDurationHours), maxDurationHours)
            let duration = TimeInterval(limitedDurationHours * 3600)

            return SuggestedFocusBlock(
                id: UUID(),
                title: "\(block.activity.rawValue) Block",
                startTime: startTime,
                duration: duration,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour(block.startHour, energyProfileManager: nil),
                reason: "Optimal \(block.activity.rawValue.lowercased()) window (\(Int(block.score))% match)",
                status: .available,
                activityType: ActivityTypeMapper.activityType(for: block.activity)
            )
        }
    }
    
    /// Get best time slots for a specific activity
    /// Used by SmartFocusBlockCreator for activity-specific recommendations
    static func getBestTimeSlotsForActivity(
        activity: FocusBlockType,
        durationMinutes: Int,
        startTime: Date,
        endTime: Date,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool,
        maxSlots: Int = 5
    ) -> [TimeSlot] {
        
        let calendar = Calendar.current
        let duration = TimeInterval(durationMinutes * 60)
        var slots: [TimeSlot] = []
        
        // Generate candidate times every 30 minutes
        var currentTime = startTime
        while currentTime < endTime {
            let slotEnd = currentTime.addingTimeInterval(duration)
            
            // Check for conflicts
            let hasFocusBlockConflict = focusBlockManager.focusBlocks.contains { block in
                block.startTime < slotEnd && block.endTime > currentTime
            }
            
            let hasCalendarConflict = calendarManager.todayEvents.contains { event in
                !event.isAllDay && event.startDate < slotEnd && event.endDate > currentTime
            }
            
            if !hasFocusBlockConflict && !hasCalendarConflict {
                // Calculate energy score for this time slot
                let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil)
                let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: activity, at: currentTime)
                let activityType = ActivityTypeMapper.activityType(for: activity)
                let matchScore = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: energyScore,
                    activityType: activityType
                )
                
                slots.append(TimeSlot(
                    startTime: currentTime,
                    endTime: slotEnd,
                    energyScore: matchScore,
                    activity: activity
                ))
            }
            
            // Move to next 30-minute slot
            currentTime = calendar.date(byAdding: .minute, value: 30, to: currentTime) ?? currentTime.addingTimeInterval(1800)
        }
        
        // Sort by energy score and return top slots
        return slots.sorted { $0.energyScore > $1.energyScore }.prefix(maxSlots).map { $0 }
    }
}

// MARK: - Supporting Models

struct TimeSlot {
    let startTime: Date
    let endTime: Date
    let energyScore: Double
    let activity: FocusBlockType
}

// MARK: - Calendar Manager Extension

extension CalendarManager {
    /// Get tomorrow's events for planning mode
    /// DEPRECATED: Use fetchTomorrowEvents() directly instead
    /// This computed property is kept for backwards compatibility but now uses the correct method
    var tomorrowEvents: [EKEvent] {
        return fetchTomorrowEvents()
    }
}
