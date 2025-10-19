import SwiftUI
import EventKit
import Foundation

// MARK: - Recommendation Engine

struct SmartRecommendationEngine {
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let now: Date

    func getSmartTimeRecommendations(
        for type: FocusBlockManager.FocusBlockType,
        expectedDurationMinutes: Int,
        config: SmartFocusBlockCreatorConfig
    ) -> [TimeRecommendation] {
        let expectedDuration = TimeInterval(expectedDurationMinutes * 60)
        let activityType = ActivityTypeMapper.activityType(for: type)

        let candidateTimes = generateCandidateTimes(config: config)

        let recommendations: [TimeRecommendation] = candidateTimes.compactMap { candidate in
            let hour = Calendar.current.component(.hour, from: candidate)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
            // Use minute-level personalized energy score for accurate calculations
            let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: type, at: candidate)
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
                let timeDiff = abs(candidate.timeIntervalSince(activeBlock.actualEndTime))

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
                for event in conflicts {
                    if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate),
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

            return TimeRecommendation(
                startTime: candidate,
                score: performancePercent,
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
            // Candidate 1: "After Session Ends" - 15 minutes after session
            // Natural break time before next focus block
            if let afterTime = calendar.date(byAdding: .minute, value: 15, to: activeBlock.actualEndTime) {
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
            // Add optimal planning times throughout the day
            // These match the times shown in Smart suggestions for consistency
            let optimalHours = [9, 11, 14, 16]

            if let preferred = config.preferredStartTime {
                let baseDate = calendar.startOfDay(for: preferred)
                for hour in optimalHours {
                    if let optimalTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                        times.append(optimalTime)
                    }
                }
            }

        case .hasConflicts(let conflicts):
            // Add times AFTER each calendar conflict
            for event in conflicts {
                if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate) {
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
        // STEP 3: Generate 24 hourly slots for the TARGET day
        // ══════════════════════════════════════════════════════════════

        for hour in 0..<24 {
            if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                times.append(candidate)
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

    private func buildReasons(
        energyLevel: String,
        type: FocusBlockManager.FocusBlockType,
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
        type: FocusBlockManager.FocusBlockType,
        expectedDuration: TimeInterval
    ) -> [TimeRecommendation.AlternativeSlot] {
        let calendar = Calendar.current
        let offsets = [-2, 2, 3]

        return offsets.compactMap { offset -> TimeRecommendation.AlternativeSlot? in
            guard let alternative = calendar.date(byAdding: .hour, value: offset, to: date) else { return nil }
            let score = SmartRecommendationEngine.performanceScore(
                for: alternative,
                focusType: type,
                focusBlockManager: focusBlockManager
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

    static func performanceScore(for date: Date, focusType: FocusBlockManager.FocusBlockType, focusBlockManager: FocusBlockManager) -> Double {
        let hour = Calendar.current.component(.hour, from: date)
        return performanceScore(for: hour, focusType: focusType, focusBlockManager: focusBlockManager)
    }

    static func performanceScore(for hour: Int, focusType: FocusBlockManager.FocusBlockType, focusBlockManager: FocusBlockManager) -> Double {
        let activity = ActivityTypeMapper.activityType(for: focusType)
        // Use personalized energy score for accurate performance calculation
        let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: focusType, hour: hour)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activity)
    }

    // MARK: - TCM Phase Calculation (Wake-Time Relative)

    /// Get TCM phase name for a given hour (wake-time adapted)
    static func getTCMPhaseForHour(_ hour: Int, focusBlockManager: FocusBlockManager? = nil) -> String {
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

    static func getTCMEnergyLevel(for hour: Int, focusBlockManager: FocusBlockManager? = nil) -> String {
        // Get wake-time-adapted energy score
        let energyScore: Double
        if let manager = focusBlockManager {
            energyScore = manager.getTCMEnergyScore(for: hour)
        } else {
            // Calculate directly using wake time from UserPreferences
            energyScore = calculateTCMEnergyScore(for: hour)
        }
        // Convert score to level string
        return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
    }
    
    /// Date-aware version of getTCMEnergyLevel for tomorrow planning
    static func getTCMEnergyLevel(for hour: Int, focusBlockManager: FocusBlockManager, targetDate: Date) -> String {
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

    static func getActivityEnergyDemand(for activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .creative: return 5.0
        case .physical: return 5.0
        case .learning: return 5.0
        case .administrative: return 3.0
        case .social: return 4.0
        case .recovery: return 1.0
        }
    }

    static func calculateActivityMatch(energyScore: Double, activityType: ActivityType) -> Double {
        let requirement = getActivityEnergyDemand(for: activityType)
        let difference = abs(energyScore - requirement)
        let maxDifference = 5.0  // Maximum possible difference (6.0 - 1.0)
        let compatibility = max(0.0, 1.0 - (difference / maxDifference))
        return compatibility * 100  // Convert to percentage
    }
}

