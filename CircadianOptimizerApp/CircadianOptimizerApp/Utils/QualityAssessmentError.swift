import Foundation

// MARK: - Quality Assessment Errors
/// Comprehensive error handling for quality assessment operations

enum QualityAssessmentError: Error, LocalizedError {
    case invalidInput(String)
    case insufficientData(String)
    case calculationError(String)
    case cacheError(String)
    case configurationError(String)
    case dataIntegrityError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidInput(let message):
            return "Invalid input data: \(message)"
        case .insufficientData(let message):
            return "Insufficient data for assessment: \(message)"
        case .calculationError(let message):
            return "Calculation error: \(message)"
        case .cacheError(let message):
            return "Cache operation failed: \(message)"
        case .configurationError(let message):
            return "Configuration error: \(message)"
        case .dataIntegrityError(let message):
            return "Data integrity issue: \(message)"
        }
    }
    
    var failureReason: String? {
        switch self {
        case .invalidInput:
            return "The provided focus block data is invalid or malformed"
        case .insufficientData:
            return "Not enough focus block data to perform quality assessment"
        case .calculationError:
            return "An error occurred during quality metric calculations"
        case .cacheError:
            return "Failed to access or store cached assessment data"
        case .configurationError:
            return "Quality configuration is invalid or missing"
        case .dataIntegrityError:
            return "Focus block data integrity check failed"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .invalidInput:
            return "Verify that all focus blocks have valid status and energy level data"
        case .insufficientData:
            return "Complete more focus blocks with energy feedback to enable assessment"
        case .calculationError:
            return "Check focus block data for anomalies and try again"
        case .cacheError:
            return "Clear the cache and retry the operation"
        case .configurationError:
            return "Verify quality configuration settings are properly initialized"
        case .dataIntegrityError:
            return "Validate focus block data and ensure all required fields are present"
        }
    }
}

// MARK: - Error Handling Utilities

/// Utility class for handling quality assessment errors
class QualityAssessmentErrorHandler {
    
    /// Handle and log quality assessment errors
    static func handleError(_ error: QualityAssessmentError, context: String = "") {
        let contextInfo = context.isEmpty ? "" : " [Context: \(context)]"
        
        AppLogger.error("Quality Assessment Error: \(error.localizedDescription)\(contextInfo)", category: .goals)
        
        // Log additional error details
        if let reason = error.failureReason {
            AppLogger.error("Failure Reason: \(reason)", category: .goals)
        }
        
        if let suggestion = error.recoverySuggestion {
            AppLogger.info("Recovery Suggestion: \(suggestion)", category: .goals)
        }
        
        // Report to crash analytics if available
        reportErrorToAnalytics(error, context: context)
    }
    
    /// Create a fallback assessment for error scenarios
    static func createFallbackAssessment() -> QualityAssessment {
        AppLogger.warning("Creating fallback quality assessment due to error", category: .goals)
        
        return QualityAssessment(
            totalBlocks: 0,
            qualityBlocks: 0,
            highQualityBlocks: 0,
            expertQualityBlocks: 0,
            timeDistribution: 0,
            activityVariety: 0,
            temporalSpread: 0,
            tier1Eligible: false,
            tier2Eligible: false,
            tier3Eligible: false
        )
    }
    
    /// Validate focus blocks before assessment
    static func validateFocusBlocks(_ blocks: [FocusBlockManager.FocusBlock]) throws {
        // Check for empty blocks
        guard !blocks.isEmpty else {
            throw QualityAssessmentError.insufficientData("No focus blocks provided for assessment")
        }
        
        // Validate each block
        for (index, block) in blocks.enumerated() {
            // Check block status
            guard block.status == .completed else {
                throw QualityAssessmentError.invalidInput("Block at index \(index) is not completed")
            }
            
            // Check energy level
            guard let energyLevel = block.reportedEnergyLevel,
                  energyLevel >= 1 && energyLevel <= 6 else {
                throw QualityAssessmentError.invalidInput("Block at index \(index) has invalid energy level: \(block.reportedEnergyLevel ?? -1)")
            }
            
            // Check duration
            let duration = block.actualDuration ?? block.duration
            guard duration > 0 else {
                throw QualityAssessmentError.invalidInput("Block at index \(index) has invalid duration: \(duration)")
            }
            
            // Check start time
            guard block.startTime <= Date() else {
                throw QualityAssessmentError.invalidInput("Block at index \(index) has future start time: \(block.startTime)")
            }
        }
        
        AppLogger.debug("Focus blocks validation passed for \(blocks.count) blocks", category: .goals)
    }
    
    /// Validate quality configuration
    static func validateConfiguration() throws {
        let config = QualityConfiguration.shared
        
        // Validate duration thresholds
        guard config.minimumDurationMinutes > 0,
              config.highQualityDurationMinutes > config.minimumDurationMinutes,
              config.expertDurationMinutes > config.highQualityDurationMinutes else {
            throw QualityAssessmentError.configurationError("Invalid duration thresholds in configuration")
        }
        
        // Validate tier requirements
        guard config.tier1Requirements.blocks > 0,
              config.tier2Requirements.blocks > config.tier1Requirements.blocks,
              config.tier3Requirements.blocks > config.tier2Requirements.blocks else {
            throw QualityAssessmentError.configurationError("Invalid tier requirements in configuration")
        }
        
        AppLogger.debug("Quality configuration validation passed", category: .goals)
    }
    
    /// Report error to analytics system
    private static func reportErrorToAnalytics(_ error: QualityAssessmentError, context: String) {
        // This would integrate with your analytics system (e.g., Sentry, Crashlytics)
        // For now, we'll just log it
        AppLogger.error("Analytics Report - Error: \(error), Context: \(context)", category: .goals)
    }
}

// MARK: - Result Type Extensions

extension Result where Success == QualityAssessment, Failure == QualityAssessmentError {
    /// Get the assessment or fallback if error
    func getAssessmentOrFallback() -> QualityAssessment {
        switch self {
        case .success(let assessment):
            return assessment
        case .failure(let error):
            QualityAssessmentErrorHandler.handleError(error)
            return QualityAssessmentErrorHandler.createFallbackAssessment()
        }
    }
    
    /// Get the assessment or nil if error
    func getAssessmentOrNil() -> QualityAssessment? {
        switch self {
        case .success(let assessment):
            return assessment
        case .failure(let error):
            QualityAssessmentErrorHandler.handleError(error)
            return nil
        }
    }
}
