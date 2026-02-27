import Foundation

// MARK: - Adaptive Cross-Talk Learning Engine

/// Learns individual user's biological sensitivities and personalizes cross-talk effects
/// Uses gradient descent and pattern recognition to optimize prediction accuracy
class AdaptiveCrossTalkLearningEngine {

    // MARK: - Configuration
    private struct LearningConstants {
        static let learningRate: Double = 0.1
        static let minLearningRate: Double = 0.01
        static let maxLearningRate: Double = 0.3
        static let learningRateDecay: Double = 0.95
        static let regularizationStrength: Double = 0.01
        static let minSamplesForLearning: Int = 10
        static let maxFeedbackHistory: Int = 500
        static let convergenceThreshold: Double = 0.05
        static let personalizedWeightRange: ClosedRange<Double> = 0.0...2.0
    }

    // MARK: - Dependencies
    private let feedbackStorage: MitochondrialFeedbackStorage
    private let userPreferencesManager: UserPreferencesManager

    // MARK: - Learning State
    private var currentWeights: CrossTalkWeights
    private var learningHistory: [LearningIteration] = []
    private var convergenceMetrics: ConvergenceMetrics = ConvergenceMetrics()

    init(
        feedbackStorage: MitochondrialFeedbackStorage = MitochondrialFeedbackStorage.shared,
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared
    ) {
        self.feedbackStorage = feedbackStorage
        self.userPreferencesManager = userPreferencesManager
        self.currentWeights = CrossTalkWeights() // Start with defaults
        loadPersistedWeights()
    }

    // MARK: - Main Learning Interface

    /// Learn from new feedback and update cross-talk weights
    func learnFromFeedback(_ feedback: MitochondrialFeedback) async throws {
        // Store the feedback
        try await feedbackStorage.storeFeedback(feedback)

        // Check if we have enough data for learning
        let recentFeedback = try await feedbackStorage.getRecentFeedback(days: 30)
        guard recentFeedback.count >= LearningConstants.minSamplesForLearning else {
            return // Need more data before learning
        }

        // Perform learning iteration
        await performLearningIteration(with: recentFeedback)

        // Save updated weights
        try persistWeights()
    }

    /// Get current personalized cross-talk weights
    func getCurrentWeights() -> CrossTalkWeights {
        return currentWeights
    }

    /// Get learning progress and performance metrics
    func getLearningMetrics() async throws -> LearningProgressMetrics {
        let recentFeedback = try await feedbackStorage.getRecentFeedback(days: 30)
        let recentErrors = recentFeedback.map { $0.absoluteError }

        let averageError = recentErrors.isEmpty ? 0.0 : recentErrors.reduce(0, +) / Double(recentErrors.count)
        let improvementFromBaseline = calculateImprovementFromBaseline(recentErrors: recentErrors)

        return LearningProgressMetrics(
            totalFeedbackCount: recentFeedback.count,
            averagePredictionError: averageError,
            improvementFromBaseline: improvementFromBaseline,
            convergenceStatus: convergenceMetrics.status,
            personalizedWeights: currentWeights,
            confidenceLevel: calculateConfidenceLevel(),
            lastUpdated: learningHistory.last?.timestamp ?? Date()
        )
    }

    // MARK: - Learning Algorithm Implementation

    /// Perform one iteration of gradient descent learning
    private func performLearningIteration(with feedbackData: [MitochondrialFeedback]) async {
        let startTime = Date()

        // Calculate gradients for each cross-talk weight
        let gradients = calculateGradients(from: feedbackData)

        // Update weights using gradient descent
        updateWeights(using: gradients)

        // Apply constraints to keep weights in valid ranges
        applyWeightConstraints()

        // Calculate performance metrics
        let currentError = calculateAverageError(from: feedbackData)
        let previousError = learningHistory.last?.averageError ?? currentError

        // Record learning iteration
        let iteration = LearningIteration(
            timestamp: Date(),
            gradients: gradients,
            weightsAfterUpdate: currentWeights,
            averageError: currentError,
            improvementRate: (previousError - currentError) / max(previousError, 0.001),
            learningRate: getCurrentLearningRate(),
            sampleCount: feedbackData.count
        )

        learningHistory.append(iteration)

        // Limit history size
        if learningHistory.count > 100 {
            learningHistory.removeFirst()
        }

        // Update convergence metrics
        updateConvergenceMetrics(iteration: iteration)

        // Adaptive learning rate adjustment
        adjustLearningRate(basedOn: iteration)
    }

    /// Calculate gradients for cross-talk weights using prediction errors
    private func calculateGradients(from feedbackData: [MitochondrialFeedback]) -> CrossTalkGradients {
        var metabolicNeuralGradient: Double = 0.0
        var circadianMetabolicGradient: Double = 0.0
        var neuralCircadianGradient: Double = 0.0
        var lightDopamineGradient: Double = 0.0

        var validSamples = 0

        for feedback in feedbackData {
            guard let pillarData = feedback.pillarPredictions,
                  let crossTalkData = feedback.crossTalkEffects else {
                continue
            }

            let predictionError = feedback.predictionError
            let learningWeight = feedback.feedbackSource.learningWeight

            // Calculate partial derivatives for each cross-talk component
            // ∂E/∂w = prediction_error × cross_talk_contribution × learning_weight

            if crossTalkData.metabolicNeural != 0 {
                metabolicNeuralGradient += predictionError * crossTalkData.metabolicNeural * learningWeight
            }

            if crossTalkData.circadianMetabolic != 0 {
                circadianMetabolicGradient += predictionError * crossTalkData.circadianMetabolic * learningWeight
            }

            if crossTalkData.neuralCircadian != 0 {
                neuralCircadianGradient += predictionError * crossTalkData.neuralCircadian * learningWeight
            }

            if crossTalkData.lightDopamine != 0 {
                lightDopamineGradient += predictionError * crossTalkData.lightDopamine * learningWeight
            }

            validSamples += 1
        }

        // Average the gradients and apply regularization
        if validSamples > 0 {
            metabolicNeuralGradient /= Double(validSamples)
            circadianMetabolicGradient /= Double(validSamples)
            neuralCircadianGradient /= Double(validSamples)
            lightDopamineGradient /= Double(validSamples)

            // L2 regularization to prevent overfitting
            let regularization = LearningConstants.regularizationStrength
            metabolicNeuralGradient += regularization * (currentWeights.metabolicNeuralWeight - 1.0)
            circadianMetabolicGradient += regularization * (currentWeights.circadianMetabolicWeight - 1.0)
            neuralCircadianGradient += regularization * (currentWeights.neuralCircadianWeight - 1.0)
            lightDopamineGradient += regularization * (currentWeights.lightDopamineWeight - 1.0)
        }

        return CrossTalkGradients(
            metabolicNeural: metabolicNeuralGradient,
            circadianMetabolic: circadianMetabolicGradient,
            neuralCircadian: neuralCircadianGradient,
            lightDopamine: lightDopamineGradient
        )
    }

    /// Update weights using calculated gradients
    private func updateWeights(using gradients: CrossTalkGradients) {
        let learningRate = getCurrentLearningRate()

        currentWeights.metabolicNeuralWeight -= learningRate * gradients.metabolicNeural
        currentWeights.circadianMetabolicWeight -= learningRate * gradients.circadianMetabolic
        currentWeights.neuralCircadianWeight -= learningRate * gradients.neuralCircadian
        currentWeights.lightDopamineWeight -= learningRate * gradients.lightDopamine
    }

    /// Apply constraints to keep weights within valid ranges
    private func applyWeightConstraints() {
        currentWeights.metabolicNeuralWeight = clamp(
            currentWeights.metabolicNeuralWeight,
            min: LearningConstants.personalizedWeightRange.lowerBound,
            max: LearningConstants.personalizedWeightRange.upperBound
        )

        currentWeights.circadianMetabolicWeight = clamp(
            currentWeights.circadianMetabolicWeight,
            min: LearningConstants.personalizedWeightRange.lowerBound,
            max: LearningConstants.personalizedWeightRange.upperBound
        )

        currentWeights.neuralCircadianWeight = clamp(
            currentWeights.neuralCircadianWeight,
            min: LearningConstants.personalizedWeightRange.lowerBound,
            max: LearningConstants.personalizedWeightRange.upperBound
        )

        currentWeights.lightDopamineWeight = clamp(
            currentWeights.lightDopamineWeight,
            min: LearningConstants.personalizedWeightRange.lowerBound,
            max: LearningConstants.personalizedWeightRange.upperBound
        )
    }

    // MARK: - Adaptive Learning Rate Management

    /// Get current learning rate based on convergence progress
    private func getCurrentLearningRate() -> Double {
        var rate = LearningConstants.learningRate

        // Decay learning rate over time
        let iterations = learningHistory.count
        if iterations > 0 {
            rate *= pow(LearningConstants.learningRateDecay, Double(iterations / 10))
        }

        // Adaptive adjustment based on recent performance
        if learningHistory.count >= 3 {
            let recentImprovements = learningHistory.suffix(3).map { $0.improvementRate }
            let averageImprovement = recentImprovements.reduce(0, +) / Double(recentImprovements.count)

            if averageImprovement < 0 {
                // Performance getting worse - reduce learning rate
                rate *= 0.8
            } else if averageImprovement > 0.1 {
                // Good improvement - can increase learning rate slightly
                rate *= 1.1
            }
        }

        return clamp(rate, min: LearningConstants.minLearningRate, max: LearningConstants.maxLearningRate)
    }

    /// Adjust learning rate based on iteration performance
    private func adjustLearningRate(basedOn iteration: LearningIteration) {
        // This could implement more sophisticated adaptive learning rate algorithms
        // For now, basic adaptation is handled in getCurrentLearningRate()
    }

    // MARK: - Convergence and Performance Metrics

    /// Update convergence tracking metrics
    private func updateConvergenceMetrics(iteration: LearningIteration) {
        convergenceMetrics.addIteration(iteration)

        // Check for convergence
        if convergenceMetrics.isConverged {
            convergenceMetrics.status = .converged
        } else if learningHistory.count > 50 {
            convergenceMetrics.status = .learning
        } else {
            convergenceMetrics.status = .initializing
        }
    }

    /// Calculate average prediction error
    private func calculateAverageError(from feedback: [MitochondrialFeedback]) -> Double {
        let errors = feedback.map { $0.absoluteError }
        return errors.isEmpty ? 0.0 : errors.reduce(0, +) / Double(errors.count)
    }

    /// Calculate improvement from baseline (default weights)
    private func calculateImprovementFromBaseline(recentErrors: [Double]) -> Double {
        // This would compare current performance to performance with default weights
        // For now, return a simple estimate
        let currentAverage = recentErrors.isEmpty ? 0.0 : recentErrors.reduce(0, +) / Double(recentErrors.count)
        let baselineEstimate = 1.2 // Estimated baseline error

        return max(0, (baselineEstimate - currentAverage) / baselineEstimate)
    }

    /// Calculate confidence in current personalized weights
    private func calculateConfidenceLevel() -> Double {
        let sampleCount = learningHistory.count
        let stabilityScore = convergenceMetrics.stabilityScore

        var confidence = 0.0

        // Base confidence from sample count
        confidence += min(Double(sampleCount) / 30.0, 1.0) * 0.4

        // Stability contribution
        confidence += stabilityScore * 0.3

        // Convergence contribution
        switch convergenceMetrics.status {
        case .converged:
            confidence += 0.3
        case .learning:
            confidence += 0.2
        case .initializing:
            confidence += 0.1
        }

        return min(confidence, 1.0)
    }

    // MARK: - Persistence

    /// Load persisted weights from storage
    private func loadPersistedWeights() {
        if let savedWeights = userPreferencesManager.getCrossTalkWeights() {
            currentWeights = savedWeights
        }
    }

    /// Persist current weights to storage
    private func persistWeights() throws {
        userPreferencesManager.setCrossTalkWeights(currentWeights)
    }

    // MARK: - Pattern Recognition

    /// Identify user-specific patterns in cross-talk sensitivities
    func identifyPersonalizationPatterns() async throws -> PersonalizationInsights {
        let recentFeedback = try await feedbackStorage.getRecentFeedback(days: 60)

        var patterns: [String] = []
        var recommendations: [String] = []

        // Analyze metabolic-neural sensitivity
        if currentWeights.metabolicNeuralWeight > 1.5 {
            patterns.append("High glucose-dopamine sensitivity")
            recommendations.append("Focus especially on meal quality for optimal cognitive performance")
        } else if currentWeights.metabolicNeuralWeight < 0.5 {
            patterns.append("Low glucose-dopamine coupling")
            recommendations.append("Your cognition is less affected by meals than most people")
        }

        // Analyze circadian-metabolic sensitivity
        if currentWeights.circadianMetabolicWeight > 1.5 {
            patterns.append("Strong meal timing effects on sleep")
            recommendations.append("Meal timing significantly impacts your sleep quality")
        }

        // Analyze light-dopamine sensitivity
        if currentWeights.lightDopamineWeight > 1.5 {
            patterns.append("High light sensitivity for dopamine")
            recommendations.append("Morning light exposure has exceptional benefits for your energy")
        }

        // Analyze temporal patterns
        let morningFeedback = recentFeedback.filter { isMorningFeedback($0) }
        let eveningFeedback = recentFeedback.filter { isEveningFeedback($0) }

        if morningFeedback.count > eveningFeedback.count {
            patterns.append("More consistent morning energy patterns")
        }

        return PersonalizationInsights(
            identifiedPatterns: patterns,
            personalizedRecommendations: recommendations,
            confidenceLevel: calculateConfidenceLevel(),
            dataQuality: assessDataQuality(from: recentFeedback),
            learningProgress: convergenceMetrics.status
        )
    }

    // MARK: - Helper Methods

    /// Check if feedback was given in morning hours
    private func isMorningFeedback(_ feedback: MitochondrialFeedback) -> Bool {
        let hour = Calendar.current.component(.hour, from: feedback.timestamp)
        return hour >= 6 && hour <= 12
    }

    /// Check if feedback was given in evening hours
    private func isEveningFeedback(_ feedback: MitochondrialFeedback) -> Bool {
        let hour = Calendar.current.component(.hour, from: feedback.timestamp)
        return hour >= 18 && hour <= 23
    }

    /// Assess quality of feedback data for learning
    private func assessDataQuality(from feedback: [MitochondrialFeedback]) -> DataQuality {
        let highConfidenceFeedback = feedback.filter {
            $0.feedbackSource.learningWeight >= 0.7
        }

        let qualityRatio = Double(highConfidenceFeedback.count) / Double(max(feedback.count, 1))

        if qualityRatio >= 0.7 {
            return .high
        } else if qualityRatio >= 0.4 {
            return .medium
        } else {
            return .low
        }
    }
}

// MARK: - Supporting Data Structures

struct CrossTalkGradients {
    let metabolicNeural: Double
    let circadianMetabolic: Double
    let neuralCircadian: Double
    let lightDopamine: Double
}

struct LearningIteration {
    let timestamp: Date
    let gradients: CrossTalkGradients
    let weightsAfterUpdate: CrossTalkWeights
    let averageError: Double
    let improvementRate: Double
    let learningRate: Double
    let sampleCount: Int
}

class ConvergenceMetrics {
    var status: ConvergenceStatus = .initializing
    var stabilityScore: Double = 0.0
    private var recentErrors: [Double] = []

    func addIteration(_ iteration: LearningIteration) {
        recentErrors.append(iteration.averageError)

        // Keep only recent errors for stability calculation
        if recentErrors.count > 10 {
            recentErrors.removeFirst()
        }

        // Calculate stability (low variance in recent errors)
        if recentErrors.count >= 5 {
            let mean = recentErrors.reduce(0, +) / Double(recentErrors.count)
            let variance = recentErrors.map { pow($0 - mean, 2) }.reduce(0, +) / Double(recentErrors.count)
            stabilityScore = max(0, 1.0 - variance)
        }
    }

    var isConverged: Bool {
        return recentErrors.count >= 5 && stabilityScore >= 0.8
    }
}

enum ConvergenceStatus: String, Codable {
    case initializing = "Gathering initial data"
    case learning = "Learning your patterns"
    case converged = "Personalization complete"
}

struct LearningProgressMetrics {
    let totalFeedbackCount: Int
    let averagePredictionError: Double
    let improvementFromBaseline: Double
    let convergenceStatus: ConvergenceStatus
    let personalizedWeights: CrossTalkWeights
    let confidenceLevel: Double
    let lastUpdated: Date
}

struct PersonalizationInsights {
    let identifiedPatterns: [String]
    let personalizedRecommendations: [String]
    let confidenceLevel: Double
    let dataQuality: DataQuality
    let learningProgress: ConvergenceStatus
}

enum DataQuality: String, Codable {
    case high = "High quality feedback data"
    case medium = "Moderate quality feedback data"
    case low = "Limited quality feedback data"
}

// MARK: - Extensions

extension UserPreferencesManager {
    func getCrossTalkWeights() -> CrossTalkWeights? {
        // Implementation would load from UserDefaults or Core Data
        return nil
    }

    func setCrossTalkWeights(_ weights: CrossTalkWeights) {
        // Implementation would save to UserDefaults or Core Data
    }
}

// MARK: - Mock Storage Service

class MitochondrialFeedbackStorage {
    static let shared = MitochondrialFeedbackStorage()

    private var feedbackData: [MitochondrialFeedback] = []

    func storeFeedback(_ feedback: MitochondrialFeedback) async throws {
        feedbackData.append(feedback)
        // In real implementation, would persist to Core Data
    }

    func getRecentFeedback(days: Int) async throws -> [MitochondrialFeedback] {
        let cutoffDate = Date().addingTimeInterval(-Double(days * 24 * 3600))
        return feedbackData.filter { $0.timestamp >= cutoffDate }
    }

    func getAllFeedback() async throws -> [MitochondrialFeedback] {
        return feedbackData
    }
}