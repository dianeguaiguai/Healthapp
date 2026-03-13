//
//  SimpleOptimizationSuggestionsCard.swift
//  CircadianOptimizerApp
//
//  Displays 2 simple optimization suggestions: activity timing + health habits
//

import SwiftUI

struct SimpleOptimizationSuggestionsCard: View {
    let optimizationResult: ActivityOptimizationResult?
    let energyReport: OnboardingHealthReport
    
    private var allSuggestions: [OptimizationSuggestion] {
        var suggestions: [OptimizationSuggestion] = []
        var number = 1
        
        // Add activity suggestions (all significant ones, not just top 1)
        if let result = optimizationResult {
            let activitySuggestions = result.optimizedActivities.filter { $0.shouldMove }
            for activity in activitySuggestions.prefix(3) {  // Show top 3 activity changes
                suggestions.append(.activity(activity, number: number))
                number += 1
            }
        }
        
        // Add top 3 health habit suggestions
        let healthSuggestions = getTopHealthSuggestions()
        for healthSuggestion in healthSuggestions.prefix(3) {
            suggestions.append(.health(healthSuggestion, number: number))
            number += 1
        }
        
        return suggestions
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Header
            HStack {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(.yellow)
                    .font(.title2)
                
                Text("Quick Wins")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(allSuggestions.count) tips")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // All suggestions
            ForEach(Array(allSuggestions.enumerated()), id: \.offset) { index, suggestion in
                switch suggestion {
                case .activity(let activity, let number):
                    ActivitySuggestionCard(
                        activity: activity,
                        number: number
                    )
                case .health(let healthSuggestion, let number):
                    HealthHabitSuggestionCard(
                        suggestion: healthSuggestion,
                        number: number
                    )
                }
            }
        }
        .padding(24)
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.1), radius: 10)
    }
    
    private func getTopHealthSuggestions() -> [HealthHabitSuggestion] {
        var suggestions: [HealthHabitSuggestion] = []
        
        // Sleep suggestion
        if energyReport.sleepAnalysis.averageHours < 7.5 {
            suggestions.append(HealthHabitSuggestion(
                icon: "bed.double.fill",
                title: "Get 8 hours of quality sleep",
                description: "Currently getting \(String(format: "%.1f", energyReport.sleepAnalysis.averageHours))h. Aim for 8h.",
                benefit: "energy",
                color: .purple,
                priority: 1
            ))
        }
        
        // Morning light suggestion
        if energyReport.lightExposureAnalysis.averageMorningMinutes < 15 {
            suggestions.append(HealthHabitSuggestion(
                icon: "sun.max.fill",
                title: "Get 15-30 min morning sunlight",
                description: "Within 1 hour of waking to set your circadian rhythm.",
                benefit: "circadian rhythm",
                color: .orange,
                priority: 2
            ))
        }
        
        // Coffee timing suggestion
        suggestions.append(HealthHabitSuggestion(
            icon: "cup.and.saucer.fill",
            title: "Strategic coffee timing",
            description: "Wait 90-120 min after waking, avoid after 2 PM.",
            benefit: "energy stability",
            color: .brown,
            priority: 3
        ))
        
        // Post-meal movement suggestion
        if energyReport.postMealAnalysis.dominantBehavior == .sedentary {
            suggestions.append(HealthHabitSuggestion(
                icon: "figure.walk",
                title: "Take 10-15 min walk after meals",
                description: "Prevents post-meal energy crashes and improves digestion.",
                benefit: "steady energy",
                color: .green,
                priority: 4
            ))
        }
        
        return suggestions.sorted { $0.priority < $1.priority }
    }
}

enum OptimizationSuggestion {
    case activity(OptimizedActivity, number: Int)
    case health(HealthHabitSuggestion, number: Int)
}

// MARK: - Activity Suggestion Card

struct ActivitySuggestionCard: View {
    let activity: OptimizedActivity
    let number: Int
    
    var body: some View {
        HStack(spacing: 16) {
            // Number badge
            ZStack {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 50, height: 50)
                
                Text("\(number)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: activity.type.icon)
                        .foregroundColor(activity.type.color)
                    
                    Text(activity.reason)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                HStack {
                    Text(activity.formatOriginalWindow())
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .strikethrough()
                    
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(activity.formatOptimizedWindow())
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
                
                if activity.improvementPercent > 0 {
                    Text("+\(Int(activity.improvementPercent))% better")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(8)
                }
            }
            
            Spacer()
        }
        .padding()
        .background(Color.blue.opacity(0.05))
        .cornerRadius(16)
    }
}

// MARK: - Health Habit Suggestion Card

struct HealthHabitSuggestionCard: View {
    let suggestion: HealthHabitSuggestion
    let number: Int
    
    var body: some View {
        HStack(spacing: 16) {
            // Number badge
            ZStack {
                Circle()
                    .fill(suggestion.color)
                    .frame(width: 50, height: 50)
                
                Text("\(number)")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: suggestion.icon)
                        .foregroundColor(suggestion.color)
                    
                    Text(suggestion.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Text(suggestion.description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text("Boosts \(suggestion.benefit)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(suggestion.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(suggestion.color.opacity(0.1))
                    .cornerRadius(8)
            }
            
            Spacer()
        }
        .padding()
        .background(suggestion.color.opacity(0.05))
        .cornerRadius(16)
    }
}

// MARK: - Health Habit Suggestion Model

struct HealthHabitSuggestion {
    let icon: String
    let title: String
    let description: String
    let benefit: String  // e.g., "energy", "circadian rhythm", "focus"
    let color: Color
    let priority: Int  // Lower = higher priority
}

// MARK: - Preview

struct SimpleOptimizationSuggestionsCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            SimpleOptimizationSuggestionsCard(
                optimizationResult: nil,
                energyReport: mockReport()
            )
            .padding()
        }
        .background(Color.gray.opacity(0.1))
    }
    
    static func mockReport() -> OnboardingHealthReport {
        return OnboardingHealthReport(
            sleepAnalysis: SleepAnalysis(
                averageHours: 6.5,
                consistency: 0.7,
                quality: "moderate",
                sleepContinuityPercent: 0.81,
                recommendations: []
            ),
            lightExposureAnalysis: LightExposureAnalysis(
                averageMorningMinutes: 10,
                quality: "moderate",
                consistency: 0.5,
                recommendations: []
            ),
            postMealAnalysis: PostMealActivityAnalysis(
                averageStepRatio: 0.4,
                dominantBehavior: .sedentary,
                activeMealCount: 5,
                recommendations: []
            ),
            exerciseAnalysis: ExerciseAnalysis(
                weeklyFrequency: 3,
                averageIntensity: "moderate",
                recommendations: []
            ),
            suggestions: []
        )
    }
}
