//
//  RecoveryReliefCalculator.swift
//  CircadianOptimizerApp
//
//  Created on 2025-01-XX.
//

import Foundation

// MARK: - Recovery Relief Calculator
/// Calculates physiological recovery relief (reduces perceived sleep pressure)
/// Based on parasympathetic activation from meditation and mindful breathing
/// 
/// Scientific Mechanism: Parasympathetic activation reduces cortisol and "perceived" homeostatic pressure.
/// It mimics the restorative aspect of sleep.
///
/// Engine Impact: Reduces Sleep Pressure (Pillar 2).
///
/// Math: NetPressure = RawPressure * (1.0 - RecoveryRelief).
///
/// 20 min Meditation ≈ 15% Pressure Relief.
class RecoveryReliefCalculator {
    static let shared = RecoveryReliefCalculator()
    
    private init() {}
    
    // Weak references to avoid retain cycles
    weak var recoveryTrackingService: RecoveryTrackingService?
    weak var focusBlockManager: FocusBlockManager?
    
    /// Set recovery tracking service for recovery session data
    func setRecoveryTrackingService(_ service: RecoveryTrackingService) {
        self.recoveryTrackingService = service
    }
    
    /// Set focus block manager for recovery focus blocks
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }
    
    /// Calculate recovery relief (0.0 = no relief, 1.0 = complete relief)
    /// Formula: NetPressure = RawPressure * (1.0 - RecoveryRelief)
    /// - Parameter context: Energy calculation context
    /// - Returns: Recovery relief value (0.0-1.0)
    func calculateRecoveryRelief(context: EnergyCalculationContext) -> Double {
        let targetTime = context.targetTime
        let calendar = Calendar.current
        let targetDate = calendar.startOfDay(for: targetTime)
        
        var totalRelief: Double = 0.0
        
        // ✅ SOURCE 1: Recovery sessions from RecoveryTrackingService
        if let recoveryService = recoveryTrackingService {
            let todaySessions = recoveryService.recoveryHistory.filter { session in
                calendar.isDate(session.suggestedAt, inSameDayAs: targetDate) &&
                (session.userResponse == .started || session.userResponse == .completed) &&
                session.suggestedAt <= targetTime // Only sessions before target time
            }
            
            for session in todaySessions {
                let duration = session.actualDuration ?? session.suggestedDuration
                let completionTime = session.completedAt ?? session.suggestedAt
                let hoursSince = targetTime.timeIntervalSince(completionTime) / 3600.0
                
                // Only count physiological recovery activities
                if isPhysiologicalRecovery(session.selectedActivity) {
                    let relief = calculatePhysiologicalRelief(
                        duration: duration,
                        hoursSince: hoursSince
                    )
                    totalRelief += relief
                }
            }
        }
        
        // ✅ SOURCE 2: Recovery focus blocks
        if let focusBlockManager = focusBlockManager {
            let todayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: targetDate) &&
                block.type == .recovery &&
                (block.status == .active || block.status == .completed) &&
                block.startTime <= targetTime
            }
            
            for block in todayBlocks {
                let duration = block.actualDuration ?? block.duration
                let completionTime = block.endTime ?? block.startTime.addingTimeInterval(block.duration)
                let hoursSince = targetTime.timeIntervalSince(completionTime) / 3600.0
                
                // Only count physiological recovery activities
                if isPhysiologicalRecovery(from: block.title) {
                    let relief = calculatePhysiologicalRelief(
                        duration: duration,
                        hoursSince: hoursSince
                    )
                    totalRelief += relief
                }
            }
        }
        
        // Cap total relief at 60% (multiple sessions can't completely eliminate pressure)
        let cappedRelief = min(0.6, totalRelief)
        
        #if DEBUG
        if cappedRelief > 0 {
            AppLogger.info("🔬 [RECOVERY_RELIEF] Physiological recovery relief: \(String(format: "%.1f", cappedRelief * 100))%", category: .energy)
        }
        #endif
        
        return cappedRelief
    }
    
    /// Check if activity is physiological recovery (Meditation, Mindful Breathing)
    private func isPhysiologicalRecovery(_ activity: RecoveryActivity?) -> Bool {
        guard let activity = activity else { return false }
        let nameLower = activity.name.lowercased()
        
        // Physiological recovery: Meditation, Mindful Breathing
        return nameLower.contains("meditation") ||
               nameLower.contains("meditate") ||
               nameLower.contains("mindful breathing") ||
               nameLower.contains("breathing") ||
               nameLower.contains("breath")
    }
    
    /// Check if focus block title indicates physiological recovery
    private func isPhysiologicalRecovery(from title: String) -> Bool {
        let titleLower = title.lowercased()
        return titleLower.contains("meditation") ||
               titleLower.contains("meditate") ||
               titleLower.contains("mindful breathing") ||
               titleLower.contains("breathing") ||
               titleLower.contains("breath")
    }
    
    /// Calculate physiological relief from a single recovery session
    /// Research: 20 min Meditation ≈ 15% Pressure Relief
    /// - Parameter duration: Recovery session duration in seconds
    /// - Parameter hoursSince: Hours since recovery completion
    /// - Returns: Relief value (0.0-0.15 for 20min meditation)
    private func calculatePhysiologicalRelief(
        duration: TimeInterval,
        hoursSince: Double
    ) -> Double {
        let durationMinutes = duration / 60.0
        
        // Base relief: 15% for 20 min meditation
        // Linear scaling: 10 min = 7.5%, 20 min = 15%, 30 min = 22.5%
        let baseRelief = min(0.225, (durationMinutes / 20.0) * 0.15)
        
        // Time decay: Exponential decay with 3.5 hour half-life
        // After 3.5 hours, relief is 50% of original
        // After 7 hours, relief is 25% of original
        let decayFactor = exp(-hoursSince / 3.5)
        
        let relief = baseRelief * decayFactor
        
        #if DEBUG
        if relief > 0.01 {
            AppLogger.debug("🔬 [RECOVERY_RELIEF] Session: \(String(format: "%.0f", durationMinutes))min, \(String(format: "%.1f", hoursSince))h ago → Relief: \(String(format: "%.1f", relief * 100))%", category: .energy)
        }
        #endif
        
        return relief
    }
}

