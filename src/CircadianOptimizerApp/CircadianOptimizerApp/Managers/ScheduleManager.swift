import SwiftUI
import Foundation
import EventKit

// MARK: - Schedule Manager
// Manages focus block suggestions, calendar integration, and conflict detection

class ScheduleManager {

    // MARK: - Suggested Focus Blocks Generation

    /// Generates wake-time relative focus block suggestions for today and tomorrow
    /// FIXED: All times now calculated relative to user's wake time (not hardcoded absolute hours)
    static func getSuggestedFocusBlocks(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        calendarEvents: [EKEvent]
    ) -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        var suggestions: [SuggestedFocusBlock] = []

        // Get wake time for relative calculations
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)

        // Helper function to check for overlapping times
        func isOverlapping(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> Bool {
            return max(aStart, bStart) < min(aEnd, bEnd)
        }

        // Helper function to check if time falls in sleep window
        func isInSleepWindow(start: Date, end: Date, calendar: Calendar) -> Bool {
            let sleepTime = UserPreferencesManager.shared.sleepTime
            let wakeTime = UserPreferencesManager.shared.wakeTime

            let startHour = calendar.component(.hour, from: start)
            let startMinute = calendar.component(.minute, from: start)
            let endHour = calendar.component(.hour, from: end)
            let endMinute = calendar.component(.minute, from: end)

            let sleepHour = calendar.component(.hour, from: sleepTime)
            let sleepMinute = calendar.component(.minute, from: sleepTime)
            let wakeHour = calendar.component(.hour, from: wakeTime)
            let wakeMinute = calendar.component(.minute, from: wakeTime)

            // Add buffer: 1 hour before sleep, 30 minutes after wake
            var sleepBufferHour = sleepHour - 1
            if sleepBufferHour < 0 { sleepBufferHour += 24 }
            let sleepBufferMinute = sleepMinute

            let wakeBufferHour = wakeHour
            var wakeBufferMinute = wakeMinute + 30
            var wakeBufferHourAdjusted = wakeBufferHour
            if wakeBufferMinute >= 60 {
                wakeBufferMinute -= 60
                wakeBufferHourAdjusted = (wakeBufferHour + 1) % 24
            }

            // Convert times to minutes since midnight for easier comparison
            func timeInMinutes(hour: Int, minute: Int) -> Int {
                return hour * 60 + minute
            }

            let suggestionStartMinutes = timeInMinutes(hour: startHour, minute: startMinute)
            let suggestionEndMinutes = timeInMinutes(hour: endHour, minute: endMinute)
            let sleepStartMinutes = timeInMinutes(hour: sleepBufferHour, minute: sleepBufferMinute)
            let wakeEndMinutes = timeInMinutes(hour: wakeBufferHourAdjusted, minute: wakeBufferMinute)

            // Handle midnight wraparound for sleep window
            if sleepStartMinutes > wakeEndMinutes {
                // Sleep window crosses midnight (e.g., 22:00 - 07:30)
                // Block is in sleep window if it's after sleep start OR before wake end
                if suggestionEndMinutes < wakeEndMinutes {
                    // Suggestion ends before wake (handles midnight wraparound for suggestion)
                    return true
                }
                if suggestionStartMinutes >= sleepStartMinutes {
                    // Suggestion starts after sleep buffer
                    return true
                }
                if suggestionEndMinutes <= wakeEndMinutes && suggestionStartMinutes >= sleepStartMinutes {
                    // Suggestion spans midnight and overlaps sleep
                    return true
                }
            } else {
                // Sleep window doesn't cross midnight (unusual but possible)
                if suggestionStartMinutes >= sleepStartMinutes && suggestionStartMinutes < wakeEndMinutes {
                    return true
                }
                if suggestionEndMinutes > sleepStartMinutes && suggestionEndMinutes <= wakeEndMinutes {
                    return true
                }
            }

            return false
        }

        // Date-aware status function
        func statusFor(start: Date, duration: TimeInterval) -> SuggestionStatus {
            let end = start.addingTimeInterval(duration)
            let now = currentTime

            // Check if this exact suggestion has been scheduled by user
            let isExactMatch = focusBlockManager.focusBlocks.contains { block in
                let timeDifference = abs(block.startTime.timeIntervalSince(start))
                let durationDifference = abs(block.duration - duration)
                return timeDifference <= 900 && durationDifference <= 900 // 15 minutes tolerance
            }

            if isExactMatch {
                return now > end ? .finished : .scheduled
            }

            // Check for conflicts with other focus blocks on the same day
            for block in focusBlockManager.focusBlocks {
                if calendar.isDate(block.startTime, inSameDayAs: start) {
                    let bEnd = block.actualEndTime
                    if isOverlapping(start, end, block.startTime, bEnd) {
                        return .notAvailable // Conflict with another block
                    }
                }
            }

            // Check for conflicts with calendar events on the same day
            let isToday = calendar.isDateInToday(start)
            if isToday {
                let dayEvents = calendarEvents.filter { event in
                    calendar.isDate(event.startDate, inSameDayAs: start)
                }

                for event in dayEvents {
                    if isOverlapping(start, end, event.startDate, event.endDate) {
                        return .notAvailable
                    }
                }
            }

            // NEW: Check if suggestion overlaps with sleep time window
            if isInSleepWindow(start: start, end: end, calendar: calendar) {
                return .notAvailable
            }

            // Past and not scheduled
            if now > end { return .finishedUnscheduled }
            if now > start && now < end { return .notAvailable }
            return .available
        }

        // Check for sleep debt to adjust suggestions
        let hasSleepDebt = focusBlockManager.healthKitManager?.sleepDebt ?? 0 > 0
        let sleepDebtHours = focusBlockManager.healthKitManager?.sleepDebtHours ?? 0

        // Generate suggestions for today and tomorrow
        let today = currentTime
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime

        for (dayIndex, day) in [today, tomorrow].enumerated() {
            let dayName = dayIndex == 0 ? "Today" : "Tomorrow"

            // FIXED: All times now relative to wake time (not hardcoded)
            // Deep Work Block 1: 2-4 hours after wake (cortisol peak + rising body temp)
            let deepWorkStart = calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: wakeMinute, second: 0, of: day) ?? day

            // Secondary Work: 3.5-5 hours after wake (still peak mental clarity)
            let secondaryWorkStart = calendar.date(bySettingHour: (wakeHour + 3) % 24, minute: (wakeMinute + 30) % 60, second: 0, of: day) ?? day

            // NSDR & Recovery: 6-7 hours after wake (natural afternoon dip)
            let nsdrStart = calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: wakeMinute, second: 0, of: day) ?? day

            // Light Tasks: 7-8 hours after wake (post-NSDR recovery)
            let lightTasksStart = calendar.date(bySettingHour: (wakeHour + 7) % 24, minute: wakeMinute, second: 0, of: day) ?? day

            // Exercise Peak: 8-10 hours after wake (peak coordination & power)
            let exerciseStart = calendar.date(bySettingHour: (wakeHour + 8) % 24, minute: wakeMinute, second: 0, of: day) ?? day

            // Learning & Skills: 10-11.5 hours after wake (skill consolidation)
            let learningStart = calendar.date(bySettingHour: (wakeHour + 10) % 24, minute: wakeMinute, second: 0, of: day) ?? day

            // Deep Work Block 1 (wake+2 to wake+3.5) - Most challenging cognitive tasks
            let deepWork = SuggestedFocusBlock(
                id: UUID(),
                title: hasSleepDebt ? "Light Cognitive Tasks" : "Deep Work Block 1",
                startTime: deepWorkStart,
                duration: AppConstants.Duration.hours(1.5),
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 2) % 24, energyProfileManager: energyProfileManager),
                reason: hasSleepDebt ? 
                    "Lighter cognitive tasks due to sleep debt (\(String(format: "%.1f", sleepDebtHours))h deficit) - \(dayName)" :
                    "Most challenging cognitive tasks & strategic thinking - \(dayName)",
                status: statusFor(start: deepWorkStart, duration: AppConstants.Duration.hours(1.5)),
                activityType: hasSleepDebt ? .administrative : .deepWork
            )

            // Secondary Work (wake+3.5 to wake+5) - Administrative tasks and planning
            let secondaryWork = SuggestedFocusBlock(
                id: UUID(),
                title: "Administrative & Planning",
                startTime: secondaryWorkStart,
                duration: AppConstants.Duration.hours(1.5),
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 3) % 24, energyProfileManager: energyProfileManager),
                reason: "Administrative tasks, meetings & project management - \(dayName)",
                status: statusFor(start: secondaryWorkStart, duration: AppConstants.Duration.hours(1.5)),
                activityType: .administrative
            )

            // NSDR & Recovery (wake+6 to wake+7) - Non-Sleep Deep Rest
            let nsdrBlock = SuggestedFocusBlock(
                id: UUID(),
                title: hasSleepDebt ? "Priority Recovery Session" : "NSDR & Recovery",
                startTime: nsdrStart,
                duration: AppConstants.Duration.oneHour,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 6) % 24, energyProfileManager: energyProfileManager),
                reason: hasSleepDebt ? 
                    "Essential recovery due to sleep debt (\(String(format: "%.1f", sleepDebtHours))h deficit) - \(dayName)" :
                    "10-20 min Non-Sleep Deep Rest during natural dip - \(dayName)",
                status: statusFor(start: nsdrStart, duration: AppConstants.Duration.oneHour),
                activityType: .recovery
            )

            // Light Tasks (wake+7 to wake+8) - Email and communication
            let lightTasks = SuggestedFocusBlock(
                id: UUID(),
                title: "Light Tasks & Email",
                startTime: lightTasksStart,
                duration: AppConstants.Duration.oneHour,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 7) % 24, energyProfileManager: energyProfileManager),
                reason: "Email, communication & pre-exercise preparation - \(dayName)",
                status: statusFor(start: lightTasksStart, duration: AppConstants.Duration.oneHour),
                activityType: .administrative
            )

            // Exercise Peak (wake+8 to wake+10) - Most intense physical activity
            let exerciseBlock = SuggestedFocusBlock(
                id: UUID(),
                title: hasSleepDebt ? "Light Movement & Recovery" : "Exercise Peak",
                startTime: exerciseStart,
                duration: hasSleepDebt ? AppConstants.Duration.oneHour : AppConstants.Duration.twoHours,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 8) % 24, energyProfileManager: energyProfileManager),
                reason: hasSleepDebt ? 
                    "Light movement due to sleep debt (\(String(format: "%.1f", sleepDebtHours))h deficit) - \(dayName)" :
                    "Most intense physical activity - peak coordination & power - \(dayName)",
                status: statusFor(start: exerciseStart, duration: hasSleepDebt ? AppConstants.Duration.oneHour : AppConstants.Duration.twoHours),
                activityType: .physical
            )

            // Learning & Skills (wake+10 to wake+11.5) - Skill practice and study
            let learningBlock = SuggestedFocusBlock(
                id: UUID(),
                title: "Learning & Skills",
                startTime: learningStart,
                duration: AppConstants.Duration.hours(1.5),
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 10) % 24, energyProfileManager: energyProfileManager),
                reason: "Skill practice, study & knowledge consolidation - \(dayName)",
                status: statusFor(start: learningStart, duration: AppConstants.Duration.hours(1.5)),
                activityType: .learning
            )

            // Add additional recovery suggestion when sleep debt is high
            var allSuggestions = [deepWork, secondaryWork, nsdrBlock, lightTasks, exerciseBlock, learningBlock]
            
            if hasSleepDebt && dayIndex == 0 { // Only add extra recovery for today
                // Additional recovery session: 4-5 hours after wake (mid-morning recovery)
                let additionalRecoveryStart = calendar.date(bySettingHour: (wakeHour + 4) % 24, minute: wakeMinute, second: 0, of: day) ?? day
                
                let additionalRecovery = SuggestedFocusBlock(
                    id: UUID(),
                    title: "Extra Recovery Session",
                    startTime: additionalRecoveryStart,
                    duration: AppConstants.Duration.oneHour,
                    tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour((wakeHour + 4) % 24, energyProfileManager: energyProfileManager),
                    reason: "Additional recovery due to sleep debt (\(String(format: "%.1f", sleepDebtHours))h deficit) - \(dayName)",
                    status: statusFor(start: additionalRecoveryStart, duration: AppConstants.Duration.oneHour),
                    activityType: .recovery
                )
                
                allSuggestions.append(additionalRecovery)
            }
            
            suggestions.append(contentsOf: allSuggestions)
            
            // Generate additional suggestions for personal energy peaks not covered by preset suggestions
            let presetHours = Set([(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 6) % 24, (wakeHour + 7) % 24, (wakeHour + 8) % 24, (wakeHour + 10) % 24])
            let personalEnergyPeaks = UserPreferencesManager.shared.personalEnergyPeaks
            
            // Find personal energy peak hours that aren't covered by preset suggestions
            let uncoveredPeakHours = personalEnergyPeaks.filter { !presetHours.contains($0) }
            
            // Generate alternative suggestions for uncovered peak hours
            for peakHour in uncoveredPeakHours {
                // Skip if this hour is in the past for today
                if dayIndex == 0 {
                    let peakTime = calendar.date(bySettingHour: peakHour, minute: wakeMinute, second: 0, of: day) ?? day
                    if peakTime < currentTime { continue }
                }
                
                // Determine the best focus block type for this peak hour
                let focusBlockType = getBestFocusBlockTypeForPeakHour(peakHour, wakeHour: wakeHour)
                let activityType = ActivityTypeMapper.activityType(for: focusBlockType)
                let startTime = calendar.date(bySettingHour: peakHour, minute: wakeMinute, second: 0, of: day) ?? day
                
                let alternativeSuggestion = SuggestedFocusBlock(
                    id: UUID(),
                    title: getActivityTitle(for: focusBlockType),
                    startTime: startTime,
                    duration: getActivityDuration(for: focusBlockType),
                    tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour(peakHour, energyProfileManager: energyProfileManager),
                    reason: "Alternative \(getActivityTitle(for: focusBlockType)) during your personal energy peak - \(dayName)",
                    status: statusFor(start: startTime, duration: getActivityDuration(for: focusBlockType)),
                    activityType: activityType
                )
                
                suggestions.append(alternativeSuggestion)
            }
        }

        return suggestions
    }

    // MARK: - Conflict Detection

    /// Detects schedule conflicts including time overlaps and energy mismatches
    /// FIXED: Now properly passes focusBlockManager parameter for wake-relative energy calculations
    static func detectScheduleConflicts(
        currentTime: Date,
        scheduleItems: [ScheduleItem],
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        energyDisplayMode: Bool,
        dismissedConflicts: Set<UUID>,
        getActivityTypeFromTitle: (String) -> ActivityType
    ) -> [ScheduleConflict] {
        var conflicts: [ScheduleConflict] = []
        let calendar = Calendar.current

        func isOverlapping(_ aStart: Date, _ aEnd: Date, _ bStart: Date, _ bEnd: Date) -> Bool {
            return max(aStart, bStart) < min(aEnd, bEnd)
        }

        // Check for time overlaps
        for i in 0..<scheduleItems.count {
            for j in (i+1)..<scheduleItems.count {
                let item1 = scheduleItems[i]
                let item2 = scheduleItems[j]

                if isOverlapping(item1.startTime, item1.endTime, item2.startTime, item2.endTime) {
                    // Create stable UUID based on the two overlapping items
                    let overlapContent = "\(item1.title)_\(item2.title)_\(DateFormatterCache.shortTime.string(from: item1.startTime))_overlap"
                    let overlapHash = overlapContent.hashValue
                    let overlapUuidString = String(format: "%08X-%04X-%04X-%04X-%012X",
                                                 overlapHash & 0xFFFFFFFF,
                                                 (overlapHash >> 32) & 0xFFFF,
                                                 (overlapHash >> 48) & 0xFFFF,
                                                 (overlapHash >> 64) & 0xFFFF,
                                                 overlapHash & 0xFFFFFFFFFFFF)
                    let stableId = UUID(uuidString: overlapUuidString) ?? UUID()

                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .timeOverlap,
                        severity: .high,
                        items: [item1, item2],
                        suggestion: "You have overlapping events at \(DateFormatterCache.shortTime.string(from: item1.startTime))",
                        actions: [
                            ConflictAction(
                                id: UUID(),
                                title: "Reschedule",
                                type: .reschedule(item: item2),
                                impact: 80
                            ),
                            ConflictAction(
                                id: UUID(),
                                title: "Keep Both",
                                type: .ignore,
                                impact: -20
                            )
                        ]
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // Check energy mismatches ONLY for scheduled user focus blocks (not suggestions)
        let userFocusBlocks = scheduleItems.filter { $0.type == .focusBlock }
        for item in userFocusBlocks {
            let hour = calendar.component(.hour, from: item.startTime)
            let activityType = getActivityTypeFromTitle(item.title)

            // FIXED: Now properly passes energyProfileManager parameter for wake-relative calculations
            let focusBlockType = ActivityTypeMapper.focusType(for: activityType)
            let currentEnergyScore = energyDisplayMode ?
                EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil).getUserActivityEnergyScore(for: focusBlockType, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(
                    SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
                )

            // Calculate match score using the same method as UI
            let matchScore = SmartRecommendationEngine.calculateActivityMatch(
                energyScore: currentEnergyScore,
                activityType: activityType
            )

            // Use 50% threshold for optimization triggers (same as UI logic)
            if matchScore <= 50 {
                let severity: ConflictSeverity = matchScore <= 30 ? .high : .medium

                // Only show medium/high severity mismatches to reduce noise
                if severity != .low {
                    // Create stable UUID based on conflict content
                    let conflictContent = "\(item.title)_\(hour)_energyMismatch_\(calendar.startOfDay(for: item.startTime).timeIntervalSince1970)"
                    let conflictHash = conflictContent.hashValue
                    let conflictUuidString = String(format: "%08X-%04X-%04X-%04X-%012X",
                                                   conflictHash & 0xFFFFFFFF,
                                                   (conflictHash >> 32) & 0xFFFF,
                                                   (conflictHash >> 48) & 0xFFFF,
                                                   (conflictHash >> 64) & 0xFFFF,
                                                   conflictHash & 0xFFFFFFFFFFFF)
                    let stableId = UUID(uuidString: conflictUuidString) ?? UUID()

                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .energyMismatch,
                        severity: severity,
                        items: [item],
                        suggestion: "Low energy match (\(Int(matchScore))%) for \(item.title) at \(hour):00",
                        actions: [] // Actions would be populated by calling code with full context
                    )
                    conflicts.append(conflict)
                }
            }
        }

        // Filter out dismissed conflicts
        let filteredConflicts = conflicts.filter { !dismissedConflicts.contains($0.id) }

        // Limit total conflicts to top 3 most important
        let sortedConflicts = filteredConflicts.sorted { (a, b) in
            if a.severity != b.severity {
                let severityOrder: [ConflictSeverity] = [.high, .medium, .low]
                let aIndex = severityOrder.firstIndex(of: a.severity) ?? severityOrder.count
                let bIndex = severityOrder.firstIndex(of: b.severity) ?? severityOrder.count
                return aIndex < bIndex
            }
            return a.type == .timeOverlap // Prioritize overlaps
        }

        return Array(sortedConflicts.prefix(3))
    }

    // MARK: - Helper Functions
    
    /// Determine the best focus block type for a given peak hour
    private static func getBestFocusBlockTypeForPeakHour(_ peakHour: Int, wakeHour: Int) -> FocusBlockType {
        let hoursSinceWake = (peakHour - wakeHour + 24) % 24
        
        // Early morning (0-3 hours after wake): Light tasks and planning
        if hoursSinceWake <= 3 {
            return .admin
        }
        // Morning peak (3-6 hours after wake): Deep work and creative tasks
        else if hoursSinceWake <= 6 {
            return .deepWork
        }
        // Midday (6-9 hours after wake): Meetings and collaboration
        else if hoursSinceWake <= 9 {
            return .meeting
        }
        // Afternoon (9-12 hours after wake): Physical activity and learning
        else if hoursSinceWake <= 12 {
            return .exercise
        }
        // Evening (12+ hours after wake): Light tasks and reflection
        else {
            return .admin
        }
    }
    
    /// Get activity title for display using FocusBlockType
    private static func getActivityTitle(for focusBlockType: FocusBlockType) -> String {
        switch focusBlockType {
        case .deepWork: return "Deep Work"
        case .creative: return "Creative Work"
        case .learning: return "Learning & Skills"
        case .meeting: return "Meetings"
        case .admin: return "Administrative Tasks"
        case .exercise: return "Exercise"
        case .recovery: return "Recovery"
        }
    }
    
    /// Get appropriate duration for focus block type
    private static func getActivityDuration(for focusBlockType: FocusBlockType) -> TimeInterval {
        switch focusBlockType {
        case .deepWork: return AppConstants.Duration.hours(1.5)
        case .creative: return AppConstants.Duration.hours(1.5)
        case .learning: return AppConstants.Duration.hours(1.5)
        case .meeting: return AppConstants.Duration.oneHour
        case .admin: return AppConstants.Duration.oneHour
        case .exercise: return AppConstants.Duration.twoHours
        case .recovery: return AppConstants.Duration.oneHour
        }
    }

    /// Filter suggestions to only show available/schedulable ones for a specific day
    static func getAvailableSuggestions(
        allSuggestions: [SuggestedFocusBlock],
        for day: Int = 0,
        currentTime: Date
    ) -> [SuggestedFocusBlock] {
        let calendar = Calendar.current
        let targetDate = day == 0 ? currentTime : calendar.date(byAdding: .day, value: 1, to: currentTime) ?? currentTime

        return allSuggestions.filter { suggestion in
            // Filter by selected day
            guard calendar.isDate(suggestion.startTime, inSameDayAs: targetDate) else { return false }

            // Filter out finished unscheduled suggestions
            guard suggestion.status != .finishedUnscheduled else { return false }

            // Filter out past suggestions (already ended) - only for today
            if day == 0 {
                let endTime = suggestion.startTime.addingTimeInterval(suggestion.duration)
                guard endTime > currentTime else { return false }
            }

            // Filter out suggestions that are already exactly scheduled
            guard suggestion.status != .scheduled else { return false }

            // Filter out suggestions that are not available due to conflicts
            guard suggestion.status != .notAvailable else { return false }

            return true
        }
    }

    /// Get the best suggestion to show now (soonest with highest energy compatibility)
    static func getBestNowSuggestion(
        availableSuggestions: [SuggestedFocusBlock],
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager
    ) -> SuggestedFocusBlock? {
        let now = currentTime
        let candidates = availableSuggestions

        // Choose the suggestion starting soonest after now, preferring higher energy compatibility
        return candidates
            .filter { $0.startTime >= now }
            .sorted { a, b in
                let aDelta = a.startTime.timeIntervalSince(now)
                let bDelta = b.startTime.timeIntervalSince(now)
                if abs(aDelta - bDelta) < 1800 { // within 30min, prefer higher performance
                    let aScore = estimateSuggestionPerformance(a, energyProfileManager: energyProfileManager)
                    let bScore = estimateSuggestionPerformance(b, energyProfileManager: energyProfileManager)
                    return aScore > bScore
                }
                return aDelta < bDelta
            }
            .first
    }

    /// Estimate performance score for a suggestion based on energy match
    private static func estimateSuggestionPerformance(
        _ suggestion: SuggestedFocusBlock,
        energyProfileManager: EnergyDataManager
    ) -> Double {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: suggestion.startTime)
        let focusType = ActivityTypeMapper.focusType(for: suggestion.activityType)
        let energyScore = EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyProfileManager, healthKitManager: nil).getUserActivityEnergyScore(for: focusType, hour: hour)
        let matchScore = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: energyScore,
            activityType: suggestion.activityType
        )
        return matchScore
    }
}

// MARK: - DateFormatter Extension (DEPRECATED - Use DateFormatterCache instead)
