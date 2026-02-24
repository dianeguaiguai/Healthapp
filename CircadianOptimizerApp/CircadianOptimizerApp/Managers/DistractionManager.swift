import Foundation
import Combine

// MARK: - Distraction Manager
// Handles distraction logging and analytics

class DistractionManager: ObservableObject {
    // MARK: - Singleton
    static let shared = DistractionManager()
    
    // MARK: - Published Properties
    @Published private(set) var distractions: [DistractionLog] = []
    
    // MARK: - Constants
    private let saveKey = "distractionLogs.v1"
    private let maxStorageDays = 30 // Keep 30 days of distraction logs
    
    // MARK: - Initialization
    private init() {
        loadDistractions()
        cleanupOldDistractions()
    }
    
    // MARK: - Persistence Methods
    
    private func loadDistractions() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.debug("No saved distraction logs found", category: .focusBlock)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            distractions = try decoder.decode([DistractionLog].self, from: data)
            AppLogger.info("Loaded \(distractions.count) distraction logs", category: .focusBlock)
        } catch {
            AppLogger.error("Error loading distraction logs: \(error)", category: .focusBlock)
            distractions = []
        }
    }
    
    private func saveDistractions() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(distractions)
            UserDefaults.standard.set(data, forKey: saveKey)
            AppLogger.debug("Saved \(distractions.count) distraction logs", category: .focusBlock)
        } catch {
            AppLogger.error("Error saving distraction logs: \(error)", category: .focusBlock)
        }
    }
    
    private func cleanupOldDistractions() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -maxStorageDays, to: Date()) ?? Date()
        let initialCount = distractions.count
        distractions.removeAll { log in
            log.timestamp < cutoffDate
        }
        
        if distractions.count != initialCount {
            AppLogger.info("Cleaned up \(initialCount - distractions.count) old distraction logs", category: .focusBlock)
            saveDistractions()
        }
    }
    
    // MARK: - Public Methods
    
    /// Log a distraction for the current focus block
    /// - Parameters:
    ///   - blockId: The ID of the focus block being interrupted
    ///   - type: Optional type of distraction (can be categorized later)
    ///   - source: Source of the distraction (.user or .system)
    func logDistraction(blockId: UUID, type: DistractionType? = nil, source: DistractionSource, appName: String? = nil) {
        let log = DistractionLog(
            timestamp: Date(),
            blockId: blockId,
            distractionType: type,
            source: source,
            appName: appName
        )

        distractions.append(log)
        saveDistractions()

        AppLogger.info("Logged distraction for block \(blockId) [source: \(source), app: \(appName ?? "-") ]", category: .focusBlock)

        // Trigger haptic feedback
        HapticManager.shared.playWarning()
    }

    /// Get distraction count for a specific focus block, filtered by source if provided
    func getDistractionCount(for blockId: UUID, source: DistractionSource? = nil) -> Int {
        distractions.filter { $0.blockId == blockId && (source == nil || $0.source == source) }.count
    }

    /// Get a tuple with all distraction counts for this block (total, manual, system)
    func getAllDistractionCounts(for blockId: UUID) -> (total: Int, manual: Int, system: Int) {
        let blockDistractions = distractions.filter { $0.blockId == blockId }
        let manual = blockDistractions.filter { $0.source == .user }.count
        let system = blockDistractions.filter { $0.source == .system }.count
        return (blockDistractions.count, manual, system)
    }

    /// Get distraction count (all time) for a given source (optional filter)
    func getDistractionCount(source: DistractionSource? = nil) -> Int {
        distractions.filter { source == nil || $0.source == source }.count
    }

    /// Get a tuple with all distraction counts (total, manual, system), all time
    func getAllDistractionCounts() -> (total: Int, manual: Int, system: Int) {
        let manual = distractions.filter { $0.source == .user }.count
        let system = distractions.filter { $0.source == .system }.count
        return (distractions.count, manual, system)
    }
    
    /// Get all distractions for a specific focus block
    /// - Parameter blockId: The ID of the focus block
    /// - Returns: Array of distraction logs
    func getDistractions(for blockId: UUID) -> [DistractionLog] {
        return distractions.filter { $0.blockId == blockId }.sorted { $0.timestamp < $1.timestamp }
    }
    
    /// Update the type of a distraction (for categorization after logging)
    /// - Parameters:
    ///   - distractionId: The ID of the distraction to update
    ///   - type: The new distraction type
    func updateDistractionType(distractionId: UUID, type: DistractionType) {
        if let index = distractions.firstIndex(where: { $0.id == distractionId }) {
            let updated = DistractionLog(
                id: distractions[index].id,
                timestamp: distractions[index].timestamp,
                blockId: distractions[index].blockId,
                distractionType: type,
                source: distractions[index].source // preserve original source
            )
            distractions[index] = updated
            saveDistractions()
            AppLogger.debug("Updated distraction type to \(type.rawValue)", category: .focusBlock)
        }
    }
    
    /// Delete a distraction log (for undo functionality)
    /// - Parameter distractionId: The ID of the distraction to delete
    func deleteDistraction(distractionId: UUID) {
        distractions.removeAll { $0.id == distractionId }
        saveDistractions()
        AppLogger.debug("Deleted distraction log \(distractionId)", category: .focusBlock)
    }
    
    /// Get distraction analytics for insights
    /// - Returns: Analytics data including patterns and trends
    func getDistractionAnalytics() -> DistractionAnalytics {
        // Filter to last 7 days for analysis
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let recentDistractions = distractions.filter { $0.timestamp >= sevenDaysAgo }
        
        // Calculate total distractions
        let totalDistractions = recentDistractions.count
        
        // Get unique block IDs to calculate average per block
        let uniqueBlockIds = Set(recentDistractions.map { $0.blockId })
        let averagePerBlock = uniqueBlockIds.isEmpty ? 0.0 : Double(totalDistractions) / Double(uniqueBlockIds.count)
        
        // Find most common distraction type
        let typedDistractions = recentDistractions.compactMap { $0.distractionType }
        let mostCommonType: DistractionType? = {
            guard !typedDistractions.isEmpty else { return nil }
            let counts = Dictionary(grouping: typedDistractions) { $0 }
                .mapValues { $0.count }
            return counts.max(by: { $0.value < $1.value })?.key
        }()
        
        // Calculate longest focus streak (time between distractions)
        let longestFocusStreak = calculateLongestFocusStreak(from: recentDistractions)
        
        // Calculate improvement from previous week
        let improvementPercentage = calculateImprovementPercentage()
        
        return DistractionAnalytics(
            totalDistractions: totalDistractions,
            averagePerBlock: averagePerBlock,
            mostCommonType: mostCommonType,
            longestFocusStreak: longestFocusStreak,
            improvementPercentage: improvementPercentage
        )
    }
    
    /// Calculate focus score for a specific focus block
    /// - Parameter blockId: The ID of the focus block
    /// - Returns: Focus score from 0.0 (very distracted) to 1.0 (perfect focus)
    func calculateFocusScore(for blockId: UUID) -> Double {
        let blockDistractions = distractions.filter { $0.blockId == blockId }
        
        // If no distractions, perfect focus
        guard !blockDistractions.isEmpty else { return 1.0 }
        
        // Get block duration (this would need to be passed in or retrieved from FocusBlockManager)
        // For now, assume 1 hour average block duration
        let assumedDuration: TimeInterval = 3600 // 1 hour
        let distractionRate = Double(blockDistractions.count) / (assumedDuration / 3600) // per hour
        
        // Focus score: 1.0 = perfect focus, 0.0 = very distracted
        // Scale: 0 distractions/hour = 1.0, 10+ distractions/hour = 0.0
        return max(0, 1.0 - (distractionRate / 10.0))
    }
    
    /// Calculate overall focus score for the last 7 days
    /// - Returns: Average focus score across all focus blocks
    func calculateOverallFocusScore() -> Double {
        let sevenDaysAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let recentDistractions = distractions.filter { $0.timestamp >= sevenDaysAgo }
        
        // Group distractions by block ID
        let distractionsByBlock = Dictionary(grouping: recentDistractions) { $0.blockId }
        
        // Calculate focus score for each block
        let focusScores = distractionsByBlock.map { (blockId, blockDistractions) in
            let distractionRate = Double(blockDistractions.count) / 1.0 // Assume 1 hour blocks
            return max(0, 1.0 - (distractionRate / 10.0))
        }
        
        // Return average focus score
        return focusScores.isEmpty ? 1.0 : focusScores.reduce(0, +) / Double(focusScores.count)
    }
    
    /// Get focus insights based on distraction patterns
    /// - Returns: Array of personalized insights
    func generateFocusInsights() -> [FocusInsight] {
        var insights: [FocusInsight] = []
        let analytics = getDistractionAnalytics()
        
        // Insight 1: Overall focus score
        let overallScore = calculateOverallFocusScore()
        if overallScore >= 0.8 {
            insights.append(FocusInsight(
                type: .excellent,
                title: "Excellent Focus!",
                message: "Your focus score is \(Int(overallScore * 100))%. You're maintaining great concentration.",
                icon: "star.fill",
                color: .green
            ))
        } else if overallScore >= 0.6 {
            insights.append(FocusInsight(
                type: .good,
                title: "Good Focus",
                message: "Your focus score is \(Int(overallScore * 100))%. You're doing well with minimal distractions.",
                icon: "checkmark.circle.fill",
                color: .blue
            ))
        } else if overallScore >= 0.4 {
            insights.append(FocusInsight(
                type: .needsImprovement,
                title: "Focus Needs Work",
                message: "Your focus score is \(Int(overallScore * 100))%. Try reducing distractions during focus blocks.",
                icon: "exclamationmark.triangle.fill",
                color: .orange
            ))
        } else {
            insights.append(FocusInsight(
                type: .poor,
                title: "High Distraction Level",
                message: "Your focus score is \(Int(overallScore * 100))%. Consider finding a quieter environment.",
                icon: "xmark.circle.fill",
                color: .red
            ))
        }
        
        // Insight 2: Most common distraction type
        if let mostCommon = analytics.mostCommonType {
            insights.append(FocusInsight(
                type: .pattern,
                title: "Common Distraction",
                message: "Your most frequent distraction is \(mostCommon.rawValue). Consider strategies to minimize this.",
                icon: mostCommon.icon,
                color: .purple
            ))
        }
        
        // Insight 3: Improvement trend
        if let improvement = analytics.improvementPercentage {
            if improvement > 0 {
                insights.append(FocusInsight(
                    type: .improvement,
                    title: "Getting Better!",
                    message: "You've reduced distractions by \(Int(improvement))% this week. Keep it up!",
                    icon: "arrow.up.circle.fill",
                    color: .green
                ))
            } else if improvement < 0 {
                insights.append(FocusInsight(
                    type: .decline,
                    title: "More Distractions",
                    message: "Distractions increased by \(Int(abs(improvement)))% this week. Try refocusing strategies.",
                    icon: "arrow.down.circle.fill",
                    color: .orange
                ))
            }
        }
        
        return insights
    }
    
    // MARK: - Private Helper Methods
    
    private func calculateLongestFocusStreak(from logs: [DistractionLog]) -> TimeInterval {
        guard logs.count > 1 else { return 0 }
        
        // Group by block ID
        let groupedByBlock = Dictionary(grouping: logs) { $0.blockId }
        
        var longestStreak: TimeInterval = 0
        
        for (_, blockLogs) in groupedByBlock {
            let sortedLogs = blockLogs.sorted { $0.timestamp < $1.timestamp }
            
            for i in 0..<(sortedLogs.count - 1) {
                let timeBetween = sortedLogs[i + 1].timestamp.timeIntervalSince(sortedLogs[i].timestamp)
                longestStreak = max(longestStreak, timeBetween)
            }
        }
        
        return longestStreak
    }
    
    private func calculateImprovementPercentage() -> Double? {
        let now = Date()
        let calendar = Calendar.current
        
        // Current week (last 7 days)
        let sevenDaysAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        let currentWeekDistractions = distractions.filter { $0.timestamp >= sevenDaysAgo }
        
        // Previous week (7-14 days ago)
        let fourteenDaysAgo = calendar.date(byAdding: .day, value: -14, to: now) ?? now
        let previousWeekDistractions = distractions.filter {
            $0.timestamp >= fourteenDaysAgo && $0.timestamp < sevenDaysAgo
        }
        
        guard !previousWeekDistractions.isEmpty else { return nil }
        
        let currentCount = currentWeekDistractions.count
        let previousCount = previousWeekDistractions.count
        
        // Positive percentage means improvement (fewer distractions)
        let improvement = Double(previousCount - currentCount) / Double(previousCount) * 100
        
        return improvement
    }
}

// MARK: - Analytics Helpers (Last N Days)

/// Returns date-keyed counts for the last N days (inclusive of today)
/// Each entry contains total, manual and system counts
func getDailyCounts(lastNDays: Int = 7) -> [(date: Date, total: Int, manual: Int, system: Int)] {
    let calendar = Calendar.current
    let startDate = calendar.startOfDay(for: Date().addingTimeInterval(-Double(lastNDays - 1) * AppConstants.Duration.oneDay))
    let endDate = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
    
    // Initialize buckets
    var buckets: [Date: (total: Int, manual: Int, system: Int)] = [:]
    var day = startDate
    while day < endDate {
        buckets[day] = (0, 0, 0)
        day = calendar.date(byAdding: .day, value: 1, to: day) ?? endDate
    }
    
    for log in DistractionManager.shared.distractions { // Use DistractionManager.shared.distractions
        guard log.timestamp >= startDate && log.timestamp < endDate else { continue }
        let dayKey = calendar.startOfDay(for: log.timestamp)
        var entry = buckets[dayKey] ?? (0, 0, 0)
        entry.total += 1
        if log.source == .user { entry.manual += 1 } else { entry.system += 1 }
        buckets[dayKey] = entry
    }
    
    return buckets.keys.sorted().map { key in
        let entry = buckets[key] ?? (0, 0, 0)
        return (date: key, total: entry.total, manual: entry.manual, system: entry.system)
    }
}

/// Returns source breakdown for the last N days
func getSourceBreakdown(lastNDays: Int = 7) -> (total: Int, manual: Int, system: Int, manualPct: Double, systemPct: Double) {
    let cutoff = Date().addingTimeInterval(-Double(lastNDays) * AppConstants.Duration.oneDay)
    let recent = DistractionManager.shared.distractions.filter { $0.timestamp >= cutoff } // Use DistractionManager.shared.distractions
    let manual = recent.filter { $0.source == .user }.count
    let system = recent.filter { $0.source == .system }.count
    let total = recent.count
    let manualPct = total > 0 ? Double(manual) / Double(total) : 0
    let systemPct = total > 0 ? Double(system) / Double(total) : 0
    return (total, manual, system, manualPct, systemPct)
}

/// Returns distraction type breakdown for the last N days
func getTypeBreakdown(lastNDays: Int = 7) -> [(type: DistractionType, count: Int)] {
    let cutoff = Date().addingTimeInterval(-Double(lastNDays) * AppConstants.Duration.oneDay)
    let recent = DistractionManager.shared.distractions.filter { $0.timestamp >= cutoff } // Use DistractionManager.shared.distractions
    var counts: [DistractionType: Int] = [:]
    for log in recent {
        guard let t = log.distractionType else { continue }
        counts[t, default: 0] += 1
    }
    return counts.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
}

/// Returns top apps for the last N days
func getTopApps(lastNDays: Int = 7, limit: Int = 5) -> [(app: String, count: Int)] {
    let cutoff = Date().addingTimeInterval(-Double(lastNDays) * AppConstants.Duration.oneDay)
    let recent = DistractionManager.shared.distractions.filter { $0.timestamp >= cutoff && $0.appName != nil } // Use DistractionManager.shared.distractions
    var counts: [String: Int] = [:]
    for log in recent {
        if let name = log.appName { counts[name, default: 0] += 1 }
    }
    return counts.sorted { $0.value > $1.value }.prefix(limit).map { ($0.key, $0.value) }
}

/// Returns a histogram of distractions by hour (0-23) for the last N days
func getHourHistogram(lastNDays: Int = 7) -> [Int: Int] {
    let cutoff = Date().addingTimeInterval(-Double(lastNDays) * AppConstants.Duration.oneDay)
    let recent = DistractionManager.shared.distractions.filter { $0.timestamp >= cutoff } // Use DistractionManager.shared.distractions
    var counts: [Int: Int] = [:]
    for log in recent {
        let hour = Calendar.current.component(.hour, from: log.timestamp)
        counts[hour, default: 0] += 1
    }
    return counts
}

/// Calculates week-over-week percentage change (positive = improvement i.e., fewer distractions)
func getWeekOverWeekChange() -> Double? {
    let now = Date()
    let sevenDays = AppConstants.Duration.oneDay * 7
    let thisWeekCutoff = now.addingTimeInterval(-sevenDays)
    let lastWeekCutoff = now.addingTimeInterval(-sevenDays * 2)
    
    let thisWeek = DistractionManager.shared.distractions.filter { $0.timestamp >= thisWeekCutoff } // Use DistractionManager.shared.distractions
    let lastWeek = DistractionManager.shared.distractions.filter { $0.timestamp >= lastWeekCutoff && $0.timestamp < thisWeekCutoff } // Use DistractionManager.shared.distractions
    guard !lastWeek.isEmpty else { return nil }
    let change = Double(lastWeek.count - thisWeek.count) / Double(lastWeek.count) * 100.0
    return change
}



