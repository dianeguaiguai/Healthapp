import Foundation
import SwiftUI

// MARK: - Protocol Optimization Engine
/// Generates actionable recommendations to help users optimize their personal energy protocol
/// Core purpose: Help users discover and refine the protocol that actually works for them
class ProtocolOptimizationEngine: ObservableObject {

    @Published var optimizations: [ProtocolOptimization] = []
    @Published var lastAnalysisDate: Date = Date.distantPast

    // Dependencies
    private weak var energyDataManager: EnergyDataManager?
    private weak var focusBlockManager: FocusBlockManager?
    private weak var problemDetector: EnergyProblemDetector?

    private let minimumDataPoints = 15
    private let analysisWindow: TimeInterval = 21 * 24 * 3600 // 3 weeks

    init() {
        // Initialize
    }

    func setDependencies(
        energyDataManager: EnergyDataManager,
        focusBlockManager: FocusBlockManager,
        problemDetector: EnergyProblemDetector
    ) {
        self.energyDataManager = energyDataManager
        self.focusBlockManager = focusBlockManager
        self.problemDetector = problemDetector
    }

    // MARK: - Public API

    /// Generate comprehensive protocol optimizations
    func generateOptimizations() {
        guard let energyDataManager = energyDataManager,
              let focusBlockManager = focusBlockManager,
              let problemDetector = problemDetector else { return }

        optimizations.removeAll()

        // Get recent data
        let recentBlocks = getRecentBlocks(focusBlockManager: focusBlockManager)
        let recentReflections = energyDataManager.getMorningReflections().filter {
            Date().timeIntervalSince($0.date) <= analysisWindow
        }

        guard recentBlocks.count >= minimumDataPoints else { return }

        // Generate optimization strategies
        generateScheduleOptimizations(blocks: recentBlocks)
        generateActivityTypeOptimizations(blocks: recentBlocks)
        generateRecoveryOptimizations(blocks: recentBlocks)
        generateTimingOptimizations(blocks: recentBlocks, reflections: recentReflections)
        generateLifestyleOptimizations(reflections: recentReflections)
        generatePersonalizedProtocolSuggestions(blocks: recentBlocks, problems: problemDetector.detectedProblems)

        // Sort by impact potential
        optimizations.sort { $0.impactPotential > $1.impactPotential }
        lastAnalysisDate = Date()

        AppLogger.info("Generated \(optimizations.count) protocol optimizations", category: .energy)
    }

    // MARK: - Optimization Generators

    /// Generate schedule-based optimizations
    private func generateScheduleOptimizations(blocks: [FocusBlock]) {
        // Analyze performance by hour to suggest optimal scheduling
        var hourlyPerformance: [Int: (energy: [Int], performance: [Int])] = [:]

        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            if hourlyPerformance[hour] == nil {
                hourlyPerformance[hour] = (energy: [], performance: [])
            }

            if let energy = block.reportedEnergyLevel {
                hourlyPerformance[hour]?.energy.append(energy)
            }
            // Use energy level as performance proxy since reportedPerformance doesn't exist
            if let energy = block.reportedEnergyLevel {
                hourlyPerformance[hour]?.performance.append(energy)
            }
        }

        // Find best and worst performing hours
        var hourlyScores: [(hour: Int, avgScore: Double, sampleCount: Int)] = []

        for (hour, data) in hourlyPerformance {
            guard data.energy.count >= 2 else { continue } // Need sufficient data

            let avgEnergy = Double(data.energy.reduce(0, +)) / Double(data.energy.count)
            let avgPerformance = data.performance.isEmpty ? avgEnergy :
                Double(data.performance.reduce(0, +)) / Double(data.performance.count)

            let combinedScore = (avgEnergy + avgPerformance) / 2.0
            hourlyScores.append((hour: hour, avgScore: combinedScore, sampleCount: data.energy.count))
        }

        hourlyScores.sort { $0.avgScore > $1.avgScore }

        if let bestHour = hourlyScores.first, let worstHour = hourlyScores.last {
            let scoreDiff = bestHour.avgScore - worstHour.avgScore

            if scoreDiff > 1.0 { // Significant difference
                let optimization = ProtocolOptimization(
                    id: "schedule-optimization",
                    category: .scheduling,
                    title: "Optimize Your Peak Hours",
                    description: "Your performance at \(bestHour.hour):00 is \(String(format: "%.1f", scoreDiff)) points higher than at \(worstHour.hour):00.",
                    recommendation: "Schedule your most important work between \(bestHour.hour):00-\(bestHour.hour + 2):00. Move routine tasks to \(worstHour.hour):00 or use that time for recovery.",
                    expectedImpact: "Could improve performance by up to \(Int(scoreDiff * 20))%",
                    impactPotential: 0.9,
                    confidence: min(0.9, Double(bestHour.sampleCount) / 10.0),
                    dataPoints: blocks.count,
                    createdAt: Date()
                )
                optimizations.append(optimization)
            }
        }
    }

    /// Generate activity-type optimizations
    private func generateActivityTypeOptimizations(blocks: [FocusBlock]) {
        // Analyze which activity types perform best at which times and conditions
        var activityPerformance: [FocusBlockType: (totalScore: Double, count: Int)] = [:]

        for block in blocks {
            if let energy = block.reportedEnergyLevel {
                let score = Double(energy)
                activityPerformance[block.type, default: (0, 0)].totalScore += score
                activityPerformance[block.type, default: (0, 0)].count += 1
            }
        }

        // Find best and worst performing activity types
        var activityScores: [(type: FocusBlockType, avgScore: Double, count: Int)] = []

        for (type, data) in activityPerformance {
            guard data.count >= 3 else { continue } // Need sufficient data
            let avgScore = data.totalScore / Double(data.count)
            activityScores.append((type: type, avgScore: avgScore, count: data.count))
        }

        activityScores.sort { $0.avgScore > $1.avgScore }

        if let bestActivity = activityScores.first, let worstActivity = activityScores.last {
            let scoreDiff = bestActivity.avgScore - worstActivity.avgScore

            if scoreDiff > 0.8 && activityScores.count >= 3 {
                let optimization = ProtocolOptimization(
                    id: "activity-optimization",
                    category: .activityType,
                    title: "Optimize Activity Mix",
                    description: "\(bestActivity.type.rawValue) gives you \(String(format: "%.1f", scoreDiff)) more energy than \(worstActivity.type.rawValue).",
                    recommendation: "Increase \(bestActivity.type.rawValue) blocks and reduce \(worstActivity.type.rawValue) blocks. When you must do \(worstActivity.type.rawValue), do it during your peak energy hours.",
                    expectedImpact: "Could increase average energy by \(String(format: "%.1f", scoreDiff * 0.6)) points",
                    impactPotential: 0.7,
                    confidence: min(0.8, Double(bestActivity.count + worstActivity.count) / 15.0),
                    dataPoints: blocks.count,
                    createdAt: Date()
                )
                optimizations.append(optimization)
            }
        }
    }

    /// Generate recovery-focused optimizations
    private func generateRecoveryOptimizations(blocks: [FocusBlock]) {
        let totalBlocks = blocks.count
        let recoveryBlocks = blocks.filter { $0.type == .recovery }
        let recoveryRatio = Double(recoveryBlocks.count) / Double(totalBlocks)

        // Analyze energy around recovery blocks
        var energyBeforeRecovery: [Int] = []
        var energyAfterRecovery: [Int] = []

        for (index, block) in blocks.enumerated() {
            if block.type == .recovery {
                // Energy before recovery
                if index > 0, let prevEnergy = blocks[index - 1].reportedEnergyLevel {
                    energyBeforeRecovery.append(prevEnergy)
                }

                // Energy after recovery (next block)
                if index < blocks.count - 1, let nextEnergy = blocks[index + 1].reportedEnergyLevel {
                    energyAfterRecovery.append(nextEnergy)
                }
            }
        }

        // Calculate recovery effectiveness
        if !energyBeforeRecovery.isEmpty && !energyAfterRecovery.isEmpty {
            let avgBefore = Double(energyBeforeRecovery.reduce(0, +)) / Double(energyBeforeRecovery.count)
            let avgAfter = Double(energyAfterRecovery.reduce(0, +)) / Double(energyAfterRecovery.count)
            let recoveryBoost = avgAfter - avgBefore

            var recommendation = ""
            var expectedImpact = ""
            var impactPotential = 0.0

            if recoveryRatio < 0.15 { // Less than 15% recovery
                recommendation = "Add more recovery blocks. Aim for 1 recovery session every 4-5 work blocks to prevent energy depletion."
                expectedImpact = "Could prevent energy crashes and improve sustainability"
                impactPotential = 0.8
            } else if recoveryBoost > 0.5 {
                recommendation = "Your recovery blocks are highly effective (+\(String(format: "%.1f", recoveryBoost)) energy boost). Continue this protocol and ensure consistent recovery timing."
                expectedImpact = "Maintain high energy sustainability"
                impactPotential = 0.6
            } else if recoveryBoost < 0.2 {
                recommendation = "Your recovery blocks aren't providing significant energy restoration. Try different recovery activities: meditation, light walk, nap, or nature exposure."
                expectedImpact = "Could improve recovery effectiveness by 50-100%"
                impactPotential = 0.7
            }

            if !recommendation.isEmpty {
                let optimization = ProtocolOptimization(
                    id: "recovery-optimization",
                    category: .recovery,
                    title: "Optimize Recovery Protocol",
                    description: "Recovery blocks comprise \(Int(recoveryRatio * 100))% of your schedule and provide \(String(format: "%.1f", recoveryBoost)) average energy boost.",
                    recommendation: recommendation,
                    expectedImpact: expectedImpact,
                    impactPotential: impactPotential,
                    confidence: 0.7,
                    dataPoints: recoveryBlocks.count,
                    createdAt: Date()
                )
                optimizations.append(optimization)
            }
        }
    }

    /// Generate timing-based optimizations
    private func generateTimingOptimizations(blocks: [FocusBlock], reflections: [MorningReflectionData]) {
        // Analyze morning energy vs block performance correlation
        guard !reflections.isEmpty else { return }

        let morningEnergyLevels = reflections.map { $0.currentEnergyLevel }
        let avgMorningEnergy = Double(morningEnergyLevels.reduce(0, +)) / Double(morningEnergyLevels.count)

        // Find days with high morning energy
        let highMorningEnergyDays = reflections.filter { $0.currentEnergyLevel >= 4 }

        if !highMorningEnergyDays.isEmpty && avgMorningEnergy < 3.5 {
            let optimization = ProtocolOptimization(
                id: "morning-timing-optimization",
                category: .timing,
                title: "Leverage Morning Energy Peaks",
                description: "You have \(highMorningEnergyDays.count) high-energy mornings, but your average is \(String(format: "%.1f", avgMorningEnergy)). There's opportunity to capitalize on peak mornings.",
                recommendation: "On high-energy mornings (4+ energy), schedule your most challenging tasks in the first 3 hours. Identify what creates these peak mornings (sleep, evening routine, etc.)",
                expectedImpact: "Could increase high-performance days by 30-50%",
                impactPotential: 0.8,
                confidence: 0.7,
                dataPoints: reflections.count,
                createdAt: Date()
            )
            optimizations.append(optimization)
        }
    }

    /// Generate lifestyle optimizations
    private func generateLifestyleOptimizations(reflections: [MorningReflectionData]) {
        guard reflections.count >= 7 else { return }

        // Analyze intention achievement patterns
        let intentionAchievements = reflections.compactMap { reflection -> (intention: EnergyIntentionType, energy: Int)? in
            let intention = reflection.energyIntention
            return (intention: intention, energy: reflection.currentEnergyLevel)
        }

        if !intentionAchievements.isEmpty {
            // Group by intention type
            var intentionPerformance: [EnergyIntentionType: [Int]] = [:]
            for achievement in intentionAchievements {
                intentionPerformance[achievement.intention, default: []].append(achievement.energy)
            }

            // Find best performing intention type
            var bestIntention: EnergyIntentionType?
            var bestAvgEnergy: Double = 0

            for (intention, energyLevels) in intentionPerformance {
                guard energyLevels.count >= 2 else { continue }
                let avgEnergy = Double(energyLevels.reduce(0, +)) / Double(energyLevels.count)
                if avgEnergy > bestAvgEnergy {
                    bestAvgEnergy = avgEnergy
                    bestIntention = intention
                }
            }

            if let bestIntention = bestIntention, bestAvgEnergy > 3.5 {
                let optimization = ProtocolOptimization(
                    id: "lifestyle-intention-optimization",
                    category: .lifestyle,
                    title: "Optimize Daily Intentions",
                    description: "\(bestIntention.rawValue) intentions correlate with your highest energy levels (\(String(format: "%.1f", bestAvgEnergy))/5).",
                    recommendation: "Focus more on \(bestIntention.rawValue.lowercased()) intentions. This approach aligns with your natural energy patterns and preferences.",
                    expectedImpact: "Could improve daily energy satisfaction by 20-30%",
                    impactPotential: 0.6,
                    confidence: 0.6,
                    dataPoints: intentionAchievements.count,
                    createdAt: Date()
                )
                optimizations.append(optimization)
            }
        }
    }

    /// Generate personalized protocol suggestions based on detected problems
    private func generatePersonalizedProtocolSuggestions(blocks: [FocusBlock], problems: [EnergyProblem]) {
        // Create optimizations that directly address detected problems
        for problem in problems.prefix(3) { // Top 3 problems
            var protocolSuggestion: ProtocolOptimization?

            switch problem.type {
            case .energyDecline:
                protocolSuggestion = ProtocolOptimization(
                    id: "protocol-energy-decline",
                    category: .protocolAdjustment,
                    title: "Stabilize Energy Protocol",
                    description: "Your energy decline suggests your current protocol isn't sustainable long-term.",
                    recommendation: "Reduce intensity by 20%, add more recovery blocks, and focus on consistency over performance for the next 2 weeks. Then gradually reintroduce intensity.",
                    expectedImpact: "Could stabilize and reverse energy decline within 2-3 weeks",
                    impactPotential: 0.9,
                    confidence: 0.8,
                    dataPoints: problem.dataPoints,
                    createdAt: Date()
                )

            case .chronotypeMisalignment:
                protocolSuggestion = ProtocolOptimization(
                    id: "protocol-chronotype",
                    category: .protocolAdjustment,
                    title: "Realign with Natural Chronotype",
                    description: "Your schedule conflicts with your natural energy rhythms.",
                    recommendation: "Experiment with shifting your most important work 2-3 hours earlier or later. Track energy for 1 week with the new timing to find your true peak windows.",
                    expectedImpact: "Could improve energy alignment by 40-60%",
                    impactPotential: 0.8,
                    confidence: 0.7,
                    dataPoints: problem.dataPoints,
                    createdAt: Date()
                )

            case .recoveryDeficit:
                protocolSuggestion = ProtocolOptimization(
                    id: "protocol-recovery",
                    category: .protocolAdjustment,
                    title: "Implement Recovery Protocol",
                    description: "Insufficient recovery is limiting your performance potential.",
                    recommendation: "Add 1 recovery block after every 3-4 work blocks. Try 10-minute walks, breathing exercises, or brief meditation. Track which recovery types restore your energy most effectively.",
                    expectedImpact: "Could improve sustained performance by 25-40%",
                    impactPotential: 0.8,
                    confidence: 0.8,
                    dataPoints: problem.dataPoints,
                    createdAt: Date()
                )

            default:
                continue
            }

            if let suggestion = protocolSuggestion {
                optimizations.append(suggestion)
            }
        }
    }

    // MARK: - Helper Methods

    private func getRecentBlocks(focusBlockManager: FocusBlockManager) -> [FocusBlock] {
        let cutoffDate = Date().addingTimeInterval(-analysisWindow)
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
            .sorted { $0.startTime < $1.startTime }
    }
}

// MARK: - Protocol Optimization Model

struct ProtocolOptimization: Identifiable, Codable {
    let id: String
    let category: OptimizationCategory
    let title: String
    let description: String
    let recommendation: String
    let expectedImpact: String
    let impactPotential: Double // 0.0 to 1.0
    let confidence: Double // 0.0 to 1.0
    let dataPoints: Int
    let createdAt: Date
}

enum OptimizationCategory: String, Codable, CaseIterable {
    case scheduling = "scheduling"
    case activityType = "activityType"
    case recovery = "recovery"
    case timing = "timing"
    case lifestyle = "lifestyle"
    case protocolAdjustment = "protocol"

    var displayName: String {
        switch self {
        case .scheduling:
            return "Scheduling"
        case .activityType:
            return "Activity Types"
        case .recovery:
            return "Recovery"
        case .timing:
            return "Timing"
        case .lifestyle:
            return "Lifestyle"
        case .protocolAdjustment:
            return "Protocol"
        }
    }

    var icon: String {
        switch self {
        case .scheduling:
            return "calendar"
        case .activityType:
            return "list.bullet"
        case .recovery:
            return "leaf.fill"
        case .timing:
            return "clock"
        case .lifestyle:
            return "figure.walk"
        case .protocolAdjustment:
            return "gear"
        }
    }

    var color: Color {
        switch self {
        case .scheduling:
            return .blue
        case .activityType:
            return .purple
        case .recovery:
            return .green
        case .timing:
            return .orange
        case .lifestyle:
            return .pink
        case .protocolAdjustment:
            return .red
        }
    }
}