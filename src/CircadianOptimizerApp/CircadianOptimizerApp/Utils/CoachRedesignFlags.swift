import Foundation

// MARK: - Coach Redesign Flags
/// Switches for the "pocket health coach" redesign (Dec 2026).
///
/// Nothing behind these switches has been deleted. To bring an old feature back,
/// flip its switch and rebuild.
enum CoachRedesignFlags {
    /// Family Mode: the Family tab, CloudKit family sync and push subscriptions,
    /// invites, challenges and nudges. Off because it wrote family members'
    /// health data to the CloudKit public database.
    static let familyModeEnabled = false

    /// XP levels, streaks, level-up and achievement celebrations.
    static let gamificationVisible = false

    /// Bottom bar shows only Today and Patterns. Profile and settings open from
    /// the gear button in the top-right corner.
    static let simplifiedNavigation = true

    /// The new 3-step onboarding (value, wake time + Apple Health, first micro-habit)
    /// replaces the long legacy onboarding for new users.
    static let coachOnboardingEnabled = true

    /// Do not pop up the location permission on its own (for example when Today opens).
    /// People can still turn location on from Settings.
    static let autoPromptLocation = false

    /// Today's hero card shows the current phase of the day and a gentle suggestion
    /// instead of energy percentages ("0% Energy", "critically drained").
    static let quietEnergyNumbers = true
}
