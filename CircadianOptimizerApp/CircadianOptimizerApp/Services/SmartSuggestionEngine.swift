import SwiftUI
import EventKit
import Foundation

// MARK: - Smart Suggestion Engine

struct SmartSuggestionEngine {
    static func generateContextualSuggestions(
        context: SmartFocusBlockCreatorConfig.CreationContext,
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool,
        preferredStartTime: Date? = nil
    ) -> [SmartSuggestion] {

        var suggestions: [SmartSuggestion] = []

        switch context {
        case .noActiveBlock:
            suggestions = generateNoActiveBlockSuggestions(
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )

        case .hasActiveBlock(let activeBlock):
            suggestions = generateActiveBlockSuggestions(
                activeBlock: activeBlock,
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )

        case .hasConflicts(let conflicts):
            suggestions = generateConflictResolutionSuggestions(
                conflicts: conflicts,
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )

        case .planningMode:
            // Use preferred start time for tomorrow planning
            let planningBaseTime = preferredStartTime ?? currentTime
            suggestions = generatePlanningModeSuggestions(
                currentTime: planningBaseTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )

        case .quickCreate:
            suggestions = generateQuickCreateSuggestions(
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )
        }

        // Filter out suggestions that conflict with already scheduled focus blocks
        // BUT keep the active block itself (marked with isActiveBlock: true)
        // AND when in active block context, exclude the active block from conflict checks
        let excludingId: UUID? = {
            if case .hasActiveBlock(let activeBlock) = context {
                return activeBlock.id
            }
            return nil
        }()

        let filteredSuggestions = suggestions.filter { suggestion in
            // Always keep the active block suggestion
            if suggestion.isActiveBlock {
                return true
            }

            // For other suggestions, check if they conflict with existing focus blocks or calendar events
            // Exclude the active block from conflict checks (so future suggestions don't conflict with it)
            let conflict = ConflictEvaluator.evaluate(
                start: suggestion.startTime,
                duration: suggestion.duration,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                excludingId: excludingId
            )
            // Phase 3.3.2: Filter out BOTH focus block conflicts AND calendar conflicts
            return !conflict.isBlocking  // isBlocking = hasFocusBlockConflict || hasCalendarConflict
        }

        // ✅ FIX: Sort chronologically for planning mode, by priority for other contexts
        let isPlanningMode = context == .planningMode

        return filteredSuggestions.sorted { lhs, rhs in
            if isPlanningMode {
                // Planning mode: Sort chronologically (earliest first)
                return lhs.startTime < rhs.startTime
            } else {
                // Other contexts: Sort by priority
                // Priority 1: Active blocks first (highest priority)
                if lhs.isActiveBlock != rhs.isActiveBlock {
                    return lhs.isActiveBlock
                }

                // Priority 2: Quick actions (immediate actions)
                if lhs.isQuickAction != rhs.isQuickAction {
                    return lhs.isQuickAction
                }

                // Priority 3: Sort chronologically (earliest time first)
                let timeComparison = lhs.startTime.compare(rhs.startTime)
                if timeComparison != .orderedSame {
                    return timeComparison == .orderedAscending // Earliest time first
                }

                // Priority 4: Higher overall score
                return lhs.overallScore > rhs.overallScore
            }
        }
    }

    // MARK: - Shared Helper for Consistent Time Recommendations

    /// Get top N time recommendations for a specific activity using the same logic as Custom mode
    /// This ensures Smart Suggestions and Custom mode show identical times and percentages
    private static func getTopCandidatesForActivity(
        activity: FocusBlockManager.FocusBlockType,
        durationMinutes: Int,
        config: SmartFocusBlockCreatorConfig,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        now: Date,
        count: Int = 1
    ) -> [TimeRecommendation] {
        let engine = SmartRecommendationEngine(
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager,
            now: now
        )
        let recommendations = engine.getSmartTimeRecommendations(
            for: activity,
            expectedDurationMinutes: durationMinutes,
            config: config
        )
        // Return top N candidates sorted by score
        return Array(recommendations.prefix(count))
    }

    private static func generateNoActiveBlockSuggestions(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SmartSuggestion] {

        // ✅ NEW: Use same candidate time logic as Custom mode for consistency

        // 1. Determine context
        let activeBlock = focusBlockManager.getActiveBlock()
        let context: SmartFocusBlockCreatorConfig.CreationContext
        if let active = activeBlock {
            context = .hasActiveBlock(active)
        } else {
            context = .noActiveBlock
        }

        // 2. Create config with context
        let config = SmartFocusBlockCreatorConfig(
            preselectedType: nil,
            preferredStartTime: nil,
            source: .user,
            context: context,
            flow: .adaptiveInterface
        )

        // 3. Define ALL 7 activities to suggest with default durations
        let activitiesToSuggest: [(activity: FocusBlockManager.FocusBlockType, duration: Int)] = [
            (.deepWork, 60),
            (.creative, 60),
            (.admin, 30),
            (.learning, 45),
            (.meeting, 45),
            (.exercise, 30),
            (.recovery, 30)
        ]

        // 4. Get top candidate for each activity using same logic as Custom mode
        var suggestions: [SmartSuggestion] = []

        for (activity, durationMinutes) in activitiesToSuggest {
            let topCandidates = getTopCandidatesForActivity(
                activity: activity,
                durationMinutes: durationMinutes,
                config: config,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                now: currentTime,
                count: 1
            )
            
            guard let topCandidate = topCandidates.first else { continue }

            // 5. Convert TimeRecommendation to SmartSuggestion
            let isImmediate = abs(topCandidate.startTime.timeIntervalSince(currentTime)) < 5 * 60 // Within 5 minutes
            let hasActiveConflict = activeBlock != nil

            suggestions.append(SmartSuggestion(
                activity: activity,
                energyScore: topCandidate.score,
                timeScore: topCandidate.score,
                confidence: topCandidate.score >= 60 ? 90.0 : 70.0,
                startTime: topCandidate.startTime,
                duration: TimeInterval(durationMinutes * 60),
                reason: topCandidate.contextLabel ?? (hasActiveConflict
                    ? "Start \(activity.rawValue.lowercased()) after current session"
                    : topCandidate.reason.details.first ?? "Good time for \(activity.rawValue.lowercased())"),
                detailedReasons: topCandidate.reason.details, // NEW: Pass all details
                action: isImmediate ? .startNow : .startAtTime(topCandidate.startTime),
                isQuickAction: isImmediate,
                isActiveBlock: false
            ))
        }

        return suggestions
    }
    
    private static func generateActiveBlockSuggestions(
        activeBlock: FocusBlockManager.FocusBlock,
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SmartSuggestion] {

        var suggestions: [SmartSuggestion] = []

        // First: Show the active block with Complete button
        suggestions.append(SmartSuggestion(
            activity: activeBlock.type,
            energyScore: calculateRealEnergyScore(for: activeBlock.type, at: activeBlock.startTime, energyDisplayMode: energyDisplayMode, focusBlockManager: focusBlockManager),
            timeScore: 100.0,
            confidence: 100.0,
            startTime: activeBlock.startTime,
            duration: activeBlock.duration,
            reason: "Current \(activeBlock.type.rawValue.lowercased()) session in progress",
            detailedReasons: [
                "Session started at \(DateFormatterCache.shortTime.string(from: activeBlock.startTime))",
                "Planned duration: \(FormattingHelpers.formatDuration(activeBlock.duration))",
                "Energy alignment: \(Int(calculateRealEnergyScore(for: activeBlock.type, at: activeBlock.startTime, energyDisplayMode: energyDisplayMode, focusBlockManager: focusBlockManager)))%"
            ],
            action: .complete,
            isQuickAction: true,
            isActiveBlock: true
        ))

        // ✅ FIX: Use SmartRecommendationEngine to find optimal times for each activity
        // This prevents all 8 activities from being filtered out if there's a conflict
        // at the exact session end time

        // 1. Create config with active block context
        let config = SmartFocusBlockCreatorConfig(
            preselectedType: nil,
            preferredStartTime: nil,
            source: .user,
            context: .hasActiveBlock(activeBlock),
            flow: .adaptiveInterface
        )

        // 2. Define ALL 8 activities to suggest with default durations
        let activitiesToSuggest: [(activity: FocusBlockManager.FocusBlockType, duration: Int)] = [
            (.deepWork, 60),
            (.creative, 60),
            (.admin, 30),
            (.learning, 45),
            (.meeting, 45),
            (.exercise, 30),
            (.recovery, 30),
        ]

        // 3. Get top candidate for each activity using SmartRecommendationEngine
        for (activity, durationMinutes) in activitiesToSuggest {
            let topCandidates = getTopCandidatesForActivity(
                activity: activity,
                durationMinutes: durationMinutes,
                config: config,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                now: currentTime,
                count: 1
            )

            guard let topCandidate = topCandidates.first else { continue }

            // 4. Convert TimeRecommendation to SmartSuggestion
            // Check if this is the "After Session Ends" candidate
            let isAfterSession = topCandidate.contextLabel == "After Session Ends"

            suggestions.append(SmartSuggestion(
                activity: activity,
                energyScore: topCandidate.score,
                timeScore: topCandidate.score,
                confidence: topCandidate.score >= 60 ? 90.0 : 70.0,
                startTime: topCandidate.startTime,
                duration: TimeInterval(durationMinutes * 60),
                reason: topCandidate.contextLabel ?? "Start \(activity.rawValue.lowercased()) after current session",
                detailedReasons: topCandidate.reason.details,
                action: isAfterSession ? .scheduleAfter(activeBlock.actualEndTime) : .startAtTime(topCandidate.startTime),
                isQuickAction: isAfterSession,
                isActiveBlock: false
            ))
        }

        return suggestions
    }
    
    private static func generateConflictResolutionSuggestions(
        conflicts: [EKEvent],
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SmartSuggestion] {

        // Find optimal slots around conflicts (only future conflicts)
        let futureConflicts = conflicts.filter { $0.startDate > currentTime }
        let nextConflict = futureConflicts.first

        var suggestions: [SmartSuggestion] = []

        // Define ALL 8 activities to suggest with default durations
        let activitiesToSuggest: [(activity: FocusBlockManager.FocusBlockType, duration: Int)] = [
            (.deepWork, 60),
            (.creative, 60),
            (.admin, 30),
            (.learning, 45),
            (.meeting, 45),
            (.exercise, 30),
            (.recovery, 30),
        ]

        // 0. ✅ PRIORITY: Suggest starting NOW if no immediate conflicts
        // Check if current time is available (no conflict in next 15 minutes)
        let nowPlusFifteen = Calendar.current.date(byAdding: .minute, value: 15, to: currentTime) ?? currentTime
        let hasImmediateConflict = futureConflicts.contains { conflict in
            conflict.startDate < nowPlusFifteen
        } || focusBlockManager.hasConflict(startTime: currentTime, duration: 15 * 60)

        if !hasImmediateConflict {
            // Current time is free - suggest all activities starting NOW
            for (activity, durationMinutes) in activitiesToSuggest {
                let energyScore = calculateActivityMatchPercentage(
                    for: activity,
                    at: currentTime,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                suggestions.append(SmartSuggestion(
                    activity: activity,
                    energyScore: energyScore,
                    timeScore: energyScore,
                    confidence: energyScore >= 60 ? 95.0 : 75.0,
                    startTime: currentTime,
                    duration: TimeInterval(durationMinutes * 60),
                    reason: "Start \(activity.rawValue.lowercased()) now - optimal timing",
                    detailedReasons: [
                        "Energy level is \(getEnergyLevelText(energyScore)), perfect for \(activity.rawValue.lowercased())",
                        "No conflicts with your current schedule",
                        "Performance forecast: \(Int(energyScore))% based on your energy data"
                    ],
                    action: .startNow,
                    isQuickAction: true, // High priority - immediate action
                    isActiveBlock: false
                ))
            }
        }

        // 1. Generate suggestions for time slots AFTER conflicts (prioritize next conflict)
        if let nextConflict = nextConflict,
           let timeAfterConflict = Calendar.current.date(byAdding: .minute, value: 15, to: nextConflict.endDate),
           timeAfterConflict > currentTime { // Only suggest future times

            // Generate all 7 activities for the slot after this conflict
            for (activity, durationMinutes) in activitiesToSuggest {
                let energyScore = calculateActivityMatchPercentage(
                    for: activity,
                    at: timeAfterConflict,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                suggestions.append(SmartSuggestion(
                    activity: activity,
                    energyScore: energyScore,
                    timeScore: energyScore,
                    confidence: energyScore >= 60 ? 90.0 : 70.0,
                    startTime: timeAfterConflict,
                    duration: TimeInterval(durationMinutes * 60),
                    reason: "Start \(activity.rawValue.lowercased()) after your \(nextConflict.title ?? "meeting")",
                    detailedReasons: [
                        "Energy level will be \(getEnergyLevelText(energyScore)) after your meeting",
                        "Scheduled after: \(nextConflict.title ?? "meeting") ends at \(DateFormatterCache.shortTime.string(from: nextConflict.endDate))",
                        "Performance forecast: \(Int(energyScore))% based on your energy data"
                    ],
                    action: .scheduleAfter(nextConflict.endDate),
                    isQuickAction: false,
                    isActiveBlock: false
                ))
            }
        }

        // 2. Try to find slots BEFORE the next conflict (only if not in the past)
        if let nextConflict = nextConflict {
            // Try 60-minute slot before conflict
            if let timeBeforeConflict = Calendar.current.date(byAdding: .minute, value: -60, to: nextConflict.startDate),
               timeBeforeConflict > currentTime { // Only suggest future times

                // Suggest shorter activities that fit (30-45 min)
                let shortActivities: [(activity: FocusBlockManager.FocusBlockType, duration: Int)] = [
                    (.admin, 30),
                    (.exercise, 30),
                    (.recovery, 30),
                    (.learning, 45),
                ]

                for (activity, durationMinutes) in shortActivities {
                    let energyScore = calculateActivityMatchPercentage(
                        for: activity,
                        at: timeBeforeConflict,
                        energyDisplayMode: energyDisplayMode,
                        focusBlockManager: focusBlockManager
                    )

                    suggestions.append(SmartSuggestion(
                        activity: activity,
                        energyScore: energyScore,
                        timeScore: energyScore,
                        confidence: energyScore >= 60 ? 85.0 : 65.0,
                        startTime: timeBeforeConflict,
                        duration: TimeInterval(durationMinutes * 60),
                        reason: "Quick \(activity.rawValue.lowercased()) before your \(nextConflict.title ?? "meeting")",
                        detailedReasons: [
                            "Energy level is \(getEnergyLevelText(energyScore)) before your meeting",
                            "Scheduled before: \(nextConflict.title ?? "meeting") starts at \(DateFormatterCache.shortTime.string(from: nextConflict.startDate))",
                            "Performance forecast: \(Int(energyScore))% based on your energy data"
                        ],
                        action: .scheduleBefore(nextConflict.startDate),
                        isQuickAction: false,
                        isActiveBlock: false
                    ))
                }
            }
        }

        // 3. If no conflicts or all suggestions filtered out, fall back to immediate availability
        if suggestions.isEmpty {
            // Use the same logic as noActiveBlock to suggest immediate next activities
            return generateNoActiveBlockSuggestions(
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )
        }

        return suggestions
    }
    
    private static func generatePlanningModeSuggestions(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SmartSuggestion] {

        // ✅ FIX: Check if planning for tomorrow by comparing dates, not hours
        let calendar = Calendar.current
        let now = Date()
        let isPlanningTomorrow = !calendar.isDate(currentTime, inSameDayAs: now)

        if isPlanningTomorrow {
            // Use OptimalScheduleEngine for tomorrow planning
            // Generates a full day's optimal schedule hour-by-hour
            // Note: OptimalScheduleEngine expects TODAY's date as baseTime
            // It internally adds +1 day to calculate tomorrow
            let optimalSchedule = OptimalScheduleEngine.generateTomorrowOptimalSchedule(
                baseTime: Date(),
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )

            // Convert SuggestedFocusBlock to SmartSuggestion
            return optimalSchedule.map { block in
                let calendar = Calendar.current
                let hour = calendar.component(.hour, from: block.startTime)

                let timeDescription: String
                switch hour {
                case 6..<9: timeDescription = "Early Morning"
                case 9..<12: timeDescription = "Morning"
                case 12..<14: timeDescription = "Midday"
                case 14..<17: timeDescription = "Afternoon"
                case 17..<20: timeDescription = "Evening"
                default: timeDescription = "Late Evening"
                }

                // Parse activity from block title
                let activityType: FocusBlockManager.FocusBlockType
                if let type = FocusBlockManager.FocusBlockType.allCases.first(where: { block.title.contains($0.rawValue) }) {
                    activityType = type
                } else {
                    activityType = .deepWork // Fallback
                }

                // Calculate energy score
                let energyScore = calculateActivityMatchPercentage(
                    for: activityType,
                    at: block.startTime,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                return SmartSuggestion(
                    activity: activityType,
                    energyScore: energyScore,
                    timeScore: 90.0,
                    confidence: 85.0,
                    startTime: block.startTime,
                    duration: block.duration,
                    reason: "\(timeDescription) - \(block.reason)",
                    detailedReasons: [
                        "Energy level is \(getEnergyLevelText(energyScore)) for \(activityType.rawValue.lowercased())",
                        "Scheduled for \(timeDescription)",
                        "Performance forecast: \(Int(energyScore))% based on your energy data"
                    ],
                    action: .schedule,
                    isQuickAction: false,
                    isActiveBlock: false
                )
            }
        } else {
            // Today planning: Generate remaining optimal schedule for today
            let optimalSchedule = OptimalScheduleEngine.generateTodayOptimalSchedule(
                currentTime: currentTime,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode,
                maxSuggestions: 6 // Show more suggestions for planning mode
            )

            // Convert SuggestedFocusBlock to SmartSuggestion
            return optimalSchedule.map { block in
                let calendar = Calendar.current
                let hour = calendar.component(.hour, from: block.startTime)

                // Calculate time until this block
                let hoursUntil = Int(block.startTime.timeIntervalSince(currentTime) / 3600)
                let timeLabel = hoursUntil == 0 ? "Now" : "In \(hoursUntil) hour\(hoursUntil > 1 ? "s" : "")"

                // Parse activity from block title
                let activityType: FocusBlockManager.FocusBlockType
                if let type = FocusBlockManager.FocusBlockType.allCases.first(where: { block.title.contains($0.rawValue) }) {
                    activityType = type
                } else {
                    activityType = .deepWork // Fallback
                }

                // Calculate energy score
                let energyScore = calculateActivityMatchPercentage(
                    for: activityType,
                    at: block.startTime,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                return SmartSuggestion(
                    activity: activityType,
                    energyScore: energyScore,
                    timeScore: 80.0,
                    confidence: 75.0,
                    startTime: block.startTime,
                    duration: block.duration,
                    reason: "\(timeLabel) - \(block.reason)",
                    detailedReasons: [
                        "Energy level is \(getEnergyLevelText(energyScore)) for \(activityType.rawValue.lowercased())",
                        "Scheduled for \(timeLabel)",
                        "Performance forecast: \(Int(energyScore))% based on your energy data"
                    ],
                    action: .schedule,
                    isQuickAction: hoursUntil == 0,
                    isActiveBlock: false
                )
            }
        }
    }
    
    private static func generateQuickCreateSuggestions(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SmartSuggestion] {

        let optimalActivity = getOptimalActivityForHour(at: currentTime, energyDisplayMode: energyDisplayMode, focusBlockManager: focusBlockManager)

        return [
            SmartSuggestion(
                activity: optimalActivity.type,
                energyScore: optimalActivity.matchPercentage,
                timeScore: 95.0,
                confidence: 90.0,
                startTime: currentTime,
                duration: optimalActivity.duration,
                reason: "Perfect time for \(optimalActivity.type.rawValue.lowercased())",
                detailedReasons: [
                    "Energy level is \(getEnergyLevelText(optimalActivity.matchPercentage)) for \(optimalActivity.type.rawValue.lowercased())",
                    "No conflicts with your current schedule",
                    "Performance forecast: \(Int(optimalActivity.matchPercentage))% based on your energy data"
                ],
                action: .startNow,
                isQuickAction: true,
                isActiveBlock: false
            )
        ]
    }
    
    // MARK: - Helper Functions
    
    private static func getEnergyLevelText(_ score: Double) -> String {
        switch score {
        case 90...100: return "Excellent"
        case 80..<90: return "Very Good"
        case 70..<80: return "Good"
        case 60..<70: return "Fair"
        default: return "Poor"
        }
    }
    
    private static func getOptimalActivityForHour(
        at time: Date,
        energyDisplayMode: Bool,
        focusBlockManager: FocusBlockManager
    ) -> (type: FocusBlockManager.FocusBlockType, matchPercentage: Double, duration: TimeInterval) {

        // 1. Extract hour from time for activity selection
        let hour = Calendar.current.component(.hour, from: time)

        // 2. Determine optimal activity based on time of day
        let activity: FocusBlockManager.FocusBlockType
        let duration: TimeInterval

        switch hour {
        case 6...8:
            activity = .admin
            duration = 30 * 60 // 30 minutes
        case 9...11:
            activity = .deepWork
            duration = 60 * 60 // 1 hour
        case 12...14:
            activity = .meeting
            duration = 45 * 60 // 45 minutes
        case 15...17:
            activity = .learning
            duration = 45 * 60 // 45 minutes
        case 18...20:
            activity = .creative
            duration = 60 * 60 // 1 hour
        default:
            activity = .recovery
            duration = 30 * 60 // 30 minutes
        }

        // 3. Calculate match percentage with minute-level precision
        let matchPercentage = calculateActivityMatchPercentage(
            for: activity,
            at: time,
            energyDisplayMode: energyDisplayMode,
            focusBlockManager: focusBlockManager
        )

        return (activity, matchPercentage, duration)
    }

    /// Calculates activity match percentage (0-100) for display with minute-level precision
    /// This ensures Smart Suggestions and Custom mode show identical percentages
    /// Uses the full learning system (onboarding + sleep + feedback) then converts to match %
    private static func calculateActivityMatchPercentage(
        for activity: FocusBlockManager.FocusBlockType,
        at time: Date,
        energyDisplayMode: Bool,
        focusBlockManager: FocusBlockManager
    ) -> Double {
        // Phase 3.3.3: Use EnergyScoringService for centralized energy scoring
        let energyScoringService = EnergyScoringService(
            focusBlockManager: focusBlockManager,
            energyDisplayMode: energyDisplayMode
        )

        return energyScoringService.calculateEnergyScore(for: activity, at: time)
    }

    /// Calculate real energy score using the same method as ScheduleView for consistency
    private static func calculateRealEnergyScore(for activity: FocusBlockManager.FocusBlockType, at time: Date, energyDisplayMode: Bool, focusBlockManager: FocusBlockManager) -> Double {
        // Phase 3.3.3: Use EnergyScoringService for centralized energy scoring
        let energyScoringService = EnergyScoringService(
            focusBlockManager: focusBlockManager,
            energyDisplayMode: energyDisplayMode
        )

        return energyScoringService.calculateEnergyScore(for: activity, at: time)
    }

    // MARK: - Helper Functions for Smart Suggestions

    /// Get default duration for each activity type (in minutes)
    private static func getDefaultDuration(for activity: FocusBlockManager.FocusBlockType) -> Int {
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

    /// Format time remaining for active blocks
    private static func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let minutes = Int(timeInterval / 60)
        let hours = minutes / 60
        let remainingMinutes = minutes % 60

        if hours > 0 {
            return "\(hours)h \(remainingMinutes)m"
        } else {
            return "\(remainingMinutes)m"
        }
    }

    /// Build reason struct for time recommendations
    private static func buildReasons(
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

    // MARK: - Phase 1: Unified Smart Suggestions Generator

    /// Generate TimeRecommendation objects for Smart Suggestions tab
    /// Returns recommendations for ALL 8 activities ranked by energy score
    static func generateSmartTimeRecommendations(
        context: SmartFocusBlockCreatorConfig.CreationContext,
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [TimeRecommendation] {

        var recommendations: [TimeRecommendation] = []

        switch context {
        case .noActiveBlock:
            // Generate recommendations for ALL 8 activities at current time
            for activityType in FocusBlockManager.FocusBlockType.allCases {
                let energyScore = calculateActivityMatchPercentage(
                    for: activityType,
                    at: currentTime,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                let duration = getDefaultDuration(for: activityType)
                let conflict = ConflictEvaluator.evaluate(
                    start: currentTime,
                    duration: TimeInterval(duration * 60),
                    focusBlockManager: focusBlockManager,
                    calendarManager: calendarManager
                )

                let hour = Calendar.current.component(.hour, from: currentTime)
                let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(
                    for: hour,
                    focusBlockManager: focusBlockManager
                )

                let reasons = buildReasons(
                    energyLevel: energyLevel,
                    type: activityType,
                    tcm: focusBlockManager.getTCMRecommendation(for: currentTime),
                    compatibility: energyScore,
                    conflict: conflict
                )

                recommendations.append(TimeRecommendation(
                    startTime: currentTime,
                    score: energyScore,
                    energyLevel: energyLevel,
                    reason: reasons,
                    conflict: conflict,
                    alternativeSlots: [],
                    contextLabel: nil
                ))
            }

            // Sort by energy score (highest first)
            return recommendations.sorted { $0.score > $1.score }

        case .hasActiveBlock(let activeBlock):
            let endTime = activeBlock.actualEndTime
            let timeRemaining = endTime.timeIntervalSince(currentTime)

            // 1. Active block card (shown first)
            let activeEnergyScore = calculateActivityMatchPercentage(
                for: activeBlock.type,
                at: activeBlock.startTime,
                energyDisplayMode: energyDisplayMode,
                focusBlockManager: focusBlockManager
            )

            let activeReasons = TimeRecommendation.RecommendationReason(
                summary: "Current \(activeBlock.type.rawValue) session",
                details: [
                    "\(formatTimeRemaining(timeRemaining)) remaining",
                    "Started at \(DateFormatterCache.shortTime.string(from: activeBlock.startTime))"
                ]
            )

            recommendations.append(TimeRecommendation(
                startTime: activeBlock.startTime,
                score: activeEnergyScore,
                energyLevel: "Active",
                reason: activeReasons,
                conflict: ConflictEvaluation(hasFocusBlockConflict: false, hasCalendarConflict: false),
                alternativeSlots: [],
                contextLabel: "Current Session"
            ))

            // 2. ALL activities ranked by energy at end time
            for activityType in FocusBlockManager.FocusBlockType.allCases {
                let energyScore = calculateActivityMatchPercentage(
                    for: activityType,
                    at: endTime,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                let duration = getDefaultDuration(for: activityType)
                let conflict = ConflictEvaluator.evaluate(
                    start: endTime,
                    duration: TimeInterval(duration * 60),
                    focusBlockManager: focusBlockManager,
                    calendarManager: calendarManager
                )

                let hour = Calendar.current.component(.hour, from: endTime)
                let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(
                    for: hour,
                    focusBlockManager: focusBlockManager
                )

                let reasons = buildReasons(
                    energyLevel: energyLevel,
                    type: activityType,
                    tcm: focusBlockManager.getTCMRecommendation(for: endTime),
                    compatibility: energyScore,
                    conflict: conflict
                )

                recommendations.append(TimeRecommendation(
                    startTime: endTime,
                    score: energyScore,
                    energyLevel: energyLevel,
                    reason: reasons,
                    conflict: conflict,
                    alternativeSlots: [],
                    contextLabel: nil
                ))
            }

            // Active block first, rest sorted by energy
            return recommendations

        default:
            // For other contexts, return empty (use existing generators)
            return []
        }
    }

    /// Generate optimal schedule for tomorrow
    /// Groups consecutive hours with same best activity
    static func generateTomorrowOptimalSchedule(
        focusBlockManager: FocusBlockManager,
        energyDisplayMode: Bool
    ) -> [TimeRecommendation] {

        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        let calendar = Calendar.current

        var schedule: [(activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
        var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

        // Scan 6am - 11pm (awake hours)
        for hour in 6..<23 {
            let timeAt = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow)!

            // Find best activity for this hour
            var bestActivity: FocusBlockManager.FocusBlockType = .recovery
            var bestScore: Double = 0

            for activity in FocusBlockManager.FocusBlockType.allCases {
                let score = calculateActivityMatchPercentage(
                    for: activity,
                    at: timeAt,
                    energyDisplayMode: energyDisplayMode,
                    focusBlockManager: focusBlockManager
                )

                if score > bestScore {
                    bestScore = score
                    bestActivity = activity
                }
            }

            // Group consecutive hours with same activity
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, hour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    schedule.append(block)
                }
                currentBlock = (bestActivity, hour, hour + 1, bestScore)
            }
        }

        if let block = currentBlock {
            schedule.append(block)
        }

        // Convert to TimeRecommendations
        return schedule.map { block in
            let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: tomorrow)!
            let duration = TimeInterval((block.endHour - block.startHour) * 3600)
            let hourCount = block.endHour - block.startHour

            let reasons = TimeRecommendation.RecommendationReason(
                summary: "Optimal \(block.activity.rawValue.lowercased()) window",
                details: [
                    "\(hourCount) hour\(hourCount > 1 ? "s" : "") of peak energy",
                    "Energy match: \(Int(block.score))%"
                ]
            )

            return TimeRecommendation(
                startTime: startTime,
                score: block.score,
                energyLevel: "Peak",
                reason: reasons,
                conflict: ConflictEvaluation(hasFocusBlockConflict: false, hasCalendarConflict: false),
                alternativeSlots: [],
                contextLabel: "Tomorrow"
            )
        }
    }
}
