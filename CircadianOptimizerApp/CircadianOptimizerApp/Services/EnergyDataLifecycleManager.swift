import Foundation
import Combine

// MARK: - Energy Data Lifecycle Manager

/// Comprehensive memory management system for mitochondrial energy calculations
/// Handles data retention, cleanup, memory pressure, and lifecycle optimization
class EnergyDataLifecycleManager: ObservableObject {

    // MARK: - Lifecycle Configuration

    private struct LifecycleConstants {
        static let maxDataRetentionDays = 30
        static let memoryPressureThresholdMB = 50
        static let backgroundCleanupIntervalMinutes = 60
        static let memoryMonitoringIntervalSeconds = 30
        static let maxConcurrentCalculations = 3
        static let dataCompressionThresholdDays = 7
    }

    // MARK: - Data Categories

    enum DataCategory: String, CaseIterable {
        case metabolicData = "metabolic"
        case circadianData = "circadian"
        case neuralData = "neural"
        case crossTalkResults = "crossTalk"
        case calculationCache = "cache"
        case performanceMetrics = "performance"

        var retentionDays: Int {
            switch self {
            case .metabolicData: return 14
            case .circadianData: return 21
            case .neuralData: return 7
            case .crossTalkResults: return 10
            case .calculationCache: return 1
            case .performanceMetrics: return 30
            }
        }

        var compressionEligible: Bool {
            switch self {
            case .metabolicData, .circadianData: return true
            case .neuralData, .crossTalkResults, .calculationCache, .performanceMetrics: return false
            }
        }
    }

    // MARK: - Memory Management

    struct MemoryStats {
        let usedMemoryMB: Double
        let availableMemoryMB: Double
        let pressureLevel: MemoryPressureLevel
        let timestamp: Date

        enum MemoryPressureLevel {
            case normal
            case moderate
            case high
            case critical

            var shouldTriggerCleanup: Bool {
                return self != .normal
            }

            var cleanupAgressiveness: Double {
                switch self {
                case .normal: return 0.0
                case .moderate: return 0.3
                case .high: return 0.6
                case .critical: return 0.9
                }
            }
        }
    }

    // MARK: - Data Container

    struct ManagedDataContainer {
        let category: DataCategory
        let data: Any
        let timestamp: Date
        let size: Int
        let priority: DataPriority
        let lastAccessed: Date
        let accessCount: Int

        public enum DataPriority: Int, Comparable {
            case low = 0
            case normal = 1
            case high = 2
            case critical = 3

            static func < (lhs: DataPriority, rhs: DataPriority) -> Bool {
                return lhs.rawValue < rhs.rawValue
            }
        }

        var ageInDays: Double {
            return Date().timeIntervalSince(timestamp) / (24 * 3600)
        }

        var shouldRetain: Bool {
            return ageInDays < Double(category.retentionDays) && priority != .low
        }

        var compressionEligible: Bool {
            return category.compressionEligible && ageInDays > Double(LifecycleConstants.dataCompressionThresholdDays)
        }
    }

    // MARK: - Properties

    @Published private(set) var memoryUsageMB: Double = 0
    @Published private(set) var dataContainerCount: Int = 0
    @Published private(set) var currentPressureLevel: MemoryStats.MemoryPressureLevel = .normal

    private var dataContainers: [String: ManagedDataContainer] = [:]
    private let lifecycleQueue = DispatchQueue(label: "energy.data.lifecycle", qos: .utility)
    private var memoryMonitorTimer: Timer?
    private var cleanupTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private let memoryMonitor = MemoryMonitor()

    // MARK: - Singleton

    static let shared = EnergyDataLifecycleManager()

    private init() {
        AppLogger.info("[LIFECYCLE] 🚀 EnergyDataLifecycleManager initialized", category: .mitochondrial)
        startMonitoring()
        scheduleBackgroundCleanup()
    }

    // MARK: - Public Interface

    /// Store data with automatic lifecycle management
    func storeData<T>(_ data: T, category: DataCategory, identifier: String, priority: ManagedDataContainer.DataPriority = .normal) {
        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }

            let container = ManagedDataContainer(
                category: category,
                data: data,
                timestamp: Date(),
                size: self.estimateDataSize(data),
                priority: priority,
                lastAccessed: Date(),
                accessCount: 0
            )

            self.dataContainers[identifier] = container
            self.updateMemoryStats()

            AppLogger.debug("[LIFECYCLE] 💾 Stored \(category.rawValue) data: \(identifier), size: \(container.size) bytes", category: .mitochondrial)

            // Check if we need immediate cleanup
            if self.currentPressureLevel.shouldTriggerCleanup {
                self.performMemoryPressureCleanup()
            }
        }
    }

    /// Retrieve data with access tracking
    func retrieveData<T>(identifier: String, type: T.Type) -> T? {
        return lifecycleQueue.sync { [weak self] in
            guard let self = self,
                  let container = self.dataContainers[identifier] else {
                return nil
            }

            // Update access tracking
            let updatedContainer = ManagedDataContainer(
                category: container.category,
                data: container.data,
                timestamp: container.timestamp,
                size: container.size,
                priority: container.priority,
                lastAccessed: Date(),
                accessCount: container.accessCount + 1
            )

            self.dataContainers[identifier] = updatedContainer
            AppLogger.debug("[LIFECYCLE] 🔄 Retrieved data: \(identifier), access count: \(updatedContainer.accessCount)", category: .mitochondrial)

            return container.data as? T
        }
    }

    /// Remove specific data
    func removeData(identifier: String) {
        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }

            if let container = self.dataContainers.removeValue(forKey: identifier) {
                AppLogger.debug("[LIFECYCLE] 🗑️ Removed data: \(identifier), category: \(container.category.rawValue)", category: .mitochondrial)
                self.updateMemoryStats()
            }
        }
    }

    /// Force cleanup for specific category
    func cleanupCategory(_ category: DataCategory) {
        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }

            let initialCount = self.dataContainers.count
            self.dataContainers = self.dataContainers.filter { _, container in
                return container.category != category
            }

            let removedCount = initialCount - self.dataContainers.count
            if removedCount > 0 {
                AppLogger.info("[LIFECYCLE] 🧹 Cleaned up category \(category.rawValue): removed \(removedCount) items", category: .mitochondrial)
                self.updateMemoryStats()
            }
        }
    }

    /// Get lifecycle statistics
    func getLifecycleStats() -> LifecycleStats {
        return lifecycleQueue.sync {
            var categoryStats: [DataCategory: CategoryStats] = [:]

            for category in DataCategory.allCases {
                let containers = dataContainers.values.filter { $0.category == category }
                let totalSize = containers.reduce(0) { $0 + $1.size }
                let averageAge = containers.isEmpty ? 0 : containers.reduce(0.0) { $0 + $1.ageInDays } / Double(containers.count)

                categoryStats[category] = CategoryStats(
                    count: containers.count,
                    totalSizeBytes: totalSize,
                    averageAgedays: averageAge
                )
            }

            return LifecycleStats(
                totalContainers: dataContainers.count,
                totalMemoryUsageMB: memoryUsageMB,
                categoryStats: categoryStats,
                pressureLevel: currentPressureLevel
            )
        }
    }

    // MARK: - Private Methods

    private func startMonitoring() {
        memoryMonitorTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(LifecycleConstants.memoryMonitoringIntervalSeconds), repeats: true) { [weak self] _ in
            self?.updateMemoryStats()
        }
    }

    private func scheduleBackgroundCleanup() {
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(LifecycleConstants.backgroundCleanupIntervalMinutes * 60), repeats: true) { [weak self] _ in
            self?.performRoutineCleanup()
        }
    }

    private func updateMemoryStats() {
        // Get container count on the lifecycle queue to avoid data race
        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }

            let containerCount = self.dataContainers.count
            let memoryStats = self.memoryMonitor.getCurrentMemoryStats()
            
            // Update UI-visible properties on main thread
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                
            self.memoryUsageMB = memoryStats.usedMemoryMB
                self.dataContainerCount = containerCount
            self.currentPressureLevel = memoryStats.pressureLevel
            }

            // Trigger cleanup if needed (already on lifecycleQueue)
            if memoryStats.pressureLevel.shouldTriggerCleanup {
                    self.performMemoryPressureCleanup()
            }
        }
    }

    private func performRoutineCleanup() {
        lifecycleQueue.async { [weak self] in
            guard let self = self else { return }

            let initialCount = self.dataContainers.count

            // Remove expired data
            self.dataContainers = self.dataContainers.filter { _, container in
                return container.shouldRetain
            }

            // Compress eligible data
            for (identifier, container) in self.dataContainers {
                if container.compressionEligible {
                    // In a real implementation, this would compress the data
                    AppLogger.debug("[LIFECYCLE] 🗜️ Compressing data: \(identifier)", category: .mitochondrial)
                }
            }

            let removedCount = initialCount - self.dataContainers.count
            if removedCount > 0 {
                AppLogger.info("[LIFECYCLE] 🧹 Routine cleanup: removed \(removedCount) expired items", category: .mitochondrial)
                self.updateMemoryStats()
            }
        }
    }

    private func performMemoryPressureCleanup() {
        let aggressiveness = currentPressureLevel.cleanupAgressiveness

        // Sort containers by cleanup priority (low priority + old + rarely accessed first)
        let sortedContainers = dataContainers.sorted { container1, container2 in
            let score1 = calculateCleanupScore(container1.value)
            let score2 = calculateCleanupScore(container2.value)
            return score1 < score2
        }

        let itemsToRemove = Int(Double(sortedContainers.count) * aggressiveness)
        var removedCount = 0

        for i in 0..<min(itemsToRemove, sortedContainers.count) {
            let identifier = sortedContainers[i].key
            if dataContainers[identifier]?.priority != .critical {
                dataContainers.removeValue(forKey: identifier)
                removedCount += 1
            }
        }

        if removedCount > 0 {
            AppLogger.warning("[LIFECYCLE] ⚠️ Memory pressure cleanup: removed \(removedCount) items (aggressiveness: \(String(format: "%.1f", aggressiveness * 100))%)", category: .mitochondrial)
            updateMemoryStats()
        }
    }

    private func calculateCleanupScore(_ container: ManagedDataContainer) -> Double {
        // Lower score = higher cleanup priority
        let priorityScore = Double(container.priority.rawValue) * 10
        let ageScore = min(container.ageInDays, 30) // Cap age contribution
        let accessScore = min(Double(container.accessCount), 100) // Cap access contribution

        return priorityScore + ageScore + accessScore
    }

    private func estimateDataSize<T>(_ data: T) -> Int {
        // Rough estimation - in production you might want more accurate sizing
        return MemoryLayout.size(ofValue: data) * 10 // Multiply by factor for overhead
    }
}

// MARK: - Memory Monitor

private class MemoryMonitor {
    func getCurrentMemoryStats() -> EnergyDataLifecycleManager.MemoryStats {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4

        let result: kern_return_t = withUnsafeMutablePointer(to: &info) { infoPtr in
            withUnsafeMutablePointer(to: &count) { countPtr in
                countPtr.withMemoryRebound(to: mach_msg_type_number_t.self, capacity: 1) { countRebound in
                    let infoRawPtr = UnsafeMutableRawPointer(infoPtr)
                    let infoIntPtr = infoRawPtr.assumingMemoryBound(to: integer_t.self)
                    return task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), infoIntPtr, countRebound)
                }
            }
        }

        let usedMB: Double
        let pressureLevel: EnergyDataLifecycleManager.MemoryStats.MemoryPressureLevel

        if result == KERN_SUCCESS {
            usedMB = Double(info.resident_size) / (1024 * 1024)

            // Determine pressure level based on usage
            if usedMB > 200 {
                pressureLevel = .critical
            } else if usedMB > 150 {
                pressureLevel = .high
            } else if usedMB > 100 {
                pressureLevel = .moderate
            } else {
                pressureLevel = .normal
            }
        } else {
            usedMB = 0
            pressureLevel = .normal
        }

        return EnergyDataLifecycleManager.MemoryStats(
            usedMemoryMB: usedMB,
            availableMemoryMB: max(0, 512 - usedMB), // Assume 512MB available
            pressureLevel: pressureLevel,
            timestamp: Date()
        )
    }
}

// MARK: - Supporting Types

struct LifecycleStats {
    let totalContainers: Int
    let totalMemoryUsageMB: Double
    let categoryStats: [EnergyDataLifecycleManager.DataCategory: CategoryStats]
    let pressureLevel: EnergyDataLifecycleManager.MemoryStats.MemoryPressureLevel

    var formattedSummary: String {
        let categoryList = categoryStats.map { category, stats in
            "\(category.rawValue): \(stats.count) items, \(String(format: "%.1f", Double(stats.totalSizeBytes)/1024))KB"
        }.joined(separator: "\n  ")

        return """
        Data Lifecycle Summary:
        • Total Containers: \(totalContainers)
        • Memory Usage: \(String(format: "%.1f", totalMemoryUsageMB))MB
        • Pressure Level: \(pressureLevel)
        • Categories:
          \(categoryList)
        """
    }
}

struct CategoryStats {
    let count: Int
    let totalSizeBytes: Int
    let averageAgedays: Double
}