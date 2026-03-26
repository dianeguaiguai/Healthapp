//
//  DopamineMultiplierCalculator.swift
//  CircadianOptimizerApp
//
//  Created by An Dai on 29/11/2025.
//

import Foundation

// MARK: - Pillar 3: The Spark
/// Manages the neuromodulatory "Motivation Multiplier"
/// Renamed from DopamineManager to avoid conflict with existing DopamineManager
class DopamineMultiplierCalculator {
    static let shared = DopamineMultiplierCalculator()

    private init() {}

    // Weak reference to avoid retain cycles
    weak var focusBlockManager: FocusBlockManager?

    /// Set the focus block manager for winner effect calculations
    func setFocusBlockManager(_ manager: FocusBlockManager) {
        self.focusBlockManager = manager
    }
    
    /// Calculate the Dopamine Multiplier (0.93–1.5 range)
    /// Factors: Exercise (runner's high), Focus block completion, Caffeine neural drive
    /// Monotony trough: drifts to 0.93 when no stimulating activity for 4+ hours
    func calculateMultiplier(
        context: EnergyCalculationContext,
        userProfile: DopamineSensitivityProfile? = nil
    ) -> Double {
        var multiplier = 1.0
        let targetTime = context.targetTime
        let profile = userProfile ?? DopamineSensitivityProfile.default
        
        // --- 1. EXERCISE (Non-Linear Stacking) ---
        let exerciseBoost = calculateExerciseBoost(context: context, profile: profile)
        multiplier += exerciseBoost
        
        // --- 2. WINNER EFFECT (Focus - Boosted) ---
        let focusBoost = calculateFocusBoost(context: context, profile: profile)
        multiplier += focusBoost
        
        // --- 3. RECOVERY (Psychological - Boosted) ---
        let recoveryBoost = calculateRecoveryBoost(context: context, targetTime: targetTime)
        multiplier += recoveryBoost
        
        // --- 4. CAFFEINE & NOVELTY ---
        let caffeineNoveltyBoost = calculateCaffeineAndNovelty(context: context, profile: profile)
        multiplier += caffeineNoveltyBoost
        
        // --- 5. MONOTONY TROUGH ---
        // Niv et al. 2007: Tonic dopamine decays in the absence of reward-predicting stimuli.
        // If no activity provides meaningful stimulation, dopamine drifts below baseline.
        // Floor of 0.93 (7% penalty) reflects reduced tonic dopamine during unstimulated periods.
        let totalBoost = exerciseBoost + focusBoost + recoveryBoost + caffeineNoveltyBoost
        if totalBoost < 0.01 {
            let monotonyFloor = 0.93
            multiplier = monotonyFloor
            #if DEBUG
            if EnergyLogConfig.shared.logFullInputData {
                AppLogger.info("🔬 [DOPAMINE] 😶 MONOTONY: No stimulation → tonic dopamine drift to \(String(format: "%.2f", monotonyFloor))", category: .energy)
            }
            #endif
        }

        // Hard cap at 1.5x (50% boost) to prevent physics-breaking scores
        return min(1.5, multiplier)
    }
    
    // MARK: - Calculation Helpers
    
    private func calculateExerciseBoost(context: EnergyCalculationContext, profile: DopamineSensitivityProfile) -> Double {
        let targetTime = context.targetTime
        let cutoff = targetTime.addingTimeInterval(-4 * 3600)

        let allSessions: [ExerciseSession]
        if let tempSessions = context.temporaryData?.exerciseSessions {
            allSessions = tempSessions.filter { $0.startDate < targetTime }
        } else {
            allSessions = ExerciseTrackingManager.shared.getAllSessions()
                .filter { $0.startDate < targetTime }
        }

        let recent = allSessions.filter { $0.endDate > cutoff && $0.endDate <= targetTime }
        guard !recent.isEmpty else { return 0.0 }

        var total = 0.0
        for session in recent {
            let initialBoost: Double
            switch session.intensity {
            case .vigorous: initialBoost = 0.80
            case .moderate: initialBoost = 0.40
            case .light:    initialBoost = 0.20
            case .unknown:  initialBoost = 0.20
            }
            let mins = targetTime.timeIntervalSince(session.endDate) / 60.0
            total += exponentialDecay(initialBoost: initialBoost, minutesSince: mins) * profile.exerciseSensitivity
        }

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [DOPAMINE] 🏃 EXERCISE: \(recent.count) session(s) → +\(String(format: "%.3f", total))", category: .energy)
        }
        #endif
        return total
    }
    
    private func calculateFocusBoost(context: EnergyCalculationContext, profile: DopamineSensitivityProfile) -> Double {
        let targetTime = context.targetTime
        let cutoff = targetTime.addingTimeInterval(-4 * 3600)

        let candidates: [FocusBlock]
        if let tempBlocks = context.temporaryData?.focusBlocks {
            candidates = tempBlocks.filter {
                $0.isCompleted && $0.actualEndTime > cutoff && $0.actualEndTime <= targetTime
            }
        } else {
            candidates = (focusBlockManager?.focusBlocks ?? []).filter {
                $0.isCompleted && $0.actualEndTime > cutoff && $0.actualEndTime <= targetTime
            }
        }

        guard !candidates.isEmpty else { return 0.0 }

        var total = 0.0
        for block in candidates {
            let initialBoost: Double
            switch block.type {
            case .deepWork, .creative, .learning: initialBoost = 0.30
            case .meeting, .admin:               initialBoost = 0.12
            case .exercise, .recovery:           continue
            default:                             initialBoost = 0.12
            }
            let mins = targetTime.timeIntervalSince(block.actualEndTime) / 60.0
            total += exponentialDecay(initialBoost: initialBoost, minutesSince: mins) * profile.winnerEffectSensitivity
        }

        #if DEBUG
        if EnergyLogConfig.shared.logFullInputData {
            AppLogger.info("🔬 [DOPAMINE] 🏆 FOCUS: \(candidates.count) block(s) → +\(String(format: "%.3f", total))", category: .energy)
        }
        #endif
        return total
    }
    
    private func calculateRecoveryBoost(context: EnergyCalculationContext, targetTime: Date) -> Double {
        // Check temporary data first
        var totalBoost = 0.0
        let calendar = Calendar.current
        let targetDate = calendar.startOfDay(for: targetTime)
        
        // 1. Check Focus Block Manager for "Recovery" type blocks
        if let manager = self.focusBlockManager {
            let recoveryBlocks = manager.focusBlocks.filter {
                calendar.isDate($0.startTime, inSameDayAs: targetDate) &&
                $0.type == .recovery &&
                ($0.status == .active || $0.status == .completed) &&
                $0.startTime <= targetTime
            }
            
            for block in recoveryBlocks {
                // Check for psychological keywords
                if isPsychologicalRecovery(from: block.title) {
                    let endTime = block.endTime ?? block.startTime.addingTimeInterval(block.duration)
                    let cutoff = targetTime.addingTimeInterval(-4 * 3600)
                    guard endTime > cutoff else { continue }
                    let mins = targetTime.timeIntervalSince(endTime) / 60.0
                    let boost = exponentialDecay(initialBoost: 0.15, minutesSince: mins)
                    totalBoost += boost
                }
            }
        }
        
        // 2. Check Recovery Tracking Service
        if let recoveryService = RecoveryReliefCalculator.shared.recoveryTrackingService {
            let todaySessions = recoveryService.recoveryHistory.filter { session in
                calendar.isDate(session.suggestedAt, inSameDayAs: targetDate) &&
                (session.userResponse == .started || session.userResponse == .completed) &&
                session.suggestedAt <= targetTime
            }
            
            for session in todaySessions {
                if isPsychologicalRecovery(session.selectedActivity) {
                    let completionTime = session.completedAt ?? session.suggestedAt
                    let cutoff = targetTime.addingTimeInterval(-4 * 3600)
                    guard completionTime > cutoff else { continue }
                    let mins = targetTime.timeIntervalSince(completionTime) / 60.0
                    let boost = exponentialDecay(initialBoost: 0.15, minutesSince: mins)
                    totalBoost += boost
                }
            }
        }
        
        // FIX: Cap recovery dopamine at 0.20 (was 0.15)
        // This makes recovery competitive with a Moderate Workout (0.15)
        return min(0.20, totalBoost)
    }
    
    private func calculateCaffeineAndNovelty(context: EnergyCalculationContext, profile: DopamineSensitivityProfile) -> Double {
        var extra = 0.0
        let targetTime = context.targetTime
        
        // Caffeine Neural Drive (Unchanged)
        let coffeeLogs: [CoffeeLog]
        if let tempLogs = context.temporaryData?.coffeeLogs {
            coffeeLogs = tempLogs.filter { $0.timestamp < targetTime }
        } else {
            coffeeLogs = CoffeeManager.shared.coffeeLogs.filter { $0.timestamp < targetTime }
        }
        
        let cutoff = targetTime.addingTimeInterval(-4 * 3600)
        var caffeineBoost = 0.0
        for log in coffeeLogs.filter({ $0.timestamp > cutoff }) {
            let mins = targetTime.timeIntervalSince(log.timestamp) / 60.0
            caffeineBoost += exponentialDecay(initialBoost: 0.25, minutesSince: mins)
        }
        extra += caffeineBoost
        
        // Novelty Bonus (from profile)
        extra += profile.noveltyBonus
        
        return extra
    }
    
    // MARK: - Helpers

    /// Exponential decay: initialBoost × 0.5^(minutesSince / halfLifeMinutes)
    /// At 4 h (the lookback cutoff), 0.5^8 ≈ 0.4% — negligible.
    private func exponentialDecay(
        initialBoost: Double,
        minutesSince: Double,
        halfLifeMinutes: Double = 30.0
    ) -> Double {
        guard minutesSince >= 0 else { return 0.0 }
        return initialBoost * pow(0.5, minutesSince / halfLifeMinutes)
    }

    private func intensityValue(_ intensity: ExerciseIntensity) -> Int {
        switch intensity {
        case .light: return 1
        case .moderate: return 2
        case .vigorous: return 3
        case .unknown: return 0
        }
    }
    
    
    /// Check if activity is psychological recovery (Music, Reading)
    private func isPsychologicalRecovery(_ activity: RecoveryActivity?) -> Bool {
        guard let activity = activity else { return false }
        let nameLower = activity.name.lowercased()
        return nameLower.contains("music") ||
               nameLower.contains("reading") ||
               nameLower.contains("read")
    }
    
    /// Check if focus block title indicates psychological recovery
    private func isPsychologicalRecovery(from title: String) -> Bool {
        let titleLower = title.lowercased()
        return titleLower.contains("music") ||
               titleLower.contains("reading") ||
               titleLower.contains("read") ||
               titleLower.contains("play") ||
               titleLower.contains("social")
    }
}

