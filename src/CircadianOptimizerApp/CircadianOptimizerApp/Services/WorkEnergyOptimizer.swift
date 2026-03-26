import Foundation

// MARK: - Work Energy Optimizer Service
/// Optimizes daily schedule to maximize work energy using dopamine multipliers and user preferences
class WorkEnergyOptimizer {
    static let shared = WorkEnergyOptimizer()
    
    private init() {}
    
    /// Optimize schedule to maximize work energy
    func optimizeForWorkEnergy(
        baselineEnergyProfile: [Int: Double],
        workStartHour: Int,
        workEndHour: Int,
        userPreferences: UserPreferencesManager,
        userHabits: OnboardingHealthData
    ) -> OptimizedWorkSchedule? {
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Starting work energy optimization", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Work hours: \(workStartHour):00 - \(workEndHour):00", category: .energy)
        
        // 1. Load user preferences (pass baseline profile for relative thresholds)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Loading user preferences...", category: .energy)
        let energyRequirements = getUserEnergyRequirements(
            userPreferences: userPreferences,
            baselineProfile: baselineEnergyProfile
        )
        let focusDuration = getUserFocusDuration(userPreferences: userPreferences)
        let dopamineProfile = getUserDopamineProfile(userPreferences: userPreferences)
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ✅ Loaded preferences:", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Focus duration: \(Int(focusDuration/60)) minutes", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Exercise sensitivity: \(dopamineProfile.exerciseSensitivity)", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Winner effect sensitivity: \(dopamineProfile.winnerEffectSensitivity)", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - High-energy activities: \(userPreferences.highEnergyActivities)", category: .energy)
        
        // 2. Identify work hours
        let workHours = getWorkHours(start: workStartHour, end: workEndHour)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Work hours set: \(workHours.sorted())", category: .energy)
        
        // 3. Generate candidate schedules
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Generating candidate schedules...", category: .energy)
        let candidates = generateWorkEnergyOptimizedSchedules(
            baselineProfile: baselineEnergyProfile,
            workHours: workHours,
            energyRequirements: energyRequirements,
            focusDuration: focusDuration,
            dopamineProfile: dopamineProfile,
            highEnergyActivities: Set(userPreferences.highEnergyActivities),
            userHabits: userHabits
        )
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Generated \(candidates.count) candidate schedules", category: .energy)
        
        // 4. Simulate and score each schedule
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Simulating schedules...", category: .energy)
        var scoredSchedules: [(schedule: OptimizedWorkSchedule, workEnergy: Double)] = []
        
        for (index, schedule) in candidates.enumerated() {
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ──────────────────────────────────────", category: .energy)
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Simulating Schedule \(index + 1): \(schedule.strategy)", category: .energy)
            
            let workEnergy = simulateWorkEnergy(
                schedule: schedule,
                baselineProfile: baselineEnergyProfile,
                workHours: workHours,
                energyRequirements: energyRequirements,
                dopamineProfile: dopamineProfile,
                userHabits: userHabits  // ✅ Pass onboarding data
            )
            
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ✅ Schedule \(index + 1) work energy: \(String(format: "%.2f", workEnergy))", category: .energy)
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Activities: \(schedule.activities.count)", category: .energy)
            
            scoredSchedules.append((schedule: schedule, workEnergy: workEnergy))
        }
        
        // 5. Find best schedule (prefer schedules with activities)
        let validSchedules = scoredSchedules.filter { !$0.schedule.activities.isEmpty }
        let bestSchedule: (schedule: OptimizedWorkSchedule, workEnergy: Double)
        
        if !validSchedules.isEmpty {
            // Prefer schedules with activities
            guard let best = validSchedules.max(by: { $0.workEnergy < $1.workEnergy }) else {
                AppLogger.error("🎯 [WORK_ENERGY_OPTIMIZER] ❌ No valid schedules found", category: .energy)
                return nil
            }
            bestSchedule = best
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Selected from \(validSchedules.count) valid schedules with activities", category: .energy)
        } else {
            // Fallback: if all schedules are empty, use the one with highest baseline work energy
            guard let fallback = scoredSchedules.max(by: { $0.workEnergy < $1.workEnergy }) else {
                AppLogger.error("🎯 [WORK_ENERGY_OPTIMIZER] ❌ No valid schedules found", category: .energy)
                return nil
            }
            bestSchedule = fallback
            AppLogger.warning("🎯 [WORK_ENERGY_OPTIMIZER] ⚠️ All schedules empty, using fallback with highest baseline work energy", category: .energy)
        }
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] 🏆 BEST SCHEDULE SELECTED", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Strategy: \(bestSchedule.schedule.strategy)", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Work Energy: \(String(format: "%.2f", bestSchedule.workEnergy))", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Total Activities: \(bestSchedule.schedule.activities.count)", category: .energy)
        
        // Log activity details
        for (index, activity) in bestSchedule.schedule.activities.enumerated() {
            let startHour = Calendar.current.component(.hour, from: activity.startTime)
            let startMinute = Calendar.current.component(.minute, from: activity.startTime)
            let durationMin = Int(activity.duration / 60)
            
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Activity \(index + 1): \(activity.type.displayName) at \(String(format: "%02d:%02d", startHour, startMinute)) for \(durationMin)min", category: .energy)
        }
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        
        // Create final schedule with calculated work energy
        let finalSchedule = OptimizedWorkSchedule(
            activities: bestSchedule.schedule.activities,
            workEnergy: bestSchedule.workEnergy,
            strategy: bestSchedule.schedule.strategy
        )
        
        return finalSchedule
    }
    
    // MARK: - User Preferences Loading
    
    /// ✅ Made internal so GA optimizer can access it
    func getUserEnergyRequirements(
        userPreferences: UserPreferencesManager,
        baselineProfile: [Int: Double]? = nil
    ) -> [FocusBlockType: Double] {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Loading energy requirements...", category: .energy)
        
        var requirements: [FocusBlockType: Double] = [:]
        
        // Calculate baseline statistics for relative thresholds
        let baselineMax: Double
        let baselineMedian: Double
        let baselineMin: Double
        
        if let profile = baselineProfile, !profile.isEmpty {
            let scores = profile.values.sorted()
            baselineMax = scores.max() ?? 3.0
            baselineMin = scores.min() ?? 1.0
            baselineMedian = scores.count > 0 ? scores[scores.count / 2] : 2.0
        } else {
            // Fallback defaults (more realistic)
            baselineMax = 5.0
            baselineMedian = 3.0
            baselineMin = 1.0
        }
        
        // ✅ FIX: Use more reasonable thresholds that adapt to user's actual energy levels
        // Strategy: Use relative thresholds but cap them to be achievable
        // - High-energy activities: 50-55% of max (more achievable than 60%)
        // - Default activities: 35-40% of max (very achievable)
        // - But ensure they're not too low (at least 50% of median for high-energy)
        let highEnergyThreshold = baselineMax * 0.55  // ✅ REDUCED from 0.6 to 0.55
        let defaultThreshold = baselineMax * 0.38     // ✅ REDUCED from 0.4 to 0.38
        
        // ✅ FIX: More reasonable minimums - don't force too high if user has low baseline
        // High-energy: at least 50% of median (was 80% - too high for low-energy users)
        // Default: at least 40% of median (was 60% - too high)
        let finalHighEnergyThreshold = max(highEnergyThreshold, baselineMedian * 0.5)  // ✅ REDUCED from 0.8
        let finalDefaultThreshold = max(defaultThreshold, baselineMedian * 0.4)          // ✅ REDUCED from 0.6
        
        // ✅ ADD: Cap maximums to prevent unrealistic requirements
        // Even high-energy activities shouldn't require more than 4.5 (75% of max scale)
        // This prevents issues when baselineMax is very high
        let cappedHighEnergyThreshold = min(finalHighEnergyThreshold, 4.5)
        let cappedDefaultThreshold = min(finalDefaultThreshold, 3.5)
        
        let highEnergyActivities = Set(userPreferences.highEnergyActivities)
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] High-energy activities: \(highEnergyActivities)", category: .energy)
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Baseline stats - max: \(String(format: "%.2f", baselineMax)), median: \(String(format: "%.2f", baselineMedian)), min: \(String(format: "%.2f", baselineMin))", category: .energy)
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] High-energy threshold: \(String(format: "%.2f", cappedHighEnergyThreshold)) (was \(String(format: "%.2f", finalHighEnergyThreshold))), default: \(String(format: "%.2f", cappedDefaultThreshold)) (was \(String(format: "%.2f", finalDefaultThreshold)))", category: .energy)
        
        for activityType in FocusBlockType.userSelectableTypes {
            if highEnergyActivities.contains(activityType.rawValue) {
                requirements[activityType] = cappedHighEnergyThreshold
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   \(activityType.rawValue): \(String(format: "%.2f", cappedHighEnergyThreshold)) (high-energy)", category: .energy)
            } else {
                requirements[activityType] = cappedDefaultThreshold
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   \(activityType.rawValue): \(String(format: "%.2f", cappedDefaultThreshold)) (default)", category: .energy)
            }
        }
        
        return requirements
    }
    
    /// ✅ Made internal so GA optimizer can access it
    func getUserFocusDuration(
        userPreferences: UserPreferencesManager
    ) -> TimeInterval {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Loading focus duration preference...", category: .energy)
        
        var maxDuration: TimeInterval = 60 * 60 // Default: 60 minutes
        
        // Check deep work baseline
        if let deepWorkBaseline = userPreferences.getActivityFatigueBaseline(FocusBlockType.deepWork.rawValue) {
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Found deep work baseline: maxBlocks=\(deepWorkBaseline.maxBlocksBeforeFatigue)", category: .energy)
            
            switch deepWorkBaseline.maxBlocksBeforeFatigue {
            case "1-2":
                maxDuration = 60 * 60
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   → Duration: 60min (1-2 blocks)", category: .energy)
            case "3-4":
                maxDuration = 90 * 60
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   → Duration: 90min (3-4 blocks)", category: .energy)
            case "5+":
                maxDuration = 120 * 60
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   → Duration: 120min (5+ blocks)", category: .energy)
            default:
                maxDuration = 60 * 60
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   → Duration: 60min (default)", category: .energy)
            }
        } else {
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] No deep work baseline found, using default: 60min", category: .energy)
        }
        
        return maxDuration
    }
    
    /// ✅ Made internal so GA optimizer can access it
    func getUserDopamineProfile(
        userPreferences: UserPreferencesManager
    ) -> DopamineSensitivityProfile {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Loading dopamine profile...", category: .energy)
        
        if let baseline = userPreferences.getDopamineBaseline() {
            let profile = DopamineSensitivityProfile(from: baseline)
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] ✅ Loaded dopamine profile:", category: .energy)
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   - Exercise: \(baseline.exerciseSensitivity) → \(profile.exerciseSensitivity)", category: .energy)
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   - Winner Effect: \(baseline.winnerEffectSensitivity) → \(profile.winnerEffectSensitivity)", category: .energy)
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   - Novelty: \(baseline.noveltySeeking) → \(profile.noveltyBonus)", category: .energy)
            return profile
        } else {
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] ⚠️ No dopamine baseline found, using defaults", category: .energy)
            return DopamineSensitivityProfile.default
        }
    }
    
    // MARK: - Schedule Generation
    
    private func generateWorkEnergyOptimizedSchedules(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>,
        userHabits: OnboardingHealthData
    ) -> [OptimizedWorkSchedule] {
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Generating candidate schedules...", category: .energy)
        
        var candidates: [OptimizedWorkSchedule] = []
        
        // Strategy 1: Exercise before work (if user is exercise-sensitive)
        if dopamineProfile.exerciseSensitivity >= 1.2 {
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Strategy 1: Exercise before work (sensitivity: \(dopamineProfile.exerciseSensitivity))", category: .energy)
            candidates.append(generateExerciseBeforeWorkSchedule(
                baselineProfile: baselineProfile,
                workHours: workHours,
                energyRequirements: energyRequirements,
                focusDuration: focusDuration,
                dopamineProfile: dopamineProfile,
                highEnergyActivities: highEnergyActivities
            ))
        }
        
        // Strategy 2: Stacked dopamine (if user has high winner effect sensitivity)
        if dopamineProfile.winnerEffectSensitivity >= 1.2 {
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Strategy 2: Stacked dopamine (winner effect: \(dopamineProfile.winnerEffectSensitivity))", category: .energy)
            candidates.append(generateStackedDopamineSchedule(
                baselineProfile: baselineProfile,
                workHours: workHours,
                energyRequirements: energyRequirements,
                focusDuration: focusDuration,
                dopamineProfile: dopamineProfile,
                highEnergyActivities: highEnergyActivities
            ))
        }
        
        // Strategy 3: Peak hours (always include)
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Strategy 3: Peak hours scheduling", category: .energy)
        candidates.append(generatePeakHoursSchedule(
            baselineProfile: baselineProfile,
            workHours: workHours,
            energyRequirements: energyRequirements,
            focusDuration: focusDuration,
            dopamineProfile: dopamineProfile,
            highEnergyActivities: highEnergyActivities
        ))
        
        // Strategy 4: Recovery boost (always include)
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Strategy 4: Recovery boost", category: .energy)
        candidates.append(generateRecoveryBoostSchedule(
            baselineProfile: baselineProfile,
            workHours: workHours,
            energyRequirements: energyRequirements,
            focusDuration: focusDuration,
            dopamineProfile: dopamineProfile,
            highEnergyActivities: highEnergyActivities
        ))
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Generated \(candidates.count) candidate schedules", category: .energy)
        return candidates
    }
    
    private func generateExerciseBeforeWorkSchedule(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>
    ) -> OptimizedWorkSchedule {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Generating exercise-before-work schedule...", category: .energy)
        
        guard let workStart = workHours.min() else {
            AppLogger.error("🎯 [WORK_ENERGY_OPTIMIZER] ❌ No work start hour found", category: .energy)
            return OptimizedWorkSchedule(activities: [], workEnergy: 0, strategy: "none")
        }
        
        // Exercise timing based on sensitivity
        let exerciseOffset: Int
        switch dopamineProfile.exerciseSensitivity {
        case 1.5: exerciseOffset = 1
        case 1.2: exerciseOffset = 1
        case 1.0: exerciseOffset = 2
        default: exerciseOffset = 3
        }
        
        let exerciseHour = (workStart - exerciseOffset + 24) % 24
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Exercise at hour \(exerciseHour) (\(exerciseOffset)h before work)", category: .energy)
        
        let exerciseStart = createTime(hour: exerciseHour, minute: 0)
        let exerciseEnd = exerciseStart.addingTimeInterval(30 * 60)
        
        // Focus blocks
        var focusBlocks: [ScheduledActivity] = []
        let workStartTime = createTime(hour: workStart, minute: 0)
        let activitiesToSchedule = getHighEnergyActivitiesToSchedule(
            highEnergyActivities: highEnergyActivities,
            workHours: workHours,
            workStart: workStart
        )
        
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Scheduling \(activitiesToSchedule.count) focus blocks", category: .energy)
        
        for (index, activityType) in activitiesToSchedule.enumerated() {
            // Calculate start time: work start + (index * duration) + (index * spacing)
            let spacingMinutes = 15 // 15 minutes between blocks
            let blockStart = workStartTime.addingTimeInterval(
                Double(index) * focusDuration + Double(index) * Double(spacingMinutes) * 60
            )
            let blockEnd = blockStart.addingTimeInterval(focusDuration)
            let blockStartHour = Calendar.current.component(.hour, from: blockStart)
            
            // Check if still in work hours and doesn't overlap
            if workHours.contains(blockStartHour) {
                let candidate = ScheduledActivity(
                    type: .focusBlock(activityType),
                    startTime: blockStart,
                    endTime: blockEnd,
                    duration: focusDuration,
                    intensity: nil
                )
                
                if !hasOverlap(newActivity: candidate, existingActivities: focusBlocks) {
                    focusBlocks.append(candidate)
                    AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     Focus block \(index + 1): \(activityType.rawValue) at \(blockStartHour):00", category: .energy)
                } else {
                    AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     Focus block \(index + 1): Skipped due to overlap", category: .energy)
                }
            }
        }
        
        return OptimizedWorkSchedule(
            activities: [
                ScheduledActivity(
                    type: .exercise,
                    startTime: exerciseStart,
                    endTime: exerciseEnd,
                    duration: 30 * 60,
                    intensity: .moderate
                )
            ] + focusBlocks,
            workEnergy: 0,
            strategy: "Exercise Before Work"
        )
    }
    
    private func generateStackedDopamineSchedule(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>
    ) -> OptimizedWorkSchedule {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Generating stacked dopamine schedule...", category: .energy)
        
        guard let workStart = workHours.min() else {
            return OptimizedWorkSchedule(activities: [], workEnergy: 0, strategy: "none")
        }
        
        var activities: [ScheduledActivity] = []
        let workStartTime = createTime(hour: workStart, minute: 0)
        
        // Exercise 1 hour before work
        let exerciseHour = (workStart - 1 + 24) % 24
        let exerciseStart = createTime(hour: exerciseHour, minute: 0)
        activities.append(ScheduledActivity(
            type: .exercise,
            startTime: exerciseStart,
            endTime: exerciseStart.addingTimeInterval(30 * 60),
            duration: 30 * 60,
            intensity: .moderate
        ))
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Exercise at \(exerciseHour):00", category: .energy)
        
        // Focus block 1
        let focus1Start = workStartTime.addingTimeInterval(60 * 60)
        activities.append(ScheduledActivity(
            type: .focusBlock(.deepWork),
            startTime: focus1Start,
            endTime: focus1Start.addingTimeInterval(focusDuration),
            duration: focusDuration,
            intensity: nil
        ))
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Focus block 1 at \(workStart + 1):00", category: .energy)
        
        // Recovery
        let recoveryHour = workStart + 5
        if workHours.contains(recoveryHour) {
            let recoveryStart = createTime(hour: recoveryHour, minute: 0)
            activities.append(ScheduledActivity(
                type: .recovery(.music),
                startTime: recoveryStart,
                endTime: recoveryStart.addingTimeInterval(20 * 60),
                duration: 20 * 60,
                intensity: nil
            ))
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Recovery at \(recoveryHour):00", category: .energy)
        }
        
        // Focus block 2
        let focus2Start = workStartTime.addingTimeInterval(6 * 60 * 60)
        if workHours.contains(workStart + 6) {
            activities.append(ScheduledActivity(
                type: .focusBlock(.creative),
                startTime: focus2Start,
                endTime: focus2Start.addingTimeInterval(focusDuration),
                duration: focusDuration,
                intensity: nil
            ))
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Focus block 2 at \(workStart + 6):00", category: .energy)
        }
        
        return OptimizedWorkSchedule(
            activities: activities,
            workEnergy: 0,
            strategy: "Stacked Dopamine"
        )
    }
    
    private func generatePeakHoursSchedule(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>
    ) -> OptimizedWorkSchedule {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Generating peak hours schedule...", category: .energy)
        
        guard let workStart = workHours.min() else {
            return OptimizedWorkSchedule(activities: [], workEnergy: 0, strategy: "none")
        }
        
        var activities: [ScheduledActivity] = []
        
        // Find peak energy hours within work hours
        let workHourScores = workHours.compactMap { hour -> (hour: Int, score: Double)? in
            guard let score = baselineProfile[hour], score > 0 else { return nil }
            return (hour: hour, score: score)
        }.sorted { $0.score > $1.score }
        
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Found \(workHourScores.count) work hours with energy data", category: .energy)
        if workHourScores.count >= 3 {
            let top3 = workHourScores.prefix(3).map { "\($0.hour):00 (\(String(format: "%.2f", $0.score)))" }.joined(separator: ", ")
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Top 3 peak hours: \(top3)", category: .energy)
        }
        
        let activitiesToSchedule = getHighEnergyActivitiesToSchedule(
            highEnergyActivities: highEnergyActivities,
            workHours: workHours,
            workStart: workStart
        )
        
        for (index, activityType) in activitiesToSchedule.enumerated() {
            guard index < workHourScores.count else { break }
            
            let peakHour = workHourScores[index].hour
            let requirement = energyRequirements[activityType] ?? 2.0  // Lower fallback
            let peakScore = baselineProfile[peakHour] ?? 0
            
            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]   Checking \(activityType.rawValue) at \(peakHour):00 (score: \(String(format: "%.2f", peakScore)), requirement: \(String(format: "%.2f", requirement)))", category: .energy)
            
            if peakScore >= requirement {
                // Try to schedule at peak hour, but check for overlaps
                var scheduledStart: Date?
                var scheduledHour: Int = peakHour
                
                // First, try the peak hour
                let peakStart = createTime(hour: peakHour, minute: 0)
                let candidateActivity = ScheduledActivity(
                    type: .focusBlock(activityType),
                    startTime: peakStart,
                    endTime: peakStart.addingTimeInterval(focusDuration),
                    duration: focusDuration,
                    intensity: nil
                )
                
                if !hasOverlap(newActivity: candidateActivity, existingActivities: activities) {
                    scheduledStart = peakStart
                } else {
                    // Find next available slot after previous activity
                    if let lastActivity = activities.last {
                        let lastEndHour = Calendar.current.component(.hour, from: lastActivity.endTime)
                        let lastEndMinute = Calendar.current.component(.minute, from: lastActivity.endTime)
                        
                        // Start after previous activity ends, with some spacing
                        let nextStartHour = lastEndHour
                        let nextStartMinute = lastEndMinute + 15 // 15 min spacing
                        
                        // Normalize minutes
                        let normalizedHour = nextStartHour + (nextStartMinute / 60)
                        let normalizedMinute = nextStartMinute % 60
                        scheduledHour = normalizedHour % 24
                        
                        scheduledStart = createTime(hour: scheduledHour, minute: normalizedMinute)
                        
                        // Verify it's still in work hours and doesn't overlap
                        if workHours.contains(scheduledHour) {
                            let newCandidate = ScheduledActivity(
                                type: .focusBlock(activityType),
                                startTime: scheduledStart!,
                                endTime: scheduledStart!.addingTimeInterval(focusDuration),
                                duration: focusDuration,
                                intensity: nil
                            )
                            
                            if hasOverlap(newActivity: newCandidate, existingActivities: activities) {
                                // Still overlaps, skip this activity
                                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     ❌ Skipped \(activityType.rawValue) - no available slot without overlap", category: .energy)
                                continue
                            }
                        } else {
                            // Outside work hours, skip
                            AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     ❌ Skipped \(activityType.rawValue) - would be outside work hours", category: .energy)
                            continue
                        }
                    } else {
                        // No previous activity, but peak hour overlaps (shouldn't happen), skip
                        continue
                    }
                }
                
                if let start = scheduledStart {
                    activities.append(ScheduledActivity(
                        type: .focusBlock(activityType),
                        startTime: start,
                        endTime: start.addingTimeInterval(focusDuration),
                        duration: focusDuration,
                        intensity: nil
                    ))
                    let startHour = Calendar.current.component(.hour, from: start)
                    let startMinute = Calendar.current.component(.minute, from: start)
                    AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     ✅ Scheduled \(activityType.rawValue) at \(startHour):\(String(format: "%02d", startMinute))", category: .energy)
                }
            } else {
                AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER]     ❌ Skipped (score \(String(format: "%.2f", peakScore)) < requirement \(String(format: "%.2f", requirement)))", category: .energy)
            }
        }
        
        return OptimizedWorkSchedule(
            activities: activities,
            workEnergy: 0,
            strategy: "Peak Hours"
        )
    }
    
    private func generateRecoveryBoostSchedule(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>
    ) -> OptimizedWorkSchedule {
        AppLogger.debug("🎯 [WORK_ENERGY_OPTIMIZER] Generating recovery boost schedule...", category: .energy)
        
        guard let workStart = workHours.min() else {
            return OptimizedWorkSchedule(activities: [], workEnergy: 0, strategy: "none")
        }
        
        var activities: [ScheduledActivity] = []
        let workStartTime = createTime(hour: workStart, minute: 0)
        
        // Focus block in morning
        let morningFocus = workStartTime.addingTimeInterval(60 * 60)
        activities.append(ScheduledActivity(
            type: .focusBlock(.deepWork),
            startTime: morningFocus,
            endTime: morningFocus.addingTimeInterval(focusDuration),
            duration: focusDuration,
            intensity: nil
        ))
        
        // Recovery during afternoon dip
        let recoveryHour = workStart + 5
        if workHours.contains(recoveryHour) {
            let recoveryStart = createTime(hour: recoveryHour, minute: 0)
            activities.append(ScheduledActivity(
                type: .recovery(.music),
                startTime: recoveryStart,
                endTime: recoveryStart.addingTimeInterval(20 * 60),
                duration: 20 * 60,
                intensity: nil
            ))
        }
        
        // Second focus block after recovery
        let afternoonFocus = workStartTime.addingTimeInterval(6 * 60 * 60)
        if workHours.contains(workStart + 6) {
            activities.append(ScheduledActivity(
                type: .focusBlock(.creative),
                startTime: afternoonFocus,
                endTime: afternoonFocus.addingTimeInterval(focusDuration),
                duration: focusDuration,
                intensity: nil
            ))
        }
        
        return OptimizedWorkSchedule(
            activities: activities,
            workEnergy: 0,
            strategy: "Recovery Boost"
        )
    }
    
    // MARK: - Simulation
    
    /// Simulate work energy using the scientific energy scoring engine
    /// Uses the same approach as OnboardingBaselineEnergyGenerator for consistency
    /// ✅ Made internal so GA optimizer can use it
    func simulateWorkEnergy(
        schedule: OptimizedWorkSchedule,
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        dopamineProfile: DopamineSensitivityProfile,
        userHabits: OnboardingHealthData? = nil,  // ✅ ADD: For generating health data
        onboardingReport: OnboardingHealthReport? = nil  // ✅ ADD: Pass report for sleep/light data
    ) -> Double {
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] Simulating schedule: \(schedule.strategy)", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Using scientific energy scoring engine", category: .energy)
        
        // Get energy scoring engine (same as OnboardingBaselineEnergyGenerator)
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // ✅ CRITICAL FIX: Ensure work schedule optimization uses same sleep data as baseline
        // Priority: 1) Report's sleep analysis (7-day median), 2) Onboarding data, 3) Current HealthKit data
        let healthKitManager = HealthKitManager.shared
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        
        // Use report's sleep analysis for consistency with baseline (most accurate 7-day median)
        if let report = onboardingReport {
            let medianSleepHours = report.sleepAnalysis.averageHours
            let targetSleepSeconds = AppConstants.Sleep.targetHours // 8h
            let medianSleepSeconds = medianSleepHours * 3600
            let medianSleepDebt = max(0, targetSleepSeconds - medianSleepSeconds)
            
            // Temporarily set HealthKit to use report's sleep analysis
            healthKitManager.lastNightSleep = medianSleepSeconds
            healthKitManager.sleepDebt = medianSleepDebt
            
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Using report sleep data (7-day median): \(medianSleepHours)h, sleep debt: \(medianSleepDebt/3600)h", category: .energy)
        }
        
        defer {
            // Restore original values after calculation
            healthKitManager.sleepDebt = originalSleepDebt
            healthKitManager.lastNightSleep = originalLastNightSleep
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Restored original HealthKit sleep values", category: .energy)
        }
        
        // Convert scheduled activities to TemporaryHealthData format
        var exerciseSessions: [ExerciseSession] = []
        var focusBlocks: [FocusBlock] = []
        
        // ✅ FIX: Pre-calculate sample times to ensure completedAt is set correctly
        // We sample at 30 minutes past each hour, so ensure activities are marked as completed
        // slightly before the sample time if they end at the sample time
        let sampleTimes = workHours.sorted().compactMap { hour in
            calendar.date(bySettingHour: hour, minute: 30, second: 0, of: today)
        }
        
        for activity in schedule.activities {
            switch activity.type {
            case .exercise:
                exerciseSessions.append(ExerciseSession(
                    id: UUID(),
                    startDate: activity.startTime,
                    duration: activity.duration,
                    intensity: activity.intensity ?? .moderate,
                    averageHeartRate: nil,
                    activityType: "Running",
                    source: .manual,
                    healthKitWorkoutId: nil
                ))
                let exerciseHour = calendar.component(.hour, from: activity.startTime)
                let exerciseMinute = calendar.component(.minute, from: activity.startTime)
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Added exercise: \(String(format: "%02d:%02d", exerciseHour, exerciseMinute)) for \(Int(activity.duration/60))min", category: .energy)
            case .focusBlock(let focusType):
                // ✅ CRITICAL: Mark focus blocks as completed to trigger winner effect
                var focusBlock = FocusBlock(
                    title: "\(focusType.rawValue) Block",
                    startTime: activity.startTime,
                    duration: activity.duration,
                    tcmPhase: "optimized",
                    type: focusType,
                    eventIdentifier: nil,
                    reminderOffsetMinutes: nil
                )
                // Mark as completed so DopamineMultiplierCalculator sees it
                focusBlock.isCompleted = true
                
                // ✅ FIX: Set completedAt to be slightly before sample time if activity ends at sample time
                // This ensures energy cost is not applied when sampling at 30 minutes past the hour
                var completedAt = activity.endTime
                if let matchingSampleTime = sampleTimes.first(where: { sampleTime in
                    // Check if activity ends at or very close to sample time (within 1 minute)
                    abs(activity.endTime.timeIntervalSince(sampleTime)) < 60
                }) {
                    // Set completedAt to 1 minute before sample time to ensure no cost is applied
                    completedAt = calendar.date(byAdding: .minute, value: -1, to: matchingSampleTime) ?? activity.endTime
                    AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Adjusted completedAt for \(focusType.rawValue) to avoid energy cost at sample time", category: .energy)
                }
                focusBlock.completedAt = completedAt
                focusBlocks.append(focusBlock)
                let blockHour = calendar.component(.hour, from: activity.startTime)
                let blockMinute = calendar.component(.minute, from: activity.startTime)
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Added completed focus block: \(focusType.rawValue) at \(String(format: "%02d:%02d", blockHour, blockMinute)) for \(Int(activity.duration/60))min, completedAt: \(String(format: "%02d:%02d", calendar.component(.hour, from: completedAt), calendar.component(.minute, from: completedAt)))", category: .energy)
            case .recovery:
                // Recovery is handled through focus blocks or other mechanisms in the scientific engine
                // For now, we can create a recovery focus block
                var recoveryBlock = FocusBlock(
                    title: "Recovery Block",
                    startTime: activity.startTime,
                    duration: activity.duration,
                    tcmPhase: "recovery",
                    type: .recovery,
                    eventIdentifier: nil,
                    reminderOffsetMinutes: nil
                )
                recoveryBlock.isCompleted = true
                
                // ✅ FIX: Set completedAt to be slightly before sample time if activity ends at sample time
                var completedAt = activity.endTime
                if let matchingSampleTime = sampleTimes.first(where: { sampleTime in
                    abs(activity.endTime.timeIntervalSince(sampleTime)) < 60
                }) {
                    completedAt = calendar.date(byAdding: .minute, value: -1, to: matchingSampleTime) ?? activity.endTime
                }
                recoveryBlock.completedAt = completedAt
                focusBlocks.append(recoveryBlock)
                let recoveryHour = calendar.component(.hour, from: activity.startTime)
                let recoveryMinute = calendar.component(.minute, from: activity.startTime)
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Added recovery: \(String(format: "%02d:%02d", recoveryHour, recoveryMinute)) for \(Int(activity.duration/60))min", category: .energy)
            }
        }
        
        // ✅ FIX: Use the SAME health data as baseline for fair comparison
        let dataGenerator = OnboardingHealthDataGenerator.shared
        let meals: [EnhancedMealEntry]?
        let coffeeLogs: [CoffeeLog]?
        let hydrationLogs: [HydrationLog]?
        let lightExposure: LightExposure?  // ✅ ADD: Generate light exposure from report
        
        if let habits = userHabits {
            // Generate same health data as baseline
            meals = dataGenerator.generateMealsUpToHour(23, date: today, from: habits)
            coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: habits)
            hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: habits)
            
            // ✅ ADD: Generate light exposure from report (same as baseline)
            if let report = onboardingReport {
                lightExposure = dataGenerator.generateLightExposure(date: today, from: report)
                if let light = lightExposure {
                    AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Generated light exposure: \(light.morningLightMinutes)min (from 7-day average)", category: .energy)
                }
            } else {
                lightExposure = nil
            }
            
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Using onboarding health data: \(meals?.count ?? 0) meals, \(coffeeLogs?.count ?? 0) coffee, \(hydrationLogs?.count ?? 0) hydration", category: .energy)
        } else {
            // Fallback: use nil (will use real data from managers)
            meals = nil
            coffeeLogs = nil
            hydrationLogs = nil
            lightExposure = nil
            AppLogger.warning("🎯 [WORK_ENERGY_OPTIMIZER]   ⚠️ No onboarding data - using real health data (may cause unfair comparison)", category: .energy)
        }
        
        // Create temporary health data with scheduled activities + baseline health data
        let temporaryData = TemporaryHealthData(
            meals: meals,  // ✅ Use same as baseline
            coffeeLogs: coffeeLogs,  // ✅ Use same as baseline
            hydrationLogs: hydrationLogs,  // ✅ Use same as baseline
            exerciseSessions: exerciseSessions.isEmpty ? nil : exerciseSessions,
            lightExposure: lightExposure,  // ✅ ADD: Use same as baseline (from report)
            focusBlocks: focusBlocks.isEmpty ? nil : focusBlocks
        )
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Created temporary data: \(exerciseSessions.count) exercises, \(focusBlocks.count) focus blocks", category: .energy)
        
        // ✅ DEBUG: Log health actions input data (similar to scenario logging)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] OPTIMIZED SCHEDULE - Health Actions Input Data:", category: .energy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        
        // Log sleep data
        if let report = onboardingReport {
            let medianSleepHours = report.sleepAnalysis.averageHours
            let medianSleepDebt = max(0, (8.0 * 3600) - (medianSleepHours * 3600))
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Sleep: \(String(format: "%.1f", medianSleepHours))h, Sleep Debt: \(String(format: "%.1f", medianSleepDebt/3600))h", category: .energy)
        } else {
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Sleep: Using HealthKit data", category: .energy)
        }
        
        // Log meals
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Total Meals: \(temporaryData.meals?.count ?? 0)", category: .energy)
        if let meals = temporaryData.meals {
            for (index, meal) in meals.enumerated() {
                let hour = calendar.component(.hour, from: meal.timestamp)
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Meal \(index+1): \(hour):00, Quality: \(meal.mealQuality), Size: \(meal.estimatedSize.rawValue), Movement: \(meal.postMealMovement)", category: .energy)
            }
        }
        
        // Log coffee
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Total Coffee: \(temporaryData.coffeeLogs?.count ?? 0)", category: .energy)
        if let coffees = temporaryData.coffeeLogs {
            for (index, coffee) in coffees.enumerated() {
                let hour = calendar.component(.hour, from: coffee.timestamp)
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Coffee \(index+1): \(hour):00", category: .energy)
            }
        }
        
        // Log hydration
        let hydrationTotal = temporaryData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Total Hydration: \(temporaryData.hydrationLogs?.count ?? 0) logs, Total: \(hydrationTotal)ml", category: .energy)
        
        // Log exercise
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Total Exercise: \(exerciseSessions.count) sessions", category: .energy)
        for (index, exercise) in exerciseSessions.enumerated() {
            let hour = calendar.component(.hour, from: exercise.startDate)
            let duration = Int(exercise.duration / 60)
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Exercise \(index+1): \(hour):00, \(duration)min, \(exercise.intensity.rawValue)", category: .energy)
        }
        
        // Log focus blocks
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Total Focus Blocks: \(focusBlocks.count) blocks", category: .energy)
        for (index, block) in focusBlocks.enumerated() {
            let startHour = calendar.component(.hour, from: block.startTime)
            let endHour = calendar.component(.hour, from: block.endTime)
            let duration = Int(block.duration / 60)
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
        }
        
        // Log light exposure
        if let light = temporaryData.lightExposure {
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] • Morning Light: \(light.morningLightMinutes)min, Natural Light: \(light.naturalLightHours)h", category: .energy)
        }
        
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        
        // Calculate energy for each work hour using scientific engine
        // ✅ FIX: Sample ALL work hours at 30 minutes (same method as baseline/optimal calculation)
        // This ensures consistent calculation method and fair comparison
        // The temporary data includes completed activities, so winner effects are already captured
        var workEnergySum: Double = 0.0
        var workHourCount = 0
        
        // ✅ DEBUG: Log activity timing for verification
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Activities timing:", category: .energy)
        for activity in schedule.activities {
            let startHour = calendar.component(.hour, from: activity.startTime)
            let startMin = calendar.component(.minute, from: activity.startTime)
            let endHour = calendar.component(.hour, from: activity.endTime)
            let endMin = calendar.component(.minute, from: activity.endTime)
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]     \(activity.displayName): \(String(format: "%02d:%02d", startHour, startMin)) - \(String(format: "%02d:%02d", endHour, endMin))", category: .energy)
        }
        
        for hour in workHours.sorted() {
            // ✅ FIX: Sample at 30 minutes for ALL work hours (same as baseline/optimal calculation)
            // This ensures consistent calculation method
            guard let sampleTime = calendar.date(bySettingHour: hour, minute: 30, second: 0, of: today) else {
                continue
            }
            
            // ✅ DEBUG: Check if any activity is active at sample time
            let activeActivities = schedule.activities.filter { activity in
                sampleTime >= activity.startTime && sampleTime < activity.endTime
            }
            if !activeActivities.isEmpty {
                AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   ⚠️ Hour \(hour):00 - Active activities at sample time: \(activeActivities.map { $0.displayName }.joined(separator: ", "))", category: .energy)
            }
            
            // Create context for historical calculation with temporary data
            let context = EnergyCalculationContext.historical(
                at: sampleTime,
                temporaryData: temporaryData
            )
            
            // Calculate energy score using scientific engine
            // This automatically handles:
            // - Exercise dopamine boost (through DopamineMultiplierCalculator)
            // - Focus block completion effects (winner effect) - already in temporaryData as completed
            // - Recovery effects
            // - All modifiers with time decay
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            
            workEnergySum += result.score
            workHourCount += 1
            
            AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   Work hour \(hour):00: \(String(format: "%.2f", result.score)) (\(EnergyScoringEngine.convertEnergyScoreToPercentage(result.score))%)", category: .energy)
        }
        
        let workEnergy = workHourCount > 0 ? workEnergySum / Double(workHourCount) : 0.0
        let workEnergyPercentage = EnergyScoringEngine.convertEnergyScoreToPercentage(workEnergy)
        AppLogger.info("🎯 [WORK_ENERGY_OPTIMIZER]   ✅ Work energy: \(String(format: "%.2f", workEnergy)) (\(workEnergyPercentage)%) (average of \(workHourCount) hours)", category: .energy)
        
        return workEnergy
    }
    
    // MARK: - Helper Functions
    
    /// Check if a new activity overlaps with existing activities
    private func hasOverlap(
        newActivity: ScheduledActivity,
        existingActivities: [ScheduledActivity]
    ) -> Bool {
        for existing in existingActivities {
            // Check if new activity overlaps with existing
            if newActivity.startTime < existing.endTime && newActivity.endTime > existing.startTime {
                return true
            }
        }
        return false
    }
    
    private func getHighEnergyActivitiesToSchedule(
        highEnergyActivities: Set<String>,
        workHours: Set<Int>,
        workStart: Int
    ) -> [FocusBlockType] {
        var activities: [FocusBlockType] = []
        
        for activityId in highEnergyActivities {
            if let activityType = FocusBlockType(rawValue: activityId) {
                activities.append(activityType)
            }
        }
        
        if activities.isEmpty {
            activities = [.deepWork]
        }
        
        return Array(activities.prefix(3))
    }
    
    
    private func getWorkHours(start: Int, end: Int) -> Set<Int> {
        var hours: Set<Int> = []
        if start < end {
            hours = Set(start..<end)
        } else {
            hours = Set(start..<24)
            hours.formUnion(Set(0..<end))
        }
        return hours
    }
    
    private func createTime(hour: Int, minute: Int) -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: today) ?? today
    }
}

