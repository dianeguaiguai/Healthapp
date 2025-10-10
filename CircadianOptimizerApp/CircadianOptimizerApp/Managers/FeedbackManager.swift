import Foundation
import SwiftUI

// MARK: - Feedback Manager

/// Manages energy feedback submission and tracking
///
/// Responsibilities:
/// - Track completed blocks awaiting feedback
/// - Submit focus block feedback
/// - Submit quick check-in feedback
/// - Coordinate with EnergyProfileManager for updates
/// - Manage feedback trigger for UI updates
class FeedbackManager: ObservableObject {

    // MARK: - Published Properties

    /// Increments when a block is stopped to trigger feedback check
    @Published var feedbackTrigger: Int = 0

    // MARK: - Dependencies

    private var focusBlockManager: FocusBlockManager?
    private var energyProfileManager: EnergyProfileManager?
    private var energyScoringEngine: EnergyScoringEngine?

    // MARK: - Initialization

    init() {
        // Dependencies will be set after initialization
    }

    // MARK: - Feedback Submission

    /// Submit energy feedback for a focus block
    func submitEnergyFeedback(
        for blockId: UUID,
        energyLevel: Int,
        performanceScore: Int? = nil,
        contextTags: [FocusBlockManager.ContextTag]
    ) {
        guard let focusBlockManager = focusBlockManager,
              let energyProfileManager = energyProfileManager,
              let energyScoringEngine = energyScoringEngine else {
            AppLogger.error("FeedbackManager dependencies not set", category: .feedback)
            return
        }

        // Find the block
        guard let index = focusBlockManager.focusBlocks.firstIndex(where: { $0.id == blockId }) else {
            AppLogger.error("Block not found for feedback: \(blockId)", category: .feedback)
            return
        }

        let block = focusBlockManager.focusBlocks[index]
        let hour = Calendar.current.component(.hour, from: block.startTime)

        // Log feedback submission
        AppLogger.info("FEEDBACK SUBMITTED", category: .feedback)
        AppLogger.debug("Block: \(block.title) @ \(hour):00", category: .feedback)
        AppLogger.debug("Energy: \(energyLevel)/5, Performance: \(performanceScore ?? 0)/5", category: .feedback)

        // Update focus block
        focusBlockManager.focusBlocks[index].reportedEnergyLevel = energyLevel
        focusBlockManager.focusBlocks[index].contextTags = contextTags
        focusBlockManager.focusBlocks[index].feedbackSubmittedAt = Date()
        
        // Trigger save and UI update
        focusBlockManager.triggerSave()
        DispatchQueue.main.async {
            focusBlockManager.objectWillChange.send()
            
            // Post notification for GoalManager to check baseline establishment
            AppLogger.debug("Posting FocusBlocksChanged notification from FeedbackManager", category: .goals)
            NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)
        }

        // Create comprehensive FeedbackDataPoint
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: block.actualDuration ?? block.duration,
            contextTags: contextTags,
            performanceScore: performanceScore,
            source: .focusBlock
        )

        // Update energy profiles
        energyProfileManager.updateEnergyProfile(for: hour, with: dataPoint)
        energyProfileManager.updateActivityEnergyProfile(
            for: block.type,
            hour: hour,
            dataPoint: dataPoint
        )

        // Invalidate caches
        energyScoringEngine.invalidateCache(for: hour)
        energyScoringEngine.invalidateActivityCache(for: block.type, hour: hour)
        energyScoringEngine.invalidateLearningStage()

        // Award XP for completing focus block
        let xpSystem = XPLevelSystem.shared
        let duration = block.actualDuration ?? block.duration
        let isQualityBlock = duration >= TimeInterval(15 * 60) // 15+ minutes

        if isQualityBlock {
            xpSystem.addXP(
                XPLevelSystem.XPSource.qualityFocusBlock.xpValue,
                source: .qualityFocusBlock,
                description: "Completed quality focus block"
            )
            AppLogger.debug("Awarded \(XPLevelSystem.XPSource.qualityFocusBlock.xpValue) XP for quality focus block", category: .feedback)
        } else {
            xpSystem.addXP(
                XPLevelSystem.XPSource.focusBlock.xpValue,
                source: .focusBlock,
                description: "Completed focus block"
            )
            AppLogger.debug("Awarded \(XPLevelSystem.XPSource.focusBlock.xpValue) XP for focus block", category: .feedback)
        }

        // Record streak activity
        StreakManager.shared.recordActivity()

        AppLogger.success("Feedback processed successfully", category: .feedback)
    }

    /// Submit quick energy check-in (without focus block)
    func submitQuickCheckIn(energyLevel: Int) {
        guard let energyProfileManager = energyProfileManager,
              let energyScoringEngine = energyScoringEngine else {
            AppLogger.error("FeedbackManager dependencies not set", category: .feedback)
            return
        }

        let hour = Calendar.current.component(.hour, from: Date())

        // Create FeedbackDataPoint for check-in
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .quickCheckIn
        )

        // Update energy profile (only general, not activity-specific)
        energyProfileManager.updateEnergyProfile(for: hour, with: dataPoint)

        // Invalidate caches
        energyScoringEngine.invalidateCache(for: hour)
        energyScoringEngine.invalidateLearningStage()

        AppLogger.info("Quick check-in submitted: \(energyLevel)/5 at \(hour):00", category: .feedback)
    }

    /// Get completed blocks awaiting feedback
    ///
    /// Filters out blocks if there's an active session running to avoid UI conflicts.
    /// Feedback will be available once the active session completes.
    func getCompletedBlocksAwaitingFeedback() -> [FocusBlockManager.FocusBlock] {
        guard let focusBlockManager = focusBlockManager else { return [] }

        // Don't return feedback candidates if there's an active session
        // This prevents showing feedback widgets/modals during active work
        if focusBlockManager.getActiveBlock() != nil {
            return []
        }

        let now = Date()
        return focusBlockManager.focusBlocks.filter { block in
            let blockEndTime = block.actualEndTime
            return blockEndTime <= now &&
                   now.timeIntervalSince(blockEndTime) < AppConstants.Duration.oneHour &&
                   block.reportedEnergyLevel == nil  // Only show blocks that haven't had feedback submitted or skipped
        }
    }

    /// Mark feedback as skipped for a block (so it doesn't appear again)
    func skipFeedback(for blockId: UUID) {
        guard let focusBlockManager = focusBlockManager else {
            AppLogger.error("FeedbackManager dependencies not set", category: .feedback)
            return
        }

        // Find the block
        guard let index = focusBlockManager.focusBlocks.firstIndex(where: { $0.id == blockId }) else {
            AppLogger.warning("Block not found for skip: \(blockId)", category: .feedback)
            return
        }

        // Set reportedEnergyLevel to a sentinel value (0) to mark as "feedback skipped"
        // This prevents the block from appearing in the feedback queue again
        focusBlockManager.focusBlocks[index].reportedEnergyLevel = 0
        focusBlockManager.focusBlocks[index].feedbackSubmittedAt = Date()
        
        // Trigger save and UI update
        focusBlockManager.triggerSave()
        DispatchQueue.main.async {
            focusBlockManager.objectWillChange.send()
        }

        AppLogger.info("Feedback skipped for block: \(focusBlockManager.focusBlocks[index].title)", category: .feedback)
    }

    /// Trigger feedback check (called when block is stopped)
    func triggerFeedbackCheck() {
        feedbackTrigger += 1
    }

    // MARK: - Dependency Injection

    func setDependencies(
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyProfileManager,
        energyScoringEngine: EnergyScoringEngine
    ) {
        self.focusBlockManager = focusBlockManager
        self.energyProfileManager = energyProfileManager
        self.energyScoringEngine = energyScoringEngine
    }
}
