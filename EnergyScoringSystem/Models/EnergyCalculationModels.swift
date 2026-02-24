import Foundation

// MARK: - Energy Calculation Context

/// Context for energy calculation - supports onboarding injection
/// Universal TCM-based modifier approach: TCM base + modifiers with time decay
struct EnergyCalculationContext {
    /// Target time for calculation
    let targetTime: Date
    
    /// Current time (for time decay calculations from current to target)
    let currentTime: Date
    
    /// Temporary data injection (for onboarding baseline generation)
    let temporaryData: TemporaryHealthData?
    
    /// Calculation mode
    let mode: CalculationMode
    
    enum CalculationMode {
        case current        // Current time calculation
        case historical     // Past time (for baseline)
        case future         // Future time (with time decay)
    }
    
    /// Create context for current time calculation
    static func current(at time: Date = Date(), temporaryData: TemporaryHealthData? = nil) -> EnergyCalculationContext {
        return EnergyCalculationContext(
            targetTime: time,
            currentTime: time,
            temporaryData: temporaryData,
            mode: .current
        )
    }
    
    /// Create context for historical time calculation (baseline generation)
    static func historical(at time: Date, temporaryData: TemporaryHealthData? = nil) -> EnergyCalculationContext {
        return EnergyCalculationContext(
            targetTime: time,
            currentTime: time,
            temporaryData: temporaryData,
            mode: .historical
        )
    }
    
    /// Create context for future time calculation (with time decay)
    static func future(
        targetTime: Date,
        currentTime: Date = Date(),
        temporaryData: TemporaryHealthData? = nil
    ) -> EnergyCalculationContext {
        return EnergyCalculationContext(
            targetTime: targetTime,
            currentTime: currentTime,
            temporaryData: temporaryData,
            mode: .future
        )
    }
}

// MARK: - Temporary Health Data

/// Temporary health data for onboarding injection
/// Allows injecting simulated data for baseline generation
struct TemporaryHealthData {
    /// Meals with post-meal movement flags
    let meals: [EnhancedMealEntry]?
    
    /// Coffee logs
    let coffeeLogs: [CoffeeLog]?
    
    /// Hydration logs
    let hydrationLogs: [HydrationLog]?
    
    /// Exercise sessions
    let exerciseSessions: [ExerciseSession]?
    
    /// Light exposure data
    let lightExposure: LightExposure?
    
    init(
        meals: [EnhancedMealEntry]? = nil,
        coffeeLogs: [CoffeeLog]? = nil,
        hydrationLogs: [HydrationLog]? = nil,
        exerciseSessions: [ExerciseSession]? = nil,
        lightExposure: LightExposure? = nil
    ) {
        self.meals = meals
        self.coffeeLogs = coffeeLogs
        self.hydrationLogs = hydrationLogs
        self.exerciseSessions = exerciseSessions
        self.lightExposure = lightExposure
    }
}

// MARK: - Energy Score Result

/// Result of energy calculation with modifiers
struct EnergyScoreWithModifiers {
    /// Final energy score (0-6 scale)
    let score: Double
    
    /// TCM base score (circadian rhythm)
    let tcmBase: Double
    
    /// Modifier breakdown
    let modifiers: ModifierBreakdown
    
    /// Confidence in calculation (0-1)
    let confidence: Double
    
    /// Calculation metadata
    let metadata: EnergyCalculationMetadata?
    
    init(
        score: Double,
        tcmBase: Double,
        modifiers: ModifierBreakdown,
        confidence: Double = 1.0,
        metadata: EnergyCalculationMetadata? = nil
    ) {
        self.score = max(0.5, min(6.0, score)) // Clamp to valid range
        self.tcmBase = tcmBase
        self.modifiers = modifiers
        self.confidence = confidence
        self.metadata = metadata
    }
}

// MARK: - Modifier Breakdown

/// Breakdown of all modifiers applied
struct ModifierBreakdown {
    let metabolic: EnergyMetabolicModifiers
    let neural: NeuralModifiers
    let timeDecay: TimeDecayFactors
    
    /// Total modifier value
    var total: Double {
        return metabolic.total + neural.total + timeDecay.total
    }
}

// MARK: - Metabolic Modifiers

struct EnergyMetabolicModifiers {
    /// Post-meal energy dip/boost
    let meal: Double
    
    /// Post-meal movement boost
    let postMealMovement: Double
    
    /// Hydration boost
    let hydration: Double
    
    /// Total metabolic modifier
    var total: Double {
        return meal + postMealMovement + hydration
    }
    
    init(meal: Double = 0.0, postMealMovement: Double = 0.0, hydration: Double = 0.0) {
        self.meal = meal
        self.postMealMovement = postMealMovement
        self.hydration = hydration
    }
}

// MARK: - Neural Modifiers

struct NeuralModifiers {
    /// Caffeine boost
    let coffee: Double
    
    /// Exercise boost
    let exercise: Double
    
    /// Total neural modifier
    var total: Double {
        return coffee + exercise
    }
    
    init(coffee: Double = 0.0, exercise: Double = 0.0) {
        self.coffee = coffee
        self.exercise = exercise
    }
}

// MARK: - Time Decay Factors

struct TimeDecayFactors {
    /// Coffee decay from current to target time
    let coffeeDecay: Double
    
    /// Meal recovery from current to target time
    let mealDecay: Double
    
    /// Exercise biphasic effect (fatigue then boost)
    let exerciseDecay: Double
    
    /// Hydration metabolic boost decay
    let hydrationDecay: Double
    
    /// Post-meal movement decay
    let postMealMovementDecay: Double
    
    /// Total time decay modifier
    var total: Double {
        return coffeeDecay + mealDecay + exerciseDecay + hydrationDecay + postMealMovementDecay
    }
    
    init(
        coffeeDecay: Double = 0.0,
        mealDecay: Double = 0.0,
        exerciseDecay: Double = 0.0,
        hydrationDecay: Double = 0.0,
        postMealMovementDecay: Double = 0.0
    ) {
        self.coffeeDecay = coffeeDecay
        self.mealDecay = mealDecay
        self.exerciseDecay = exerciseDecay
        self.hydrationDecay = hydrationDecay
        self.postMealMovementDecay = postMealMovementDecay
    }
}

// MARK: - Calculation Metadata

/// Metadata about the energy calculation for debugging and validation
struct EnergyCalculationMetadata {
    let calculationMethod: String
    let processingTimeMs: Double
    let dataSourcesUsed: [String]
    let appliedEffects: [String]
    let calculatedAt: Date
    
    init(
        calculationMethod: String,
        processingTimeMs: Double,
        dataSourcesUsed: [String] = [],
        appliedEffects: [String] = [],
        calculatedAt: Date = Date()
    ) {
        self.calculationMethod = calculationMethod
        self.processingTimeMs = processingTimeMs
        self.dataSourcesUsed = dataSourcesUsed
        self.appliedEffects = appliedEffects
        self.calculatedAt = calculatedAt
    }
}

