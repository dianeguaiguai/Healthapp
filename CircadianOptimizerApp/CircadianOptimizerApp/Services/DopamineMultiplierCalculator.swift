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
    
    /// Calculate the Dopamine Multiplier (1.0 = Baseline)
    /// Factors: Exercise (runner's high), Focus block completion, Caffeine neural drive
    func calculateMultiplier(
        context: EnergyCalculationContext,
        userProfile: DopamineSensitivityProfile? = nil
    ) -> Double {
        var multiplier = 1.0
        let targetTime = context.targetTime
        let profile = userProfile ?? DopamineSensitivityProfile.default
        
        // --- 1. EXERCISE (Non-Linear Stacking) ---
        // FIX: Prevent infinite stacking. Use MAX intensity + small bonus for volume.
        let exerciseBoost = calculateExerciseBoost(context: context, profile: profile)
        multiplier += exerciseBoost
        
        // --- 2. WINNER EFFECT (Focus - Boosted) ---
        // FIX: Increased duration (30m -> 90m) and intensity for Deep Work
        let focusBoost = calculateFocusBoost(targetTime: targetTime, profile: profile)
        multiplier += focusBoost
        
        // --- 3. RECOVERY (Psychological - Boosted) ---
        // FIX: Increased per-session value (0.05 -> 0.08)
        let recoveryBoost = calculateRecoveryBoost(context: context, targetTime: targetTime)
        multiplier += recoveryBoost
        
        // --- 4. CAFFEINE & NOVELTY ---
        multiplier += calculateCaffeineAndNovelty(context: context, profile: profile)

        // Hard cap at 1.5x (50% boost) to prevent physics-breaking scores
        return min(1.5, multiplier)
    }
    
    // MARK: - Calculation Helpers
    
    private func calculateExerciseBoost(context: EnergyCalculationContext, profile: DopamineSensitivityProfile) -> Double {
        // Use 48h window logic from previous fixes
        let calendar = Calendar.current
        let targetTime = context.targetTime
        let targetDate = calendar.startOfDay(for: targetTime)
        let yesterdayDate = calendar.date(byAdding: .day, value: -1, to: targetDate) ?? targetDate

        let sessions: [ExerciseSession]
        if let tempSessions = context.temporaryData?.exerciseSessions {
            sessions = tempSessions.filter { $0.startDate < targetTime && $0.startDate >= yesterdayDate }
        } else {
            sessions = ExerciseTrackingManager.shared.getAllSessions()
                .filter { session in
                    guard session.startDate < targetTime else { return false }
                    let isFromToday = calendar.isDate(session.startDate, inSameDayAs: targetDate)
                    let isFromYesterday = calendar.isDate(session.startDate, inSameDayAs: yesterdayDate)
                    guard isFromToday || isFromYesterday else { return false }
                    guard session.startDate >= yesterdayDate else { return false }
                    return true
                }
        }
        
        // Find recent active sessions (2h window)
        let recentSessions = sessions.filter {
            let endTime = $0.endDate
            let hoursSince = targetTime.timeIntervalSince(endTime) / 3600.0
            return hoursSince >= 0 && hoursSince < 2.0
        }
        
        guard !recentSessions.isEmpty else { return 0.0 }
        
        // Find the "Primary" session (highest intensity)
        let maxSession = recentSessions.max { s1, s2 in
            intensityValue(s1.intensity) < intensityValue(s2.intensity)
        }
        
        guard let primary = maxSession else { return 0.0 }
        
        // Calculate primary boost
        // Tuned Down Slightly: High is now 0.25 (was 0.30), Moderate 0.15 (was 0.20)
        let baseBoost: Double
        switch primary.intensity {
        case .light:    baseBoost = 0.10
        case .moderate: baseBoost = 0.15
        case .vigorous: baseBoost = 0.25
        case .unknown:  baseBoost = 0.10
        }
        
        let primaryEndTime = primary.endDate
        let primaryHoursSince = targetTime.timeIntervalSince(primaryEndTime) / 3600.0
        let primaryValue = baseBoost * (1.0 - (primaryHoursSince / 2.0)) * profile.exerciseSensitivity
        
        // Calculate stacking bonus (diminishing returns for extra sessions)
        // Only add 10% of the value of secondary sessions
        let secondarySessions = recentSessions.filter { $0.id != primary.id }
        let stackingBonus = secondarySessions.reduce(0.0) { result, _ in
            return result + 0.02 // Flat small bonus per extra session
        }
        
        #if DEBUG
        AppLogger.info("🔬 [DOPAMINE] 🏃 EXERCISE: Primary boost: +\(String(format: "%.3f", primaryValue)), Stacking bonus: +\(String(format: "%.3f", stackingBonus))", category: .energy)
        #endif
        
        return primaryValue + stackingBonus
    }
    
    private func calculateFocusBoost(targetTime: Date, profile: DopamineSensitivityProfile) -> Double {
        guard let manager = self.focusBlockManager,
              let lastBlock = manager.getLastCompletedBlock(before: targetTime) else { return 0.0 }
        
        let minutesSince = targetTime.timeIntervalSince(lastBlock.actualEndTime) / 60.0
        
        // FIX: Extended Window to 90 minutes (Neurochemically, success feelings linger)
        // Short tasks (Admin) decay fast. Deep Work decays slow.
        let decayWindow: Double
        let baseIntensity: Double
        
        switch lastBlock.type {
        case .deepWork, .creative, .learning:
            decayWindow = 90.0
            baseIntensity = 0.15 // Increased from 0.10
        case .meeting, .admin:
            decayWindow = 45.0
            baseIntensity = 0.05
        case .recovery:
            return 0.0 // Handled in recovery section
        default:
            decayWindow = 60.0
            baseIntensity = 0.10
        }
        
        if minutesSince < decayWindow {
            // Linear decay over the window
            let boost = baseIntensity * (1.0 - (minutesSince / decayWindow)) * profile.winnerEffectSensitivity
            
            #if DEBUG
            AppLogger.info("🔬 [DOPAMINE] 🏆 FOCUS: Type=\(lastBlock.type.rawValue), Boost=+\(String(format: "%.3f", boost)), Window=\(Int(decayWindow))min", category: .energy)
            #endif
            
            return boost
        }
        
        return 0.0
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
                    let hoursSince = targetTime.timeIntervalSince(endTime) / 3600.0
                    
                    // Boost lasts 3 hours
                    if hoursSince < 3.0 && hoursSince >= 0 {
                        // FIX: Increased potency to 0.08
                        let decay = 1.0 - (hoursSince / 3.0)
                        totalBoost += 0.08 * decay
                    }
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
                    let hoursSince = targetTime.timeIntervalSince(completionTime) / 3600.0
                    
                    if hoursSince < 3.0 && hoursSince >= 0 {
                        let decay = 1.0 - (hoursSince / 3.0)
                        totalBoost += 0.08 * decay
                    }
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
        
        if let lastCoffee = coffeeLogs.max(by: { $0.timestamp < $1.timestamp }) {
            let hoursSince = targetTime.timeIntervalSince(lastCoffee.timestamp) / 3600.0
            if hoursSince < 4.0 {
                extra += 0.05 * (1.0 - (hoursSince / 4.0))
            }
        }
        
        // Novelty Bonus (from profile)
        extra += profile.noveltyBonus
        
        return extra
    }
    
    // MARK: - Helpers
    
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

