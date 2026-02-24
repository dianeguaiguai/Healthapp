import SwiftUI
import Foundation

// MARK: - Recovery Intelligence Service
//
// Centralized service for intelligent recovery suggestions based on:
// - Focus session patterns (consecutive intensive work)
// - Post-exercise recovery needs
// - Pre-sleep wind-down timing
// - Cumulative energy expenditure patterns

struct RecoveryIntelligenceService {
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let recoveryTrackingService: RecoveryTrackingService?
    let currentTime: Date

    // Performance optimization: Cache expensive recovery analysis
    private static var cachedSuggestions: [RecoveryTrigger] = []
    private static var cacheTimestamp: Date = Date.distantPast
    private static let cacheValidityDuration: TimeInterval = 300 // 5 minutes

    init(
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        recoveryTrackingService: RecoveryTrackingService? = nil,
        currentTime: Date = Date()
    ) {
        self.focusBlockManager = focusBlockManager
        self.energyProfileManager = energyProfileManager
        self.recoveryTrackingService = recoveryTrackingService
        self.currentTime = currentTime
    }

    // MARK: - Main Recovery Detection

    /// Analyzes current context and returns recovery suggestions if appropriate
    func getRecoverySuggestions() -> [RecoveryTrigger] {
        // Performance optimization: Return cached results if still valid
        let cacheAge = currentTime.timeIntervalSince(Self.cacheTimestamp)
        if cacheAge < Self.cacheValidityDuration && !Self.cachedSuggestions.isEmpty {
            AppLogger.info("[PERFORMANCE] Using cached recovery suggestions (age: \(Int(cacheAge))s)", category: .recovery)
            return Self.cachedSuggestions
        }

        AppLogger.info("[PERFORMANCE] Generating new recovery suggestions (cache expired)", category: .recovery)
        let startTime = Date()

        var triggers: [RecoveryTrigger] = []

        // 1. Check for consecutive intensive work patterns
        if let focusPatternTrigger = checkFocusSessionPatterns() {
            if shouldShowTrigger(focusPatternTrigger) {
                triggers.append(focusPatternTrigger)
            }
        }

        // 2. Check for post-exercise recovery needs
        if let exerciseTrigger = checkPostExerciseRecovery() {
            if shouldShowTrigger(exerciseTrigger) {
                triggers.append(exerciseTrigger)
            }
        }

        // 3. Check for pre-sleep wind-down timing
        if let sleepTrigger = checkPreSleepWindDown() {
            if shouldShowTrigger(sleepTrigger) {
                triggers.append(sleepTrigger)
            }
        }

        // 4. Check for energy-based recovery needs
        if let energyTrigger = checkEnergyBasedRecovery() {
            if shouldShowTrigger(energyTrigger) {
                triggers.append(energyTrigger)
            }
        }

        // 5. Apply adaptive learning to personalize suggestions
        let personalizedTriggers = applyPersonalization(to: triggers)

        // Sort by priority (higher priority first)
        let sortedTriggers = personalizedTriggers.sorted { $0.priority > $1.priority }

        // Update cache
        Self.cachedSuggestions = sortedTriggers
        Self.cacheTimestamp = currentTime

        let processingTime = Date().timeIntervalSince(startTime)
        AppLogger.info("[PERFORMANCE] Recovery analysis completed in \(Int(processingTime * 1000))ms", category: .recovery)

        // Record suggestions for learning (async to avoid view update conflicts)
        DispatchQueue.main.async {
            for trigger in sortedTriggers {
                self.recoveryTrackingService?.recordRecoverySuggestion(trigger)
            }
        }

        return sortedTriggers
    }

    /// Determines if a trigger should be shown based on user preferences and recent behavior
    private func shouldShowTrigger(_ trigger: RecoveryTrigger) -> Bool {
        guard let trackingService = recoveryTrackingService else {
            return true // Default to showing if no tracking available
        }

        // Check if this trigger type should be throttled
        if trackingService.shouldThrottleRecovery(for: trigger.type) {
            AppLogger.info("Throttling recovery suggestion for \(trigger.type.rawValue) due to recent dismissals", category: .recovery)
            return false
        }

        // Check user preference for this trigger type
        let preferences = trackingService.recoveryPreferences
        let userPreference = preferences.triggerPreferences[trigger.type] ?? 0.5

        // Show if user preference is above threshold (0.3)
        return userPreference > 0.3
    }

    /// Apply personalization based on user's historical data
    private func applyPersonalization(to triggers: [RecoveryTrigger]) -> [RecoveryTrigger] {
        guard let trackingService = recoveryTrackingService else {
            return triggers // Return unchanged if no tracking available
        }

        return triggers.map { trigger in
            let preferences = trackingService.recoveryPreferences

            // Adjust duration based on user's preferred durations
            let adjustedDuration: TimeInterval
            if let preferredDuration = preferences.preferredDurations[trigger.type] {
                adjustedDuration = TimeInterval(preferredDuration * 60) // Convert minutes to seconds
            } else {
                adjustedDuration = trigger.suggestedDuration
            }

            // Get user's preferred activities for this trigger type
            let preferredActivities = trackingService.getPreferredRecoveryActivities(for: trigger.type)
            let finalActivities = preferredActivities.isEmpty ? trigger.recoveryActivities : preferredActivities

            // Adjust priority based on user engagement with this trigger type
            let userPreference = preferences.triggerPreferences[trigger.type] ?? 0.5
            let adjustedPriority = Int(Double(trigger.priority) * (0.5 + userPreference))

            // Apply adaptive timing adjustments
            let adaptiveTiming = getAdaptiveTimingAdjustments(for: trigger.type, trackingService: trackingService)

            // Adjust timing if user has different patterns
            let finalTrigger = applyTimingAdjustments(
                trigger: trigger,
                adaptiveTiming: adaptiveTiming,
                adjustedDuration: adjustedDuration,
                adjustedPriority: adjustedPriority,
                finalActivities: finalActivities
            )

            return finalTrigger
        }
    }

    /// Get adaptive timing adjustments based on user patterns
    private func getAdaptiveTimingAdjustments(for triggerType: RecoveryTriggerType, trackingService: RecoveryTrackingService) -> AdaptiveTimingData {
        let completedSessions = trackingService.recoveryHistory.filter {
            $0.triggerType == triggerType &&
            $0.userResponse == .completed &&
            $0.effectivenessRating != nil
        }

        var optimalHours: [Int] = []
        var optimalDayOfWeek: [Int] = []
        var delayPreference: TimeInterval = 0

        if completedSessions.count >= 3 {
            // Analyze hour-of-day patterns
            let hourlyEffectiveness = Dictionary(grouping: completedSessions) { session in
                Calendar.current.component(.hour, from: session.actualStartTime ?? session.suggestedAt)
            }.mapValues { sessions in
                let ratings = sessions.compactMap { $0.effectivenessRating }
                return ratings.isEmpty ? 0.0 : Double(ratings.reduce(0, +)) / Double(ratings.count)
            }

            // Find hours with above-average effectiveness
            if !hourlyEffectiveness.isEmpty {
                let averageEffectiveness = hourlyEffectiveness.values.reduce(0, +) / Double(hourlyEffectiveness.count)
                optimalHours = hourlyEffectiveness.compactMap { hour, effectiveness in
                    effectiveness > averageEffectiveness ? hour : nil
                }.sorted()
            }

            // Analyze day-of-week patterns
            let weeklyEffectiveness = Dictionary(grouping: completedSessions) { session in
                Calendar.current.component(.weekday, from: session.actualStartTime ?? session.suggestedAt)
            }.mapValues { sessions in
                let ratings = sessions.compactMap { $0.effectivenessRating }
                return ratings.isEmpty ? 0.0 : Double(ratings.reduce(0, +)) / Double(ratings.count)
            }

            if !weeklyEffectiveness.isEmpty {
                let averageWeeklyEffectiveness = weeklyEffectiveness.values.reduce(0, +) / Double(weeklyEffectiveness.count)
                optimalDayOfWeek = weeklyEffectiveness.compactMap { day, effectiveness in
                    effectiveness > averageWeeklyEffectiveness ? day : nil
                }.sorted()
            }

            // Analyze user's delay patterns (when they actually start vs when suggested)
            let delays = completedSessions.compactMap { session -> TimeInterval? in
                guard let actualStart = session.actualStartTime else { return nil }
                return actualStart.timeIntervalSince(session.suggestedAt)
            }

            if !delays.isEmpty {
                delayPreference = delays.reduce(0, +) / Double(delays.count)
                // Cap delay preference to reasonable bounds (0-2 hours)
                delayPreference = max(0, min(2 * 3600, delayPreference))
            }
        }

        return AdaptiveTimingData(
            optimalHours: optimalHours,
            optimalDaysOfWeek: optimalDayOfWeek,
            averageDelayPreference: delayPreference,
            sampleSize: completedSessions.count
        )
    }

    /// Apply timing adjustments to the trigger
    private func applyTimingAdjustments(
        trigger: RecoveryTrigger,
        adaptiveTiming: AdaptiveTimingData,
        adjustedDuration: TimeInterval,
        adjustedPriority: Int,
        finalActivities: [RecoveryActivity]
    ) -> RecoveryTrigger {
        var finalPriority = adjustedPriority
        var adjustedMessage = trigger.message

        // Check if current time aligns with user's optimal patterns
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentWeekday = Calendar.current.component(.weekday, from: currentTime)

        if adaptiveTiming.sampleSize >= 3 {
            // Boost priority if it's an optimal time
            if adaptiveTiming.optimalHours.contains(currentHour) {
                finalPriority = min(100, finalPriority + 10)
                adjustedMessage += " (Great timing - you tend to recover well at this hour!)"
            }

            if adaptiveTiming.optimalDaysOfWeek.contains(currentWeekday) {
                finalPriority = min(100, finalPriority + 5)
            }

            // Lower priority if it's consistently not a good time for this user
            if !adaptiveTiming.optimalHours.isEmpty && !adaptiveTiming.optimalHours.contains(currentHour) {
                finalPriority = max(1, finalPriority - 5)
            }
        }

        // Create personalized trigger with timing adjustments
        return RecoveryTrigger(
            type: trigger.type,
            priority: finalPriority,
            title: trigger.title,
            message: adjustedMessage,
            suggestedDuration: adjustedDuration,
            contextLabel: trigger.contextLabel,
            reason: trigger.reason,
            detailedDescription: trigger.detailedDescription,
            recoveryActivities: finalActivities,
            metadata: trigger.metadata
        )
    }

    // MARK: - Focus Session Pattern Detection

    /// Detects when user has been doing intensive work for 90+ minutes
    private func checkFocusSessionPatterns() -> RecoveryTrigger? {
        let recentBlocks = focusBlockManager.getRecentFocusBlocks(since: currentTime.addingTimeInterval(-3 * 3600)) // Last 3 hours

        // Look for consecutive intensive work (deepWork, creative, learning)
        let intensiveTypes: Set<FocusBlockType> = [.deepWork, .creative, .learning]
        var consecutiveIntensiveTime: TimeInterval = 0
        var lastBlockEndTime = currentTime.addingTimeInterval(-3 * 3600)
        var consecutiveBlocks: [FocusBlock] = []

        for block in recentBlocks.sorted(by: { $0.startTime < $1.startTime }) {
            if intensiveTypes.contains(block.type) {
                // Check if this block is consecutive (starts within 15 minutes of last block ending)
                let gap = block.startTime.timeIntervalSince(lastBlockEndTime)

                if gap <= 15 * 60 { // 15 minutes gap tolerance
                    consecutiveIntensiveTime += block.actualDuration ?? block.duration
                    consecutiveBlocks.append(block)
                } else {
                    // Gap too large, reset consecutive tracking
                    consecutiveIntensiveTime = block.actualDuration ?? block.duration
                    consecutiveBlocks = [block]
                }

                lastBlockEndTime = block.actualEndTime
            } else {
                // Non-intensive block breaks the streak
                consecutiveIntensiveTime = 0
                consecutiveBlocks = []
            }
        }

        // Trigger recovery if 90+ minutes of consecutive intensive work
        if consecutiveIntensiveTime >= 90 * 60 && !consecutiveBlocks.isEmpty {
            let lastBlock = consecutiveBlocks.last!
            let timeSinceLastBlock = currentTime.timeIntervalSince(lastBlock.actualEndTime)

            // Only suggest if we're within 30 minutes of the last intensive block ending
            if timeSinceLastBlock <= 30 * 60 && timeSinceLastBlock >= 0 {
                let totalMinutes = Int(consecutiveIntensiveTime / 60)
                let blockTypes = Set(consecutiveBlocks.map { $0.type }).map { $0.rawValue }.joined(separator: ", ")

                let urgency: RecoveryUrgency = totalMinutes >= 180 ? .high :
                                               totalMinutes >= 120 ? .medium : .low

                let recoveryActivities = generateFocusRecoveryActivities(intensiveTime: consecutiveIntensiveTime)

                let metadata = RecoveryMetadata(
                    triggeredAt: currentTime,
                    sessionLength: consecutiveIntensiveTime,
                    sessionsCount: consecutiveBlocks.count,
                    energyLevel: nil, // TODO: Add energy estimation
                    lastRecoveryTime: getLastRecoveryTime(),
                    urgency: urgency
                )

                return RecoveryTrigger(
                    type: .consecutiveIntensiveWork,
                    priority: 85,
                    title: "Time to Recharge",
                    message: "You've completed \(totalMinutes) minutes of intensive \(blockTypes.lowercased()) work. Take \(Int(determineFocusRecoveryDuration(intensiveTime: consecutiveIntensiveTime)/60)) minutes to restore your energy.",
                    suggestedDuration: determineFocusRecoveryDuration(intensiveTime: consecutiveIntensiveTime),
                    contextLabel: "After intensive work session",
                    reason: "Consecutive \(totalMinutes)min of intensive work completed",
                    detailedDescription: "After \(consecutiveBlocks.count) consecutive sessions of \(blockTypes.lowercased()), your cognitive resources need restoration. Taking a break now will improve your next session's effectiveness.",
                    recoveryActivities: recoveryActivities,
                    metadata: metadata
                )
            }
        }

        return nil
    }

    /// Determines appropriate recovery duration based on intensive work time
    private func determineFocusRecoveryDuration(intensiveTime: TimeInterval) -> TimeInterval {
        let minutes = intensiveTime / 60
        switch minutes {
        case 90..<120:
            return 15 * 60 // 15 minutes for 90-120 min work
        case 120..<180:
            return 20 * 60 // 20 minutes for 2-3 hours work
        default:
            return 30 * 60 // 30 minutes for 3+ hours work
        }
    }

    // MARK: - Post-Exercise Recovery

    /// Detects when user needs recovery after exercise
    private func checkPostExerciseRecovery() -> RecoveryTrigger? {
        let recentBlocks = focusBlockManager.getRecentFocusBlocks(since: currentTime.addingTimeInterval(-2 * 3600)) // Last 2 hours

        // Find most recent exercise block
        let exerciseBlocks = recentBlocks.filter { $0.type == .exercise }.sorted { $0.startTime > $1.startTime }

        guard let lastExercise = exerciseBlocks.first else { return nil }

        let timeSinceExercise = currentTime.timeIntervalSince(lastExercise.actualEndTime)
        let exerciseDuration = lastExercise.actualDuration ?? lastExercise.duration

        // Suggest recovery 30-60 minutes after exercise ends
        if timeSinceExercise >= 30 * 60 && timeSinceExercise <= 90 * 60 {
            // Check if user already did recovery after this exercise
            let blocksAfterExercise = recentBlocks.filter {
                $0.startTime > lastExercise.actualEndTime && $0.type == .recovery
            }

            if blocksAfterExercise.isEmpty {
                let exerciseMinutes = Int(exerciseDuration / 60)
                let urgency: RecoveryUrgency = exerciseMinutes >= 60 ? .medium : .low
                let recoveryActivities = generateExerciseRecoveryActivities(exerciseDuration: exerciseDuration)

                let metadata = RecoveryMetadata(
                    triggeredAt: currentTime,
                    sessionLength: exerciseDuration,
                    sessionsCount: 1,
                    energyLevel: nil,
                    lastRecoveryTime: getLastRecoveryTime(),
                    urgency: urgency
                )

                return RecoveryTrigger(
                    type: .postExercise,
                    priority: 80,
                    title: "Post-Workout Recovery",
                    message: "After your \(exerciseMinutes)-minute workout, take \(Int(determineExerciseRecoveryDuration(exerciseDuration: exerciseDuration)/60)) minutes to cool down and restore your energy.",
                    suggestedDuration: determineExerciseRecoveryDuration(exerciseDuration: exerciseDuration),
                    contextLabel: "Post-exercise recovery",
                    reason: "Recovery period after \(exerciseMinutes)min exercise session",
                    detailedDescription: "Post-exercise recovery is crucial for muscle repair and energy restoration. Your body needs time to cool down and rehydrate after physical activity.",
                    recoveryActivities: recoveryActivities,
                    metadata: metadata
                )
            }
        }

        return nil
    }

    /// Determines appropriate recovery duration based on exercise intensity/duration
    private func determineExerciseRecoveryDuration(exerciseDuration: TimeInterval) -> TimeInterval {
        let minutes = exerciseDuration / 60
        switch minutes {
        case 0..<30:
            return 15 * 60 // 15 minutes for short workouts
        case 30..<60:
            return 20 * 60 // 20 minutes for medium workouts
        default:
            return 30 * 60 // 30 minutes for long workouts
        }
    }

    // MARK: - Pre-Sleep Wind-Down

    /// Detects when user should start winding down before sleep
    private func checkPreSleepWindDown() -> RecoveryTrigger? {
        let userPrefs = UserPreferencesManager.shared
        let sleepTime = userPrefs.sleepTime
        let calendar = Calendar.current

        // Calculate wind-down window (1-2 hours before sleep)
        let windDownStart = calendar.date(byAdding: .hour, value: -2, to: sleepTime) ?? sleepTime
        let windDownEnd = calendar.date(byAdding: .hour, value: -1, to: sleepTime) ?? sleepTime

        let currentTimeOfDay = calendar.dateComponents([.hour, .minute], from: currentTime)
        let currentTimeToday = calendar.date(bySettingHour: currentTimeOfDay.hour ?? 0,
                                           minute: currentTimeOfDay.minute ?? 0,
                                           second: 0,
                                           of: Date()) ?? Date()

        let windDownStartToday = calendar.date(bySettingHour: calendar.component(.hour, from: windDownStart),
                                             minute: calendar.component(.minute, from: windDownStart),
                                             second: 0,
                                             of: Date()) ?? Date()

        let windDownEndToday = calendar.date(bySettingHour: calendar.component(.hour, from: windDownEnd),
                                           minute: calendar.component(.minute, from: windDownEnd),
                                           second: 0,
                                           of: Date()) ?? Date()

        // Check if current time is in wind-down window
        let isInWindDownWindow: Bool
        if windDownStartToday <= windDownEndToday {
            // Normal day (e.g., wind down 9-10 PM for 11 PM sleep)
            isInWindDownWindow = currentTimeToday >= windDownStartToday && currentTimeToday <= windDownEndToday
        } else {
            // Overnight wind down (e.g., wind down 11 PM - 12 AM for 1 AM sleep)
            isInWindDownWindow = currentTimeToday >= windDownStartToday || currentTimeToday <= windDownEndToday
        }

        if isInWindDownWindow {
            // Check if user already has recovery/wind-down scheduled
            let upcomingBlocks = focusBlockManager.getUpcomingFocusBlocks(from: currentTime, duration: 2 * 3600) // Next 2 hours
            let hasRecoveryScheduled = upcomingBlocks.contains { $0.type == .recovery }

            if !hasRecoveryScheduled {
                let sleepTimeFormatted = DateFormatterCache.shortTime.string(from: sleepTime)
                let recoveryActivities = generateSleepRecoveryActivities()

                let metadata = RecoveryMetadata(
                    triggeredAt: currentTime,
                    sessionLength: nil,
                    sessionsCount: nil,
                    energyLevel: nil,
                    lastRecoveryTime: getLastRecoveryTime(),
                    urgency: .low
                )

                return RecoveryTrigger(
                    type: .preSleepWindDown,
                    priority: 75,
                    title: "Wind-Down Time",
                    message: "Start winding down before your \(sleepTimeFormatted) sleep time. Take 30 minutes for relaxation activities.",
                    suggestedDuration: 30 * 60, // 30 minutes wind-down
                    contextLabel: "Pre-sleep wind-down",
                    reason: "Wind-down period before \(sleepTimeFormatted) sleep time",
                    detailedDescription: "Evening wind-down helps signal to your body that it's time to prepare for sleep. Engaging in calm activities improves sleep quality and recovery.",
                    recoveryActivities: recoveryActivities,
                    metadata: metadata
                )
            }
        }

        return nil
    }

    // MARK: - Energy-Based Recovery

    /// Detects when cumulative energy expenditure suggests recovery
    private func checkEnergyBasedRecovery() -> RecoveryTrigger? {
        let recentBlocks = focusBlockManager.getRecentFocusBlocks(since: currentTime.addingTimeInterval(-4 * 3600)) // Last 4 hours

        // Calculate cumulative energy expenditure
        var totalEnergyExpenditure: Double = 0
        var workingSessions = 0

        for block in recentBlocks {
            if block.type != .recovery {
                // Get energy demand for this activity
                let activityType = ActivityTypeMapper.activityType(for: block.type)
                let energyDemand = SmartRecommendationEngine.getBaseActivityDemand(for: activityType)
                let blockDurationHours = (block.actualDuration ?? block.duration) / 3600

                totalEnergyExpenditure += energyDemand * blockDurationHours
                workingSessions += 1
            }
        }

        // Trigger recovery if high cumulative energy expenditure without recent recovery
        let recentRecoveryBlocks = recentBlocks.filter { $0.type == .recovery }
        let timeSinceLastRecovery = recentRecoveryBlocks.isEmpty ? Double.infinity :
            currentTime.timeIntervalSince(recentRecoveryBlocks.max(by: { $0.startTime < $1.startTime })!.actualEndTime)

        // High energy expenditure threshold (roughly 3+ intensive sessions or equivalent)
        if totalEnergyExpenditure >= 12.0 && timeSinceLastRecovery > 90 * 60 && workingSessions >= 2 {
            let urgency: RecoveryUrgency = totalEnergyExpenditure >= 20.0 ? .high :
                                          totalEnergyExpenditure >= 15.0 ? .medium : .low
            let recoveryActivities = generateEnergyRecoveryActivities()

            let metadata = RecoveryMetadata(
                triggeredAt: currentTime,
                sessionLength: nil,
                sessionsCount: workingSessions,
                energyLevel: nil,
                lastRecoveryTime: getLastRecoveryTime(),
                urgency: urgency
            )

            return RecoveryTrigger(
                type: .highEnergyExpenditure,
                priority: 70,
                title: "Energy Recharge Needed",
                message: "You've had \(workingSessions) intensive sessions. Take 25 minutes to recharge your energy levels.",
                suggestedDuration: 25 * 60, // 25 minutes for energy recovery
                contextLabel: "Energy recharge break",
                reason: "High energy expenditure from \(workingSessions) intensive sessions",
                detailedDescription: "Multiple intensive sessions have depleted your cognitive energy reserves. A short break now will prevent burnout and improve your remaining focus sessions.",
                recoveryActivities: recoveryActivities,
                metadata: metadata
            )
        }

        return nil
    }

    // MARK: - Helper Methods

    /// Get the last time user did a recovery session
    private func getLastRecoveryTime() -> Date? {
        let recentBlocks = focusBlockManager.getRecentFocusBlocks(since: currentTime.addingTimeInterval(-24 * 3600)) // Last 24 hours
        let recoveryBlocks = recentBlocks.filter { $0.type == .recovery }.sorted { $0.startTime > $1.startTime }
        return recoveryBlocks.first?.actualEndTime
    }

    /// Generate appropriate recovery activities based on focus session intensity
    private func generateFocusRecoveryActivities(intensiveTime: TimeInterval) -> [RecoveryActivity] {
        let minutes = intensiveTime / 60
        var activities: [RecoveryActivity] = []

        // Base activities for all levels
        activities.append(RecoveryActivity(
            name: "Mindful Breathing",
            icon: "wind",
            description: "5-10 minutes of deep breathing to reset your nervous system",
            estimatedDuration: 10 * 60,
            energyRestoration: 3.0
        ))

        activities.append(RecoveryActivity(
            name: "Walk & Fresh Air",
            icon: "figure.walk",
            description: "Step outside and take a refreshing walk",
            estimatedDuration: 15 * 60,
            energyRestoration: 4.0
        ))

        // Add more intensive recovery for longer sessions
        if minutes >= 120 {
            activities.append(RecoveryActivity(
                name: "Power Nap",
                icon: "bed.double.fill",
                description: "10-20 minute nap to restore cognitive function",
                estimatedDuration: 20 * 60,
                energyRestoration: 5.0
            ))

            activities.append(RecoveryActivity(
                name: "Light Stretching",
                icon: "figure.flexibility",
                description: "Gentle stretches to release physical tension",
                estimatedDuration: 15 * 60,
                energyRestoration: 3.5
            ))
        }

        // For very long sessions (3+ hours)
        if minutes >= 180 {
            activities.append(RecoveryActivity(
                name: "Hydration & Nutrition",
                icon: "drop.fill",
                description: "Rehydrate and have a healthy snack",
                estimatedDuration: 10 * 60,
                energyRestoration: 2.5
            ))
        }

        return activities
    }

    /// Generate recovery activities for post-exercise
    private func generateExerciseRecoveryActivities(exerciseDuration: TimeInterval) -> [RecoveryActivity] {
        var activities: [RecoveryActivity] = []

        activities.append(RecoveryActivity(
            name: "Cool Down Stretches",
            icon: "figure.flexibility",
            description: "Gentle stretching to prevent muscle stiffness",
            estimatedDuration: 10 * 60,
            energyRestoration: 3.0
        ))

        activities.append(RecoveryActivity(
            name: "Hydration",
            icon: "drop.fill",
            description: "Rehydrate with water or electrolyte drink",
            estimatedDuration: 5 * 60,
            energyRestoration: 2.0
        ))

        let exerciseMinutes = exerciseDuration / 60
        if exerciseMinutes >= 30 {
            activities.append(RecoveryActivity(
                name: "Protein Snack",
                icon: "fork.knife",
                description: "Light protein snack to aid muscle recovery",
                estimatedDuration: 10 * 60,
                energyRestoration: 2.5
            ))
        }

        if exerciseMinutes >= 60 {
            activities.append(RecoveryActivity(
                name: "Hot Shower",
                icon: "drop.triangle.fill",
                description: "Warm shower to relax muscles and reduce tension",
                estimatedDuration: 15 * 60,
                energyRestoration: 4.0
            ))
        }

        return activities
    }

    /// Generate recovery activities for pre-sleep wind down
    private func generateSleepRecoveryActivities() -> [RecoveryActivity] {
        return [
            RecoveryActivity(
                name: "Reading",
                icon: "book.fill",
                description: "Light reading to calm the mind",
                estimatedDuration: 20 * 60,
                energyRestoration: 3.0
            ),
            RecoveryActivity(
                name: "Meditation",
                icon: "brain.head.profile",
                description: "Guided meditation or mindfulness practice",
                estimatedDuration: 15 * 60,
                energyRestoration: 4.0
            ),
            RecoveryActivity(
                name: "Gentle Music",
                icon: "music.note",
                description: "Listen to calming music or nature sounds",
                estimatedDuration: 25 * 60,
                energyRestoration: 3.5
            ),
            RecoveryActivity(
                name: "Journal Writing",
                icon: "pencil.and.outline",
                description: "Reflect on the day and write down thoughts",
                estimatedDuration: 15 * 60,
                energyRestoration: 3.0
            )
        ]
    }

    /// Generate recovery activities for energy-based recovery
    /// Organized by scientific impact: Physiological (reduces sleep pressure) vs Psychological (boosts dopamine)
    private func generateEnergyRecoveryActivities() -> [RecoveryActivity] {
        return [
            // ✅ PHYSIOLOGICAL RECOVERY (Reduces Sleep Pressure - Pillar 2)
            RecoveryActivity(
                name: "Meditation",
                icon: "brain.head.profile",
                description: "Guided meditation or mindfulness practice - reduces sleep pressure",
                estimatedDuration: 15 * 60,
                energyRestoration: 4.0
            ),
            RecoveryActivity(
                name: "Mindful Breathing",
                icon: "wind",
                description: "5-10 minutes of deep breathing exercises - reduces sleep pressure",
                estimatedDuration: 10 * 60,
                energyRestoration: 3.0
            ),
            
            // ✅ PSYCHOLOGICAL RECOVERY (Boosts Dopamine - Pillar 3)
            RecoveryActivity(
                name: "Music",
                icon: "music.note",
                description: "Listen to calming music - restores dopamine baseline",
                estimatedDuration: 25 * 60,
                energyRestoration: 3.5
            ),
            RecoveryActivity(
                name: "Reading",
                icon: "book.fill",
                description: "Light reading to calm the mind - restores dopamine baseline",
                estimatedDuration: 20 * 60,
                energyRestoration: 3.0
            )
        ]
    }
}

// MARK: - Recovery Trigger Model

struct RecoveryTrigger: Identifiable, Equatable {
    let id = UUID()
    let type: RecoveryTriggerType
    let priority: Int // Higher = more important (0-100)
    let title: String
    let message: String
    let suggestedDuration: TimeInterval
    let contextLabel: String
    let reason: String
    let detailedDescription: String
    let recoveryActivities: [RecoveryActivity]
    let metadata: RecoveryMetadata

    static func == (lhs: RecoveryTrigger, rhs: RecoveryTrigger) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Recovery Activity Suggestions

struct RecoveryActivity: Identifiable, Equatable, Codable {
    let id = UUID()
    let name: String
    let icon: String
    let description: String
    let estimatedDuration: TimeInterval // in minutes
    let energyRestoration: Double // 1-5 scale

    static func == (lhs: RecoveryActivity, rhs: RecoveryActivity) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Recovery Metadata

struct RecoveryMetadata: Equatable, Codable {
    let triggeredAt: Date
    let sessionLength: TimeInterval? // Length of session that triggered recovery
    let sessionsCount: Int? // Number of consecutive sessions
    let energyLevel: Double? // Current estimated energy level (0-6)
    let lastRecoveryTime: Date? // When user last did recovery
    let urgency: RecoveryUrgency

    static func == (lhs: RecoveryMetadata, rhs: RecoveryMetadata) -> Bool {
        lhs.triggeredAt == rhs.triggeredAt &&
        lhs.sessionLength == rhs.sessionLength &&
        lhs.sessionsCount == rhs.sessionsCount &&
        lhs.energyLevel == rhs.energyLevel &&
        lhs.lastRecoveryTime == rhs.lastRecoveryTime &&
        lhs.urgency == rhs.urgency
    }
}

enum RecoveryUrgency: String, CaseIterable, Codable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case critical = "Critical"

    var color: Color {
        switch self {
        case .low: return .green
        case .medium: return .yellow
        case .high: return .orange
        case .critical: return .red
        }
    }

    var description: String {
        switch self {
        case .low: return "Optional recharge"
        case .medium: return "Recommended break"
        case .high: return "Important recovery needed"
        case .critical: return "Critical energy restoration"
        }
    }
}

enum RecoveryTriggerType: String, CaseIterable, Codable {
    case consecutiveIntensiveWork = "Consecutive Intensive Work"
    case postExercise = "Post-Exercise Recovery"
    case preSleepWindDown = "Pre-Sleep Wind-Down"
    case highEnergyExpenditure = "High Energy Expenditure"

    var icon: String {
        switch self {
        case .consecutiveIntensiveWork: return "brain.head.profile"
        case .postExercise: return "figure.run"
        case .preSleepWindDown: return "moon.fill"
        case .highEnergyExpenditure: return "battery.25"
        }
    }

    var color: Color {
        switch self {
        case .consecutiveIntensiveWork: return .blue
        case .postExercise: return .pink
        case .preSleepWindDown: return .purple
        case .highEnergyExpenditure: return .orange
        }
    }
}

// MARK: - Adaptive Timing Data

struct AdaptiveTimingData {
    let optimalHours: [Int] // Hours of day when user has best recovery effectiveness
    let optimalDaysOfWeek: [Int] // Days of week when user recovers best
    let averageDelayPreference: TimeInterval // How long user typically waits before starting
    let sampleSize: Int // Number of sessions used for analysis
}