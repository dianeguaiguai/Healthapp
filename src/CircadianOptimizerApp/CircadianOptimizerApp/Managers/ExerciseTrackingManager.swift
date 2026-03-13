import Foundation
import SwiftUI

// MARK: - Exercise Tracking Manager
/// Handles storage and retrieval of exercise sessions with intensity classification
class ExerciseTrackingManager: ObservableObject {
    // MARK: - Singleton
    static let shared = ExerciseTrackingManager()
    
    // MARK: - Published Properties
    @Published private(set) var exerciseSessions: [ExerciseSession] = []
    
    // MARK: - Constants
    private let saveKey = "exerciseSessions.v1"
    private let maxStorageDays = 90 // Keep 90 days of exercise sessions
    
    // MARK: - Initialization
    private init() {
        loadExerciseSessions()
        cleanupOldSessions()
    }
    
    // MARK: - Public Methods
    
    /// Add a new exercise session
    /// ✅ FIX: Preserves intensity durations when replacing existing sessions to prevent data loss
    func addExerciseSession(_ session: ExerciseSession) {
        // If replacing an existing session, preserve intensity durations if new session has none
        if let workoutId = session.healthKitWorkoutId {
            if let existingSession = exerciseSessions.first(where: { $0.healthKitWorkoutId == workoutId }) {
                // Preserve durations if new session has no intensity data but existing session does
                let finalSession: ExerciseSession
                if session.moderateDuration == 0 && session.vigorousDuration == 0 &&
                   (existingSession.moderateDuration > 0 || existingSession.vigorousDuration > 0) {
                    // New session has no intensity data, preserve existing durations
                    finalSession = ExerciseSession(
                        id: session.id,
                        startDate: session.startDate,
                        duration: session.duration,
                        intensity: session.intensity,
                        averageHeartRate: session.averageHeartRate ?? existingSession.averageHeartRate,
                        activityType: session.activityType ?? existingSession.activityType,
                        source: session.source,
                        healthKitWorkoutId: workoutId,
                        moderateDuration: existingSession.moderateDuration,
                        vigorousDuration: existingSession.vigorousDuration
                    )
                    AppLogger.info("[EXERCISE_TRACKING] 🔄 Preserving intensity durations for workout \(workoutId): M=\(existingSession.moderateDurationMinutes)m, V=\(existingSession.vigorousDurationMinutes)m", category: .health)
                } else if session.moderateDuration > 0 || session.vigorousDuration > 0 {
                    // New session has valid intensity data, use it (but log the replacement)
                    finalSession = session
                    AppLogger.info("[EXERCISE_TRACKING] 🔄 Replacing session with workoutId \(workoutId) - old: M=\(existingSession.moderateDurationMinutes)m, V=\(existingSession.vigorousDurationMinutes)m, new: M=\(session.moderateDurationMinutes)m, V=\(session.vigorousDurationMinutes)m", category: .health)
                } else {
                    // Both have no data, just use new session
                    finalSession = session
                }
                
                exerciseSessions.removeAll { $0.healthKitWorkoutId == workoutId }
                exerciseSessions.append(finalSession)
            } else {
                // New session, just add it
                exerciseSessions.append(session)
            }
        } else {
            // No HealthKit ID, just add it
            exerciseSessions.append(session)
        }
        
        exerciseSessions.sort { $0.startDate > $1.startDate } // Most recent first
        saveExerciseSessions()
        
        // Store in historical database (only at start hour to match chart logic)
        // ✅ NEW: Store intensity durations in CloudKit for data preservation on reinstall
        HistoricalHealthDataManager.shared.storeExerciseAction(
            date: session.startDate, 
            duration: session.durationMinutes,
            moderateDuration: session.moderateDurationMinutes > 0 ? session.moderateDurationMinutes : nil,  // ✅ NEW: Only store if > 0
            vigorousDuration: session.vigorousDurationMinutes > 0 ? session.vigorousDurationMinutes : nil  // ✅ NEW: Only store if > 0
        )
        
        AppLogger.info("[EXERCISE_TRACKING] ✅ Added exercise session: \(session.durationMinutes)min \(session.intensity.displayName) at \(DateFormatterCache.shortTime.string(from: session.startDate))", category: .health)
    }
    
    /// Get exercise sessions for a specific week
    /// - Parameter date: Any date within the week
    /// - Returns: Array of exercise sessions for that week
    func getExerciseSessions(for date: Date) -> [ExerciseSession] {
        let calendar = Calendar.current
        let weekStart = getWeekStart(for: date)
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        
        return exerciseSessions.filter { session in
            session.startDate >= weekStart && session.startDate < weekEnd
        }
    }
    
    /// Get weekly progress for a specific date
    /// - Parameter date: Any date within the week
    /// - Returns: WeeklyExerciseProgress for that week
    func getWeeklyProgress(for date: Date) -> WeeklyExerciseProgress {
        let sessions = getExerciseSessions(for: date)
        let weekStart = getWeekStart(for: date)
        
        var moderateMinutes = 0
        var vigorousMinutes = 0
        
        for session in sessions {
            // ✅ FIX: Use stored intensity durations instead of classifying by dominant intensity
            moderateMinutes += session.moderateDurationMinutes
            vigorousMinutes += session.vigorousDurationMinutes
        }
        
        return WeeklyExerciseProgress(
            weekStartDate: weekStart,
            moderateMinutes: moderateMinutes,
            vigorousMinutes: vigorousMinutes
        )
    }
    
    /// Get current week's progress
    func getCurrentWeekProgress() -> WeeklyExerciseProgress {
        return getWeeklyProgress(for: Date())
    }
    
    /// Get all exercise sessions (for debugging/testing)
    func getAllSessions() -> [ExerciseSession] {
        return exerciseSessions
    }
    
    /// Delete an exercise session
    func deleteExerciseSession(_ session: ExerciseSession) {
        exerciseSessions.removeAll { $0.id == session.id }
        saveExerciseSessions()
        AppLogger.info("[EXERCISE_TRACKING] 🗑️ Deleted exercise session", category: .health)
    }
    
    // MARK: - Private Methods
    
    /// Get the start of the calendar week (Monday)
    private func getWeekStart(for date: Date) -> Date {
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: date)
    }
    
    /// Load exercise sessions from UserDefaults
    private func loadExerciseSessions() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.info("[EXERCISE_TRACKING] No saved exercise sessions found", category: .health)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            exerciseSessions = try decoder.decode([ExerciseSession].self, from: data)
            exerciseSessions.sort { $0.startDate > $1.startDate } // Most recent first
            AppLogger.info("[EXERCISE_TRACKING] ✅ Loaded \(exerciseSessions.count) exercise sessions", category: .health)
        } catch {
            AppLogger.error("[EXERCISE_TRACKING] ❌ Failed to load exercise sessions: \(error.localizedDescription)", category: .health)
            exerciseSessions = []
        }
    }
    
    /// Save exercise sessions to UserDefaults
    private func saveExerciseSessions() {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(exerciseSessions)
            UserDefaults.standard.set(data, forKey: saveKey)
        } catch {
            AppLogger.error("[EXERCISE_TRACKING] ❌ Failed to save exercise sessions: \(error.localizedDescription)", category: .health)
        }
    }
    
    /// Remove exercise sessions older than maxStorageDays
    private func cleanupOldSessions() {
        let calendar = Calendar.current
        let cutoffDate = calendar.date(byAdding: .day, value: -maxStorageDays, to: Date()) ?? Date()
        
        let initialCount = exerciseSessions.count
        exerciseSessions.removeAll { $0.startDate < cutoffDate }
        
        if exerciseSessions.count < initialCount {
            saveExerciseSessions()
            AppLogger.info("[EXERCISE_TRACKING] 🧹 Cleaned up \(initialCount - exerciseSessions.count) old exercise sessions", category: .health)
        }
    }
}

