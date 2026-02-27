import Foundation
import SwiftUI

// MARK: - Circadian Alignment Manager

/// Manages circadian alignment analysis with meal timing integration
/// Provides insights on meal timing effects on circadian rhythm
class CircadianAlignmentManager: ObservableObject {
    static let shared = CircadianAlignmentManager()
    
    // MARK: - Published Properties
    
    @Published var currentAlignment: CircadianAlignmentAnalysis?
    @Published var mealTimingInsights: [MealTimingInsight] = []
    
    // MARK: - Dependencies
    
    private let circadianCalculator: CircadianAlignmentCalculator
    private let mealTrackingManager: MealTrackingManager
    private let userPreferencesManager: UserPreferencesManager
    private var adaptiveLearningEngine: AdaptiveCrossTalkLearningEngine?
    
    // MARK: - Configuration
    
    private struct AlignmentConstants {
        static let optimalMealWindowHours: Double = 2.0  // 2 hours after wake
        static let lateMealCutoffHours: Double = 3.0      // 3 hours before sleep
        static let mealTimingAnalysisDays: Int = 7        // Analyze last 7 days
    }
    
    // MARK: - Initialization
    
    private init() {
        self.circadianCalculator = CircadianAlignmentCalculator()
        self.mealTrackingManager = MealTrackingManager.shared
        self.userPreferencesManager = UserPreferencesManager.shared
        
        // Load initial analysis
        Task {
            await updateAlignmentAnalysis()
        }
    }
    
    // MARK: - Public API
    
    /// Update circadian alignment analysis with current data
    func updateAlignmentAnalysis() async {
        do {
            let pillarScore = try await circadianCalculator.calculateCircadianAlignment()
            let meals = mealTrackingManager.todaysMeals
            let mealTiming = analyzeMealTiming(meals: meals)
            
            let analysis = CircadianAlignmentAnalysis(
                alignmentScore: pillarScore.rawScore,
                weightedContribution: pillarScore.weightedContribution,
                confidence: pillarScore.confidence,
                lightExposureScore: pillarScore.getComponent("light_exposure")?.value ?? 0.0,
                sleepTimingScore: pillarScore.getComponent("sleep_timing")?.value ?? 0.0,
                sleepQualityScore: pillarScore.getComponent("sleep_quality")?.value ?? 0.0,
                mealTimingAnalysis: mealTiming,
                timestamp: Date()
            )
            
            // Generate meal timing insights
            let insights = generateMealTimingInsights(analysis: analysis, meals: meals)
            
            DispatchQueue.main.async { [weak self] in
                self?.currentAlignment = analysis
                self?.mealTimingInsights = insights
            }
        } catch {
            AppLogger.error("Failed to update circadian alignment: \(error)", category: .energy)
        }
    }
    
    /// Analyze meal timing effects on circadian rhythm
    func analyzeMealTiming(meals: [EnhancedMealEntry]) -> MealTimingAnalysis {
        guard !meals.isEmpty else {
            return MealTimingAnalysis(
                optimalMeals: 0,
                lateMeals: 0,
                totalMeals: 0,
                averageMealTime: nil,
                timingScore: 3.0,
                recommendations: ["No meals recorded today"]
            )
        }
        
        let wakeTime = userPreferencesManager.wakeTime
        let sleepTime = userPreferencesManager.sleepTime
        let calendar = Calendar.current
        
        // Calculate optimal meal window (2 hours after wake)
        let optimalWindowEnd = calendar.date(byAdding: .hour, value: Int(AlignmentConstants.optimalMealWindowHours), to: wakeTime) ?? Date()
        
        // Calculate late meal cutoff (3 hours before sleep)
        let lateMealCutoff = calendar.date(byAdding: .hour, value: -Int(AlignmentConstants.lateMealCutoffHours), to: sleepTime) ?? Date()
        
        var optimalMeals = 0
        var lateMeals = 0
        var mealTimes: [Date] = []
        
        for meal in meals {
            mealTimes.append(meal.timestamp)
            
            // Check if meal is in optimal window
            if meal.timestamp >= wakeTime && meal.timestamp <= optimalWindowEnd {
                optimalMeals += 1
            }
            
            // Check if meal is too late (within 3 hours of sleep)
            if meal.timestamp >= lateMealCutoff {
                lateMeals += 1
            }
        }
        
        // Calculate timing score
        let optimalRatio = Double(optimalMeals) / Double(meals.count)
        let lateRatio = Double(lateMeals) / Double(meals.count)
        
        var timingScore: Double = 3.0  // Baseline
        
        // Bonus for optimal timing
        timingScore += optimalRatio * 2.0  // Up to +2.0
        
        // Penalty for late meals
        timingScore -= lateRatio * 1.5  // Up to -1.5
        
        timingScore = clampToEnergyRange(timingScore)
        
        // Generate recommendations
        var recommendations: [String] = []
        
        if optimalMeals == 0 && !meals.isEmpty {
            recommendations.append("Try eating breakfast within 2 hours of waking to align with circadian rhythm")
        } else if optimalMeals > 0 {
            recommendations.append("Good meal timing - \(optimalMeals) meal(s) in optimal window")
        }
        
        if lateMeals > 0 {
            recommendations.append("Avoid eating within 3 hours of bedtime - \(lateMeals) late meal(s) detected")
        }
        
        if recommendations.isEmpty {
            recommendations.append("Meal timing is well-aligned with circadian rhythm")
        }
        
        // Calculate average meal time
        let averageMealTime: Date? = mealTimes.isEmpty ? nil : {
            let totalSeconds = mealTimes.reduce(0) { $0 + $1.timeIntervalSince1970 }
            let averageSeconds = totalSeconds / Double(mealTimes.count)
            return Date(timeIntervalSince1970: averageSeconds)
        }()
        
        return MealTimingAnalysis(
            optimalMeals: optimalMeals,
            lateMeals: lateMeals,
            totalMeals: meals.count,
            averageMealTime: averageMealTime,
            timingScore: timingScore,
            recommendations: recommendations
        )
    }
    
    /// Get meal timing impact on circadian alignment
    func getMealTimingImpact() -> Double {
        guard let analysis = currentAlignment else { return 0.0 }
        return analysis.mealTimingAnalysis.timingScore
    }
    
    /// Check if current time is optimal for eating
    func isOptimalMealTime() -> Bool {
        let wakeTime = userPreferencesManager.wakeTime
        let calendar = Calendar.current
        let optimalWindowEnd = calendar.date(byAdding: .hour, value: Int(AlignmentConstants.optimalMealWindowHours), to: wakeTime) ?? Date()
        
        let now = Date()
        return now >= wakeTime && now <= optimalWindowEnd
    }
    
    // MARK: - Private Methods
    
    /// Generate actionable meal timing insights
    private func generateMealTimingInsights(
        analysis: CircadianAlignmentAnalysis,
        meals: [EnhancedMealEntry]
    ) -> [MealTimingInsight] {
        var insights: [MealTimingInsight] = []
        
        let mealTiming = analysis.mealTimingAnalysis
        
        // Optimal timing insight
        if mealTiming.optimalMeals > 0 {
            insights.append(MealTimingInsight(
                type: .optimalTiming,
                message: "\(mealTiming.optimalMeals) meal(s) in optimal circadian window",
                priority: .low,
                action: nil
            ))
        } else if !meals.isEmpty {
            insights.append(MealTimingInsight(
                type: .suboptimalTiming,
                message: "No meals in optimal 2-hour post-wake window",
                priority: .medium,
                action: "Try eating breakfast within 2 hours of waking"
            ))
        }
        
        // Late meal insight
        if mealTiming.lateMeals > 0 {
            insights.append(MealTimingInsight(
                type: .lateMeal,
                message: "\(mealTiming.lateMeals) meal(s) too close to bedtime",
                priority: .high,
                action: "Avoid eating within 3 hours of sleep"
            ))
        }
        
        // Overall timing score insight
        if mealTiming.timingScore < 3.0 {
            insights.append(MealTimingInsight(
                type: .timingScore,
                message: "Meal timing could be better aligned with circadian rhythm",
                priority: .medium,
                action: "Review meal timing recommendations"
            ))
        }
        
        return insights
    }
    
    // MARK: - Cross-Talk Learning Integration
    
    /// Set adaptive learning engine for cross-talk integration
    func setAdaptiveLearningEngine(_ engine: AdaptiveCrossTalkLearningEngine) {
        self.adaptiveLearningEngine = engine
    }
    
    /// Get circadian alignment for cross-talk calculations (with learned weights)
    func getAlignmentForCrossTalk() -> Double {
        guard let alignment = currentAlignment else { return 3.0 }
        
        // Apply learned cross-talk weights if available
        if let weights = adaptiveLearningEngine?.getCurrentWeights() {
            // Circadian-metabolic cross-talk weight affects alignment contribution
            return alignment.alignmentScore * (0.8 + weights.circadianMetabolicWeight * 0.2)
        }
        
        return alignment.alignmentScore
    }
    
    /// Record alignment state for learning feedback
    func recordForLearning(at time: Date, actualEnergy: Double?) {
        guard let actualEnergy = actualEnergy else { return }
        
        AppLogger.debug(
            "📊 Circadian learning: alignment=\(String(format: "%.2f", currentAlignment?.alignmentScore ?? 0)), " +
            "actual=\(String(format: "%.2f", actualEnergy))",
            category: .energy
        )
    }
}

// MARK: - Supporting Models

/// Circadian alignment analysis with meal timing
struct CircadianAlignmentAnalysis: Codable {
    let alignmentScore: Double
    let weightedContribution: Double
    let confidence: Double
    let lightExposureScore: Double
    let sleepTimingScore: Double
    let sleepQualityScore: Double
    let mealTimingAnalysis: MealTimingAnalysis
    let timestamp: Date
}

/// Meal timing analysis results
struct MealTimingAnalysis: Codable {
    let optimalMeals: Int          // Meals in optimal window (2h after wake)
    let lateMeals: Int              // Meals too close to sleep (3h before)
    let totalMeals: Int
    let averageMealTime: Date?      // Average time of meals today
    let timingScore: Double         // 0-6 energy range score
    let recommendations: [String]
}

/// Meal timing insight for user
struct MealTimingInsight: Identifiable, Codable {
    let id = UUID()
    let type: MealTimingInsightType
    let message: String
    let priority: InsightPriority
    let action: String?
}

enum MealTimingInsightType: String, Codable {
    case optimalTiming
    case suboptimalTiming
    case lateMeal
    case timingScore
}

enum InsightPriority: String, Codable {
    case low
    case medium
    case high
}

