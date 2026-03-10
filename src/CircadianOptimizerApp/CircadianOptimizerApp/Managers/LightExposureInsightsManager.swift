import Foundation

// MARK: - Light Exposure Insights Manager

/// Analyzes weekly light exposure data and generates actionable insights
/// Provides weekly summaries, trends, and recommendations
class LightExposureInsightsManager: ObservableObject {
    static let shared = LightExposureInsightsManager()
    
    // MARK: - Published Properties
    
    @Published var currentWeekSummary: WeeklyLightSummary?
    @Published var todaysRecord: DailyLightRecord?
    @Published var insights: [LightExposureInsight] = []
    @Published var isLoading: Bool = false
    
    // MARK: - Dependencies
    
    private let storageManager: LightExposureStorageManager
    
    // MARK: - Configuration
    
    private struct InsightConstants {
        static let targetMorningMinutes: Double = 20.0
        static let goodMorningMinutes: Double = 15.0
        static let minimumMorningMinutes: Double = 5.0
    }
    
    // MARK: - Throttling
    
    // Throttle refresh requests to prevent redundant syncs
    private var lastRefreshTime: Date?
    private let minimumRefreshInterval: TimeInterval = 30 // 30 seconds between refreshes
    
    // MARK: - Initialization
    
    private init() {
        self.storageManager = LightExposureStorageManager.shared
        
        // Load current week summary on initialization
        Task {
            AppLogger.info("[LIGHT_INSIGHTS] 🚀 Initializing LightExposureInsightsManager", category: .insights)
            await generateWeeklySummary()
            
            // Also ensure today's light exposure is estimated
            await estimateTodaysLightExposure()
        }
    }
    
    /// Estimate today's light exposure to ensure fresh data
    private func estimateTodaysLightExposure() async {
        AppLogger.info("[LIGHT_INSIGHTS] 📅 Estimating today's light exposure", category: .insights)
        do {
            let record = try await storageManager.getOrEstimateRecord(for: Date())
            await MainActor.run {
                todaysRecord = record
            }
            AppLogger.info("[LIGHT_INSIGHTS] ✅ Today's light exposure estimated: \(record.exposure.morningLightMinutes) min", category: .insights)
        } catch {
            AppLogger.error("[LIGHT_INSIGHTS] ❌ Failed to estimate today's light exposure: \(error.localizedDescription)", category: .insights)
        }
    }
    
    // MARK: - Public API
    
    /// Generate weekly summary for current week (rolling 7 days with today as last day)
    func generateWeeklySummary() async {
        await MainActor.run {
            isLoading = true
        }
        
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        
        // Get rolling 7 days: 6 days ago to today (today is last)
        guard let sixDaysAgo = calendar.date(byAdding: .day, value: -6, to: today) else {
            await MainActor.run {
                isLoading = false
            }
            return
        }
        
        // Get records for rolling 7 days
        let records = await storageManager.getRecords(from: sixDaysAgo, to: today)
        
        // Sort records by date (oldest first, today last)
        let sortedRecords = records.sorted { $0.date < $1.date }
        
        // Use sixDaysAgo as the "week start" for the summary (for compatibility)
        let summary = calculateWeeklySummary(records: sortedRecords, weekStart: sixDaysAgo)
        
        // Generate insights
        let generatedInsights = generateInsights(from: summary, records: records)
        
        // Update today's record if available
        let todaysRecord = sortedRecords.first { calendar.isDate($0.date, inSameDayAs: today) }
        
        await MainActor.run {
            currentWeekSummary = summary
            insights = generatedInsights
            if let todaysRecord = todaysRecord {
                self.todaysRecord = todaysRecord
            }
            isLoading = false
        }
        
        AppLogger.info("[LIGHT_INSIGHTS] Generated weekly summary with \(records.count) days", category: .insights)
    }
    
    /// Generate weekly summary for a specific week
    func generateWeeklySummary(for weekStartDate: Date) async -> WeeklyLightSummary? {
        let calendar = Calendar.current
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: weekStartDate)) else {
            return nil
        }
        
        let records = await storageManager.getWeeklyRecords(for: weekStart)
        return calculateWeeklySummary(records: records, weekStart: weekStart)
    }
    
    /// Get insights for a specific week
    func getInsights(for weekStartDate: Date) async -> [LightExposureInsight] {
        guard let summary = await generateWeeklySummary(for: weekStartDate) else {
            return []
        }
        
        let records = await storageManager.getWeeklyRecords(for: weekStartDate)
        return generateInsights(from: summary, records: records)
    }
    
    /// Refresh current week data (throttled to prevent redundant syncs)
    func refresh() async throws {
        // Check if refresh is already in progress
        if isLoading {
            AppLogger.info("[LIGHT_INSIGHTS] 🚫 Refresh already in progress, skipping", category: .insights)
            return
        }
        
        // Throttle refresh requests to prevent redundant syncs
        let now = Date()
        if let lastRefresh = lastRefreshTime, now.timeIntervalSince(lastRefresh) < minimumRefreshInterval {
            let secondsSinceLastRefresh = Int(now.timeIntervalSince(lastRefresh))
            AppLogger.info("[LIGHT_INSIGHTS] 🚫 Throttling refresh - last refresh \(secondsSinceLastRefresh)s ago (minimum: \(Int(minimumRefreshInterval))s)", category: .insights)
            return
        }
        
        lastRefreshTime = now
        AppLogger.info("[LIGHT_INSIGHTS] 🔄 Refreshing current week data", category: .insights)
        
        let calendar = Calendar.current
        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) else {
            return
        }
        
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) else {
            return
        }
        
        // Sync records for current week
        AppLogger.info("[LIGHT_INSIGHTS] 📊 Syncing missing records for current week", category: .insights)
        try await storageManager.syncRecords(from: weekStart, to: weekEnd)
        
        // Regenerate summary
        AppLogger.info("[LIGHT_INSIGHTS] 📈 Regenerating weekly summary after sync", category: .insights)
        await generateWeeklySummary()
    }
    
    /// Force refresh today's light exposure (re-estimates even if cached)
    func forceRefreshToday() async throws {
        AppLogger.info("[LIGHT_INSIGHTS] 🔄 Force refreshing today's light exposure", category: .insights)
        
        // Force re-estimate today's record
        _ = try await storageManager.forceReEstimate(for: Date())
        
        // Regenerate summary to include updated data
        await generateWeeklySummary()
        
        // Update today's record
        let record = try await storageManager.getOrEstimateRecord(for: Date())
        await MainActor.run {
            todaysRecord = record
        }
        
        AppLogger.info("[LIGHT_INSIGHTS] ✅ Today's light exposure force refreshed", category: .insights)
    }
    
    // MARK: - Private Methods
    
    /// Calculate weekly summary from records
    private func calculateWeeklySummary(records: [DailyLightRecord], weekStart: Date) -> WeeklyLightSummary {
        guard !records.isEmpty else {
            return WeeklyLightSummary(
                weekStartDate: weekStart,
                dailyRecords: [],
                averageMorningMinutes: 0.0,
                averageNaturalLightHours: 0.0,
                trend: .insufficient,
                bestDay: nil,
                worstDay: nil,
                daysWithGoodExposure: 0
            )
        }
        
        // Use median for morning minutes — robust against single-day outliers (e.g. long Sunday walk
        // inflating the mean while every weekday was near zero).
        let sortedMinutes = records.map { $0.exposure.morningLightMinutes }.sorted()
        let midIndex = sortedMinutes.count / 2
        let averageMorningMinutes: Double = sortedMinutes.count % 2 == 0
            ? Double(sortedMinutes[midIndex - 1] + sortedMinutes[midIndex]) / 2.0
            : Double(sortedMinutes[midIndex])

        // Mean for natural light hours is fine; fallback is now 0.0 so it won't inflate the figure.
        let totalNaturalHours = records.reduce(0.0) { $0 + $1.exposure.naturalLightHours }
        let averageNaturalLightHours = totalNaturalHours / Double(records.count)
        
        // Calculate trend
        let trend = records.calculateTrend()
        
        // Find best and worst days
        let bestDay = records.max(by: { $0.exposure.morningLightMinutes < $1.exposure.morningLightMinutes })?.date
        let worstDay = records.min(by: { $0.exposure.morningLightMinutes < $1.exposure.morningLightMinutes })?.date
        
        // Count days with good exposure (15+ minutes)
        let daysWithGoodExposure = records.filter { Double($0.exposure.morningLightMinutes) >= InsightConstants.goodMorningMinutes }.count
        
        return WeeklyLightSummary(
            weekStartDate: weekStart,
            dailyRecords: records,
            averageMorningMinutes: averageMorningMinutes,
            averageNaturalLightHours: averageNaturalLightHours,
            trend: trend,
            bestDay: bestDay,
            worstDay: worstDay,
            daysWithGoodExposure: daysWithGoodExposure
        )
    }
    
    /// Generate actionable insights from summary
    private func generateInsights(from summary: WeeklyLightSummary, records: [DailyLightRecord]) -> [LightExposureInsight] {
        var insights: [LightExposureInsight] = []
        
        // Insight 1: Overall performance
        if summary.averageMorningMinutes >= InsightConstants.targetMorningMinutes {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Excellent Light Exposure!",
                description: "You're averaging \(Int(summary.averageMorningMinutes)) minutes of morning light this week. Keep up the great work!",
                actionText: nil,
                priority: 1
            ))
        } else if summary.averageMorningMinutes >= InsightConstants.goodMorningMinutes {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Good Progress",
                description: "You're averaging \(Int(summary.averageMorningMinutes)) minutes. Try to reach 20+ minutes for optimal circadian benefits.",
                actionText: "Add a 5-minute morning walk",
                priority: 2
            ))
        } else if summary.averageMorningMinutes >= InsightConstants.minimumMorningMinutes {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Building the Habit",
                description: "You're getting \(Int(summary.averageMorningMinutes)) minutes on average. Aim for 15+ minutes daily for better energy.",
                actionText: "Try a 10-minute morning walk",
                priority: 3
            ))
        } else {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .warning,
                title: "Low Light Exposure",
                description: "You're averaging only \(Int(summary.averageMorningMinutes)) minutes. Morning light is crucial for energy and sleep.",
                actionText: "Start with 5 minutes outside after waking",
                priority: 1
            ))
        }
        
        // Insight 2: Trend analysis
        switch summary.trend {
        case .improving:
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Getting Better!",
                description: "Your light exposure is improving this week. Keep maintaining this routine.",
                actionText: nil,
                priority: 2
            ))
        case .declining:
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .warning,
                title: "Decreasing Exposure",
                description: "Your light exposure has decreased this week. Try to get back on track.",
                actionText: "Schedule morning light time",
                priority: 2
            ))
        case .insufficient:
            if summary.averageMorningMinutes < InsightConstants.minimumMorningMinutes {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .warning,
                    title: "Insufficient Light",
                    description: "Your light exposure is consistently too low. This can impact energy and sleep quality.",
                    actionText: "Set a morning light reminder",
                    priority: 1
                ))
            }
        case .stable:
            // Stable is good if above target, otherwise neutral
            break
        }
        
        // Insight 3: Consistency
        let consistency = Double(summary.daysWithGoodExposure) / Double(max(records.count, 1))
        if consistency >= 0.8 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Consistent Routine",
                description: "You're getting good light exposure on \(summary.daysWithGoodExposure) out of \(records.count) days this week.",
                actionText: nil,
                priority: 3
            ))
        } else if consistency < 0.5 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Build Consistency",
                description: "Try to get morning light on more days. Consistency is key for circadian alignment.",
                actionText: "Set a daily reminder",
                priority: 2
            ))
        }
        
        // Insight 4: Best day celebration
        if let bestDay = summary.bestDay, let bestRecord = records.first(where: { $0.date == bestDay }) {
            if Double(bestRecord.exposure.morningLightMinutes) >= InsightConstants.targetMorningMinutes {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .positive,
                    title: "Best Day This Week",
                    description: "You got \(bestRecord.exposure.morningLightMinutes) minutes of morning light on \(formatDate(bestDay)). That's excellent!",
                    actionText: nil,
                    priority: 4
                ))
            }
        }
        
        // Sort by priority
        insights.sort { $0.priority < $1.priority }
        
        return insights
    }
    
    /// Format date for display
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date)
    }
}

