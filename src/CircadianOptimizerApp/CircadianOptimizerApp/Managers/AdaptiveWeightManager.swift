import Foundation
import SwiftUI

// MARK: - Adaptive Weight Manager

/// Manages adaptive weight learning for the enhanced energy equation
/// Automatically adjusts component weights based on user feedback accuracy
class AdaptiveWeightManager: ObservableObject {

    // MARK: - Published Properties

    @Published private(set) var currentWeights = ComponentWeights.baseline
    @Published private(set) var predictionSamples: [PredictionSample] = []

    // MARK: - Constants

    private let saveKey = "adaptiveWeights.v1"
    private let samplesKey = "predictionSamples.v1"
    private let maxSamples = 1000 // Keep last 1000 prediction samples
    private let minSamplesForLearning = 10 // Need at least 10 samples to start learning
    private let learningRate = 0.02 // Conservative learning rate to prevent overfitting

    // MARK: - Learning Stage Thresholds (align with existing LearningStageEngine)

    private let qualityWeightedThreshold = 20 // Switch to quality weighted at 20 samples
    private let contextAwareThreshold = 100 // Switch to context aware at 100 samples

    // MARK: - Initialization

    init() {
        loadWeights()
        loadPredictionSamples()
        updateLearningStage()
    }

    // MARK: - Public Methods

    /// Record a new prediction sample for learning
    /// Called after user provides energy feedback
    func recordPredictionSample(
        hour: Int,
        predictedScore: Double,
        actualScore: Double,
        componentScores: [EnergyComponent: Double]
    ) {
        let sample = PredictionSample(
            timestamp: Date(),
            hour: hour,
            predictedScore: predictedScore,
            actualScore: actualScore,
            componentScores: componentScores,
            weightsUsed: currentWeights
        )

        // Add new sample
        predictionSamples.append(sample)

        // Maintain sample limit
        if predictionSamples.count > maxSamples {
            predictionSamples.removeFirst(predictionSamples.count - maxSamples)
        }

        // Update learning stage
        updateLearningStage()

        // Trigger weight learning if we have enough samples
        if predictionSamples.count >= minSamplesForLearning {
            learnWeights()
        }

        // Save updated data
        savePredictionSamples()
        saveWeights()

        AppLogger.info("📊 Recorded prediction sample: predicted=\(String(format: "%.2f", predictedScore)), actual=\(String(format: "%.2f", actualScore)), error=\(String(format: "%.2f", sample.predictionError))", category: .energy)
    }

    /// Get current weights for energy calculation
    func getCurrentWeights() -> ComponentWeights {
        return currentWeights
    }

    /// Get prediction accuracy statistics
    func getAccuracyStats() -> (meanError: Double, rmse: Double, sampleCount: Int) {
        guard !predictionSamples.isEmpty else {
            return (0.0, 0.0, 0)
        }

        let errors = predictionSamples.map { $0.predictionError }
        let meanError = errors.reduce(0, +) / Double(errors.count)
        let rmse = sqrt(predictionSamples.map { $0.squaredError }.reduce(0, +) / Double(predictionSamples.count))

        return (meanError, rmse, predictionSamples.count)
    }

    /// Reset weights to baseline (for testing or user preference)
    func resetToBaseline() {
        currentWeights = ComponentWeights.baseline
        predictionSamples.removeAll()
        updateLearningStage()
        saveWeights()
        savePredictionSamples()

        AppLogger.info("🔄 Reset adaptive weights to baseline", category: .energy)
    }

    // MARK: - Private Methods

    /// Update current learning stage based on sample count
    private func updateLearningStage() {
        let sampleCount = predictionSamples.count
        let newStage: LearningStage

        if sampleCount < qualityWeightedThreshold {
            newStage = .unified
        } else if sampleCount < contextAwareThreshold {
            newStage = .qualityWeighted
        } else {
            newStage = .contextAware
        }

        if currentWeights.learningStage != newStage {
            currentWeights.learningStage = newStage
            currentWeights.sampleCount = sampleCount
            AppLogger.info("🎓 Learning stage updated: \(newStage.displayName) (\(sampleCount) samples)", category: .energy)
        }
    }

    /// Learn improved weights using gradient descent approach
    private func learnWeights() {
        guard predictionSamples.count >= minSamplesForLearning else { return }

        // Use recent samples for learning (last 100 or all if fewer)
        let recentSamples = Array(predictionSamples.suffix(100))

        // Calculate component-specific learning based on prediction errors
        var weightAdjustments: [EnergyComponent: Double] = [:]

        for component in EnergyComponent.allCases {
            let componentLearning = calculateComponentLearning(for: component, samples: recentSamples)
            weightAdjustments[component] = componentLearning
        }

        // Apply conservative weight adjustments
        applyWeightAdjustments(weightAdjustments)

        AppLogger.debug("🧠 Weight learning applied - Circadian: \(String(format: "%.3f", currentWeights.circadian)), Dopamine: \(String(format: "%.3f", currentWeights.dopamine)), Recovery: \(String(format: "%.3f", currentWeights.recovery)), Caffeine: \(String(format: "%.3f", currentWeights.caffeine)), Attention: \(String(format: "%.3f", currentWeights.attentionFatigue))", category: .energy)
    }

    /// Calculate learning adjustment for a specific component
    private func calculateComponentLearning(for component: EnergyComponent, samples: [PredictionSample]) -> Double {
        var totalAdjustment: Double = 0.0

        for sample in samples {
            guard let componentScore = sample.componentScores[component] else { continue }

            let error = sample.predictionError
            let currentWeight = sample.weightsUsed.weight(for: component)

            // Gradient-based adjustment: if error is positive and this component was high, increase weight
            // If error is negative and this component was high, decrease weight
            let gradientSignal = error * componentScore * learningRate
            totalAdjustment += gradientSignal
        }

        // Average adjustment across samples
        return totalAdjustment / Double(samples.count)
    }

    /// Apply weight adjustments while maintaining normalization
    private func applyWeightAdjustments(_ adjustments: [EnergyComponent: Double]) {
        var newWeights = currentWeights

        // Apply adjustments
        for component in EnergyComponent.allCases {
            let adjustment = adjustments[component] ?? 0.0
            let currentWeight = newWeights.weight(for: component)
            let newWeight = max(0.05, min(0.7, currentWeight + adjustment)) // Constrain weights between 5% and 70%
            newWeights.setWeight(for: component, to: newWeight)
        }

        // Normalize to ensure sum = 1.0
        newWeights.normalize()

        // Update metadata
        newWeights.lastUpdated = Date()
        newWeights.sampleCount = predictionSamples.count

        currentWeights = newWeights
    }

    // MARK: - Persistence

    private func saveWeights() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(currentWeights)
            UserDefaults.standard.set(data, forKey: saveKey)
        } catch {
            AppLogger.error("Error saving adaptive weights: \(error)", category: .energy)
        }
    }

    private func loadWeights() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            currentWeights = try decoder.decode(ComponentWeights.self, from: data)
            AppLogger.info("Loaded adaptive weights: \(currentWeights.sampleCount) samples", category: .energy)
        } catch {
            AppLogger.error("Error loading adaptive weights: \(error)", category: .energy)
            currentWeights = ComponentWeights.baseline
        }
    }

    private func savePredictionSamples() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(predictionSamples)
            UserDefaults.standard.set(data, forKey: samplesKey)
        } catch {
            AppLogger.error("Error saving prediction samples: \(error)", category: .energy)
        }
    }

    private func loadPredictionSamples() {
        guard let data = UserDefaults.standard.data(forKey: samplesKey) else {
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            predictionSamples = try decoder.decode([PredictionSample].self, from: data)
            AppLogger.info("Loaded \(predictionSamples.count) prediction samples", category: .energy)
        } catch {
            AppLogger.error("Error loading prediction samples: \(error)", category: .energy)
            predictionSamples = []
        }
    }
}