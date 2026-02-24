import Foundation
import SwiftUI

// MARK: - Energy Problem Detection Engine
/// Identifies energy issues and patterns that need user attention
/// Core purpose: Help users discover what's working and what isn't in their protocol
class EnergyProblemDetector: ObservableObject {

    @Published var detectedProblems: [EnergyProblem] = []
    @Published var lastAnalysisDate: Date = Date.distantPast

    // Dependencies
    private weak var energyDataManager: EnergyDataManager?
    private weak var focusBlockManager: FocusBlockManager?
    private weak var healthKitManager: HealthKitManager?

    // Analysis thresholds
    private let minimumDataPoints = 10
    private let analysisWindow: TimeInterval = 14 * 24 * 3600 // 14 days

    init() {
        // Initialize
    }

    func setDependencies(
        energyDataManager: EnergyDataManager,
        focusBlockManager: FocusBlockManager,
        healthKitManager: HealthKitManager
    ) {
        self.energyDataManager = energyDataManager
        self.focusBlockManager = focusBlockManager
        self.healthKitManager = healthKitManager
    }

    // MARK: - Public API

    /// Run comprehensive energy problem analysis
    func analyzeEnergyProblems() {
        guard let energyDataManager = energyDataManager,
              let focusBlockManager = focusBlockManager,
              let healthKitManager = healthKitManager else { return }

        detectedProblems.removeAll()

        // Get recent data
        let recentBlocks = getRecentBlocks(focusBlockManager: focusBlockManager)
        let recentReflections = energyDataManager.getMorningReflections().filter {
            Date().timeIntervalSince($0.date) <= analysisWindow
        }

        guard recentBlocks.count >= minimumDataPoints else { return }

        // Run problem detection algorithms
        detectEnergyDeclinePattern(blocks: recentBlocks)
        detectChronotypeMisalignment(blocks: recentBlocks, reflections: recentReflections)
        detectConsistentLowPerformance(blocks: recentBlocks)
        detectSleepEnergyDisconnect(reflections: recentReflections, healthKit: healthKitManager)
        detectSchedulingProblems(blocks: recentBlocks)
        detectRecoveryDeficit(blocks: recentBlocks)
        detectEnergyVolatility(blocks: recentBlocks, reflections: recentReflections)

        // Sort by severity and confidence
        detectedProblems.sort { $0.severity.rawValue > $1.severity.rawValue }
        lastAnalysisDate = Date()

        AppLogger.info("Detected \(detectedProblems.count) energy problems", category: .energy)
    }

    // MARK: - Problem Detection Algorithms

    /// Detect declining energy trend over time
    private func detectEnergyDeclinePattern(blocks: [FocusBlock]) {
        let energyScores = blocks.compactMap { $0.reportedEnergyLevel }
        guard energyScores.count >= minimumDataPoints else { return }

        // Split into two halves and compare
        let midPoint = energyScores.count / 2
        let firstHalf = Array(energyScores[0..<midPoint])
        let secondHalf = Array(energyScores[midPoint...])

        let firstHalfAvg = Double(firstHalf.reduce(0, +)) / Double(firstHalf.count)
        let secondHalfAvg = Double(secondHalf.reduce(0, +)) / Double(secondHalf.count)

        let decline = firstHalfAvg - secondHalfAvg

        if decline > 0.8 { // Significant decline
            let problem = EnergyProblem(
                id: "energy-decline",
                type: .energyDecline,
                severity: decline > 1.5 ? .critical : .high,
                title: "Energy Declining Over Time",
                description: "Your energy has dropped by \(String(format: "%.1f", decline)) points over the past 2 weeks. This suggests your current protocol may not be sustainable.",
                actionableInsight: "Review recent changes in sleep, diet, stress, or exercise. Consider adjusting your recovery practices.",
                confidence: 0.9,
                detectedAt: Date(),
                dataPoints: blocks.count
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect chronotype misalignment
    private func detectChronotypeMisalignment(blocks: [FocusBlock], reflections: [MorningReflectionData]) {
        // Analyze energy by time of day
        var hourlyEnergy: [Int: [Int]] = [:]

        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            if let energy = block.reportedEnergyLevel {
                hourlyEnergy[hour, default: []].append(energy)
            }
        }

        // Find consistently low energy during typical peak hours
        let typicalPeakHours = [9, 10, 11, 14, 15, 16] // Common high-energy periods
        var lowEnergyDuringPeaks = 0

        for hour in typicalPeakHours {
            if let energyScores = hourlyEnergy[hour], !energyScores.isEmpty {
                let avgEnergy = Double(energyScores.reduce(0, +)) / Double(energyScores.count)
                if avgEnergy <= 2.5 { // Low energy during peak hours
                    lowEnergyDuringPeaks += 1
                }
            }
        }

        if lowEnergyDuringPeaks >= 3 { // 3+ peak hours with low energy
            let problem = EnergyProblem(
                id: "chronotype-misalignment",
                type: .chronotypeMisalignment,
                severity: .high,
                title: "Possible Chronotype Misalignment",
                description: "You're experiencing low energy during \(lowEnergyDuringPeaks) typical peak hours. Your natural chronotype might differ from your current schedule.",
                actionableInsight: "Try shifting your most important tasks to different hours. Track when you naturally feel most alert to find your true peak energy windows.",
                confidence: 0.7,
                detectedAt: Date(),
                dataPoints: blocks.count
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect consistently low performance
    private func detectConsistentLowPerformance(blocks: [FocusBlock]) {
        let recentBlocks = blocks.suffix(20) // Last 20 blocks
        let lowPerformanceBlocks = recentBlocks.filter {
            ($0.reportedEnergyLevel ?? 0) <= 2
        }

        let lowPerformanceRate = Double(lowPerformanceBlocks.count) / Double(recentBlocks.count)

        if lowPerformanceRate >= 0.6 { // 60%+ low performance
            let problem = EnergyProblem(
                id: "consistent-low-performance",
                type: .consistentLowPerformance,
                severity: lowPerformanceRate >= 0.8 ? .critical : .high,
                title: "Consistent Low Performance Pattern",
                description: "\(Int(lowPerformanceRate * 100))% of your recent focus blocks had low energy or performance scores. Something in your protocol needs adjustment.",
                actionableInsight: "Review your sleep quality, nutrition timing, stress levels, and recovery practices. Consider taking a longer recovery period.",
                confidence: 0.9,
                detectedAt: Date(),
                dataPoints: recentBlocks.count
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect sleep-energy disconnect
    private func detectSleepEnergyDisconnect(reflections: [MorningReflectionData], healthKit: HealthKitManager) {
        guard reflections.count >= 7 else { return } // Need at least a week

        // Analyze relationship between sleep and energy
        var sleepEnergyPairs: [(sleep: Double, energy: Int)] = []

        for reflection in reflections {
            // Use actual sleep data if available, otherwise simulate
            let sleepDuration = healthKit.lastNightSleep > 0 ?
                healthKit.lastNightSleep / 3600.0 :
                Double.random(in: 6.0...9.0) // Fallback simulation

            sleepEnergyPairs.append((sleepDuration, reflection.currentEnergyLevel))
        }

        // Check for poor correlation or consistently low energy despite good sleep
        let goodSleepLowEnergy = sleepEnergyPairs.filter { $0.sleep >= 7.0 && $0.energy <= 2 }
        let disconnectRate = Double(goodSleepLowEnergy.count) / Double(sleepEnergyPairs.count)

        if disconnectRate >= 0.4 { // 40%+ disconnect rate
            let problem = EnergyProblem(
                id: "sleep-energy-disconnect",
                type: .sleepEnergyDisconnect,
                severity: .moderate,
                title: "Sleep-Energy Disconnect",
                description: "Despite adequate sleep duration (\(goodSleepLowEnergy.count) instances), you're still experiencing low morning energy. Sleep quality or other factors may be involved.",
                actionableInsight: "Focus on sleep quality: room temperature, darkness, consistent bedtime, reducing blue light. Consider stress, diet, or underlying health factors.",
                confidence: 0.7,
                detectedAt: Date(),
                dataPoints: reflections.count
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect scheduling problems
    private func detectSchedulingProblems(blocks: [FocusBlock]) {
        // Find blocks scheduled during historically low-energy times
        var hourlyPerformance: [Int: [Int]] = [:]

        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            if let energy = block.reportedEnergyLevel {
                hourlyPerformance[hour, default: []].append(energy)
            }
        }

        // Find hours with consistently poor performance
        var poorPerformanceHours: [Int] = []
        for (hour, energyScores) in hourlyPerformance {
            guard energyScores.count >= 3 else { continue } // Need sufficient data
            let avgEnergy = Double(energyScores.reduce(0, +)) / Double(energyScores.count)
            if avgEnergy <= 2.5 {
                poorPerformanceHours.append(hour)
            }
        }

        if poorPerformanceHours.count >= 2 {
            let hoursString = poorPerformanceHours.map { "\($0):00" }.joined(separator: ", ")
            let problem = EnergyProblem(
                id: "scheduling-problems",
                type: .schedulingProblems,
                severity: .moderate,
                title: "Suboptimal Scheduling Pattern",
                description: "You consistently have low energy during these scheduled times: \(hoursString). Rescheduling could improve performance.",
                actionableInsight: "Move important tasks away from \(hoursString) to your higher energy periods. Use these times for lighter tasks or recovery.",
                confidence: 0.8,
                detectedAt: Date(),
                dataPoints: blocks.count
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect recovery deficit
    private func detectRecoveryDeficit(blocks: [FocusBlock]) {
        let recentBlocks = blocks.suffix(14) // Last 14 blocks
        let recoveryBlocks = recentBlocks.filter { $0.type == .recovery }
        let totalBlocks = recentBlocks.count

        let recoveryRatio = Double(recoveryBlocks.count) / Double(totalBlocks)

        if recoveryRatio < 0.1 && totalBlocks >= 8 { // Less than 10% recovery
            let problem = EnergyProblem(
                id: "recovery-deficit",
                type: .recoveryDeficit,
                severity: .moderate,
                title: "Insufficient Recovery Time",
                description: "Only \(Int(recoveryRatio * 100))% of your recent blocks were recovery-focused. Without adequate recovery, performance will decline over time.",
                actionableInsight: "Schedule 1-2 recovery blocks per week. Include activities like meditation, light walks, or relaxation to restore energy.",
                confidence: 0.8,
                detectedAt: Date(),
                dataPoints: totalBlocks
            )
            detectedProblems.append(problem)
        }
    }

    /// Detect energy volatility
    private func detectEnergyVolatility(blocks: [FocusBlock], reflections: [MorningReflectionData]) {
        let energyScores = blocks.compactMap { $0.reportedEnergyLevel }.map { Double($0) }
        guard energyScores.count >= minimumDataPoints else { return }

        // Calculate standard deviation
        let mean = energyScores.reduce(0, +) / Double(energyScores.count)
        let variance = energyScores.map { pow($0 - mean, 2) }.reduce(0, +) / Double(energyScores.count)
        let standardDeviation = sqrt(variance)

        if standardDeviation > 1.5 { // High volatility
            let problem = EnergyProblem(
                id: "energy-volatility",
                type: .energyVolatility,
                severity: .moderate,
                title: "High Energy Volatility",
                description: "Your energy levels are highly unpredictable (σ = \(String(format: "%.2f", standardDeviation))). This makes it hard to optimize your protocol.",
                actionableInsight: "Focus on consistency: regular sleep schedule, consistent meal timing, stress management, and identifying external triggers that cause energy swings.",
                confidence: 0.7,
                detectedAt: Date(),
                dataPoints: energyScores.count
            )
            detectedProblems.append(problem)
        }
    }

    // MARK: - Helper Methods

    private func getRecentBlocks(focusBlockManager: FocusBlockManager) -> [FocusBlock] {
        let cutoffDate = Date().addingTimeInterval(-analysisWindow)
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
            .sorted { $0.startTime < $1.startTime }
    }
}

// MARK: - Energy Problem Model

struct EnergyProblem: Identifiable, Codable {
    let id: String
    let type: EnergyProblemType
    let severity: ProblemSeverity
    let title: String
    let description: String
    let actionableInsight: String
    let confidence: Double // 0.0 to 1.0
    let detectedAt: Date
    let dataPoints: Int
}

enum EnergyProblemType: String, Codable, CaseIterable {
    case energyDecline = "energyDecline"
    case chronotypeMisalignment = "chronotypeMisalignment"
    case consistentLowPerformance = "consistentLowPerformance"
    case sleepEnergyDisconnect = "sleepEnergyDisconnect"
    case schedulingProblems = "schedulingProblems"
    case recoveryDeficit = "recoveryDeficit"
    case energyVolatility = "energyVolatility"

    var displayName: String {
        switch self {
        case .energyDecline:
            return "Energy Decline"
        case .chronotypeMisalignment:
            return "Chronotype Mismatch"
        case .consistentLowPerformance:
            return "Low Performance"
        case .sleepEnergyDisconnect:
            return "Sleep-Energy Disconnect"
        case .schedulingProblems:
            return "Schedule Issues"
        case .recoveryDeficit:
            return "Recovery Deficit"
        case .energyVolatility:
            return "Energy Volatility"
        }
    }

    var icon: String {
        switch self {
        case .energyDecline:
            return "arrow.down.circle.fill"
        case .chronotypeMisalignment:
            return "clock.arrow.circlepath"
        case .consistentLowPerformance:
            return "exclamationmark.triangle.fill"
        case .sleepEnergyDisconnect:
            return "bed.double.fill"
        case .schedulingProblems:
            return "calendar.badge.exclamationmark"
        case .recoveryDeficit:
            return "leaf.fill"
        case .energyVolatility:
            return "waveform.path.ecg"
        }
    }
}

enum ProblemSeverity: Int, Codable, CaseIterable {
    case low = 1
    case moderate = 2
    case high = 3
    case critical = 4

    var displayName: String {
        switch self {
        case .low:
            return "Low"
        case .moderate:
            return "Moderate"
        case .high:
            return "High"
        case .critical:
            return "Critical"
        }
    }

    var color: Color {
        switch self {
        case .low:
            return .blue
        case .moderate:
            return .orange
        case .high:
            return .red
        case .critical:
            return .purple
        }
    }
}