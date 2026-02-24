import Foundation
import SwiftUI

// MARK: - Energy Mismatch Analyzer
/// Analyzes the gap between subjective (user-reported) and objective (TCM-expected) energy levels
/// Helps identify when users feel differently than their circadian rhythm suggests
class EnergyMismatchAnalyzer: ObservableObject {
    
    // MARK: - Dependencies
    private weak var energyDataManager: EnergyDataManager?
    private weak var focusBlockManager: FocusBlockManager?
    
    init(energyDataManager: EnergyDataManager? = nil, focusBlockManager: FocusBlockManager? = nil) {
        self.energyDataManager = energyDataManager
        self.focusBlockManager = focusBlockManager
    }
    
    func setDependencies(energyDataManager: EnergyDataManager, focusBlockManager: FocusBlockManager) {
        self.energyDataManager = energyDataManager
        self.focusBlockManager = focusBlockManager
    }
    
    // MARK: - Public API
    
    /// Analyze energy mismatches from focus blocks
    func analyzeMismatches(from blocks: [FocusBlock]) -> EnergyMismatchAnalysis {
        guard let energyDataManager = energyDataManager else {
            return EnergyMismatchAnalysis.empty
        }
        
        let blocksWithEnergy = blocks.filter { $0.reportedEnergyLevel != nil }
        guard !blocksWithEnergy.isEmpty else {
            return EnergyMismatchAnalysis.empty
        }
        
        var hourlyMismatches: [Int: [EnergyMismatch]] = [:]
        var activityMismatches: [FocusBlockType: [EnergyMismatch]] = [:]
        var dayOfWeekMismatches: [Int: [EnergyMismatch]] = [:]
        
        for block in blocksWithEnergy {
            guard let reportedEnergy = block.reportedEnergyLevel else { continue }
            
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyDataManager.getTCMEnergyScore(for: hour)
            
            // Convert reported energy (1-5) to comparable scale (roughly 1-5, but TCM is 0-6)
            // We'll compare directly since both represent similar energy levels
            let gap = abs(tcmEnergy - Double(reportedEnergy))
            
            let mismatch = EnergyMismatch(
                blockId: block.id,
                hour: hour,
                reportedEnergy: reportedEnergy,
                tcmEnergy: tcmEnergy,
                gap: gap,
                activityType: block.type,
                date: block.startTime
            )
            
            // Group by hour
            hourlyMismatches[hour, default: []].append(mismatch)
            
            // Group by activity type
            activityMismatches[block.type, default: []].append(mismatch)
            
            // Group by day of week
            let dayOfWeek = Calendar.current.component(.weekday, from: block.startTime)
            dayOfWeekMismatches[dayOfWeek, default: []].append(mismatch)
        }
        
        // Calculate statistics
        let allGaps = blocksWithEnergy.compactMap { block -> Double? in
            guard let reportedEnergy = block.reportedEnergyLevel else { return nil }
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyDataManager.getTCMEnergyScore(for: hour)
            return abs(tcmEnergy - Double(reportedEnergy))
        }
        
        let averageGap = allGaps.isEmpty ? 0.0 : allGaps.reduce(0, +) / Double(allGaps.count)
        let maxGap = allGaps.max() ?? 0.0
        
        // Find hours with largest gaps
        let hourlyAverages = hourlyMismatches.mapValues { mismatches in
            mismatches.map { $0.gap }.reduce(0, +) / Double(mismatches.count)
        }
        let largestGapHours = hourlyAverages.sorted { $0.value > $1.value }.prefix(3)
        
        // Find consistent mismatch patterns
        let consistentMismatches = findConsistentMismatchPatterns(hourlyMismatches: hourlyMismatches)
        
        return EnergyMismatchAnalysis(
            totalBlocks: blocksWithEnergy.count,
            averageGap: averageGap,
            maxGap: maxGap,
            hourlyMismatches: hourlyMismatches,
            activityMismatches: activityMismatches,
            dayOfWeekMismatches: dayOfWeekMismatches,
            largestGapHours: Array(largestGapHours.map { $0.key }),
            consistentPatterns: consistentMismatches,
            analyzedAt: Date()
        )
    }
    
    /// Find consistent mismatch patterns (e.g., always high at 9 PM)
    private func findConsistentMismatchPatterns(hourlyMismatches: [Int: [EnergyMismatch]]) -> [ConsistentMismatchPattern] {
        var patterns: [ConsistentMismatchPattern] = []
        
        for (hour, mismatches) in hourlyMismatches {
            guard mismatches.count >= 3 else { continue } // Need at least 3 samples
            
            // Check if consistently higher or lower
            let higherCount = mismatches.filter { Double($0.reportedEnergy) > $0.tcmEnergy }.count
            let lowerCount = mismatches.filter { Double($0.reportedEnergy) < $0.tcmEnergy }.count
            let total = mismatches.count
            
            if Double(higherCount) / Double(total) >= 0.7 {
                // Consistently higher than expected
                let avgGap = mismatches.map { $0.gap }.reduce(0, +) / Double(mismatches.count)
                patterns.append(ConsistentMismatchPattern(
                    hour: hour,
                    direction: .higher,
                    averageGap: avgGap,
                    sampleCount: total,
                    confidence: min(0.9, Double(total) / 10.0)
                ))
            } else if Double(lowerCount) / Double(total) >= 0.7 {
                // Consistently lower than expected
                let avgGap = mismatches.map { $0.gap }.reduce(0, +) / Double(mismatches.count)
                patterns.append(ConsistentMismatchPattern(
                    hour: hour,
                    direction: .lower,
                    averageGap: avgGap,
                    sampleCount: total,
                    confidence: min(0.9, Double(total) / 10.0)
                ))
            }
        }
        
        return patterns.sorted { $0.averageGap > $1.averageGap }
    }
}

// MARK: - Energy Mismatch Models

struct EnergyMismatchAnalysis {
    let totalBlocks: Int
    let averageGap: Double
    let maxGap: Double
    let hourlyMismatches: [Int: [EnergyMismatch]]
    let activityMismatches: [FocusBlockType: [EnergyMismatch]]
    let dayOfWeekMismatches: [Int: [EnergyMismatch]]
    let largestGapHours: [Int]
    let consistentPatterns: [ConsistentMismatchPattern]
    let analyzedAt: Date
    
    static var empty: EnergyMismatchAnalysis {
        EnergyMismatchAnalysis(
            totalBlocks: 0,
            averageGap: 0.0,
            maxGap: 0.0,
            hourlyMismatches: [:],
            activityMismatches: [:],
            dayOfWeekMismatches: [:],
            largestGapHours: [],
            consistentPatterns: [],
            analyzedAt: Date()
        )
    }
    
    var hasSignificantMismatches: Bool {
        averageGap > 1.0 || maxGap > 2.0
    }
}

struct EnergyMismatch {
    let blockId: UUID
    let hour: Int
    let reportedEnergy: Int // 1-5 scale
    let tcmEnergy: Double // 0-6 scale
    let gap: Double
    let activityType: FocusBlockType
    let date: Date
}

struct ConsistentMismatchPattern {
    let hour: Int
    let direction: MismatchDirection
    let averageGap: Double
    let sampleCount: Int
    let confidence: Double
}

enum MismatchDirection {
    case higher // User reports higher energy than TCM expects
    case lower  // User reports lower energy than TCM expects
    
    var description: String {
        switch self {
        case .higher:
            return "Higher than expected"
        case .lower:
            return "Lower than expected"
        }
    }
}

