import Foundation
import EventKit

// MARK: - Unified Suggestion Engine
/// Consolidates duplicate logic from 4 separate engines:
/// - OptimalScheduleEngine (today suggestions)
/// - SmartSuggestionEngine (adaptive interface)
/// - SmartRecommendationEngine (custom mode)
/// - ConflictResolutionEngine (conflict resolution)
///
/// Benefits:
/// - Single source of truth for conflict detection
/// - Consistent energy scoring across all entry points
/// - Reduced code duplication (~200 lines removed)
/// - Easier to maintain and test

struct UnifiedSuggestionEngine {
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let energyDisplayMode: Bool

    // MARK: - Public Interface

    /// Generate suggestions using a specific strategy
    func generateSuggestions(
        for strategy: SuggestionStrategy,
        currentTime: Date = Date()
    ) -> [UnifiedSuggestion] {
        switch strategy {
        case .todaySuggestions(let maxCount):
            return generateTodaySuggestions(currentTime: currentTime, maxCount: maxCount)

        case .tomorrowPlanning:
            return generateTomorrowSuggestions(currentTime: currentTime)

        case .activeBlockContext(let activeBlock):
            return generateActiveBlockSuggestions(activeBlock: activeBlock, currentTime: currentTime)

        case .conflictResolution(let conflicts):
            return generateConflictResolutionSuggestions(conflicts: conflicts, currentTime: currentTime)

        case .activitySpecific(let activity, let duration):
            return generateActivitySpecificSuggestions(activity: activity, durationMinutes: duration, currentTime: currentTime)
        }
    }

    // MARK: - Strategy Implementations

    private func generateTodaySuggestions(currentTime: Date, maxCount: Int) -> [UnifiedSuggestion] {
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
            isWithinWakeWindow = currentHour >= wakeHour && currentHour < sleepHour
        } else {
            isWithinWakeWindow = currentHour >= wakeHour || currentHour < sleepHour
        }

        guard isWithinWakeWindow else { return [] }

        // Scan from current hour to sleep time
        let endHour = sleepHour > currentHour ? sleepHour : sleepHour + 24

        var suggestions: [UnifiedSuggestion] = []
        var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

        for hour in currentHour..<endHour {
            let normalizedHour = hour % 24
            guard let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: currentTime) else { continue }

            // Skip past times
            guard timeAt >= currentTime else { continue }

            let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt) ?? timeAt

            // Check for conflicts (using unified conflict detection)
            if hasConflict(startTime: timeAt, duration: 3600) {
                // End current block if we hit a conflict
                if let block = currentBlock {
                    suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: currentTime))
                    currentBlock = nil
                }
                continue
            }

            // Find best activity for this hour
            let (bestActivity, bestScore) = findBestActivity(for: timeAt)

            // Group consecutive hours with same activity
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: currentTime))
                }
                currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
            }
        }

        // Add final block
        if let block = currentBlock {
            suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: currentTime))
        }

        return Array(suggestions.prefix(maxCount))
    }

    private func generateTomorrowSuggestions(currentTime: Date) -> [UnifiedSuggestion] {
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: currentTime) else { return [] }

        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let sleepHour = calendar.component(.hour, from: sleepTime)

        let endHour = sleepHour > wakeHour ? sleepHour : sleepHour + 24

        var suggestions: [UnifiedSuggestion] = []
        var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

        for hour in wakeHour..<endHour {
            let normalizedHour = hour % 24
            guard let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: tomorrow) else { continue }

            // Check for conflicts with tomorrow's calendar events
            let tomorrowEvents = calendarManager.fetchTomorrowEvents()
            let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt) ?? timeAt
            let hasCalendarConflict = tomorrowEvents.contains { event in
                !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
            }

            if hasCalendarConflict {
                if let block = currentBlock {
                    suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: timeAt))
                    currentBlock = nil
                }
                continue
            }

            // Find best activity
            let (bestActivity, bestScore) = findBestActivity(for: timeAt)

            // Group consecutive hours
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: timeAt))
                }
                currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
            }
        }

        if let block = currentBlock {
            suggestions.append(contentsOf: createSuggestionsFromBlock(block, currentTime: tomorrow))
        }

        return suggestions
    }

    private func generateActiveBlockSuggestions(activeBlock: FocusBlockManager.FocusBlock, currentTime: Date) -> [UnifiedSuggestion] {
        var suggestions: [UnifiedSuggestion] = []

        // First: Show the active block with Complete action
        let activeScore = calculateEnergyScore(for: activeBlock.type, at: activeBlock.startTime)
        suggestions.append(UnifiedSuggestion(
            activity: activeBlock.type,
            startTime: activeBlock.startTime,
            duration: activeBlock.duration,
            energyScore: activeScore,
            confidence: 100,
            reason: "Current \(activeBlock.type.rawValue.lowercased()) session in progress",
            action: .complete,
            isActiveBlock: true,
            contextLabel: "Active Session"
        ))

        // Generate suggestions for after the session
        let sessionEnd = activeBlock.actualEndTime
        let afterSession = Calendar.current.date(byAdding: .minute, value: 15, to: sessionEnd) ?? sessionEnd

        // Get all 8 activities
        for activity in FocusBlockManager.FocusBlockType.allCases {
            // Find best time for this activity (prioritize session end time)
            let candidates = [sessionEnd, afterSession]

            for candidate in candidates {
                let duration = getDefaultDuration(for: activity)

                // Check if this time is available
                if !hasConflict(startTime: candidate, duration: TimeInterval(duration * 60), excludingId: activeBlock.id) {
                    let score = calculateEnergyScore(for: activity, at: candidate)
                    let isImmediate = candidate == sessionEnd

                    suggestions.append(UnifiedSuggestion(
                        activity: activity,
                        startTime: candidate,
                        duration: TimeInterval(duration * 60),
                        energyScore: score,
                        confidence: score >= 60 ? 90 : 70,
                        reason: isImmediate ? "Extend current session" : "Start after 15-min break",
                        action: isImmediate ? .extendCurrent : .scheduleAfter,
                        isActiveBlock: false,
                        contextLabel: isImmediate ? "Extend Current Session" : "After Session Ends"
                    ))
                    break // Found a valid time for this activity
                }
            }
        }

        return suggestions
    }

    private func generateConflictResolutionSuggestions(conflicts: [EKEvent], currentTime: Date) -> [UnifiedSuggestion] {
        var suggestions: [UnifiedSuggestion] = []

        // Check if current time is available
        let nowPlusFifteen = Calendar.current.date(byAdding: .minute, value: 15, to: currentTime) ?? currentTime
        let hasImmediateConflict = conflicts.contains { $0.startDate < nowPlusFifteen } ||
                                   focusBlockManager.hasConflict(startTime: currentTime, duration: 15 * 60)

        if !hasImmediateConflict {
            // Suggest starting now for all activities
            for activity in FocusBlockManager.FocusBlockType.allCases {
                let duration = getDefaultDuration(for: activity)
                let score = calculateEnergyScore(for: activity, at: currentTime)

                suggestions.append(UnifiedSuggestion(
                    activity: activity,
                    startTime: currentTime,
                    duration: TimeInterval(duration * 60),
                    energyScore: score,
                    confidence: score >= 60 ? 95 : 75,
                    reason: "Start \(activity.rawValue.lowercased()) now - optimal timing",
                    action: .startNow,
                    isActiveBlock: false,
                    contextLabel: "Start Now"
                ))
            }
        }

        // Suggest times after conflicts
        let futureConflicts = conflicts.filter { $0.startDate > currentTime }.sorted { $0.startDate < $1.startDate }

        if let nextConflict = futureConflicts.first,
           let conflictEndDate = nextConflict.endDate {
            let afterConflict = Calendar.current.date(byAdding: .minute, value: 15, to: conflictEndDate) ?? conflictEndDate

            for activity in FocusBlockManager.FocusBlockType.allCases {
                let duration = getDefaultDuration(for: activity)

                if !hasConflict(startTime: afterConflict, duration: TimeInterval(duration * 60)) {
                    let score = calculateEnergyScore(for: activity, at: afterConflict)

                    suggestions.append(UnifiedSuggestion(
                        activity: activity,
                        startTime: afterConflict,
                        duration: TimeInterval(duration * 60),
                        energyScore: score,
                        confidence: score >= 60 ? 90 : 70,
                        reason: "Start after your \(nextConflict.title ?? "meeting")",
                        action: .scheduleAfter,
                        isActiveBlock: false,
                        contextLabel: "After \(nextConflict.title ?? "Event")"
                    ))
                }
            }
        }

        return suggestions
    }

    private func generateActivitySpecificSuggestions(
        activity: FocusBlockManager.FocusBlockType,
        durationMinutes: Int,
        currentTime: Date
    ) -> [UnifiedSuggestion] {
        var suggestions: [UnifiedSuggestion] = []
        let duration = TimeInterval(durationMinutes * 60)

        // Generate candidate times (every 30 minutes for next 12 hours)
        let calendar = Calendar.current
        var candidateTime = currentTime
        let endTime = calendar.date(byAdding: .hour, value: 12, to: currentTime) ?? currentTime

        while candidateTime < endTime {
            if !hasConflict(startTime: candidateTime, duration: duration) {
                let score = calculateEnergyScore(for: activity, at: candidateTime)

                suggestions.append(UnifiedSuggestion(
                    activity: activity,
                    startTime: candidateTime,
                    duration: duration,
                    energyScore: score,
                    confidence: score >= 60 ? 90 : 70,
                    reason: "Good time for \(activity.rawValue.lowercased())",
                    action: .schedule,
                    isActiveBlock: false,
                    contextLabel: nil
                ))
            }

            candidateTime = calendar.date(byAdding: .minute, value: 30, to: candidateTime) ?? candidateTime
        }

        // Sort by energy score and return top 6
        return suggestions.sorted { $0.energyScore > $1.energyScore }.prefix(6).map { $0 }
    }

    // MARK: - Shared Helper Methods

    /// Unified conflict detection - single source of truth
    private func hasConflict(startTime: Date, duration: TimeInterval, excludingId: UUID? = nil) -> Bool {
        // Check focus block conflicts (excluding completed blocks)
        let hasFocusBlockConflict = focusBlockManager.focusBlocks.contains { block in
            guard block.id != excludingId else { return false }
            guard block.status != .completed else { return false }

            let endTime = startTime.addingTimeInterval(duration)
            let overlapStart = max(startTime, block.startTime)
            let overlapEnd = min(endTime, block.actualEndTime)
            return overlapStart < overlapEnd
        }

        // Check calendar conflicts
        let hasCalendarConflict: Bool
        let isToday = Calendar.current.isDateInToday(startTime)
        if isToday {
            hasCalendarConflict = calendarManager.hasCalendarConflict(startTime: startTime, duration: duration)
        } else {
            // For tomorrow, check tomorrow's events
            let tomorrowEvents = calendarManager.fetchTomorrowEvents()
            let endTime = startTime.addingTimeInterval(duration)
            hasCalendarConflict = tomorrowEvents.contains { event in
                !event.isAllDay && event.startDate < endTime && event.endDate > startTime
            }
        }

        return hasFocusBlockConflict || hasCalendarConflict
    }

    /// Unified energy scoring - single source of truth
    private func calculateEnergyScore(for activity: FocusBlockManager.FocusBlockType, at time: Date) -> Double {
        let rawEnergyScore: Double
        if energyDisplayMode {
            rawEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: activity, at: time)
        } else {
            let hour = Calendar.current.component(.hour, from: time)
            let tcmLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
            rawEnergyScore = SmartRecommendationEngine.convertEnergyLevelToScore(tcmLevel)
        }

        let activityType = ActivityTypeMapper.activityType(for: activity)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: rawEnergyScore, activityType: activityType)
    }

    /// Find best activity for a given time
    private func findBestActivity(for time: Date) -> (activity: FocusBlockManager.FocusBlockType, score: Double) {
        var bestActivity: FocusBlockManager.FocusBlockType = .recovery
        var bestScore: Double = 0

        for activity in FocusBlockManager.FocusBlockType.allCases {
            // Note: No meal-specific filtering needed as there's no .meal FocusBlockType

            let score = calculateEnergyScore(for: activity, at: time)

            if score > bestScore {
                bestScore = score
                bestActivity = activity
            }
        }

        return (bestActivity, bestScore)
    }

    /// Check if time is within meal windows
    private func isInMealWindow(_ time: Date) -> Bool {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: time)
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)

        let breakfastStart = (wakeHour + 1) % 24
        let breakfastEnd = (wakeHour + 3) % 24
        let lunchStart = (wakeHour + 5) % 24
        let lunchEnd = (wakeHour + 7) % 24
        let dinnerStart = (wakeHour + 11) % 24
        let dinnerEnd = (wakeHour + 13) % 24

        return (currentHour >= breakfastStart && currentHour < breakfastEnd) ||
               (currentHour >= lunchStart && currentHour < lunchEnd) ||
               (currentHour >= dinnerStart && currentHour < dinnerEnd)
    }

    /// Get default duration for activity
    private func getDefaultDuration(for activity: FocusBlockManager.FocusBlockType) -> Int {
        switch activity {
        case .deepWork: return 60
        case .creative: return 60
        case .learning: return 45
        case .meeting: return 45
        case .admin: return 30
        case .exercise: return 30
        case .recovery: return 30
        }
    }

    /// Convert hour block to suggestions
    private func createSuggestionsFromBlock(
        _ block: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double),
        currentTime: Date
    ) -> [UnifiedSuggestion] {
        let calendar = Calendar.current
        guard let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: currentTime) else {
            return []
        }

        // Ensure start time is not in the past
        let minStartTime = calendar.date(byAdding: .minute, value: 1, to: currentTime) ?? currentTime
        let adjustedStartTime = max(startTime, minStartTime)

        // Calculate duration (max 120 minutes per suggestion)
        let blockDurationHours = block.endHour - block.startHour
        let maxDurationMinutes = 120
        let maxDurationHours = Double(maxDurationMinutes) / 60.0
        let limitedDurationHours = min(Double(blockDurationHours), maxDurationHours)
        let duration = TimeInterval(limitedDurationHours * 3600)

        return [UnifiedSuggestion(
            activity: block.activity,
            startTime: adjustedStartTime,
            duration: duration,
            energyScore: block.score,
            confidence: 85,
            reason: "Optimal \(block.activity.rawValue.lowercased()) window (\(Int(block.score))% match)",
            action: .schedule,
            isActiveBlock: false,
            contextLabel: nil
        )]
    }
}

// MARK: - Models

/// Unified suggestion model - replaces multiple suggestion types
struct UnifiedSuggestion: Identifiable, Equatable {
    let id = UUID()
    let activity: FocusBlockManager.FocusBlockType
    let startTime: Date
    let duration: TimeInterval
    let energyScore: Double // 0-100
    let confidence: Double  // 0-100
    let reason: String
    let action: SuggestionAction
    let isActiveBlock: Bool
    let contextLabel: String? // "Extend Current Session", "After Session Ends", etc.

    static func == (lhs: UnifiedSuggestion, rhs: UnifiedSuggestion) -> Bool {
        lhs.id == rhs.id
    }
}

enum SuggestionAction {
    case startNow
    case schedule
    case scheduleAfter
    case extendCurrent
    case complete
}

/// Strategy pattern for different suggestion contexts
enum SuggestionStrategy {
    case todaySuggestions(maxCount: Int)
    case tomorrowPlanning
    case activeBlockContext(FocusBlockManager.FocusBlock)
    case conflictResolution([EKEvent])
    case activitySpecific(activity: FocusBlockManager.FocusBlockType, durationMinutes: Int)
}

// MARK: - Conversion Extensions

extension UnifiedSuggestion {
    /// Convert to SuggestedFocusBlock for SmartActionsSection
    func toSuggestedFocusBlock() -> SuggestedFocusBlock {
        let activityType = ActivityTypeMapper.activityType(for: activity)
        let tcmPhase = SmartRecommendationEngine.getTCMPhaseForHour(
            Calendar.current.component(.hour, from: startTime),
            focusBlockManager: nil
        )

        return SuggestedFocusBlock(
            id: id,
            title: "\(activity.rawValue) Block",
            startTime: startTime,
            duration: duration,
            tcmPhase: tcmPhase,
            reason: reason,
            status: .available,
            activityType: activityType
        )
    }

    /// Convert to SmartSuggestion for SmartFocusBlockCreator adaptive interface
    func toSmartSuggestion() -> SmartSuggestion {
        // Map UnifiedEngine actions to SmartSuggestion actions
        let mappedAction: SmartSuggestion.SuggestionAction
        switch action {
        case .startNow:
            mappedAction = .startNow
        case .schedule:
            mappedAction = .schedule
        case .scheduleAfter:
            mappedAction = .scheduleAfter(startTime)
        case .extendCurrent:
            mappedAction = .extendCurrent(duration)
        case .complete:
            mappedAction = .complete
        }

        // Determine if this is a quick action (immediate action)
        let isQuickAction = action == .startNow || action == .complete || action == .extendCurrent

        return SmartSuggestion(
            activity: activity,
            energyScore: energyScore,
            timeScore: energyScore, // Use same score for time
            confidence: confidence,
            startTime: startTime,
            duration: duration,
            reason: reason,
            detailedReasons: [
                "Energy level is \(getEnergyLevelText(energyScore)) for \(activity.rawValue.lowercased())",
                "Performance forecast: \(Int(energyScore))% based on your energy data",
                "Scheduled for optimal timing"
            ],
            action: mappedAction,
            isQuickAction: isQuickAction,
            isActiveBlock: isActiveBlock
        )
    }

    /// Helper function to get energy level text from score
    private func getEnergyLevelText(_ score: Double) -> String {
        switch score {
        case 90...100: return "Excellent"
        case 80..<90: return "Very Good"
        case 70..<80: return "Good"
        case 60..<70: return "Fair"
        default: return "Poor"
        }
    }
    
    /// Convert to TimeRecommendation for SmartFocusBlockCreator custom mode
    func toTimeRecommendation(
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager
    ) -> TimeRecommendation {
        let hour = Calendar.current.component(.hour, from: startTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)

        // Evaluate conflicts
        let conflict = ConflictEvaluator.evaluate(
            start: startTime,
            duration: duration,
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )

        // Build reason struct
        let tcmPhase = focusBlockManager.getTCMRecommendation(for: startTime)
        let reasonDetails = [
            "Energy level is \(energyLevel), matching \(activity.rawValue.lowercased()).",
            tcmPhase,
            "Performance forecast around \(Int(energyScore))% based on your energy data."
        ]

        let reasonSummary = conflict.isBlocking ? "Needs adjustment due to conflict" : "Aligned with your energy rhythm"

        let reasonStruct = TimeRecommendation.RecommendationReason(
            summary: reasonSummary,
            details: reasonDetails
        )

        // Generate alternative slots (±2, +3 hours)
        let calendar = Calendar.current
        let offsets = [-2, 2, 3]
        let alternatives = offsets.compactMap { offset -> TimeRecommendation.AlternativeSlot? in
            guard let altTime = calendar.date(byAdding: .hour, value: offset, to: startTime) else { return nil }
            let altScore = SmartRecommendationEngine.performanceScore(
                for: altTime,
                focusType: activity,
                focusBlockManager: focusBlockManager
            )
            let formatter = DateFormatter()
            formatter.dateFormat = "E HH:mm"
            let label = formatter.string(from: altTime)
            return TimeRecommendation.AlternativeSlot(label: label, startTime: altTime, score: altScore)
        }

        return TimeRecommendation(
            startTime: startTime,
            score: energyScore,
            energyLevel: energyLevel,
            reason: reasonStruct,
            conflict: conflict,
            alternativeSlots: alternatives,
            contextLabel: contextLabel
        )
    }
}
