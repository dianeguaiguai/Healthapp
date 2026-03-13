import Foundation

// MARK: - Enhanced Meal Models with Quality Tracking

/// Enhanced meal entry with quality, size, and post-meal movement tracking
struct EnhancedMealEntry: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let mealQuality: Int                    // 1-5 scale (processed → whole foods)
    let estimatedSize: MealSize            // Small/Medium/Large
    let postMealMovement: Bool             // Movement within 30min detected
    let movementMinutes: Int               // Minutes of post-meal movement
    let qualityInputMethod: MealQualityInputMethod // How quality was determined
    let photoURL: URL?                     // Photo for AI analysis (if used)
    // New 3-input model fields (nil/false for legacy entries — backward-compatible defaults)
    var macroFocus: MacroFocus? = nil      // nil → fall back to legacy quality path
    var isProcessed: Bool = false          // false for legacy entries

    private enum CodingKeys: String, CodingKey {
        case id, timestamp, mealQuality, estimatedSize, postMealMovement
        case movementMinutes, qualityInputMethod, photoURL, macroFocus, isProcessed
    }

    /// Calculate energy impact of this meal based on quality, size, movement, and time since consumed
    func calculateEnergyImpact(at currentTime: Date = Date()) -> MealEnergyImpact {
        let hoursSinceMeal = currentTime.timeIntervalSince(timestamp) / 3600.0
        let glucoseResponse = estimateGlucoseResponse(hoursSince: hoursSinceMeal)

        return MealEnergyImpact(
            mealId: id,
            hoursSinceMeal: hoursSinceMeal,
            glucoseResponse: glucoseResponse,
            energyDelta: calculateEnergyDelta(glucoseResponse: glucoseResponse),
            phase: determineMetabolicPhase(hoursSince: hoursSinceMeal),
            confidence: calculateImpactConfidence()
        )
    }

    /// Estimate glucose response curve based on meal characteristics
    private func estimateGlucoseResponse(hoursSince: Double) -> GlucoseResponse {
        // Base glucose spike based on meal quality and size
        let baseSpike = calculateBaseGlucoseSpike()
        let movementReduction = postMealMovement ? 0.3 : 0.0 // 30% reduction with movement

        let adjustedSpike = baseSpike * (1.0 - movementReduction)

        // Time-based glucose curve
        let currentLevel = calculateGlucoseLevel(
            peakSpike: adjustedSpike,
            hoursSince: hoursSince
        )

        return GlucoseResponse(
            peakSpike: adjustedSpike,
            currentLevel: currentLevel,
            timeToBaseline: estimateTimeToBaseline(),
            movementEffect: movementReduction
        )
    }

    /// Calculate base glucose spike from meal quality and size
    private func calculateBaseGlucoseSpike() -> Double {
        // Glucose spike scale: 0.0 (no spike) to 1.0 (maximum spike)
        let qualityMultiplier: Double = switch mealQuality {
            case 1: 1.0      // Processed food - maximum spike
            case 2: 0.8      // Mixed - high spike
            case 3: 0.6      // Balanced - moderate spike
            case 4: 0.4      // Healthy - low spike
            case 5: 0.2      // Optimal whole foods - minimal spike
            default: 0.6     // Default to moderate
        }

        let sizeMultiplier = estimatedSize.glucoseMultiplier

        return qualityMultiplier * sizeMultiplier
    }

    /// Calculate glucose level at specific time after eating
    private func calculateGlucoseLevel(peakSpike: Double, hoursSince: Double) -> Double {
        // Glucose response curve: peaks at ~45 min, returns to baseline by ~3-4 hours
        switch hoursSince {
        case 0.0..<0.25:    // 0-15 min: Rising
            return peakSpike * (hoursSince / 0.25) * 0.5
        case 0.25..<0.75:   // 15-45 min: Peak phase
            let peakProgress = (hoursSince - 0.25) / 0.5
            return peakSpike * (0.5 + 0.5 * sin(peakProgress * .pi))
        case 0.75..<2.0:    // 45 min - 2 hours: Declining
            let declineProgress = (hoursSince - 0.75) / 1.25
            return peakSpike * (1.0 - declineProgress * 0.7)
        case 2.0..<4.0:     // 2-4 hours: Returning to baseline
            let baselineProgress = (hoursSince - 2.0) / 2.0
            return peakSpike * 0.3 * (1.0 - baselineProgress)
        default:            // 4+ hours: Baseline
            return 0.0
        }
    }

    /// Estimate time for glucose to return to baseline
    private func estimateTimeToBaseline() -> Double {
        switch mealQuality {
        case 1...2: return postMealMovement ? 3.5 : 4.5  // Processed food
        case 3:     return postMealMovement ? 3.0 : 3.5  // Balanced
        case 4...5: return postMealMovement ? 2.5 : 3.0  // Healthy whole foods
        default:    return 3.5
        }
    }

    /// Calculate energy delta based on glucose response
    private func calculateEnergyDelta(glucoseResponse: GlucoseResponse) -> Double {
        let currentLevel = glucoseResponse.currentLevel
        let hoursSince = currentTime.timeIntervalSince(timestamp) / 3600.0

        // Energy impact depends on glucose level and phase
        switch hoursSince {
        case 0.0..<0.5:     // Immediate post-meal: slight energy boost
            return 0.1
        case 0.5..<1.5:     // Peak phase: depends on glucose stability
            if currentLevel > 0.7 {  // High glucose
                return postMealMovement ? -0.2 : -0.5  // Crash coming
            } else {
                return postMealMovement ? +0.3 : +0.1  // Stable energy
            }
        case 1.5..<3.0:     // Decline phase: glucose crash risk
            if currentLevel > 0.5 {  // Still elevated
                return postMealMovement ? -0.1 : -0.4  // Energy dip
            } else {
                return postMealMovement ? +0.2 : 0.0   // Stabilizing
            }
        default:            // Baseline: minimal effect
            return 0.0
        }
    }

    /// Determine current metabolic phase
    private func determineMetabolicPhase(hoursSince: Double) -> MetabolicPhase {
        switch hoursSince {
        case 0.0..<0.5:     return .absorption    // Digestion starting
        case 0.5..<1.5:     return .peak         // Peak glucose response
        case 1.5..<3.0:     return .decline      // Glucose declining
        case 3.0..<5.0:     return .stabilizing  // Returning to baseline
        default:            return .baseline     // Back to fasting state
        }
    }

    /// Calculate confidence in energy impact estimate
    private func calculateImpactConfidence() -> Double {
        var confidence = qualityInputMethod.baseConfidence

        // Higher confidence with movement data
        if postMealMovement && movementMinutes > 0 {
            confidence += 0.1
        }

        // Higher confidence for recent meals
        let hoursSince = Date().timeIntervalSince(timestamp) / 3600.0
        if hoursSince <= 4.0 {
            confidence += 0.1
        }

        return min(confidence, 1.0)
    }

    /// Get current time (for testing/mocking)
    private var currentTime: Date {
        return Date()
    }
}

/// Meal quality levels with emoji representation
/// Based on NOVA classification system, focusing on processing level and metabolic impact
enum MealQualityLevel: Int, Codable, CaseIterable {
    case ultraProcessed = 1    // 🍟 Fast food, packaged snacks, high sugar
    case processed = 2          // 🥫 Canned, refined, convenience foods
    case minimallyProcessed = 3 // 🍳 Cooked whole foods, simple prep
    case wholeFoods = 4         // 🥗 Fresh, unprocessed ingredients
    case nutrientDense = 5     // 🥑 Optimal combinations with fiber/protein/fats

    var emoji: String {
        switch self {
        case .ultraProcessed: return "🍟"
        case .processed: return "🥫"
        case .minimallyProcessed: return "🍳"
        case .wholeFoods: return "🥗"
        case .nutrientDense: return "🥑"
        }
    }

    var description: String {
        switch self {
        case .ultraProcessed: return "Ultra-Processed"
        case .processed: return "Processed"
        case .minimallyProcessed: return "Minimally Processed"
        case .wholeFoods: return "Whole Foods"
        case .nutrientDense: return "Nutrient-Dense"
        }
    }
    
    /// Short description for compact UI displays (comparison tables)
    var shortDescription: String {
        switch self {
        case .ultraProcessed: return "Fast Food"
        case .processed: return "Packaged"
        case .minimallyProcessed: return "Cooked"
        case .wholeFoods: return "Fresh"
        case .nutrientDense: return "Optimal"
        }
    }

    var detailedDescription: String {
        switch self {
        case .ultraProcessed: return "Fast food, packaged snacks, high sugar. High glucose spike, energy crash likely."
        case .processed: return "Canned, refined, convenience foods. Moderate-high spike, some energy dip."
        case .minimallyProcessed: return "Cooked whole foods, simple prep. Moderate spike, stable energy."
        case .wholeFoods: return "Fresh, unprocessed ingredients. Low spike, sustained energy."
        case .nutrientDense: return "Optimal combinations with fiber/protein/fats. Minimal spike, stable energy."
        }
    }

    /// Color for UI display
    var color: String {
        switch self {
        case .ultraProcessed: return "red"
        case .processed: return "orange"
        case .minimallyProcessed: return "yellow"
        case .wholeFoods: return "green"
        case .nutrientDense: return "blue"
        }
    }
}

// MARK: - Macro Focus
/// Dominant macronutrient focus of a meal — drives Digestion Tax intensity
enum MacroFocus: String, Codable, CaseIterable {
    case protein    // 🥩
    case balanced   // 🥗
    case carb       // 🍞

    var emoji: String {
        switch self {
        case .protein:  return "🥩"
        case .balanced: return "🥗"
        case .carb:     return "🍞"
        }
    }

    var shortName: String {
        switch self {
        case .protein:  return "Protein"
        case .balanced: return "Balanced"
        case .carb:     return "Carb"
        }
    }

    /// Scales the Digestion Tax peak: protein is lightest, carb is heaviest
    var intensityMultiplier: Double {
        switch self {
        case .protein:  return 0.6
        case .balanced: return 1.0
        case .carb:     return 1.4
        }
    }
}

/// Meal size with glucose impact multipliers
enum MealSize: String, Codable, CaseIterable {
    case small = "Small"
    case medium = "Medium"
    case large = "Large"

    var glucoseMultiplier: Double {
        switch self {
        case .small: return 0.7     // 70% of base glucose response
        case .medium: return 1.0    // 100% (baseline)
        case .large: return 1.4     // 140% of base response
        }
    }

    var description: String {
        switch self {
        case .small: return "Small portion"
        case .medium: return "Medium portion"
        case .large: return "Large portion"
        }
    }

    var icon: String {
        switch self {
        case .small: return "circle.fill"
        case .medium: return "circle.circle.fill"
        case .large: return "circle.circle.circle.fill"
        }
    }
}

/// How meal quality was determined
enum MealQualityInputMethod: String, Codable {
    case emojiPicker = "emoji_picker"           // Free tier: user selected emoji
    case aiPhotoAnalysis = "ai_photo_analysis"  // Paid tier: AI analyzed photo
    case defaultAssumption = "default"         // System default when no input

    var baseConfidence: Double {
        switch self {
        case .emojiPicker: return 0.8           // User knows their food
        case .aiPhotoAnalysis: return 0.9       // AI analysis is quite accurate
        case .defaultAssumption: return 0.4     // Low confidence guess
        }
    }

    var description: String {
        switch self {
        case .emojiPicker: return "User selected"
        case .aiPhotoAnalysis: return "AI analyzed"
        case .defaultAssumption: return "System default"
        }
    }
}

/// Glucose response characteristics for a meal
struct GlucoseResponse: Codable {
    let peakSpike: Double           // Maximum glucose elevation (0-1 scale)
    let currentLevel: Double        // Current glucose level (0-1 scale)
    let timeToBaseline: Double      // Hours to return to baseline
    let movementEffect: Double      // Reduction from post-meal movement

    /// Whether this represents a glucose crash risk
    var isCrashRisk: Bool {
        return peakSpike > 0.7 && movementEffect < 0.2
    }

    /// Quality rating for this glucose response
    var stabilityRating: GlucoseStability {
        if peakSpike <= 0.3 {
            return .excellent
        } else if peakSpike <= 0.5 {
            return .good
        } else if peakSpike <= 0.7 {
            return .moderate
        } else if movementEffect > 0.2 {
            return .poor
        } else {
            return .unstable
        }
    }
}

/// Glucose stability rating
enum GlucoseStability: String, Codable {
    case excellent  // Minimal glucose impact
    case good       // Low impact, stable
    case moderate   // Some impact, manageable
    case poor       // High impact but mitigated
    case unstable   // High impact, crash risk

    var description: String {
        switch self {
        case .excellent: return "Excellent stability"
        case .good: return "Good stability"
        case .moderate: return "Moderate impact"
        case .poor: return "Poor stability"
        case .unstable: return "Crash risk"
        }
    }

    var color: String {
        switch self {
        case .excellent: return "green"
        case .good: return "blue"
        case .moderate: return "yellow"
        case .poor: return "orange"
        case .unstable: return "red"
        }
    }
}

/// Current metabolic phase after eating
enum MetabolicPhase: String, Codable {
    case absorption     // 0-30 min: Digestion beginning
    case peak          // 30-90 min: Peak glucose response
    case decline       // 90-180 min: Glucose declining
    case stabilizing   // 3-5 hours: Returning to baseline
    case baseline      // 5+ hours: Back to fasting state

    var description: String {
        switch self {
        case .absorption: return "Absorbing nutrients"
        case .peak: return "Peak glucose response"
        case .decline: return "Glucose declining"
        case .stabilizing: return "Stabilizing"
        case .baseline: return "Baseline state"
        }
    }

    var energyExpectation: String {
        switch self {
        case .absorption: return "Slight energy boost"
        case .peak: return "Energy depends on meal quality"
        case .decline: return "Watch for energy dip"
        case .stabilizing: return "Energy stabilizing"
        case .baseline: return "Steady baseline energy"
        }
    }
}

/// Complete energy impact analysis for a meal
struct MealEnergyImpact: Codable {
    let mealId: UUID
    let hoursSinceMeal: Double
    let glucoseResponse: GlucoseResponse
    let energyDelta: Double             // -1.0 to +1.0 energy impact
    let phase: MetabolicPhase
    let confidence: Double              // 0-1 confidence in this analysis

    /// Whether this meal is currently having a negative energy impact
    var isNegativeImpact: Bool {
        return energyDelta < -0.2
    }

    /// Whether this meal is currently boosting energy
    var isPositiveImpact: Bool {
        return energyDelta > 0.2
    }

    /// Recommendation based on current state
    var recommendation: String? {
        if isNegativeImpact && phase == .decline {
            return "Consider a 5-10 minute walk to help stabilize blood sugar"
        } else if glucoseResponse.isCrashRisk && phase == .peak {
            return "Blood sugar spike detected - movement could help prevent crash"
        } else if isPositiveImpact {
            return "Good metabolic response - energy should remain stable"
        }
        return nil
    }
}

/// AI photo analysis result for meal classification
struct MealPhotoAnalysisResult: Codable {
    let qualityScore: Int               // 1-5 quality rating
    let confidence: Double              // 0-1 AI confidence
    let detectedFoods: [String]        // Identified food items
    let processingLevel: String         // "highly_processed", "minimally_processed", "whole_foods"
    let macroEstimate: MacroEstimate?   // Estimated macronutrient breakdown
    let analysisTimestamp: Date
    let modelVersion: String            // AI model version for tracking

    /// Convert to meal quality level
    var qualityLevel: MealQualityLevel {
        return MealQualityLevel(rawValue: qualityScore) ?? .minimallyProcessed
    }
}

/// Estimated macronutrient breakdown
struct MacroEstimate: Codable {
    let proteinPercent: Double          // 0-100
    let carbPercent: Double            // 0-100
    let fatPercent: Double             // 0-100
    let fiberGrams: Double?            // Estimated fiber content
    let sugarGrams: Double?            // Estimated sugar content

    /// Whether this macro profile supports stable glucose
    var isGlucoseStable: Bool {
        return proteinPercent >= 15 && // Adequate protein
               fatPercent >= 20 &&     // Adequate fat to slow absorption
               (sugarGrams ?? 0) <= 20 // Limited added sugars
    }
}

/// Post-meal movement tracking
struct PostMealMovementData: Codable {
    let mealId: UUID
    let detectionMethod: MovementDetectionMethod
    let movementMinutes: Int
    let stepCount: Int?                 // If available from HealthKit
    let heartRateElevation: Bool?       // If available from HealthKit
    let detectedAt: Date

    /// Quality rating for this movement
    var movementQuality: MovementQuality {
        switch movementMinutes {
        case 0:         return .none
        case 1...4:     return .minimal
        case 5...9:     return .light
        case 10...19:   return .moderate
        case 20...:     return .excellent
        default:        return .none
        }
    }
}

/// How post-meal movement was detected
enum MovementDetectionMethod: String, Codable {
    case healthKitSteps = "healthkit_steps"
    case healthKitWorkout = "healthkit_workout"
    case manualEntry = "manual_entry"
    case autoInferred = "auto_inferred"

    var reliability: Double {
        switch self {
        case .healthKitSteps: return 0.8
        case .healthKitWorkout: return 0.9
        case .manualEntry: return 0.7
        case .autoInferred: return 0.5
        }
    }
}

/// Quality rating for post-meal movement
enum MovementQuality: String, Codable {
    case none       // 0 minutes
    case minimal    // 1-4 minutes
    case light      // 5-9 minutes
    case moderate   // 10-19 minutes
    case excellent  // 20+ minutes

    var description: String {
        switch self {
        case .none: return "No movement"
        case .minimal: return "Brief movement"
        case .light: return "Light movement"
        case .moderate: return "Good movement"
        case .excellent: return "Excellent movement"
        }
    }

    var glucoseBenefit: String {
        switch self {
        case .none: return "No glucose regulation benefit"
        case .minimal: return "Minimal glucose regulation"
        case .light: return "Some glucose uptake improvement"
        case .moderate: return "Good glucose regulation"
        case .excellent: return "Excellent glucose control"
        }
    }
}

// MARK: - EnhancedMealEntry Decodable (backward-compatible)
// Custom decoder uses decodeIfPresent for macroFocus/isProcessed so old CloudKit/JSON
// records without those keys decode safely (macroFocus=nil, isProcessed=false).
extension EnhancedMealEntry {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id                  = try c.decode(UUID.self, forKey: .id)
        timestamp           = try c.decode(Date.self, forKey: .timestamp)
        mealQuality         = try c.decode(Int.self, forKey: .mealQuality)
        estimatedSize       = try c.decode(MealSize.self, forKey: .estimatedSize)
        postMealMovement    = try c.decode(Bool.self, forKey: .postMealMovement)
        movementMinutes     = try c.decode(Int.self, forKey: .movementMinutes)
        qualityInputMethod  = try c.decode(MealQualityInputMethod.self, forKey: .qualityInputMethod)
        photoURL            = try c.decodeIfPresent(URL.self, forKey: .photoURL)
        macroFocus          = try c.decodeIfPresent(MacroFocus.self, forKey: .macroFocus)
        isProcessed         = try c.decodeIfPresent(Bool.self, forKey: .isProcessed) ?? false
    }
}

// MARK: - Extensions

extension Array where Element == EnhancedMealEntry {
    /// Get meals within the last specified hours
    func recent(hours: Int) -> [EnhancedMealEntry] {
        let cutoffTime = Date().addingTimeInterval(-Double(hours * 3600))
        return self.filter { $0.timestamp >= cutoffTime }
    }

    /// Get meals for a specific date
    func forDate(_ date: Date) -> [EnhancedMealEntry] {
        let calendar = Calendar.current
        return self.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }

    /// Get today's meals
    func today() -> [EnhancedMealEntry] {
        return forDate(Date())
    }

    /// Calculate average meal quality for the period
    var averageQuality: Double {
        guard !isEmpty else { return 3.0 } // Default to balanced
        return self.reduce(0) { $0 + Double($1.mealQuality) } / Double(count)
    }

    /// Get meals that may be causing current energy impact
    func currentlyImpactful(at time: Date = Date()) -> [EnhancedMealEntry] {
        return self.filter { meal in
            let impact = meal.calculateEnergyImpact(at: time)
            return abs(impact.energyDelta) > 0.1 && impact.confidence > 0.5
        }
    }

    /// Get meals with post-meal movement
    var withMovement: [EnhancedMealEntry] {
        return self.filter { $0.postMealMovement }
    }

    /// Percentage of meals with post-meal movement
    var movementPercentage: Double {
        guard !isEmpty else { return 0.0 }
        return Double(withMovement.count) / Double(count) * 100.0
    }
}

// MARK: - Constants

struct MealConstants {
    static let postMealMovementWindowMinutes = 30
    static let glucoseBaselineHours = 4.0
    static let minimumMovementMinutes = 5
    static let optimalMovementMinutes = 15
    static let glucoseSpikeThreshold = 0.6
    static let energyImpactThreshold = 0.2
}