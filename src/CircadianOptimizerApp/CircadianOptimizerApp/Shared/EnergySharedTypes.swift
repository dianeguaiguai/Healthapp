import Foundation

// MARK: - Shared Energy Types and Utilities
// These types are needed by various energy calculation services

// MARK: - Core Types from Archived MitochondrialModels

/// The main result structure for cellular energy calculations
struct CellularEnergyResult: Codable {
    let totalScore: Double              // Final energy score (0-6 scale)
    let percentage: Int                 // Percentage representation (0-100%)
    let pillarBreakdown: PillarBreakdown? // Individual pillar contributions (optional for compatibility)
    let calculationMetadata: CalculationMetadata? // Debug and validation info (optional for compatibility)

    /// Convert to existing EnergyResult for compatibility
    func toEnergyResult() -> EnergyResult {
        return EnergyResult(
            score: totalScore,
            percentage: percentage,
            timestamp: calculationMetadata?.calculatedAt ?? Date(),
            method: calculationMetadata?.calculationMethod ?? "Unknown"
        )
    }

    /// Simple initializer for backward compatibility
    init(totalScore: Double, percentage: Int) {
        self.totalScore = totalScore
        self.percentage = percentage
        self.pillarBreakdown = nil
        self.calculationMetadata = nil
    }

    /// Full initializer
    init(totalScore: Double, percentage: Int, pillarBreakdown: PillarBreakdown?, calculationMetadata: CalculationMetadata?) {
        self.totalScore = totalScore
        self.percentage = percentage
        self.pillarBreakdown = pillarBreakdown
        self.calculationMetadata = calculationMetadata
    }

    /// Full initializer with cross-talk effects
    init(totalScore: Double, percentage: Int, pillarBreakdown: PillarBreakdown?, crossTalkEffects: CrossTalkEffects?, calculationMetadata: CalculationMetadata?) {
        self.totalScore = totalScore
        self.percentage = percentage
        self.pillarBreakdown = pillarBreakdown
        self.calculationMetadata = calculationMetadata
    }
}

/// Breakdown of the three energy pillars and their individual contributions
struct PillarBreakdown: Codable {
    let metabolic: PillarScore          // Metabolic Stability
    let circadian: PillarScore          // Circadian Alignment
    let neural: PillarScore             // Neural Resource State

    /// Total weighted contribution from all pillars
    var totalWeightedScore: Double {
        return metabolic.weightedContribution + circadian.weightedContribution + neural.weightedContribution
    }

    /// Get the dominant pillar (highest raw score)
    var dominantPillar: EnergyPillar {
        let scores = [
            (EnergyPillar.metabolic, metabolic.rawScore),
            (EnergyPillar.circadian, circadian.rawScore),
            (EnergyPillar.neural, neural.rawScore)
        ]
        return scores.max(by: { $0.1 < $1.1 })?.0 ?? .metabolic
    }
}

/// Individual pillar score with detailed breakdown
struct PillarScore: Codable {
    let rawScore: Double                // 0-6 scale before weighting
    let weightedContribution: Double    // After applying pillar weight
    let components: [ComponentScore]    // Individual component contributions
    let confidence: Double              // Calculation confidence (0-1)
    let calculationMethod: String       // Method used for this pillar

    /// Get component by name for debugging
    func getComponent(_ name: String) -> ComponentScore? {
        return components.first { $0.name == name }
    }

    /// Simple initializer for backward compatibility
    init(rawScore: Double, weightedContribution: Double) {
        self.rawScore = rawScore
        self.weightedContribution = weightedContribution
        self.components = []
        self.confidence = 1.0
        self.calculationMethod = "Scientific"
    }

    /// Full initializer
    init(rawScore: Double, weightedContribution: Double, components: [ComponentScore], confidence: Double, calculationMethod: String) {
        self.rawScore = rawScore
        self.weightedContribution = weightedContribution
        self.components = components
        self.confidence = confidence
        self.calculationMethod = calculationMethod
    }
}

/// Individual component contribution within a pillar
struct ComponentScore: Codable {
    let name: String                    // Component identifier
    let value: Double                   // Component's contribution
    let weight: Double                  // Component's weight in pillar
    let description: String             // Human-readable description
    let dataSource: String              // Where this data came from

    /// Simple initializer
    init(name: String, value: Double, weight: Double = 1.0, description: String = "", dataSource: String = "Calculated") {
        self.name = name
        self.value = value
        self.weight = weight
        self.description = description
        self.dataSource = dataSource
    }
}

/// The three energy pillars
enum EnergyPillar: String, Codable, CaseIterable {
    case metabolic = "Metabolic Stability"
    case circadian = "Circadian Alignment"
    case neural = "Neural Resource State"

    /// Default weight for each pillar
    var defaultWeight: Double {
        switch self {
        case .metabolic: return 0.40    // 40% - Most important for energy
        case .circadian: return 0.35    // 35% - Foundational rhythm
        case .neural: return 0.25       // 25% - Cognitive state
        }
    }

    /// Human-friendly description
    var description: String {
        switch self {
        case .metabolic: return "How well your metabolism is functioning"
        case .circadian: return "How aligned you are with your natural rhythm"
        case .neural: return "Your cognitive resources and dopamine state"
        }
    }
}

/// Metadata about the energy calculation for debugging and validation
struct CalculationMetadata: Codable {
    let calculationMethod: String       // "Scientific" or fallback method
    let errorReason: String?            // If fallback was used, why
    let calculatedAt: Date              // When calculation was performed
    let cacheHit: Bool                  // Whether result came from cache
    let processingTimeMs: Double?       // Time taken for calculation
    let dataSourcesUsed: [String]       // What data sources were available
    let appliedEffects: [String]        // What effects were applied

    init(
        calculationMethod: String,
        errorReason: String? = nil,
        calculatedAt: Date = Date(),
        cacheHit: Bool = false,
        processingTimeMs: Double? = nil,
        dataSourcesUsed: [String] = [],
        appliedEffects: [String] = []
    ) {
        self.calculationMethod = calculationMethod
        self.errorReason = errorReason
        self.calculatedAt = calculatedAt
        self.cacheHit = cacheHit
        self.processingTimeMs = processingTimeMs
        self.dataSourcesUsed = dataSourcesUsed
        self.appliedEffects = appliedEffects
    }
}

/// Weights for cross-talk effects
struct CrossTalkWeights: Codable {
    var metabolicNeuralWeight: Double   // Glucose-dopamine sensitivity
    var circadianMetabolicWeight: Double // Meal timing sensitivity
    var neuralCircadianWeight: Double   // Cognitive rhythm sensitivity
    var lightDopamineWeight: Double     // Light exposure sensitivity

    /// Initialize with default weights
    init() {
        self.metabolicNeuralWeight = 1.0
        self.circadianMetabolicWeight = 1.0
        self.neuralCircadianWeight = 1.0
        self.lightDopamineWeight = 1.0
    }

    /// Initialize with custom weights
    init(metabolicNeural: Double, circadianMetabolic: Double, neuralCircadian: Double, lightDopamine: Double) {
        self.metabolicNeuralWeight = metabolicNeural
        self.circadianMetabolicWeight = circadianMetabolic
        self.neuralCircadianWeight = neuralCircadian
        self.lightDopamineWeight = lightDopamine
    }

    /// Normalize and constrain weights (0.0 to 2.0 range)
    mutating func normalize() {
        metabolicNeuralWeight = clamp(metabolicNeuralWeight, min: 0.0, max: 2.0)
        circadianMetabolicWeight = clamp(circadianMetabolicWeight, min: 0.0, max: 2.0)
        neuralCircadianWeight = clamp(neuralCircadianWeight, min: 0.0, max: 2.0)
        lightDopamineWeight = clamp(lightDopamineWeight, min: 0.0, max: 2.0)
    }
}

// MARK: - Utility Functions

/// Clamp value between min and max
func clamp<T: Comparable>(_ value: T, min minValue: T, max maxValue: T) -> T {
    return Swift.max(minValue, Swift.min(maxValue, value))
}

/// Clamp value to energy score range (0.5-6.0)
func clampToEnergyRange(_ value: Double) -> Double {
    return clamp(value, min: 0.5, max: 6.0)
}

/// Calculate penalty for being awake past target bedtime
/// Uses hours after wake time to determine if user should be sleeping
func calculatePastBedtimePenalty(currentTime: Date, targetSleepTime: Date) -> Double {
    // Get effective wake time (HealthKit actual wake time or user preference)
    let healthKitManager = HealthKitManager.shared
    let effectiveWakeTime = healthKitManager.getEffectiveWakeTime()

    // Calculate hours after wake
    let hoursAfterWake = TimeHelpers.hoursAfterWake(at: currentTime, wakeTime: effectiveWakeTime)

    // Don't apply penalty in early morning (before wake time or < 6 hours after wake)
    if hoursAfterWake < 6.0 {
        return 0.0
    }

    // Sleep window typically starts at 16 hours after wake
    let sleepWindowStart: Double = 16.0

    // If not past sleep window start, no penalty
    guard hoursAfterWake >= sleepWindowStart else {
        return 0.0
    }

    // Calculate hours past sleep window start
    let hoursPastSleepWindow = hoursAfterWake - sleepWindowStart

    // Apply progressive penalty based on how long past sleep window
    if hoursPastSleepWindow <= 1.0 {
        return 0.5
    } else if hoursPastSleepWindow <= 2.0 {
        return 1.0
    } else if hoursPastSleepWindow <= 4.0 {
        return 1.5
    } else {
        return 2.5
    }
}

/// Check if a time is after target bedtime
func isPastBedtime(time: Date, targetSleepTime: Date) -> Bool {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: time)

    let targetBedtime = calendar.date(bySettingHour: calendar.component(.hour, from: targetSleepTime),
                                     minute: calendar.component(.minute, from: targetSleepTime),
                                     second: 0, of: today) ?? today

    return time > targetBedtime
}

/// Convert 0-6 scale to percentage using the waking-range normalization
func energyToPercentage(_ score: Double) -> Int {
    return EnergyScoringEngine.convertEnergyScoreToPercentage(score)
}

// MARK: - Additional Missing Types

/// Cross-talk effects between the three pillars
struct CrossTalkEffects: Codable {
    let metabolicNeural: Double         // Glucose-dopamine interactions
    let circadianMetabolic: Double      // Meal timing effects
    let neuralCircadian: Double         // Cognitive capacity modulation
    let lightDopamine: Double           // Light exposure → dopamine boost
    let totalEffect: Double             // Sum of all cross-talk effects

    /// Empty cross-talk effects for fallback scenarios
    static let none = CrossTalkEffects(
        metabolicNeural: 0.0,
        circadianMetabolic: 0.0,
        neuralCircadian: 0.0,
        lightDopamine: 0.0,
        totalEffect: 0.0
    )

    /// Calculate total effect from individual components
    static func calculateTotal(
        metabolicNeural: Double,
        circadianMetabolic: Double,
        neuralCircadian: Double,
        lightDopamine: Double = 0.0
    ) -> CrossTalkEffects {
        let total = metabolicNeural + circadianMetabolic + neuralCircadian + lightDopamine
        return CrossTalkEffects(
            metabolicNeural: metabolicNeural,
            circadianMetabolic: circadianMetabolic,
            neuralCircadian: neuralCircadian,
            lightDopamine: lightDopamine,
            totalEffect: total
        )
    }
}

/// Feedback data for learning individual cross-talk sensitivities
struct MitochondrialFeedback: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let reportedEnergyLevel: Int        // 1-6 scale user reported
    let predictedEnergyScore: Double    // What our model predicted
    let pillarPredictions: PillarBreakdown? // Individual pillar predictions
    let crossTalkEffects: CrossTalkEffects? // Cross-talk effects applied
    let contextualFactors: [String: String] // Additional context (meal quality, etc.)
    let feedbackSource: FeedbackSource  // How this feedback was collected

    /// Prediction error for learning
    var predictionError: Double {
        return Double(reportedEnergyLevel) - predictedEnergyScore
    }

    /// Absolute prediction error
    var absoluteError: Double {
        return abs(predictionError)
    }
}

/// Source of energy feedback for weighting learning
enum FeedbackSource: String, Codable {
    case focusBlock = "focus_block"         // From focus block completion
    case quickCheckIn = "quick_checkin"     // From energy check-in
    case morningReflection = "morning_reflection" // From morning reflection
    case eveningReflection = "evening_reflection" // From evening reflection
    case autoInferred = "auto_inferred"     // Inferred from behavior patterns

    /// Confidence weight for learning (higher = more trusted)
    var learningWeight: Double {
        switch self {
        case .focusBlock: return 1.0        // Most trusted - actual work performed
        case .quickCheckIn: return 0.7      // Good - direct user input
        case .morningReflection: return 0.8 // Good - reflective assessment
        case .eveningReflection: return 0.6 // Moderate - end of day fatigue
        case .autoInferred: return 0.3      // Lower - algorithmic inference
        }
    }
}

/// Compatibility result for existing energy system
struct EnergyResult {
    let score: Double
    let percentage: Int
    let timestamp: Date
    let method: String
}