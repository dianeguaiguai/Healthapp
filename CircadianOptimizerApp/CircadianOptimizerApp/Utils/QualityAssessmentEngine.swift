import Foundation

// MARK: - Quality Assessment Engine
/// Provides quality assessment for focus blocks to ensure meaningful baseline establishment

struct QualityAssessmentEngine {
    
    // MARK: - Quality Thresholds
    
    /// Minimum duration for a focus block to be considered quality (in minutes)
    static let minimumDurationMinutes = 15
    
    /// Minimum duration for high-quality focus blocks (in minutes)
    static let highQualityDurationMinutes = 25
    
    /// Minimum duration for expert-level focus blocks (in minutes)
    static let expertDurationMinutes = 30
    
    // MARK: - Quality Assessment
    
    /// Assesses the quality of completed focus blocks for baseline establishment
    /// - Parameter blocks: Array of completed focus blocks with energy feedback
    /// - Returns: Quality assessment with tier information
    static func assessQuality(blocks: [FocusBlockManager.FocusBlock]) -> QualityAssessment {
        let qualityBlocks = filterQualityBlocks(blocks)
        let highQualityBlocks = filterHighQualityBlocks(blocks)
        let expertQualityBlocks = filterExpertQualityBlocks(blocks)
        
        let timeDistribution = calculateTimeDistribution(blocks)
        let activityVariety = calculateActivityVariety(blocks)
        let temporalSpread = calculateTemporalSpread(blocks)
        
        return QualityAssessment(
            totalBlocks: blocks.count,
            qualityBlocks: qualityBlocks.count,
            highQualityBlocks: highQualityBlocks.count,
            expertQualityBlocks: expertQualityBlocks.count,
            timeDistribution: timeDistribution,
            activityVariety: activityVariety,
            temporalSpread: temporalSpread,
            tier1Eligible: qualityBlocks.count >= 3 && timeDistribution >= 2,
            tier2Eligible: highQualityBlocks.count >= 5 && timeDistribution >= 3 && activityVariety >= 2 && temporalSpread >= 2,
            tier3Eligible: expertQualityBlocks.count >= 8 && timeDistribution >= 4 && activityVariety >= 3 && temporalSpread >= 3
        )
    }
    
    // MARK: - Quality Filters
    
    /// Filters blocks that meet basic quality requirements (15+ minutes)
    private static func filterQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(minimumDurationMinutes * 60)
        }
    }
    
    /// Filters blocks that meet high quality requirements (25+ minutes)
    private static func filterHighQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(highQualityDurationMinutes * 60)
        }
    }
    
    /// Filters blocks that meet expert quality requirements (30+ minutes)
    private static func filterExpertQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(expertDurationMinutes * 60)
        }
    }
    
    // MARK: - Quality Metrics
    
    /// Calculates time distribution (number of different hours)
    private static func calculateTimeDistribution(_ blocks: [FocusBlockManager.FocusBlock]) -> Int {
        let hours = Set(blocks.map { Calendar.current.component(.hour, from: $0.startTime) })
        return hours.count
    }
    
    /// Calculates activity variety (number of different activity types)
    private static func calculateActivityVariety(_ blocks: [FocusBlockManager.FocusBlock]) -> Int {
        let types = Set(blocks.map { $0.type })
        return types.count
    }
    
    /// Calculates temporal spread (number of different days)
    private static func calculateTemporalSpread(_ blocks: [FocusBlockManager.FocusBlock]) -> Int {
        let days = Set(blocks.map { Calendar.current.startOfDay(for: $0.startTime) })
        return days.count
    }
    
    // MARK: - Learning Journey Integration
    
    /// Determines learning journey stage based on quality assessment
    static func determineLearningStage(assessment: QualityAssessment) -> LearningJourneyStage {
        if assessment.tier3Eligible {
            return .expert
        } else if assessment.tier2Eligible {
            return .advanced
        } else if assessment.qualityBlocks >= 10 && assessment.timeDistribution >= 5 {
            return .intermediate
        } else if assessment.tier1Eligible {
            return .beginner
        } else {
            return .newcomer
        }
    }
    
    /// Calculates progress percentage for current stage
    static func calculateStageProgress(stage: LearningJourneyStage, assessment: QualityAssessment) -> Int {
        switch stage {
        case .newcomer:
            return min(100, (assessment.qualityBlocks * 33)) // 3 quality blocks = 100%
        case .beginner:
            let baseProgress = ((assessment.qualityBlocks - 3) * 14) // 3-10 quality blocks range
            let timeBonus = min(20, assessment.timeDistribution * 4) // Bonus for time distribution
            return min(100, baseProgress + timeBonus)
        case .intermediate:
            let baseProgress = ((assessment.qualityBlocks - 10) * 10) // 10-20 quality blocks range
            let timeBonus = min(30, assessment.timeDistribution * 3) // Bonus for time distribution
            let varietyBonus = min(20, assessment.activityVariety * 5) // Bonus for activity variety
            return min(100, baseProgress + timeBonus + varietyBonus)
        case .advanced:
            let baseProgress = Int((Double(assessment.qualityBlocks - 20) / 30.0) * 100) // 20-50 quality blocks
            let timeBonus = min(25, assessment.timeDistribution * 2) // Bonus for time distribution
            let varietyBonus = min(25, assessment.activityVariety * 4) // Bonus for activity variety
            let spreadBonus = min(25, assessment.temporalSpread * 3) // Bonus for temporal spread
            return min(100, baseProgress + timeBonus + varietyBonus + spreadBonus)
        case .expert:
            return min(100, ((assessment.qualityBlocks - 50) * 2)) // 50+ quality blocks
        }
    }
    
    /// Gets next milestone based on quality assessment (for simplified view)
    static func getNextMilestone(stage: LearningJourneyStage, assessment: QualityAssessment) -> SimplifiedMilestone {
        switch stage {
        case .newcomer:
            let remaining = max(0, 3 - assessment.qualityBlocks)
            if remaining > 0 {
                return SimplifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks"
                )
            } else {
                return SimplifiedMilestone(
                    title: "Track Different Hours"
                )
            }
        case .beginner:
            let remaining = max(0, 5 - assessment.qualityBlocks)
            if remaining > 0 {
                return SimplifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks"
                )
            } else if assessment.timeDistribution < 3 {
                return SimplifiedMilestone(
                    title: "Track 3 Different Hours"
                )
            } else {
                return SimplifiedMilestone(
                    title: "Add Activity Variety"
                )
            }
        case .intermediate:
            let remaining = max(0, 10 - assessment.qualityBlocks)
            if remaining > 0 {
                return SimplifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks"
                )
            } else {
                return SimplifiedMilestone(
                    title: "Reach Advanced Stage"
                )
            }
        case .advanced:
            let remaining = max(0, 20 - assessment.qualityBlocks)
            if remaining > 0 {
                return SimplifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks"
                )
            } else {
                return SimplifiedMilestone(
                    title: "Maintain Excellence"
                )
            }
        case .expert:
            return SimplifiedMilestone(
                title: "Maintain Excellence"
            )
        }
    }
    
    /// Gets next milestone based on quality assessment (for detailed view)
    static func getDetailedMilestone(stage: LearningJourneyStage, assessment: QualityAssessment) -> Milestone {
        switch stage {
        case .newcomer:
            let remaining = max(0, 3 - assessment.qualityBlocks)
            if remaining > 0 {
                return Milestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks of 15+ minutes with energy feedback to unlock personalized insights"
                )
            } else {
                return Milestone(
                    title: "Track Different Hours",
                    description: "Complete focus blocks across 2+ different hours to improve time-based predictions"
                )
            }
        case .beginner:
            let remaining = max(0, 5 - assessment.qualityBlocks)
            if remaining > 0 {
                return Milestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks of 25+ minutes to establish meaningful baseline"
                )
            } else if assessment.timeDistribution < 3 {
                return Milestone(
                    title: "Track 3 Different Hours",
                    description: "Complete focus blocks across 3+ different hours to improve time-based predictions"
                )
            } else {
                return Milestone(
                    title: "Add Activity Variety",
                    description: "Try different types of focus blocks to improve personalization"
                )
            }
        case .intermediate:
            let remaining = max(0, 10 - assessment.qualityBlocks)
            if remaining > 0 {
                return Milestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks to unlock advanced insights"
                )
            } else {
                return Milestone(
                    title: "Reach Advanced Stage",
                    description: "Complete 20+ quality focus blocks across 8+ hours to become an expert"
                )
            }
        case .advanced:
            let remaining = max(0, 20 - assessment.qualityBlocks)
            if remaining > 0 {
                return Milestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks to reach expert level"
                )
            } else {
                return Milestone(
                    title: "Maintain Excellence",
                    description: "Continue providing quality feedback to refine recommendations"
                )
            }
        case .expert:
            return Milestone(
                title: "Maintain Excellence",
                description: "Continue providing quality feedback to refine recommendations for yourself and other users"
            )
        }
    }
}

// MARK: - Quality Assessment Model

struct QualityAssessment {
    let totalBlocks: Int
    let qualityBlocks: Int
    let highQualityBlocks: Int
    let expertQualityBlocks: Int
    let timeDistribution: Int
    let activityVariety: Int
    let temporalSpread: Int
    let tier1Eligible: Bool
    let tier2Eligible: Bool
    let tier3Eligible: Bool
    
    /// Quality score (0-100) based on overall assessment
    var qualityScore: Int {
        let durationScore = min(40, (qualityBlocks * 4)) // Up to 40 points for quality blocks
        let timeScore = min(20, (timeDistribution * 3)) // Up to 20 points for time distribution
        let varietyScore = min(20, (activityVariety * 5)) // Up to 20 points for activity variety
        let spreadScore = min(20, (temporalSpread * 4)) // Up to 20 points for temporal spread
        return min(100, durationScore + timeScore + varietyScore + spreadScore)
    }
    
    /// Quality level description
    var qualityLevel: String {
        if tier3Eligible {
            return "Excellent"
        } else if tier2Eligible {
            return "Good"
        } else if tier1Eligible {
            return "Basic"
        } else {
            return "Building"
        }
    }
}

// MARK: - Learning Journey Stage Extension

extension LearningJourneyStage {
    /// Quality requirements for this stage
    var qualityRequirements: String {
        switch self {
        case .newcomer:
            return "3+ blocks, 15+ min each"
        case .beginner:
            return "5+ blocks, 25+ min each, 2+ hours"
        case .intermediate:
            return "10+ blocks, 25+ min each, 5+ hours"
        case .advanced:
            return "20+ blocks, 25+ min each, 8+ hours, 2+ types"
        case .expert:
            return "50+ blocks, 30+ min each, 12+ hours, 3+ types"
        }
    }
}
