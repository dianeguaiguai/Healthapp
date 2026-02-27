import Foundation

// MARK: - Adaptive Learning Models for 3-Pillar Mitochondrial System

/// Enhanced dopamine state with Huberman Lab peak-trough-baseline dynamics
struct EnhancedDopamineState: Codable {
    let currentPhase: DopaminePhase         // Current dopamine phase
    let noveltyExposure: Double             // Recent task novelty (0-1)
    let successEvents: [SuccessEvent]       // Recent accomplishments
    let rewardStackingRisk: Double          // Multiple rewards → crash risk
    let baselineDepletion: Double           // Long-term motivation state
    let lastPhaseTransition: Date           // When current phase started
    let metabolicModifiers: MetabolicModifiers // Glucose impact on dopamine

    /// Calculate current dopamine score based on phase and modifiers
    func calculateDopamineScore() -> Double {
        var score = currentPhase.baselineScore

        // Add baseline depletion effect
        score += baselineDepletion

        // Add novelty boost
        score += calculateNoveltyBoost()

        // Add success boost
        score += calculateSuccessBoost()

        // Subtract reward stacking penalty
        score -= rewardStackingRisk

        // Apply metabolic modifiers (glucose crashes affect dopamine)
        score *= metabolicModifiers.glucoseMultiplier

        return clampToEnergyRange(score)
    }

    /// Calculate novelty contribution to dopamine
    private func calculateNoveltyBoost() -> Double {
        return noveltyExposure * currentPhase.noveltyMultiplier * 0.3
    }

    /// Calculate success contribution to dopamine
    private func calculateSuccessBoost() -> Double {
        let recentSuccesses = successEvents.filter { $0.timestamp >= Date().addingTimeInterval(-3600) } // Last hour
        let successBoost = min(Double(recentSuccesses.count) * 0.2, 0.6) // Max 0.6 boost
        return successBoost * currentPhase.successMultiplier
    }
}

/// Dopamine phases based on Huberman Lab research
enum DopaminePhase: Codable {
    case peak(timeInPhase: TimeInterval)     // 0-3 hours: elevated motivation
    case trough(timeInPhase: TimeInterval)   // 3-8 hours: below baseline
    case baseline(timeInPhase: TimeInterval) // 8+ hours: neutral state

    var baselineScore: Double {
        switch self {
        case .peak(let time):
            // Peak intensity decays over 3 hours
            let peakIntensity = max(0, 1.0 - (time / (3 * 3600)))
            return 3.0 + (peakIntensity * 2.0) // 3-5 range
        case .trough(let time):
            // Trough deepens over 5 hours
            let troughDepth = min(1.0, time / (5 * 3600))
            return 3.0 - (troughDepth * 1.5) // 1.5-3 range
        case .baseline:
            return 3.0 // Neutral state
        }
    }

    var noveltyMultiplier: Double {
        switch self {
        case .peak: return 0.5      // Less sensitive to novelty when already high
        case .trough: return 1.5    // More sensitive when low
        case .baseline: return 1.0  // Normal sensitivity
        }
    }

    var successMultiplier: Double {
        switch self {
        case .peak: return 0.7      // Diminishing returns when already high
        case .trough: return 1.3    // Success more impactful when low
        case .baseline: return 1.0  // Normal impact
        }
    }

    var description: String {
        switch self {
        case .peak: return "Peak motivation"
        case .trough: return "Below baseline"
        case .baseline: return "Baseline state"
        }
    }

    var nextPhaseTransition: TimeInterval {
        switch self {
        case .peak(let time): return max(0, (3 * 3600) - time)
        case .trough(let time): return max(0, (8 * 3600) - time)
        case .baseline: return 0 // Baseline can transition based on activities
        }
    }
}

/// Success event that affects dopamine
struct SuccessEvent: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let magnitude: SuccessMagnitude     // How significant the success was
    let category: SuccessCategory       // Type of success
    let description: String             // What was accomplished

    /// Dopamine boost from this success (decays over time)
    func currentBoost(at time: Date = Date()) -> Double {
        let hoursAgo = time.timeIntervalSince(timestamp) / 3600

        // Success boost decays over 2-4 hours
        let decayFactor = max(0, 1.0 - (hoursAgo / 4.0))

        return magnitude.baseBoost * decayFactor
    }
}

/// Magnitude of success for dopamine calculation
enum SuccessMagnitude: String, Codable {
    case minor      // Small wins, completed tasks
    case moderate   // Meaningful accomplishments
    case major      // Significant achievements

    var baseBoost: Double {
        switch self {
        case .minor: return 0.1
        case .moderate: return 0.3
        case .major: return 0.6
        }
    }

    var description: String {
        switch self {
        case .minor: return "Small win"
        case .moderate: return "Good accomplishment"
        case .major: return "Major achievement"
        }
    }
}

/// Category of success
enum SuccessCategory: String, Codable {
    case work           // Professional accomplishments
    case learning       // Educational achievements
    case health         // Fitness, nutrition goals
    case creative       // Creative projects
    case social         // Relationship, social goals
    case personal       // Personal development

    var description: String {
        return rawValue.capitalized
    }
}

/// Metabolic modifiers that affect dopamine
struct MetabolicModifiers: Codable {
    let glucoseMultiplier: Double       // Glucose state effect on dopamine (0.7-1.2)
    let lightExposureBonus: Double      // Light exposure dopamine boost
    let exerciseBonus: Double           // Exercise-induced dopamine
    let lastUpdated: Date

    /// Create default metabolic modifiers
    static let neutral = MetabolicModifiers(
        glucoseMultiplier: 1.0,
        lightExposureBonus: 0.0,
        exerciseBonus: 0.0,
        lastUpdated: Date()
    )

    /// Create modifiers for glucose crash scenario
    static func glucoseCrash() -> MetabolicModifiers {
        return MetabolicModifiers(
            glucoseMultiplier: 0.7,     // 30% reduction in dopamine
            lightExposureBonus: 0.0,
            exerciseBonus: 0.0,
            lastUpdated: Date()
        )
    }

    /// Create modifiers for optimal metabolic state
    static func optimized(lightBonus: Double = 0.0, exerciseBonus: Double = 0.0) -> MetabolicModifiers {
        return MetabolicModifiers(
            glucoseMultiplier: 1.1,     // 10% boost when metabolically stable
            lightExposureBonus: lightBonus,
            exerciseBonus: exerciseBonus,
            lastUpdated: Date()
        )
    }
}

/// Cognitive load state for neural resource calculation
struct CognitiveLoadState: Codable {
    let attentionFatigue: Double        // Current attention depletion (0-1)
    let cognitiveCapacity: Double       // Circadian-adjusted max capacity (0-1)
    let taskComplexity: Double          // Current task cognitive demand (0-1)
    let flowStateActive: Bool           // Deep work flow detection
    let contextSwitchingPenalty: Double // Cost of recent task switching
    let timeInCurrentTask: TimeInterval // Time spent on current task

    /// Calculate neural resource availability
    func calculateNeuralResourceScore() -> Double {
        var score = 3.0 // Base neural resource score

        // Adjust for attention fatigue
        score -= attentionFatigue * 2.0 // Max 2.0 penalty

        // Adjust for cognitive capacity (circadian modulation)
        score += (cognitiveCapacity - 0.5) * 2.0 // -1.0 to +1.0 adjustment

        // Flow state bonus
        if flowStateActive {
            score += 1.0
        }

        // Context switching penalty
        score -= contextSwitchingPenalty

        return clampToEnergyRange(score)
    }

    /// Determine if this is a good time for demanding cognitive work
    var isOptimalForDeepWork: Bool {
        return attentionFatigue < 0.3 &&
               cognitiveCapacity > 0.6 &&
               contextSwitchingPenalty < 0.2
    }
}

/// Neural resource patterns learned from user data
struct NeuralResourcePattern: Codable {
    let activityType: FocusBlockType?   // Activity this pattern applies to
    let timeOfDay: Int?                 // Hour this pattern applies to
    let cognitiveLoad: CognitiveLoadLevel // Expected cognitive load
    let dopamineSensitivity: DopamineSensitivity // How dopamine affects this activity
    let optimalDuration: TimeInterval   // Optimal duration for this activity
    let fatigueRate: Double            // How quickly fatigue accumulates
    let source: PatternSource          // How this pattern was learned
    let confidence: Double             // Confidence in this pattern (0-1)
    let sampleCount: Int               // Number of samples this pattern is based on

    /// Apply this pattern to calculate expected neural resource drain
    func predictResourceDrain(duration: TimeInterval, currentState: CognitiveLoadState) -> Double {
        let baseDrain = cognitiveLoad.baseDrainRate * (duration / 3600.0) // Per hour
        let fatigueMultiplier = 1.0 + (currentState.attentionFatigue * fatigueRate)

        return baseDrain * fatigueMultiplier
    }
}

/// Cognitive load levels for different activities
enum CognitiveLoadLevel: String, Codable {
    case minimal    // Administrative tasks, routine work
    case light      // Reading, simple problem solving
    case moderate   // Writing, moderate problem solving
    case heavy      // Complex analysis, creative work
    case extreme    // Very demanding cognitive work

    var baseDrainRate: Double {
        switch self {
        case .minimal: return 0.1
        case .light: return 0.2
        case .moderate: return 0.3
        case .heavy: return 0.5
        case .extreme: return 0.7
        }
    }

    var description: String {
        switch self {
        case .minimal: return "Minimal cognitive demand"
        case .light: return "Light mental work"
        case .moderate: return "Moderate thinking required"
        case .heavy: return "Heavy cognitive load"
        case .extreme: return "Extremely demanding"
        }
    }
}

/// How sensitive an activity is to dopamine state
enum DopamineSensitivity: String, Codable {
    case low        // Performance not much affected by dopamine
    case moderate   // Some performance impact
    case high       // Heavily dependent on dopamine state

    var multiplier: Double {
        switch self {
        case .low: return 0.3
        case .moderate: return 0.6
        case .high: return 1.0
        }
    }

    var description: String {
        switch self {
        case .low: return "Low dopamine sensitivity"
        case .moderate: return "Moderate dopamine sensitivity"
        case .high: return "High dopamine sensitivity"
        }
    }
}

/// How a pattern was learned
enum PatternSource: String, Codable {
    case userFeedback   // From user energy feedback
    case behavioral     // From behavioral analysis
    case onboarding     // From onboarding questions
    case migration      // From legacy data migration

    var reliability: Double {
        switch self {
        case .userFeedback: return 0.9
        case .behavioral: return 0.7
        case .onboarding: return 0.6
        case .migration: return 0.5
        }
    }
}

/// Metabolic patterns learned from meal and energy data
struct MetabolicPattern: Codable {
    let mealQualityRange: ClosedRange<Int> // Quality range this pattern applies to
    let mealSizeCategory: MealSize?        // Size this pattern applies to
    let postMovementRequired: Bool         // Whether movement is needed
    let timeOfDay: Int?                    // Hour this pattern applies to
    let energyImpactProfile: EnergyImpactProfile // Expected energy impact over time
    let glucoseResponseProfile: GlucoseResponseProfile // Expected glucose response
    let confidence: Double                 // Confidence in this pattern
    let sampleCount: Int                   // Number of meals this is based on
    let lastUpdated: Date                  // When pattern was last updated

    /// Predict energy impact for a meal matching this pattern
    func predictEnergyImpact(hoursSinceMeal: Double) -> Double {
        return energyImpactProfile.getImpact(at: hoursSinceMeal)
    }

    /// Check if a meal matches this pattern
    func matches(meal: EnhancedMealEntry) -> Bool {
        // Check quality range
        guard mealQualityRange.contains(meal.mealQuality) else { return false }

        // Check size if specified
        if let requiredSize = mealSizeCategory, meal.estimatedSize != requiredSize {
            return false
        }

        // Check movement requirement
        if postMovementRequired && !meal.postMealMovement {
            return false
        }

        // Check time of day if specified
        if let requiredHour = timeOfDay {
            let mealHour = Calendar.current.component(.hour, from: meal.timestamp)
            if abs(mealHour - requiredHour) > 1 { // Within 1 hour tolerance
                return false
            }
        }

        return true
    }
}

/// Energy impact profile over time after eating
struct EnergyImpactProfile: Codable {
    let impacts: [TimeImpact]           // Energy impact at different time points

    /// Get energy impact at specific time after meal
    func getImpact(at hoursSinceMeal: Double) -> Double {
        // Find the two closest time points and interpolate
        let sortedImpacts = impacts.sorted { $0.hoursAfterMeal < $1.hoursAfterMeal }

        guard !sortedImpacts.isEmpty else { return 0.0 }

        // If before first point, return first impact
        if hoursSinceMeal <= sortedImpacts.first!.hoursAfterMeal {
            return sortedImpacts.first!.energyImpact
        }

        // If after last point, return last impact
        if hoursSinceMeal >= sortedImpacts.last!.hoursAfterMeal {
            return sortedImpacts.last!.energyImpact
        }

        // Find surrounding points and interpolate
        for i in 0..<(sortedImpacts.count - 1) {
            let current = sortedImpacts[i]
            let next = sortedImpacts[i + 1]

            if hoursSinceMeal >= current.hoursAfterMeal && hoursSinceMeal <= next.hoursAfterMeal {
                let ratio = (hoursSinceMeal - current.hoursAfterMeal) / (next.hoursAfterMeal - current.hoursAfterMeal)
                return current.energyImpact + (next.energyImpact - current.energyImpact) * ratio
            }
        }

        return 0.0
    }
}

/// Energy impact at a specific time point
struct TimeImpact: Codable {
    let hoursAfterMeal: Double         // Hours after eating
    let energyImpact: Double           // Energy impact at this time (-1.0 to +1.0)
}

/// Glucose response profile for pattern matching
struct GlucoseResponseProfile: Codable {
    let peakTime: Double               // Hours to peak glucose
    let peakLevel: Double              // Peak glucose level (0-1)
    let timeToBaseline: Double         // Hours to return to baseline
    let crashRisk: Double              // Risk of energy crash (0-1)

    /// Create typical profile for meal quality
    static func forQuality(_ quality: Int, withMovement: Bool) -> GlucoseResponseProfile {
        switch quality {
        case 1...2: // Processed food
            return GlucoseResponseProfile(
                peakTime: 0.75,        // 45 min
                peakLevel: withMovement ? 0.6 : 0.9,
                timeToBaseline: withMovement ? 3.5 : 4.5,
                crashRisk: withMovement ? 0.3 : 0.8
            )
        case 3: // Balanced
            return GlucoseResponseProfile(
                peakTime: 1.0,         // 1 hour
                peakLevel: withMovement ? 0.4 : 0.6,
                timeToBaseline: withMovement ? 3.0 : 3.5,
                crashRisk: withMovement ? 0.1 : 0.3
            )
        case 4...5: // Healthy
            return GlucoseResponseProfile(
                peakTime: 1.25,        // 75 min
                peakLevel: withMovement ? 0.2 : 0.3,
                timeToBaseline: withMovement ? 2.5 : 3.0,
                crashRisk: withMovement ? 0.05 : 0.1
            )
        default:
            return GlucoseResponseProfile(peakTime: 1.0, peakLevel: 0.5, timeToBaseline: 3.5, crashRisk: 0.3)
        }
    }
}

/// Learning progress tracking
struct LearningProgress: Codable {
    let totalFeedbackSamples: Int           // Total feedback collected
    let pillarAccuracies: [String: Double]  // Accuracy for each pillar
    let crossTalkAccuracy: Double           // Cross-talk prediction accuracy
    let lastLearningUpdate: Date            // When weights were last updated
    let learningStage: AdaptiveLearningStage // Current learning stage

    /// Whether enough data is available for learning
    var canLearn: Bool {
        return totalFeedbackSamples >= 30
    }

    /// Whether learning is making good progress
    var isProgressing: Bool {
        let overallAccuracy = pillarAccuracies.values.reduce(0, +) / Double(pillarAccuracies.count)
        return overallAccuracy > 0.7 || crossTalkAccuracy > 0.6
    }
}

/// Learning stages for progressive enhancement
enum AdaptiveLearningStage: String, Codable {
    case initial        // < 20 samples: Use defaults
    case learning       // 20-50 samples: Basic learning
    case adapting       // 50-100 samples: Cross-talk learning
    case optimized      // 100+ samples: Full personalization

    var description: String {
        switch self {
        case .initial: return "Initial calibration"
        case .learning: return "Learning patterns"
        case .adapting: return "Adapting to you"
        case .optimized: return "Fully personalized"
        }
    }

    var requiredSamples: Int {
        switch self {
        case .initial: return 0
        case .learning: return 20
        case .adapting: return 50
        case .optimized: return 100
        }
    }
}

// MARK: - Extensions

extension Array where Element == SuccessEvent {
    /// Get recent successes within specified hours
    func recent(hours: Int) -> [SuccessEvent] {
        let cutoffTime = Date().addingTimeInterval(-Double(hours * 3600))
        return self.filter { $0.timestamp >= cutoffTime }
    }

    /// Calculate total dopamine boost from recent successes
    func totalBoost(at time: Date = Date()) -> Double {
        return self.reduce(0) { $0 + $1.currentBoost(at: time) }
    }

    /// Get successes by category
    func by(category: SuccessCategory) -> [SuccessEvent] {
        return self.filter { $0.category == category }
    }
}

extension Array where Element == MetabolicPattern {
    /// Find pattern that best matches a meal
    func bestMatch(for meal: EnhancedMealEntry) -> MetabolicPattern? {
        let matches = self.filter { $0.matches(meal: meal) }
        return matches.max { $0.confidence < $1.confidence }
    }

    /// Get patterns with sufficient confidence
    var confident: [MetabolicPattern] {
        return self.filter { $0.confidence > 0.6 && $0.sampleCount >= 5 }
    }
}

extension Array where Element == NeuralResourcePattern {
    /// Find pattern for specific activity and time
    func pattern(for activity: FocusBlockType, at hour: Int) -> NeuralResourcePattern? {
        return self.first { pattern in
            pattern.activityType == activity &&
            (pattern.timeOfDay == nil || abs((pattern.timeOfDay ?? hour) - hour) <= 1) &&
            pattern.confidence > 0.6
        }
    }

    /// Get patterns with high confidence
    var confident: [NeuralResourcePattern] {
        return self.filter { $0.confidence > 0.7 && $0.sampleCount >= 3 }
    }
}

// MARK: - Constants

struct AdaptiveLearningConstants {
    static let minimumSamplesForLearning = 30
    static let minimumSamplesForCrossTalk = 50
    static let maximumPatternAge = 90 * 24 * 3600.0 // 90 days
    static let confidenceDecayRate = 0.01           // Daily confidence decay
    static let learningRateMultiplier = 0.01        // Conservative learning
    static let successEventDecayHours = 4.0
    static let dopaminePhaseTransitionTolerance = 0.25 // 15 minutes
}