import Foundation
import SwiftUI

// MARK: - Simplified Activity Energy Baselines View Model
class SimplifiedActivityEnergyBaselinesViewModel: ObservableObject {
    @Published var canSave = false

    private let userPreferencesManager = UserPreferencesManager.shared
    private var baselines: [String: ActivityFatigueBaseline] = [:]

    var selectedActivities: [FocusBlockType] {
        // Get the 3 selected high-energy activities
        let selectedIds = userPreferencesManager.highEnergyActivities
        return FocusBlockType.allCases.filter { activity in
            selectedIds.contains(activity.rawValue)
        }
    }

    init() {
        loadExistingBaselines()
    }

    func loadExistingBaselines() {
        for activity in selectedActivities {
            if let existingBaseline = userPreferencesManager.getActivityFatigueBaseline(activity.rawValue) {
                baselines[activity.rawValue] = existingBaseline
            } else {
                baselines[activity.rawValue] = ActivityFatigueBaseline(
                    activityId: activity.rawValue,
                    maxBlocksBeforeFatigue: "3-4",
                    customAnswer: ""
                )
            }
        }
        updateCanSave()
    }

    func getBaseline(for activity: FocusBlockType) -> ActivityFatigueBaseline {
        return baselines[activity.rawValue] ?? ActivityFatigueBaseline(
            activityId: activity.rawValue,
            maxBlocksBeforeFatigue: "3-4",
            customAnswer: ""
        )
    }

    func updateBaseline(for activity: FocusBlockType, baseline: ActivityFatigueBaseline) {
        baselines[activity.rawValue] = baseline
        userPreferencesManager.saveActivityFatigueBaseline(
            activityId: activity.rawValue,
            baseline: baseline
        )
        updateCanSave()
    }

    private func updateCanSave() {
        // Only require duration selection (simplified)
        canSave = selectedActivities.allSatisfy { activity in
            let baseline = baselines[activity.rawValue] ?? ActivityFatigueBaseline(activityId: activity.rawValue)
            return !baseline.maxBlocksBeforeFatigue.isEmpty
        }
    }

    func saveAndDismiss() {
        for (activityId, baseline) in baselines {
            userPreferencesManager.saveActivityFatigueBaseline(
                activityId: activityId,
                baseline: baseline
            )
        }
    }
}

// MARK: - Dopamine Onboarding View Model
class DopamineOnboardingViewModel: ObservableObject {
    @Published var baseline = DopamineBaseline()
    @Published var canSave = false

    private let userPreferencesManager = UserPreferencesManager.shared

    init() {
        loadExistingBaseline()
    }

    func loadExistingBaseline() {
        if let existing = userPreferencesManager.getDopamineBaseline() {
            baseline = existing
        }
        updateCanSave()
    }

    func updateExerciseSensitivity(_ value: String) {
        baseline.exerciseSensitivity = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateWinnerEffectSensitivity(_ value: String) {
        baseline.winnerEffectSensitivity = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    func updateNoveltySeeking(_ value: String) {
        baseline.noveltySeeking = value
        // Save immediately to persist user's selection
        userPreferencesManager.saveDopamineBaseline(baseline)
        updateCanSave()
    }

    private func updateCanSave() {
        canSave = !baseline.exerciseSensitivity.isEmpty &&
                 !baseline.winnerEffectSensitivity.isEmpty &&
                 !baseline.noveltySeeking.isEmpty
    }

    func saveAndDismiss() {
        userPreferencesManager.saveDopamineBaseline(baseline)

        AppLogger.info(
            "✅ Dopamine baseline saved: exerciseSensitivity=\(baseline.exerciseSensitivity), winnerEffectSensitivity=\(baseline.winnerEffectSensitivity), noveltySeeking=\(baseline.noveltySeeking)",
            category: .energy
        )

        updateCanSave()
    }
}

