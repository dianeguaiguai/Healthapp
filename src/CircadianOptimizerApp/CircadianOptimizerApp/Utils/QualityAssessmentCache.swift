import Foundation

// MARK: - Quality Assessment Cache
/// High-performance caching system for quality assessments to avoid expensive recalculations
class QualityAssessmentCache {
    static let shared = QualityAssessmentCache()
    
    // MARK: - Cache Configuration
    
    private let maxCacheSize = 100 // Maximum number of cached assessments
    private let cacheExpiryInterval: TimeInterval = 300 // 5 minutes
    private let cleanupInterval: TimeInterval = 600 // 10 minutes
    
    // MARK: - Cache Storage
    
    private var cache: [String: CachedAssessment] = [:]
    private let cacheQueue = DispatchQueue(label: "quality.assessment.cache", attributes: .concurrent)
    private var lastCleanup = Date()
    
    // MARK: - Cache Statistics
    
    private var hitCount = 0
    private var missCount = 0
    private var evictionCount = 0
    
    private init() {
        // Start periodic cleanup
        startPeriodicCleanup()
    }
    
    // MARK: - Public Interface
    
    /// Get cached assessment or nil if not found/expired
    func getCachedAssessment(for blocks: [FocusBlock]) -> QualityAssessment? {
        let cacheKey = generateCacheKey(for: blocks)
        
        return cacheQueue.sync {
            guard let cached = cache[cacheKey] else {
                missCount += 1
                AppLogger.debug("Cache miss for key: \(cacheKey)", category: .goals)
                return nil
            }
            
            // Check if expired
            if Date().timeIntervalSince(cached.timestamp) > cacheExpiryInterval {
                cache.removeValue(forKey: cacheKey)
                evictionCount += 1
                missCount += 1
                AppLogger.debug("Cache expired for key: \(cacheKey)", category: .goals)
                return nil
            }
            
            hitCount += 1
            AppLogger.debug("Cache hit for key: \(cacheKey)", category: .goals)
            return cached.assessment
        }
    }
    
    /// Store assessment in cache
    func storeAssessment(_ assessment: QualityAssessment, for blocks: [FocusBlock]) {
        let cacheKey = generateCacheKey(for: blocks)
        let cached = CachedAssessment(assessment: assessment, timestamp: Date())
        
        cacheQueue.async(flags: .barrier) {
            // Check cache size and evict if necessary
            if self.cache.count >= self.maxCacheSize {
                self.evictOldestEntries()
            }
            
            self.cache[cacheKey] = cached
            AppLogger.debug("Stored assessment in cache with key: \(cacheKey)", category: .goals)
        }
    }
    
    /// Clear all cached data
    func clearCache() {
        cacheQueue.async(flags: .barrier) {
            self.cache.removeAll()
            self.hitCount = 0
            self.missCount = 0
            self.evictionCount = 0
            AppLogger.info("Quality assessment cache cleared", category: .goals)
        }
    }
    
    /// Get cache statistics for monitoring
    func getCacheStatistics() -> CacheStatistics {
        return cacheQueue.sync {
            let totalRequests = hitCount + missCount
            let hitRate = totalRequests > 0 ? Double(hitCount) / Double(totalRequests) : 0.0
            
            return CacheStatistics(
                cacheSize: cache.count,
                maxCacheSize: maxCacheSize,
                hitCount: hitCount,
                missCount: missCount,
                evictionCount: evictionCount,
                hitRate: hitRate,
                lastCleanup: lastCleanup
            )
        }
    }
    
    // MARK: - Private Methods
    
    /// Generate cache key based on focus blocks
    private func generateCacheKey(for blocks: [FocusBlock]) -> String {
        // Create a stable hash based on block IDs, statuses, and energy levels
        // NOTE: Exclude actualDuration as it changes during execution, causing unnecessary cache misses
        let blockData = blocks.map { block in
            let statusString = String(describing: block.status)
            // Use stable properties only: ID, status, energy level, and planned duration
            return "\(block.id.uuidString)-\(statusString)-\(block.reportedEnergyLevel ?? -1)-\(Int(block.duration))"
        }.joined(separator: "|")

        // Use a simple hash function for the key
        return String(blockData.hash)
    }
    
    /// Evict oldest cache entries when cache is full
    private func evictOldestEntries() {
        let entriesToEvict = maxCacheSize / 4 // Evict 25% of cache
        
        let sortedEntries = cache.sorted { $0.value.timestamp < $1.value.timestamp }
        let entriesToRemove = Array(sortedEntries.prefix(entriesToEvict))
        
        for (key, _) in entriesToRemove {
            cache.removeValue(forKey: key)
            evictionCount += 1
        }
        
        AppLogger.debug("Evicted \(entriesToEvict) cache entries", category: .goals)
    }
    
    /// Start periodic cleanup of expired entries
    private func startPeriodicCleanup() {
        DispatchQueue.global(qos: .background).async {
            while true {
                Thread.sleep(forTimeInterval: self.cleanupInterval)
                self.performPeriodicCleanup()
            }
        }
    }
    
    /// Perform periodic cleanup of expired entries
    private func performPeriodicCleanup() {
        cacheQueue.async(flags: .barrier) {
            let now = Date()
            let expiredKeys = self.cache.compactMap { (key, cached) in
                now.timeIntervalSince(cached.timestamp) > self.cacheExpiryInterval ? key : nil
            }
            
            for key in expiredKeys {
                self.cache.removeValue(forKey: key)
                self.evictionCount += 1
            }
            
            if !expiredKeys.isEmpty {
                AppLogger.debug("Periodic cleanup removed \(expiredKeys.count) expired entries", category: .goals)
            }
            
            self.lastCleanup = now
        }
    }
}

// MARK: - Supporting Types

/// Cached assessment with timestamp
private struct CachedAssessment {
    let assessment: QualityAssessment
    let timestamp: Date
}

/// Cache statistics for monitoring
struct CacheStatistics {
    let cacheSize: Int
    let maxCacheSize: Int
    let hitCount: Int
    let missCount: Int
    let evictionCount: Int
    let hitRate: Double
    let lastCleanup: Date
    
    /// Human-readable cache statistics
    var description: String {
        return """
        Cache Statistics:
        - Size: \(cacheSize)/\(maxCacheSize)
        - Hit Rate: \(String(format: "%.1f", hitRate * 100))%
        - Hits: \(hitCount), Misses: \(missCount)
        - Evictions: \(evictionCount)
        - Last Cleanup: \(DateFormatter.cacheFormatter.string(from: lastCleanup))
        """
    }
}

// MARK: - DateFormatter Extension

extension DateFormatter {
    static let cacheFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()
}
