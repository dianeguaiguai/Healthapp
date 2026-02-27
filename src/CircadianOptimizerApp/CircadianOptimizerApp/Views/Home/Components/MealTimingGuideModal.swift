import Foundation
import SwiftUI

struct MealTimingGuideModal: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var mealTimingManager = MealTimingManager.shared
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text(fastingManager.isActive ? "Eating Window Guide" : "TCM Meal Timing Guide")
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        Text(fastingManager.isActive ? "Optimize your eating window for energy and productivity" : "Optimize your energy by eating at the right times")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    // Show IF-specific content if active, otherwise show traditional TCM meal timing
                    if fastingManager.isActive {
                        intermittentFastingContent
                    } else {
                        traditionalMealTimingContent
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }
    
    // MARK: - Intermittent Fasting Content
    private var intermittentFastingContent: some View {
        VStack(spacing: 24) {
            // Eating Window Overview
            if let start = fastingManager.eatingWindowStart, let end = fastingManager.eatingWindowEnd, let fastingProtocol = fastingManager.activeProtocol {
                MealTimingDetailCard(
                    time: FormattingHelpers.formatTimeRange(start: start, end: end),
                    title: "Eating Window",
                    calories: "\(fastingProtocol.eatingWindowHours) hours to consume daily calories",
                    description: "Your optimal eating period",
                    tcmPhase: fastingProtocol.rawValue,
                    icon: "fork.knife",
                    color: .orange,
                    recommendations: getIFRecommendations(for: fastingProtocol)
                )
                .padding(.horizontal, 24)
                
                // Meal Phases within Eating Window
                VStack(spacing: 16) {
                    if fastingProtocol == .omad {
                        // For OMAD: Just show the one meal
                        MealTimingDetailCard(
                            time: getOMADMealTime(),
                            title: "Your Meal",
                            calories: "Complete daily nutrition in one meal",
                            description: "Balanced meal with all nutrients",
                            tcmPhase: "One meal a day",
                            icon: "fork.knife",
                            color: .orange,
                            recommendations: getOMADRecommendations()
                        )
                    } else {
                        // Show meal structure based on window size
                        let windowHours = getEatingWindowHours(for: fastingProtocol)
                        
                        if windowHours <= 4 {
                            // Short windows (4 hours or less): Typically 1-2 meals
                            // Breaking the Fast
                            MealTimingDetailCard(
                                time: getBreakingFastTime(),
                                title: "Breaking Your Fast",
                                calories: "First meal of your eating window",
                                description: "Refuel after fasting period",
                                tcmPhase: "Start of eating window",
                                icon: "sunrise.fill",
                                color: .orange,
                                recommendations: getBreakingFastRecommendations(for: fastingProtocol)
                            )
                            
                            // Main Meal (if window allows)
                            if windowHours >= 3 {
                                MealTimingDetailCard(
                                    time: getMainMealTime(),
                                    title: "Main Meal",
                                    calories: "Largest meal of your eating window",
                                    description: "Complete your nutrition",
                                    tcmPhase: "Mid eating window",
                                    icon: "flame.fill",
                                    color: .red,
                                    recommendations: getMainMealRecommendations(for: fastingProtocol)
                                )
                            }
                        } else if windowHours <= 6 {
                            // Medium windows (6 hours): Typically 2 meals
                            // Breaking the Fast
                            MealTimingDetailCard(
                                time: getBreakingFastTime(),
                                title: "First Meal",
                                calories: "Break your fast gently",
                                description: "Start your eating window",
                                tcmPhase: "Start of eating window",
                                icon: "sunrise.fill",
                                color: .orange,
                                recommendations: getBreakingFastRecommendations(for: fastingProtocol)
                            )
                            
                            // Main Meal
                            MealTimingDetailCard(
                                time: getMainMealTime(),
                                title: "Second Meal",
                                calories: "Largest meal of your eating window",
                                description: "Complete your daily nutrition",
                                tcmPhase: "Mid to late eating window",
                                icon: "flame.fill",
                                color: .red,
                                recommendations: getMainMealRecommendations(for: fastingProtocol)
                            )
                        } else {
                            // Longer windows (8 hours): Can do 2-3 meals based on preference
                            // Breaking the Fast
                            MealTimingDetailCard(
                                time: getBreakingFastTime(),
                                title: "First Meal",
                                calories: "Break your fast",
                                description: "Start your eating window",
                                tcmPhase: "Start of eating window",
                                icon: "sunrise.fill",
                                color: .orange,
                                recommendations: getBreakingFastRecommendations(for: fastingProtocol)
                            )
                            
                            // Main Meal
                            MealTimingDetailCard(
                                time: getMainMealTime(),
                                title: "Main Meal",
                                calories: "Largest meal of your eating window",
                                description: "Peak nutrition and energy",
                                tcmPhase: "Mid eating window",
                                icon: "flame.fill",
                                color: .red,
                                recommendations: getMainMealRecommendations(for: fastingProtocol)
                            )
                            
                            // Optional final meal/snack (only if window is long enough)
                            MealTimingDetailCard(
                                time: getClosingWindowTime(),
                                title: "Final Meal or Snack",
                                calories: "Optional: Complete remaining calories",
                                description: "Light meal or snack before fasting",
                                tcmPhase: "End of eating window",
                                icon: "moon.fill",
                                color: .blue,
                                recommendations: getClosingWindowRecommendations(for: fastingProtocol)
                            )
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
            
            // IF-Specific Tips
            VStack(alignment: .leading, spacing: 12) {
                Text("Intermittent Fasting Tips")
                    .font(.headline)
                    .foregroundColor(.primary)

                VStack(alignment: .leading, spacing: 8) {
                    TipRow(icon: "drop.fill", text: "Stay hydrated during fasting periods")
                    TipRow(icon: "leaf.fill", text: "Break fast with nutrient-dense foods")
                    TipRow(icon: "clock.fill", text: "Eat within your window to maintain energy")
                    TipRow(icon: "bolt.fill", text: "Align eating window with your peak energy times")
                    if let fastingProtocol = fastingManager.activeProtocol {
                        TipRow(icon: "chart.line.uptrend.xyaxis", text: "\(fastingProtocol.rawValue) protocol supports metabolic flexibility")
                    }
                }
            }
            .padding(20)
            .background(Color.orange.opacity(0.05))
            .cornerRadius(16)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }
    
    // MARK: - Traditional Meal Timing Content
    private var traditionalMealTimingContent: some View {
        VStack(spacing: 24) {
            // Meal Cards
            VStack(spacing: 16) {
                MealTimingDetailCard(
                    time: getPersonalizedBreakfastTime(),
                    title: "Substantial Breakfast",
                    calories: "30-40% of daily calories",
                    description: "Peak digestive fire - largest meal",
                    tcmPhase: "1 hour after waking",
                    icon: "sun.and.horizon.fill",
                    color: .orange,
                    recommendations: [
                        "Protein-rich foods for sustained energy",
                        "Complex carbohydrates for fuel",
                        "Warm, cooked foods preferred",
                        "Take time to eat mindfully"
                    ]
                )

                MealTimingDetailCard(
                    time: getPersonalizedLunchTime(),
                    title: "Moderate Lunch",
                    calories: "20-30% of daily calories",
                    description: "Social connection optimal",
                    tcmPhase: "4.5 hours after breakfast",
                    icon: "heart.fill",
                    color: .red,
                    recommendations: [
                        "Balanced meal with vegetables",
                        "Lighter than breakfast",
                        "Good time for social meals",
                        "Avoid heavy, greasy foods"
                    ]
                )

                MealTimingDetailCard(
                    time: getPersonalizedDinnerTime(),
                    title: "Light Dinner",
                    calories: "20-25% of daily calories",
                    description: "Early evening transition - lightest meal",
                    tcmPhase: "4 hours before sleep",
                    icon: "moon.fill",
                    color: .blue,
                    recommendations: [
                        "Lightest meal of the day",
                        "Eat at least 3 hours before bed",
                        "Easily digestible foods",
                        "Avoid cold or raw foods"
                    ]
                )
            }
            .padding(.horizontal, 24)

            // General Tips
            VStack(alignment: .leading, spacing: 12) {
                Text("General Tips")
                    .font(.headline)
                    .foregroundColor(.primary)

                VStack(alignment: .leading, spacing: 8) {
                    TipRow(icon: "clock.fill", text: "Front-load your calories earlier in the day")
                    TipRow(icon: "flame.fill", text: "Digestive fire is strongest in the morning")
                    TipRow(icon: "moon.zzz.fill", text: "Light dinner improves sleep quality")
                    TipRow(icon: "heart.fill", text: "Consistent meal timing optimizes energy")
                }
            }
            .padding(20)
            .background(Color.primaryRed.opacity(0.05))
            .cornerRadius(16)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }
    
    // MARK: - Helper Functions
    
    // MARK: Traditional Meal Timing
    private func getPersonalizedBreakfastTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        return FormattingHelpers.formatTimeRange(start: mealTimes.breakfastStart, end: mealTimes.breakfastEnd)
    }
    
    private func getPersonalizedLunchTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        return FormattingHelpers.formatTimeRange(start: mealTimes.lunchStart, end: mealTimes.lunchEnd)
    }
    
    private func getPersonalizedDinnerTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
        return FormattingHelpers.formatTimeRange(start: mealTimes.dinnerStart, end: mealTimes.dinnerEnd)
    }
    
    // MARK: IF-Specific Functions
    private func getBreakingFastTime() -> String {
        guard let start = fastingManager.eatingWindowStart else {
            return "Set your eating window"
        }
        let calendar = Calendar.current
        // Breaking fast: First hour of eating window (when window opens)
        let breakFastEnd = calendar.date(byAdding: .hour, value: 1, to: start) ?? start
        return FormattingHelpers.formatTimeRange(start: start, end: breakFastEnd)
    }
    
    private func getMainMealTime() -> String {
        guard let start = fastingManager.eatingWindowStart, let end = fastingManager.eatingWindowEnd else {
            return "Set your eating window"
        }
        let calendar = Calendar.current
        let windowDuration = end.timeIntervalSince(start)
        
        // Main meal should come AFTER breaking fast period
        // For 2-meal structure: Main meal is typically 2-4 hours after breaking fast
        // For 3-meal structure: Main meal is in the middle
        
        let breakingFastEnd = calendar.date(byAdding: .hour, value: 1, to: start) ?? start
        
        let mainMealStart: Date
        let mainMealEnd: Date
        
        if windowDuration <= 4 * 3600 { // 4 hours or less (20:4, short custom)
            // Short window: Main meal starts 1-1.5 hours after breaking fast
            // Typically 2 meals total, so main meal is substantial
            mainMealStart = calendar.date(byAdding: .hour, value: 1, to: breakingFastEnd) ?? breakingFastEnd
            mainMealEnd = calendar.date(byAdding: .hour, value: 1, to: mainMealStart) ?? end
        } else if windowDuration <= 6 * 3600 { // 6 hours (18:6)
            // Medium window: Typically 2 meals, main meal 2-3 hours after breaking fast
            mainMealStart = calendar.date(byAdding: .hour, value: 2, to: breakingFastEnd) ?? breakingFastEnd
            mainMealEnd = calendar.date(byAdding: .hour, value: 2, to: mainMealStart) ?? end
        } else { // 8 hours (16:8)
            // Longer window: Can do 2-3 meals, main meal in middle or later
            // For 2-meal approach: Main meal 3-4 hours after breaking fast
            // For 3-meal approach: Main meal in middle
            let twoMealStart = calendar.date(byAdding: .hour, value: 3, to: breakingFastEnd) ?? breakingFastEnd
            let windowMiddle = start.addingTimeInterval(windowDuration / 2)
            
            // Use the later option (supports both 2-meal and 3-meal patterns)
            mainMealStart = max(twoMealStart, windowMiddle)
            mainMealEnd = calendar.date(byAdding: .hour, value: 2, to: mainMealStart) ?? end
        }
        
        // Ensure main meal doesn't overlap with closing window (last hour)
        let closingWindowStart = calendar.date(byAdding: .hour, value: -1, to: end) ?? end
        let adjustedMainMealEnd = min(mainMealEnd, closingWindowStart)
        
        // Ensure main meal doesn't start before breaking fast ends
        let finalMainMealStart = max(mainMealStart, breakingFastEnd)
        
        return FormattingHelpers.formatTimeRange(start: finalMainMealStart, end: adjustedMainMealEnd)
    }
    
    private func getClosingWindowTime() -> String {
        guard let end = fastingManager.eatingWindowEnd else {
            return "Set your eating window"
        }
        let calendar = Calendar.current
        // Final meal: Last hour before window closes
        let closingStart = calendar.date(byAdding: .hour, value: -1, to: end) ?? end
        return FormattingHelpers.formatTimeRange(start: closingStart, end: end)
    }
    
    private func getOMADMealTime() -> String {
        guard let start = fastingManager.eatingWindowStart, let end = fastingManager.eatingWindowEnd else {
            return "Set your eating window"
        }
        // For OMAD, the eating window is typically 1 hour, centered in the middle
        let calendar = Calendar.current
        let windowDuration = end.timeIntervalSince(start)
        let mealStart = start.addingTimeInterval(windowDuration * 0.3) // Start 30% into window
        let mealEnd = start.addingTimeInterval(windowDuration * 0.7) // End 70% into window
        
        return FormattingHelpers.formatTimeRange(start: mealStart, end: mealEnd)
    }
    
    // MARK: Helper Functions
    private func getEatingWindowHours(for fastingProtocol: FastingProtocol) -> Int {
        switch fastingProtocol {
        case .sixteenEight:
            return 8
        case .eighteenSix:
            return 6
        case .twentyFour:
            return 4
        case .omad:
            return 1
        case .custom:
            return fastingManager.customEatingHours
        case .fiveTwo:
            return 8 // Normal eating days
        }
    }
    
    // MARK: IF Recommendations
    private func getIFRecommendations(for fastingProtocol: FastingProtocol) -> [String] {
        switch fastingProtocol {
        case .sixteenEight, .eighteenSix:
            return [
                "Eat nutrient-dense foods within your 6-8 hour window",
                "Focus on protein and healthy fats",
                "Include vegetables and whole grains",
                "Stay hydrated throughout fasting period"
            ]
        case .twentyFour:
            return [
                "Plan 2-3 substantial meals in 4-hour window",
                "Prioritize protein and complex carbs",
                "Include healthy fats for satiety",
                "Meal prep helps maximize eating window"
            ]
        case .omad:
            return [
                "One large, balanced meal",
                "Include protein, carbs, fats, and vegetables",
                "Eat slowly and mindfully",
                "Consider nutrient density over volume"
            ]
        case .custom:
            let hours = fastingManager.customEatingHours
            if hours <= 4 {
                return [
                    "Plan 1-2 substantial meals",
                    "Focus on nutrient density",
                    "Include all macronutrients",
                    "Eat mindfully and slowly"
                ]
            } else {
                return [
                    "Distribute meals throughout window",
                    "Front-load calories early",
                    "Include protein in each meal",
                    "Stay hydrated during fasting"
                ]
            }
        case .fiveTwo:
            return [
                "Eat normally on non-fasting days",
                "On fasting days, consume <500 calories",
                "Focus on protein and vegetables",
                "Stay hydrated and rest"
            ]
        }
    }
    
    private func getBreakingFastRecommendations(for fastingProtocol: FastingProtocol) -> [String] {
        switch fastingProtocol {
        case .omad:
            return [
                "Start with light protein or bone broth",
                "Wait 15-20 minutes before main meal",
                "Avoid breaking fast with sugar",
                "Include digestive enzymes naturally"
            ]
        case .twentyFour, .custom:
            if fastingManager.customEatingHours <= 4 {
                return [
                    "Break fast gently with protein",
                    "Avoid large meals immediately",
                    "Include fiber-rich foods",
                    "Eat slowly to aid digestion"
                ]
            } else {
                return [
                    "Start with protein-rich meal",
                    "Include complex carbohydrates",
                    "Add healthy fats",
                    "Eat mindfully after fasting"
                ]
            }
        default:
            return [
                "Start with protein (eggs, lean meat, or plant-based)",
                "Include complex carbohydrates",
                "Add healthy fats for satiety",
                "Eat slowly - your body needs time to digest"
            ]
        }
    }
    
    private func getMainMealRecommendations(for fastingProtocol: FastingProtocol) -> [String] {
        switch fastingProtocol {
        case .sixteenEight, .eighteenSix:
            return [
                "Largest meal of your eating window",
                "40-50% of daily calories here",
                "High protein (30-40g)",
                "Include vegetables and whole grains"
            ]
        case .twentyFour:
            return [
                "Most substantial meal",
                "50-60% of daily calories",
                "Complete protein source",
                "Complex carbs and healthy fats"
            ]
        case .custom:
            return [
                "Primary nutrition source",
                "Balanced macronutrients",
                "Include vegetables",
                "Adjust portion to window size"
            ]
        default:
            return [
                "Balanced meal with all macros",
                "Focus on nutrient density",
                "Include variety of vegetables",
                "Eat until satisfied, not stuffed"
            ]
        }
    }
    
    private func getClosingWindowRecommendations(for fastingProtocol: FastingProtocol) -> [String] {
        switch fastingProtocol {
        case .sixteenEight:
            return [
                "Optional: Light meal or snack",
                "15-20% of daily calories if eating 3 meals",
                "Or skip if you prefer 2 meals",
                "Include protein and vegetables if eating"
            ]
        case .eighteenSix:
            return [
                "Optional: Complete remaining calories",
                "Light snack if needed",
                "Many people skip this for 2-meal approach",
                "Listen to your hunger cues"
            ]
        case .twentyFour:
            return [
                "Typically not needed for 4-hour window",
                "Focus on 1-2 substantial meals",
                "Complete nutrition in main meals",
                "Finish eating before window closes"
            ]
        case .custom:
            let hours = fastingManager.customEatingHours
            if hours <= 4 {
                return [
                    "Focus on 1-2 substantial meals",
                    "Complete all nutrition in main meals",
                    "No need for separate final meal",
                    "Finish before window closes"
                ]
            } else {
                return [
                    "Optional: Light meal or snack",
                    "15-20% of calories if eating 3 meals",
                    "Many prefer 2-meal approach",
                    "Include protein if eating"
                ]
            }
        case .fiveTwo:
            return [
                "Normal meal on non-fasting days",
                "Light meal on fasting days",
                "Complete before fasting period",
                "Stay hydrated"
            ]
        case .omad:
            // Should not be called for OMAD
            return []
        }
    }
    
    private func getOMADRecommendations() -> [String] {
        return [
            "Start with light protein or bone broth",
            "Wait 15-20 minutes, then eat main meal",
            "Include protein, carbs, fats, and vegetables",
            "Eat slowly and mindfully (1-2 hours)",
            "Complete all daily nutrients in one meal"
        ]
    }
    
}
