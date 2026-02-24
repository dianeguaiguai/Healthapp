import Foundation
import SwiftUI

// MARK: - Focus Block Optimal Timing Service
/// Service for calculating optimal focus block timing based on energy scores
class FocusBlockOptimalTimingService {
    static let shared = FocusBlockOptimalTimingService()
    
    private let energyService = PerformanceOptimizedUnifiedEnergyService.shared
    private let energyThreshold: Double = 4.5 // Minimum energy score for optimal focus
    
    private init() {}
    
    /// Get optimal windows based on energy scores (for red gradient display)
    /// Returns windows sorted by average energy (highest first)
    /// Uses context-aware scoring to include real-time effects (coffee/meal decay)
    func getOptimalEnergyWindows() async -> [(start: Double, end: Double)] {
        var hourlyScores: [(hour: Int, score: Double)] = []
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let currentHour = calendar.component(.hour, from: Date())
        
        // Get energy scoring engine for context-aware scoring
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        
        // Get energy scores for each hour today WITH real-time context
        for hour in 0..<24 {
            // Create a Date for this hour
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                hourlyScores.append((hour: hour, score: 3.0))
                continue
            }
            
            let score: Double
            if hour == currentHour {
                // Current hour: Use latest mitochondrial energy (includes real-time context)
                score = await energyService.getEnergyScore(for: hour, energyDisplayMode: true)
            } else {
                // Future/Past hours: Use new future hour calculation (current mitochondrial score + time adjustments)
                let currentMitochondrialScore = await MainActor.run {
                    AppStateStore.shared.energyState.currentEnergyScore
                }
                
                let pillarBreakdown = await MainActor.run {
                    AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
                }
                
                // Use new future hour calculation
                score = energyScoringEngine.getUserEnergyScoreForFuture(
                    hour: hour,
                    currentMitochondrialScore: currentMitochondrialScore,
                    currentPillarBreakdown: pillarBreakdown
                )
            }
            
            hourlyScores.append((hour: hour, score: score))
        }
        
        // Find continuous windows where energy ≥ threshold
        var windows: [(start: Double, end: Double)] = []
        var currentWindowStart: Int? = nil
        
        for (hour, score) in hourlyScores {
            if score >= energyThreshold {
                if currentWindowStart == nil {
                    currentWindowStart = hour
                }
            } else {
                if let start = currentWindowStart {
                    windows.append((Double(start), Double(hour)))
                    currentWindowStart = nil
                }
            }
        }
        
        // Close any open window
        if let start = currentWindowStart {
            windows.append((Double(start), 24.0))
        }
        
        // Sort by average energy (highest first)
        return windows.sorted { window1, window2 in
            let avg1 = hourlyScores
                .filter { $0.hour >= Int(window1.start) && $0.hour < Int(window1.end) }
                .map { $0.score }
                .reduce(0.0, +) / Double(max(1, Int(window1.end) - Int(window1.start)))
            let avg2 = hourlyScores
                .filter { $0.hour >= Int(window2.start) && $0.hour < Int(window2.end) }
                .map { $0.score }
                .reduce(0.0, +) / Double(max(1, Int(window2.end) - Int(window2.start)))
            return avg1 > avg2
        }
    }
    
    /// Get optimal activity for a specific hour
    /// Returns the best FocusBlockType for that hour based on energy score
    /// Uses context-aware scoring to include real-time effects (coffee/meal decay)
    func getOptimalActivityForHour(_ hour: Int) async -> (activity: FocusBlockType?, score: Double, reason: String)? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let currentHour = calendar.component(.hour, from: Date())
        
        guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
            return nil
        }
        
        let energyScore: Double
        if hour == currentHour {
            // Current hour: Use latest mitochondrial energy
            energyScore = await energyService.getEnergyScore(for: hour, energyDisplayMode: true)
        } else {
            // Future/Past hours: Use new future hour calculation (current mitochondrial score + time adjustments)
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            
            let currentMitochondrialScore = await MainActor.run {
                AppStateStore.shared.energyState.currentEnergyScore
            }
            
            let pillarBreakdown = await MainActor.run {
                AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
            }
            
            // Use new future hour calculation
            energyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                hour: hour,
                currentMitochondrialScore: currentMitochondrialScore,
                currentPillarBreakdown: pillarBreakdown
            )
        }
        
        // Determine best activity type based on energy score
        let activityType: FocusBlockType?
        let reason: String
        
        switch energyScore {
        case 5.0...6.0:
            activityType = .deepWork
            reason = "Peak energy - ideal for deep work"
        case 4.5..<5.0:
            activityType = .creative
            reason = "High energy - great for creative tasks"
        case 4.0..<4.5:
            activityType = .learning
            reason = "Good energy - suitable for learning"
        case 3.5..<4.0:
            activityType = .admin
            reason = "Moderate energy - administrative tasks"
        case 3.0..<3.5:
            activityType = .meeting
            reason = "Lower energy - social/meeting tasks"
        default:
            activityType = nil
            reason = "Low energy - not optimal for focus"
        }
        
        return activityType != nil ? (activityType, energyScore, reason) : nil
    }
    
    /// Get tooltip reason for an optimal window
    func getTooltipReason(for window: (start: Double, end: Double), scheduledFocusBlocks: [FocusBlock]) -> String {
        let startHour = Int(window.start)
        let endHour = Int(window.end)
        
        // Check if there's a scheduled focus block in this window
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let blocksInWindow = scheduledFocusBlocks.filter { block in
            guard calendar.isDate(block.startTime, inSameDayAs: today) else { return false }
            let blockHour = calendar.component(.hour, from: block.startTime)
            return blockHour >= startHour && blockHour < endHour
        }
        
        if let firstBlock = blocksInWindow.first {
            let blockHour = calendar.component(.hour, from: firstBlock.startTime)
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return "Optimal energy window for focus block at \(formatter.string(from: firstBlock.startTime))"
        }
        
        // Calculate average energy for this window
        return "Optimal energy window (\(startHour):00 - \(endHour):00) - Peak focus time"
    }
}

