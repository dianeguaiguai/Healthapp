import Foundation

// MARK: - Energy Calculation Validator

/// Helper to validate and compare energy calculations
/// Useful for debugging and ensuring correctness of the new TCM-based modifier system
class EnergyCalculationValidator {
    
    /// Compare old calculation method with new TCM-based modifier method
    /// - Parameters:
    ///   - hour: Hour to compare (0-23)
    ///   - energyScoringEngine: The energy scoring engine instance
    /// - Returns: Comparison result with both scores and difference
    static func compareOldVsNew(
        for hour: Int,
        energyScoringEngine: EnergyScoringEngine
    ) -> CalculationComparison {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
            return CalculationComparison(
                hour: hour,
                oldScore: 0.0,
                newScore: 0.0,
                difference: 0.0,
                isValid: false,
                error: "Failed to create date for hour \(hour)"
            )
        }
        
        // Get old score (using calculateEnhancedEnergyScore - the old method)
        // Note: This is a private method, so we'll use getUserEnergyScore which internally uses it
        // But we need to bypass adaptive learning for fair comparison
        let oldScore = energyScoringEngine.getUserEnergyScore(for: hour)
        
        // Get new score (using calculateEnergyScoreWithModifiers)
        let context = EnergyCalculationContext.current(at: hourDate)
        let newResult = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
        let newScore = newResult.score
        
        let difference = newScore - oldScore
        let isValid = abs(difference) < 1.0 // Allow 1.0 point difference (reasonable tolerance)
        
        #if DEBUG
        AppLogger.info("🔍 [VALIDATION] Hour \(hour): Old=\(String(format: "%.2f", oldScore)), New=\(String(format: "%.2f", newScore)), Diff=\(String(format: "%.2f", difference))", category: .energy)
        #endif
        
        return CalculationComparison(
            hour: hour,
            oldScore: oldScore,
            newScore: newScore,
            difference: difference,
            isValid: isValid,
            error: nil
        )
    }
    
    /// Validate calculation for a specific hour with detailed breakdown
    /// - Parameters:
    ///   - hour: Hour to validate (0-23)
    ///   - energyScoringEngine: The energy scoring engine instance
    /// - Returns: Detailed validation result
    static func validateCalculation(
        for hour: Int,
        energyScoringEngine: EnergyScoringEngine
    ) -> ValidationResult {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
            return ValidationResult(
                hour: hour,
                isValid: false,
                error: "Failed to create date for hour \(hour)",
                breakdown: nil
            )
        }
        
        let context = EnergyCalculationContext.current(at: hourDate)
        let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
        
        // Validate score is in valid range
        let scoreInRange = result.score >= 0.5 && result.score <= 6.0
        
        // Validate TCM base is reasonable (should be 0.5-5.5 typically)
        let tcmBaseValid = result.tcmBase >= 0.5 && result.tcmBase <= 6.0
        
        // Validate modifiers are reasonable (shouldn't be too extreme)
        let modifiersReasonable = abs(result.modifiers.total) < 3.0
        
        let isValid = scoreInRange && tcmBaseValid && modifiersReasonable
        
        #if DEBUG
        if !isValid {
            AppLogger.warning("⚠️ [VALIDATION] Hour \(hour) validation failed: scoreInRange=\(scoreInRange), tcmBaseValid=\(tcmBaseValid), modifiersReasonable=\(modifiersReasonable)", category: .energy)
        }
        #endif
        
        return ValidationResult(
            hour: hour,
            isValid: isValid,
            error: nil,
            breakdown: CalculationBreakdown(
                tcmBase: result.tcmBase,
                metabolicModifiers: result.modifiers.metabolic,
                neuralModifiers: result.modifiers.neural,
                timeDecayFactors: result.modifiers.timeDecay,
                sleepDebtPenalty: 0.0, // Would need to extract from calculation
                onboardingAdjustment: 0.0, // Would need to extract from calculation
                finalScore: result.score
            )
        )
    }
    
    /// Validate all 24 hours and generate report
    /// - Parameter energyScoringEngine: The energy scoring engine instance
    /// - Returns: Validation report with summary
    static func validateAllHours(
        energyScoringEngine: EnergyScoringEngine
    ) -> ValidationReport {
        var comparisons: [CalculationComparison] = []
        var validations: [ValidationResult] = []
        
        for hour in 0..<24 {
            let comparison = compareOldVsNew(for: hour, energyScoringEngine: energyScoringEngine)
            let validation = validateCalculation(for: hour, energyScoringEngine: energyScoringEngine)
            
            comparisons.append(comparison)
            validations.append(validation)
        }
        
        let validCount = validations.filter { $0.isValid }.count
        let averageDifference = comparisons.map { abs($0.difference) }.reduce(0, +) / 24.0
        let maxDifference = comparisons.map { abs($0.difference) }.max() ?? 0.0
        
        #if DEBUG
        AppLogger.info("📊 [VALIDATION] Summary: \(validCount)/24 valid, avg diff=\(String(format: "%.2f", averageDifference)), max diff=\(String(format: "%.2f", maxDifference))", category: .energy)
        #endif
        
        return ValidationReport(
            comparisons: comparisons,
            validations: validations,
            validCount: validCount,
            averageDifference: averageDifference,
            maxDifference: maxDifference
        )
    }
}

// MARK: - Validation Models

struct CalculationComparison {
    let hour: Int
    let oldScore: Double
    let newScore: Double
    let difference: Double
    let isValid: Bool
    let error: String?
}

struct ValidationResult {
    let hour: Int
    let isValid: Bool
    let error: String?
    let breakdown: CalculationBreakdown?
}

struct CalculationBreakdown {
    let tcmBase: Double
    let metabolicModifiers: EnergyMetabolicModifiers
    let neuralModifiers: NeuralModifiers
    let timeDecayFactors: TimeDecayFactors
    let sleepDebtPenalty: Double
    let onboardingAdjustment: Double
    let finalScore: Double
}

struct ValidationReport {
    let comparisons: [CalculationComparison]
    let validations: [ValidationResult]
    let validCount: Int
    let averageDifference: Double
    let maxDifference: Double
}


