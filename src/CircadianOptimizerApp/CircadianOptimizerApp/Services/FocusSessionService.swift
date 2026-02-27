import Foundation

// MARK: - Focus Session Service

/// Service for managing focus session data
/// Connected to FocusBlockManager for real focus data and UserDefaults for persistence
class FocusSessionService: ObservableObject {
    static let shared = FocusSessionService()

    // MARK: - Dependencies
    private let focusBlockManager: FocusBlockManager

    // MARK: - Storage Configuration
    private struct StorageConstants {
        static let sessionsKey = "stored_focus_sessions"
        static let maxStorageDays = 60 // Keep sessions for 60 days
    }

    // MARK: - Private Properties
    private var cachedSessions: [FocusSession] = []
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private init() {
        self.focusBlockManager = FocusBlockManager()
        loadCachedSessions()
    }

    /// Get focus sessions for a specific date
    func getFocusSessions(for date: Date) async throws -> [FocusSession] {
        let dateString = dateFormatter.string(from: date)
        let daySessions = cachedSessions.filter { session in
            let sessionDateString = dateFormatter.string(from: session.startTime)
            return sessionDateString == dateString
        }

        AppLogger.debug("[FOCUS_SESSION] Retrieved \(daySessions.count) sessions for \(dateString)", category: .focusBlock)
        return daySessions
    }

    /// Store a new focus session
    func storeFocusSession(_ session: FocusSession) async throws {
        await MainActor.run {
            // Remove any existing session with same ID (update scenario)
            cachedSessions.removeAll { $0.id == session.id }

            // Add new session
            cachedSessions.append(session)

            // Sort by timestamp (most recent first)
            cachedSessions.sort { $0.startTime > $1.startTime }

            // Clean up old sessions beyond storage limit
            cleanupOldSessions()

            // Note: UserDefaults persistence skipped due to FocusSession not having Codable
            // In a full implementation, would need to add Codable to FocusSession in NeuralResourceCalculator.swift

            AppLogger.info("[FOCUS_SESSION] 💾 Stored session: type=\(session.type.rawValue), duration=\(String(format: "%.1f", session.duration/60))min, completion=\(String(format: "%.0f", session.completionRate*100))%", category: .focusBlock)
        }
    }

    /// Get recent focus sessions within specified hours
    func getRecentFocusSessions(within hours: Double) async throws -> [FocusSession] {
        let cutoffTime = Date().addingTimeInterval(-hours * 3600)
        let recentSessions = cachedSessions.filter { $0.startTime >= cutoffTime }

        AppLogger.debug("[FOCUS_SESSION] Found \(recentSessions.count) sessions within last \(hours) hours", category: .focusBlock)
        return recentSessions
    }

    /// Calculate total focus time for date
    func getTotalFocusTime(for date: Date) async throws -> TimeInterval {
        let sessions = try await getFocusSessions(for: date)
        let totalTime = sessions.reduce(0) { $0 + $1.duration }

        AppLogger.debug("[FOCUS_SESSION] Total focus time for \(dateFormatter.string(from: date)): \(String(format: "%.1f", totalTime/3600))h", category: .focusBlock)
        return totalTime
    }

    /// Get all stored sessions (for analytics)
    func getAllFocusSessions() async throws -> [FocusSession] {
        return cachedSessions
    }

    /// Convert completed FocusBlock to FocusSession (called when block is stopped)
    func recordCompletedFocusBlock(_ focusBlock: FocusBlock, actualDuration: TimeInterval, completionRate: Double = 1.0, breaksTaken: Int = 0, distractions: Int = 0) async throws {
        let intensity = estimateIntensity(from: focusBlock.type, duration: actualDuration)

        let session = FocusSession(
            id: focusBlock.id,
            startTime: focusBlock.startTime,
            endTime: focusBlock.startTime.addingTimeInterval(actualDuration),
            duration: actualDuration,
            type: convertFocusBlockTypeToSessionType(focusBlock.type),
            intensity: intensity,
            completionRate: completionRate,
            breaksTaken: breaksTaken,
            distractions: distractions
        )

        try await storeFocusSession(session)
        AppLogger.success("[FOCUS_SESSION] ✅ Recorded completed focus block: '\(focusBlock.title)' as session", category: .focusBlock)
    }

    // MARK: - Private Methods

    private func loadCachedSessions() {
        // Note: Persistence disabled - FocusSession needs Codable support
        // In a full implementation, would load from UserDefaults here
        AppLogger.info("[FOCUS_SESSION] Starting with empty session cache (persistence disabled)", category: .focusBlock)
    }

    private func saveCachedSessions() {
        // Note: Persistence disabled - FocusSession needs Codable support
        // In a full implementation, would save to UserDefaults here
        AppLogger.debug("[FOCUS_SESSION] Session save skipped (persistence disabled)", category: .focusBlock)
    }

    private func cleanupOldSessions() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -StorageConstants.maxStorageDays, to: Date()) ?? Date()
        let originalCount = cachedSessions.count

        cachedSessions.removeAll { $0.startTime < cutoffDate }

        if cachedSessions.count < originalCount {
            AppLogger.info("[FOCUS_SESSION] Cleaned up \(originalCount - cachedSessions.count) old sessions", category: .focusBlock)
        }
    }

    private func convertFocusBlockTypeToSessionType(_ blockType: FocusBlockType) -> FocusSessionType {
        switch blockType {
        case .deepWork:
            return .deepWork
        case .meeting:
            return .planning // Meetings often involve planning
        case .creative:
            return .creative
        case .admin:
            return .writing // Admin work often involves writing
        case .learning:
            return .learning
        case .exercise:
            return .meditation // Physical exercise as recovery/music
        case .recovery:
            return .meditation // Recovery activities as music
        }
    }

    private func estimateIntensity(from blockType: FocusBlockType, duration: TimeInterval) -> Double {
        // Estimate intensity based on block type and duration
        let baseIntensity: Double
        switch blockType {
        case .deepWork:
            baseIntensity = 8.0
        case .meeting:
            baseIntensity = 6.0
        case .creative:
            baseIntensity = 7.0
        case .admin:
            baseIntensity = 4.0
        case .learning:
            baseIntensity = 7.5
        case .exercise:
            baseIntensity = 5.0
        case .recovery:
            baseIntensity = 2.0
        }

        // Adjust for duration (longer sessions may be less intense)
        let durationMinutes = duration / 60
        let durationFactor = durationMinutes > 120 ? 0.8 : 1.0 // Reduce intensity for sessions longer than 2 hours

        return min(10.0, baseIntensity * durationFactor)
    }
}

// Note: If Codable support is needed for FocusSession, it should be added
// to the original struct definition in NeuralResourceCalculator.swift