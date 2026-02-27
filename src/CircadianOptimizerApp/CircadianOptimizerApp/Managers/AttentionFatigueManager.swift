import SwiftUI
import Foundation

/// Manages real-time attention fatigue tracking based on focus sessions and breaks
/// Integrates with existing AttentionFatigueState model to provide 0-1 fatigue scores
class AttentionFatigueManager: ObservableObject {
    @Published var currentState = AttentionFatigueState(timestamp: Date())

    private let saveKey = "attentionFatigueState.v1"

    init() {
        loadState()
        checkDailyReset()
    }

    /// Update fatigue state after a focus session completes
    func updateFatigueAfterSession(focusBlock: FocusBlock) {
        currentState.addBlock(for: focusBlock.type.rawValue, duration: Int(focusBlock.duration / 60))

        // Add time since session started to break timer
        currentState.timeSinceLastBreak += Int(focusBlock.duration / 60)

        // Calculate new fatigue level
        calculateCurrentFatigue()

        // Save state
        saveState()

        AppLogger.debug("📊 Updated attention fatigue after \(focusBlock.type.rawValue) session: \(String(format: "%.2f", currentState.currentFatigue))", category: .energy)
    }

    /// Calculate current attention fatigue level (0.0 = fresh, 1.0 = completely fatigued)
    @discardableResult
    func calculateCurrentFatigue() -> Double {
        // Session-based fatigue: each focus session adds 15% fatigue (max 80%)
        let totalSessions = currentState.blocksByActivity.values.reduce(0, +)
        let sessionFatigue = min(Double(totalSessions) * 0.15, 0.8)

        // Time-based fatigue: longer time since break = more fatigue (max 60%)
        // 2 hours without break = 60% fatigue
        let timeFatigue = min(Double(currentState.timeSinceLastBreak) / 120.0, 0.6)

        let newFatigue = min(sessionFatigue + timeFatigue, 1.0)

        // Use async to avoid "Publishing changes from within view updates" warning
        DispatchQueue.main.async { [weak self] in
            self?.currentState.currentFatigue = newFatigue
        }

        return newFatigue
    }

    /// Get current fatigue level without triggering state updates (safe for view calculations)
    private func getCurrentFatigueWithoutUpdate() -> Double {
        // Session-based fatigue: each focus session adds 15% fatigue (max 80%)
        let totalSessions = currentState.blocksByActivity.values.reduce(0, +)
        let sessionFatigue = min(Double(totalSessions) * 0.15, 0.8)

        // Time-based fatigue: longer time since break = more fatigue (max 60%)
        // 2 hours without break = 60% fatigue
        let timeFatigue = min(Double(currentState.timeSinceLastBreak) / 120.0, 0.6)

        return min(sessionFatigue + timeFatigue, 1.0)
    }

    /// Record when user takes a break to reduce fatigue
    func recordBreak(duration: TimeInterval) {
        // Break reduces time-since-last-break counter
        let breakMinutes = Int(duration / 60)
        currentState.timeSinceLastBreak = max(0, currentState.timeSinceLastBreak - breakMinutes)

        // Recalculate fatigue after break
        calculateCurrentFatigue()
        saveState()

        AppLogger.debug("🌱 Recorded break of \(breakMinutes) minutes, fatigue now: \(String(format: "%.2f", currentState.currentFatigue))", category: .energy)
    }

    /// Get fatigue level as energy reduction factor (0.0 = no reduction, 1.0 = maximum reduction)
    func getFatigueEnergyImpact() -> Double {
        return getCurrentFatigueWithoutUpdate()
    }

    // MARK: - Private Helper Methods

    private func checkDailyReset() {
        let calendar = Calendar.current
        let lastUpdate = currentState.timestamp

        if !calendar.isDate(lastUpdate, inSameDayAs: Date()) {
            // New day - reset counters
            currentState.resetDailyCount()
            currentState.timestamp = Date()
            saveState()

            AppLogger.info("🗓️ Daily attention fatigue reset", category: .energy)
        }
    }

    private func saveState() {
        if let encoded = try? JSONEncoder().encode(currentState) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }

    private func loadState() {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let decoded = try? JSONDecoder().decode(AttentionFatigueState.self, from: data) else {
            return
        }
        currentState = decoded
    }
}