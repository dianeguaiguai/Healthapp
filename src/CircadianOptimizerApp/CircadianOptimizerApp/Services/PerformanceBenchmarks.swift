import Foundation
import Combine

// MARK: - Performance Benchmarks

/// Comprehensive performance validation framework for Scientific energy system
/// Provides benchmarking, regression testing, and performance monitoring
class PerformanceBenchmarks: ObservableObject {

    // MARK: - Benchmark Configuration

    private struct BenchmarkConstants {
        static let targetCalculationTimeMs: Double = 50
        static let maxAcceptableCalculationTimeMs: Double = 200
        static let minAcceptableCacheHitRate: Double = 0.6
        static let targetMemoryUsageMB: Double = 30
        static let maxAcceptableMemoryUsageMB: Double = 100
        static let benchmarkIterations = 100
        static let regressionTestSampleSize = 50
    }

    // MARK: - Benchmark Types

    enum BenchmarkType: String, CaseIterable {
        case calculationSpeed = "calculation_speed"
        case memoryUsage = "memory_usage"
        case cacheEfficiency = "cache_efficiency"
        case endToEndLatency = "end_to_end_latency"
        case dataLifecycle = "data_lifecycle"
        case crossTalkPerformance = "cross_talk_performance"
        case concurrentAccess = "concurrent_access"

        var targetValue: Double {
            switch self {
            case .calculationSpeed: return BenchmarkConstants.targetCalculationTimeMs
            case .memoryUsage: return BenchmarkConstants.targetMemoryUsageMB
            case .cacheEfficiency: return BenchmarkConstants.minAcceptableCacheHitRate
            case .endToEndLatency: return BenchmarkConstants.targetCalculationTimeMs * 1.5
            case .dataLifecycle: return 10.0 // seconds for lifecycle operations
            case .crossTalkPerformance: return BenchmarkConstants.targetCalculationTimeMs * 2
            case .concurrentAccess: return BenchmarkConstants.targetCalculationTimeMs * 3
            }
        }

        var maxAcceptableValue: Double {
            switch self {
            case .calculationSpeed: return BenchmarkConstants.maxAcceptableCalculationTimeMs
            case .memoryUsage: return BenchmarkConstants.maxAcceptableMemoryUsageMB
            case .cacheEfficiency: return BenchmarkConstants.minAcceptableCacheHitRate
            case .endToEndLatency: return BenchmarkConstants.maxAcceptableCalculationTimeMs * 1.5
            case .dataLifecycle: return 30.0
            case .crossTalkPerformance: return BenchmarkConstants.maxAcceptableCalculationTimeMs * 2
            case .concurrentAccess: return BenchmarkConstants.maxAcceptableCalculationTimeMs * 5
            }
        }
    }

    // MARK: - Benchmark Result

    struct BenchmarkResult {
        let type: BenchmarkType
        let measuredValue: Double
        let targetValue: Double
        let maxAcceptableValue: Double
        let timestamp: Date
        let iterations: Int
        let metadata: [String: Any]

        var performanceRatio: Double {
            return measuredValue / targetValue
        }

        var status: BenchmarkStatus {
            if measuredValue <= targetValue * 1.1 {
                return .excellent
            } else if measuredValue <= maxAcceptableValue {
                return .acceptable
            } else if measuredValue <= maxAcceptableValue * 1.5 {
                return .poor
            } else {
                return .critical
            }
        }

        enum BenchmarkStatus: String {
            case excellent = "excellent"
            case acceptable = "acceptable"
            case poor = "poor"
            case critical = "critical"

            var emoji: String {
                switch self {
                case .excellent: return "🟢"
                case .acceptable: return "🟡"
                case .poor: return "🟠"
                case .critical: return "🔴"
                }
            }
        }
    }

    // MARK: - Benchmark Suite

    struct BenchmarkSuite {
        let name: String
        let results: [BenchmarkResult]
        let timestamp: Date
        let totalDuration: TimeInterval
        let overallScore: Double

        var passedBenchmarks: Int {
            return results.filter { $0.status == .excellent || $0.status == .acceptable }.count
        }

        var criticalBenchmarks: [BenchmarkResult] {
            return results.filter { $0.status == .critical }
        }

        var formattedReport: String {
            let header = """
            📊 Performance Benchmark Report: \(name)
            ⏱️ Duration: \(String(format: "%.2f", totalDuration))s
            📈 Overall Score: \(String(format: "%.1f", overallScore))/100
            ✅ Passed: \(passedBenchmarks)/\(results.count)
            """

            let benchmarkDetails = results.map { result in
                "\(result.status.emoji) \(result.type.rawValue): \(String(format: "%.2f", result.measuredValue)) (target: \(String(format: "%.2f", result.targetValue)))"
            }.joined(separator: "\n")

            return header + "\n\n" + benchmarkDetails
        }
    }

    // MARK: - Properties

    @Published private(set) var lastBenchmarkSuite: BenchmarkSuite?
    @Published private(set) var isRunningBenchmarks = false

    private let benchmarkQueue = DispatchQueue(label: "performance.benchmarks", qos: .userInitiated)
    private var benchmarkHistory: [BenchmarkSuite] = []

    // MARK: - Singleton

    static let shared = PerformanceBenchmarks()

    private init() {
        AppLogger.info("[BENCHMARKS] 🚀 PerformanceBenchmarks initialized", category: .mitochondrial)
    }

    // MARK: - Public Interface

    /// Run comprehensive benchmark suite
    func runBenchmarkSuite(name: String = "Full Performance Suite") async -> BenchmarkSuite {
        await MainActor.run {
            isRunningBenchmarks = true
        }

        let startTime = Date()
        var results: [BenchmarkResult] = []

        AppLogger.info("[BENCHMARKS] 🏁 Starting benchmark suite: \(name)", category: .mitochondrial)

        // Run all benchmark types
        for benchmarkType in BenchmarkType.allCases {
            do {
                let result = try await runBenchmark(type: benchmarkType)
                results.append(result)
                AppLogger.debug("[BENCHMARKS] ✅ Completed \(benchmarkType.rawValue): \(result.status.emoji) \(String(format: "%.2f", result.measuredValue))", category: .mitochondrial)
            } catch {
                AppLogger.error("[BENCHMARKS] ❌ Failed benchmark \(benchmarkType.rawValue): \(error)", category: .mitochondrial)
                // Add failed result
                results.append(BenchmarkResult(
                    type: benchmarkType,
                    measuredValue: Double.infinity,
                    targetValue: benchmarkType.targetValue,
                    maxAcceptableValue: benchmarkType.maxAcceptableValue,
                    timestamp: Date(),
                    iterations: 0,
                    metadata: ["error": error.localizedDescription]
                ))
            }
        }

        let totalDuration = Date().timeIntervalSince(startTime)
        let overallScore = calculateOverallScore(results: results)

        let suite = BenchmarkSuite(
            name: name,
            results: results,
            timestamp: Date(),
            totalDuration: totalDuration,
            overallScore: overallScore
        )

        await MainActor.run {
            self.lastBenchmarkSuite = suite
            self.isRunningBenchmarks = false
        }

        benchmarkHistory.append(suite)
        AppLogger.success("[BENCHMARKS] 🏆 Benchmark suite completed: \(suite.formattedReport)", category: .mitochondrial)

        return suite
    }

    /// Run specific benchmark
    func runBenchmark(type: BenchmarkType) async throws -> BenchmarkResult {
        let startTime = Date()
        let iterations = type == .concurrentAccess ? 10 : BenchmarkConstants.benchmarkIterations

        let measuredValue: Double

        switch type {
        case .calculationSpeed:
            measuredValue = try await benchmarkCalculationSpeed(iterations: iterations)
        case .memoryUsage:
            measuredValue = try await benchmarkMemoryUsage()
        case .cacheEfficiency:
            measuredValue = try await benchmarkCacheEfficiency(iterations: iterations)
        case .endToEndLatency:
            measuredValue = try await benchmarkEndToEndLatency(iterations: iterations)
        case .dataLifecycle:
            measuredValue = try await benchmarkDataLifecycle()
        case .crossTalkPerformance:
            measuredValue = try await benchmarkCrossTalkPerformance(iterations: iterations)
        case .concurrentAccess:
            measuredValue = try await benchmarkConcurrentAccess(iterations: iterations)
        }

        return BenchmarkResult(
            type: type,
            measuredValue: measuredValue,
            targetValue: type.targetValue,
            maxAcceptableValue: type.maxAcceptableValue,
            timestamp: Date(),
            iterations: iterations,
            metadata: ["duration": Date().timeIntervalSince(startTime)]
        )
    }

    /// Get benchmark history
    func getBenchmarkHistory() -> [BenchmarkSuite] {
        return benchmarkHistory
    }

    /// Validate regression against baseline
    func validateRegression(baseline: BenchmarkSuite, current: BenchmarkSuite) -> RegressionReport {
        var regressions: [BenchmarkRegression] = []

        for baselineResult in baseline.results {
            if let currentResult = current.results.first(where: { $0.type == baselineResult.type }) {
                let performanceChange = (currentResult.measuredValue - baselineResult.measuredValue) / baselineResult.measuredValue

                if performanceChange > 0.2 { // 20% performance degradation threshold
                    regressions.append(BenchmarkRegression(
                        benchmarkType: baselineResult.type,
                        baselineValue: baselineResult.measuredValue,
                        currentValue: currentResult.measuredValue,
                        degradationPercent: performanceChange * 100
                    ))
                }
            }
        }

        return RegressionReport(
            baselineSuite: baseline.name,
            currentSuite: current.name,
            regressions: regressions,
            overallPerformanceChange: (current.overallScore - baseline.overallScore) / baseline.overallScore
        )
    }

    // MARK: - Private Benchmark Implementations

    private func benchmarkCalculationSpeed(iterations: Int) async throws -> Double {
        // ✅ PHASE 3: Use Scientific energy system instead of deprecated mitochondrial engine
        let energyService = PerformanceOptimizedUnifiedEnergyService.shared
        var totalTime: TimeInterval = 0

        for _ in 0..<iterations {
            let startTime = CFAbsoluteTimeGetCurrent()
            let _ = await energyService.getCurrentEnergyScore()
            totalTime += CFAbsoluteTimeGetCurrent() - startTime
        }

        return (totalTime / Double(iterations)) * 1000 // Convert to milliseconds
    }

    private func benchmarkMemoryUsage() async throws -> Double {
        let memoryBefore = getCurrentMemoryUsageMB()
        // ✅ PHASE 3: Use Scientific energy system instead of deprecated mitochondrial engine
        let energyService = PerformanceOptimizedUnifiedEnergyService.shared

        // Perform several calculations to build up memory usage
        for _ in 0..<10 {
            let _ = await energyService.getCurrentEnergyScore()
        }

        let memoryAfter = getCurrentMemoryUsageMB()
        return memoryAfter - memoryBefore
    }

    private func benchmarkCacheEfficiency(iterations: Int) async throws -> Double {
        // ✅ PHASE 3: Cache efficiency now handled by PerformanceOptimizedUnifiedEnergyService
        let energyService = PerformanceOptimizedUnifiedEnergyService.shared
        var hitCount = 0

        // Prime the cache
        for _ in 0..<10 {
            let _ = try await energyService.getCurrentEnergyScore(at: Date(), energyDisplayMode: true)
        }

        // Test cache efficiency by checking if repeated calls are faster (indicating cache hits)
        for _ in 0..<iterations {
            let iterStart = CFAbsoluteTimeGetCurrent()
            let _ = try await energyService.getCurrentEnergyScore(at: Date(), energyDisplayMode: true)
            let iterTime = CFAbsoluteTimeGetCurrent() - iterStart

            // If calculation took less than 1ms, likely a cache hit
            if iterTime < 0.001 {
                hitCount += 1
            }
        }

        return Double(hitCount) / Double(iterations)
    }

    private func benchmarkEndToEndLatency(iterations: Int) async throws -> Double {
        let unifiedService = PerformanceOptimizedUnifiedEnergyService.shared
        var totalTime: TimeInterval = 0

        for _ in 0..<iterations {
            let startTime = CFAbsoluteTimeGetCurrent()
            let _ = await unifiedService.getCurrentEnergyLevel(at: Date(), energyDisplayMode: true)
            totalTime += CFAbsoluteTimeGetCurrent() - startTime
        }

        return (totalTime / Double(iterations)) * 1000
    }

    private func benchmarkDataLifecycle() async throws -> Double {
        let lifecycleManager = EnergyDataLifecycleManager.shared
        let startTime = CFAbsoluteTimeGetCurrent()

        // Store and retrieve data
        for i in 0..<100 {
            lifecycleManager.storeData("test data \(i)", category: .metabolicData, identifier: "test_\(i)")
        }

        // Retrieve data
        for i in 0..<100 {
            let _ = lifecycleManager.retrieveData(identifier: "test_\(i)", type: String.self)
        }

        return CFAbsoluteTimeGetCurrent() - startTime
    }

    private func benchmarkCrossTalkPerformance(iterations: Int) async throws -> Double {
        let crossTalkEngine = CrossTalkEngine()
        var totalTime: TimeInterval = 0

        // Create sample pillar scores for testing
        let sampleMetabolicScore = PillarScore(
            rawScore: 0.8,
            weightedContribution: 0.5,
            components: [ComponentScore(name: "test", value: 0.8, weight: 1.0, description: "test", dataSource: "benchmark")],
            confidence: 0.9,
            calculationMethod: "test"
        )

        let sampleCircadianScore = PillarScore(
            rawScore: 0.7,
            weightedContribution: 0.4,
            components: [ComponentScore(name: "test", value: 0.7, weight: 1.0, description: "test", dataSource: "benchmark")],
            confidence: 0.8,
            calculationMethod: "test"
        )

        let sampleNeuralScore = PillarScore(
            rawScore: 0.6,
            weightedContribution: 0.3,
            components: [ComponentScore(name: "test", value: 0.6, weight: 1.0, description: "test", dataSource: "benchmark")],
            confidence: 0.7,
            calculationMethod: "test"
        )

        // Create sample light exposure
        let sampleLightExposure = LightExposure(
            morningLightMinutes: 20,
            morningLightIntensity: .natural,
            morningLightTimestamp: Date(),
            eveningLightCutoff: Date(),
            eveningScreenTime: 60,
            naturalLightHours: 2.0,
            artificialBrightLightMinutes: 120,
            dataSource: .inferred,
            confidence: 0.8,
            calculatedAt: Date(),
            weeklyAverageMorningMinutes: nil,
            weeklyTrend: nil
        )

        let sampleMeals: [EnhancedMealEntry] = []

        for _ in 0..<iterations {
            let startTime = CFAbsoluteTimeGetCurrent()
            let _ = crossTalkEngine.calculateCrossTalkEffects(
                metabolicScore: sampleMetabolicScore,
                circadianScore: sampleCircadianScore,
                neuralScore: sampleNeuralScore,
                lightExposure: sampleLightExposure,
                recentMeals: sampleMeals
            )
            totalTime += CFAbsoluteTimeGetCurrent() - startTime
        }

        return (totalTime / Double(iterations)) * 1000
    }

    private func benchmarkConcurrentAccess(iterations: Int) async throws -> Double {
        let startTime = CFAbsoluteTimeGetCurrent()

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<iterations {
                group.addTask {
                    // ✅ PHASE 3: Use Scientific energy system instead of deprecated mitochondrial engine
                    let energyService = PerformanceOptimizedUnifiedEnergyService.shared
                    do {
                        let _ = try await energyService.getCurrentEnergyScore(at: Date(), energyDisplayMode: true)
                    } catch {
                        // Handle errors silently for benchmark
                    }
                }
            }
        }

        return (CFAbsoluteTimeGetCurrent() - startTime) * 1000
    }

    // MARK: - Helper Methods

    private func calculateOverallScore(results: [BenchmarkResult]) -> Double {
        let scores = results.map { result in
            switch result.status {
            case .excellent: return 100.0
            case .acceptable: return 75.0
            case .poor: return 50.0
            case .critical: return 0.0
            }
        }

        return scores.isEmpty ? 0 : scores.reduce(0, +) / Double(scores.count)
    }

    private func getCurrentMemoryUsageMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size)/4

        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) { infoPtr in
            withUnsafeMutablePointer(to: &count) { countPtr in
                countPtr.withMemoryRebound(to: mach_msg_type_number_t.self, capacity: 1) { countRebound in
                    let infoRawPtr = UnsafeMutableRawPointer(infoPtr)
                    let infoIntPtr = infoRawPtr.assumingMemoryBound(to: integer_t.self)
                    return task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), infoIntPtr, countRebound)
                }
            }
        }

        if kerr == KERN_SUCCESS {
            return Double(info.resident_size) / (1024 * 1024)
        }
        return 0
    }
}

// MARK: - Supporting Types

struct BenchmarkRegression {
    let benchmarkType: PerformanceBenchmarks.BenchmarkType
    let baselineValue: Double
    let currentValue: Double
    let degradationPercent: Double
}

struct RegressionReport {
    let baselineSuite: String
    let currentSuite: String
    let regressions: [BenchmarkRegression]
    let overallPerformanceChange: Double

    var hasRegressions: Bool {
        return !regressions.isEmpty || overallPerformanceChange < -0.1
    }

    var formattedReport: String {
        let header = """
        📉 Regression Analysis Report
        📊 Baseline: \(baselineSuite)
        📊 Current: \(currentSuite)
        📈 Overall Change: \(String(format: "%.1f", overallPerformanceChange * 100))%
        """

        if regressions.isEmpty {
            return header + "\n✅ No performance regressions detected"
        }

        let regressionDetails = regressions.map { regression in
            "❌ \(regression.benchmarkType.rawValue): \(String(format: "%.2f", regression.baselineValue)) → \(String(format: "%.2f", regression.currentValue)) (\(String(format: "%.1f", regression.degradationPercent))% worse)"
        }.joined(separator: "\n")

        return header + "\n\n🚨 Regressions Detected:\n" + regressionDetails
    }
}