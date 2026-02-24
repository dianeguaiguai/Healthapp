//
//  ActivityOptimizer.swift
//  CircadianOptimizerApp
//
//  Optimizes activity timing based on circadian rhythm and energy predictions
//

import Foundation

class ActivityOptimizer {
    static let shared = ActivityOptimizer()
    
    private init() {}
    
    /// Optimize activity timing based on energy predictions
    /// - Parameters:
    ///   - typicalDay: User's typical day schedule
    ///   - baselineEnergyProfile: 24-hour baseline energy profile (hour -> score)
    ///   - wakeHour: User's wake hour
    /// - Returns: Optimized activities with new timing + improvement metrics
    func optimizeActivities(
        typicalDay: UserTypicalDay,
        baselineEnergyProfile: [Int: Double],
        wakeHour: Int
    ) -> ActivityOptimizationResult {
        
        let allActivities = typicalDay.getActivities()
        var optimizedActivities: [OptimizedActivity] = []
        
        var occupiedHours: Set<Int> = typicalDay.getFixedHours()
        
        let fixedActivities = allActivities.filter { $0.isFixed }
        let flexibleActivities = allActivities.filter { !$0.isFixed }
        
        let workHours: [Int]
        if typicalDay.workStartHour <= typicalDay.workEndHour {
            workHours = Array(typicalDay.workStartHour...typicalDay.workEndHour)
        } else {
            workHours = Array(typicalDay.workStartHour..<24) + Array(0...typicalDay.workEndHour)
        }
        let allWakingHours = typicalDay.wakingHours
        let workHourSet = Set(workHours)
        
        AppLogger.info("🎯 [OPTIMIZER] Pre-blocked \(occupiedHours.count) hours for fixed activities: \(Array(occupiedHours).sorted())", category: .energy)
        
        for activity in fixedActivities {
            let fixedResult = OptimizedActivity(
                type: activity.type,
                originalStartHour: activity.startHour,
                optimizedStartHour: activity.startHour,
                durationHours: activity.durationHours,
                improvement: 0.0,
                improvementPercent: 0.0,
                reason: "Fixed time block - cannot be moved",
                isFixed: true
            )
            optimizedActivities.append(fixedResult)
            AppLogger.info("🔒 [OPTIMIZER] Fixed activity: \(activity.type.displayName) at \(activity.startHour):00 (locked)", category: .energy)
        }
        
        let sortedActivities = flexibleActivities.sorted { activity1, activity2 in
            return getActivityPriority(activity1.type) > getActivityPriority(activity2.type)
        }
        
        AppLogger.info("🎯 [OPTIMIZER] Optimizing \(flexibleActivities.count) flexible activities (priority-sorted)", category: .energy)
        
        for activity in sortedActivities {
            AppLogger.info("🎯 [OPTIMIZER]   Processing: \(activity.type.displayName) (was \(activity.startHour):00, duration: \(activity.durationHours)h)", category: .energy)
            
            // Work-type activities stay within work hours; personal activities use all waking hours
            let isWorkActivity = workHourSet.contains(activity.startHour) && isWorkTypeActivity(activity.type)
            let constraintHours = isWorkActivity ? workHours : allWakingHours
            
            let optimized = optimizeActivity(
                activity: activity,
                energyProfile: baselineEnergyProfile,
                wakeHour: wakeHour,
                workHours: constraintHours,
                occupiedHours: occupiedHours
            )
            optimizedActivities.append(optimized)
            
            for i in 0..<activity.durationHours {
                let hour = (optimized.optimizedStartHour + i) % 24
                occupiedHours.insert(hour)
            }
            
            AppLogger.info("🎯 [OPTIMIZER]   → Optimized to: \(optimized.optimizedStartHour):00", category: .energy)
        }
        
        AppLogger.info("🎯 [OPTIMIZER] ✅ All activities processed", category: .energy)
        
        optimizedActivities.sort { activity1, activity2 in
            let index1 = allActivities.firstIndex { $0.type == activity1.type && $0.startHour == activity1.originalStartHour } ?? 0
            let index2 = allActivities.firstIndex { $0.type == activity2.type && $0.startHour == activity2.originalStartHour } ?? 0
            return index1 < index2
        }
        
        return ActivityOptimizationResult(
            originalActivities: allActivities,
            optimizedActivities: optimizedActivities
        )
    }
    
    /// Whether this activity type should be constrained to work hours
    private func isWorkTypeActivity(_ type: OnboardingActivityType) -> Bool {
        switch type {
        case .deepWork, .creative, .admin, .learning, .meeting:
            return true
        case .exercise, .recovery, .familyTime, .childcare, .commute:
            return false
        }
    }
    
    /// Get priority for activity type (higher = optimize first)
    /// Higher priority activities get first pick of their ideal time slots
    private func getActivityPriority(_ type: OnboardingActivityType) -> Int {
        switch type {
        case .deepWork:
            return 10  // Highest priority - peak cognitive needs best morning slot
        case .exercise:
            return 9   // Exercise timing is important for energy boost
        case .learning:
            return 7   // Learning after peak focus
        case .creative:
            return 6   // Creative work - flexible timing
        case .meeting:
            return 5   // Meetings - social time
        case .admin:
            return 4   // Low-cognitive tasks
        case .recovery:
            return 2   // Lowest flexible priority — fills remaining gaps
        case .familyTime, .childcare, .commute:
            return 0   // Fixed activities - not optimized
        }
    }
    
    /// Optimize a single activity's timing
    private func optimizeActivity(
        activity: ActivityWindow,
        energyProfile: [Int: Double],
        wakeHour: Int,
        workHours: [Int],
        occupiedHours: Set<Int>
    ) -> OptimizedActivity {
        
        // Get ideal timing rules for this activity type
        let idealTiming = getIdealTimingForActivity(activity.type, wakeHour: wakeHour)
        
        // Find best time window within work hours and ideal range, avoiding occupied hours
        let bestWindow = findBestTimeWindow(
            activityType: activity.type,
            durationHours: activity.durationHours,
            idealStartHour: idealTiming.startHour,
            idealEndHour: idealTiming.endHour,
            energyProfile: energyProfile,
            constrainedToHours: workHours,
            occupiedHours: occupiedHours
        )
        
        // Calculate improvement
        let originalEnergy = calculateAverageEnergy(
            startHour: activity.startHour,
            durationHours: activity.durationHours,
            energyProfile: energyProfile
        )
        
        let optimizedEnergy = calculateAverageEnergy(
            startHour: bestWindow.startHour,
            durationHours: activity.durationHours,
            energyProfile: energyProfile
        )
        
        let improvement = optimizedEnergy - originalEnergy
        
        // Cap improvement percentage to realistic values and handle edge cases
        var improvementPercent = 0.0
        if originalEnergy > 0.01 {
            // Normal case: calculate percentage
            improvementPercent = (improvement / originalEnergy) * 100.0
            // Cap to reasonable range: -50% to +100%
            improvementPercent = max(-50.0, min(100.0, improvementPercent))
        } else {
            // Edge case: originalEnergy near zero, use absolute improvement
            improvementPercent = improvement * 20.0 // Scale to percentage-like value
            improvementPercent = max(0.0, min(100.0, improvementPercent))
        }
        
        return OptimizedActivity(
            type: activity.type,
            originalStartHour: activity.startHour,
            optimizedStartHour: bestWindow.startHour,
            durationHours: activity.durationHours,
            improvement: improvement,
            improvementPercent: improvementPercent,
            reason: bestWindow.reason,
            isFixed: false
        )
    }
    
    /// Get ideal timing range for an activity type based on circadian science
    private func getIdealTimingForActivity(_ type: OnboardingActivityType, wakeHour: Int) -> (startHour: Int, endHour: Int) {
        switch type {
        case .deepWork:
            // Peak cognitive performance: 2-4 hours after wake
            let start = (wakeHour + 2) % 24
            let end = (wakeHour + 5) % 24
            return (start, end)
            
        case .creative:
            // Creative thinking: AVOID afternoon dip (1-3 PM)
            // Best in late morning (10-12) or late afternoon (3-5 PM)
            // Late morning is often better - use 3-5 hours after wake
            let start = (wakeHour + 3) % 24
            let end = (wakeHour + 6) % 24
            return (start, end)
            
        case .meeting:
            // Social energy peaks: 9 AM - 2 PM (never before 9 AM - not reasonable)
            return (9, 14)
            
        case .admin:
            // Low-cognitive tasks: afternoon dip or evening
            let start = (wakeHour + 6) % 24
            let end = (wakeHour + 13) % 24
            return (start, end)
            
        case .learning:
            // Learning: good in morning (after Deep Work peak) or late afternoon
            // 4-7 hours after wake - after the peak focus window
            let start = (wakeHour + 4) % 24
            let end = (wakeHour + 8) % 24
            return (start, end)
            
        case .exercise:
            // Exercise boost: morning (1-2h after wake) or afternoon (3-5 PM)
            let start = (wakeHour + 1) % 24
            let end = 17  // 5 PM
            return (start, end)
            
        case .recovery:
            // Recovery/rest: IDEAL during afternoon dip (1-4 PM)
            // This is when alertness naturally drops - perfect for rest/nap
            return (13, 16)  // 1 PM - 4 PM (fixed hours, not relative to wake)
            
        case .familyTime, .childcare, .commute:
            // Fixed activities - return current position (won't be optimized)
            return (0, 23)
        }
    }
    
    /// Get minimum allowed hour for an activity type (for realistic scheduling)
    private func getMinimumHourForActivity(_ type: OnboardingActivityType) -> Int {
        switch type {
        case .meeting:
            // Meetings shouldn't be scheduled before 9 AM
            return 9
        case .recovery:
            // Recovery/rest shouldn't be in early morning - that's wake-up time!
            // Best during afternoon dip (1-4 PM) or evening
            return 12
        default:
            return 0  // No restriction
        }
    }
    
    /// Find the best time window within an ideal range and work hours constraint
    private func findBestTimeWindow(
        activityType: OnboardingActivityType,
        durationHours: Int,
        idealStartHour: Int,
        idealEndHour: Int,
        energyProfile: [Int: Double],
        constrainedToHours: [Int],
        occupiedHours: Set<Int>
    ) -> (startHour: Int, reason: String) {
        
        // ✅ Get minimum hour constraint for this activity type
        let minimumHour = getMinimumHourForActivity(activityType)
        
        // ✅ Filter work hours to respect minimum hour constraint
        let validWorkHours = constrainedToHours.filter { $0 >= minimumHour }
        
        // ✅ FIX: Default to first valid work hour, not ideal hour (which might be outside work hours)
        var bestStartHour = validWorkHours.first ?? constrainedToHours.first ?? idealStartHour
        var bestAvgEnergy = 0.0
        
        // Search within ideal window AND valid work hours
        let idealHours = idealEndHour >= idealStartHour 
            ? Set(idealStartHour...idealEndHour)
            : Set(idealStartHour..<24).union(Set(0...idealEndHour))
        
        let workHoursSet = Set(validWorkHours)
        let searchHours = Array(idealHours.intersection(workHoursSet)).sorted()
        
        // If no overlap, just use valid work hours
        let finalSearchHours = searchHours.isEmpty ? validWorkHours : searchHours
        
        for startHour in finalSearchHours {
            // ✅ FIX: Check if ANY hour in this window is occupied
            var hasConflict = false
            for i in 0..<durationHours {
                let hour = (startHour + i) % 24
                if occupiedHours.contains(hour) {
                    hasConflict = true
                    break
                }
            }
            
            if hasConflict { continue }  // ✅ Skip this time slot if occupied
            
            // Make sure the entire duration fits within work hours
            var allHoursFit = true
            for i in 0..<durationHours {
                let hour = (startHour + i) % 24
                if !workHoursSet.contains(hour) {
                    allHoursFit = false
                    break
                }
            }
            
            if !allHoursFit { continue }
            
            let avgEnergy = calculateAverageEnergy(
                startHour: startHour,
                durationHours: durationHours,
                energyProfile: energyProfile
            )
            
            if avgEnergy > bestAvgEnergy {
                bestAvgEnergy = avgEnergy
                bestStartHour = startHour
            }
        }
        
        // ✅ FIX: If no unoccupied slot found in ideal window, expand search to all valid work hours
        if bestAvgEnergy == 0.0 {
            for startHour in validWorkHours {
                // Check for conflicts
                var hasConflict = false
                for i in 0..<durationHours {
                    let hour = (startHour + i) % 24
                    if occupiedHours.contains(hour) {
                        hasConflict = true
                        break
                    }
                }
                
                if hasConflict { continue }
                
                // Make sure entire duration fits
                var allHoursFit = true
                for i in 0..<durationHours {
                    let hour = (startHour + i) % 24
                    if !workHoursSet.contains(hour) {
                        allHoursFit = false
                        break
                    }
                }
                
                if !allHoursFit { continue }
                
                let avgEnergy = calculateAverageEnergy(
                    startHour: startHour,
                    durationHours: durationHours,
                    energyProfile: energyProfile
                )
                
                if avgEnergy > bestAvgEnergy {
                    bestAvgEnergy = avgEnergy
                    bestStartHour = startHour
                }
            }
        }
        
        // ✅ FIX: If no valid slot was found (energy still 0), keep within valid work hours
        if bestAvgEnergy == 0.0 {
            // Last resort: use first available valid work hour that fits
            let validHoursSet = Set(validWorkHours)
            for startHour in validWorkHours {
                var allHoursFit = true
                for i in 0..<durationHours {
                    let hour = (startHour + i) % 24
                    if !validHoursSet.contains(hour) {
                        allHoursFit = false
                        break
                    }
                }
                if allHoursFit {
                    bestStartHour = startHour
                    break
                }
            }
            AppLogger.warning("⚠️ [OPTIMIZER] No optimal slot found for \(activityType.displayName), using first available: \(bestStartHour):00", category: .energy)
        }
        
        // Generate reason
        let reason = generateOptimizationReason(
            activityType: activityType,
            newStartHour: bestStartHour
        )
        
        return (bestStartHour, reason)
    }
    
    /// Calculate average energy for a time window
    private func calculateAverageEnergy(
        startHour: Int,
        durationHours: Int,
        energyProfile: [Int: Double]
    ) -> Double {
        var totalEnergy = 0.0
        var count = 0
        
        for i in 0..<durationHours {
            let hour = (startHour + i) % 24
            if let energy = energyProfile[hour] {
                totalEnergy += energy
                count += 1
            }
        }
        
        return count > 0 ? totalEnergy / Double(count) : 0.0
    }
    
    /// Generate human-readable reason for optimization
    private func generateOptimizationReason(activityType: OnboardingActivityType, newStartHour: Int) -> String {
        let timeFormatted = formatHour(newStartHour)
        
        switch activityType {
        case .deepWork:
            return "Move to \(timeFormatted) when your focus peaks"
        case .creative:
            return "Move to \(timeFormatted) when creativity is highest"
        case .meeting:
            return "Move to \(timeFormatted) when social energy peaks"
        case .admin:
            return "Move to \(timeFormatted) to save peak hours for focus work"
        case .learning:
            return "Move to \(timeFormatted) for better learning retention"
        case .exercise:
            return "Move to \(timeFormatted) for maximum energy boost"
        case .recovery:
            return "Move to \(timeFormatted) during your natural energy dip"
        case .familyTime, .childcare, .commute:
            return "Fixed time block - cannot be moved"
        }
    }
    
    /// Format hour for display (e.g., "10 AM")
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
}

// MARK: - Result Models

struct ActivityOptimizationResult {
    let originalActivities: [ActivityWindow]
    let optimizedActivities: [OptimizedActivity]
    
    /// Get the top 2 most impactful suggestions (excludes fixed activities)
    func getTopSuggestions(limit: Int = 2) -> [OptimizedActivity] {
        return optimizedActivities
            .filter { !$0.isFixed && $0.improvementPercent > 5.0 } // Only flexible activities with >5% improvement
            .sorted { $0.improvementPercent > $1.improvementPercent }
            .prefix(limit)
            .map { $0 }
    }
    
    /// Check if any flexible activities need optimization
    var hasSignificantImprovements: Bool {
        return optimizedActivities.contains { !$0.isFixed && $0.improvementPercent > 5.0 }
    }
    
    /// Get only flexible (non-fixed) optimized activities
    var flexibleOptimizedActivities: [OptimizedActivity] {
        return optimizedActivities.filter { !$0.isFixed }
    }
    
    /// Get only fixed activities
    var fixedActivities: [OptimizedActivity] {
        return optimizedActivities.filter { $0.isFixed }
    }
}

struct OptimizedActivity {
    let type: OnboardingActivityType
    let originalStartHour: Int
    let optimizedStartHour: Int
    let durationHours: Int
    let improvement: Double           // Raw energy score improvement
    let improvementPercent: Double    // Percentage improvement
    let reason: String                // Human-readable reason
    let isFixed: Bool                 // Whether this activity is fixed (cannot be optimized)
    
    /// Check if activity should be moved
    var shouldMove: Bool {
        return !isFixed && originalStartHour != optimizedStartHour && improvementPercent > 5.0
    }
    
    /// Get time shift description (e.g., "1 hour later")
    func getTimeShiftDescription() -> String {
        let diff = (optimizedStartHour - originalStartHour + 24) % 24
        
        if diff == 0 {
            return "Keep at current time"
        } else if diff == 1 {
            return "Move 1 hour later"
        } else if diff == 23 {
            return "Move 1 hour earlier"
        } else if diff < 12 {
            return "Move \(diff) hours later"
        } else {
            return "Move \(24 - diff) hours earlier"
        }
    }
    
    /// Format original time window
    func formatOriginalWindow() -> String {
        return formatTimeWindow(startHour: originalStartHour)
    }
    
    /// Format optimized time window
    func formatOptimizedWindow() -> String {
        return formatTimeWindow(startHour: optimizedStartHour)
    }
    
    private func formatTimeWindow(startHour: Int) -> String {
        let endHour = (startHour + durationHours) % 24
        let startFormatted = formatHour(startHour)
        let endFormatted = formatHour(endHour)
        return "\(startFormatted) - \(endFormatted)"
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
}
