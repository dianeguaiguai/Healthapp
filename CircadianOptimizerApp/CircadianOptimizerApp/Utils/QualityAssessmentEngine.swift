import Foundation

// MARK: - Quality Assessment Engine
/// Provides quality assessment for focus blocks to ensure meaningful baseline establishment

struct QualityAssessmentEngine {
    
    // MARK: - Configuration
    
    private static let config = QualityConfiguration.shared
    
    // MARK: - Quality Assessment
    
    /// Assesses the quality of completed focus blocks for baseline establishment
    /// - Parameter blocks: Array of completed focus blocks with energy feedback
    /// - Returns: Quality assessment with tier information
    static func assessQuality(blocks: [FocusBlockManager.FocusBlock]) -> QualityAssessment {
        // Try to get from cache first
        if let cachedAssessment = QualityAssessmentCache.shared.getCachedAssessment(for: blocks) {
            return cachedAssessment
        }
        
        // Perform assessment with error handling
        let result = performQualityAssessment(blocks: blocks)
        let assessment = result.getAssessmentOrFallback()
        
        // Cache the result
        QualityAssessmentCache.shared.storeAssessment(assessment, for: blocks)
        
        return assessment
    }
    
    /// Internal method that performs the actual quality assessment with error handling
    /// - Parameter blocks: Array of completed focus blocks with energy feedback
    /// - Returns: Result containing QualityAssessment or error
    private static func performQualityAssessment(blocks: [FocusBlockManager.FocusBlock]) -> Result<QualityAssessment, QualityAssessmentError> {
        do {
            // Validate configuration first
            try QualityAssessmentErrorHandler.validateConfiguration()
            
            // Filter out blocks with invalid energy levels before validation
            let validBlocks = blocks.filter { block in
                guard let energyLevel = block.reportedEnergyLevel else {
                    AppLogger.warning("Block '\(block.title)' has no energy level reported, skipping from quality assessment", category: .goals)
                    return false
                }
                
                if energyLevel < 1 || energyLevel > 6 {
                    AppLogger.warning("Block '\(block.title)' has invalid energy level: \(energyLevel), skipping from quality assessment", category: .goals)
                    return false
                }
                
                return true
            }
            
            // Check if we have any valid blocks after filtering
            guard !validBlocks.isEmpty else {
                AppLogger.warning("No valid blocks found after filtering invalid energy levels", category: .goals)
                return .failure(.insufficientData("No valid focus blocks with proper energy levels found"))
            }
            
            // Log filtering results
            if validBlocks.count != blocks.count {
                AppLogger.info("Filtered \(blocks.count - validBlocks.count) blocks with invalid energy levels, using \(validBlocks.count) valid blocks", category: .goals)
            }
            
            // Validate input data with filtered blocks
            try QualityAssessmentErrorHandler.validateFocusBlocks(validBlocks)
            
            // Perform assessment with valid blocks
            let assessment = try calculateQualityAssessment(blocks: validBlocks)
            
            AppLogger.debug("Quality assessment completed successfully for \(validBlocks.count) valid blocks", category: .goals)
            return .success(assessment)
            
        } catch let error as QualityAssessmentError {
            QualityAssessmentErrorHandler.handleError(error, context: "QualityAssessmentEngine.assessQuality")
            return .failure(error)
        } catch {
            let wrappedError = QualityAssessmentError.calculationError("Unexpected error: \(error.localizedDescription)")
            QualityAssessmentErrorHandler.handleError(wrappedError, context: "QualityAssessmentEngine.assessQuality")
            return .failure(wrappedError)
        }
    }
    
    /// Internal method that performs the actual quality calculations
    /// - Parameter blocks: Array of validated focus blocks
    /// - Returns: QualityAssessment
    /// - Throws: QualityAssessmentError if calculation fails
    private static func calculateQualityAssessment(blocks: [FocusBlockManager.FocusBlock]) throws -> QualityAssessment {
        let qualityBlocks = filterQualityBlocks(blocks)
        let highQualityBlocks = filterHighQualityBlocks(blocks)
        let expertQualityBlocks = filterExpertQualityBlocks(blocks)
        
        let timeDistribution = calculateTimeDistribution(blocks)
        let activityVariety = calculateActivityVariety(blocks)
        let temporalSpread = calculateTemporalSpread(blocks)
        
        // Validate calculated values
        guard timeDistribution >= 0 && activityVariety >= 0 && temporalSpread >= 0 else {
            throw QualityAssessmentError.calculationError("Invalid calculated metrics: timeDistribution=\(timeDistribution), activityVariety=\(activityVariety), temporalSpread=\(temporalSpread)")
        }
        
        let assessment = QualityAssessment(
            totalBlocks: blocks.count,
            qualityBlocks: qualityBlocks.count,
            highQualityBlocks: highQualityBlocks.count,
            expertQualityBlocks: expertQualityBlocks.count,
            timeDistribution: timeDistribution,
            activityVariety: activityVariety,
            temporalSpread: temporalSpread,
            tier1Eligible: qualityBlocks.count >= config.tier1Requirements.blocks && timeDistribution >= config.tier1Requirements.hours,
            tier2Eligible: highQualityBlocks.count >= config.tier2Requirements.blocks && timeDistribution >= config.tier2Requirements.hours && activityVariety >= config.tier2Requirements.variety && temporalSpread >= config.tier2Requirements.spread,
            tier3Eligible: expertQualityBlocks.count >= config.tier3Requirements.blocks && timeDistribution >= config.tier3Requirements.hours && activityVariety >= config.tier3Requirements.variety && temporalSpread >= config.tier3Requirements.spread
        )
        
        // Debug logging
        AppLogger.debug("Quality Assessment Results:", category: .goals)
        AppLogger.debug("  Total Blocks: \(assessment.totalBlocks)", category: .goals)
        AppLogger.debug("  Quality Blocks (15+ min): \(assessment.qualityBlocks)", category: .goals)
        AppLogger.debug("  High Quality Blocks (25+ min): \(assessment.highQualityBlocks)", category: .goals)
        AppLogger.debug("  Expert Quality Blocks (30+ min): \(assessment.expertQualityBlocks)", category: .goals)
        AppLogger.debug("  Time Distribution (hours): \(assessment.timeDistribution)", category: .goals)
        AppLogger.debug("  Activity Variety: \(assessment.activityVariety)", category: .goals)
        AppLogger.debug("  Temporal Spread (days): \(assessment.temporalSpread)", category: .goals)
        AppLogger.debug("  Tier 1 Eligible: \(assessment.tier1Eligible)", category: .goals)
        AppLogger.debug("  Tier 2 Eligible: \(assessment.tier2Eligible)", category: .goals)
        AppLogger.debug("  Tier 3 Eligible: \(assessment.tier3Eligible)", category: .goals)
        
        return assessment
    }
    
    // MARK: - Quality Filters
    
    /// Filters blocks that meet basic quality requirements (15+ minutes)
    private static func filterQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(config.minimumDurationMinutes * 60)
        }
    }
    
    /// Filters blocks that meet high quality requirements (25+ minutes)
    private static func filterHighQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(config.highQualityDurationMinutes * 60)
        }
    }
    
    /// Filters blocks that meet expert quality requirements (30+ minutes)
    private static func filterExpertQualityBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
        return blocks.filter { block in
            let duration = block.actualDuration ?? block.duration
            return duration >= TimeInterval(config.expertDurationMinutes * 60)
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
        do {
            return try calculateLearningStage(assessment: assessment)
        } catch let error as QualityAssessmentError {
            QualityAssessmentErrorHandler.handleError(error, context: "determineLearningStage")
            return .newcomer // Safe fallback
        } catch {
            let wrappedError = QualityAssessmentError.calculationError("Unexpected error in stage determination: \(error.localizedDescription)")
            QualityAssessmentErrorHandler.handleError(wrappedError, context: "determineLearningStage")
            return .newcomer // Safe fallback
        }
    }
    
    /// Internal method that calculates learning stage with error handling
    private static func calculateLearningStage(assessment: QualityAssessment) throws -> LearningJourneyStage {
        let stage: LearningJourneyStage
        
        // Validate assessment data
        guard assessment.qualityBlocks >= 0 && assessment.timeDistribution >= 0 else {
            throw QualityAssessmentError.calculationError("Invalid assessment data: qualityBlocks=\(assessment.qualityBlocks), timeDistribution=\(assessment.timeDistribution)")
        }
        
        if assessment.tier3Eligible {
            stage = .expert
        } else if assessment.tier2Eligible {
            stage = .advanced
        } else if assessment.qualityBlocks >= config.stageRequirements.intermediate.minBlocks && assessment.timeDistribution >= config.stageRequirements.intermediate.minHours {
            stage = .intermediate
        } else if assessment.tier1Eligible {
            stage = .beginner
        } else {
            stage = .newcomer
        }
        
        AppLogger.debug("Learning Stage Determination:", category: .goals)
        AppLogger.debug("  Determined Stage: \(stage.rawValue)", category: .goals)
        AppLogger.debug("  Quality Blocks: \(assessment.qualityBlocks) (need \(config.tier1Requirements.blocks)+ for beginner, \(config.stageRequirements.intermediate.minBlocks)+ for intermediate)", category: .goals)
        AppLogger.debug("  Time Distribution: \(assessment.timeDistribution) (need \(config.tier1Requirements.hours)+ for beginner, \(config.stageRequirements.intermediate.minHours)+ for intermediate)", category: .goals)
        
        return stage
    }
    
    /// Calculates progress percentage for current stage
    static func calculateStageProgress(stage: LearningJourneyStage, assessment: QualityAssessment) -> Int {
        do {
            return try calculateProgressPercentage(stage: stage, assessment: assessment)
        } catch let error as QualityAssessmentError {
            QualityAssessmentErrorHandler.handleError(error, context: "calculateStageProgress")
            return 0 // Safe fallback
        } catch {
            let wrappedError = QualityAssessmentError.calculationError("Unexpected error in progress calculation: \(error.localizedDescription)")
            QualityAssessmentErrorHandler.handleError(wrappedError, context: "calculateStageProgress")
            return 0 // Safe fallback
        }
    }
    
    /// Internal method that calculates progress percentage with error handling
    private static func calculateProgressPercentage(stage: LearningJourneyStage, assessment: QualityAssessment) throws -> Int {
        // Validate assessment data
        guard assessment.qualityBlocks >= 0 && assessment.timeDistribution >= 0 && assessment.activityVariety >= 0 && assessment.temporalSpread >= 0 else {
            throw QualityAssessmentError.calculationError("Invalid assessment data for progress calculation")
        }
        
        let progress: Int
        
        switch stage {
        case .newcomer:
            progress = min(100, (assessment.qualityBlocks * config.progressMultipliers.newcomer.blocksPerPercent))
        case .beginner:
            let baseProgress = max(0, ((assessment.qualityBlocks - config.tier1Requirements.blocks) * config.progressMultipliers.beginner.baseBlocksPerPercent))
            let timeBonus = min(config.progressMultipliers.beginner.maxTimeBonus, assessment.timeDistribution * config.progressMultipliers.beginner.timeBonusPerHour)
            progress = min(100, baseProgress + timeBonus)
        case .intermediate:
            let baseProgress = max(0, ((assessment.qualityBlocks - config.stageRequirements.intermediate.minBlocks) * config.progressMultipliers.intermediate.baseBlocksPerPercent))
            let timeBonus = min(config.progressMultipliers.intermediate.maxTimeBonus, assessment.timeDistribution * config.progressMultipliers.intermediate.timeBonusPerHour)
            let varietyBonus = min(config.progressMultipliers.intermediate.maxVarietyBonus, assessment.activityVariety * config.progressMultipliers.intermediate.varietyBonusPerType)
            progress = min(100, baseProgress + timeBonus + varietyBonus)
        case .advanced:
            let baseProgress = max(0, Int((Double(assessment.qualityBlocks - config.progressMultipliers.advanced.baseBlocksRange.lowerBound) / Double(config.progressMultipliers.advanced.baseBlocksRange.upperBound - config.progressMultipliers.advanced.baseBlocksRange.lowerBound)) * 100))
            let timeBonus = min(config.progressMultipliers.advanced.maxTimeBonus, assessment.timeDistribution * config.progressMultipliers.advanced.timeBonusPerHour)
            let varietyBonus = min(config.progressMultipliers.advanced.maxVarietyBonus, assessment.activityVariety * config.progressMultipliers.advanced.varietyBonusPerType)
            let spreadBonus = min(config.progressMultipliers.advanced.maxSpreadBonus, assessment.temporalSpread * config.progressMultipliers.advanced.spreadBonusPerDay)
            progress = min(100, baseProgress + timeBonus + varietyBonus + spreadBonus)
        case .expert:
            progress = min(100, max(0, ((assessment.qualityBlocks - config.progressMultipliers.advanced.baseBlocksRange.upperBound) * config.progressMultipliers.expert.blocksPerPercent)))
        }
        
        AppLogger.debug("Progress Calculation for \(stage.rawValue):", category: .goals)
        AppLogger.debug("  Calculated Progress: \(progress)%", category: .goals)
        AppLogger.debug("  Quality Blocks: \(assessment.qualityBlocks)", category: .goals)
        AppLogger.debug("  Time Distribution: \(assessment.timeDistribution)", category: .goals)
        AppLogger.debug("  Activity Variety: \(assessment.activityVariety)", category: .goals)
        AppLogger.debug("  Temporal Spread: \(assessment.temporalSpread)", category: .goals)
        
        return progress
    }
    
    /// Gets next milestone based on quality assessment (unified model)
    static func getNextMilestone(stage: LearningJourneyStage, assessment: QualityAssessment) -> UnifiedMilestone {
        switch stage {
        case .newcomer:
            let remaining = max(0, config.tier1Requirements.blocks - assessment.qualityBlocks)
            if remaining > 0 {
                return UnifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks of \(config.minimumDurationMinutes)+ minutes with energy feedback to unlock personalized insights"
                )
            } else {
                return UnifiedMilestone(
                    title: "Track Different Hours",
                    description: "Complete focus blocks across \(config.tier1Requirements.hours)+ different hours to improve time-based predictions"
                )
            }
        case .beginner:
            let remaining = max(0, config.tier2Requirements.blocks - assessment.qualityBlocks)
            if remaining > 0 {
                return UnifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks of \(config.highQualityDurationMinutes)+ minutes to establish meaningful baseline"
                )
            } else if assessment.timeDistribution < config.tier2Requirements.hours {
                return UnifiedMilestone(
                    title: "Track \(config.tier2Requirements.hours) Different Hours",
                    description: "Complete focus blocks across \(config.tier2Requirements.hours)+ different hours to improve time-based predictions"
                )
            } else {
                return UnifiedMilestone(
                    title: "Add Activity Variety",
                    description: "Try different types of focus blocks to improve personalization"
                )
            }
        case .intermediate:
            let remaining = max(0, config.stageRequirements.intermediate.minBlocks - assessment.qualityBlocks)
            if remaining > 0 {
                return UnifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks to unlock advanced insights"
                )
            } else {
                return UnifiedMilestone(
                    title: "Reach Advanced Stage",
                    description: "Complete \(config.tier3Requirements.blocks)+ quality focus blocks across \(config.tier3Requirements.hours)+ hours to become an expert"
                )
            }
        case .advanced:
            let remaining = max(0, config.progressMultipliers.advanced.baseBlocksRange.lowerBound - assessment.qualityBlocks)
            if remaining > 0 {
                return UnifiedMilestone(
                    title: "Complete \(remaining) More Quality Blocks",
                    description: "Complete \(remaining) more focus blocks to reach expert level"
                )
            } else {
                return UnifiedMilestone(
                    title: "Maintain Excellence",
                    description: "Continue providing quality feedback to refine recommendations"
                )
            }
        case .expert:
            return UnifiedMilestone(
                title: "Maintain Excellence",
                description: "Continue providing quality feedback to refine recommendations for yourself and other users"
            )
        }
    }
    
    /// Gets next milestone based on quality assessment (for detailed view) - Legacy compatibility
    static func getDetailedMilestone(stage: LearningJourneyStage, assessment: QualityAssessment) -> LegacyMilestone {
        return getNextMilestone(stage: stage, assessment: assessment).detailed
    }
    
    // MARK: - Cache Management
    
    /// Clear the quality assessment cache
    static func clearCache() {
        QualityAssessmentCache.shared.clearCache()
        AppLogger.info("Quality assessment cache cleared", category: .goals)
    }
    
    /// Get cache statistics for monitoring
    static func getCacheStatistics() -> CacheStatistics {
        return QualityAssessmentCache.shared.getCacheStatistics()
    }
    
    /// Force cache refresh for specific blocks
    static func refreshCache(for blocks: [FocusBlockManager.FocusBlock]) {
        // For now, we'll just clear the entire cache as a simple solution
        clearCache()
        AppLogger.debug("Cache refreshed for blocks", category: .goals)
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
        let config = QualityConfiguration.shared
        
        switch self {
        case .newcomer:
            return "\(config.tier1Requirements.blocks)+ blocks, \(config.minimumDurationMinutes)+ min each"
        case .beginner:
            return "\(config.tier2Requirements.blocks)+ blocks, \(config.highQualityDurationMinutes)+ min each, \(config.tier1Requirements.hours)+ hours"
        case .intermediate:
            return "\(config.stageRequirements.intermediate.minBlocks)+ blocks, \(config.highQualityDurationMinutes)+ min each, \(config.stageRequirements.intermediate.minHours)+ hours"
        case .advanced:
            return "\(config.progressMultipliers.advanced.baseBlocksRange.lowerBound)+ blocks, \(config.highQualityDurationMinutes)+ min each, \(config.tier3Requirements.hours)+ hours, \(config.tier2Requirements.variety)+ types"
        case .expert:
            return "\(config.progressMultipliers.advanced.baseBlocksRange.upperBound)+ blocks, \(config.expertDurationMinutes)+ min each, \(config.tier3Requirements.hours)+ hours, \(config.tier3Requirements.variety)+ types"
        }
    }
}
