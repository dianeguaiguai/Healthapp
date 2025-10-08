import Foundation
import SwiftUI

// MARK: - Milestone Manager
/// Tracks streak milestones and manages celebration displays
/// Inspired by Duolingo's achievement system
class MilestoneManager: ObservableObject {
    static let shared = MilestoneManager()

    // MARK: - Published Properties
    @Published var currentMilestone: Milestone?
    @Published var showCelebration: Bool = false

    // MARK: - Milestone Definition
    struct Milestone: Identifiable {
        let id = UUID()
        let days: Int
        let title: String
        let message: String
        let emoji: String
        let badgeColor: Color
        let unlockFeature: String?

        var badgeName: String {
            "milestone_\(days)_days"
        }
    }

    // MARK: - All Milestones
    static let allMilestones: [Milestone] = [
        Milestone(
            days: 3,
            title: "Getting Started!",
            message: "You're building an incredible habit!",
            emoji: "🔰",
            badgeColor: Color(red: 0.8, green: 0.5, blue: 0.2), // Bronze
            unlockFeature: nil
        ),
        Milestone(
            days: 7,
            title: "One Week Warrior!",
            message: "A full week of dedication - you're unstoppable!",
            emoji: "🔥",
            badgeColor: Color(red: 0.75, green: 0.75, blue: 0.75), // Silver
            unlockFeature: "Streak Freeze"
        ),
        Milestone(
            days: 14,
            title: "Two Week Champion!",
            message: "Two weeks of consistency - you're a champion!",
            emoji: "⭐",
            badgeColor: Color(red: 1.0, green: 0.84, blue: 0.0), // Gold
            unlockFeature: nil
        ),
        Milestone(
            days: 30,
            title: "Monthly Master!",
            message: "One month of excellence - you're mastering your energy!",
            emoji: "💎",
            badgeColor: Color(red: 0.4, green: 0.8, blue: 1.0), // Diamond
            unlockFeature: "Advanced Analytics"
        ),
        Milestone(
            days: 100,
            title: "Centurion!",
            message: "100 days of dedication - you're legendary!",
            emoji: "🏆",
            badgeColor: Color(red: 0.9, green: 0.9, blue: 0.95), // Platinum
            unlockFeature: "Hall of Fame"
        )
    ]

    // MARK: - UserDefaults Keys
    private enum Keys {
        static let unlockedMilestones = "unlockedMilestones"
        static let celebratedMilestones = "celebratedMilestones"
    }

    // MARK: - Unlocked Milestones
    var unlockedMilestones: Set<Int> {
        get {
            let array = UserDefaults.standard.array(forKey: Keys.unlockedMilestones) as? [Int] ?? []
            return Set(array)
        }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: Keys.unlockedMilestones)
        }
    }

    // MARK: - Celebrated Milestones (shown celebration)
    private var celebratedMilestones: Set<Int> {
        get {
            let array = UserDefaults.standard.array(forKey: Keys.celebratedMilestones) as? [Int] ?? []
            return Set(array)
        }
        set {
            UserDefaults.standard.set(Array(newValue), forKey: Keys.celebratedMilestones)
        }
    }

    // MARK: - Initialization
    private init() {
        // Check for new milestones on init
        checkForNewMilestones()
    }

    // MARK: - Public Methods

    /// Check if current streak has reached a new milestone
    func checkForNewMilestones() {
        let currentStreak = StreakManager.shared.currentStreak

        // Find the highest milestone reached but not yet celebrated
        let reachedMilestones = MilestoneManager.allMilestones.filter { milestone in
            currentStreak >= milestone.days &&
            !celebratedMilestones.contains(milestone.days)
        }

        if let milestone = reachedMilestones.sorted(by: { $0.days > $1.days }).first {
            // Unlock milestone
            var unlocked = unlockedMilestones
            unlocked.insert(milestone.days)
            unlockedMilestones = unlocked

            // Trigger celebration
            currentMilestone = milestone
            showCelebration = true

            AppLogger.success("🎉 Milestone reached: \(milestone.days) days!", category: .general)
        }
    }

    /// Mark milestone as celebrated (user has seen the celebration)
    func markMilestoneCelebrated(_ milestone: Milestone) {
        var celebrated = celebratedMilestones
        celebrated.insert(milestone.days)
        celebratedMilestones = celebrated

        // Clear current celebration
        currentMilestone = nil
        showCelebration = false

        AppLogger.info("Milestone celebrated: \(milestone.days) days", category: .general)
    }

    /// Get all unlocked milestone badges
    func getUnlockedBadges() -> [Milestone] {
        return MilestoneManager.allMilestones.filter { milestone in
            unlockedMilestones.contains(milestone.days)
        }
    }

    /// Get next milestone to reach
    func getNextMilestone(currentStreak: Int) -> Milestone? {
        return MilestoneManager.allMilestones
            .filter { $0.days > currentStreak }
            .sorted { $0.days < $1.days }
            .first
    }

    /// Get progress to next milestone (0.0 to 1.0)
    func getProgressToNextMilestone(currentStreak: Int) -> Double {
        guard let nextMilestone = getNextMilestone(currentStreak: currentStreak) else {
            // Already at max milestone
            return 1.0
        }

        // Find previous milestone (or 0)
        let previousMilestone = MilestoneManager.allMilestones
            .filter { $0.days <= currentStreak }
            .sorted { $0.days > $1.days }
            .first?.days ?? 0

        let range = Double(nextMilestone.days - previousMilestone)
        let progress = Double(currentStreak - previousMilestone)

        return min(progress / range, 1.0)
    }

    /// Check if a specific milestone is unlocked
    func isMilestoneUnlocked(_ days: Int) -> Bool {
        return unlockedMilestones.contains(days)
    }

    /// Reset all milestones (for testing or user request)
    func resetMilestones() {
        unlockedMilestones = []
        celebratedMilestones = []
        currentMilestone = nil
        showCelebration = false

        AppLogger.info("All milestones reset", category: .general)
    }

    /// Get milestone by days
    static func getMilestone(forDays days: Int) -> Milestone? {
        return allMilestones.first { $0.days == days }
    }
}

// MARK: - Milestone Badge View Component
/// Reusable badge component for displaying unlocked milestones
struct MilestoneBadgeView: View {
    let milestone: MilestoneManager.Milestone
    let isUnlocked: Bool

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(
                        isUnlocked ?
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    milestone.badgeColor,
                                    milestone.badgeColor.opacity(0.7)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ) :
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.gray.opacity(0.3),
                                    Color.gray.opacity(0.2)
                                ]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                    )
                    .frame(width: 60, height: 60)
                    .shadow(
                        color: isUnlocked ? milestone.badgeColor.opacity(0.3) : Color.clear,
                        radius: 10,
                        x: 0,
                        y: 5
                    )

                Text(isUnlocked ? milestone.emoji : "🔒")
                    .font(.system(size: 30))
            }

            VStack(spacing: 2) {
                Text("\(milestone.days) Days")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(isUnlocked ? .primary : .secondary)

                Text(milestone.title.components(separatedBy: "!").first ?? milestone.title)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(width: 80)
    }
}

// MARK: - Preview
struct MilestoneBadgeView_Previews: PreviewProvider {
    static var previews: some View {
        HStack(spacing: 16) {
            MilestoneBadgeView(
                milestone: MilestoneManager.allMilestones[0],
                isUnlocked: true
            )

            MilestoneBadgeView(
                milestone: MilestoneManager.allMilestones[1],
                isUnlocked: true
            )

            MilestoneBadgeView(
                milestone: MilestoneManager.allMilestones[2],
                isUnlocked: false
            )
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
