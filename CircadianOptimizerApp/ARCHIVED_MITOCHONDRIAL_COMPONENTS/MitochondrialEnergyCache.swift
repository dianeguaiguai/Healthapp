import Foundation

// MARK: - Mitochondrial Energy Cache

/// High-performance intelligent caching system for mitochondrial energy calculations
/// Features context-aware invalidation, memory management, and performance monitoring
class MitochondrialEnergyCache {

    // MARK: - Cache Configuration

    private struct CacheConstants {
        static let maxCacheSize = 100 // Maximum number of cached results
        static let defaultTTLMinutes: Double = 2 // Reduced from 15 to 2 minutes for sleep debt sensitivity
        static let contextSensitiveTTLMinutes: Double = 1 // Reduced from 5 to 1 minute for high-change contexts
        static let cleanupIntervalMinutes: Double = 15 // Reduced from 30 to 15 minutes for more frequent cleanup
        static let performanceThresholdMs: Double = 100 // Performance threshold for monitoring
    }

    // MARK: - Cache Entry

    private struct CacheEntry {
        let result: CellularEnergyResult
        let timestamp: Date
        let context: CacheContext
        let calculationTimeMs: Double
        let hitCount: Int

        var isValid: Bool {
            let age = Date().timeIntervalSince(timestamp)
            let ttl = context.isHighChange ?
                CacheConstants.contextSensitiveTTLMinutes * 60 :
                CacheConstants.defaultTTLMinutes * 60
            return age < ttl
        }

        var ageMinutes: Double {
            return Date().timeIntervalSince(timestamp) / 60
        }
    }

    // MARK: - Cache Context

    private struct CacheContext: Hashable {
        let hour: Int
        let mealWindow: String // "fasting", "postMeal1h", "postMeal3h", etc.
        let sleepDebt: String // Rounded to 0.5h increments for cache efficiency
        let activityLevel: String // "low", "moderate", "high"
        let focusSession: Bool

        var isHighChange: Bool {
            // Context changes frequently during meals, focus sessions, high activity, or significant sleep debt
            let sleepDebtHours = Double(sleepDebt) ?? 0.0
            let hasSignificantSleepDebt = sleepDebtHours > 2.0 // 2+ hours of sleep debt requires more frequent updates

            return focusSession || activityLevel == "high" || mealWindow.contains("postMeal") || hasSignificantSleepDebt
        }

        // Create cache key for storage
        var cacheKey: String {
            return "\(hour)_\(mealWindow)_\(sleepDebt)_\(activityLevel)_\(focusSession)"
        }

        init(currentTime: Date, mealData: [EnhancedMealEntry], sleepDebt: TimeInterval, activityLevel: Double, focusSession: Bool) {
            let calendar = Calendar.current
            self.hour = calendar.component(.hour, from: currentTime)
            self.focusSession = focusSession

            // Determine meal window
            let recentMeals = mealData.filter { currentTime.timeIntervalSince($0.timestamp) < 4 * 3600 }
            if recentMeals.isEmpty {
                self.mealWindow = "fasting"
            } else {
                let timeSinceLastMeal = currentTime.timeIntervalSince(recentMeals[0].timestamp) / 3600
                if timeSinceLastMeal < 1 {
                    self.mealWindow = "postMeal1h"
                } else if timeSinceLastMeal < 3 {
                    self.mealWindow = "postMeal3h"
                } else {
                    self.mealWindow = "postMeal3h+"
                }
            }

            // Round sleep debt for cache efficiency (smaller increments for higher sensitivity)
            let debtHours = sleepDebt / 3600
            if debtHours > 2.0 {
                // Higher granularity for significant sleep debt (0.25h increments)
                self.sleepDebt = String(format: "%.2f", (debtHours * 4).rounded() / 4)
            } else {
                // Standard granularity for normal sleep debt (0.5h increments)
                self.sleepDebt = String(format: "%.1f", (debtHours * 2).rounded() / 2)
            }

            // Categorize activity level
            if activityLevel < 3 {
                self.activityLevel = "low"
            } else if activityLevel < 7 {
                self.activityLevel = "moderate"
            } else {
                self.activityLevel = "high"
            }
        }
    }

    // MARK: - Cache Storage

    private var cache: [String: CacheEntry] = [:]
    private let cacheQueue = DispatchQueue(label: "mitochondrial.energy.cache", qos: .userInitiated)
    private let performanceMonitor = CachePerformanceMonitor()
    private var lastCleanup = Date()

    // MARK: - Singleton

    static let shared = MitochondrialEnergyCache()
    private init() {
        AppLogger.info("[CACHE] 🚀 MitochondrialEnergyCache initialized", category: .mitochondrial)
        schedulePeriodicCleanup()
    }

    // MARK: - Public Interface

    /// Get cached result if available and valid
    func getCachedResult(for time: Date, mealData: [EnhancedMealEntry], sleepDebt: TimeInterval, activityLevel: Double, focusSession: Bool) -> CellularEnergyResult? {
        let context = CacheContext(
            currentTime: time,
            mealData: mealData,
            sleepDebt: sleepDebt,
            activityLevel: activityLevel,
            focusSession: focusSession
        )

        return cacheQueue.sync {
            guard let entry = cache[context.cacheKey] else {
                performanceMonitor.recordCacheMiss(context: context.cacheKey)
                AppLogger.debug("[CACHE] 🔍 Cache miss for key: \(context.cacheKey)", category: .mitochondrial)
                return nil
            }

            if entry.isValid {
                // Update hit count
                cache[context.cacheKey] = CacheEntry(
                    result: entry.result,
                    timestamp: entry.timestamp,
                    context: context,
                    calculationTimeMs: entry.calculationTimeMs,
                    hitCount: entry.hitCount + 1
                )

                performanceMonitor.recordCacheHit(context: context.cacheKey, age: entry.ageMinutes)
                AppLogger.debug("[CACHE] ✅ Cache hit for key: \(context.cacheKey), age: \(String(format: "%.1f", entry.ageMinutes))min", category: .mitochondrial)
                return entry.result
            } else {
                // Remove expired entry
                cache.removeValue(forKey: context.cacheKey)
                performanceMonitor.recordCacheExpiry(context: context.cacheKey)
                AppLogger.debug("[CACHE] ⏰ Cache expired for key: \(context.cacheKey)", category: .mitochondrial)
                return nil
            }
        }
    }

    /// Store calculation result in cache
    func storeCachedResult(_ result: CellularEnergyResult, for time: Date, mealData: [EnhancedMealEntry], sleepDebt: TimeInterval, activityLevel: Double, focusSession: Bool, calculationTimeMs: Double) {
        let context = CacheContext(
            currentTime: time,
            mealData: mealData,
            sleepDebt: sleepDebt,
            activityLevel: activityLevel,
            focusSession: focusSession
        )

        cacheQueue.async { [weak self] in
            guard let self = self else { return }

            let entry = CacheEntry(
                result: result,
                timestamp: time,
                context: context,
                calculationTimeMs: calculationTimeMs,
                hitCount: 0
            )

            self.cache[context.cacheKey] = entry
            self.performanceMonitor.recordCacheStore(context: context.cacheKey, calculationTime: calculationTimeMs)

            AppLogger.debug("[CACHE] 💾 Stored result for key: \(context.cacheKey), calc time: \(String(format: "%.1f", calculationTimeMs))ms", category: .mitochondrial)

            // Cleanup if cache is getting large
            self.cleanupIfNeeded()
        }
    }

    /// Invalidate cache when significant context changes occur
    func invalidateCache(reason: String) {
        cacheQueue.async { [weak self] in
            guard let self = self else { return }

            let invalidatedCount = self.cache.count
            self.cache.removeAll()
            self.performanceMonitor.recordCacheInvalidation(reason: reason, entriesRemoved: invalidatedCount)

            AppLogger.info("[CACHE] 🗑️ Cache invalidated: \(reason), removed \(invalidatedCount) entries", category: .mitochondrial)
        }
    }

    /// Get cache performance metrics
    func getPerformanceMetrics() -> CachePerformanceMetrics {
        return performanceMonitor.getCurrentMetrics()
    }

    // MARK: - Private Methods

    private func cleanupIfNeeded() {
        let now = Date()
        if now.timeIntervalSince(lastCleanup) > CacheConstants.cleanupIntervalMinutes * 60 {
            performCleanup()
        } else if cache.count > CacheConstants.maxCacheSize {
            performCleanup(force: true)
        }
    }

    private func performCleanup(force: Bool = false) {
        let initialCount = cache.count

        // Remove expired entries
        cache = cache.filter { _, entry in entry.isValid }

        // If still over limit, remove least recently used
        if cache.count > CacheConstants.maxCacheSize {
            let sortedEntries = cache.sorted { $0.value.timestamp < $1.value.timestamp }
            let toRemove = cache.count - CacheConstants.maxCacheSize

            for i in 0..<toRemove {
                cache.removeValue(forKey: sortedEntries[i].key)
            }
        }

        lastCleanup = Date()
        let removedCount = initialCount - cache.count

        if removedCount > 0 {
            performanceMonitor.recordCacheCleanup(entriesRemoved: removedCount)
            AppLogger.debug("[CACHE] 🧹 Cleanup completed: removed \(removedCount) entries, \(cache.count) remaining", category: .mitochondrial)
        }
    }

    private func schedulePeriodicCleanup() {
        Timer.scheduledTimer(withTimeInterval: CacheConstants.cleanupIntervalMinutes * 60, repeats: true) { [weak self] _ in
            self?.performCleanup()
        }
    }
}

// MARK: - Performance Monitor

private class CachePerformanceMonitor {
    private var hitCount = 0
    private var missCount = 0
    private var storeCount = 0
    private var expiryCount = 0
    private var invalidationCount = 0
    private var cleanupCount = 0
    private var totalCalculationTimeMs: Double = 0
    private var hitAgeSum: Double = 0
    private var hitCountSum = 0

    private let monitorQueue = DispatchQueue(label: "cache.performance.monitor", qos: .utility)

    func recordCacheHit(context: String, age: Double) {
        monitorQueue.async {
            self.hitCount += 1
            self.hitAgeSum += age
            self.hitCountSum += 1
        }
    }

    func recordCacheMiss(context: String) {
        monitorQueue.async {
            self.missCount += 1
        }
    }

    func recordCacheStore(context: String, calculationTime: Double) {
        monitorQueue.async {
            self.storeCount += 1
            self.totalCalculationTimeMs += calculationTime
        }
    }

    func recordCacheExpiry(context: String) {
        monitorQueue.async {
            self.expiryCount += 1
        }
    }

    func recordCacheInvalidation(reason: String, entriesRemoved: Int) {
        monitorQueue.async {
            self.invalidationCount += 1
        }
    }

    func recordCacheCleanup(entriesRemoved: Int) {
        monitorQueue.async {
            self.cleanupCount += 1
        }
    }

    func getCurrentMetrics() -> CachePerformanceMetrics {
        return monitorQueue.sync {
            let totalRequests = hitCount + missCount
            let hitRate = totalRequests > 0 ? Double(hitCount) / Double(totalRequests) : 0
            let averageHitAge = hitCountSum > 0 ? hitAgeSum / Double(hitCountSum) : 0
            let averageCalculationTime = storeCount > 0 ? totalCalculationTimeMs / Double(storeCount) : 0

            return CachePerformanceMetrics(
                hitRate: hitRate,
                hitCount: hitCount,
                missCount: missCount,
                storeCount: storeCount,
                expiryCount: expiryCount,
                invalidationCount: invalidationCount,
                cleanupCount: cleanupCount,
                averageHitAgeMinutes: averageHitAge,
                averageCalculationTimeMs: averageCalculationTime
            )
        }
    }
}

// MARK: - Performance Metrics

struct CachePerformanceMetrics {
    let hitRate: Double
    let hitCount: Int
    let missCount: Int
    let storeCount: Int
    let expiryCount: Int
    let invalidationCount: Int
    let cleanupCount: Int
    let averageHitAgeMinutes: Double
    let averageCalculationTimeMs: Double

    var performanceScore: Double {
        // Calculate overall performance score (0-100)
        let hitRateScore = hitRate * 50 // Up to 50 points for hit rate
        let efficiencyScore = averageCalculationTimeMs < 100 ? 25 : max(0, 25 - (averageCalculationTimeMs - 100) / 10)
        let stabilityScore = invalidationCount < 10 ? 25 : max(0, 25 - Double(invalidationCount))

        return hitRateScore + efficiencyScore + stabilityScore
    }

    var formattedSummary: String {
        return """
        Cache Performance:
        • Hit Rate: \(String(format: "%.1f", hitRate * 100))%
        • Total Requests: \(hitCount + missCount)
        • Average Hit Age: \(String(format: "%.1f", averageHitAgeMinutes))min
        • Average Calc Time: \(String(format: "%.1f", averageCalculationTimeMs))ms
        • Performance Score: \(String(format: "%.1f", performanceScore))/100
        """
    }
}