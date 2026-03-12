import SwiftUI
import Foundation

// MARK: - Recovery Tracking Service
//
// Tracks the effectiveness of recovery suggestions and learns from user behavior
// to improve future recovery recommendations

class RecoveryTrackingService: ObservableObject {
    @Published var recoveryHistory: [RecoverySession] = []
    @Published var recoveryPreferences: RecoveryPreferences = RecoveryPreferences()

    private let saveKey = "recoveryTracking.v1"
    private let preferencesKey = "recoveryPreferences.v1"

    init() {
        loadRecoveryHistory()
        loadRecoveryPreferences()
    }

    // MARK: - Recovery Session Tracking

    /// Record when a recovery suggestion was shown to the user
    func recordRecoverySuggestion(_ trigger: RecoveryTrigger) {
        let session = RecoverySession(
            id: UUID(),
            triggerType: trigger.type,
            suggestedAt: trigger.metadata.triggeredAt,
            suggestedDuration: trigger.suggestedDuration,
            suggestedActivities: trigger.recoveryActivities,
            urgency: trigger.metadata.urgency,
            triggerMetadata: trigger.metadata,
            userResponse: .pending
        )

        recoveryHistory.append(session)
        saveRecoveryHistory()

        AppLogger.info("Recorded recovery suggestion: \(trigger.type.rawValue)", category: .recovery)
    }

    /// Record user's response to a recovery suggestion
    func recordUserResponse(for sessionId: UUID, response: RecoveryUserResponse) {
        if let index = recoveryHistory.firstIndex(where: { $0.id == sessionId }) {
            recoveryHistory[index].userResponse = response
            recoveryHistory[index].respondedAt = Date()

            if response == .started {
                // ✅ FIX: Capture timestamp once and use it for both actualStartTime and CloudKit storage
                // This ensures both calls use the exact same timestamp, preventing duplicate CloudKit records
                let startTime = Date()
                recoveryHistory[index].actualStartTime = startTime
                
                // ✅ FIX: Store in historical database using the same timestamp
                HistoricalHealthDataManager.shared.storeRecoveryAction(date: startTime)
                AppLogger.debug("[RECOVERY_TRACKING] ✅ Stored recovery action to CloudKit (started): \(DateFormatterCache.shortTime.string(from: startTime))", category: .recovery)
                
                // ✅ FIX: Post notification to refresh health data views
                NotificationCenter.default.post(name: Notification.Name("RecoverySessionStarted"), object: nil)
                
                // ✅ Invalidate energy cache when recovery session starts
                // This ensures the energy score updates immediately to reflect active recovery
                Task { @MainActor in
                    // ✅ PHASE 3: Only invalidate Scientific energy cache (mitochondrial system no longer used)
                    PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
                    AppLogger.debug("🔄 [ENERGY_CACHE] Invalidated Scientific energy cache after recovery session start", category: .energy)
                }
            }

            saveRecoveryHistory()
            updatePreferences(based: response, for: recoveryHistory[index].triggerType)

            AppLogger.info("Recorded user response: \(response.rawValue) for \(recoveryHistory[index].triggerType.rawValue)", category: .recovery)
        }
    }

    /// Record when user completes a recovery session
    func recordRecoveryCompletion(for sessionId: UUID, actualDuration: TimeInterval, selectedActivity: RecoveryActivity?, effectivenessRating: Int?) {
        if let index = recoveryHistory.firstIndex(where: { $0.id == sessionId }) {
            recoveryHistory[index].actualDuration = actualDuration
            recoveryHistory[index].selectedActivity = selectedActivity
            recoveryHistory[index].effectivenessRating = effectivenessRating
            recoveryHistory[index].completedAt = Date()
            recoveryHistory[index].userResponse = .completed

            saveRecoveryHistory()

            // ✅ FIX: Store recovery action with duration when completed
            // Use the start time (actualStartTime if available, otherwise suggestedAt)
            // Note: suggestedAt is always present, but we prefer actualStartTime if available
            // ✅ FIX: Using actualStartTime ensures we update the same CloudKit record created when session started
            let startTime = recoveryHistory[index].actualStartTime ?? recoveryHistory[index].suggestedAt
            let durationMinutes = Int(actualDuration / 60.0)
            
            // ✅ FIX: Log when updating existing record vs creating new one
            if recoveryHistory[index].actualStartTime != nil {
                AppLogger.debug("[RECOVERY_TRACKING] Updating existing recovery action in CloudKit with duration: \(durationMinutes)min (start: \(DateFormatterCache.shortTime.string(from: startTime)))", category: .recovery)
            } else {
                AppLogger.debug("[RECOVERY_TRACKING] Creating new recovery action in CloudKit (no actualStartTime): \(durationMinutes)min (start: \(DateFormatterCache.shortTime.string(from: startTime)))", category: .recovery)
            }
            
            HistoricalHealthDataManager.shared.storeRecoveryAction(
                date: startTime,
                duration: durationMinutes  // ✅ This will update the existing record if timestamp matches
            )
            AppLogger.info("[RECOVERY_TRACKING] ✅ Stored/updated recovery action to CloudKit: \(durationMinutes)min (start: \(DateFormatterCache.shortTime.string(from: startTime)))", category: .recovery)

            // Learn from this completion
            learnFromRecoverySession(recoveryHistory[index])

            AppLogger.info("Recorded recovery completion: \(actualDuration/60) minutes, effectiveness: \(effectivenessRating ?? -1)", category: .recovery)

            // Notify all views (Home FABs, Logbook, EnergyChart) so they update immediately.
            NotificationCenter.default.post(name: Notification.Name("RecoverySessionCompleted"), object: nil)

            // Invalidate energy cache — recovery changes the score
            Task { @MainActor in
                PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()
            }
        }
    }

    /// Record when user dismisses a recovery suggestion
    func recordRecoveryDismissal(for sessionId: UUID, reason: DismissalReason?) {
        if let index = recoveryHistory.firstIndex(where: { $0.id == sessionId }) {
            recoveryHistory[index].userResponse = .dismissed
            recoveryHistory[index].dismissalReason = reason
            recoveryHistory[index].respondedAt = Date()

            saveRecoveryHistory()
            updatePreferences(based: .dismissed, for: recoveryHistory[index].triggerType)

            AppLogger.info("Recorded recovery dismissal: \(reason?.rawValue ?? "unknown") for \(recoveryHistory[index].triggerType.rawValue)", category: .recovery)
        }
    }

    // MARK: - Analytics & Insights

    /// Get recovery effectiveness statistics
    func getRecoveryEffectiveness(for triggerType: RecoveryTriggerType? = nil, timeframe: TimeInterval = 30 * 24 * 3600) -> RecoveryEffectivenessStats {
        let cutoffDate = Date().addingTimeInterval(-timeframe)
        let relevantSessions = recoveryHistory.filter { session in
            session.suggestedAt >= cutoffDate &&
            (triggerType == nil || session.triggerType == triggerType)
        }

        let totalSuggestions = relevantSessions.count
        let acceptedSuggestions = relevantSessions.filter { $0.userResponse == .started || $0.userResponse == .completed }.count
        let completedSessions = relevantSessions.filter { $0.userResponse == .completed }.count
        let dismissedSuggestions = relevantSessions.filter { $0.userResponse == .dismissed }.count

        let averageEffectiveness = relevantSessions.compactMap { $0.effectivenessRating }.reduce(0, +) / max(1, relevantSessions.compactMap { $0.effectivenessRating }.count)

        let acceptanceRate = totalSuggestions > 0 ? Double(acceptedSuggestions) / Double(totalSuggestions) : 0.0
        let completionRate = acceptedSuggestions > 0 ? Double(completedSessions) / Double(acceptedSuggestions) : 0.0

        return RecoveryEffectivenessStats(
            totalSuggestions: totalSuggestions,
            acceptanceRate: acceptanceRate,
            completionRate: completionRate,
            averageEffectiveness: Double(averageEffectiveness),
            dismissalRate: totalSuggestions > 0 ? Double(dismissedSuggestions) / Double(totalSuggestions) : 0.0,
            timeframe: timeframe
        )
    }

    /// Get user's preferred recovery activities
    func getPreferredRecoveryActivities(for triggerType: RecoveryTriggerType) -> [RecoveryActivity] {
        let completedSessions = recoveryHistory.filter {
            $0.triggerType == triggerType &&
            $0.userResponse == .completed &&
            $0.selectedActivity != nil &&
            ($0.effectivenessRating ?? 0) >= 3 // Only activities rated 3+ stars
        }

        // Count activity usage and effectiveness
        var activityStats: [String: (count: Int, totalRating: Int)] = [:]

        for session in completedSessions {
            if let activity = session.selectedActivity, let rating = session.effectivenessRating {
                let key = activity.name
                if activityStats[key] != nil {
                    activityStats[key]!.count += 1
                    activityStats[key]!.totalRating += rating
                } else {
                    activityStats[key] = (count: 1, totalRating: rating)
                }
            }
        }

        // Sort by effectiveness and usage
        let sortedActivities = activityStats.sorted { lhs, rhs in
            let lhsAvg = Double(lhs.value.totalRating) / Double(lhs.value.count)
            let rhsAvg = Double(rhs.value.totalRating) / Double(rhs.value.count)

            if lhsAvg != rhsAvg {
                return lhsAvg > rhsAvg
            }
            return lhs.value.count > rhs.value.count
        }

        // Return top activities (recreate RecoveryActivity objects)
        return sortedActivities.prefix(3).compactMap { activityName, stats in
            // Find the most recent session with this activity to get the full RecoveryActivity object
            completedSessions.first { $0.selectedActivity?.name == activityName }?.selectedActivity
        }
    }

    /// Check if user has recently started a recovery session
    func hasRecentRecoverySession(within timeframe: TimeInterval = 30 * 60) -> Bool {
        let cutoffDate = Date().addingTimeInterval(-timeframe)

        let recentSessions = recoveryHistory.filter {
            ($0.userResponse == .started || $0.userResponse == .completed) &&
            ($0.actualStartTime ?? $0.respondedAt ?? Date.distantPast) >= cutoffDate
        }

        return !recentSessions.isEmpty
    }

    /// Check if there's a recent recovery session for a specific trigger type
    func hasRecentRecoverySession(for triggerType: RecoveryTriggerType, within timeframe: TimeInterval = 45 * 60) -> Bool {
        let cutoffDate = Date().addingTimeInterval(-timeframe)

        let recentSessions = recoveryHistory.filter {
            $0.triggerType == triggerType &&
            ($0.userResponse == .started || $0.userResponse == .completed) &&
            ($0.actualStartTime ?? $0.respondedAt ?? Date.distantPast) >= cutoffDate
        }

        return !recentSessions.isEmpty
    }

    /// Determine if recovery suggestions should be throttled for a specific trigger type
    func shouldThrottleRecovery(for triggerType: RecoveryTriggerType) -> Bool {
        let recentTimeframe: TimeInterval = 4 * 3600 // Last 4 hours
        let cutoffDate = Date().addingTimeInterval(-recentTimeframe)

        let recentSuggestions = recoveryHistory.filter {
            $0.triggerType == triggerType &&
            $0.suggestedAt >= cutoffDate
        }

        let recentDismissals = recentSuggestions.filter { $0.userResponse == .dismissed }

        // Basic throttling: 2+ dismissals in 4 hours
        if recentDismissals.count >= 2 {
            return true
        }

        // Advanced throttling based on dismissal patterns
        return shouldThrottleBasedOnDismissalPatterns(triggerType: triggerType)
    }

    /// Advanced throttling based on dismissal patterns and learning
    private func shouldThrottleBasedOnDismissalPatterns(triggerType: RecoveryTriggerType) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let currentWeekday = Calendar.current.component(.weekday, from: Date())

        // Analyze dismissal patterns for this time/day
        let dismissalPatterns = analyzeDismissalPatterns(for: triggerType)

        // Check if current time/day has high dismissal rate
        if let hourlyDismissalRate = dismissalPatterns.hourlyDismissalRates[currentHour],
           hourlyDismissalRate > 0.7 { // 70%+ dismissal rate at this hour
            return true
        }

        if let weeklyDismissalRate = dismissalPatterns.weeklyDismissalRates[currentWeekday],
           weeklyDismissalRate > 0.6 { // 60%+ dismissal rate on this day
            return true
        }

        // Check for specific dismissal reasons that indicate timing issues
        let recentTimingIssues = recoveryHistory.filter {
            $0.triggerType == triggerType &&
            $0.userResponse == .dismissed &&
            ($0.dismissalReason == .wrongTiming || $0.dismissalReason == .tooFrequent) &&
            $0.suggestedAt >= Date().addingTimeInterval(-24 * 3600) // Last 24 hours
        }

        // Throttle if user indicated timing issues 3+ times in last 24 hours
        return recentTimingIssues.count >= 3
    }

    /// Analyze dismissal patterns to identify problematic times/contexts
    func analyzeDismissalPatterns(for triggerType: RecoveryTriggerType) -> DismissalPatterns {
        let relevantSessions = recoveryHistory.filter { $0.triggerType == triggerType }

        // Analyze hourly dismissal rates
        let hourlyGroups = Dictionary(grouping: relevantSessions) { session in
            Calendar.current.component(.hour, from: session.suggestedAt)
        }

        let hourlyDismissalRates = hourlyGroups.mapValues { sessions in
            let dismissals = sessions.filter { $0.userResponse == .dismissed }.count
            return Double(dismissals) / Double(sessions.count)
        }

        // Analyze weekly dismissal rates
        let weeklyGroups = Dictionary(grouping: relevantSessions) { session in
            Calendar.current.component(.weekday, from: session.suggestedAt)
        }

        let weeklyDismissalRates = weeklyGroups.mapValues { sessions in
            let dismissals = sessions.filter { $0.userResponse == .dismissed }.count
            return Double(dismissals) / Double(sessions.count)
        }

        // Analyze dismissal reasons
        let dismissalReasons = relevantSessions
            .compactMap { $0.dismissalReason }
            .reduce(into: [:]) { counts, reason in
                counts[reason, default: 0] += 1
            }

        return DismissalPatterns(
            hourlyDismissalRates: hourlyDismissalRates,
            weeklyDismissalRates: weeklyDismissalRates,
            dismissalReasonCounts: dismissalReasons,
            totalSessions: relevantSessions.count
        )
    }

    /// Get actionable insights about why users dismiss recovery suggestions
    func getDismissalInsights(for triggerType: RecoveryTriggerType? = nil) -> [DismissalInsight] {
        var insights: [DismissalInsight] = []

        let targetTypes = triggerType != nil ? [triggerType!] : RecoveryTriggerType.allCases

        for type in targetTypes {
            let patterns = analyzeDismissalPatterns(for: type)

            // Only provide insights if we have enough data
            guard patterns.totalSessions >= 5 else { continue }

            // Insight about time-based dismissal patterns
            if let worstHour = patterns.hourlyDismissalRates.max(by: { $0.value < $1.value }),
               worstHour.value > 0.6 {
                insights.append(DismissalInsight(
                    triggerType: type,
                    type: .timePattern,
                    title: "Avoid \(worstHour.key):00 for \(type.rawValue)",
                    message: "You dismiss \(Int(worstHour.value * 100))% of \(type.rawValue.lowercased()) suggestions at \(worstHour.key):00. Consider adjusting the timing.",
                    actionable: true,
                    confidence: patterns.totalSessions >= 10 ? .high : .medium
                ))
            }

            // Insight about most common dismissal reasons
            if let topReason = patterns.dismissalReasonCounts.max(by: { $0.value < $1.value }),
               topReason.value >= 3 {
                insights.append(DismissalInsight(
                    triggerType: type,
                    type: .reasonPattern,
                    title: "Address \(topReason.key.rawValue) Issues",
                    message: "Your top reason for dismissing \(type.rawValue.lowercased()) is '\(topReason.key.rawValue)' (\(topReason.value) times). Consider adjusting your preferences.",
                    actionable: true,
                    confidence: topReason.value >= 5 ? .high : .medium
                ))
            }

            // Insight about day-of-week patterns
            if let worstDay = patterns.weeklyDismissalRates.max(by: { $0.value < $1.value }),
               worstDay.value > 0.5 {
                let dayName = Calendar.current.weekdaySymbols[worstDay.key - 1]
                insights.append(DismissalInsight(
                    triggerType: type,
                    type: .dayPattern,
                    title: "\(dayName)s Not Ideal for \(type.rawValue)",
                    message: "You dismiss \(Int(worstDay.value * 100))% of \(type.rawValue.lowercased()) suggestions on \(dayName)s. Consider different timing on this day.",
                    actionable: true,
                    confidence: patterns.totalSessions >= 15 ? .high : .medium
                ))
            }
        }

        return insights.sorted { $0.confidence.rawValue > $1.confidence.rawValue }
    }

    // MARK: - Learning & Adaptation

    private func learnFromRecoverySession(_ session: RecoverySession) {
        guard let effectiveness = session.effectivenessRating,
              let selectedActivity = session.selectedActivity else { return }

        // Update activity preferences
        updateActivityPreference(selectedActivity, effectiveness: effectiveness, for: session.triggerType)

        // Update timing preferences
        if let actualDuration = session.actualDuration {
            updateDurationPreference(actualDuration, effectiveness: effectiveness, for: session.triggerType)
        }

        // Update urgency calibration
        updateUrgencyCalibration(session.urgency, userResponse: session.userResponse, effectiveness: effectiveness)
    }

    private func updateActivityPreference(_ activity: RecoveryActivity, effectiveness: Int, for triggerType: RecoveryTriggerType) {
        if !recoveryPreferences.preferredActivities.keys.contains(triggerType) {
            recoveryPreferences.preferredActivities[triggerType] = [:]
        }

        let currentRating = recoveryPreferences.preferredActivities[triggerType]?[activity.name] ?? 3.0
        let newRating = (currentRating * 0.7) + (Double(effectiveness) * 0.3) // Weighted average

        recoveryPreferences.preferredActivities[triggerType]![activity.name] = newRating
        saveRecoveryPreferences()
    }

    private func updateDurationPreference(_ duration: TimeInterval, effectiveness: Int, for triggerType: RecoveryTriggerType) {
        let durationMinutes = Int(duration / 60)

        if effectiveness >= 4 {
            // Good effectiveness - this duration works well
            recoveryPreferences.preferredDurations[triggerType] = durationMinutes
        }

        saveRecoveryPreferences()
    }

    private func updateUrgencyCalibration(_ urgency: RecoveryUrgency, userResponse: RecoveryUserResponse, effectiveness: Int?) {
        // Adjust urgency thresholds based on user behavior
        // This helps calibrate when to show high/medium/low urgency suggestions

        if userResponse == .dismissed && urgency == .high {
            // User dismissed high urgency - maybe we're being too aggressive
            recoveryPreferences.urgencyCalibration.highThreshold += 0.1
        } else if userResponse == .completed && effectiveness ?? 0 >= 4 && urgency == .low {
            // User completed low urgency with good results - maybe we should suggest more often
            recoveryPreferences.urgencyCalibration.lowThreshold -= 0.1
        }

        saveRecoveryPreferences()
    }

    private func updatePreferences(based response: RecoveryUserResponse, for triggerType: RecoveryTriggerType) {
        let currentPreference = recoveryPreferences.triggerPreferences[triggerType] ?? 0.5

        let adjustment: Double = switch response {
        case .started, .completed: 0.1  // User engaged - increase preference
        case .dismissed: -0.1           // User dismissed - decrease preference
        case .pending: 0.0              // No change
        }

        recoveryPreferences.triggerPreferences[triggerType] = max(0.0, min(1.0, currentPreference + adjustment))
        saveRecoveryPreferences()
    }

    // MARK: - Persistence

    private func saveRecoveryHistory() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(recoveryHistory)
            UserDefaults.standard.set(data, forKey: saveKey)
        } catch {
            AppLogger.error("Error saving recovery history: \(error)", category: .recovery)
        }
    }

    private func loadRecoveryHistory() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else { return }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            recoveryHistory = try decoder.decode([RecoverySession].self, from: data)

            // Clean up old history (keep last 3 months)
            let threeMonthsAgo = Date().addingTimeInterval(-90 * 24 * 3600)
            recoveryHistory.removeAll { $0.suggestedAt < threeMonthsAgo }

            AppLogger.info("Loaded \(recoveryHistory.count) recovery history entries", category: .recovery)
        } catch {
            AppLogger.error("Error loading recovery history: \(error)", category: .recovery)
            recoveryHistory = []
        }
    }

    private func saveRecoveryPreferences() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(recoveryPreferences)
            UserDefaults.standard.set(data, forKey: preferencesKey)
        } catch {
            AppLogger.error("Error saving recovery preferences: \(error)", category: .recovery)
        }
    }

    private func loadRecoveryPreferences() {
        guard let data = UserDefaults.standard.data(forKey: preferencesKey) else { return }

        do {
            let decoder = JSONDecoder()
            recoveryPreferences = try decoder.decode(RecoveryPreferences.self, from: data)
            AppLogger.info("Loaded recovery preferences", category: .recovery)
        } catch {
            AppLogger.error("Error loading recovery preferences: \(error)", category: .recovery)
            recoveryPreferences = RecoveryPreferences()
        }
    }
}

// MARK: - Data Models

struct RecoverySession: Identifiable, Codable {
    let id: UUID
    let triggerType: RecoveryTriggerType
    let suggestedAt: Date
    let suggestedDuration: TimeInterval
    let suggestedActivities: [RecoveryActivity]
    let urgency: RecoveryUrgency
    let triggerMetadata: RecoveryMetadata

    var userResponse: RecoveryUserResponse = .pending
    var respondedAt: Date?
    var actualStartTime: Date?
    var actualDuration: TimeInterval?
    var selectedActivity: RecoveryActivity?
    var effectivenessRating: Int? // 1-5 stars
    var completedAt: Date?
    var dismissalReason: DismissalReason?
}

enum RecoveryUserResponse: String, Codable, CaseIterable {
    case pending = "Pending"
    case started = "Started"
    case completed = "Completed"
    case dismissed = "Dismissed"
}

enum DismissalReason: String, Codable, CaseIterable {
    case notNeeded = "Not Needed"
    case noTime = "No Time"
    case wrongTiming = "Wrong Timing"
    case wrongActivity = "Wrong Activity"
    case tooFrequent = "Too Frequent"
    case other = "Other"
}

struct RecoveryPreferences: Codable {
    var triggerPreferences: [RecoveryTriggerType: Double] = [:] // 0.0-1.0 preference for each trigger type
    var preferredActivities: [RecoveryTriggerType: [String: Double]] = [:] // Activity name -> rating for each trigger type
    var preferredDurations: [RecoveryTriggerType: Int] = [:] // Preferred duration in minutes for each trigger type
    var urgencyCalibration: UrgencyCalibration = UrgencyCalibration()
}

struct UrgencyCalibration: Codable {
    var lowThreshold: Double = 0.3
    var mediumThreshold: Double = 0.6
    var highThreshold: Double = 0.8
}

struct RecoveryEffectivenessStats {
    let totalSuggestions: Int
    let acceptanceRate: Double // % of suggestions user started
    let completionRate: Double // % of started sessions user completed
    let averageEffectiveness: Double // Average 1-5 star rating
    let dismissalRate: Double // % of suggestions user dismissed
    let timeframe: TimeInterval
}

struct DismissalPatterns {
    let hourlyDismissalRates: [Int: Double] // Hour of day -> dismissal rate
    let weeklyDismissalRates: [Int: Double] // Day of week -> dismissal rate
    let dismissalReasonCounts: [DismissalReason: Int] // Reason -> count
    let totalSessions: Int
}

struct DismissalInsight: Identifiable {
    let id = UUID()
    let triggerType: RecoveryTriggerType
    let type: DismissalInsightType
    let title: String
    let message: String
    let actionable: Bool
    let confidence: InsightConfidence
}

enum DismissalInsightType {
    case timePattern    // Time-based dismissal patterns
    case dayPattern     // Day-of-week dismissal patterns
    case reasonPattern  // Most common dismissal reasons
}

enum InsightConfidence: Int, Comparable {
    case low = 1
    case medium = 2
    case high = 3

    static func < (lhs: InsightConfidence, rhs: InsightConfidence) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}