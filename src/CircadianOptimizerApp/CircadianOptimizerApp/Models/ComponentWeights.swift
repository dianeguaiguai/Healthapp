import Foundation

// MARK: - Component Weights Model

/// Adaptive weights for the enhanced energy equation components
/// FocusScore = W1×Circadian + W2×Dopamine + W3×Recovery + W4×Caffeine + W5×AttentionFatigue
struct ComponentWeights: Codable {
    var circadian: Double
    var dopamine: Double
    var recovery: Double
    var caffeine: Double
    var attentionFatigue: Double

    /// Timestamp when these weights were last updated
    var lastUpdated: Date

    /// Number of feedback samples used to learn these weights
    var sampleCount: Int

    /// Learning stage when these weights were calculated
    var learningStage: LearningStage

    /// Default baseline weights based on research and general population
    static let baseline = ComponentWeights(
        circadian: 0.4,        // 40% - Circadian rhythm is fundamental
        dopamine: 0.25,        // 25% - Motivation and novelty effects
        recovery: 0.2,         // 20% - Recovery sessions + exercise
        caffeine: 0.1,         // 10% - Caffeine timing effects
        attentionFatigue: 0.15, // 15% - Session count and breaks
        lastUpdated: Date(),
        sampleCount: 0,
        learningStage: .unified
    )

    init(circadian: Double, dopamine: Double, recovery: Double, caffeine: Double, attentionFatigue: Double, lastUpdated: Date, sampleCount: Int, learningStage: LearningStage) {
        self.circadian = circadian
        self.dopamine = dopamine
        self.recovery = recovery
        self.caffeine = caffeine
        self.attentionFatigue = attentionFatigue
        self.lastUpdated = lastUpdated
        self.sampleCount = sampleCount
        self.learningStage = learningStage
    }

    /// Ensure weights sum to 1.0 (normalize if needed)
    mutating func normalize() {
        let total = circadian + dopamine + recovery + caffeine + attentionFatigue
        if total > 0 {
            circadian /= total
            dopamine /= total
            recovery /= total
            caffeine /= total
            attentionFatigue /= total
        }
    }

    /// Get weight for a specific component
    func weight(for component: EnergyComponent) -> Double {
        switch component {
        case .circadian:
            return circadian
        case .dopamine:
            return dopamine
        case .recovery:
            return recovery
        case .caffeine:
            return caffeine
        case .attentionFatigue:
            return attentionFatigue
        }
    }

    /// Update weight for a specific component
    mutating func setWeight(for component: EnergyComponent, to weight: Double) {
        switch component {
        case .circadian:
            circadian = weight
        case .dopamine:
            dopamine = weight
        case .recovery:
            recovery = weight
        case .caffeine:
            caffeine = weight
        case .attentionFatigue:
            attentionFatigue = weight
        }
    }
}

// MARK: - Energy Component Enum

/// Represents the different components of the enhanced energy equation
enum EnergyComponent: String, CaseIterable, Codable {
    case circadian = "circadian"
    case dopamine = "dopamine"
    case recovery = "recovery"
    case caffeine = "caffeine"
    case attentionFatigue = "attentionFatigue"

    var displayName: String {
        switch self {
        case .circadian:
            return "Circadian Rhythm"
        case .dopamine:
            return "Motivation & Novelty"
        case .recovery:
            return "Recovery & Exercise"
        case .caffeine:
            return "Caffeine Effects"
        case .attentionFatigue:
            return "Attention & Fatigue"
        }
    }
}

// MARK: - Prediction Accuracy Tracking

/// Tracks prediction accuracy for adaptive weight learning
struct PredictionSample: Codable {
    let id: UUID
    let timestamp: Date
    let hour: Int

    /// Predicted energy score using component weights
    let predictedScore: Double

    /// Actual energy score from user feedback
    let actualScore: Double

    /// Component scores at time of prediction
    let componentScores: [EnergyComponent: Double]

    /// Component weights used for this prediction
    let weightsUsed: ComponentWeights

    /// Prediction error (actual - predicted)
    var predictionError: Double {
        return actualScore - predictedScore
    }

    /// Squared error for learning algorithms
    var squaredError: Double {
        return predictionError * predictionError
    }

    init(id: UUID = UUID(), timestamp: Date, hour: Int, predictedScore: Double, actualScore: Double, componentScores: [EnergyComponent: Double], weightsUsed: ComponentWeights) {
        self.id = id
        self.timestamp = timestamp
        self.hour = hour
        self.predictedScore = predictedScore
        self.actualScore = actualScore
        self.componentScores = componentScores
        self.weightsUsed = weightsUsed
    }
}