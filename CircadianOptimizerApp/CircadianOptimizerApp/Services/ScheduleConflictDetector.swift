import SwiftUI
import Foundation

/// Detects and manages schedule conflicts including time overlaps and energy mismatches
/// Extracted from ScheduleView for better separation of concerns
struct ScheduleConflictDetector {
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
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
                focusBlockManager.getUserActivityEnergyScore(for: focusBlockType, hour: hour) :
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

        // One-time caffeine timing notification (limit to once per session)
        let todayKey = "caffeineWarningShown_\(Calendar.current.dateInterval(of: .day, for: currentTime)?.start.timeIntervalSince1970 ?? 0)"
        if !UserDefaults.standard.bool(forKey: todayKey) {
            if let caffeineWarning = getCaffeineTimingWarning() {
                // Create stable UUID for caffeine warning (same every day)
                let caffeineContent = "caffeine_warning_\(Calendar.current.startOfDay(for: currentTime).timeIntervalSince1970)"
                let caffeineHash = caffeineContent.hashValue
                let caffeineUuidString = String(format: "%08X-%04X-%04X-%04X-%012X",
                                               caffeineHash & 0xFFFFFFFF,
                                               (caffeineHash >> 32) & 0xFFFF,
                                               (caffeineHash >> 48) & 0xFFFF,
                                               (caffeineHash >> 64) & 0xFFFF,
                                               caffeineHash & 0xFFFFFFFFFFFF)
                let stableId = UUID(uuidString: caffeineUuidString) ?? UUID()

                let conflict = ScheduleConflict(
                    id: stableId,
                    type: .energyMismatch,
                    severity: .low,
                    items: [],
                    suggestion: caffeineWarning,
                    actions: [
                        ConflictAction(
                            id: UUID(),
                            title: "Got it",
                            type: .ignore,
                            impact: 0
                        )
                    ]
                )
                conflicts.append(conflict)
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
        let optimalTimes = EnergyManager.getOptimalTimeForActivity(activityType)
        let calendar = Calendar.current
        let hoursAfterWake = TimeHelpers.hoursAfterWake(at: item.startTime)

        // Filter out past times - only suggest future times
        let currentHour = Calendar.current.component(.hour, from: Date())

        // For late hours (11+ hours after wake), suggest moving to tomorrow instead
        let isLateHour = hoursAfterWake >= AppConstants.RelativeTime.lateHourThreshold

        if isLateHour {
            // Suggest tomorrow's optimal times (no need to filter - tomorrow is always future)
            for optimalHour in optimalTimes.prefix(2) {
                actions.append(ConflictAction(
                    id: UUID(),
                    title: "Move to Tomorrow \(String(format: "%02d:00", optimalHour))",
                    type: .reschedule(item: item),
                    impact: 70
                ))
            }
        } else {
            // For recovery activities, prioritize energy compatibility over schedule availability
            if activityType == .recovery {
                // Always suggest the optimal energy times for recovery, even if they have conflicts
                for optimalHour in optimalTimes.prefix(2) {
                    let hasConflict = checkTimeConflict(hour: optimalHour, item: item, allItems: allItems, calendar: calendar)
                    let energyImpact = calculateEnergyImpact(from: item.startTime, to: optimalHour, activityType: activityType)
                    let conflictIndicator = hasConflict ? " (has conflict)" : ""

                    actions.append(ConflictAction(
                        id: UUID(),
                        title: "Move to \(String(format: "%02d:00", optimalHour))\(conflictIndicator)",
                        type: .reschedule(item: item),
                        impact: energyImpact
                    ))
                }
            } else {
                // For other activities, use the original conflict-aware logic
                let availableTimes = optimalTimes.filter { hour in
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
            focusBlockManager.getUserEnergyScore(for: currentHour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour))

        let currentCompatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: currentEnergyScore, activityType: activityType)

        // Get target energy compatibility
        let targetEnergyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: targetHour) :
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

    private func getCaffeineTimingWarning() -> String? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime

        // Calculate optimal caffeine time: 1.5 hours after wake
        let optimalCaffeineTime = calendar.date(byAdding: .hour, value: 1, to: wakeTime) ?? wakeTime
        let optimalCaffeineHour = calendar.component(.hour, from: optimalCaffeineTime)
        let optimalCaffeineMinute = calendar.component(.minute, from: optimalCaffeineTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let optimalCaffeineTotalMinutes = optimalCaffeineHour * 60 + optimalCaffeineMinute

        // Check if we're before optimal caffeine time
        if currentTotalMinutes < optimalCaffeineTotalMinutes {
            if let optimalTime = calendar.date(bySettingHour: optimalCaffeineHour, minute: optimalCaffeineMinute, second: 0, of: currentTime) {
                return "☕ Wait until \(DateFormatterCache.hourMinute.string(from: optimalTime)) for optimal caffeine timing"
            }
        }

        // Check if we're too close to sleep (6+ hours before sleep)
        let sleepHour = calendar.component(.hour, from: sleepTime)
        let sleepMinute = calendar.component(.minute, from: sleepTime)
        let sleepTotalMinutes = sleepHour * 60 + sleepMinute
        let cutoffTime = sleepTotalMinutes - (6 * 60) // 6 hours before sleep

        if currentTotalMinutes >= cutoffTime {
            return "⚠️ Avoid caffeine this late to protect sleep quality"
        }

        return nil
    }
}
