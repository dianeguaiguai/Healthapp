import SwiftUI
import Foundation

/// Manages recovery credit calculation based on recent recovery sessions
/// Integrates with existing RecoveryTrackingService to provide 0-1 recovery scores
class RecoveryManager: ObservableObject {
    @ObservedObject private var recoveryTrackingService = RecoveryTrackingService()

    /// Calculate current recovery credit (0.0 = no recent recovery, 1.0 = excellent recent recovery)
    func calculateRecoveryCredit() -> Double {
        // Look at recovery sessions from the last 4 hours
        let recentCutoff = Date().addingTimeInterval(-4 * 3600)

        let recentRecoveries = recoveryTrackingService.recoveryHistory.filter { session in
            let sessionTime = session.completedAt ?? session.suggestedAt
            return sessionTime >= recentCutoff
        }

        guard !recentRecoveries.isEmpty else {
            return 0.0 // No recent recovery
        }

        // Calculate average effectiveness of recent recovery sessions
        let effectivenessRatings = recentRecoveries.compactMap { $0.effectivenessRating }

        guard !effectivenessRatings.isEmpty else {
            // Recovery sessions exist but no effectiveness ratings yet
            return 0.3 // Modest credit for attempting recovery
        }

        let avgEffectiveness = Double(effectivenessRatings.reduce(0, +)) / Double(effectivenessRatings.count)

        // Convert 1-5 star rating to 0-1 credit with time decay
        let baseCredit = (avgEffectiveness - 1.0) / 4.0 // Convert 1-5 to 0-1

        // Apply time decay - more recent recovery is worth more
        let timeDecay = calculateTimeDecay(for: recentRecoveries)

        let finalCredit = min(1.0, baseCredit * timeDecay * 1.2) // Slight boost for good recovery

        AppLogger.debug("🌱 Recovery credit calculation - Recent sessions: \(recentRecoveries.count), Avg effectiveness: \(String(format: "%.1f", avgEffectiveness)), Time decay: \(String(format: "%.2f", timeDecay)), Final credit: \(String(format: "%.2f", finalCredit))", category: .recovery)

        return finalCredit
    }

    /// Get recovery credit as energy boost factor (0.0 = no boost, 1.0 = maximum boost)
    func getRecoveryEnergyBoost() -> Double {
        return calculateRecoveryCredit()
    }

    /// Update recovery credit when user completes a recovery session
    func updateAfterRecoverySession(_ session: RecoverySession) {
        // The RecoveryTrackingService already handles the session tracking,
        // this manager just calculates the credit based on that data
        AppLogger.info("🌱 Recovery session completed, recalculating credit", category: .recovery)
    }

    // MARK: - Private Helper Methods

    private func calculateTimeDecay(for sessions: [RecoverySession]) -> Double {
        let now = Date()

        let timeFactors = sessions.map { session in
            let sessionTime = session.completedAt ?? session.suggestedAt
            let hoursAgo = now.timeIntervalSince(sessionTime) / 3600.0

            // Linear decay over 4 hours: 1.0 at 0 hours ago, 0.5 at 4 hours ago
            return max(0.5, 1.0 - (hoursAgo / 8.0))
        }

        // Return average time decay factor
        return timeFactors.reduce(0, +) / Double(timeFactors.count)
    }
}