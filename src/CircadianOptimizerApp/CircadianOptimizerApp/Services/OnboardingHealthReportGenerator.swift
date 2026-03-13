import Foundation

// MARK: - Onboarding Health Report Generator
/// Generates personalized health action suggestions based on onboarding data analysis

class OnboardingHealthReportGenerator {
    static let shared = OnboardingHealthReportGenerator()
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// Generate a comprehensive health report from onboarding data
    func generateReport() async -> OnboardingHealthReport? {
        let preloader = OnboardingDataPreloader.shared
        let healthKitManager = HealthKitManager.shared
        let lightExposureStorage = LightExposureStorageManager.shared
        let exerciseTrackingManager = ExerciseTrackingManager.shared
        
        // Get sleep data
        let sleepData = Array(healthKitManager.dailySleepData.prefix(9))
        
        // Get light exposure data
        let now = Date()
        let calendar = Calendar.current
        let nineDaysAgo = calendar.date(byAdding: .day, value: -9, to: now) ?? now
        let lightExposureRecords = await lightExposureStorage.getRecords(from: nineDaysAgo, to: now)
        
        // Get post-meal analysis
        let postMealAnalysis = preloader.getPostMealAnalysis()
        
        // Get exercise sessions (past 7 days)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let exerciseSessions = exerciseTrackingManager.getAllSessions()
            .filter { $0.startDate >= sevenDaysAgo }
        
        // Generate analyses
        let sleepAnalysis = analyzeSleep(sleepData: sleepData)
        let lightExposureAnalysis = analyzeLightExposure(records: lightExposureRecords)
        let postMealActivityAnalysis = analyzePostMealActivity(analysis: postMealAnalysis)
        let exerciseAnalysis = analyzeExercise(sessions: exerciseSessions)
        
        // Generate suggestions
        let suggestions = generateSuggestions(
            sleepAnalysis: sleepAnalysis,
            lightExposureAnalysis: lightExposureAnalysis,
            postMealAnalysis: postMealActivityAnalysis,
            exerciseAnalysis: exerciseAnalysis
        )
        
        return OnboardingHealthReport(
            sleepAnalysis: sleepAnalysis,
            lightExposureAnalysis: lightExposureAnalysis,
            postMealAnalysis: postMealActivityAnalysis,
            exerciseAnalysis: exerciseAnalysis,
            suggestions: suggestions
        )
    }
    
    // MARK: - Analysis Methods
    
    private func analyzeSleep(sleepData: [DailySleepRecord]) -> SleepAnalysis {
        guard !sleepData.isEmpty else {
            return SleepAnalysis(
                averageHours: 0.0,
                consistency: 0.0,
                quality: "needs improvement",
                sleepContinuityPercent: nil,
                recommendations: [
                    "Aim for 7-9 hours of sleep per night for optimal energy",
                    "Try to maintain a consistent sleep schedule"
                ]
            )
        }
        
        let hours = sleepData.map { $0.durationHours }.sorted()
        let medianHours = calculateMedian(hours)
        let continuityValues = sleepData.compactMap { record -> Double? in
            guard let efficiency = record.efficiency, efficiency.isFinite, efficiency > 0 else { return nil }
            return min(1.0, max(0.0, efficiency))
        }.sorted()
        let medianContinuity = continuityValues.isEmpty ? nil : calculateMedian(continuityValues)
        
        // Calculate consistency using median absolute deviation (MAD) - more robust to outliers
        let mad = calculateMAD(values: hours, median: medianHours)
        let consistency = max(0.0, min(1.0, 1.0 - (mad / 2.0))) // Normalize to 0-1
        
        // Determine quality
        let quality: String
        if medianHours >= 7.0 && medianHours <= 9.0 && consistency > 0.7 {
            quality = "good"
        } else if medianHours >= 6.0 && medianHours <= 10.0 {
            quality = "moderate"
        } else {
            quality = "needs improvement"
        }
        
        // Generate recommendations
        var recommendations: [String] = []
        if medianHours < 7.0 {
            recommendations.append("Your typical sleep is \(String(format: "%.1f", medianHours)) hours. Aim for 7-9 hours for optimal energy and recovery.")
        } else if medianHours > 9.0 {
            recommendations.append("You're getting \(String(format: "%.1f", medianHours)) hours of sleep. While adequate, 7-9 hours is typically optimal.")
        } else {
            recommendations.append("Great! Your typical sleep is \(String(format: "%.1f", medianHours)) hours, which is in the optimal range.")
        }
        
        if consistency < 0.6 {
            recommendations.append("Your sleep schedule varies significantly. Try to maintain consistent bed and wake times.")
        }
        
        if let continuity = medianContinuity {
            if continuity < 0.85 {
                recommendations.append("Your sleep continuity is \(Int(round(continuity * 100)))%. Reducing nighttime interruptions can improve next-day energy.")
            } else {
                recommendations.append("Great sleep continuity at \(Int(round(continuity * 100)))% supports stronger recovery.")
            }
        }
        
        return SleepAnalysis(
            averageHours: medianHours,
            consistency: consistency,
            quality: quality,
            sleepContinuityPercent: medianContinuity,
            recommendations: recommendations
        )
    }
    
    private func analyzeLightExposure(records: [DailyLightRecord]) -> LightExposureAnalysis {
        guard !records.isEmpty else {
            return LightExposureAnalysis(
                averageMorningMinutes: 0.0,
                quality: "insufficient",
                consistency: 0.0,
                recommendations: [
                    "Aim for 20-30 minutes of morning light exposure within 60 minutes of waking",
                    "Morning light helps regulate your circadian rhythm and boost energy"
                ]
            )
        }
        
        let morningMinutes = records.map { Double($0.exposure.morningLightMinutes) }.sorted()
        let medianMorningMinutes = calculateMedian(morningMinutes)
        
        // Calculate consistency using median absolute deviation (MAD) - more robust to outliers
        let mad = calculateMAD(values: morningMinutes, median: medianMorningMinutes)
        let consistency = max(0.0, min(1.0, 1.0 - (mad / 20.0))) // Normalize to 0-1
        
        // Determine quality based on median
        let quality: String
        if medianMorningMinutes >= 20.0 {
            quality = "excellent"
        } else if medianMorningMinutes >= 15.0 {
            quality = "good"
        } else if medianMorningMinutes >= 10.0 {
            quality = "moderate"
        } else if medianMorningMinutes >= 5.0 {
            quality = "poor"
        } else {
            quality = "insufficient"
        }
        
        // Generate recommendations
        var recommendations: [String] = []
        if medianMorningMinutes < 20.0 {
            recommendations.append("You're getting \(String(format: "%.0f", medianMorningMinutes)) minutes of morning light typically. Research suggests 20-30 minutes for optimal circadian alignment.")
        } else {
            recommendations.append("Excellent! You're getting \(String(format: "%.0f", medianMorningMinutes)) minutes of morning light typically. Keep up the great work!")
        }
        
        if consistency < 0.6 {
            recommendations.append("Your morning light exposure varies. Try to maintain consistency for better circadian rhythm regulation.")
        }
        
        return LightExposureAnalysis(
            averageMorningMinutes: medianMorningMinutes,
            quality: quality,
            consistency: consistency,
            recommendations: recommendations
        )
    }
    
    private func analyzePostMealActivity(analysis: [String: PostMealAnalysis]) -> PostMealActivityAnalysis {
        guard !analysis.isEmpty else {
            return PostMealActivityAnalysis(
                averageStepRatio: 1.0,
                dominantBehavior: .neutral,
                activeMealCount: 0,
                recommendations: [
                    "Light movement after meals (10-minute walk) can improve glucose metabolism",
                    "Avoid being sedentary immediately after eating"
                ]
            )
        }
        
        // Calculate median step ratio across all meals (more robust to missing data)
        let allRatios = analysis.values.flatMap { analysis in
            [analysis.breakfast, analysis.lunch, analysis.dinner]
                .compactMap { $0?.stepRatio }
        }
        
        let sortedRatios = allRatios.sorted()
        let medianStepRatio = sortedRatios.isEmpty ? 1.0 : calculateMedian(sortedRatios)
        
        // Count active meals
        let activeMealCount = analysis.values.reduce(0) { count, analysis in
            let activeCount = [analysis.breakfast, analysis.lunch, analysis.dinner]
                .compactMap { $0 }
                .filter { $0.behaviorType == .active }
                .count
            return count + activeCount
        }
        
        // Determine dominant behavior
        let behaviorCounts = analysis.values.reduce(into: [PostMealBehaviorType: Int]()) { counts, analysis in
            counts[analysis.overallBehavior, default: 0] += 1
        }
        
        let dominantBehavior = behaviorCounts.max(by: { $0.value < $1.value })?.key ?? .neutral
        
        // Generate recommendations
        var recommendations: [String] = []
        if dominantBehavior == .sedentary {
            recommendations.append("After meals, you tend to be sedentary. Try a 10-minute walk after eating to improve glucose metabolism.")
        } else if dominantBehavior == .active {
            recommendations.append("Great! You're active after meals, which supports healthy glucose metabolism.")
        } else {
            recommendations.append("Consider light movement after meals (10-minute walk) for better glucose control.")
        }
        
        if medianStepRatio < 0.8 {
            recommendations.append("Your activity decreases after meals. Even light movement can help regulate blood sugar.")
        }
        
        return PostMealActivityAnalysis(
            averageStepRatio: medianStepRatio,
            dominantBehavior: dominantBehavior,
            activeMealCount: activeMealCount,
            recommendations: recommendations
        )
    }
    
    private func analyzeExercise(sessions: [ExerciseSession]) -> ExerciseAnalysis {
        guard !sessions.isEmpty else {
            return ExerciseAnalysis(
                weeklyFrequency: 0,
                averageIntensity: "none",
                recommendations: [
                    "Aim for at least 150 minutes of moderate exercise per week",
                    "Regular exercise improves energy levels and metabolic health"
                ]
            )
        }
        
        // Calculate weekly frequency (sessions in past 7 days)
        let weeklyFrequency = sessions.count
        
        // ✅ FIX: Calculate total time spent in each intensity zone
        let totalModerateMinutes = sessions.reduce(0) { $0 + $1.moderateDurationMinutes }
        let totalVigorousMinutes = sessions.reduce(0) { $0 + $1.vigorousDurationMinutes }
        let totalLightMinutes = sessions.reduce(0) { 
            $0 + max(0, $1.durationMinutes - $1.moderateDurationMinutes - $1.vigorousDurationMinutes)
        }
        
        // Determine average intensity based on actual time spent
        // ✅ FIX: Don't show "vigorous" if frequency is very low (misleading for single sessions)
        let averageIntensity: String
        if weeklyFrequency < 2 {
            // For very low frequency, default to moderate or light to avoid misleading labels
            if totalModerateMinutes > totalLightMinutes {
                averageIntensity = "moderate"
            } else if totalLightMinutes > 0 {
                averageIntensity = "light"
            } else {
                averageIntensity = "moderate" // Default
            }
        } else if totalVigorousMinutes > totalModerateMinutes && totalVigorousMinutes > totalLightMinutes {
            averageIntensity = "vigorous"
        } else if totalModerateMinutes > totalLightMinutes {
            averageIntensity = "moderate"
        } else if totalLightMinutes > 0 {
            averageIntensity = "light"
        } else {
            averageIntensity = "unknown"
        }
        
        // Generate recommendations based on actual durations
        var recommendations: [String] = []
        
        if weeklyFrequency < 3 {
            recommendations.append("You've had \(weeklyFrequency) workout\(weeklyFrequency == 1 ? "" : "s") this week. Aim for at least 3-5 sessions per week for optimal energy.")
        } else {
            recommendations.append("Great! You've had \(weeklyFrequency) workout\(weeklyFrequency == 1 ? "" : "s") this week. Keep up the consistent exercise!")
        }
        
        // ✅ FIX: Use actual durations for recommendations
        let totalModerateVigorousMinutes = totalModerateMinutes + totalVigorousMinutes
        if totalModerateVigorousMinutes < 150 {
            let minutesNeeded = 150 - totalModerateVigorousMinutes
            recommendations.append("You've done \(totalModerateVigorousMinutes) minutes of moderate/vigorous exercise this week. Aim for at least 150 minutes per week (you need \(minutesNeeded) more minutes).")
        } else {
            recommendations.append("Excellent! You've met the weekly goal of 150 minutes of moderate/vigorous exercise (\(totalModerateVigorousMinutes) minutes).")
        }
        
        if totalVigorousMinutes < 75 && totalModerateMinutes >= 150 {
            recommendations.append("Consider adding some vigorous-intensity exercise (aim for 75 minutes per week) for additional cardiovascular benefits.")
        }
        
        if averageIntensity == "light" {
            recommendations.append("Consider incorporating moderate-intensity exercise for better cardiovascular and metabolic benefits.")
        }
        
        return ExerciseAnalysis(
            weeklyFrequency: weeklyFrequency,
            averageIntensity: averageIntensity,
            recommendations: recommendations
        )
    }
    
    // MARK: - Suggestion Generation
    
    private func generateSuggestions(
        sleepAnalysis: SleepAnalysis,
        lightExposureAnalysis: LightExposureAnalysis,
        postMealAnalysis: PostMealActivityAnalysis,
        exerciseAnalysis: ExerciseAnalysis
    ) -> [HealthActionSuggestion] {
        var suggestions: [HealthActionSuggestion] = []
        
        // Sleep suggestions
        if sleepAnalysis.averageHours < 7.0 {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Increase Sleep Duration",
                description: sleepAnalysis.recommendations.first ?? "Aim for 7-9 hours of sleep",
                priority: 1,
                expectedImpact: "Higher energy levels, better focus",
                icon: "bed.double.fill",
                color: "blue"
            ))
        } else if sleepAnalysis.consistency < 0.6 {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Improve Sleep Consistency",
                description: "Maintain consistent bed and wake times",
                priority: 2,
                expectedImpact: "Better circadian rhythm alignment",
                icon: "bed.double.fill",
                color: "blue"
            ))
        }
        
        // Light exposure suggestions
        if lightExposureAnalysis.averageMorningMinutes < 20.0 {
            suggestions.append(HealthActionSuggestion(
                category: .lightExposure,
                title: "Increase Morning Light",
                description: lightExposureAnalysis.recommendations.first ?? "Get 20-30 minutes of morning light",
                priority: lightExposureAnalysis.averageMorningMinutes < 10.0 ? 1 : 2,
                expectedImpact: "Better circadian alignment, higher energy",
                icon: "sun.max.fill",
                color: "yellow"
            ))
        }
        
        // Post-meal activity suggestions
        if postMealAnalysis.dominantBehavior == .sedentary {
            suggestions.append(HealthActionSuggestion(
                category: .postMealActivity,
                title: "Add Post-Meal Movement",
                description: postMealAnalysis.recommendations.first ?? "Take a 10-minute walk after meals",
                priority: 2,
                expectedImpact: "Improved glucose metabolism",
                icon: "figure.walk",
                color: "green"
            ))
        }
        
        // Exercise suggestions
        if exerciseAnalysis.weeklyFrequency < 3 {
            suggestions.append(HealthActionSuggestion(
                category: .exercise,
                title: "Increase Exercise Frequency",
                description: exerciseAnalysis.recommendations.first ?? "Aim for 3-5 workouts per week",
                priority: exerciseAnalysis.weeklyFrequency == 0 ? 1 : 3,
                expectedImpact: "Higher energy, better metabolic health",
                icon: "figure.run",
                color: "purple"
            ))
        }
        
        // If no critical issues, add positive reinforcement
        if suggestions.isEmpty {
            suggestions.append(HealthActionSuggestion(
                category: .sleep,
                title: "Keep Up the Great Work!",
                description: "Your health patterns look good. Continue maintaining these habits.",
                priority: 5,
                actionable: false,
                expectedImpact: "Sustained energy and well-being",
                icon: "star.fill",
                color: "green"
            ))
        }
        
        return suggestions
    }
    
    // MARK: - Helper Methods
    
    /// Calculate median value from sorted array
    private func calculateMedian<T: FloatingPoint>(_ sortedValues: [T]) -> T {
        guard !sortedValues.isEmpty else {
            return T(0)
        }
        
        let count = sortedValues.count
        if count % 2 == 0 {
            // Even number of elements - average of two middle values
            let mid1 = sortedValues[count / 2 - 1]
            let mid2 = sortedValues[count / 2]
            return (mid1 + mid2) / T(2)
        } else {
            // Odd number of elements - middle value
            return sortedValues[count / 2]
        }
    }
    
    /// Calculate Median Absolute Deviation (MAD) - more robust measure of variability
    private func calculateMAD<T: FloatingPoint>(values: [T], median: T) -> T {
        guard !values.isEmpty else {
            return T(0)
        }
        
        // Calculate absolute deviations from median
        let deviations = values.map { abs($0 - median) }
        let sortedDeviations = deviations.sorted()
        
        // MAD is the median of absolute deviations
        return calculateMedian(sortedDeviations)
    }
}

