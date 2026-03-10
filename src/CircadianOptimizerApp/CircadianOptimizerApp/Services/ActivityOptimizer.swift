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
        wakeHour: Int,
        preferredDurations: [OnboardingActivityType: Int] = [:]
    ) -> ActivityOptimizationResult {
        
        let allActivities = typicalDay.getActivities()
        var optimizedActivities: [OptimizedActivity] = []

        let fixedHours: Set<Int> = typicalDay.getFixedHours()
        var occupiedHours: Set<Int> = fixedHours
        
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
                originalDurationHours: activity.durationHours,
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

        var exerciseEndHour: Int? = nil
        var focusBlockEndHours: [Int: OnboardingActivityType] = [:]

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
                occupiedHours: occupiedHours,
                fixedHours: fixedHours,
                preferredDuration: preferredDurations[activity.type],
                exerciseEndHour: exerciseEndHour,
                focusBlockEndHours: focusBlockEndHours
            )
            optimizedActivities.append(optimized)

            // Track post-exercise dopamine window and focus depletion window
            if activity.type == .exercise {
                exerciseEndHour = (optimized.optimizedStartHour + optimized.durationHours) % 24
            }
            if isFocusActivity(activity.type) {
                let endHour = (optimized.optimizedStartHour + optimized.durationHours) % 24
                focusBlockEndHours[endHour] = activity.type
            }

            for i in 0..<optimized.durationHours {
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
    
    // MARK: - Energy-Demand Scoring

    /// Score how well an energy level matches an activity's demand tier (0.0–1.0)
    private func energyMatchScore(tier: EnergyDemandTier, energy: Double, peakEnergy: Double) -> Double {
        guard peakEnergy > 0 else { return 0.5 }
        let normalized = min(energy / peakEnergy, 1.0)
        switch tier {
        case .high:
            // Prefer the highest-energy slots
            return normalized
        case .mediumHigh:
            // Prefer ~60% of peak
            return 1.0 - abs(normalized - 0.6)
        case .medium:
            // Prefer ~40% of peak
            return 1.0 - abs(normalized - 0.4)
        case .low:
            // Prefer the lowest-energy slots (natural dip)
            return 1.0 - normalized
        }
    }

    /// Circadian timing bonus for an activity at a given absolute hour (0.0–0.4)
    private func circadianBonus(type: OnboardingActivityType, hour: Int, wakeHour: Int) -> Double {
        let h = (hour - wakeHour + 24) % 24  // Hours after wake
        switch type {
        case .deepWork:
            return h >= 2 && h <= 5 ? 0.3 : 0.0
        case .exercise:
            // Primary: cortisol window (wake+1 to wake+3); secondary: afternoon rebound (3–5 PM)
            if h >= 1 && h <= 3 { return 0.3 }
            if hour >= 15 && hour <= 17 { return 0.15 }
            return 0.0
        case .creative:
            return h >= 3 && h <= 6 ? 0.2 : 0.0
        case .learning:
            return h >= 4 && h <= 8 ? 0.2 : 0.0
        case .meeting:
            return hour >= 9 && hour <= 14 ? 0.2 : 0.0
        case .admin:
            return h >= 6 && h <= 13 ? 0.15 : 0.0
        case .recovery, .familyTime, .childcare, .commute, .lunch:
            return 0.0
        }
    }

    /// Find the lowest-energy hour in the afternoon window for Recovery placement
    private func findNadirHour(after minHour: Int, in energyProfile: [Int: Double]) -> Int {
        return energyProfile
            .filter { $0.key >= minHour && $0.key <= 17 }
            .min(by: { $0.value < $1.value })?.key ?? 14
    }

    /// Minimum allowed start hour for an activity (prevents meetings at 6 AM etc.)
    private func getMinimumHourForActivity(_ type: OnboardingActivityType) -> Int {
        switch type {
        case .meeting: return 9
        case .recovery: return 12
        default: return 0
        }
    }

    /// Whether this activity type should be constrained to work hours
    private func isWorkTypeActivity(_ type: OnboardingActivityType) -> Bool {
        switch type {
        case .deepWork, .creative, .admin, .learning, .meeting:
            return true
        case .exercise, .recovery, .familyTime, .childcare, .commute, .lunch:
            return false
        }
    }
    
    /// Returns true for focus-type activities that should compete for highest-energy slots
    private func isFocusActivity(_ type: OnboardingActivityType) -> Bool {
        switch type {
        case .deepWork, .creative, .learning: return true
        default: return false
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
        case .familyTime, .childcare, .commute, .lunch:
            return 0   // Fixed activities - not optimized
        }
    }
    
    /// Optimize a single activity's timing using energy-demand matching.
    /// Guarantees the activity always appears in the output — never silently dropped.
    private func optimizeActivity(
        activity: ActivityWindow,
        energyProfile: [Int: Double],
        wakeHour: Int,
        workHours: [Int],
        occupiedHours: Set<Int>,
        fixedHours: Set<Int> = [],
        preferredDuration: Int? = nil,
        exerciseEndHour: Int? = nil,
        focusBlockEndHours: [Int: OnboardingActivityType] = [:]
    ) -> OptimizedActivity {

        let effectiveDuration = preferredDuration ?? activity.durationHours
        let peakEnergy = energyProfile.values.max() ?? 1.0
        let minHour = getMinimumHourForActivity(activity.type)
        let nadirHour = activity.type == .recovery ? findNadirHour(after: 12, in: energyProfile) : nil

        // Constraint hours respecting the activity-type minimum
        let constraintHours = workHours.filter { $0 >= minHour }
        let constraintSet = Set(constraintHours)

        // Score every candidate start hour — track best conflict-free and best fallback separately
        var bestConflictFreeHour: Int? = nil
        var bestConflictFreeScore = -Double.infinity
        var bestFallbackHour: Int? = nil
        var bestFallbackScore = -Double.infinity

        for startHour in constraintHours {
            let hoursNeeded = (0..<effectiveDuration).map { (startHour + $0) % 24 }

            // All hours must fit within the constraint window
            guard hoursNeeded.allSatisfy({ constraintSet.contains($0) }) else { continue }

            // Hard constraint: never place over a fixed activity's hours
            guard hoursNeeded.allSatisfy({ !fixedHours.contains($0) }) else { continue }

            // Energy match across the whole duration
            // Focus activities always compete for the highest-energy slots
            let effectiveTier: EnergyDemandTier = isFocusActivity(activity.type) ? .high : activity.type.energyDemandTier
            let avgEnergyScore = hoursNeeded.map { hour -> Double in
                let energy = energyProfile[hour] ?? 0.0
                return energyMatchScore(tier: effectiveTier, energy: energy, peakEnergy: peakEnergy)
            }.reduce(0, +) / Double(effectiveDuration)

            // Circadian bonus for this start hour
            let bonus = circadianBonus(type: activity.type, hour: startHour, wakeHour: wakeHour)

            // Recovery: extra bonus for being close to the actual energy nadir
            let nadirBonus: Double
            if let nadir = nadirHour {
                let dist = abs(startHour - nadir)
                nadirBonus = dist == 0 ? 0.4 : (dist == 1 ? 0.2 : (dist == 2 ? 0.1 : 0.0))
            } else {
                nadirBonus = 0.0
            }

            // Post-exercise dopamine bonus: focus activities placed 0–2h after exercise end score higher
            let dopamineBonus: Double
            if isFocusActivity(activity.type), let exEnd = exerciseEndHour {
                let hoursAfterExercise = (startHour - exEnd + 24) % 24
                dopamineBonus = hoursAfterExercise <= 2 ? 0.3 : 0.0
            } else {
                dopamineBonus = 0.0
            }

            // Depletion penalty: focus activities placed within 1h of a DIFFERENT focus block end score lower.
            // Same-type continuation (e.g. Deep Work after Deep Work) is not penalized.
            let depletionPenalty: Double
            if isFocusActivity(activity.type) {
                let isInDepletionWindow = focusBlockEndHours.contains(where: { (endHour, endType) in
                    endType != activity.type &&
                    (startHour - endHour + 24) % 24 <= 1
                })
                depletionPenalty = isInDepletionWindow ? 0.3 : 0.0
            } else {
                depletionPenalty = 0.0
            }

            let score = avgEnergyScore + bonus + nadirBonus + dopamineBonus - depletionPenalty
            let conflictCount = hoursNeeded.filter { occupiedHours.contains($0) }.count

            if conflictCount == 0 {
                if score > bestConflictFreeScore {
                    bestConflictFreeScore = score
                    bestConflictFreeHour = startHour
                }
            } else {
                // Penalise but track: least-bad fallback in case schedule is fully packed
                let fallbackScore = score - Double(conflictCount) * 50.0
                if fallbackScore > bestFallbackScore {
                    bestFallbackScore = fallbackScore
                    bestFallbackHour = startHour
                }
            }
        }

        // Guaranteed placement: conflict-free → fallback → keep original
        let isConstrained: Bool
        let bestStartHour: Int

        if let hour = bestConflictFreeHour {
            bestStartHour = hour
            isConstrained = false
        } else if let hour = bestFallbackHour {
            bestStartHour = hour
            isConstrained = true
            AppLogger.warning("⚠️ [OPTIMIZER] No conflict-free slot for \(activity.type.displayName) — constrained to \(hour):00", category: .energy)
        } else {
            bestStartHour = activity.startHour
            isConstrained = true
            AppLogger.warning("⚠️ [OPTIMIZER] No valid slot for \(activity.type.displayName) — keeping original \(activity.startHour):00", category: .energy)
        }

        // Improvement calculation
        let originalEnergy = calculateAverageEnergy(
            startHour: activity.startHour,
            durationHours: effectiveDuration,
            energyProfile: energyProfile
        )
        let optimizedEnergy = calculateAverageEnergy(
            startHour: bestStartHour,
            durationHours: effectiveDuration,
            energyProfile: energyProfile
        )
        let improvement = optimizedEnergy - originalEnergy

        var improvementPercent = 0.0
        if originalEnergy > 0.01 {
            improvementPercent = (improvement / originalEnergy) * 100.0
            improvementPercent = max(-50.0, min(100.0, improvementPercent))
        } else {
            improvementPercent = improvement * 20.0
            improvementPercent = max(0.0, min(100.0, improvementPercent))
        }

        let reason = isConstrained
            ? "\(formatHour(bestStartHour)) — schedule is packed (suboptimal slot)"
            : generateOptimizationReason(activityType: activity.type, newStartHour: bestStartHour)

        return OptimizedActivity(
            type: activity.type,
            originalStartHour: activity.startHour,
            optimizedStartHour: bestStartHour,
            durationHours: effectiveDuration,
            originalDurationHours: activity.durationHours,
            improvement: improvement,
            improvementPercent: improvementPercent,
            reason: reason,
            isFixed: false
        )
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
        case .familyTime, .childcare, .commute, .lunch:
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
    let durationHours: Int            // Effective duration (may be fatigue-adjusted)
    let originalDurationHours: Int    // Input schedule duration (never adjusted by fatigue)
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
