import Foundation

// MARK: - Quality Configuration
/// Centralized configuration for quality assessment and learning journey thresholds
struct QualityConfiguration {
    static let shared = QualityConfiguration()
    
    // MARK: - Duration Thresholds (in minutes)
    let minimumDurationMinutes: Int = 15
    let highQualityDurationMinutes: Int = 25
    let expertDurationMinutes: Int = 30
    
    // MARK: - Tier Requirements
    let tier1Requirements: TierRequirements
    let tier2Requirements: TierRequirements
    let tier3Requirements: TierRequirements
    
    // MARK: - Progress Calculation Multipliers
    let progressMultipliers: ProgressMultipliers
    
    // MARK: - Stage Requirements
    let stageRequirements: StageRequirements
    
    private init() {
        // Initialize tier requirements
        self.tier1Requirements = TierRequirements(
            blocks: 3,
            hours: 2,
            variety: 1,
            spread: 1
        )
        
        self.tier2Requirements = TierRequirements(
            blocks: 5,
            hours: 3,
            variety: 2,
            spread: 2
        )
        
        self.tier3Requirements = TierRequirements(
            blocks: 8,
            hours: 4,
            variety: 3,
            spread: 3
        )
        
        // Initialize progress calculation multipliers
        self.progressMultipliers = ProgressMultipliers(
            newcomer: NewcomerMultipliers(blocksPerPercent: 33),
            beginner: BeginnerMultipliers(
                baseBlocksPerPercent: 14,
                timeBonusPerHour: 4,
                maxTimeBonus: 20
            ),
            intermediate: IntermediateMultipliers(
                baseBlocksPerPercent: 10,
                timeBonusPerHour: 3,
                maxTimeBonus: 30,
                varietyBonusPerType: 5,
                maxVarietyBonus: 20
            ),
            advanced: AdvancedMultipliers(
                baseBlocksRange: 20...50,
                timeBonusPerHour: 2,
                maxTimeBonus: 25,
                varietyBonusPerType: 4,
                maxVarietyBonus: 25,
                spreadBonusPerDay: 3,
                maxSpreadBonus: 25
            ),
            expert: ExpertMultipliers(blocksPerPercent: 2)
        )
        
        // Initialize stage requirements
        self.stageRequirements = StageRequirements(
            intermediate: IntermediateStageRequirements(
                minBlocks: 10,
                minHours: 5
            )
        )
    }
}

// MARK: - Supporting Structures

struct TierRequirements {
    let blocks: Int
    let hours: Int
    let variety: Int
    let spread: Int
}

struct ProgressMultipliers {
    let newcomer: NewcomerMultipliers
    let beginner: BeginnerMultipliers
    let intermediate: IntermediateMultipliers
    let advanced: AdvancedMultipliers
    let expert: ExpertMultipliers
}

struct NewcomerMultipliers {
    let blocksPerPercent: Int
}

struct BeginnerMultipliers {
    let baseBlocksPerPercent: Int
    let timeBonusPerHour: Int
    let maxTimeBonus: Int
}

struct IntermediateMultipliers {
    let baseBlocksPerPercent: Int
    let timeBonusPerHour: Int
    let maxTimeBonus: Int
    let varietyBonusPerType: Int
    let maxVarietyBonus: Int
}

struct AdvancedMultipliers {
    let baseBlocksRange: ClosedRange<Int>
    let timeBonusPerHour: Int
    let maxTimeBonus: Int
    let varietyBonusPerType: Int
    let maxVarietyBonus: Int
    let spreadBonusPerDay: Int
    let maxSpreadBonus: Int
}

struct ExpertMultipliers {
    let blocksPerPercent: Int
}

struct StageRequirements {
    let intermediate: IntermediateStageRequirements
}

struct IntermediateStageRequirements {
    let minBlocks: Int
    let minHours: Int
}
