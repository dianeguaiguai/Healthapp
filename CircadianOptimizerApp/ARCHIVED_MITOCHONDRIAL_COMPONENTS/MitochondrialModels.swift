import Foundation

// MARK: - Core Mitochondrial Energy Models

/// The main result structure for the 3-pillar mitochondrial energy calculation
struct CellularEnergyResult: Codable {
    let totalScore: Double              // Final energy score (0-6 scale)
    let percentage: Int                 // Percentage representation (0-100%)
    let pillarBreakdown: PillarBreakdown // Individual pillar contributions
    let crossTalkEffects: CrossTalkEffects // Biological system interactions
    let calculationMetadata: CalculationMetadata // Debug and validation info

    /// Convert to existing EnergyResult for compatibility
    func toEnergyResult() -> EnergyResult {
        return EnergyResult(
            score: totalScore,
            percentage: percentage,
            timestamp: calculationMetadata.calculatedAt,
            method: calculationMetadata.calculationMethod
        )
    }
}

/// Breakdown of the three energy pillars and their individual contributions
struct PillarBreakdown: Codable {
    let metabolic: PillarScore          // Metabolic Stability (40% weight)
    let circadian: PillarScore          // Circadian Alignment (35% weight)
    let neural: PillarScore             // Neural Resource State (25% weight)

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
}

/// Individual component contribution within a pillar
struct ComponentScore: Codable {
    let name: String                    // Component identifier
    let value: Double                   // Component's contribution
    let weight: Double                  // Component's weight in pillar
    let description: String             // Human-readable description
    let dataSource: String              // Where this data came from
}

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

/// Metadata about the energy calculation for debugging and validation
struct CalculationMetadata: Codable {
    let calculationMethod: String       // "MITOCHONDRIAL_3PILLAR" or "TCM_FALLBACK"
    let errorReason: String?            // If fallback was used, why
    let calculatedAt: Date              // When calculation was performed
    let cacheHit: Bool                  // Whether result came from cache
    let processingTimeMs: Double?       // Time taken for calculation
    let dataSourcesUsed: [String]       // What data sources were available
    let appliedEffects: [String]        // What cross-talk effects were applied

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

/// The three energy pillars in our mitochondrial model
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

/// Adaptive weights for the three pillars (learned from user feedback)
struct MitochondrialWeights: Codable {
    var metabolicWeight: Double
    var circadianWeight: Double
    var neuralWeight: Double

    /// Initialize with default weights
    init() {
        self.metabolicWeight = EnergyPillar.metabolic.defaultWeight
        self.circadianWeight = EnergyPillar.circadian.defaultWeight
        self.neuralWeight = EnergyPillar.neural.defaultWeight
    }

    /// Initialize with custom weights
    init(metabolic: Double, circadian: Double, neural: Double) {
        self.metabolicWeight = metabolic
        self.circadianWeight = circadian
        self.neuralWeight = neural
    }

    /// Normalize weights to sum to 1.0
    mutating func normalize() {
        let total = metabolicWeight + circadianWeight + neuralWeight
        guard total > 0 else {
            // Reset to defaults if invalid
            self = MitochondrialWeights()
            return
        }

        metabolicWeight /= total
        circadianWeight /= total
        neuralWeight /= total
    }

    /// Apply constraints to weights (must be between 0.1 and 0.7)
    mutating func applyConstraints() {
        metabolicWeight = clamp(metabolicWeight, min: 0.1, max: 0.7)
        circadianWeight = clamp(circadianWeight, min: 0.1, max: 0.7)
        neuralWeight = clamp(neuralWeight, min: 0.1, max: 0.7)
    }
}

/// Weights for cross-talk effects (learned from individual user feedback)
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

    /// Normalize and constrain weights (0.0 to 2.0 range)
    mutating func normalize() {
        metabolicNeuralWeight = clamp(metabolicNeuralWeight, min: 0.0, max: 2.0)
        circadianMetabolicWeight = clamp(circadianMetabolicWeight, min: 0.0, max: 2.0)
        neuralCircadianWeight = clamp(neuralCircadianWeight, min: 0.0, max: 2.0)
        lightDopamineWeight = clamp(lightDopamineWeight, min: 0.0, max: 2.0)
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

// MARK: - Helper Functions

/// Clamp value to specified range
func clamp(_ value: Double, min: Double, max: Double) -> Double {
    return Swift.max(min, Swift.min(max, value))
}

/// Clamp value to energy score range (0.5-6.0)
func clampToEnergyRange(_ value: Double) -> Double {
    return clamp(value, min: 0.5, max: 6.0)
}

/// Calculate penalty for being awake past target bedtime
/// Uses hours after wake time to determine if user should be sleeping
/// This approach is consistent with sleep debt penalty logic and handles midnight crossing correctly
/// - Parameters:
///   - currentTime: Current time
///   - targetSleepTime: Target bedtime from user preferences (used as fallback if wake time unavailable)
/// - Returns: Penalty value (0.0 = no penalty, up to 2.5 for severe past-bedtime)
func calculatePastBedtimePenalty(currentTime: Date, targetSleepTime: Date) -> Double {
    // ✅ FIX: Use hours after wake time instead of fixed bedtime comparison
    // This approach is consistent with sleep debt penalty logic and handles midnight crossing correctly
    
    // Get effective wake time (HealthKit actual wake time or user preference)
    let healthKitManager = HealthKitManager.shared
    let effectiveWakeTime = healthKitManager.getEffectiveWakeTime()
    
    // Calculate hours after wake
    let hoursAfterWake = TimeHelpers.hoursAfterWake(at: currentTime, wakeTime: effectiveWakeTime)
    
    // ✅ FIX: Don't apply penalty in early morning (before wake time or < 6 hours after wake)
    // Early morning hours (0-6h after wake) are normal wake-up times, not "past bedtime"
    if hoursAfterWake < 6.0 {
        return 0.0
    }
    
    // Sleep window typically starts at 16 hours after wake (when user should start preparing for sleep)
    // Target bedtime is around 16-18 hours after wake for most people
    // We'll use 16 hours as the threshold - if past this, apply penalty
    let sleepWindowStart: Double = 16.0
    
    // If not past sleep window start, no penalty
    guard hoursAfterWake >= sleepWindowStart else {
        return 0.0
    }
    
    // Calculate hours past sleep window start
    let hoursPastSleepWindow = hoursAfterWake - sleepWindowStart
    
    // Apply progressive penalty based on how long past sleep window:
    // - 0-1 hour past (16-17h awake): -0.5 penalty (mild - should be winding down)
    // - 1-2 hours past (17-18h awake): -1.0 penalty (moderate - past bedtime)
    // - 2-4 hours past (18-20h awake): -1.5 penalty (significant - very late)
    // - 4+ hours past (20h+ awake): -2.5 penalty (severe - extremely late)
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
/// - Parameters:
///   - time: Time to check
///   - targetSleepTime: Target bedtime from user preferences
/// - Returns: True if time is after bedtime
func isPastBedtime(time: Date, targetSleepTime: Date) -> Bool {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: time)
    
    let targetBedtime = calendar.date(bySettingHour: calendar.component(.hour, from: targetSleepTime),
                                     minute: calendar.component(.minute, from: targetSleepTime),
                                     second: 0, of: today) ?? today
    
    return time > targetBedtime
}

/// Convert 0-6 scale to percentage
func energyToPercentage(_ score: Double) -> Int {
    return Int((clamp(score, min: 0.0, max: 6.0) / 6.0) * 100)
}

/// Convert percentage to 0-6 scale
func percentageToEnergy(_ percentage: Int) -> Double {
    return (Double(clamp(Double(percentage), min: 0.0, max: 100.0)) / 100.0) * 6.0
}

// MARK: - Extensions

extension Array where Element == ComponentScore {
    /// Get total weighted contribution of all components
    var totalContribution: Double {
        return self.reduce(0) { $0 + ($1.value * $1.weight) }
    }

    /// Get component by name
    func component(named: String) -> ComponentScore? {
        return self.first { $0.name == named }
    }
}

extension Array where Element == MitochondrialFeedback {
    /// Get recent feedback within specified days
    func recent(days: Int) -> [MitochondrialFeedback] {
        let cutoffDate = Date().addingTimeInterval(-Double(days * 24 * 3600))
        return self.filter { $0.timestamp >= cutoffDate }
    }

    /// Get feedback with specific source
    func from(source: FeedbackSource) -> [MitochondrialFeedback] {
        return self.filter { $0.feedbackSource == source }
    }

    /// Calculate average prediction error
    var averagePredictionError: Double {
        guard !isEmpty else { return 0.0 }
        return self.reduce(0) { $0 + $1.predictionError } / Double(count)
    }

    /// Calculate average absolute error
    var averageAbsoluteError: Double {
        guard !isEmpty else { return 0.0 }
        return self.reduce(0) { $0 + $1.absoluteError } / Double(count)
    }
}