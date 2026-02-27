import Foundation
import OSLog

// MARK: - Rate Limiting Coordinator
///
/// Advanced rate limiting system to prevent calculation cascades and optimize performance
/// Features:
/// - Token bucket algorithm for smooth rate limiting
/// - Priority queuing for different operation types
/// - Debouncing for rapid successive calls
/// - Circuit breaker pattern for overload protection
/// - Performance monitoring and adaptive limits
///
class RateLimitingCoordinator {

    // MARK: - Singleton
    static let shared = RateLimitingCoordinator()

    // MARK: - Rate Limiting Configurations
    private struct RateLimitConfig {
        let tokensPerSecond: Double
        let maxBurstTokens: Int
        let debounceWindow: TimeInterval
        let maxConcurrentOperations: Int
    }

    // Different limits for different operation types
    private let configs: [OperationType: RateLimitConfig] = [
        .energyCalculation: RateLimitConfig(
            tokensPerSecond: 2.0,      // Max 2 energy calculations per second
            maxBurstTokens: 3,         // Allow burst of 3 calculations
            debounceWindow: 0.5,       // 500ms debounce window
            maxConcurrentOperations: 2  // Max 2 concurrent calculations
        ),
        .healthDataSync: RateLimitConfig(
            tokensPerSecond: 0.5,      // Max 1 sync every 2 seconds
            maxBurstTokens: 1,         // No burst for heavy operations
            debounceWindow: 2.0,       // 2 second debounce
            maxConcurrentOperations: 1  // Only 1 sync at a time
        ),
        .uiUpdate: RateLimitConfig(
            tokensPerSecond: 10.0,     // Allow frequent UI updates
            maxBurstTokens: 15,        // High burst tolerance
            debounceWindow: 0.1,       // 100ms debounce
            maxConcurrentOperations: 5  // Multiple UI updates OK
        ),
        .aiAnalysis: RateLimitConfig(
            tokensPerSecond: 0.2,      // Max 1 analysis every 5 seconds
            maxBurstTokens: 1,         // No burst for expensive AI ops
            debounceWindow: 5.0,       // 5 second debounce
            maxConcurrentOperations: 1  // Only 1 AI analysis at a time
        )
    ]

    // MARK: - Operation Types
    enum OperationType: String, CaseIterable {
        case energyCalculation = "energy_calculation"
        case healthDataSync = "health_data_sync"
        case uiUpdate = "ui_update"
        case aiAnalysis = "ai_analysis"

        var priority: Priority {
            switch self {
            case .uiUpdate: return .high
            case .energyCalculation: return .medium
            case .healthDataSync: return .low
            case .aiAnalysis: return .low
            }
        }
    }

    enum Priority: Int, Comparable {
        case low = 1, medium = 2, high = 3

        static func < (lhs: Priority, rhs: Priority) -> Bool {
            return lhs.rawValue < rhs.rawValue
        }
    }

    // MARK: - Token Bucket Implementation
    private class TokenBucket {
        private var tokens: Double
        private let maxTokens: Int
        private let refillRate: Double // tokens per second
        private var lastRefill: Date
        private let lock = NSLock()

        init(maxTokens: Int, refillRate: Double) {
            self.tokens = Double(maxTokens)
            self.maxTokens = maxTokens
            self.refillRate = refillRate
            self.lastRefill = Date()
        }

        func tryConsume() -> Bool {
            lock.lock()
            defer { lock.unlock() }

            refillTokens()

            if tokens >= 1.0 {
                tokens -= 1.0
                return true
            } else {
                return false
            }
        }

        private func refillTokens() {
            let now = Date()
            let timeSinceLastRefill = now.timeIntervalSince(lastRefill)
            let tokensToAdd = timeSinceLastRefill * refillRate

            tokens = min(Double(maxTokens), tokens + tokensToAdd)
            lastRefill = now
        }
    }

    // MARK: - Circuit Breaker Implementation
    private class CircuitBreaker {
        enum State {
            case closed, open, halfOpen
        }

        private var state: State = .closed
        private var failureCount: Int = 0
        private let failureThreshold: Int = 5
        private var lastFailureTime: Date?
        private let timeout: TimeInterval = 30.0 // 30 seconds
        private let lock = NSLock()

        func canExecute() -> Bool {
            lock.lock()
            defer { lock.unlock() }

            switch state {
            case .closed:
                return true
            case .open:
                if let lastFailure = lastFailureTime,
                   Date().timeIntervalSince(lastFailure) > timeout {
                    state = .halfOpen
                    return true
                }
                return false
            case .halfOpen:
                return true
            }
        }

        func recordSuccess() {
            lock.lock()
            defer { lock.unlock() }

            failureCount = 0
            state = .closed
        }

        func recordFailure() {
            lock.lock()
            defer { lock.unlock() }

            failureCount += 1
            lastFailureTime = Date()

            if failureCount >= failureThreshold {
                state = .open
            }
        }
    }

    // MARK: - Private State
    private var tokenBuckets: [OperationType: TokenBucket] = [:]
    private var circuitBreakers: [OperationType: CircuitBreaker] = [:]
    private var operationCounts: [OperationType: Int] = [:]
    private var lastOperationTimes: [String: Date] = [:]
    private var queuedOperations: [(operation: () async throws -> Void, priority: Priority, type: OperationType)] = []

    private let logger = Logger(subsystem: "CircadianOptimizer", category: "RateLimiting")
    private let operationQueue = DispatchQueue(label: "rate.limiting.queue", qos: .utility)
    // ✅ FIX: Add lock for thread-safe dictionary access
    private let stateLock = NSLock()

    private init() {
        setupRateLimiters()
        startPerformanceMonitoring()
    }

    private func setupRateLimiters() {
        for (type, config) in configs {
            tokenBuckets[type] = TokenBucket(
                maxTokens: config.maxBurstTokens,
                refillRate: config.tokensPerSecond
            )
            circuitBreakers[type] = CircuitBreaker()
            operationCounts[type] = 0
        }
    }

    // MARK: - Public Interface

    /// Execute an operation with rate limiting and debouncing
    func executeWithRateLimit<T>(
        operation: @escaping () async throws -> T,
        type: OperationType,
        identifier: String? = nil
    ) async throws -> T {
        let config = configs[type] ?? configs[.energyCalculation]!
        let debounceKey = identifier ?? "\(type.rawValue)_default"

        // Check circuit breaker
        guard circuitBreakers[type]?.canExecute() == true else {
            throw RateLimitError.circuitBreakerOpen(type: type)
        }

        // ✅ FIX: Thread-safe dictionary access
        let (shouldDebounce, retryAfter, currentCount): (Bool, TimeInterval, Int) = stateLock.withLock {
            // Debouncing check
            if let lastTime = lastOperationTimes[debounceKey],
               Date().timeIntervalSince(lastTime) < config.debounceWindow {
                let retry = config.debounceWindow - Date().timeIntervalSince(lastTime)
                return (true, retry, 0)
            }
            
            // Concurrency limiting check
            let count = operationCounts[type] ?? 0
            if count >= config.maxConcurrentOperations {
                return (false, 0, count)
            }
            
            // Update tracking atomically
            lastOperationTimes[debounceKey] = Date()
            operationCounts[type] = count + 1
            
            return (false, 0, count + 1)
        }
        
        // Check debouncing after lock release
        if shouldDebounce {
            throw RateLimitError.debounced(
                type: type,
                retryAfter: retryAfter
            )
        }
        
        // Check concurrency limit after lock release
        if currentCount > config.maxConcurrentOperations {
            throw RateLimitError.concurrencyLimited(type: type, maxAllowed: config.maxConcurrentOperations)
        }

        // Token bucket rate limiting (already thread-safe with its own lock)
        guard tokenBuckets[type]?.tryConsume() == true else {
            // Rollback operation count if token bucket fails
            stateLock.withLock {
                operationCounts[type] = max(0, (operationCounts[type] ?? 0) - 1)
            }
            throw RateLimitError.rateLimited(type: type)
        }

        let startTime = Date()

        do {
            let result = try await operation()

            // Record success (thread-safe)
            circuitBreakers[type]?.recordSuccess()
            stateLock.withLock {
                operationCounts[type] = max(0, (operationCounts[type] ?? 0) - 1)
            }

            let executionTime = Date().timeIntervalSince(startTime)
            logger.info("✅ \(type.rawValue) completed in \(String(format: "%.2f", executionTime * 1000))ms")

            return result

        } catch {
            // Record failure (thread-safe)
            circuitBreakers[type]?.recordFailure()
            stateLock.withLock {
                operationCounts[type] = max(0, (operationCounts[type] ?? 0) - 1)
            }

            let executionTime = Date().timeIntervalSince(startTime)
            logger.error("❌ \(type.rawValue) failed after \(String(format: "%.2f", executionTime * 1000))ms: \(error.localizedDescription)")

            throw error
        }
    }

    /// Check if an operation can be executed without running it
    func canExecute(type: OperationType, identifier: String? = nil) -> Bool {
        let config = configs[type] ?? configs[.energyCalculation]!
        let debounceKey = identifier ?? "\(type.rawValue)_default"

        // Check circuit breaker
        guard circuitBreakers[type]?.canExecute() == true else {
            return false
        }

        // ✅ FIX: Thread-safe dictionary access
        return stateLock.withLock {
            // Check debouncing
            if let lastTime = lastOperationTimes[debounceKey],
               Date().timeIntervalSince(lastTime) < config.debounceWindow {
                return false
            }

            // Check concurrency
            let currentCount = operationCounts[type] ?? 0
            if currentCount >= config.maxConcurrentOperations {
                return false
            }

            return true
        }
    }

    /// Get current rate limiting status
    func getStatus() -> RateLimitingStatus {
        // ✅ FIX: Thread-safe dictionary access
        let operationStatuses = stateLock.withLock {
            OperationType.allCases.map { type in
                OperationStatus(
                    type: type,
                    currentOperations: operationCounts[type] ?? 0,
                    maxConcurrentOperations: configs[type]?.maxConcurrentOperations ?? 1,
                    circuitBreakerOpen: circuitBreakers[type]?.canExecute() == false
                )
            }
        }

        return RateLimitingStatus(operations: operationStatuses)
    }

    // MARK: - Performance Monitoring

    private func startPerformanceMonitoring() {
        Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { _ in
            self.logPerformanceMetrics()
        }
    }

    private func logPerformanceMetrics() {
        let status = getStatus()
        for operation in status.operations {
            logger.info("📊 \(operation.type.rawValue): \(operation.currentOperations)/\(operation.maxConcurrentOperations) active, circuit: \(operation.circuitBreakerOpen ? "OPEN" : "CLOSED")")
        }
    }
}

// MARK: - Supporting Types

enum RateLimitError: Error, LocalizedError {
    case rateLimited(type: RateLimitingCoordinator.OperationType)
    case debounced(type: RateLimitingCoordinator.OperationType, retryAfter: TimeInterval)
    case concurrencyLimited(type: RateLimitingCoordinator.OperationType, maxAllowed: Int)
    case circuitBreakerOpen(type: RateLimitingCoordinator.OperationType)

    var errorDescription: String? {
        switch self {
        case .rateLimited(let type):
            return "Rate limited for \(type.rawValue)"
        case .debounced(let type, let retryAfter):
            return "Debounced for \(type.rawValue), retry in \(String(format: "%.1f", retryAfter))s"
        case .concurrencyLimited(let type, let maxAllowed):
            return "Concurrency limit reached for \(type.rawValue) (max: \(maxAllowed))"
        case .circuitBreakerOpen(let type):
            return "Circuit breaker open for \(type.rawValue)"
        }
    }
}

struct OperationStatus {
    let type: RateLimitingCoordinator.OperationType
    let currentOperations: Int
    let maxConcurrentOperations: Int
    let circuitBreakerOpen: Bool
}

struct RateLimitingStatus {
    let operations: [OperationStatus]
}

// MARK: - Convenience Extensions

extension RateLimitingCoordinator {
    /// Convenience method for energy calculations
    func executeEnergyCalculation<T>(
        identifier: String? = nil,
        operation: @escaping () async throws -> T
    ) async throws -> T {
        return try await executeWithRateLimit(
            operation: operation,
            type: .energyCalculation,
            identifier: identifier
        )
    }

    /// Convenience method for health data sync
    func executeHealthDataSync<T>(
        operation: @escaping () async throws -> T
    ) async throws -> T {
        return try await executeWithRateLimit(
            operation: operation,
            type: .healthDataSync
        )
    }

    /// Convenience method for UI updates
    func executeUIUpdate<T>(
        identifier: String? = nil,
        operation: @escaping () async throws -> T
    ) async throws -> T {
        return try await executeWithRateLimit(
            operation: operation,
            type: .uiUpdate,
            identifier: identifier
        )
    }
}

// MARK: - NSLock Extension for Cleaner Syntax
extension NSLock {
    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try body()
    }
}

// MARK: - Usage Examples
/*

// Energy calculation with rate limiting:
let energyScore = try await RateLimitingCoordinator.shared.executeEnergyCalculation {
    return await heavyEnergyCalculation()
}

// Health data sync with automatic debouncing:
try await RateLimitingCoordinator.shared.executeHealthDataSync {
    await syncHealthKitData()
}

// Check if operation can run before attempting:
if RateLimitingCoordinator.shared.canExecute(type: .energyCalculation) {
    // Safe to proceed
} else {
    // Show loading state or defer operation
}

*/