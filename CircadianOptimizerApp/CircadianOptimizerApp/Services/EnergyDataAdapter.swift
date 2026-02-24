import Foundation
import SwiftUI

// MARK: - Energy Data Adapter
/// Adapts existing energy data managers to provide structured context for AI prompts
/// Integrates with FocusBlockManager, EnergyDataManager, and HealthKitManager

class EnergyDataAdapter: ObservableObject {

    // MARK: - Dependencies
    // Note: Using dependency injection pattern to work with existing managers
    private var focusBlockManager: FocusBlockManager?
    private var energyProfileManager: EnergyDataManager?
    private var energyScoringEngine: EnergyScoringEngine?
    private var healthKitManager: HealthKitManager?
    private var calendarManager: CalendarManager?

    // MARK: - Initialization
    init() {
        // Dependencies will be injected by the main app
        setupDependencies()
    }

    // MARK: - Dependency Setup
    private func setupDependencies() {
        // Get shared instances - this follows your existing pattern
        self.healthKitManager = HealthKitManager.shared
        self.calendarManager = CalendarManager.shared

        // Note: FocusBlockManager and EnergyDataManager will be injected
        // from the environment objects in the actual implementation
    }

    func setDependencies(
        focusBlockManager: FocusBlockManager,
        energyProfileManager: EnergyDataManager,
        energyScoringEngine: EnergyScoringEngine? = nil
    ) {
        self.focusBlockManager = focusBlockManager
        self.energyProfileManager = energyProfileManager
        self.energyScoringEngine = energyScoringEngine
    }

    // MARK: - Context Building

    /// Build comprehensive user context for AI prompts
    func buildCurrentContext() async -> UserContext {
        let now = Date()

        return UserContext(
            currentTime: now,
            currentEnergyLevel: await getCurrentEnergyLevel(at: now),
            recentActivities: getRecentActivities(),
            sleepData: await getRecentSleepData(),
            currentSuggestions: getCurrentSuggestions(),
            timeSinceLastRecovery: getTimeSinceLastRecovery(),
            upcomingCommitments: getUpcomingCommitments(),
            energyTrends: getRecentEnergyTrends(),
            userPreferences: getUserPreferences(),
            mealTimingData: getMealTimingData(),
            optimalMealTimes: getOptimalMealTimes(),
            coffeeData: getCoffeeData(),
            hydrationData: getHydrationData(),
            exerciseData: getExerciseData(),
            sleepEfficiency: getSleepEfficiency(),
            currentContextTags: getCurrentContextTags(),
            activeFocusBlock: getActiveFocusBlockInfo(),
            selectedGoals: getSelectedGoals(),
            goalProgress: getGoalProgress(),
            currentStreak: getCurrentStreak(),
            performanceProfile: getPerformanceProfile(),
            patternInsights: getPatternInsights(),
            contextCorrelations: getContextCorrelations(),
            dayPatterns: getDayPatterns()
        )
    }

    /// Build context for a specific time (useful for future recommendations)
    func buildContextForTime(_ targetTime: Date) async -> UserContext {
        return UserContext(
            currentTime: targetTime,
            currentEnergyLevel: await getCurrentEnergyLevel(at: targetTime),
            recentActivities: getRecentActivities(),
            sleepData: await getRecentSleepData(),
            currentSuggestions: getCurrentSuggestions(),
            timeSinceLastRecovery: getTimeSinceLastRecovery(),
            upcomingCommitments: getUpcomingCommitments(from: targetTime),
            energyTrends: getRecentEnergyTrends(),
            userPreferences: getUserPreferences(),
            mealTimingData: getMealTimingData(),
            optimalMealTimes: getOptimalMealTimes(),
            coffeeData: getCoffeeData(),
            hydrationData: getHydrationData(),
            exerciseData: getExerciseData(),
            sleepEfficiency: getSleepEfficiency(),
            currentContextTags: getCurrentContextTags(),
            activeFocusBlock: getActiveFocusBlockInfo(),
            selectedGoals: getSelectedGoals(),
            goalProgress: getGoalProgress(),
            currentStreak: getCurrentStreak(),
            performanceProfile: getPerformanceProfile(),
            patternInsights: getPatternInsights(),
            contextCorrelations: getContextCorrelations(),
            dayPatterns: getDayPatterns()
        )
    }

    // MARK: - Private Context Builders

    private func getCurrentEnergyLevel(at time: Date) async -> String {
        guard let energyManager = energyProfileManager else {
            return "Unknown"
        }

        // Use injected EnergyScoringEngine or create fallback
        let engine = energyScoringEngine ?? EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyManager, healthKitManager: nil)
        let score = engine.getUserEnergyScore(at: time)
        let level = EnergyHelpers.convertEnergyScoreToLevel(score)

        // Add context about the score
        let scoreInt = Int(score)
        return "\(level) (\(scoreInt)/6)"
    }

    private func getRecentActivities() -> [String] {
        guard let focusManager = focusBlockManager else {
            return ["No recent activity data"]
        }

        let recentBlocks = focusManager.getRecentFocusBlocks(
            since: Date().addingTimeInterval(-4 * 3600) // Last 4 hours
        )

        return recentBlocks.prefix(5).map { block in
            let duration = Int((block.actualDuration ?? block.duration) / 60)
            let timeAgo = formatTimeAgo(from: block.startTime)
            return "\(block.type.rawValue) (\(duration)min, \(timeAgo))"
        }
    }

    private func getRecentSleepData() async -> String {
        guard let healthKit = healthKitManager else {
            return "No sleep data available"
        }

        // Use HealthKitManager's published properties directly
        if healthKit.lastNightSleep > 0 {
            let hours = healthKit.lastNightSleep / 3600
            let quality = healthKit.sleepEfficiency >= 0.85 ? "good" : healthKit.sleepEfficiency >= 0.75 ? "fair" : "poor"
            
            var sleepInfo: [String] = []
            sleepInfo.append("Slept \(String(format: "%.1f", hours)) hours")
            
            if let bedtime = healthKit.lastNightBedtime {
                sleepInfo.append("bedtime: \(formatTime(bedtime))")
            }
            
            if let wakeTime = healthKit.todayWakeTime {
                sleepInfo.append("wake: \(formatTime(wakeTime))")
            }
            
            sleepInfo.append("quality: \(quality)")
            
            return sleepInfo.joined(separator: ", ")
        }

        return "No recent sleep data"
    }

    private func getCurrentSuggestions() -> [String] {
        // Get current smart suggestions from the existing engine
        // This integrates with your existing SmartSuggestionEngine

        guard let focusManager = focusBlockManager,
              let energyManager = energyProfileManager else {
            return ["No current suggestions available"]
        }

        // Use your existing SmartSuggestionEngine to get current suggestions
        let context = determineCurrentContext()
        let suggestions = SmartSuggestionEngine.generateContextualSuggestions(
            context: context,
            currentTime: Date(),
            focusBlockManager: focusManager,
            energyProfileManager: energyManager,
            calendarManager: calendarManager ?? CalendarManager.shared,
            energyDisplayMode: true, // Using unified energy system
            healthKitManager: HealthKitManager.shared
        )

        return suggestions.prefix(3).map { suggestion in
            let timeFormatted = formatTime(suggestion.startTime)
            return "\(suggestion.activity.rawValue) at \(timeFormatted) (\(Int(suggestion.energyScore))% match)"
        }
    }

    private func getTimeSinceLastRecovery() -> String {
        guard let focusManager = focusBlockManager else {
            return "Unknown"
        }

        let recentBlocks = focusManager.getRecentFocusBlocks(
            since: Date().addingTimeInterval(-24 * 3600) // Last 24 hours
        )

        let recoveryBlocks = recentBlocks.filter { $0.type == .recovery }
            .sorted { $0.startTime > $1.startTime }

        if let lastRecovery = recoveryBlocks.first {
            let timeSince = Date().timeIntervalSince(lastRecovery.actualEndTime)
            return formatDuration(timeSince)
        }

        return "No recovery in last 24 hours"
    }

    private func getUpcomingCommitments(from startTime: Date = Date()) -> [String] {
        guard let calendar = calendarManager else {
            return []
        }

        // Use todayEvents which are already loaded
        let currentTime = startTime
        let endTime = startTime.addingTimeInterval(4 * 3600) // Next 4 hours

        let upcomingEvents = calendar.todayEvents.filter { event in
            event.startDate >= currentTime && event.startDate <= endTime && !event.isAllDay
        }

        return upcomingEvents.prefix(3).map { event in
            let time = formatTime(event.startDate)
            let duration = Int(event.endDate.timeIntervalSince(event.startDate) / 60)
            return "\(event.title ?? "Event") at \(time) (\(duration)min)"
        }
    }

    private func getRecentEnergyTrends() -> String {
        guard let energyManager = energyProfileManager else {
            return "No trend data available"
        }

        // Analyze energy patterns for the last few days
        let now = Date()
        let dayAgo = now.addingTimeInterval(-24 * 3600)
        let twoDaysAgo = now.addingTimeInterval(-48 * 3600)

        // Use injected EnergyScoringEngine or create fallback
        let engine = energyScoringEngine ?? EnergyScoringEngineManager.shared.getSharedEngine(energyProfileManager: energyManager, healthKitManager: nil)

        // Sample energy at same time yesterday and day before
        let currentHour = Calendar.current.component(.hour, from: now)
        let yesterdayScore = engine.getUserEnergyScore(for: currentHour)
        let twoDaysAgoScore = engine.getUserEnergyScore(for: currentHour)

        let trend = yesterdayScore > twoDaysAgoScore ? "improving" : "declining"
        return "Energy at this time has been \(trend) over recent days"
    }

    private func getUserPreferences() -> String {
        let prefs = UserPreferencesManager.shared
        let wakeTime = formatTime(prefs.wakeTime)
        let sleepTime = formatTime(prefs.sleepTime)

        var prefStrings: [String] = [
            "Wake: \(wakeTime), Sleep: \(sleepTime)"
        ]

        if !prefs.peakEnergyHours.isEmpty {
            let peakHours = prefs.peakEnergyHours.sorted().map { "\($0):00" }.joined(separator: ", ")
            prefStrings.append("Peak hours: \(peakHours)")
        }

        return prefStrings.joined(separator: "; ")
    }
    
    // MARK: - Meal Timing Data
    
    /// Get meal timing information including IF status, eating windows, and logged meals
    private func getMealTimingData() -> String {
        let fastingManager = IntermittentFastingManager.shared
        
        if fastingManager.isActive,
           let start = fastingManager.eatingWindowStart,
           let end = fastingManager.eatingWindowEnd,
           let fastingProtocol = fastingManager.activeProtocol {
            
            let meals = fastingManager.getMealsForToday()
            var mealInfo: [String] = []
            
            mealInfo.append("IF Protocol: \(fastingProtocol.rawValue)")
            mealInfo.append("Eating window: \(formatTime(start)) - \(formatTime(end))")
            mealInfo.append("Meals logged today: \(meals.count)")
            
            if !meals.isEmpty {
                let mealTimes = meals.map { formatTime($0.timestamp) }.joined(separator: ", ")
                mealInfo.append("Logged at: \(mealTimes)")
            }
            
            return mealInfo.joined(separator: "; ")
        } else {
            // No IF: include standard meal timing recommendations
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
            
            let meals = fastingManager.getMealsForToday()
            var mealInfo: [String] = []
            
            mealInfo.append("Standard meal timing: Breakfast \(formatTime(mealTimes.breakfastStart)), Lunch \(formatTime(mealTimes.lunchStart)), Dinner \(formatTime(mealTimes.dinnerStart))")
            
            if !meals.isEmpty {
                mealInfo.append("Meals logged today: \(meals.count)")
                let mealTimes = meals.map { formatTime($0.timestamp) }.joined(separator: ", ")
                mealInfo.append("Logged at: \(mealTimes)")
            }
            
            return mealInfo.joined(separator: "; ")
        }
    }
    
    /// Get optimal meal times based on IF status and energy patterns
    private func getOptimalMealTimes() -> [String] {
        let fastingManager = IntermittentFastingManager.shared
        
        if fastingManager.isActive,
           let eatingStart = fastingManager.eatingWindowStart,
           let eatingEnd = fastingManager.eatingWindowEnd {
            // IF Active: Optimal times within eating window
            let calendar = Calendar.current
            let windowDuration = eatingEnd.timeIntervalSince(eatingStart)
            
            var optimalTimes: [String] = []
            
            // First meal hint: at eating window start
            optimalTimes.append(formatTime(eatingStart))
            
            // Additional hints based on window duration
            if windowDuration >= 4 * 3600 { // 4+ hours
                let midPoint = eatingStart.addingTimeInterval(windowDuration / 2)
                optimalTimes.append(formatTime(midPoint))
            }
            
            if windowDuration >= 6 * 3600 { // 6+ hours (16:8, 18:6)
                let thirdPoint = eatingStart.addingTimeInterval(windowDuration * 0.67)
                optimalTimes.append(formatTime(thirdPoint))
            }
            
            return optimalTimes
        } else {
            // No IF: Use standard meal timing
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
            return [
                formatTime(mealTimes.breakfastStart),
                formatTime(mealTimes.lunchStart),
                formatTime(mealTimes.dinnerStart)
            ]
        }
    }
    
    // MARK: - New Context Data Methods
    
    /// Get coffee intake data
    private func getCoffeeData() -> String {
        let coffeeManager = CoffeeManager.shared
        let todayCount = coffeeManager.getTodayCoffeeCount()
        let coffeeLogs = coffeeManager.getCoffeeLogs(for: Date())
        
        var coffeeInfo: [String] = []
        coffeeInfo.append("Today: \(todayCount) coffee(s)")
        
        // Check for recent coffee (last 3 hours)
        let now = Date()
        let threeHoursAgo = now.addingTimeInterval(-3 * 3600)
        let recentCoffee = coffeeLogs.filter { $0.timestamp >= threeHoursAgo }
        
        if !recentCoffee.isEmpty {
            let mostRecent = recentCoffee.sorted { $0.timestamp > $1.timestamp }.first!
            let timeAgo = formatTimeAgo(from: mostRecent.timestamp)
            coffeeInfo.append("Last coffee: \(timeAgo)")
        }
        
        // Optimal coffee window
        if let window = coffeeManager.getOptimalCoffeeWindow() {
            let windowStart = formatTime(window.start)
            let windowEnd = formatTime(window.end)
            let isInWindow = now >= window.start && now <= window.end
            coffeeInfo.append("Optimal window: \(windowStart)-\(windowEnd)\(isInWindow ? " (now)" : "")")
        }
        
        return coffeeInfo.joined(separator: "; ")
    }
    
    /// Get hydration status data
    private func getHydrationData() -> String {
        let hydrationManager = HydrationManager.shared
        // Use dailyTotal directly to avoid triggering state updates
        let total = hydrationManager.dailyTotal
        let goal = hydrationManager.getHydrationGoal()
        let progress = goal > 0 ? Double(total) / Double(goal) : 0.0
        let isUnderHydrated = progress < 0.5
        
        var hydrationInfo: [String] = []
        hydrationInfo.append("\(total)ml / \(goal)ml (\(Int(progress * 100))%)")
        
        if isUnderHydrated {
            hydrationInfo.append("Status: Under-hydrated")
        } else {
            hydrationInfo.append("Status: Well-hydrated")
        }
        
        // Recent hydration logs (last 4 hours)
        let now = Date()
        let fourHoursAgo = now.addingTimeInterval(-4 * 3600)
        let recentLogs = hydrationManager.getHydrationLogs(for: Date()).filter { $0.timestamp >= fourHoursAgo }
        
        if !recentLogs.isEmpty {
            let recentTotal = recentLogs.reduce(0) { $0 + $1.amount }
            hydrationInfo.append("Last 4h: \(recentTotal)ml")
        }
        
        return hydrationInfo.joined(separator: "; ")
    }
    
    /// Get exercise data
    private func getExerciseData() -> String {
        guard let healthKit = healthKitManager else {
            return "No exercise data available"
        }
        
        let hasWorkout = healthKit.hasWorkoutInLast24Hours()
        
        if hasWorkout {
            return "Exercised in last 24 hours"
        } else {
            return "No exercise in last 24 hours"
        }
    }
    
    /// Get sleep efficiency explicitly
    private func getSleepEfficiency() -> String {
        guard let healthKit = healthKitManager else {
            return "Unknown"
        }
        
        if healthKit.sleepEfficiency > 0 {
            let percentage = Int(healthKit.sleepEfficiency * 100)
            let quality: String
            if healthKit.sleepEfficiency >= 0.85 {
                quality = "excellent"
            } else if healthKit.sleepEfficiency >= 0.75 {
                quality = "good"
            } else if healthKit.sleepEfficiency >= 0.65 {
                quality = "fair"
            } else {
                quality = "poor"
            }
            return "\(percentage)% (\(quality))"
        }
        
        return "No data"
    }
    
    /// Get current auto-detected context tags
    private func getCurrentContextTags() -> [String] {
        var tags: [String] = []
        let now = Date()
        
        // 1. Sleep Quality
        if let healthKit = healthKitManager, healthKit.sleepEfficiency > 0 {
            if healthKit.sleepEfficiency >= 0.85 {
                tags.append("Good Sleep")
            } else if healthKit.sleepEfficiency < 0.75 {
                tags.append("Poor Sleep")
            }
        }
        
        // 2. Hydration
        let hydrationManager = HydrationManager.shared
        let hydrationProgress = hydrationManager.getHydrationProgress()
        if hydrationProgress >= 0.5 {
            tags.append("Well Hydrated")
        } else if hydrationProgress > 0 {
            tags.append("Under Hydrated")
        }
        
        // 3. Post-Meal
        let fastingManager = IntermittentFastingManager.shared
        let meals = fastingManager.getMealsForToday()
        let twoHoursAgo = now.addingTimeInterval(-2 * 3600)
        if meals.contains(where: { $0.timestamp >= twoHoursAgo }) {
            tags.append("Post Meal")
        }
        
        // 4. Coffee
        let coffeeManager = CoffeeManager.shared
        let coffeeLogs = coffeeManager.getCoffeeLogs(for: Date())
        let threeHoursAgo = now.addingTimeInterval(-3 * 3600)
        if coffeeLogs.contains(where: { $0.timestamp >= threeHoursAgo }) {
            tags.append("Had Coffee")
        }
        
        // 5. Exercise
        if let healthKit = healthKitManager, healthKit.hasWorkoutInLast24Hours() {
            tags.append("Exercised Today")
        }
        
        return tags
    }
    
    /// Get active focus block information
    private func getActiveFocusBlockInfo() -> String? {
        guard let focusManager = focusBlockManager,
              let activeBlock = focusManager.getActiveBlock() else {
            return nil
        }
        
        let remainingTime = activeBlock.actualEndTime.timeIntervalSince(Date())
        let minutes = Int(remainingTime / 60)
        let timeAgo = formatTimeAgo(from: activeBlock.startTime)
        
        return "Active: \(activeBlock.type.rawValue) (started \(timeAgo), \(minutes)min remaining)"
    }
    
    // MARK: - Goal and Progress Data
    
    /// Get user's selected goals (goals feature removed)
    private func getSelectedGoals() -> [String] {
        return []
    }
    
    /// Get goal progress summary (goals feature removed)
    private func getGoalProgress() -> String {
        return "Goals feature removed"
    }
    
    /// Get current focus block streak
    private func getCurrentStreak() -> Int {
        return StreakManager.shared.currentStreak
    }
    
    /// Get performance profile summary
    private func getPerformanceProfile() -> String {
        let profile = UserPreferencesManager.shared.performanceProfile
        var profileInfo: [String] = []
        
        // Energy patterns
        let peakTime = profile.energyPatterns.peakEnergyTime
        let crashTime = profile.energyPatterns.energyCrashTime
        profileInfo.append("Peak energy: \(peakTime), Crash time: \(crashTime)")
        
        // Lifestyle factors
        let caffeineLevel = profile.lifestyleFactors.caffeineIntake
        let exerciseFreq = profile.lifestyleFactors.exerciseFrequency
        profileInfo.append("Caffeine: \(caffeineLevel)/5, Exercise: \(exerciseFreq)/5")
        
        // Stress and activity
        profileInfo.append("Stress: \(profile.stressLevel)/5, Activity: \(profile.activityLevel)/5")
        
        // Work from home
        if profile.lifestyleFactors.workFromHome {
            profileInfo.append("Work from home")
        }
        
        return profileInfo.joined(separator: "; ")
    }
    
    // MARK: - Insights Data
    
    /// Get pattern insights from PatternDetector
    private func getPatternInsights() -> [String] {
        guard let focusManager = focusBlockManager else {
            return []
        }
        
        let completedBlocks = focusManager.focusBlocks.filter { !$0.wasStoppedEarly }
        guard completedBlocks.count >= 5 else {
            return []
        }
        
        let patternDetector = PatternDetector()
        let insights = patternDetector.analyzePatterns(blocks: completedBlocks)
        
        // Return top 3 insights as formatted strings
        return insights.prefix(3).map { insight in
            var insightStr = "\(insight.title): \(insight.explanation)"
            if let impact = insight.expectedImpact {
                insightStr += " (Expected improvement: +\(impact)%)"
            }
            insightStr += " [\(insight.confidenceLevel) confidence, \(insight.dataPoints) blocks]"
            return insightStr
        }
    }
    
    /// Get context tag correlations
    private func getContextCorrelations() -> [String] {
        guard let energyManager = energyProfileManager else {
            return []
        }
        
        let allFeedback = energyManager.getAllFeedbackHistory()
        let correlations = AdaptiveLearningAlgorithms.getSignificantTagCorrelations(
            feedbackHistory: allFeedback,
            minimumImpact: 0.2
        )
        
        // Return top 5 correlations as formatted strings
        return correlations.prefix(5).map { correlation in
            let impactStr = String(format: "%.1f", abs(correlation.impact))
            let direction = correlation.isPositive ? "boosts" : "drains"
            return "\(correlation.tag.rawValue): \(direction) energy by \(impactStr) points (\(correlation.impactDescription), \(correlation.sampleCount) samples)"
        }
    }
    
    /// Get weekly day patterns
    private func getDayPatterns() -> [String] {
        guard let energyManager = energyProfileManager else {
            return []
        }
        
        let allFeedback = energyManager.getAllFeedbackHistory()
        guard allFeedback.count >= 12 else {
            return []
        }
        
        var patterns: [(dayName: String, adjustment: Double)] = []
        let formatter = DateFormatter()
        let overallAverage = allFeedback.map { Double($0.energyScore) }.reduce(0, +) / Double(allFeedback.count)
        
        for dayOfWeek in 1...7 {
            let dayFeedback = allFeedback.filter { $0.dayOfWeek == dayOfWeek }
            guard dayFeedback.count >= 2 else { continue }
            
            let dayAverage = dayFeedback.map { Double($0.energyScore) }.reduce(0, +) / Double(dayFeedback.count)
            let deviation = dayAverage - overallAverage
            
            if abs(deviation) > 0.3 {
                let dayName = formatter.weekdaySymbols[dayOfWeek - 1]
                patterns.append((dayName: dayName, adjustment: deviation))
            }
        }
        
        // Sort by absolute adjustment (highest first) and format
        return patterns
            .sorted { abs($0.adjustment) > abs($1.adjustment) }
            .map { pattern in
                let sign = pattern.adjustment > 0 ? "+" : ""
                let adjustmentStr = String(format: "%.1f", abs(pattern.adjustment))
                return "\(pattern.dayName): \(sign)\(adjustmentStr) energy adjustment"
            }
    }

    // MARK: - Helper Methods

    private func determineCurrentContext() -> SmartFocusBlockCreatorConfig.CreationContext {
        guard let focusManager = focusBlockManager else {
            return .noActiveBlock
        }

        if let activeBlock = focusManager.getActiveBlock() {
            return .hasActiveBlock(activeBlock)
        }

        // Check for calendar conflicts
        if let calendar = calendarManager {
            let now = Date()
            let futureTime = now.addingTimeInterval(2 * 3600) // Next 2 hours

            let upcomingEvents = calendar.todayEvents.filter { event in
                event.startDate >= now && event.startDate <= futureTime && !event.isAllDay
            }

            if !upcomingEvents.isEmpty {
                return .hasConflicts(upcomingEvents)
            }
        }

        return .noActiveBlock
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func formatTimeAgo(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        let hours = Int(interval / 3600)
        let minutes = Int((interval.truncatingRemainder(dividingBy: 3600)) / 60)

        if hours > 0 {
            return "\(hours)h ago"
        } else {
            return "\(minutes)m ago"
        }
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let hours = Int(interval / 3600)
        let minutes = Int((interval.truncatingRemainder(dividingBy: 3600)) / 60)

        if hours > 0 {
            return "\(hours)h \(minutes)m ago"
        } else {
            return "\(minutes)m ago"
        }
    }
}

// MARK: - User Context Model
/// Structured context data for AI prompts

struct UserContext {
    let currentTime: Date
    let currentEnergyLevel: String
    let recentActivities: [String]
    let sleepData: String
    let currentSuggestions: [String]
    let timeSinceLastRecovery: String
    let upcomingCommitments: [String]
    let energyTrends: String
    let userPreferences: String
    let mealTimingData: String
    let optimalMealTimes: [String]
    let coffeeData: String
    let hydrationData: String
    let exerciseData: String
    let sleepEfficiency: String
    let currentContextTags: [String]
    let activeFocusBlock: String?
    let selectedGoals: [String]
    let goalProgress: String
    let currentStreak: Int
    let performanceProfile: String
    let patternInsights: [String]
    let contextCorrelations: [String]
    let dayPatterns: [String]

    /// Convert to a human-readable summary for debugging
    var debugDescription: String {
        return """
        Current Context Summary:
        - Time: \(currentTime)
        - Energy: \(currentEnergyLevel)
        - Recent: \(recentActivities.joined(separator: ", "))
        - Sleep: \(sleepData)
        - Sleep Efficiency: \(sleepEfficiency)
        - Recovery: \(timeSinceLastRecovery)
        - Upcoming: \(upcomingCommitments.joined(separator: ", "))
        - Trends: \(energyTrends)
        - Preferences: \(userPreferences)
        - Meal Timing: \(mealTimingData)
        - Optimal Meal Times: \(optimalMealTimes.joined(separator: ", "))
        - Coffee: \(coffeeData)
        - Hydration: \(hydrationData)
        - Exercise: \(exerciseData)
        - Context Tags: \(currentContextTags.joined(separator: ", "))
        - Active Block: \(activeFocusBlock ?? "None")
        - Selected Goals: \(selectedGoals.joined(separator: ", "))
        - Goal Progress: \(goalProgress)
        - Current Streak: \(currentStreak) days
        - Performance Profile: \(performanceProfile)
        - Pattern Insights: \(patternInsights.isEmpty ? "None" : patternInsights.joined(separator: "; "))
        - Context Correlations: \(contextCorrelations.isEmpty ? "None" : contextCorrelations.joined(separator: "; "))
        - Day Patterns: \(dayPatterns.isEmpty ? "None" : dayPatterns.joined(separator: "; "))
        """
    }
}

// MARK: - Sleep Data Helper
/// Helper struct for sleep data from HealthKit

struct SleepData {
    let duration: TimeInterval
    let bedtime: Date
    let wakeTime: Date
    let efficiency: Double

    var quality: String {
        if efficiency >= 0.85 {
            return "excellent"
        } else if efficiency >= 0.75 {
            return "good"
        } else if efficiency >= 0.65 {
            return "fair"
        } else {
            return "poor"
        }
    }
}

// MARK: - HealthKit Extension
extension HealthKitManager {
    /// Get formatted sleep data for AI context
    func getLastNightSleepData() async -> SleepData? {
        // Use published properties directly
        guard lastNightSleep > 0,
              let bedtime = lastNightBedtime,
              let wakeTime = todayWakeTime else {
            return nil
        }
        
        return SleepData(
            duration: lastNightSleep,
            bedtime: bedtime,
            wakeTime: wakeTime,
            efficiency: sleepEfficiency
        )
    }
}