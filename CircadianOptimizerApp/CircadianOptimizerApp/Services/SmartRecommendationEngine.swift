import SwiftUI
import EventKit
import Foundation

// MARK: - Recommendation Engine

struct SmartRecommendationEngine {
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let calendarManager: CalendarManager
    let now: Date
    let healthKitManager: HealthKitManager?
    let energyScoringEngine: EnergyScoringEngine

    func getSmartTimeRecommendations(
        for type: FocusBlockType,
        expectedDurationMinutes: Int,
        config: SmartFocusBlockCreatorConfig
    ) -> [TimeRecommendation] {
        let expectedDuration = TimeInterval(expectedDurationMinutes * 60)
        let activityType = ActivityTypeMapper.activityType(for: type)

        let candidateTimes = generateCandidateTimes(config: config)

        let recommendations: [TimeRecommendation] = candidateTimes.compactMap { candidate in
            let _ = Calendar.current.component(.hour, from: candidate)
            // Use minute-level personalized energy score for accurate calculations
            let personalizedEnergyScore = energyScoringEngine.getUserActivityEnergyScore(for: type, at: candidate)
            // Use GENERAL energy (not activity-specific) for display to match Energy Profile
            // Match score uses activity-specific energy, but energy level display should match Energy Profile chart
            let generalEnergyScore = energyScoringEngine.getUserEnergyScore(at: candidate)
            let energyLevel = EnergyHelpers.convertEnergyScoreToLevel(generalEnergyScore)

            // Debug logging for TimeRecommendation energy calculation
            let candidateHour = Calendar.current.component(.hour, from: candidate)
            let candidateMinute = Calendar.current.component(.minute, from: candidate)
            let performancePercent = SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activityType)

            // ══════════════════════════════════════════════════════════════
            // CONFLICT CHECK: Filter out conflicted suggestions for Find Time mode
            // ══════════════════════════════════════════════════════════════
            let conflict = ConflictEvaluator.evaluate(
                start: candidate,
                duration: expectedDuration,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager
            )
            
            // For "Find Time for My Activity" mode, filter out any conflicted suggestions
            if conflict.isBlocking {
                print("🚫 SmartRecommendationEngine: Filtering out conflicted suggestion at \(candidate)")
                print("   - Focus block conflict: \(conflict.hasFocusBlockConflict)")
                print("   - Calendar conflict: \(conflict.hasCalendarConflict)")
                return nil // Skip conflicted suggestions entirely
            }

            let reasons = buildReasons(
                energyLevel: energyLevel,
                type: type,
                tcm: focusBlockManager.getTCMRecommendation(for: candidate),
                compatibility: performancePercent,
                conflict: conflict
            )

            // ══════════════════════════════════════════════════════════════
            // NEW: Detect and assign context label
            // ══════════════════════════════════════════════════════════════

            var contextLabel: String? = nil

            switch config.context {
            case .hasActiveBlock(let activeBlock):
                // Use current active block to get latest actualEndTime (handles early completion)
                let currentActiveBlock = focusBlockManager.getActiveBlock() ?? activeBlock
                let timeDiff = abs(candidate.timeIntervalSince(currentActiveBlock.actualEndTime))

                if timeDiff < 16 * 60 && timeDiff > 14 * 60 {
                    // Between 14-16 minutes after session (15 min target)
                    contextLabel = "After Session Ends"
                }

            case .planningMode:
                let calendar = Calendar.current
                let candidateHour = calendar.component(.hour, from: candidate)

                // Label optimal planning times
                switch candidateHour {
                case 9:
                    contextLabel = "Tomorrow Morning"
                case 11:
                    contextLabel = "Tomorrow Late Morning"
                case 14:
                    contextLabel = "Tomorrow Early Afternoon"
                case 16:
                    contextLabel = "Tomorrow Afternoon"
                default:
                    // Check if it's tomorrow
                    if let preferred = config.preferredStartTime,
                       calendar.isDate(candidate, inSameDayAs: preferred) {
                        contextLabel = "Tomorrow"
                    }
                }

            case .hasConflicts(let conflicts):
                // Check if this time is right after a calendar event
                let calendar = Calendar.current
                let relevantConflicts = conflicts.filter { event in
                    guard let eventEnd = event.endDate else { return false }
                    return eventEnd > now.addingTimeInterval(-30 * 60) // Only consider recent/future events
                }

                for event in relevantConflicts {
                    if let eventEnd = event.endDate,
                       let afterConflict = calendar.date(byAdding: .minute, value: 15, to: eventEnd),
                       abs(candidate.timeIntervalSince(afterConflict)) < 60 {
                        contextLabel = "After \(event.title ?? "Event")"
                        break
                    }
                }

            case .noActiveBlock, .quickCreate:
                // Check if this is the next available slot
                let timeDiff = candidate.timeIntervalSince(now)
                if timeDiff > 0 && timeDiff < 30 * 60 {
                    contextLabel = "Next Available"
                }
            }

            // Use the original performance score - keep it simple
            var finalScore = performancePercent

            return TimeRecommendation(
                startTime: candidate,
                score: finalScore,
                energyLevel: energyLevel,
                reason: reasons,
                conflict: conflict,
                alternativeSlots: alternativeSlots(for: candidate, type: type, expectedDuration: expectedDuration),
                contextLabel: contextLabel // ← NEW FIELD
            )
        }

        return recommendations
            .sorted { lhs, rhs in
                // Sort by: context label presence (first), then conflict, then score
                if (lhs.contextLabel != nil) != (rhs.contextLabel != nil) {
                    return lhs.contextLabel != nil
                }
                if lhs.conflict.isBlocking == rhs.conflict.isBlocking {
                    return lhs.score > rhs.score
                }
                return rhs.conflict.isBlocking && !lhs.conflict.isBlocking
            }
            .prefix(6)
            .map { $0 }
    }

    private func generateCandidateTimes(config: SmartFocusBlockCreatorConfig) -> [Date] {
        let calendar = Calendar.current
        var times: [Date] = []

        // ══════════════════════════════════════════════════════════════
        // STEP 1: Add context-aware candidates FIRST (highest priority)
        // ══════════════════════════════════════════════════════════════

        switch config.context {
        case .hasActiveBlock(let activeBlock):
            // ══════════════════════════════════════════════════════════════
            // FIX: Use current active block from manager to ensure we have latest actualEndTime
            // The config's activeBlock may be stale if it was completed early
            // ══════════════════════════════════════════════════════════════
            let currentActiveBlock = focusBlockManager.getActiveBlock() ?? activeBlock
            
            // Candidate 1: "After Session Ends" - 15 minutes after session
            // Natural break time before next focus block
            // Use actualEndTime from current block (handles early completion correctly)
            if let afterTime = calendar.date(byAdding: .minute, value: 15, to: currentActiveBlock.actualEndTime) {
                times.append(afterTime)
            }

            // Candidate 2: Current time (rounded to next 15-min interval)
            // For immediate scheduling during active session
            let currentMinute = calendar.component(.minute, from: now)
            let roundedMinute = ((currentMinute + 14) / 15) * 15
            if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
                times.append(roundedNow)
            }

        case .planningMode:
            // Find optimal planning times dynamically based on energy patterns
            // No more hardcoded hours - use actual energy data to find best times
            if let preferred = config.preferredStartTime {
                let baseDate = calendar.startOfDay(for: preferred)
                let optimalTimes = SmartRecommendationEngine.generateOptimalPlanningTimes(
                    for: baseDate,
                    energyProfileManager: energyProfileManager,
                    healthKitManager: healthKitManager
                )
                times.append(contentsOf: optimalTimes)
            }

        case .hasConflicts(let conflicts):
            // Add times AFTER each calendar conflict (only for future or recent events)
            let relevantConflicts = conflicts.filter { event in
                guard let eventEnd = event.endDate else { return false }
                return eventEnd > now.addingTimeInterval(-30 * 60)
            }


            for event in relevantConflicts {
                if let eventEnd = event.endDate,
                   let afterConflict = calendar.date(byAdding: .minute, value: 15, to: eventEnd) {
                    times.append(afterConflict)
                }
            }

        case .noActiveBlock, .quickCreate:
            // Add next available time slot (rounded to next 15-min interval)
            let currentMinute = calendar.component(.minute, from: now)
            let roundedMinute = ((currentMinute + 14) / 15) * 15
            if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
                times.append(roundedNow)
            }
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 2: Use preferredStartTime's DATE as base (not TODAY)
        // ══════════════════════════════════════════════════════════════

        let baseDate: Date
        if let preferred = config.preferredStartTime {
            // Use the DATE from preferredStartTime
            baseDate = calendar.startOfDay(for: preferred)
        } else {
            // Fallback to today
            baseDate = calendar.startOfDay(for: now)
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 3: Generate appropriate hourly slots respecting circadian rhythm
        // ══════════════════════════════════════════════════════════════

        // Get user's wake and sleep times for proper filtering
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)

        // Calculate appropriate focus window (wake + 1 hour to sleep - 2 hours)
        let focusStartHour = wakeHour + 1
        let focusEndHour = sleepHour > wakeHour ? sleepHour - 2 : sleepHour + 24 - 2


        // Generate candidates only during appropriate focus hours
        for hour in 0..<24 {
            let isAppropriateTime: Bool
            if sleepHour > wakeHour {
                // Normal schedule (e.g., wake 7 AM, sleep 11 PM)
                isAppropriateTime = hour >= focusStartHour && hour <= focusEndHour
            } else {
                // Shift schedule (e.g., wake 11 PM, sleep 7 AM)
                isAppropriateTime = hour >= focusStartHour || hour <= focusEndHour
            }

            if isAppropriateTime {
                if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                    // Only add if it's in the future (or for planning mode, any time)
                    let isPlanningMode = config.context == .planningMode
                    let isFuture = candidate > now.addingTimeInterval(15 * 60) // At least 15 minutes in future

                    if isPlanningMode || isFuture {
                        times.append(candidate)
                    }
                }
            }
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 4: Add preferred time if specified (exact time)
        // ══════════════════════════════════════════════════════════════

        if let preferred = config.preferredStartTime {
            times.append(preferred)
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 5: Filter out past times (keep if within 5 min buffer)
        // ══════════════════════════════════════════════════════════════

        let cutoffTime = now.addingTimeInterval(-5 * 60) // 5 min ago
        times = times.filter { $0 >= cutoffTime }

        // ══════════════════════════════════════════════════════════════
        // STEP 6: Remove duplicates and sort chronologically
        // ══════════════════════════════════════════════════════════════

        return Array(Set(times)).sorted()
    }

    /// Generate optimal planning times dynamically based on energy patterns
    /// Replaces hardcoded [9, 11, 14, 16] with data-driven optimization
    private static func generateOptimalPlanningTimes(
        for baseDate: Date,
        energyProfileManager: EnergyDataManager,
        healthKitManager: HealthKitManager? = nil
    ) -> [Date] {
        let calendar = Calendar.current
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: healthKitManager)

        // Get user's wake and sleep times for realistic planning window
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)

        // Calculate planning window (typically wake+1 to sleep-2 hours)
        let planningStartHour = wakeHour + 1
        let planningEndHour = sleepHour > wakeHour ? sleepHour - 1 : sleepHour + 24 - 1

        // Find peak energy hours across all activity types
        var hourlyEnergyScores: [(hour: Int, avgScore: Double)] = []

        for hour in planningStartHour..<planningEndHour {
            let normalizedHour = hour % 24
            let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: baseDate) ?? baseDate

            // Calculate average energy score across major activity types
            var totalScore: Double = 0
            let majorActivities: [FocusBlockType] = [.deepWork, .creative, .learning, .exercise]

            for activity in majorActivities {
                let energyScore = energyScoringEngine.getUserActivityEnergyScore(for: activity, at: timeAt)
                let activityType = ActivityTypeMapper.activityType(for: activity)
                let matchScore = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: energyScore,
                    activityType: activityType
                )
                totalScore += matchScore
            }

            let avgScore = totalScore / Double(majorActivities.count)
            hourlyEnergyScores.append((hour: normalizedHour, avgScore: avgScore))
        }

        // Sort by average energy score and take top 4-6 hours
        let topHours = hourlyEnergyScores
            .sorted { $0.avgScore > $1.avgScore }
            .prefix(6) // Take top 6 hours for more options
            .map { $0.hour }
            .sorted() // Re-sort chronologically

        // Convert to Date objects
        return topHours.compactMap { hour in
            calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate)
        }
    }

    private func buildReasons(
        energyLevel: String,
        type: FocusBlockType,
        tcm: String,
        compatibility: Double,
        conflict: ConflictEvaluation
    ) -> TimeRecommendation.RecommendationReason {
        var details: [String] = []
        details.append("Energy level is \(energyLevel), matching \(type.rawValue.lowercased()).")
        details.append(tcm)
        details.append("Performance forecast around \(Int(compatibility))% based on your energy data.")

        if conflict.hasFocusBlockConflict {
            details.append("This slot overlaps an existing focus block.")
        }

        if conflict.hasCalendarConflict {
            details.append("Calendar event overlap detected — consider alternative times.")
        }

        let summary = conflict.isBlocking ? "Needs adjustment due to conflict" : "Aligned with your energy rhythm"

        return TimeRecommendation.RecommendationReason(summary: summary, details: details)
    }

    private func alternativeSlots(
        for date: Date,
        type: FocusBlockType,
        expectedDuration: TimeInterval
    ) -> [TimeRecommendation.AlternativeSlot] {
        let calendar = Calendar.current
        let offsets = [-2, 2, 3]

        return offsets.compactMap { offset -> TimeRecommendation.AlternativeSlot? in
            guard let alternative = calendar.date(byAdding: .hour, value: offset, to: date) else { return nil }
            let score = SmartRecommendationEngine.performanceScore(
                for: alternative,
                focusType: type,
                energyProfileManager: energyProfileManager
            )

            let label = alternativeFormatter.string(from: alternative)
            return TimeRecommendation.AlternativeSlot(label: label, startTime: alternative, score: score)
        }
    }

    private var alternativeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "E HH:mm"
        return formatter
    }

    static func performanceScore(for date: Date, focusType: FocusBlockType, energyProfileManager: EnergyDataManager) -> Double {
        let hour = Calendar.current.component(.hour, from: date)
        return performanceScore(for: hour, focusType: focusType, energyProfileManager: energyProfileManager)
    }

    static func performanceScore(for hour: Int, focusType: FocusBlockType, energyProfileManager: EnergyDataManager, healthKitManager: HealthKitManager? = nil) -> Double {
        let activity = ActivityTypeMapper.activityType(for: focusType)
        // Use personalized energy score for accurate performance calculation
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: healthKitManager)
        let personalizedEnergyScore = energyScoringEngine.getUserActivityEnergyScore(for: focusType, hour: hour)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activity)
    }

    // MARK: - TCM Phase Calculation (Wake-Time Relative)

    /// Get TCM phase name for a given hour (wake-time adapted)
    static func getTCMPhaseForHour(_ hour: Int, energyProfileManager: EnergyDataManager? = nil) -> String {
        // Calculate hours since wake for personalized TCM phases
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // TCM phases relative to wake time
        switch hoursAfterWake {
        case 0..<2: return "Large Intestine Time"   // 0-2 hrs: Elimination
        case 2..<4: return "Spleen Time"            // 2-4 hrs: Peak mental clarity
        case 4..<6: return "Heart Time"             // 4-6 hrs: Social energy
        case 6..<8: return "Small Intestine Time"   // 6-8 hrs: Processing
        case 8..<10: return "Bladder Time"          // 8-10 hrs: Deep focus
        case 10..<12: return "Kidney Time"          // 10-12 hrs: Wind down
        case 12..<14: return "Pericardium Time"     // 12-14 hrs: Social time
        case 14..<16: return "Triple Burner Time"   // 14-16 hrs: Sleep prep
        case 16..<18: return "Gallbladder Time"     // 16-18 hrs: Sleep window
        case 18..<20: return "Liver Time"           // 18-20 hrs: Deep sleep
        case 20..<22: return "Lung Time"            // 20-22 hrs: Deep restoration
        case 22..<24: return "Stomach Time"         // 22-24 hrs: Pre-wake prep
        default: return "Transition Phase"
        }
    }

    static func getTCMEnergyLevel(for hour: Int, energyProfileManager: EnergyDataManager? = nil) -> String {
        // Get wake-time-adapted energy score
        let energyScore: Double
        if let manager = energyProfileManager {
            energyScore = manager.getTCMEnergyScore(for: hour)
        } else {
            // Calculate directly using wake time from UserPreferences
            energyScore = calculateTCMEnergyScore(for: hour)
        }
        // Convert score to level string
        return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
    }
    
    /// Date-aware version of getTCMEnergyLevel for tomorrow planning
    static func getTCMEnergyLevel(for hour: Int, energyProfileManager: EnergyDataManager, targetDate: Date) -> String {
        // Calculate energy score for the specific target date
        let energyScore = calculateTCMEnergyScore(for: hour, targetDate: targetDate)
        return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
    }

    // Direct calculation without FocusBlockManager (for components that don't have it)
    private static func calculateTCMEnergyScore(for hour: Int) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }
    
    /// Date-aware version for tomorrow planning - calculates energy based on target date's wake time
    private static func calculateTCMEnergyScore(for hour: Int, targetDate: Date) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking for the target date
        // For tomorrow planning, we assume the same wake time pattern
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }

    static func convertEnergyLevelToScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    /// Get base activity energy demand (research-based, universal)
    ///
    /// These values represent the OBJECTIVE energy cost of each activity type based on:
    /// - Cognitive science (System 1 vs System 2 thinking)
    /// - Flow research (Csikszentmihalyi)
    /// - Decision fatigue research (Baumeister)
    /// - Exercise physiology
    ///
    /// Note: These are starting points. Use getPersonalizedActivityDemand() for user-specific demands.
    ///
    /// - Parameter activity: The type of activity
    /// - Returns: Base energy demand on 0-6 scale (1.0 = minimal, 6.0 = maximum)
    static func getBaseActivityDemand(for activity: ActivityType) -> Double {
        switch activity {
        case .deepWork:
            return 5.75  // ✅ Updated: Highest cognitive load (sustained System 2 thinking)
        case .creative:
            return 5.0   // ✅ Kept: High cognitive but flow-accessible, less rigid than deep work
        case .learning:
            return 5.25  // ✅ Updated: High memory encoding cost, less flow than creative
        case .physical:
            return 5.25  // ✅ Updated: High physical + activation energy (willpower to start)
        case .social:
            return 4.5   // ✅ Updated: High emotional labor, MUST be personalized (intro/extrovert)
        case .administrative:
            return 3.0   // ✅ Kept: Low cognitive (routine), moderate willpower
        case .recovery:
            return 1.0   // ✅ Updated: Should be doable at very low energy (by design)
        }
    }
    
    /// Legacy function - Use getPersonalizedActivityDemand() for new code
    @available(*, deprecated, message: "Use getPersonalizedActivityDemand() instead for personalized demands")
    static func getActivityEnergyDemand(for activity: ActivityType) -> Double {
        return getBaseActivityDemand(for: activity)
    }
    
    // MARK: - Personalized Activity Demand
    
    /// Get personalized activity energy demand
    ///
    /// Combines three layers of personalization:
    /// 1. Base Demand (research-based universal baseline)
    /// 2. Onboarding Adjustment (explicit user preferences)
    /// 3. Affinity Adjustment (learned from feedback patterns)
    ///
    /// - Parameters:
    ///   - activity: The type of activity
    ///   - hour: Hour of day (for time-specific affinity patterns)
    ///   - energyProfileManager: Access to feedback history
    /// - Returns: Personalized demand on 0-6.5 scale
    static func getPersonalizedActivityDemand(
        for activity: ActivityType,
        hour: Int,
        energyProfileManager: EnergyDataManager
    ) -> Double {
        // 1. Base demand (universal)
        let baseDemand = getBaseActivityDemand(for: activity)
        
        // 2. Onboarding adjustment (explicit user input)
        let onboardingAdjustment = getOnboardingDemandAdjustment(for: activity)
        
        // 3. Affinity adjustment (learned from feedback)
        let affinityAdjustment = calculateAffinityAdjustment(
            for: activity,
            hour: hour,
            energyProfileManager: energyProfileManager
        )
        
        // 4. Combine with bounds
        let personalizedDemand = baseDemand + onboardingAdjustment + affinityAdjustment
        
        // Keep within reasonable bounds (1.0 - 6.5)
        return max(1.0, min(6.5, personalizedDemand))
    }
    
    /// Get onboarding-based demand adjustment
    ///
    /// Uses explicit user preferences from onboarding:
    /// - highEnergyActivities: Tasks user finds demanding (+0.5 demand)
    ///
    /// - Parameter activity: The type of activity
    /// - Returns: Adjustment value (typically -1.0 to +1.0)
    private static func getOnboardingDemandAdjustment(for activity: ActivityType) -> Double {
        let prefs = UserPreferencesManager.shared
        
        // Map ActivityType to onboarding string IDs
        let activityId: String
        switch activity {
        case .deepWork: activityId = "deepWork"
        case .creative: activityId = "creative"
        case .learning: activityId = "learning"
        case .social: activityId = "meeting"  // Meetings are social
        case .administrative: activityId = "admin"
        case .physical: activityId = "exercise"
        case .recovery: activityId = "recovery"
        }
        
        // ✅ FIX #1 IMPLEMENTATION: highEnergyActivities NOW affects demand, not energy
        if prefs.highEnergyActivities.contains(activityId) {
            return +0.5  // User finds this activity demanding → increase requirement
        }
        
        return 0.0
    }
    
    /// Calculate affinity adjustment from feedback patterns
    ///
    /// Affinity reveals when users consistently perform better or worse than expected.
    /// Positive affinity gap (performance > energy) → activity easier than expected → lower demand
    /// Negative affinity gap (performance < energy) → activity harder than expected → higher demand
    ///
    /// - Parameters:
    ///   - activity: The type of activity
    ///   - hour: Hour of day for time-specific patterns
    ///   - energyProfileManager: Access to feedback history
    /// - Returns: Affinity adjustment (typically -1.0 to +1.0)
    private static func calculateAffinityAdjustment(
        for activity: ActivityType,
        hour: Int,
        energyProfileManager: EnergyDataManager
    ) -> Double {
        // Convert ActivityType to FocusBlockType
        let focusBlockType = ActivityTypeMapper.focusBlockType(for: activity)
        
        // Get historical feedback for this activity at this hour
        guard let profile = energyProfileManager.activityEnergyProfiles[focusBlockType]?[hour],
              profile.samples >= 5 else {  // Need minimum 5 samples for stable estimate
            return 0.0  // Not enough data yet
        }
        
        let feedbackHistory = profile.feedbackHistory
        
        // Calculate affinity gap for each feedback point with performance score
        var affinityGaps: [Double] = []
        
        for feedback in feedbackHistory {
            // Only consider feedback with performance score
            guard let performanceScore = feedback.performanceScore else { continue }
            
            // Both are on 1-5 scale
            let energyScore = Double(feedback.energyScore)
            let performance = Double(performanceScore)
            
            // Affinity gap: positive = overperformed, negative = underperformed
            let gap = performance - energyScore
            
            affinityGaps.append(gap)
        }
        
        guard !affinityGaps.isEmpty else { return 0.0 }
        
        // Calculate average affinity gap
        let avgAffinityGap = affinityGaps.reduce(0, +) / Double(affinityGaps.count)
        
        // Convert affinity gap to demand adjustment
        // Positive gap (overperform) → lower demand
        // Negative gap (underperform) → higher demand
        let demandAdjustment = -avgAffinityGap * 0.3  // Scale factor
        
        // Limit adjustment range to prevent extremes
        return max(-1.0, min(1.0, demandAdjustment))
    }

    static func calculateActivityMatch(energyScore: Double, activityType: ActivityType) -> Double {
        let requirement = getBaseActivityDemand(for: activityType)
        let difference = abs(energyScore - requirement)
        let maxDifference = 5.0  // Maximum possible difference (6.0 - 1.0)
        let compatibility = max(0.0, 1.0 - (difference / maxDifference))
        return compatibility * 100  // Convert to percentage
    }
    
    /// Calculate personalized activity match using personalized demand
    ///
    /// - Parameters:
    ///   - energyScore: User's energy level (0-6 scale)
    ///   - activityType: The type of activity
    ///   - hour: Hour of day
    ///   - energyProfileManager: Access to feedback history for personalization
    /// - Returns: Match percentage (0-100)
    static func calculatePersonalizedActivityMatch(
        energyScore: Double,
        activityType: ActivityType,
        hour: Int,
        energyProfileManager: EnergyDataManager
    ) -> Double {
        let personalizedDemand = getPersonalizedActivityDemand(
            for: activityType,
            hour: hour,
            energyProfileManager: energyProfileManager
        )
        
        let difference = abs(energyScore - personalizedDemand)
        let maxDifference = 5.5  // Slightly larger due to personalization range
        
        let compatibility = max(0.0, 1.0 - (difference / maxDifference))
        return compatibility * 100
    }
}

