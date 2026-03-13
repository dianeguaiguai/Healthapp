import Foundation

// MARK: - Post-Meal Analysis Models

/// Analysis of activity around a single meal
struct MealActivityAnalysis: Codable {
    let mealTime: Date
    let preMealSteps: Int        // Steps 30 min before meal
    let postMealSteps: Int       // Steps 30 min after meal
    let stepRatio: Double        // postMealSteps / preMealSteps
    let behaviorType: PostMealBehaviorType
    
    init(mealTime: Date, preMealSteps: Int, postMealSteps: Int) {
        self.mealTime = mealTime
        self.preMealSteps = preMealSteps
        self.postMealSteps = postMealSteps
        
        // Calculate ratio (avoid division by zero)
        if preMealSteps > 0 {
            self.stepRatio = Double(postMealSteps) / Double(preMealSteps)
        } else {
            self.stepRatio = postMealSteps > 0 ? 2.0 : 1.0 // If no pre-meal steps, assume active if post-meal exists
        }
        
        // Classify behavior
        if stepRatio > 1.2 {
            self.behaviorType = .active
        } else if stepRatio < 0.8 {
            self.behaviorType = .sedentary
        } else {
            self.behaviorType = .neutral
        }
    }
}

/// Post-meal behavior classification
enum PostMealBehaviorType: String, Codable {
    case active      // ratio > 1.2: User moves more after meals
    case neutral     // 0.8 <= ratio <= 1.2: Similar activity levels
    case sedentary   // ratio < 0.8: User moves less after meals
    
    var description: String {
        switch self {
        case .active: return "Active after meals"
        case .neutral: return "Neutral activity"
        case .sedentary: return "Sedentary after meals"
        }
    }
    
    var recommendation: String {
        switch self {
        case .active: return "Great! Light movement after meals supports glucose metabolism."
        case .neutral: return "Consider a 10-minute walk after meals for better glucose control."
        case .sedentary: return "Try light movement after meals to improve glucose metabolism."
        }
    }
}

/// Complete post-meal analysis for a single day
struct PostMealAnalysis: Codable {
    let date: Date
    let breakfast: MealActivityAnalysis?
    let lunch: MealActivityAnalysis?
    let dinner: MealActivityAnalysis?
    
    /// Overall behavior pattern for the day
    var overallBehavior: PostMealBehaviorType {
        let analyses = [breakfast, lunch, dinner].compactMap { $0 }
        guard !analyses.isEmpty else { return .neutral }
        
        let avgRatio = analyses.map { $0.stepRatio }.reduce(0.0, +) / Double(analyses.count)
        
        if avgRatio > 1.2 {
            return .active
        } else if avgRatio < 0.8 {
            return .sedentary
        } else {
            return .neutral
        }
    }
    
    /// Average step ratio across all meals
    var averageStepRatio: Double {
        let analyses = [breakfast, lunch, dinner].compactMap { $0 }
        guard !analyses.isEmpty else { return 1.0 }
        return analyses.map { $0.stepRatio }.reduce(0.0, +) / Double(analyses.count)
    }
}

// MARK: - Health Action Suggestion Models

/// Health action suggestion for the user
struct HealthActionSuggestion: Identifiable, Codable {
    let id = UUID()
    let category: SuggestionCategory
    let title: String
    let description: String
    let priority: Int // 1-5, 1 = highest priority
    let actionable: Bool
    let expectedImpact: String
    let icon: String
    let color: String
    
    init(
        category: SuggestionCategory,
        title: String,
        description: String,
        priority: Int,
        actionable: Bool = true,
        expectedImpact: String = "",
        icon: String = "",
        color: String = "blue"
    ) {
        self.category = category
        self.title = title
        self.description = description
        self.priority = priority
        self.actionable = actionable
        self.expectedImpact = expectedImpact
        self.icon = icon.isEmpty ? category.defaultIcon : icon
        self.color = color
    }
}

enum SuggestionCategory: String, Codable {
    case sleep
    case lightExposure
    case postMealActivity
    case exercise
    case mealTiming
    
    var defaultIcon: String {
        switch self {
        case .sleep: return "bed.double.fill"
        case .lightExposure: return "sun.max.fill"
        case .postMealActivity: return "figure.walk"
        case .exercise: return "figure.run"
        case .mealTiming: return "fork.knife"
        }
    }
    
    var displayName: String {
        switch self {
        case .sleep: return "Sleep"
        case .lightExposure: return "Light Exposure"
        case .postMealActivity: return "Post-Meal Activity"
        case .exercise: return "Exercise"
        case .mealTiming: return "Meal Timing"
        }
    }
}

// MARK: - Health Report Models

/// Analysis of sleep patterns
struct SleepAnalysis: Codable {
    let averageHours: Double
    let consistency: Double // 0-1, how consistent sleep duration is
    let quality: String // "good", "moderate", "needs improvement"
    let sleepContinuityPercent: Double? // Fraction (0...1), nil when unavailable
    let recommendations: [String]
}

/// Analysis of light exposure patterns
struct LightExposureAnalysis: Codable {
    let averageMorningMinutes: Double
    let quality: String // "excellent", "good", "moderate", "poor", "insufficient"
    let consistency: Double // 0-1
    let recommendations: [String]
}

/// Analysis of post-meal activity patterns
struct PostMealActivityAnalysis: Codable {
    let averageStepRatio: Double
    let dominantBehavior: PostMealBehaviorType
    let activeMealCount: Int // Number of meals with active behavior
    let recommendations: [String]
}

/// Analysis of exercise patterns
struct ExerciseAnalysis: Codable {
    let weeklyFrequency: Int
    let averageIntensity: String // "light", "moderate", "vigorous"
    let recommendations: [String]
}

/// Complete onboarding health report
struct OnboardingHealthReport: Codable {
    let sleepAnalysis: SleepAnalysis
    let lightExposureAnalysis: LightExposureAnalysis
    let postMealAnalysis: PostMealActivityAnalysis
    let exerciseAnalysis: ExerciseAnalysis
    let suggestions: [HealthActionSuggestion]
    let priorityActions: [HealthActionSuggestion] // Top 3 most impactful
    let generatedAt: Date
    
    init(
        sleepAnalysis: SleepAnalysis,
        lightExposureAnalysis: LightExposureAnalysis,
        postMealAnalysis: PostMealActivityAnalysis,
        exerciseAnalysis: ExerciseAnalysis,
        suggestions: [HealthActionSuggestion]
    ) {
        self.sleepAnalysis = sleepAnalysis
        self.lightExposureAnalysis = lightExposureAnalysis
        self.postMealAnalysis = postMealAnalysis
        self.exerciseAnalysis = exerciseAnalysis
        self.suggestions = suggestions
        self.priorityActions = Array(suggestions.sorted { $0.priority < $1.priority }.prefix(3))
        self.generatedAt = Date()
    }
}

