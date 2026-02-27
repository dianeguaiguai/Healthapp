import SwiftUI
import Foundation

/// Detects and manages schedule conflicts including time overlaps and energy mismatches
/// Extracted from ScheduleView for better separation of concerns
struct ScheduleConflictDetector {
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool
    let currentTime: Date

    /// Detect all schedule conflicts including overlaps and energy mismatches
    func detectScheduleConflicts(
        todaysItems: [ScheduleItem],
        dismissedConflicts: Set<UUID>
    ) -> [ScheduleConflict] {
        var conflicts: [ScheduleConflict] = []

        // Check for time overlaps
        for i in 0..<todaysItems.count {
            for j in (i+1)..<todaysItems.count {
                let item1 = todaysItems[i]
                let item2 = todaysItems[j]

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
        // Filter out past blocks - no optimizations for completed blocks
        let userFocusBlocks = todaysItems.filter { $0.type == .focusBlock && $0.endTime > currentTime }
        for item in userFocusBlocks {
            let hour = Calendar.current.component(.hour, from: item.startTime)
            let activityType = getActivityTypeFromTitle(item.title)

            // Use the same energy calculation as UI display for consistency
            let focusBlockType = ActivityTypeMapper.focusType(for: activityType)
            let currentEnergyScore = energyDisplayMode ?
                energyScoringEngine.getUserActivityEnergyScore(for: focusBlockType, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            // Calculate match score using the same method as UI
            let matchScore = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)

            // Use 50% threshold for optimization triggers (same as UI logic)
            if matchScore <= 50 {
                let severity: ConflictSeverity = matchScore <= 30 ? .high : .medium

                // Only show medium/high severity mismatches to reduce noise
                if severity != .low {
                    // Create stable UUID based on conflict content
                    let stableId = createStableConflictId(for: item, type: .energyMismatch)

                    let conflict = ScheduleConflict(
                        id: stableId,
                        type: .energyMismatch,
                        severity: severity,
                        items: [item],
                        suggestion: getSpecificEnergyMismatchSuggestion(for: item, activityType: activityType, currentTime: hour, allItems: todaysItems),
                        actions: getAvailableTimeActions(for: item, activityType: activityType, allItems: todaysItems)
                    )
                    conflicts.append(conflict)
                }
            }
        }


        // Filter out dismissed conflicts
        let filteredConflicts = conflicts.filter { !dismissedConflicts.contains($0.id) }
        if conflicts.count != filteredConflicts.count {
            AppLogger.debug("Filtered out \(conflicts.count - filteredConflicts.count) dismissed conflicts", category: .schedule)
            for conflict in conflicts {
                if dismissedConflicts.contains(conflict.id) {
                    AppLogger.debug("Dismissed conflict: \(conflict.id) - \(conflict.suggestion)", category: .schedule)
                }
            }
        }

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

    private func createStableConflictId(for item: ScheduleItem, type: ConflictType) -> UUID {
        // Create a stable UUID based on the conflict content
        let content = "\(item.title)_\(DateFormatterCache.shortTime.string(from: item.startTime))_\(type)"
        let hash = content.hashValue
        let uuidString = String(format: "%08X-%04X-%04X-%04X-%012X",
                               hash & 0xFFFFFFFF,
                               (hash >> 32) & 0xFFFF,
                               (hash >> 48) & 0xFFFF,
                               (hash >> 64) & 0xFFFF,
                               hash & 0xFFFFFFFFFFFF)
        return UUID(uuidString: uuidString) ?? UUID()
    }

    private func getSpecificEnergyMismatchSuggestion(for item: ScheduleItem, activityType: ActivityType, currentTime: Int, allItems: [ScheduleItem]) -> String {
        let itemTime = DateFormatterCache.shortTime.string(from: item.startTime)
        let hoursAfterWake = TimeHelpers.hoursAfterWake(at: item.startTime)
        let isLateHour = hoursAfterWake >= AppConstants.RelativeTime.lateHourThreshold
        let whenSuffix = isLateHour ? " to tomorrow" : ""

        switch activityType {
        case .deepWork:
            return "🧠 Deep Work at \(itemTime) is during low energy time. Move\(whenSuffix) to peak energy hours for maximum cognitive performance."
        case .physical:
            return "💪 Physical training at \(itemTime) is during suboptimal energy time. Move\(whenSuffix) to afternoon energy peak for better performance."
        case .learning:
            return "📚 Learning at \(itemTime) doesn't align with memory enhancement windows. Consider moving\(whenSuffix) for better retention."
        default:
            return "⚡ Activity at \(itemTime) could be optimized by moving\(whenSuffix) to a better energy window."
        }
    }

    private func getAvailableTimeActions(for item: ScheduleItem, activityType: ActivityType, allItems: [ScheduleItem]) -> [ConflictAction] {
        var actions: [ConflictAction] = []
        let optimalTimes = EnergyScoringEngine.getOptimalTimeForActivity(activityType)
        let calendar = Calendar.current
        let hoursAfterWake = TimeHelpers.hoursAfterWake(at: item.startTime)

        // Filter out past times - only suggest future times
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let itemDate = calendar.startOfDay(for: item.startTime)

        // Check if optimal times are still available today (same calendar day as the block)
        // First, try to find optimal times on the same day as the block
        let availableTodayTimes = optimalTimes.filter { optimalHour in
            // Check if this optimal hour is still on the same calendar day
            guard let proposedTime = calendar.date(bySettingHour: optimalHour, minute: 0, second: 0, of: item.startTime) else { return false }
            let proposedDate = calendar.startOfDay(for: proposedTime)
            
            // Must be same calendar day and not in the past
            let isSameDay = calendar.isDate(proposedDate, inSameDayAs: itemDate)
            let isNotPast = proposedTime > currentTime
            
            if !isSameDay || !isNotPast {
                return false
            }
            
            // Check for conflicts
            let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))
            for otherItem in allItems {
                if otherItem.id != item.id {
                    if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                        return false
                    }
                }
            }
            return true
        }

        // If we have optimal times available today, suggest those
        if !availableTodayTimes.isEmpty {
            for optimalHour in availableTodayTimes.prefix(2) {
                let energyImpact = calculateEnergyImpact(from: item.startTime, to: optimalHour, activityType: activityType)
                actions.append(ConflictAction(
                    id: UUID(),
                    title: "Move to \(String(format: "%02d:00", optimalHour))",
                    type: .reschedule(item: item),
                    impact: energyImpact
                ))
            }
        } else {
            // No optimal times available today, check if we should suggest tomorrow
            // Only suggest tomorrow if it's actually late in the day (11+ hours after wake)
            let isLateHour = hoursAfterWake >= AppConstants.RelativeTime.lateHourThreshold
            
            if isLateHour {
                // Suggest tomorrow's optimal times (filter to ensure no conflicts with tomorrow's schedule)
                let tomorrowDate = calendar.date(byAdding: .day, value: 1, to: item.startTime) ?? item.startTime

                for optimalHour in optimalTimes.prefix(2) {
                    // Check for conflicts with tomorrow's items (if any exist in the schedule)
                    guard let tomorrowProposedTime = calendar.date(bySettingHour: optimalHour, minute: 0, second: 0, of: tomorrowDate) else { continue }
                    let tomorrowProposedEndTime = tomorrowProposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

                    // Check for conflicts with other items scheduled for tomorrow
                    let hasConflictTomorrow = allItems.contains { otherItem in
                        guard otherItem.id != item.id else { return false }
                        guard calendar.isDate(otherItem.startTime, inSameDayAs: tomorrowDate) else { return false }
                        return isOverlapping(tomorrowProposedTime, tomorrowProposedEndTime, otherItem.startTime, otherItem.endTime)
                    }

                    if !hasConflictTomorrow {
                        actions.append(ConflictAction(
                            id: UUID(),
                            title: "Move to Tomorrow \(String(format: "%02d:00", optimalHour))",
                            type: .reschedule(item: item),
                            impact: 70
                        ))
                    }
                }
            } else {
                // For recovery activities, still filter out past times and conflicts
                if activityType == .recovery {
                    // Filter optimal times for recovery activities (remove past times and conflicts)
                    let availableRecoveryTimes = optimalTimes.filter { hour in
                        // Skip past times
                        guard hour > currentHour else { return false }

                        // Skip times with conflicts
                        return !checkTimeConflict(hour: hour, item: item, allItems: allItems, calendar: calendar)
                    }

                    for optimalHour in availableRecoveryTimes.prefix(2) {
                        let energyImpact = calculateEnergyImpact(from: item.startTime, to: optimalHour, activityType: activityType)

                        actions.append(ConflictAction(
                            id: UUID(),
                            title: "Move to \(String(format: "%02d:00", optimalHour))",
                            type: .reschedule(item: item),
                            impact: energyImpact
                        ))
                    }
                } else {
                    // For other activities, filter out past times and conflicts
                    let availableTimes = optimalTimes.filter { hour in
                        // Skip past times
                        guard hour > currentHour else { return false }

                        guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return false }
                        let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

                        // Check if this time conflicts with other items (excluding the current item)
                        for otherItem in allItems {
                            if otherItem.id != item.id {
                                if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                                    return false
                                }
                            }
                        }
                        return true
                    }

                    // Add specific time suggestions for available slots
                    for availableTime in availableTimes.prefix(2) {
                        let energyImpact = calculateEnergyImpact(from: item.startTime, to: availableTime, activityType: activityType)
                        actions.append(ConflictAction(
                            id: UUID(),
                            title: "Move to \(String(format: "%02d:00", availableTime))",
                            type: .reschedule(item: item),
                            impact: energyImpact
                        ))
                    }

                    // If no optimal times are available today, suggest some future hours
                    if availableTimes.isEmpty {
                        // Find the next few available hours after current time
                        let futureHours = Array(currentHour + 1...23).filter { hour in
                            guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return false }
                            let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

                            // Check for conflicts
                            for otherItem in allItems {
                                if otherItem.id != item.id {
                                    if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                                        return false
                                    }
                                }
                            }
                            return true
                        }

                        // Add first 2 available future hours
                        for futureHour in futureHours.prefix(2) {
                            let energyImpact = calculateEnergyImpact(from: item.startTime, to: futureHour, activityType: activityType)
                            actions.append(ConflictAction(
                                id: UUID(),
                                title: "Move to \(String(format: "%02d:00", futureHour))",
                                type: .reschedule(item: item),
                                impact: energyImpact
                            ))
                        }
                    }
                }
            }
        }

        // Add keep current option
        actions.append(ConflictAction(
            id: UUID(),
            title: "Keep Current Time",
            type: .ignore,
            impact: 0
        ))

        return actions
    }

    /// Calculate the energy impact of moving an activity from one time to another
    private func calculateEnergyImpact(from currentTime: Date, to targetHour: Int, activityType: ActivityType) -> Double {
        let currentHour = Calendar.current.component(.hour, from: currentTime)

        // Get current energy compatibility
        let currentEnergyScore = energyDisplayMode ?
            energyScoringEngine.getUserEnergyScore(at: currentTime) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour))

        let currentCompatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)

        // Get target energy compatibility
        let targetEnergyScore = energyDisplayMode ?
            energyScoringEngine.getUserEnergyScore(for: targetHour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: targetHour))

        let targetCompatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: targetEnergyScore, activityType: activityType)

        // Calculate improvement (target - current)
        let improvement = targetCompatibility - currentCompatibility

        // Convert to impact score (0-100 scale)
        // Positive improvement = higher impact score
        // Negative improvement = lower impact score
        let baseImpact = 50.0 // Neutral impact
        let impactAdjustment = improvement * 2.0 // Scale improvement to impact
        let finalImpact = max(0.0, min(100.0, baseImpact + impactAdjustment))

        return finalImpact
    }

    // Helper function to check if a specific hour has conflicts
    private func checkTimeConflict(hour: Int, item: ScheduleItem, allItems: [ScheduleItem], calendar: Calendar) -> Bool {
        guard let proposedTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: item.startTime) else { return true }
        let proposedEndTime = proposedTime.addingTimeInterval(item.endTime.timeIntervalSince(item.startTime))

        // Check if this time conflicts with other items (excluding the current item)
        for otherItem in allItems {
            if otherItem.id != item.id {
                if isOverlapping(proposedTime, proposedEndTime, otherItem.startTime, otherItem.endTime) {
                    return true
                }
            }
        }
        return false
    }

    private func getActivityTypeFromTitle(_ title: String) -> ActivityType {
        let titleLower = title.lowercased()

        if titleLower.contains("deep work") || titleLower.contains("creative") || titleLower.contains("focus") {
            return .deepWork
        } else if titleLower.contains("exercise") || titleLower.contains("workout") || titleLower.contains("physical") {
            return .physical
        } else if titleLower.contains("learn") || titleLower.contains("study") || titleLower.contains("skill") {
            return .learning
        } else if titleLower.contains("meeting") || titleLower.contains("social") || titleLower.contains("family") {
            return .social
        } else if titleLower.contains("admin") || titleLower.contains("planning") || titleLower.contains("email") {
            return .administrative
        } else if titleLower.contains("meal") || titleLower.contains("breakfast") || titleLower.contains("lunch") || titleLower.contains("dinner") {
            return .recovery
        } else if titleLower.contains("rest") || titleLower.contains("recover") || titleLower.contains("meditation") {
            return .recovery
        } else {
            return .administrative // Default fallback
        }
    }

    private func isOverlapping(_ start1: Date, _ end1: Date, _ start2: Date, _ end2: Date) -> Bool {
        return max(start1, start2) < min(end1, end2)
    }

}
