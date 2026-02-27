import Foundation
import UserNotifications

// MARK: - Challenge Notification Service
/// Manages notifications for family challenge updates and completions
class ChallengeNotificationService {
    static let shared = ChallengeNotificationService()
    
    private static let notifiedCompletionsKey = "notifiedChallengeCompletions"
    private static let notifiedMilestonesKey = "notifiedChallengeMilestones"
    
    private init() {}
    
    // MARK: - Deduplication
    
    private func hasNotifiedCompletion(for challengeId: String) -> Bool {
        let set = UserDefaults.standard.stringArray(forKey: Self.notifiedCompletionsKey) ?? []
        return set.contains(challengeId)
    }
    
    private func markCompletionNotified(for challengeId: String) {
        var set = UserDefaults.standard.stringArray(forKey: Self.notifiedCompletionsKey) ?? []
        if !set.contains(challengeId) { set.append(challengeId) }
        UserDefaults.standard.set(set, forKey: Self.notifiedCompletionsKey)
    }
    
    private func hasNotifiedMilestone(challengeId: String, milestone: Int) -> Bool {
        let key = "\(challengeId)-\(milestone)"
        let set = UserDefaults.standard.stringArray(forKey: Self.notifiedMilestonesKey) ?? []
        return set.contains(key)
    }
    
    private func markMilestoneNotified(challengeId: String, milestone: Int) {
        let key = "\(challengeId)-\(milestone)"
        var set = UserDefaults.standard.stringArray(forKey: Self.notifiedMilestonesKey) ?? []
        if !set.contains(key) { set.append(key) }
        UserDefaults.standard.set(set, forKey: Self.notifiedMilestonesKey)
    }
    
    /// Clear tracking for a deleted challenge
    func clearNotificationTracking(for challengeId: String) {
        var completions = UserDefaults.standard.stringArray(forKey: Self.notifiedCompletionsKey) ?? []
        completions.removeAll { $0 == challengeId }
        UserDefaults.standard.set(completions, forKey: Self.notifiedCompletionsKey)
        
        var milestones = UserDefaults.standard.stringArray(forKey: Self.notifiedMilestonesKey) ?? []
        milestones.removeAll { $0.hasPrefix("\(challengeId)-") }
        UserDefaults.standard.set(milestones, forKey: Self.notifiedMilestonesKey)
    }
    
    // MARK: - Challenge Completion
    
    /// Notify when a challenge is completed (fires only once per challenge)
    func notifyChallengeCompletion(_ challenge: FamilyChallenge) {
        guard !hasNotifiedCompletion(for: challenge.id) else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "🎉 Challenge Complete!"
        content.body = "\(challenge.title) has been completed!"
        content.sound = .default
        content.badge = 1
        
        let request = UNNotificationRequest(
            identifier: "challenge-complete-\(challenge.id)",
            content: content,
            trigger: nil
        )
        
        markCompletionNotified(for: challenge.id)
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[ChallengeNotifications] Failed to send completion notification: \(error)", category: .general)
            }
        }
    }
    
    /// Notify when challenge progress is updated
    func notifyChallengeProgress(_ challenge: FamilyChallenge, progress: Double) {
        // Competitive challenges never "complete" based on progress
        if challenge.isCompetitive { return }
        
        if progress >= 1.0 {
            notifyChallengeCompletion(challenge)
            return
        }
        
        let milestones: [Double] = [0.25, 0.50, 0.75]
        if let milestone = milestones.first(where: { progress >= $0 && progress < $0 + 0.05 }) {
            let percentage = Int(milestone * 100)
            guard !hasNotifiedMilestone(challengeId: challenge.id, milestone: percentage) else { return }
            
            let content = UNMutableNotificationContent()
            content.title = "Challenge Progress"
            content.body = "\(challenge.title) is \(percentage)% complete!"
            content.sound = .default
            
            let request = UNNotificationRequest(
                identifier: "challenge-progress-\(challenge.id)-\(percentage)",
                content: content,
                trigger: nil
            )
            
            markMilestoneNotified(challengeId: challenge.id, milestone: percentage)
            
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    AppLogger.error("[ChallengeNotifications] Failed to send progress notification: \(error)", category: .general)
                }
            }
        }
    }
    
    /// Notify when a new challenge is created
    func notifyNewChallenge(_ challenge: FamilyChallenge) {
        let content = UNMutableNotificationContent()
        content.title = "New Family Challenge"
        content.body = "\(challenge.emoji) \(challenge.title)"
        content.sound = .default
        content.badge = 1
        
        let request = UNNotificationRequest(
            identifier: "challenge-new-\(challenge.id)",
            content: content,
            trigger: nil
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[ChallengeNotifications] Failed to send new challenge notification: \(error)", category: .general)
            }
        }
    }
}







