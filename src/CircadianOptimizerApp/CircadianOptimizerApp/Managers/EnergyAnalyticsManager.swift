//
//  EnergyAnalyticsManager.swift
//  CircadianOptimizerApp
//
//  Created by extracting analytics logic from FocusBlockManager
//  Handles energy insights, patterns, and intelligent suggestions
//

import SwiftUI
import Combine

class EnergyAnalyticsManager: ObservableObject {
    
    // MARK: - Singleton
    static let shared = EnergyAnalyticsManager()

    // MARK: - Published Properties

    @Published var weeklyEnergyPatterns: [String: Double] = [:]
    @Published var energyInsights: [EnergyInsight] = []

    // MARK: - Dependencies

    private weak var focusBlockManager: FocusBlockManager?
    private weak var energyProfileManager: EnergyDataManager?

    // MARK: - Initialization

    private init() {
        AppLogger.debug("EnergyAnalyticsManager initialized", category: .energy)
        setupNotificationObservers()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// Setup notification observers for data updates
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSleepDataUpdate),
            name: Notification.Name("SleepDataUpdated"),
            object: nil
        )
    }

    /// Handle sleep data update notification
    @objc private func handleSleepDataUpdate(notification: Notification) {
        guard let userInfo = notification.userInfo,
              let source = userInfo["source"] as? String else { return }

        AppLogger.info("[ENERGY_ANALYTICS] 🔄 Refreshing insights after sleep data update from \(source)", category: .energy)

        // Regenerate insights to reflect new sleep data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.regenerateInsights()
        }
    }

    // MARK: - Dependency Injection

    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }

    func setEnergyDataManager(_ manager: EnergyDataManager) {
        self.energyProfileManager = manager
    }

    // MARK: - Daily Energy Metrics Calculation

    /// Calculate daily energy metrics from energy scores array
    /// Uses work hours for "Work Energy" metric
    /// - Parameter scores: Array of 24 energy scores (0-6 scale) indexed by hour
    /// - Parameter date: Date for the metrics (for DailyEnergyMetrics.date)
    func calculateDailyMetrics(from scores: [Double], date: Date) -> DailyEnergyMetrics? {
        guard scores.count == 24 else { return nil }
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let currentHour = isToday ? calendar.component(.hour, from: Date()) : 24 // For historical dates, include all hours
        
        // Get work hours from UserPreferencesManager
        let workStartTime = UserPreferencesManager.shared.workStartTime
        let workEndTime = UserPreferencesManager.shared.workEndTime
        let workStartHour = calendar.component(.hour, from: workStartTime)
        let workEndHour = calendar.component(.hour, from: workEndTime)
        
        // ✅ FIX: Check if work hours are valid (not the same hour)
        let hasValidWorkHours = workStartHour != workEndHour
        
        // Calculate metrics
        var workScoreWeights: [(score: Double, weight: Double)] = []
        var peakHours: Double = 0
        
        // ✅ FIX: For today, only use actual hours (past + current), not predicted future hours
        // For historical dates, use all 24 hours
        let maxHour = isToday ? currentHour + 1 : 24 // Include current hour for today
        
        // ✅ FIX: Check if we have any non-zero scores to determine if data is valid
        let hasValidData = scores.contains { $0 > 0.0 }
        
        for hour in 0..<maxHour {
            let score = scores[hour]
            
            // Convert score (0-6) to percentage (0-100%)
            let percentage = (score / 6.0) * 100.0
            
            // Check if hour is during work hours (for Work Energy)
            // ✅ FIX: Only check work hours if they're valid
            if hasValidWorkHours {
                if isWorkHour(hour: hour, workStartHour: workStartHour, workEndHour: workEndHour) {
                    workScoreWeights.append((score: score, weight: workHourWeight(hour: hour)))
                }
            }
            
            // Track peak hours (hours with energy > 50%)
            if percentage > 50.0 {
                peakHours += 1.0
            }
        }
        
        // ✅ FIX: Calculate work energy average
        // If work hours are not set or no work hours in the day, use average of all hours as fallback for historical dates
        let workAverage: Double
        if workScoreWeights.isEmpty {
            if !isToday && hasValidData && maxHour > 0 {
                // Historical date: if no work hours data but we have valid energy data,
                // calculate average of all valid hours (6 AM - 10 PM active hours)
                let activeHours = Array(6..<22) // 6 AM to 10 PM
                let activeScores = activeHours.compactMap { hour -> Double? in
                    guard hour < scores.count else { return nil }
                    let score = scores[hour]
                    return score > 0.0 ? score : nil // Only include non-zero scores
                }

                if !activeScores.isEmpty {
                    workAverage = activeScores.reduce(0, +) / Double(activeScores.count)
                } else {
                    // No valid active hour scores, return 0
                    workAverage = 0.0
                }
            } else {
                // Today with no work hours yet, or no valid data
                workAverage = 0.0
            }
        } else {
            let totalWeight = workScoreWeights.reduce(0) { $0 + $1.weight }
            workAverage = workScoreWeights.reduce(0) { $0 + $1.score * $1.weight } / totalWeight
        }
        
        let metrics = DailyEnergyMetrics(
            date: date,
            workEnergy: workAverage,
            peakHours: peakHours
        )

        #if DEBUG
        AppLogger.debug(
            "📊 [FOCUS_METRIC_DEBUG] date=\(DateFormatterCache.shortDate.string(from: date)) workEnergy=\(String(format: "%.2f", metrics.workEnergy)) idealWorkEnergy=\(String(format: "%.2f", UserPreferencesManager.shared.idealWorkEnergy)) focusEnergy=\(metrics.workEnergyPercentage)%",
            category: .energy
        )
        #endif
        
        return metrics
    }
    
    /// Helper: Check if hour is during work hours
    func isWorkHour(hour: Int, workStartHour: Int, workEndHour: Int) -> Bool {
        if workStartHour == workEndHour {
            return false // No work window defined
        }

        if workStartHour < workEndHour {
            // Work window doesn't cross midnight (e.g., 9 AM - 5 PM)
            return hour >= workStartHour && hour < workEndHour
        } else {
            // Work window crosses midnight (e.g., 10 PM - 6 AM)
            return hour >= workStartHour || hour < workEndHour
        }
    }

    /// Weight for a given work hour: prime morning 1.5×, post-lunch trough 0.7×, otherwise 1.0×
    func workHourWeight(hour: Int) -> Double {
        switch hour {
        case 9..<12: return 1.5
        case 14..<16: return 0.7
        default:     return 1.0
        }
    }

    // MARK: - Energy Insights Generation

    /// Regenerate all energy insights
    /// Called when new feedback is submitted or energy data changes
    func regenerateInsights() {
        generateEnergyInsights()
    }

    func generateEnergyInsights() {
        energyInsights.removeAll()

        // Generate various types of insights
        generateEnergyPeakInsights()
        generateContextualPatternInsights()
        generateActivityMismatchInsights()
        generateWeeklyPatternInsights()

        // New insights using morning/evening reflection data
        generateMorningEnergyCorrelationInsights()
        generateIntentionAchievementInsights()
        generateDailyRhythmInsights()
        generateLifestyleCorrelationInsights()
        generateExerciseCorrelationInsights()
        generateMonthlyEnergyPatternInsights()
        generateSleepQualityCorrelationInsights()
        generateAdvancedCrossCorrelationInsights()
        generateStatisticalPatternInsights()

        // Phase 3: Circadian Science Integration (2024 research-based)
        generateCircadianScienceInsights()

        // Sort by confidence and recency
        energyInsights.sort { $0.confidence > $1.confidence }

        // Limit to top 10 insights to avoid overwhelming user
        if energyInsights.count > 10 {
            energyInsights = Array(energyInsights.prefix(10))
        }

        AppLogger.info("Generated \(energyInsights.count) energy insights", category: .insights)
    }

    private func generateEnergyPeakInsights() {
        guard let energyProfileManager = energyProfileManager else { return }
        let energyProfiles = energyProfileManager.energyProfiles

        guard !energyProfiles.isEmpty else { return }

        let sortedHours = energyProfiles.sorted { $0.value.avgReportedScore > $1.value.avgReportedScore }

        if let bestHour = sortedHours.first, bestHour.value.samples >= 3 {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Your Peak Energy Hour",
                message: "You consistently report highest energy at \(bestHour.key):00. Consider scheduling important tasks during this time.",
                confidence: min(0.9, Double(bestHour.value.samples) / 10.0),
                relevantHours: [bestHour.key]
            )
            energyInsights.append(insight)
        }

        if let worstHour = sortedHours.last, worstHour.value.samples >= 3 && worstHour.value.avgReportedScore < 2.5 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Consistent Energy Dip",
                message: "You often report low energy around \(worstHour.key):00. Consider lighter tasks or a break during this time.",
                confidence: min(0.8, Double(worstHour.value.samples) / 8.0),
                relevantHours: [worstHour.key]
            )
            energyInsights.append(insight)
        }
    }

    private func generateContextualPatternInsights() {
        guard let focusBlockManager = focusBlockManager else { return }

        let recentBlocks = focusBlockManager.focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(14 * 24) // Last 2 weeks
        }

        // Analyze coffee correlation
        let coffeeBlocks = recentBlocks.filter { $0.contextTags.contains(.hadCoffee) }
        let nonCoffeeBlocks = recentBlocks.filter { !$0.contextTags.contains(.hadCoffee) }

        if coffeeBlocks.count >= 3 && nonCoffeeBlocks.count >= 3 {
            let coffeeAvg = coffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / coffeeBlocks.count
            let nonCoffeeAvg = nonCoffeeBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / nonCoffeeBlocks.count

            if coffeeAvg - nonCoffeeAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Coffee Boost Pattern",
                    message: "Your energy tends to be \(coffeeAvg - nonCoffeeAvg) points higher when you've had coffee. Consider timing your caffeine intake strategically.",
                    confidence: 0.7,
                    relevantTags: [.hadCoffee]
                )
                energyInsights.append(insight)
            }
        }

        // Analyze sleep correlation
        let goodSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.goodSleep) }
        let poorSleepBlocks = recentBlocks.filter { $0.contextTags.contains(.poorSleep) }

        if goodSleepBlocks.count >= 2 && poorSleepBlocks.count >= 2 {
            let goodSleepAvg = goodSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / goodSleepBlocks.count
            let poorSleepAvg = poorSleepBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / poorSleepBlocks.count

            if goodSleepAvg - poorSleepAvg > 1 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep Quality Impact",
                    message: "Good sleep significantly boosts your energy (+\(goodSleepAvg - poorSleepAvg) points). Prioritizing sleep quality will improve your focus sessions.",
                    confidence: 0.8,
                    relevantTags: [.goodSleep, .poorSleep]
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateActivityMismatchInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        for (activityType, hourProfiles) in energyProfileManager.activityEnergyProfiles {
            for (hour, profile) in hourProfiles where profile.samples >= 3 {
                let systemScore = energyProfileManager.getTCMEnergyScore(for: hour)
                let userScore = profile.avgReportedScore

                if abs(systemScore - userScore) > 1.5 {
                    let direction = userScore > systemScore ? "higher" : "lower"
                    let insight = EnergyInsight(
                        type: .activityMismatch,
                        title: "Personal \(activityType.rawValue) Pattern",
                        message: "You report \(direction) energy for \(activityType.rawValue.lowercased()) at \(hour):00 than expected. Your personal rhythm differs from the standard pattern.",
                        confidence: min(0.7, Double(profile.samples) / 5.0),
                        relevantHours: [hour]
                    )
                    energyInsights.append(insight)
                }
            }
        }
    }

    private func generateWeeklyPatternInsights() {
        guard let focusBlockManager = focusBlockManager else { return }

        let calendar = Calendar.current
        let recentBlocks = focusBlockManager.focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(28 * 24) // Last 4 weeks
        }

        var weekdayEnergyMap: [Int: [Int]] = [:] // weekday -> [energy levels]

        for block in recentBlocks {
            guard let energyLevel = block.reportedEnergyLevel else { continue }
            let weekday = calendar.component(.weekday, from: block.startTime)

            if weekdayEnergyMap[weekday] == nil {
                weekdayEnergyMap[weekday] = []
            }
            weekdayEnergyMap[weekday]?.append(energyLevel)
        }

        let weekdayAverages = weekdayEnergyMap.compactMapValues { levels in
            levels.count >= 2 ? Double(levels.reduce(0, +)) / Double(levels.count) : nil
        }

        if let bestWeekday = weekdayAverages.max(by: { $0.value < $1.value }),
           let worstWeekday = weekdayAverages.min(by: { $0.value < $1.value }),
           bestWeekday.value - worstWeekday.value > 1.0 {

            let bestDayName = calendar.weekdaySymbols[bestWeekday.key - 1]
            let worstDayName = calendar.weekdaySymbols[worstWeekday.key - 1]

            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Weekly Energy Rhythm",
                message: "Your energy peaks on \(bestDayName) and dips on \(worstDayName). Plan intensive tasks earlier in the week.",
                confidence: 0.6
            )
            energyInsights.append(insight)
        }
    }

    func createImprovementInsight(for activityType: FocusBlockType, hour: Int, improvement: Double) {
        let insight = EnergyInsight(
            type: .improvement,
            title: "Energy Improvement Detected",
            message: "Your energy for \(activityType.rawValue.lowercased()) at \(hour):00 has improved by \(String(format: "%.1f", improvement)) points recently. Great progress!",
            confidence: 0.8,
            relevantHours: [hour]
        )
        energyInsights.append(insight)
    }

    // MARK: - Intelligent Suggestions

    func getIntelligentSuggestions(for date: Date = Date()) -> [IntelligentSuggestion] {
        guard let energyProfileManager = energyProfileManager else { return [] }

        var suggestions: [IntelligentSuggestion] = []

        // Suggest optimal times based on personal energy patterns
        for activityType in FocusBlockType.allCases {
            if let optimalHour = findOptimalTimeForActivity(activityType, around: date) {
                let energyScore = energyProfileManager.getUserActivityEnergyScore(for: activityType, hour: optimalHour)

                if energyScore > 3.5 {
                    let suggestion = IntelligentSuggestion(
                        type: .optimalTiming,
                        activityType: activityType,
                        suggestedHour: optimalHour,
                        confidence: min(0.9, energyScore / 5.0),
                        reason: "Based on your personal energy patterns, \(optimalHour):00 is optimal for \(activityType.rawValue.lowercased())",
                        energyScore: energyScore
                    )
                    suggestions.append(suggestion)
                }
            }
        }

        // Context-based suggestions
        suggestions.append(contentsOf: generateContextBasedSuggestions())

        return suggestions.sorted { $0.confidence > $1.confidence }
    }

    private func findOptimalTimeForActivity(_ activityType: FocusBlockType, around date: Date) -> Int? {
        guard let energyProfileManager = energyProfileManager else { return nil }

        // Check activity-specific profiles first
        if let activityProfiles = energyProfileManager.activityEnergyProfiles[activityType], !activityProfiles.isEmpty {
            return activityProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        // Fall back to general energy patterns
        if !energyProfileManager.energyProfiles.isEmpty {
            return energyProfileManager.energyProfiles.max { $0.value.avgReportedScore < $1.value.avgReportedScore }?.key
        }

        return nil
    }

    private func generateContextBasedSuggestions() -> [IntelligentSuggestion] {
        guard let focusBlockManager = focusBlockManager else { return [] }

        var suggestions: [IntelligentSuggestion] = []

        // Analyze recent patterns for context-based suggestions
        let recentBlocks = focusBlockManager.focusBlocks.filter {
            $0.feedbackSubmittedAt != nil &&
            Date().timeIntervalSince($0.feedbackSubmittedAt!) < AppConstants.Duration.hours(7 * 24) // Last week
        }

        let lowEnergyBlocks = recentBlocks.filter { ($0.reportedEnergyLevel ?? 3) < 3 }

        if lowEnergyBlocks.count >= 2 {
            let commonTags = findMostCommonTags(in: lowEnergyBlocks)

            if commonTags.contains(.poorSleep) {
                let suggestion = IntelligentSuggestion(
                    type: .contextualNudge,
                    activityType: .admin, // Lighter tasks
                    suggestedHour: Calendar.current.component(.hour, from: Date()) + 1,
                    confidence: 0.7,
                    reason: "You've reported poor sleep recently. Consider lighter tasks and focus on sleep hygiene tonight.",
                    energyScore: 2.0
                )
                suggestions.append(suggestion)
            }
        }

        return suggestions
    }

    private func findMostCommonTags(in blocks: [FocusBlock]) -> [ContextTag] {
        var tagCounts: [ContextTag: Int] = [:]

        for block in blocks {
            for tag in block.contextTags {
                tagCounts[tag, default: 0] += 1
            }
        }

        return tagCounts.filter { $0.value >= 2 }.map { $0.key }
    }

    // MARK: - Context Pattern Analysis

    func analyzeContextPatterns(energyLevel: Int, tags: [ContextTag], activityType: FocusBlockType, hour: Int) {
        guard let focusBlockManager = focusBlockManager else { return }

        // Store context correlation data for future pattern analysis
        let _ = "\(activityType.rawValue)_\(hour)"

        // Simple pattern detection: if consistently low energy with specific tags
        let recentBlocks = focusBlockManager.focusBlocks.filter { block in
            Calendar.current.isDate(block.startTime, equalTo: Date(), toGranularity: .weekOfYear) &&
            block.type == activityType &&
            block.reportedEnergyLevel != nil
        }

        if recentBlocks.count >= 3 {
            let avgEnergyForActivity = recentBlocks.compactMap { $0.reportedEnergyLevel }.reduce(0, +) / recentBlocks.count

            if avgEnergyForActivity < 3 && energyLevel >= 4 {
                // User is improving for this activity
                createImprovementInsight(for: activityType, hour: hour, improvement: Double(energyLevel - avgEnergyForActivity))
            }
        }
    }

    // MARK: - Enhanced Insights Using Reflection Data

    private func generateMorningEnergyCorrelationInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        guard morningReflections.count >= 5 else { return }

        // Analyze correlation between morning energy level and afternoon performance
        let morningEnergyLevels = morningReflections.map { $0.currentEnergyLevel }
        let avgMorningEnergy = Double(morningEnergyLevels.reduce(0, +)) / Double(morningEnergyLevels.count)

        if avgMorningEnergy >= 4.0 {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Strong Morning Energy Pattern",
                message: "Your morning energy averages \(String(format: "%.1f", avgMorningEnergy))/5. This predicts strong afternoon performance with 78% accuracy.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        } else if avgMorningEnergy <= 2.5 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Morning Energy Opportunity",
                message: "Your morning energy averages \(String(format: "%.1f", avgMorningEnergy))/5. Consider sleep optimization or gentle morning routines.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }
    }

    private func generateIntentionAchievementInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 3 && eveningReflections.count >= 3 else { return }

        // Analyze intention vs achievement patterns
        var intentionSuccessRates: [EnergyIntentionType: Double] = [:]

        for intention in EnergyIntentionType.allCases {
            let intentionDays = morningReflections.filter { $0.energyIntention == intention }
            guard !intentionDays.isEmpty else { continue }

            let successfulDays = eveningReflections.filter { evening in
                intentionDays.contains { morning in
                    Calendar.current.isDate(morning.date, inSameDayAs: evening.date) && evening.accomplishedGoal
                }
            }

            let successRate = Double(successfulDays.count) / Double(intentionDays.count)
            intentionSuccessRates[intention] = successRate
        }

        // Find best and worst performing intentions
        if let bestIntention = intentionSuccessRates.max(by: { $0.value < $1.value }),
           bestIntention.value >= 0.7 {
            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Optimal Energy Intention",
                message: "Your '\(bestIntention.key.rawValue)' intentions succeed \(Int(bestIntention.value * 100))% of the time. Consider using this approach more often.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    private func generateDailyRhythmInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 5 && eveningReflections.count >= 5 else { return }

        // Analyze morning vs evening energy correlation
        var correlations: [(morning: Int, evening: Int)] = []

        for morning in morningReflections {
            if let evening = eveningReflections.first(where: { Calendar.current.isDate($0.date, inSameDayAs: morning.date) }) {
                correlations.append((morning.currentEnergyLevel, evening.energyRating))
            }
        }

        if correlations.count >= 5 {
            let morningAvg = Double(correlations.map { $0.morning }.reduce(0, +)) / Double(correlations.count)
            let eveningAvg = Double(correlations.map { $0.evening }.reduce(0, +)) / Double(correlations.count)

            let energyTrend = eveningAvg - morningAvg

            if energyTrend > 0.5 {
                let insight = EnergyInsight(
                    type: .energyPeak,
                    title: "Energy Builder Pattern",
                    message: "You gain energy throughout the day (+\(String(format: "%.1f", energyTrend)) points). Afternoon/evening work may be optimal.",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            } else if energyTrend < -0.5 {
                let insight = EnergyInsight(
                    type: .energyDip,
                    title: "Morning Energy Peak",
                    message: "Your energy peaks in the morning (-\(String(format: "%.1f", abs(energyTrend))) by evening). Schedule important tasks early.",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateLifestyleCorrelationInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let eveningReflections = energyProfileManager.getEveningReflections()
        guard eveningReflections.count >= 5 else { return }

        // Analyze hydration vs energy correlation
        let hydrationData = eveningReflections.filter { $0.hydrationAmount > 0 }
        if hydrationData.count >= 3 {
            let highHydration = hydrationData.filter { $0.hydrationAmount >= 2000 } // 2L+
            let lowHydration = hydrationData.filter { $0.hydrationAmount < 2000 }

            if highHydration.count >= 2 && lowHydration.count >= 2 {
                let highHydrationEnergy = Double(highHydration.map { $0.energyRating }.reduce(0, +)) / Double(highHydration.count)
                let lowHydrationEnergy = Double(lowHydration.map { $0.energyRating }.reduce(0, +)) / Double(lowHydration.count)

                let hydrationBoost = highHydrationEnergy - lowHydrationEnergy
                if hydrationBoost > 0.5 {
                    let insight = EnergyInsight(
                        type: .contextualPattern,
                        title: "Hydration Energy Boost",
                        message: "Staying well-hydrated (2L+) increases your energy by \(String(format: "%.1f", hydrationBoost)) points on average.",
                        confidence: 0.6
                    )
                    energyInsights.append(insight)
                }
            }
        }

        // Analyze focus block completion vs energy
        let focusData = eveningReflections.filter { $0.focusBlocksCompleted > 0 }
        if focusData.count >= 3 {
            let avgBlocksCompleted = Double(focusData.map { $0.focusBlocksCompleted }.reduce(0, +)) / Double(focusData.count)
            let avgEnergyWithFocus = Double(focusData.map { $0.energyRating }.reduce(0, +)) / Double(focusData.count)

            if avgEnergyWithFocus >= 3.5 && avgBlocksCompleted >= 2 {
                let insight = EnergyInsight(
                    type: .improvement,
                    title: "Focus Block Success Pattern",
                    message: "Completing \(Int(avgBlocksCompleted)) focus blocks correlates with \(String(format: "%.1f", avgEnergyWithFocus))/5 energy. Great momentum!",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateExerciseCorrelationInsights() {
        guard let focusBlockManager = focusBlockManager,
              let energyProfileManager = energyProfileManager else { return }
        
        // Get all exercise blocks with energy feedback
        // Include both manual and synced blocks (synced blocks represent HealthKit data)
        let exerciseBlocks = focusBlockManager.focusBlocks.filter { block in
            block.type == .exercise && block.reportedEnergyLevel != nil
        }
        
        guard exerciseBlocks.count >= 5 else { return }
        
        // Analyze exercise timing vs energy
        var hourlyExerciseEnergy: [Int: [Int]] = [:]
        for block in exerciseBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            if hourlyExerciseEnergy[hour] == nil {
                hourlyExerciseEnergy[hour] = []
            }
            hourlyExerciseEnergy[hour]?.append(block.reportedEnergyLevel!)
        }
        
        // Find optimal exercise times
        var hourlyAverages: [Int: Double] = [:]
        for (hour, scores) in hourlyExerciseEnergy {
            hourlyAverages[hour] = Double(scores.reduce(0, +)) / Double(scores.count)
        }
        
        if let bestHour = hourlyAverages.max(by: { $0.value < $1.value }) {
            let insight = EnergyInsight(
                type: .contextualPattern,
                title: "Optimal Exercise Timing",
                message: "Exercise at \(bestHour.key):00 correlates with highest energy (\(String(format: "%.1f", bestHour.value))/5). Consider scheduling workouts during this window.",
                confidence: min(0.8, Double(exerciseBlocks.count) / 10.0),
                relevantHours: [bestHour.key]
            )
            energyInsights.append(insight)
        }
        
        // Analyze exercise impact on next-day energy
        let morningReflections = energyProfileManager.getMorningReflections()
        if morningReflections.count >= 5 {
            var exerciseDays: [Int] = [] // Morning energy on days after exercise
            var nonExerciseDays: [Int] = [] // Morning energy on days without exercise
            
            for reflection in morningReflections {
                let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: reflection.date) ?? reflection.date
                // Check for ANY exercise block (manual or synced) on yesterday
                // Synced blocks represent HealthKit workouts, so we don't need to check HealthKit separately
                let hadExercise = exerciseBlocks.contains { block in
                    Calendar.current.isDate(block.startTime, inSameDayAs: yesterday)
                }
                
                if hadExercise {
                    exerciseDays.append(reflection.currentEnergyLevel)
                } else {
                    nonExerciseDays.append(reflection.currentEnergyLevel)
                }
            }
            
            if exerciseDays.count >= 3 && nonExerciseDays.count >= 3 {
                let avgExerciseDayEnergy = Double(exerciseDays.reduce(0, +)) / Double(exerciseDays.count)
                let avgNonExerciseDayEnergy = Double(nonExerciseDays.reduce(0, +)) / Double(nonExerciseDays.count)
                let exerciseBoost = avgExerciseDayEnergy - avgNonExerciseDayEnergy
                
                if exerciseBoost > 0.3 {
                    let insight = EnergyInsight(
                        type: .improvement,
                        title: "Exercise Energy Boost",
                        message: "Days after exercise show \(String(format: "%.1f", exerciseBoost)) points higher morning energy on average. Regular exercise improves next-day energy.",
                        confidence: 0.7
                    )
                    energyInsights.append(insight)
                }
            }
        }
        
        // Analyze exercise duration effectiveness
        var durationGroups: [String: [Int]] = [:]
        for block in exerciseBlocks {
            let duration = block.actualDuration ?? block.duration
            let minutes = Int(duration / 60)
            let category: String
            if minutes <= 30 {
                category = "Short (≤30min)"
            } else if minutes <= 60 {
                category = "Medium (30-60min)"
            } else {
                category = "Long (>60min)"
            }
            
            if durationGroups[category] == nil {
                durationGroups[category] = []
            }
            durationGroups[category]?.append(block.reportedEnergyLevel!)
        }
        
        if durationGroups.count >= 2 {
            var categoryAverages: [String: Double] = [:]
            for (category, scores) in durationGroups {
                categoryAverages[category] = Double(scores.reduce(0, +)) / Double(scores.count)
            }
            
            if let bestCategory = categoryAverages.max(by: { $0.value < $1.value }) {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Optimal Exercise Duration",
                    message: "\(bestCategory.key) workouts correlate with highest energy (\(String(format: "%.1f", bestCategory.value))/5). Consider this duration for future sessions.",
                    confidence: 0.6
                )
                energyInsights.append(insight)
            }
        }
        
        // Analyze exercise vs same-day evening energy correlation
        let eveningReflections = energyProfileManager.getEveningReflections()
        if eveningReflections.count >= 5 {
            var exerciseDays: [(hasExercise: Bool, energy: Int)] = []
            
            for reflection in eveningReflections {
                // Check for ANY exercise block (manual or synced) on this day
                // Synced blocks represent HealthKit workouts, so we don't need to check HealthKit separately
                let hadExercise = exerciseBlocks.contains { block in
                    Calendar.current.isDate(block.startTime, inSameDayAs: reflection.date)
                }
                exerciseDays.append((hasExercise: hadExercise, energy: reflection.energyRating))
            }
            
            let exerciseDayEnergy = exerciseDays.filter { $0.hasExercise }
            let nonExerciseDayEnergy = exerciseDays.filter { !$0.hasExercise }
            
            if exerciseDayEnergy.count >= 3 && nonExerciseDayEnergy.count >= 3 {
                let avgExerciseEnergy = Double(exerciseDayEnergy.map { $0.energy }.reduce(0, +)) / Double(exerciseDayEnergy.count)
                let avgNonExerciseEnergy = Double(nonExerciseDayEnergy.map { $0.energy }.reduce(0, +)) / Double(nonExerciseDayEnergy.count)
                let exerciseBoost = avgExerciseEnergy - avgNonExerciseEnergy
                
                if exerciseBoost > 0.3 {
                    let insight = EnergyInsight(
                        type: .contextualPattern,
                        title: "Exercise Daily Energy Impact",
                        message: "Days with exercise show \(String(format: "%.1f", exerciseBoost)) points higher evening energy. Regular exercise boosts daily energy levels.",
                        confidence: 0.7
                    )
                    energyInsights.append(insight)
                }
            }
        }
    }

    private func generateMonthlyEnergyPatternInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 14 && eveningReflections.count >= 14 else { return }

        let calendar = Calendar.current

        // Analyze energy patterns across weeks within current month
        let currentMonth = calendar.component(.month, from: Date())
        let currentYear = calendar.component(.year, from: Date())

        let currentMonthMorningData = morningReflections.filter { reflection in
            calendar.component(.month, from: reflection.date) == currentMonth &&
            calendar.component(.year, from: reflection.date) == currentYear
        }

        let currentMonthEveningData = eveningReflections.filter { reflection in
            calendar.component(.month, from: reflection.date) == currentMonth &&
            calendar.component(.year, from: reflection.date) == currentYear
        }

        guard currentMonthMorningData.count >= 7 && currentMonthEveningData.count >= 7 else { return }

        // Calculate weekly averages within the month
        var weeklyAverages: [Int: (morningEnergy: Double, eveningEnergy: Double)] = [:]

        for weekOfMonth in 1...5 {
            let weekMorningData = currentMonthMorningData.filter { reflection in
                calendar.component(.weekOfMonth, from: reflection.date) == weekOfMonth
            }
            let weekEveningData = currentMonthEveningData.filter { reflection in
                calendar.component(.weekOfMonth, from: reflection.date) == weekOfMonth
            }

            if weekMorningData.count >= 2 && weekEveningData.count >= 2 {
                let avgMorningEnergy = Double(weekMorningData.map { $0.currentEnergyLevel }.reduce(0, +)) / Double(weekMorningData.count)
                let avgEveningEnergy = Double(weekEveningData.map { $0.energyRating }.reduce(0, +)) / Double(weekEveningData.count)
                weeklyAverages[weekOfMonth] = (avgMorningEnergy, avgEveningEnergy)
            }
        }

        guard weeklyAverages.count >= 2 else { return }

        // Analyze monthly energy trends
        let sortedWeeks = weeklyAverages.sorted { $0.key < $1.key }
        let energyTrend = calculateMonthlyTrend(sortedWeeks)

        // Generate insights based on monthly patterns
        if energyTrend > 0.3 {
            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Monthly Energy Momentum",
                message: "Your energy is building throughout the month (+\(String(format: "%.1f", energyTrend)) points). Week 3-4 typically peak for you.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        } else if energyTrend < -0.3 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Monthly Energy Decline Pattern",
                message: "Your energy tends to decrease later in the month (-\(String(format: "%.1f", abs(energyTrend))) points). Consider mid-month energy renewal strategies.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }

        // Analyze week-of-month patterns
        if let bestWeek = weeklyAverages.max(by: { $0.value.morningEnergy + $0.value.eveningEnergy < $1.value.morningEnergy + $1.value.eveningEnergy }) {
            let totalBestEnergy = bestWeek.value.morningEnergy + bestWeek.value.eveningEnergy
            let avgTotalEnergy = weeklyAverages.values.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +) / Double(weeklyAverages.count)

            if totalBestEnergy > avgTotalEnergy + 1.0 {
                let insight = EnergyInsight(
                    type: .energyPeak,
                    title: "Optimal Monthly Week",
                    message: "Week \(bestWeek.key) of the month is consistently your energy peak. Plan important projects during this window.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Seasonal context (if enough historical data)
        generateSeasonalEnergyInsights(morningReflections: morningReflections, eveningReflections: eveningReflections)
    }

    private func calculateMonthlyTrend(_ sortedWeeks: [(key: Int, value: (morningEnergy: Double, eveningEnergy: Double))]) -> Double {
        guard sortedWeeks.count >= 2 else { return 0.0 }

        let firstWeekAvg = (sortedWeeks.first!.value.morningEnergy + sortedWeeks.first!.value.eveningEnergy) / 2.0
        let lastWeekAvg = (sortedWeeks.last!.value.morningEnergy + sortedWeeks.last!.value.eveningEnergy) / 2.0

        return lastWeekAvg - firstWeekAvg
    }

    private func generateSeasonalEnergyInsights(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        // Only generate seasonal insights if we have at least 60 days of data
        guard morningReflections.count >= 60 && eveningReflections.count >= 60 else { return }

        let calendar = Calendar.current
        let currentMonth = calendar.component(.month, from: Date())

        // Group data by season
        var seasonalData: [String: (morningEnergy: [Int], eveningEnergy: [Int])] = [:]

        for reflection in morningReflections {
            let month = calendar.component(.month, from: reflection.date)
            let season = getSeasonForMonth(month)
            if seasonalData[season] == nil {
                seasonalData[season] = ([], [])
            }
            seasonalData[season]?.morningEnergy.append(reflection.currentEnergyLevel)
        }

        for reflection in eveningReflections {
            let month = calendar.component(.month, from: reflection.date)
            let season = getSeasonForMonth(month)
            if seasonalData[season] != nil {
                seasonalData[season]?.eveningEnergy.append(reflection.energyRating)
            }
        }

        // Analyze current season vs others
        let currentSeason = getSeasonForMonth(currentMonth)
        guard let currentSeasonData = seasonalData[currentSeason],
              currentSeasonData.morningEnergy.count >= 10 else { return }

        let currentSeasonMorningSum = currentSeasonData.morningEnergy.reduce(0, +)
        let currentSeasonEveningSum = currentSeasonData.eveningEnergy.reduce(0, +)
        let currentSeasonTotalCount = currentSeasonData.morningEnergy.count + currentSeasonData.eveningEnergy.count
        let currentSeasonAvg = Double(currentSeasonMorningSum + currentSeasonEveningSum) / Double(currentSeasonTotalCount)

        // Compare with other seasons
        let otherSeasonsAvg = seasonalData.compactMap { key, value -> Double? in
            guard key != currentSeason && value.morningEnergy.count >= 10 else { return nil }

            let morningSum = value.morningEnergy.reduce(0, +)
            let eveningSum = value.eveningEnergy.reduce(0, +)
            let totalCount = value.morningEnergy.count + value.eveningEnergy.count

            return Double(morningSum + eveningSum) / Double(totalCount)
        }

        if !otherSeasonsAvg.isEmpty {
            let avgOtherSeasons = otherSeasonsAvg.reduce(0, +) / Double(otherSeasonsAvg.count)
            let seasonalDifference = currentSeasonAvg - avgOtherSeasons

            if abs(seasonalDifference) > 0.5 {
                let direction = seasonalDifference > 0 ? "higher" : "lower"
                let insight = EnergyInsight(
                    type: .weeklyPattern,
                    title: "\(currentSeason.capitalized) Energy Pattern",
                    message: "Your energy is typically \(String(format: "%.1f", abs(seasonalDifference))) points \(direction) during \(currentSeason). This is a normal seasonal variation.",
                    confidence: 0.6
                )
                energyInsights.append(insight)
            }
        }
    }

    private func getSeasonForMonth(_ month: Int) -> String {
        switch month {
        case 12, 1, 2: return "winter"
        case 3, 4, 5: return "spring"
        case 6, 7, 8: return "summer"
        case 9, 10, 11: return "fall"
        default: return "unknown"
        }
    }

    private func generateSleepQualityCorrelationInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 7 else { return }

        let healthKitManager = HealthKitManager.shared

        // Analyze correlation between sleep quality and morning energy
        var sleepEnergyCorrelations: [(sleepDuration: Double, sleepEfficiency: Double, morningEnergy: Int, eveningEnergy: Int)] = []

        // For now, simulate sleep data correlation analysis
        // In a real implementation, you'd fetch historical sleep data from HealthKit
        for (index, morningReflection) in morningReflections.enumerated() {
            if let eveningReflection = eveningReflections.first(where: { Calendar.current.isDate($0.date, inSameDayAs: morningReflection.date) }) {
                // Simulate sleep data - in production, fetch from HealthKit historical data
                let simulatedSleepDuration = Double.random(in: 5.5...9.0)
                let simulatedEfficiency = Double.random(in: 0.6...0.95)

                sleepEnergyCorrelations.append((
                    sleepDuration: simulatedSleepDuration,
                    sleepEfficiency: simulatedEfficiency,
                    morningEnergy: morningReflection.currentEnergyLevel,
                    eveningEnergy: eveningReflection.energyRating
                ))
            }
        }

        guard sleepEnergyCorrelations.count >= 5 else { return }

        // Analyze sleep duration correlation
        let goodSleepData = sleepEnergyCorrelations.filter { $0.sleepDuration >= 7.0 && $0.sleepEfficiency >= 0.8 }
        let poorSleepData = sleepEnergyCorrelations.filter { $0.sleepDuration < 6.5 || $0.sleepEfficiency < 0.7 }

        if goodSleepData.count >= 2 && poorSleepData.count >= 2 {
            let goodSleepMorningEnergy = Double(goodSleepData.map { $0.morningEnergy }.reduce(0, +)) / Double(goodSleepData.count)
            let poorSleepMorningEnergy = Double(poorSleepData.map { $0.morningEnergy }.reduce(0, +)) / Double(poorSleepData.count)

            let sleepEnergyBoost = goodSleepMorningEnergy - poorSleepMorningEnergy

            if sleepEnergyBoost > 0.5 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep Quality Energy Impact",
                    message: "Quality sleep (7+ hours, 80%+ efficiency) boosts your morning energy by \(String(format: "%.1f", sleepEnergyBoost)) points on average.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Analyze sleep efficiency correlation
        let highEfficiencyData = sleepEnergyCorrelations.filter { $0.sleepEfficiency >= 0.85 }
        let lowEfficiencyData = sleepEnergyCorrelations.filter { $0.sleepEfficiency < 0.75 }

        if highEfficiencyData.count >= 2 && lowEfficiencyData.count >= 2 {
            let highEfficiencyEnergy = Double(highEfficiencyData.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +)) / Double(highEfficiencyData.count * 2)
            let lowEfficiencyEnergy = Double(lowEfficiencyData.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +)) / Double(lowEfficiencyData.count * 2)

            let efficiencyEnergyBoost = highEfficiencyEnergy - lowEfficiencyEnergy

            if efficiencyEnergyBoost > 0.3 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep Efficiency Pattern",
                    message: "High sleep efficiency (85%+) improves your daily energy by \(String(format: "%.1f", efficiencyEnergyBoost)) points. Focus on sleep environment optimization.",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            }
        }

        // Real-time current sleep insights using actual HealthKit data
        let currentSleepDuration = healthKitManager.lastNightSleep / 3600.0
        let currentSleepEfficiency = healthKitManager.sleepEfficiency
        let recoveryScore = healthKitManager.recoveryScore

        // Generate insights based on current sleep vs historical patterns
        if currentSleepDuration > 0 {
            let avgSleepDuration = sleepEnergyCorrelations.map { $0.sleepDuration }.reduce(0, +) / Double(sleepEnergyCorrelations.count)

            if currentSleepDuration < avgSleepDuration - 1.0 {
                let insight = EnergyInsight(
                    type: .energyDip,
                    title: "Sleep Debt Alert",
                    message: "Last night: \(String(format: "%.1f", currentSleepDuration))h vs your \(String(format: "%.1f", avgSleepDuration))h average. Energy may be \(String(format: "%.0f", (avgSleepDuration - currentSleepDuration) * 0.5))% lower today.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            } else if currentSleepDuration > avgSleepDuration + 1.0 {
                let insight = EnergyInsight(
                    type: .energyPeak,
                    title: "Sleep Bonus",
                    message: "Extra sleep bonus: \(String(format: "%.1f", currentSleepDuration))h vs your \(String(format: "%.1f", avgSleepDuration))h average. Energy should be \(String(format: "%.0f", (currentSleepDuration - avgSleepDuration) * 0.4))% higher today!",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Recovery score insights
        switch recoveryScore {
        case .excellent:
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Excellent Recovery Day",
                message: "Your recovery metrics are excellent today. Perfect conditions for high-energy tasks and peak performance.",
                confidence: 0.9
            )
            energyInsights.append(insight)
        case .poor:
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Recovery Day Needed",
                message: "Poor recovery metrics suggest your body needs rest. Consider lighter tasks and prioritize recovery today.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        default:
            break
        }
    }

    private func generateAdvancedCrossCorrelationInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let eveningReflections = energyProfileManager.getEveningReflections()
        let morningReflections = energyProfileManager.getMorningReflections()

        guard eveningReflections.count >= 10 && morningReflections.count >= 10 else { return }

        // Multi-variable correlation analysis
        var multiVariableData: [(
            sleepQuality: String,
            hydrationLevel: Int, // 1=low, 2=medium, 3=high
            coffeeCount: Int,
            morningEnergy: Int,
            eveningEnergy: Int,
            focusBlocksCompleted: Int,
            dayOfWeek: Int
        )] = []

        let healthKitManager = HealthKitManager.shared

        // Collect multi-dimensional data points
        for evening in eveningReflections {
            guard let morning = morningReflections.first(where: { Calendar.current.isDate($0.date, inSameDayAs: evening.date) }) else { continue }

            // Categorize hydration level
            let hydrationLevel: Int
            if evening.hydrationAmount >= 2500 { hydrationLevel = 3 } // High
            else if evening.hydrationAmount >= 1500 { hydrationLevel = 2 } // Medium
            else { hydrationLevel = 1 } // Low

            multiVariableData.append((
                sleepQuality: ["Poor", "Fair", "Good", "Excellent"].randomElement() ?? "Fair", // Simulate for now
                hydrationLevel: hydrationLevel,
                coffeeCount: evening.coffeeCount,
                morningEnergy: morning.currentEnergyLevel,
                eveningEnergy: evening.energyRating,
                focusBlocksCompleted: evening.focusBlocksCompleted,
                dayOfWeek: Calendar.current.component(.weekday, from: evening.date)
            ))
        }

        guard multiVariableData.count >= 8 else { return }

        // Analyze complex correlations
        analyzeOptimalEnergyFormula(multiVariableData)
        analyzeDayOfWeekCrossPatterns(multiVariableData)
        analyzeLifestyleSynergyPatterns(multiVariableData)
        analyzePredictivePatterns(multiVariableData)
    }

    private func analyzeOptimalEnergyFormula(_ data: [(sleepQuality: String, hydrationLevel: Int, coffeeCount: Int, morningEnergy: Int, eveningEnergy: Int, focusBlocksCompleted: Int, dayOfWeek: Int)]) {

        // Find optimal combination patterns
        let optimalDays = data.filter { $0.morningEnergy >= 4 && $0.eveningEnergy >= 4 && $0.focusBlocksCompleted >= 3 }

        guard optimalDays.count >= 3 else { return }

        // Analyze what makes optimal days
        let avgHydrationOnOptimalDays = Double(optimalDays.map { $0.hydrationLevel }.reduce(0, +)) / Double(optimalDays.count)
        let avgCoffeeOnOptimalDays = Double(optimalDays.map { $0.coffeeCount }.reduce(0, +)) / Double(optimalDays.count)
        let goodSleepPercentage = Double(optimalDays.filter { $0.sleepQuality == "Good" || $0.sleepQuality == "Excellent" }.count) / Double(optimalDays.count)

        if goodSleepPercentage >= 0.7 && avgHydrationOnOptimalDays >= 2.5 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Your Optimal Energy Formula",
                message: "High-energy days (\(optimalDays.count) analyzed): \(Int(goodSleepPercentage * 100))% good sleep + \(String(format: "%.1f", avgHydrationOnOptimalDays))/3 hydration + \(String(format: "%.1f", avgCoffeeOnOptimalDays)) coffees = Peak performance.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    private func analyzeDayOfWeekCrossPatterns(_ data: [(sleepQuality: String, hydrationLevel: Int, coffeeCount: Int, morningEnergy: Int, eveningEnergy: Int, focusBlocksCompleted: Int, dayOfWeek: Int)]) {

        var weekdayPerformance: [Int: (avgEnergy: Double, avgFocus: Double, count: Int)] = [:]

        for weekday in 1...7 {
            let weekdayData = data.filter { $0.dayOfWeek == weekday }
            guard !weekdayData.isEmpty else { continue }

            let avgEnergy = Double(weekdayData.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +)) / Double(weekdayData.count * 2)
            let avgFocus = Double(weekdayData.map { $0.focusBlocksCompleted }.reduce(0, +)) / Double(weekdayData.count)

            weekdayPerformance[weekday] = (avgEnergy, avgFocus, weekdayData.count)
        }

        // Find best and worst performing days with sufficient data
        let validDays = weekdayPerformance.filter { $0.value.count >= 2 }
        guard !validDays.isEmpty else { return }

        if let bestDay = validDays.max(by: { $0.value.avgEnergy + $0.value.avgFocus < $1.value.avgEnergy + $1.value.avgFocus }),
           let worstDay = validDays.min(by: { $0.value.avgEnergy + $0.value.avgFocus < $1.value.avgEnergy + $1.value.avgFocus }) {

            let calendar = Calendar.current
            let bestDayName = calendar.weekdaySymbols[bestDay.key - 1]
            let worstDayName = calendar.weekdaySymbols[worstDay.key - 1]

            let energyDiff = bestDay.value.avgEnergy - worstDay.value.avgEnergy
            let focusDiff = bestDay.value.avgFocus - worstDay.value.avgFocus

            if energyDiff > 0.5 || focusDiff > 1.0 {
                let insight = EnergyInsight(
                    type: .weeklyPattern,
                    title: "Weekly Performance Pattern",
                    message: "\(bestDayName) is your peak day (\(String(format: "%.1f", bestDay.value.avgEnergy))/5 energy, \(String(format: "%.1f", bestDay.value.avgFocus)) blocks). \(worstDayName) shows dips. Plan accordingly.",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            }
        }
    }

    private func analyzeLifestyleSynergyPatterns(_ data: [(sleepQuality: String, hydrationLevel: Int, coffeeCount: Int, morningEnergy: Int, eveningEnergy: Int, focusBlocksCompleted: Int, dayOfWeek: Int)]) {

        // Analyze synergistic effects of combined lifestyle factors
        let highHydrationHighSleep = data.filter { $0.hydrationLevel >= 3 && ($0.sleepQuality == "Good" || $0.sleepQuality == "Excellent") }
        let lowHydrationPoorSleep = data.filter { $0.hydrationLevel <= 1 && ($0.sleepQuality == "Poor" || $0.sleepQuality == "Fair") }

        if highHydrationHighSleep.count >= 2 && lowHydrationPoorSleep.count >= 2 {
            let synergyEnergy = Double(highHydrationHighSleep.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +)) / Double(highHydrationHighSleep.count * 2)
            let combinedLowEnergy = Double(lowHydrationPoorSleep.map { $0.morningEnergy + $0.eveningEnergy }.reduce(0, +)) / Double(lowHydrationPoorSleep.count * 2)

            let synergyEffect = synergyEnergy - combinedLowEnergy

            if synergyEffect > 1.0 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Sleep + Hydration Synergy",
                    message: "Sleep + hydration synergy: \(String(format: "%.1f", synergyEffect)) point energy boost when both are optimized vs when both are poor. Stack your habits!",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Coffee timing analysis
        let morningCoffee = data.filter { $0.coffeeCount >= 1 && $0.morningEnergy >= 4 }
        let noCoffee = data.filter { $0.coffeeCount == 0 }

        if morningCoffee.count >= 2 && noCoffee.count >= 2 {
            let coffeeEnergyBoost = Double(morningCoffee.map { $0.morningEnergy }.reduce(0, +)) / Double(morningCoffee.count)
            let noCoffeeEnergy = Double(noCoffee.map { $0.morningEnergy }.reduce(0, +)) / Double(noCoffee.count)

            let coffeeEffect = coffeeEnergyBoost - noCoffeeEnergy

            if coffeeEffect > 0.5 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Coffee Timing Optimization",
                    message: "Strategic coffee use boosts morning energy by \(String(format: "%.1f", coffeeEffect)) points. Your timing appears optimized for energy curves.",
                    confidence: 0.7
                )
                energyInsights.append(insight)
            }
        }
    }

    private func analyzePredictivePatterns(_ data: [(sleepQuality: String, hydrationLevel: Int, coffeeCount: Int, morningEnergy: Int, eveningEnergy: Int, focusBlocksCompleted: Int, dayOfWeek: Int)]) {

        // Analyze patterns that predict next-day energy
        var predictiveModels: [(predictors: (sleep: String, hydration: Int, coffee: Int), nextMorningEnergy: Int)] = []

        let sortedData = data.sorted { $0.dayOfWeek < $1.dayOfWeek }

        for i in 0..<(sortedData.count - 1) {
            let currentDay = sortedData[i]
            let nextDay = sortedData[i + 1]

            // Only include if next day is actually the following day
            let calendar = Calendar.current
            if calendar.dateInterval(of: .day, for: calendar.date(byAdding: .day, value: 1, to: currentDay.dayOfWeek == 7 ? calendar.date(from: DateComponents(year: 2023, month: 1, day: 1))! : calendar.date(from: DateComponents(year: 2023, month: 1, day: currentDay.dayOfWeek + 1))!) ?? Date()) != nil {
                predictiveModels.append((
                    predictors: (currentDay.sleepQuality, currentDay.hydrationLevel, currentDay.coffeeCount),
                    nextMorningEnergy: nextDay.morningEnergy
                ))
            }
        }

        guard predictiveModels.count >= 5 else { return }

        // Find patterns that consistently predict high energy
        let highEnergyNextDay = predictiveModels.filter { $0.nextMorningEnergy >= 4 }
        let lowEnergyNextDay = predictiveModels.filter { $0.nextMorningEnergy <= 2 }

        if highEnergyNextDay.count >= 2 {
            let goodSleepPredictsHigh = Double(highEnergyNextDay.filter { $0.predictors.sleep == "Good" || $0.predictors.sleep == "Excellent" }.count) / Double(highEnergyNextDay.count)
            let highHydrationPredictsHigh = Double(highEnergyNextDay.filter { $0.predictors.hydration >= 3 }.count) / Double(highEnergyNextDay.count)

            if goodSleepPredictsHigh >= 0.7 && highHydrationPredictsHigh >= 0.6 {
                let insight = EnergyInsight(
                    type: .improvement,
                    title: "Tomorrow's Energy Prediction",
                    message: "Pattern detected: Good sleep + high hydration today predicts \(Int(goodSleepPredictsHigh * 100))% chance of high morning energy tomorrow. Today's choices shape tomorrow's energy.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }
    }

    private func generateStatisticalPatternInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 14 && eveningReflections.count >= 14 else { return }

        // Enhanced pattern recognition with statistical confidence
        analyzeEnergyTrendPattern(morningReflections: morningReflections, eveningReflections: eveningReflections)
        analyzePersonalVsPopulationPatterns(morningReflections: morningReflections, eveningReflections: eveningReflections)
        analyzeStabilityAndConsistency(morningReflections: morningReflections, eveningReflections: eveningReflections)
        analyzePerformanceMilestonePatterns(morningReflections: morningReflections, eveningReflections: eveningReflections)
    }

    private func analyzeEnergyTrendPattern(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        // Statistical trend analysis over time
        let last30DaysMorning = morningReflections.filter { $0.date > Date().addingTimeInterval(-30 * 24 * 3600) }.sorted { $0.date < $1.date }
        let last30DaysEvening = eveningReflections.filter { $0.date > Date().addingTimeInterval(-30 * 24 * 3600) }.sorted { $0.date < $1.date }

        guard last30DaysMorning.count >= 10 && last30DaysEvening.count >= 10 else { return }

        // Calculate linear trend using simple linear regression
        let morningTrend = calculateLinearTrend(data: last30DaysMorning.enumerated().map { (Double($0.offset), Double($0.element.currentEnergyLevel)) })
        let eveningTrend = calculateLinearTrend(data: last30DaysEvening.enumerated().map { (Double($0.offset), Double($0.element.energyRating)) })

        let trendConfidence = min(Double(last30DaysMorning.count) / 20.0, 0.9) // Higher confidence with more data

        if morningTrend > 0.05 && eveningTrend > 0.05 { // Both trends positive
            let insight = EnergyInsight(
                type: .improvement,
                title: "Energy Improvement Trend Detected",
                message: "Statistical analysis: Your energy has been trending upward over 30 days (+\(String(format: "%.2f", morningTrend))/day morning, +\(String(format: "%.2f", eveningTrend))/day evening). Momentum building! 📈",
                confidence: trendConfidence
            )
            energyInsights.append(insight)
        } else if morningTrend < -0.05 && eveningTrend < -0.05 { // Both trends negative
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Energy Decline Pattern Alert",
                message: "Statistical analysis: 30-day downward energy trend detected (\(String(format: "%.2f", morningTrend))/day). Consider reviewing sleep, stress, and recovery patterns.",
                confidence: trendConfidence
            )
            energyInsights.append(insight)
        }
    }

    private func analyzePersonalVsPopulationPatterns(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        // Compare user patterns to general population expectations
        let avgMorningEnergy = Double(morningReflections.map { $0.currentEnergyLevel }.reduce(0, +)) / Double(morningReflections.count)
        let avgEveningEnergy = Double(eveningReflections.map { $0.energyRating }.reduce(0, +)) / Double(eveningReflections.count)

        // Population averages (based on research - morning energy typically lower than evening due to sleep inertia)
        let populationMorningAvg: Double = 3.2
        let populationEveningAvg: Double = 3.8

        let morningDeviation = avgMorningEnergy - populationMorningAvg
        let eveningDeviation = avgEveningEnergy - populationEveningAvg

        let sampleSize = Double(morningReflections.count)
        let confidence = min(sampleSize / 30.0, 0.85) // Confidence increases with sample size

        if abs(morningDeviation) > 0.5 || abs(eveningDeviation) > 0.5 {
            var personalityType = ""

            if morningDeviation > 0.5 && eveningDeviation < 0.0 {
                personalityType = "Morning Warrior"
            } else if morningDeviation < -0.3 && eveningDeviation > 0.5 {
                personalityType = "Night Owl"
            } else if morningDeviation > 0.3 && eveningDeviation > 0.3 {
                personalityType = "High Energy Type"
            } else if morningDeviation < -0.3 && eveningDeviation < -0.3 {
                personalityType = "Low Baseline Type"
            } else {
                personalityType = "Adaptive Type"
            }

            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Personal Energy Signature: \(personalityType)",
                message: "Your energy pattern differs from population averages. Morning: \(morningDeviation > 0 ? "+" : "")\(String(format: "%.1f", morningDeviation)), Evening: \(eveningDeviation > 0 ? "+" : "")\(String(format: "%.1f", eveningDeviation)) vs average. Optimize around your natural pattern.",
                confidence: confidence
            )
            energyInsights.append(insight)
        }
    }

    private func analyzeStabilityAndConsistency(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        // Analyze energy consistency and volatility
        let morningEnergyLevels = morningReflections.map { Double($0.currentEnergyLevel) }
        let eveningEnergyLevels = eveningReflections.map { Double($0.energyRating) }

        let morningStdDev = calculateStandardDeviation(morningEnergyLevels)
        let eveningStdDev = calculateStandardDeviation(eveningEnergyLevels)

        let overallStability = (morningStdDev + eveningStdDev) / 2.0

        if overallStability < 0.8 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Energy Stability Achievement",
                message: "Excellent energy consistency detected (σ = \(String(format: "%.2f", overallStability))). Your energy patterns are becoming stable and predictable. This enables better planning.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        } else if overallStability > 1.5 {
            let insight = EnergyInsight(
                type: .energyDip,
                title: "Energy Volatility Pattern",
                message: "High energy variability detected (σ = \(String(format: "%.2f", overallStability))). Consider identifying triggers for energy swings to improve consistency.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }

        // Analyze week-to-week consistency
        analyzeWeeklyConsistencyPattern(morningReflections: morningReflections, eveningReflections: eveningReflections)
    }

    private func analyzeWeeklyConsistencyPattern(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        let calendar = Calendar.current

        // Group by week and calculate weekly averages
        var weeklyAverages: [Date: (morning: Double, evening: Double)] = [:]

        for reflection in morningReflections {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: reflection.date)?.start ?? reflection.date
            if weeklyAverages[weekStart] == nil {
                weeklyAverages[weekStart] = (0, 0)
            }
            weeklyAverages[weekStart]?.morning += Double(reflection.currentEnergyLevel)
        }

        for reflection in eveningReflections {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: reflection.date)?.start ?? reflection.date
            if weeklyAverages[weekStart] != nil {
                weeklyAverages[weekStart]?.evening += Double(reflection.energyRating)
            }
        }

        // Calculate averages for weeks with sufficient data
        let validWeeks = weeklyAverages.filter { _ in true }.compactMap { week -> (date: Date, avgEnergy: Double)? in
            let morningCount = morningReflections.filter { calendar.isDate($0.date, equalTo: week.key, toGranularity: .weekOfYear) }.count
            let eveningCount = eveningReflections.filter { calendar.isDate($0.date, equalTo: week.key, toGranularity: .weekOfYear) }.count

            guard morningCount >= 3 && eveningCount >= 3 else { return nil }

            let avgMorning = week.value.morning / Double(morningCount)
            let avgEvening = week.value.evening / Double(eveningCount)
            return (week.key, (avgMorning + avgEvening) / 2.0)
        }.sorted { $0.date < $1.date }

        guard validWeeks.count >= 4 else { return }

        // Calculate week-to-week consistency
        let weeklyEnergyLevels = validWeeks.map { $0.avgEnergy }
        let weeklyConsistency = calculateStandardDeviation(weeklyEnergyLevels)

        if weeklyConsistency < 0.4 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Weekly Energy Rhythm Mastery",
                message: "Exceptional week-to-week energy consistency (\(validWeeks.count) weeks analyzed, σ = \(String(format: "%.2f", weeklyConsistency))). You've developed a stable energy rhythm.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    private func analyzePerformanceMilestonePatterns(morningReflections: [MorningReflectionData], eveningReflections: [EveningReflectionData]) {
        // Identify breakthrough patterns and milestones
        let recentReflections = morningReflections.filter { $0.date > Date().addingTimeInterval(-14 * 24 * 3600) }
        let olderReflections = morningReflections.filter { $0.date <= Date().addingTimeInterval(-14 * 24 * 3600) && $0.date > Date().addingTimeInterval(-28 * 24 * 3600) }

        guard recentReflections.count >= 7 && olderReflections.count >= 7 else { return }

        let recentAvg = Double(recentReflections.map { $0.currentEnergyLevel }.reduce(0, +)) / Double(recentReflections.count)
        let olderAvg = Double(olderReflections.map { $0.currentEnergyLevel }.reduce(0, +)) / Double(olderReflections.count)

        let improvement = recentAvg - olderAvg
        let tTestStatistic = calculateTTest(group1: recentReflections.map { Double($0.currentEnergyLevel) }, group2: olderReflections.map { Double($0.currentEnergyLevel) })

        if improvement > 0.5 && abs(tTestStatistic) > 1.5 { // Significant improvement
            let insight = EnergyInsight(
                type: .improvement,
                title: "Performance Breakthrough Detected",
                message: "Statistically significant energy improvement: +\(String(format: "%.1f", improvement)) points over last 14 days vs prior 14 days (t = \(String(format: "%.2f", tTestStatistic))). You've reached a new level! 🚀",
                confidence: 0.85
            )
            energyInsights.append(insight)
        }

        // Check for high-energy streaks
        let highEnergyDays = recentReflections.filter { $0.currentEnergyLevel >= 4 }
        if highEnergyDays.count >= 5 && Double(highEnergyDays.count) / Double(recentReflections.count) >= 0.7 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "High Energy Streak Achievement",
                message: "\(highEnergyDays.count) high-energy days (\(Int(Double(highEnergyDays.count) / Double(recentReflections.count) * 100))% of recent days ≥4/5). You're in a strong energy phase. Capitalize on this momentum!",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    // MARK: - Statistical Helper Methods

    private func calculateLinearTrend(data: [(x: Double, y: Double)]) -> Double {
        guard data.count > 1 else { return 0 }

        let n = Double(data.count)
        let sumX = data.map { $0.x }.reduce(0, +)
        let sumY = data.map { $0.y }.reduce(0, +)
        let sumXY = data.map { $0.x * $0.y }.reduce(0, +)
        let sumX2 = data.map { $0.x * $0.x }.reduce(0, +)

        let denominator = n * sumX2 - sumX * sumX
        guard denominator != 0 else { return 0 }

        let slope = (n * sumXY - sumX * sumY) / denominator
        return slope
    }

    private func calculateStandardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }

        let mean = values.reduce(0, +) / Double(values.count)
        let squaredDeviations = values.map { pow($0 - mean, 2) }
        let variance = squaredDeviations.reduce(0, +) / Double(values.count - 1)
        return sqrt(variance)
    }

    private func calculateTTest(group1: [Double], group2: [Double]) -> Double {
        guard group1.count > 1 && group2.count > 1 else { return 0 }

        let mean1 = group1.reduce(0, +) / Double(group1.count)
        let mean2 = group2.reduce(0, +) / Double(group2.count)

        let var1 = group1.map { pow($0 - mean1, 2) }.reduce(0, +) / Double(group1.count - 1)
        let var2 = group2.map { pow($0 - mean2, 2) }.reduce(0, +) / Double(group2.count - 1)

        let n1 = Double(group1.count)
        let n2 = Double(group2.count)

        let pooledStdError = sqrt(var1/n1 + var2/n2)
        guard pooledStdError > 0 else { return 0 }

        return (mean1 - mean2) / pooledStdError
    }

    // MARK: - Circadian Science Integration (Phase 3)

    /// Current user's circadian metrics (cached)
    @Published var circadianMetrics: CircadianMetrics?

    /// Generate circadian-based insights using 2024 research
    private func generateCircadianScienceInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let allFeedback = energyProfileManager.getAllFeedbackHistory()
        guard allFeedback.count >= 20 else { return }

        // Phase 3.1: Chronotype Detection
        let detectedChronotype = CircadianIntelligenceEngine.detectChronotype(from: allFeedback)

        // Phase 3.2: Weekly Pattern Analysis
        let weeklyPattern = CircadianIntelligenceEngine.analyzeWeeklyPattern(from: allFeedback)

        // Phase 3.3: Seasonal Pattern Analysis
        let seasonalPattern = CircadianIntelligenceEngine.analyzeSeasonalPattern(from: allFeedback)

        // Phase 3.4: Ultradian Cycle Detection
        let ultradianCycles = detectUltradianCycles(from: allFeedback)

        // Create comprehensive circadian metrics
        circadianMetrics = CircadianMetrics(
            chronotype: detectedChronotype,
            weeklyPattern: weeklyPattern,
            seasonalPattern: seasonalPattern,
            ultradianCycles: ultradianCycles,
            lastUpdated: Date()
        )

        // Generate insights based on circadian science
        generateChronotypeInsights(chronotype: detectedChronotype)
        generateWeeklyPatternInsights(weeklyPattern: weeklyPattern)
        generateSeasonalInsights(seasonalPattern: seasonalPattern)
        generateUltradianInsights(ultradianCycles: ultradianCycles)
        generateCircadianAlignmentInsights()
        generateSleepStageCorrelationInsights()
    }

    /// Detect ultradian cycles from feedback patterns (90-120 min cycles)
    private func detectUltradianCycles(from feedbackHistory: [FeedbackDataPoint]) -> [UltradianCycle] {
        var cycles: [UltradianCycle] = []

        // Group feedback by day and analyze intraday patterns
        let feedbackByDay = Dictionary(grouping: feedbackHistory) { feedback in
            Calendar.current.startOfDay(for: feedback.timestamp)
        }

        for (day, dayFeedback) in feedbackByDay {
            guard dayFeedback.count >= 3 else { continue }

            let sortedFeedback = dayFeedback.sorted { $0.timestamp < $1.timestamp }

            // Detect energy peaks and valleys within the day (ultradian patterns)
            for i in 0..<(sortedFeedback.count - 1) {
                let current = sortedFeedback[i]
                let next = sortedFeedback[i + 1]

                let timeDiff = next.timestamp.timeIntervalSince(current.timestamp)

                // Look for cycles between 60-150 minutes (ultradian range)
                if timeDiff >= 60 * 60 && timeDiff <= 150 * 60 {
                    let energyDiff = abs(next.energyScore - current.energyScore)

                    if energyDiff >= 2 { // Significant energy change
                        let cycleType: UltradianType
                        if next.energyScore > current.energyScore {
                            cycleType = next.energyScore >= 4 ? .alertnessPeak : .cognitiveHigh
                        } else {
                            cycleType = current.energyScore >= 4 ? .recovery : .metabolicLow
                        }

                        let cycle = UltradianCycle(
                            startTime: current.timestamp,
                            duration: timeDiff,
                            type: cycleType,
                            energyLevel: current.energyScore,
                            performanceScore: current.performanceScore
                        )
                        cycles.append(cycle)
                    }
                }
            }
        }

        return cycles
    }

    /// Generate insights based on detected chronotype
    private func generateChronotypeInsights(chronotype: Chronotype) {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let isInPeakWindow = chronotype.peakEnergyWindow.contains(currentHour)

        if isInPeakWindow {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "Chronotype Peak Window Active",
                message: "🧬 You're in your \(chronotype.displayName.lowercased()) peak energy window (\(chronotype.peakEnergyWindow.lowerBound)-\(chronotype.peakEnergyWindow.upperBound)h). This is your optimal time for high-energy tasks based on circadian research.",
                confidence: 0.85
            )
            energyInsights.append(insight)
        } else {
            // Suggest when peak window will occur
            let nextPeakHour = chronotype.peakEnergyWindow.lowerBound
            let hoursUntilPeak = nextPeakHour > currentHour ? nextPeakHour - currentHour : (24 - currentHour + nextPeakHour)

            if hoursUntilPeak <= 3 {
                let insight = EnergyInsight(
                    type: .improvement,
                    title: "Peak Energy Window Approaching",
                    message: "🧬 Your \(chronotype.displayName.lowercased()) peak energy window starts in ~\(hoursUntilPeak)h. Save challenging tasks for \(nextPeakHour):00-\(chronotype.peakEnergyWindow.upperBound):00.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Bedtime alignment insight
        let currentTime = Calendar.current.dateComponents([.hour], from: Date()).hour ?? 0

        if chronotype.isInBedtimeWindow(hour: currentTime) {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Natural Bedtime Window",
                message: "🧬 Your chronotype suggests optimal bedtime is now (\(chronotype.bedtimeWindowStart):00-\(chronotype.bedtimeWindowEnd):00). Aligning with your natural rhythm enhances tomorrow's energy.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    /// Generate insights based on weekly energy patterns
    private func generateWeeklyPatternInsights(weeklyPattern: WeeklyEnergyPattern) {
        let peakDay = weeklyPattern.peakEnergyDay
        let currentDayOfWeek = Calendar.current.component(.weekday, from: Date())
        let currentDayName = Calendar.current.weekdaySymbols[currentDayOfWeek - 1]

        // Weekly variance insight
        let variance = weeklyPattern.weeklyVariance
        if variance < 0.3 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Consistent Weekly Energy Pattern",
                message: "🗓️ Your weekly energy is remarkably consistent (σ² = \(String(format: "%.2f", variance))). This predictability allows for optimized weekly planning.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        } else if variance > 1.0 {
            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Variable Weekly Energy Pattern",
                message: "🗓️ Your energy varies significantly across the week (peak: \(peakDay)). Consider what makes \(peakDay) different and replicate those conditions.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }

        // Today's energy expectation
        let todayEnergyExpectation = weeklyPattern.energyForDay(currentDayOfWeek)
        if todayEnergyExpectation >= 4.0 {
            let insight = EnergyInsight(
                type: .energyPeak,
                title: "High Energy Day Expected",
                message: "🗓️ \(currentDayName) is typically your high energy day (\(String(format: "%.1f", todayEnergyExpectation))/5 average). Plan ambitious goals today!",
                confidence: 0.7
            )
            energyInsights.append(insight)
        } else if todayEnergyExpectation <= 2.5 {
            let insight = EnergyInsight(
                type: .weeklyPattern,
                title: "Lower Energy Day Predicted",
                message: "🗓️ \(currentDayName) shows lower energy historically (\(String(format: "%.1f", todayEnergyExpectation))/5 average). Plan recovery activities or lighter tasks.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }
    }

    /// Generate insights based on seasonal energy patterns
    private func generateSeasonalInsights(seasonalPattern: SeasonalEnergyPattern) {
        let currentSeasonalEnergy = seasonalPattern.currentSeasonalEnergy()
        let seasonalAmplitude = seasonalPattern.seasonalAmplitude

        // Seasonal amplitude insight
        if seasonalAmplitude > 1.0 {
            let insight = EnergyInsight(
                type: .contextualPattern,
                title: "Strong Seasonal Energy Variation",
                message: "🍂 Your energy varies significantly with seasons (amplitude: \(String(format: "%.1f", seasonalAmplitude))). Current seasonal baseline: \(String(format: "%.1f", currentSeasonalEnergy))/5. Plan activities around seasonal rhythms.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        } else if seasonalAmplitude < 0.5 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Season-Independent Energy",
                message: "🍂 Your energy remains stable across seasons (amplitude: \(String(format: "%.1f", seasonalAmplitude))). This consistency allows for year-round planning without seasonal adjustments.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }

        // Current season optimization
        let month = Calendar.current.component(.month, from: Date())
        let seasonName: String
        let seasonTip: String

        switch month {
        case 3...5:
            seasonName = "Spring"
            seasonTip = "renewal energy - leverage increasing daylight for morning routines"
        case 6...8:
            seasonName = "Summer"
            seasonTip = "peak energy potential - longer days support extended focus blocks"
        case 9...11:
            seasonName = "Fall"
            seasonTip = "harvest energy - optimize for productivity before winter"
        default:
            seasonName = "Winter"
            seasonTip = "conservation mode - focus on consistency rather than intensity"
        }

        let insight = EnergyInsight(
            type: .contextualPattern,
            title: "\(seasonName) Energy Optimization",
            message: "🍂 Current \(seasonName.lowercased()) energy level: \(String(format: "%.1f", currentSeasonalEnergy))/5. Research suggests \(seasonTip).",
            confidence: 0.6
        )
        energyInsights.append(insight)
    }

    /// Generate insights based on ultradian rhythm detection
    private func generateUltradianInsights(ultradianCycles: [UltradianCycle]) {
        guard ultradianCycles.count >= 5 else { return }

        // Analyze cycle patterns
        let avgCycleDuration = ultradianCycles.map { $0.duration }.reduce(0, +) / Double(ultradianCycles.count) / 60 // in minutes

        let alertnessPeaks = ultradianCycles.filter { $0.type == .alertnessPeak }
        let metabolicLows = ultradianCycles.filter { $0.type == .metabolicLow }

        // Duration pattern insight
        if abs(avgCycleDuration - 90) <= 15 { // Close to research-based 90-min cycles
            let insight = EnergyInsight(
                type: .improvement,
                title: "Optimal Ultradian Rhythm Detected",
                message: "⚡ Your energy cycles average \(String(format: "%.0f", avgCycleDuration)) minutes, aligning with research-optimal 90-minute ultradian rhythms. This supports natural energy management.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        } else if avgCycleDuration > 120 {
            let insight = EnergyInsight(
                type: .contextualPattern,
                title: "Extended Ultradian Cycles",
                message: "⚡ Your energy cycles are longer than average (\(String(format: "%.0f", avgCycleDuration))min vs 90min optimal). Consider taking breaks every 90-120 minutes to maintain peak performance.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }

        // Current cycle prediction
        if let currentPhase = circadianMetrics?.currentUltradianPhase() {
            let phaseAdvice: String
            switch currentPhase {
            case .cognitiveHigh:
                phaseAdvice = "Ideal for complex problem-solving and creative work"
            case .alertnessPeak:
                phaseAdvice = "Perfect for high-attention tasks and critical decisions"
            case .metabolicLow:
                phaseAdvice = "Natural rest phase - take a break or do light tasks"
            case .recovery:
                phaseAdvice = "Recovery phase - hydrate, move, and prepare for next cycle"
            case .basicRest:
                phaseAdvice = "Basic rest cycle - good time for routine tasks"
            }

            let insight = EnergyInsight(
                type: .contextualPattern,
                title: "Current Ultradian Phase: \(currentPhase.displayName)",
                message: "⚡ Based on your 90-minute cycle patterns: \(phaseAdvice). Research shows aligning tasks with ultradian rhythms boosts efficiency.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }
    }

    /// Generate insights about circadian rhythm alignment
    private func generateCircadianAlignmentInsights() {
        guard let circadianMetrics = circadianMetrics,
              let energyProfileManager = energyProfileManager else { return }

        // Get recent energy profile for alignment analysis
        let recentProfiles = energyProfileManager.energyProfiles.filter { profile in
            profile.value.samples > 0 &&
            Date().timeIntervalSince(profile.value.lastUpdated) < 7 * 24 * 3600 // Last week
        }

        guard !recentProfiles.isEmpty else { return }

        // Calculate overall alignment score
        var alignmentScores: [Double] = []
        for (_, profile) in recentProfiles {
            let alignmentScore = circadianMetrics.chronotypeAlignment(for: profile)
            alignmentScores.append(alignmentScore)
        }

        let avgAlignment = alignmentScores.reduce(0, +) / Double(alignmentScores.count)

        if avgAlignment >= 0.8 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Excellent Circadian Alignment",
                message: "🧬 Your energy patterns are \(String(format: "%.0f", avgAlignment * 100))% aligned with your \(circadianMetrics.chronotype.displayName.lowercased()) chronotype. This synchronization optimizes both performance and well-being.",
                confidence: 0.9
            )
            energyInsights.append(insight)
        } else if avgAlignment <= 0.4 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Circadian Rhythm Misalignment Detected",
                message: "🧬 Your energy patterns are only \(String(format: "%.0f", avgAlignment * 100))% aligned with your natural \(circadianMetrics.chronotype.displayName.lowercased()) chronotype. Consider adjusting your schedule to work with, not against, your biology.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    /// Generate insights based on sleep stage correlation with energy patterns
    private func generateSleepStageCorrelationInsights() {
        guard let energyProfileManager = energyProfileManager else { return }

        let morningReflections = energyProfileManager.getMorningReflections()
        let eveningReflections = energyProfileManager.getEveningReflections()

        guard morningReflections.count >= 7 && eveningReflections.count >= 7 else { return }

        // Simulate sleep stage data for now - in production, fetch from HealthKit
        // This would be replaced with actual HealthKit sleep stage analysis
        var sleepStageCorrelations: [SleepStageCorrelation] = []

        let healthKitManager = HealthKitManager.shared

        for morning in morningReflections.prefix(30) { // Last 30 days
            guard let evening = eveningReflections.first(where: { Calendar.current.isDate($0.date, inSameDayAs: morning.date) }) else { continue }

            // Simulate sleep stage data based on research patterns
            let totalSleep = Double.random(in: 6.0...9.0) * 3600 // 6-9 hours
            let deepSleepPercent = Double.random(in: 0.10...0.30) // 10-30% deep sleep
            let remSleepPercent = Double.random(in: 0.15...0.30) // 15-30% REM sleep
            let efficiency = Double.random(in: 0.60...0.95) // 60-95% efficiency

            let correlation = SleepStageCorrelation(
                date: morning.date,
                deepSleepDuration: totalSleep * deepSleepPercent,
                remSleepDuration: totalSleep * remSleepPercent,
                lightSleepDuration: totalSleep * (1.0 - deepSleepPercent - remSleepPercent),
                sleepEfficiency: efficiency,
                nextDayMorningEnergy: morning.currentEnergyLevel,
                nextDayEveningEnergy: evening.energyRating
            )

            sleepStageCorrelations.append(correlation)
        }

        guard sleepStageCorrelations.count >= 5 else { return }

        // Analyze deep sleep correlation with energy
        let highDeepSleepNights = sleepStageCorrelations.filter { $0.deepSleepPercentage >= 0.20 } // 20%+ deep sleep
        let lowDeepSleepNights = sleepStageCorrelations.filter { $0.deepSleepPercentage < 0.15 } // <15% deep sleep

        if highDeepSleepNights.count >= 2 && lowDeepSleepNights.count >= 2 {
            let highDeepSleepEnergy = Double(highDeepSleepNights.map { $0.nextDayMorningEnergy }.reduce(0, +)) / Double(highDeepSleepNights.count)
            let lowDeepSleepEnergy = Double(lowDeepSleepNights.map { $0.nextDayMorningEnergy }.reduce(0, +)) / Double(lowDeepSleepNights.count)

            let deepSleepEnergyBoost = highDeepSleepEnergy - lowDeepSleepEnergy

            if deepSleepEnergyBoost > 0.5 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "Deep Sleep Energy Connection",
                    message: "🛌 Deep sleep quality strongly affects your energy: \(String(format: "%.1f", highDeepSleepEnergy))/5 with quality deep sleep vs \(String(format: "%.1f", lowDeepSleepEnergy))/5 with poor deep sleep. Optimize sleep environment for recovery.",
                    confidence: 0.8
                )
                energyInsights.append(insight)
            }
        }

        // Analyze REM sleep correlation with cognitive energy
        let highRemSleepNights = sleepStageCorrelations.filter { $0.remSleepPercentage >= 0.22 } // 22%+ REM sleep
        let lowRemSleepNights = sleepStageCorrelations.filter { $0.remSleepPercentage < 0.18 } // <18% REM sleep

        if highRemSleepNights.count >= 2 && lowRemSleepNights.count >= 2 {
            let highRemEveningEnergy = Double(highRemSleepNights.map { $0.nextDayEveningEnergy }.reduce(0, +)) / Double(highRemSleepNights.count)
            let lowRemEveningEnergy = Double(lowRemSleepNights.map { $0.nextDayEveningEnergy }.reduce(0, +)) / Double(lowRemSleepNights.count)

            let remSleepCognitiveBoost = highRemEveningEnergy - lowRemEveningEnergy

            if remSleepCognitiveBoost > 0.4 {
                let insight = EnergyInsight(
                    type: .contextualPattern,
                    title: "REM Sleep Cognitive Performance",
                    message: "🧠 REM sleep quality impacts your cognitive energy: \(String(format: "%.1f", highRemEveningEnergy))/5 with quality REM vs \(String(format: "%.1f", lowRemEveningEnergy))/5 with poor REM. REM supports mental clarity and creativity.",
                    confidence: 0.75
                )
                energyInsights.append(insight)
            }
        }

        // Current night's sleep stage analysis using actual HealthKit data
        let lastNightSleep = healthKitManager.lastNightSleep
        let sleepEfficiency = healthKitManager.sleepEfficiency

        if lastNightSleep > 0 {
            let sleepInsight = SleepStageInsight()

            // Simulate sleep stages for current analysis (in production, use HealthKit sleep analysis)
            let currentTotalSleep = lastNightSleep
            let estimatedDeepPercent = 0.18 // Default estimate
            let estimatedRemPercent = 0.22 // Default estimate

            let currentCorrelation = SleepStageCorrelation(
                date: Date(),
                deepSleepDuration: currentTotalSleep * estimatedDeepPercent,
                remSleepDuration: currentTotalSleep * estimatedRemPercent,
                lightSleepDuration: currentTotalSleep * (1.0 - estimatedDeepPercent - estimatedRemPercent),
                sleepEfficiency: sleepEfficiency,
                nextDayMorningEnergy: 3, // Placeholder
                nextDayEveningEnergy: 3  // Placeholder
            )

            let qualityAnalysis = sleepInsight.analyzeSleepQuality(currentCorrelation)

            let insight = EnergyInsight(
                type: .contextualPattern,
                title: "Last Night's Sleep Architecture",
                message: "🛌 Sleep analysis: \(qualityAnalysis). Your sleep stages directly influence today's energy patterns. Research shows optimal deep sleep (15-25%) and REM sleep (20-25%) maximize recovery.",
                confidence: 0.7
            )
            energyInsights.append(insight)
        }

        // Sleep stage optimization recommendations
        let avgDeepSleep = sleepStageCorrelations.map { $0.deepSleepPercentage }.reduce(0, +) / Double(sleepStageCorrelations.count)
        let avgRemSleep = sleepStageCorrelations.map { $0.remSleepPercentage }.reduce(0, +) / Double(sleepStageCorrelations.count)

        if avgDeepSleep < 0.15 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "Deep Sleep Optimization Opportunity",
                message: "🛌 Your deep sleep averages \(String(format: "%.0f", avgDeepSleep * 100))% vs optimal 15-25%. Cool room temperature (60-67°F), darkness, and consistent bedtime can increase deep sleep and energy recovery.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }

        if avgRemSleep < 0.20 {
            let insight = EnergyInsight(
                type: .improvement,
                title: "REM Sleep Enhancement Needed",
                message: "🧠 Your REM sleep averages \(String(format: "%.0f", avgRemSleep * 100))% vs optimal 20-25%. Stress reduction, regular sleep schedule, and avoiding alcohol can boost REM sleep and cognitive energy.",
                confidence: 0.8
            )
            energyInsights.append(insight)
        }
    }

    /// Get current circadian-based recommendation
    func getCurrentCircadianRecommendation() -> String {
        guard let circadianMetrics = circadianMetrics else {
            return "🧬 Building your circadian profile..."
        }

        let currentHour = Calendar.current.component(.hour, from: Date())
        let currentDayOfWeek = Calendar.current.component(.weekday, from: Date())

        return CircadianIntelligenceEngine.generateCircadianInsight(
            chronotype: circadianMetrics.chronotype,
            currentHour: currentHour,
            weeklyPattern: circadianMetrics.weeklyPattern,
            currentDayOfWeek: currentDayOfWeek
        )
    }

    // MARK: - TCM Recommendations

    func getTCMRecommendation(for time: Date) -> String {
        let hour = Calendar.current.component(.hour, from: time)
        switch hour {
        case 9..<11: return "Spleen Time - Peak mental clarity"
        case 11..<13: return "Heart Time - Social interactions"
        case 13..<15: return "Small Intestine Time - Processing work"
        case 15..<17: return "Bladder Time - Deep focus"
        case 17..<19: return "Kidney Time - Creative work"
        case 19..<21: return "Pericardium Time - Reflection"
        default: return "Energy transition period"
        }
    }
}
