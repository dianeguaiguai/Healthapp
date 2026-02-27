import Foundation
import HealthKit

// MARK: - Neural Resource Calculator

/// Calculates neural resource pillar score based on dopamine dynamics, cognitive load, and focus capacity
class NeuralResourceCalculator {

    // MARK: - Dependencies
    private let focusSessionService: FocusSessionService
    private let dopamineEstimator: DopamineEstimator
    private let healthKitManager: HealthKitManager
    private let userPreferencesManager: UserPreferencesManager
    private let recoveryTrackingService: RecoveryTrackingService? // Optional: Injected if available for active recovery tracking
    private weak var focusBlockManager: FocusBlockManager? // Optional: For tracking recovery focus blocks created directly

    // MARK: - Configuration
    private struct NeuralConstants {
        static let optimalFocusSessions: Int = 3
        static let maxFocusSessions: Int = 6
        static let dopamineRecoveryHours: Double = 2.0
        static let cognitiveOverloadThreshold: Double = 8.0 // hours of focused work

        // Exercise constants
        static let optimalExerciseMinutes: Double = 30.0    // minutes per day for BDNF boost
        static let minExerciseMinutes: Double = 20.0        // minimum effective dose
        
        // Recovery constants
        static let optimalRecoveryMinutes: Double = 20.0    // minutes per day (meditation, breathing, etc.)
        static let minRecoveryMinutes: Double = 10.0        // minimum effective dose

        // Component weights within neural pillar (rebalanced to include exercise & recovery)
        static let dopamineStateWeight: Double = 0.25       // Reduced from 0.35
        static let cognitiveLoadWeight: Double = 0.20       // Reduced from 0.25
        static let focusCapacityWeight: Double = 0.08       // ✅ REDUCED: Short sessions have less impact now
        static let passiveRecoveryWeight: Double = 0.08     // Reduced from 0.10 (rest time)
        static let exerciseImpactWeight: Double = 0.15      // NEW: BDNF & dopamine boost
        static let activeRecoveryWeight: Double = 0.12     // Slightly increased
        static let stimulantImpactWeight: Double = 0.12     // ✅ INCREASED: Coffee should have noticeable impact (was 0.05)
        
        // ✅ Compile-time validation: weights must sum to 1.0
        static let totalWeight: Double = {
            let sum = dopamineStateWeight + cognitiveLoadWeight + focusCapacityWeight + 
                     passiveRecoveryWeight + exerciseImpactWeight + activeRecoveryWeight + stimulantImpactWeight
            assert(abs(sum - 1.0) < 0.001, "Neural pillar weights must sum to 1.0, got \(sum)")
            return sum
        }()
        
        // Minimum duration for focus sessions to affect capacity (in minutes)
        static let minFocusSessionDurationMinutes: Double = 5.0
    }

    init(
        focusSessionService: FocusSessionService = FocusSessionService.shared,
        dopamineEstimator: DopamineEstimator = DopamineEstimator(),
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared,
        recoveryTrackingService: RecoveryTrackingService? = nil,
        focusBlockManager: FocusBlockManager? = nil
    ) {
        self.focusSessionService = focusSessionService
        self.dopamineEstimator = dopamineEstimator
        self.healthKitManager = healthKitManager
        self.userPreferencesManager = userPreferencesManager
        self.recoveryTrackingService = recoveryTrackingService
        self.focusBlockManager = focusBlockManager
        
        // ✅ Trigger compile-time weight validation
        _ = NeuralConstants.totalWeight
        
        // ✅ Log if recovery tracking is available
        if recoveryTrackingService != nil {
            AppLogger.debug("🧘 NeuralResourceCalculator initialized with RecoveryTrackingService - active recovery tracking enabled", category: .neural)
        } else {
            AppLogger.debug("⚠️ NeuralResourceCalculator initialized without RecoveryTrackingService - active recovery will use baseline scores", category: .neural)
        }
    }

    // MARK: - Main Calculation

    /// Calculate neural resource score for current moment or simulated time
    /// - Parameter simulatedTime: Optional time to simulate calculation for. If nil, uses current time.
    func calculateNeuralResources(simulatedTime: Date? = nil) async throws -> PillarScore {
        let startTime = Date()

        AppLogger.debug("🧠 Starting neural resource calculation", category: .neural)

        // Get current time context (use simulated time if provided)
        let now = simulatedTime ?? Date()
        let today = Calendar.current.startOfDay(for: now)

        AppLogger.debug("📊 [INPUT] Current time: \(DateFormatter.localizedString(from: now, dateStyle: .none, timeStyle: .medium)), Date: \(DateFormatter.localizedString(from: today, dateStyle: .short, timeStyle: .none))", category: .neural)

        // Calculate individual components
        AppLogger.debug("🔄 [PROCESS] Calculating dopamine state component", category: .neural)
        let dopamineState = await calculateDopamineState(at: now)
        AppLogger.debug("🔄 [PROCESS] Calculating cognitive load component", category: .neural)
        let cognitiveLoad = await calculateCognitiveLoad(for: today, currentTime: now)
        AppLogger.debug("🔄 [PROCESS] Calculating focus capacity component", category: .neural)
        let focusCapacity = await calculateFocusCapacity(for: today, currentTime: now)
        AppLogger.debug("🔄 [PROCESS] Calculating passive recovery component", category: .neural)
        let passiveRecovery = await calculatePassiveRecovery(for: today, currentTime: now)
        AppLogger.debug("🔄 [PROCESS] Calculating exercise impact component", category: .neural)
        let exerciseImpact = await calculateExerciseImpact(for: today, currentTime: now)
        AppLogger.debug("🔄 [PROCESS] Calculating active recovery component", category: .neural)
        let activeRecovery = await calculateActiveRecovery(for: today)
        AppLogger.debug("🔄 [PROCESS] Calculating stimulant impact component", category: .neural)
        let stimulantImpact = await calculateStimulantImpact(at: now)

        AppLogger.debug("📊 Component scores - Dopamine: \(String(format: "%.2f", dopamineState.value)), Load: \(String(format: "%.2f", cognitiveLoad.value)), Focus: \(String(format: "%.2f", focusCapacity.value)), Passive Recovery: \(String(format: "%.2f", passiveRecovery.value)), Exercise: \(String(format: "%.2f", exerciseImpact.value)), Active Recovery: \(String(format: "%.2f", activeRecovery.value)), Stimulants: \(String(format: "%.2f", stimulantImpact.value))", category: .neural)

        // Create component scores
        let components: [ComponentScore] = [
            ComponentScore(
                name: "dopamine_state",
                value: dopamineState.value,
                weight: NeuralConstants.dopamineStateWeight,
                description: dopamineState.description,
                dataSource: "dopamine_estimation"
            ),
            ComponentScore(
                name: "cognitive_load",
                value: cognitiveLoad.value,
                weight: NeuralConstants.cognitiveLoadWeight,
                description: cognitiveLoad.description,
                dataSource: "focus_session_analysis"
            ),
            ComponentScore(
                name: "focus_capacity",
                value: focusCapacity.value,
                weight: NeuralConstants.focusCapacityWeight,
                description: focusCapacity.description,
                dataSource: "focus_performance"
            ),
            ComponentScore(
                name: "passive_recovery",
                value: passiveRecovery.value,
                weight: NeuralConstants.passiveRecoveryWeight,
                description: passiveRecovery.description,
                dataSource: "rest_time_analysis"
            ),
            ComponentScore(
                name: "exercise_impact",
                value: exerciseImpact.value,
                weight: NeuralConstants.exerciseImpactWeight,
                description: exerciseImpact.description,
                dataSource: "healthkit_exercise"
            ),
            ComponentScore(
                name: "active_recovery",
                value: activeRecovery.value,
                weight: NeuralConstants.activeRecoveryWeight,
                description: activeRecovery.description,
                dataSource: "recovery_tracking"
            ),
            ComponentScore(
                name: "stimulant_impact",
                value: stimulantImpact.value,
                weight: NeuralConstants.stimulantImpactWeight,
                description: stimulantImpact.description,
                dataSource: "stimulant_tracking"
            )
        ]

        // ✅ Validate weight totals sum to 1.0
        let totalWeight = components.reduce(0.0) { $0 + $1.weight }
        assert(abs(totalWeight - 1.0) < 0.001, "Neural pillar weights must sum to 1.0, got \(totalWeight)")
        if abs(totalWeight - 1.0) >= 0.001 {
            AppLogger.error("⚠️ [VALIDATION] Neural pillar weights sum to \(String(format: "%.3f", totalWeight)), expected 1.0", category: .neural)
        }
        
        // Calculate weighted score
        let rawScore = components.reduce(0) { $0 + ($1.value * $1.weight) }
        var clampedScore = clampToEnergyRange(rawScore)
        
        // ✅ NEW: Extended wakefulness penalty (adenosine accumulation)
        // Research: After 16-20 hours awake, neural resources are severely depleted due to adenosine accumulation
        // Caffeine can mask adenosine receptors (feels alert) but doesn't restore ATP/glycogen stores
        // This reflects biological reality: after extended wakefulness, neural capacity is reduced
        let wakeTime = userPreferencesManager.wakeTime
        let hoursAwake = calculateHoursAwake(currentTime: now, wakeTime: wakeTime)
        let wakefulnessPenalty = calculateExtendedWakefulnessPenalty(hoursAwake: hoursAwake)
        
        // Apply penalty (this reflects actual neural capacity after extended wakefulness)
        clampedScore -= wakefulnessPenalty
        clampedScore = max(0.5, clampedScore) // Minimum energy floor
        
        #if DEBUG
        if wakefulnessPenalty > 0 {
            AppLogger.debug("🧠 [Neural] Extended wakefulness penalty: -\(String(format: "%.2f", wakefulnessPenalty)) (\(String(format: "%.1f", hoursAwake))h awake, adenosine accumulation)", category: .neural)
        }
        #endif
        
        // Pre-bedtime wind-down (within 2 hours before bedtime)
        let targetSleepTime = userPreferencesManager.sleepTime
        let pastBedtimePenalty = calculatePastBedtimePenalty(currentTime: now, targetSleepTime: targetSleepTime)
        if pastBedtimePenalty == 0 {
            // ✅ NEW: Pre-bedtime wind-down (within 2 hours before bedtime)
            // Gradually reduce neural resources to prepare for sleep
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: now)
            let targetBedtime = calendar.date(bySettingHour: calendar.component(.hour, from: targetSleepTime),
                                             minute: calendar.component(.minute, from: targetSleepTime),
                                             second: 0, of: today) ?? today
            
            let hoursUntilBedtime = targetBedtime.timeIntervalSince(now) / 3600.0
            
            if hoursUntilBedtime > 0 && hoursUntilBedtime <= 2.0 {
                // Wind-down penalty: -0.5 to -1.5 as you approach bedtime
                let windDownPenalty = (2.0 - hoursUntilBedtime) / 2.0 * 1.5 // 0-1.5 penalty
                clampedScore -= windDownPenalty
                clampedScore = max(0.5, clampedScore)
                #if DEBUG
                AppLogger.debug("🧠 [Neural] Pre-bedtime wind-down penalty: -\(String(format: "%.2f", windDownPenalty)) (\(String(format: "%.1f", hoursUntilBedtime))h until bedtime)", category: .neural)
                #endif
            }
        }
        
        // ✅ Log component contributions for debugging
        let stimulantContribution = stimulantImpact.value * NeuralConstants.stimulantImpactWeight
        let focusCapacityContribution = focusCapacity.value * NeuralConstants.focusCapacityWeight
        let activeRecoveryContribution = activeRecovery.value * NeuralConstants.activeRecoveryWeight
        let exerciseContribution = exerciseImpact.value * NeuralConstants.exerciseImpactWeight
        AppLogger.debug("☕ [ENERGY_CACHE] [Neural] Component contributions: Coffee=\(String(format: "%.3f", stimulantContribution)) (\(String(format: "%.1f", NeuralConstants.stimulantImpactWeight * 100))% weight), FocusCapacity=\(String(format: "%.3f", focusCapacityContribution)) (\(String(format: "%.1f", NeuralConstants.focusCapacityWeight * 100))% weight), ActiveRecovery=\(String(format: "%.3f", activeRecoveryContribution)) (\(String(format: "%.1f", NeuralConstants.activeRecoveryWeight * 100))% weight), Exercise=\(String(format: "%.3f", exerciseContribution)) (\(String(format: "%.1f", NeuralConstants.exerciseImpactWeight * 100))% weight)", category: .neural)

        // Apply neural pillar weight
        let weightedContribution = clampedScore * EnergyPillar.neural.defaultWeight

        // Calculate confidence based on data availability
        let confidence = calculateConfidence(components: components)

        let processingTime = Date().timeIntervalSince(startTime) * 1000

        AppLogger.success("✅ [OUTPUT] Neural resources - Score: \(String(format: "%.2f", clampedScore)), Weighted: \(String(format: "%.3f", weightedContribution)), Confidence: \(String(format: "%.2f", confidence)) in \(String(format: "%.1f", processingTime))ms", category: .neural)

        return PillarScore(
            rawScore: clampedScore,
            weightedContribution: weightedContribution,
            components: components,
            confidence: confidence,
            calculationMethod: "NEURAL_RESOURCES_V2"
        )
    }

    // MARK: - Component Calculations

    /// Calculate current dopamine state based on Huberman Lab dynamics
    private func calculateDopamineState(at time: Date) async -> (value: Double, description: String) {
        do {
            let dopamineState = try await dopamineEstimator.estimateCurrentDopamineState(at: time)

            // Use the built-in dopamine score calculation
            let dopamineScore = dopamineState.calculateDopamineScore()
            let finalScore = clampToEnergyRange(dopamineScore)

            // Generate description based on phase
            let description: String
            switch dopamineState.currentPhase {
            case .peak:
                description = "Peak dopamine - optimal for challenging tasks"
            case .baseline:
                description = "Good dopamine baseline - ready for focused work"
            case .trough:
                description = "Dopamine trough - time for recovery activities"
            }

            return (finalScore, description)

        } catch {
            return (3.0, "Dopamine state estimation unavailable")
        }
    }

    /// Calculate current cognitive load
    private func calculateCognitiveLoad(for date: Date, currentTime: Date) async -> (value: Double, description: String) {
        do {
            let focusSessions = try await focusSessionService.getFocusSessions(for: date)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Cognitive load calculation: Found \(focusSessions.count) focus sessions today", category: .neural)

            // Calculate total focus time today
            let totalFocusMinutes = focusSessions.reduce(0) { $0 + Int($1.duration / 60) }
            let totalFocusHours = Double(totalFocusMinutes) / 60.0
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Total focus time: \(String(format: "%.1f", totalFocusHours)) hours (\(totalFocusMinutes) minutes)", category: .neural)

            // Calculate cognitive load score (inverse relationship)
            var loadScore: Double = 6.0

            if totalFocusHours >= NeuralConstants.cognitiveOverloadThreshold {
                loadScore = 1.5 // Severe overload
            } else if totalFocusHours >= 6.0 {
                loadScore = 2.5 // High load
            } else if totalFocusHours >= 4.0 {
                loadScore = 4.0 // Moderate load
            } else if totalFocusHours >= 2.0 {
                loadScore = 5.0 // Light load
            }
            // else: minimal load (6.0)

            // Adjust for recent session intensity
            let recentSessions = focusSessions.filter {
                currentTime.timeIntervalSince($0.startTime) <= 2 * 3600 // Last 2 hours
            }

            if !recentSessions.isEmpty {
                let recentIntensity = recentSessions.reduce(0) { $0 + $1.intensity } / Double(recentSessions.count)
                let intensityPenalty = (recentIntensity - 5.0) / 10.0 * 2.0 // Scale intensity penalty
                loadScore -= max(0, intensityPenalty)
            }

            // ✅ NEW: Penalty for focus blocks after bedtime
            let targetSleepTime = userPreferencesManager.sleepTime
            let sessionsAfterBedtime = focusSessions.filter { session in
                isPastBedtime(time: session.startTime, targetSleepTime: targetSleepTime)
            }
            
            // ✅ REMOVED: Past bedtime penalty for focus sessions - energy score reflects actual cognitive load
            // Focus sessions after bedtime DO consume neural resources (high energy), even if problematic for sleep
            // The problematic nature is tracked via sleep quality metrics, not energy score reduction

            let finalScore = clampToEnergyRange(loadScore)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Cognitive load score: \(String(format: "%.2f", finalScore)) (raw: \(String(format: "%.2f", loadScore)))", category: .neural)

            let description: String
            if totalFocusHours >= NeuralConstants.cognitiveOverloadThreshold {
                description = "Cognitive overload - neural resources depleted"
            } else if totalFocusHours >= 6.0 {
                description = "High cognitive load - consider taking breaks"
            } else if totalFocusHours >= 4.0 {
                description = "Moderate cognitive load - manageable workload"
            } else if totalFocusHours >= 2.0 {
                description = "Light cognitive load - capacity available"
            } else {
                description = "Minimal cognitive load - fresh neural resources"
            }

            return (finalScore, description)

        } catch {
            return (4.0, "Cognitive load assessment unavailable")
        }
    }

    /// Calculate current focus capacity
    private func calculateFocusCapacity(for date: Date, currentTime: Date) async -> (value: Double, description: String) {
        do {
            let focusSessions = try await focusSessionService.getFocusSessions(for: date)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Focus capacity calculation: Found \(focusSessions.count) focus sessions today", category: .neural)

            guard !focusSessions.isEmpty else {
                AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] No focus sessions → Full capacity (5.0)", category: .neural)
                return (5.0, "No focus sessions today - full capacity available")
            }

            // ✅ FIX: Calculate session performance metrics with duration weighting
            // Very short sessions (< 5 min) have minimal impact to prevent small test sessions from skewing results
            var performanceScores: [Double] = []
            var totalSessions = 0
            var totalWeightedDuration: Double = 0.0

            for session in focusSessions {
                let sessionDurationMinutes = session.duration / 60.0
                
                // ✅ FIX: Filter out very short sessions (< 5 minutes) - they're likely accidental or test sessions
                guard sessionDurationMinutes >= NeuralConstants.minFocusSessionDurationMinutes else {
                    AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Skipping focus session < \(NeuralConstants.minFocusSessionDurationMinutes) min (duration: \(String(format: "%.1f", sessionDurationMinutes)) min)", category: .neural)
                    continue
                }
                
                if session.completionRate > 0 {
                    // Weight performance by duration - longer sessions have more impact
                    let durationWeight = min(1.0, sessionDurationMinutes / 30.0) // Full weight at 30+ min
                    let performanceScore = session.completionRate * 6.0 * durationWeight
                    performanceScores.append(performanceScore)
                    totalWeightedDuration += sessionDurationMinutes * durationWeight
                    totalSessions += 1
                }
            }

            guard totalSessions > 0 else {
                AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] No valid focus sessions (all < \(NeuralConstants.minFocusSessionDurationMinutes) min) → Default capacity (4.0)", category: .neural)
                return (4.0, "No completed sessions to assess capacity")
            }

            // Calculate weighted average performance (weighted by duration)
            let totalPerformance = performanceScores.reduce(0, +)
            let averagePerformance = totalWeightedDuration > 0 ? totalPerformance / totalWeightedDuration * 30.0 : totalPerformance / Double(performanceScores.count)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Focus capacity: \(totalSessions) valid sessions (≥\(NeuralConstants.minFocusSessionDurationMinutes) min), weighted avg performance: \(String(format: "%.2f", averagePerformance)), total weighted duration: \(String(format: "%.1f", totalWeightedDuration)) min", category: .neural)

            // Adjust for session count (optimal is 2-4 sessions)
            var capacityScore = averagePerformance

            if totalSessions < 2 {
                capacityScore += 0.5 // Bonus for not overdoing it
            } else if totalSessions > NeuralConstants.maxFocusSessions {
                capacityScore -= 1.0 // Penalty for too many sessions
            } else if totalSessions == NeuralConstants.optimalFocusSessions {
                capacityScore += 0.3 // Bonus for optimal count
            }

            // Recent session performance weighs more heavily (only for valid sessions)
            let recentValidSessions = focusSessions.filter { session in
                let sessionDurationMinutes = session.duration / 60.0
                return sessionDurationMinutes >= NeuralConstants.minFocusSessionDurationMinutes &&
                       currentTime.timeIntervalSince(session.startTime) <= 4 * 3600 // Last 4 hours
            }

            if !recentValidSessions.isEmpty {
                // Weight recent performance by duration
                var recentWeightedPerformance: Double = 0.0
                var recentWeightedDuration: Double = 0.0
                
                for session in recentValidSessions {
                    let sessionDurationMinutes = session.duration / 60.0
                    let durationWeight = min(1.0, sessionDurationMinutes / 30.0)
                    recentWeightedPerformance += session.completionRate * durationWeight
                    recentWeightedDuration += sessionDurationMinutes * durationWeight
                }
                
                let recentPerformance = recentWeightedDuration > 0 ? 
                    recentWeightedPerformance / recentWeightedDuration * 30.0 : 
                    recentValidSessions.reduce(0) { $0 + $1.completionRate } / Double(recentValidSessions.count)
                
                let recentBonus = (recentPerformance - 0.7) * 1.5 // ✅ REDUCED: Less harsh penalty (was 2.0)
                capacityScore += recentBonus
                
                AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Recent sessions impact: \(recentValidSessions.count) sessions, weighted performance: \(String(format: "%.2f", recentPerformance)), bonus: \(String(format: "%.2f", recentBonus))", category: .neural)
            }

            let finalScore = clampToEnergyRange(capacityScore)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Focus capacity score: \(String(format: "%.2f", finalScore)) (raw: \(String(format: "%.2f", capacityScore)))", category: .neural)

            let description: String
            if averagePerformance >= 5.0 {
                description = "Excellent focus capacity - high performance sessions"
            } else if averagePerformance >= 4.0 {
                description = "Good focus capacity - solid performance"
            } else if averagePerformance >= 3.0 {
                description = "Moderate focus capacity - some difficulty maintaining attention"
            } else {
                description = "Poor focus capacity - consider optimizing environment"
            }

            return (finalScore, description)

        } catch {
            return (4.0, "Focus capacity assessment failed")
        }
    }

    /// Calculate passive recovery state (rest time since last focus session)
    private func calculatePassiveRecovery(for date: Date, currentTime: Date) async -> (value: Double, description: String) {
        do {
            let focusSessions = try await focusSessionService.getFocusSessions(for: date)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Passive recovery calculation: Found \(focusSessions.count) focus sessions today", category: .neural)

            // Calculate time since last intensive session
            guard let lastSession = focusSessions.last else {
                AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] No recent sessions → Fully recovered (6.0)", category: .neural)
                return (6.0, "No recent sessions - fully recovered")
            }

            let hoursSinceLastSession = currentTime.timeIntervalSince(lastSession.endTime) / 3600
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Hours since last session: \(String(format: "%.1f", hoursSinceLastSession)), intensity: \(String(format: "%.1f", lastSession.intensity))", category: .neural)

            var recoveryScore: Double = 3.0

            // Recovery score based on time elapsed and session intensity
            let lastSessionIntensity = lastSession.intensity
            let recoveryMultiplier = lastSessionIntensity / 10.0

            if hoursSinceLastSession >= NeuralConstants.dopamineRecoveryHours * recoveryMultiplier {
                recoveryScore = 6.0 // Fully recovered
            } else if hoursSinceLastSession >= NeuralConstants.dopamineRecoveryHours * 0.5 * recoveryMultiplier {
                recoveryScore = 4.5 // Partially recovered
            } else if hoursSinceLastSession >= 0.5 {
                recoveryScore = 3.0 // Early recovery
            } else {
                recoveryScore = 2.0 // Just finished session
            }

            // Bonus for mindfulness/meditation sessions (if tracked)
            let meditationSessions = focusSessions.filter { $0.type == .meditation }
            if !meditationSessions.isEmpty {
                recoveryScore += 0.5
            }

            // Check for break patterns
            let totalBreakTime = calculateBreakTime(focusSessions: focusSessions, currentTime: currentTime)
            if totalBreakTime >= 60 * 60 { // 1+ hours of breaks
                recoveryScore += 0.5
            }

            let finalScore = clampToEnergyRange(recoveryScore)
            
            AppLogger.debug("🧠 [ENERGY_CACHE] [Neural] Passive recovery score: \(String(format: "%.2f", finalScore)) (raw: \(String(format: "%.2f", recoveryScore)))", category: .neural)

            let description: String
            if hoursSinceLastSession >= NeuralConstants.dopamineRecoveryHours {
                description = "Fully recovered - neural resources restored"
            } else if hoursSinceLastSession >= 1.0 {
                description = "Partial recovery - some restoration complete"
            } else if hoursSinceLastSession >= 0.25 {
                description = "Early recovery phase - brief restoration"
            } else {
                description = "No recovery time - neural fatigue likely"
            }

            return (finalScore, description)

        } catch {
            return (4.0, "Neural recovery assessment unavailable")
        }
    }

    /// Calculate stimulant impact (caffeine, etc.)
    private func calculateStimulantImpact(at time: Date) async -> (value: Double, description: String) {
        let coffeeManager = CoffeeManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: time)
        let hour = calendar.component(.hour, from: time)

        // ✅ FIX: Filter coffee logs to only include logs up to simulated time
        // This ensures that when calculating for hour 2 (2 AM), we don't include coffee from hour 8 (8 AM)
        let todaysCoffee = coffeeManager.coffeeLogs.filter { 
            calendar.isDate($0.timestamp, inSameDayAs: today) && $0.timestamp <= time
        }
        
        guard !todaysCoffee.isEmpty else {
            // No coffee consumed today
            let baselineScore: Double = 4.0
            let description: String
            
            if hour >= 7 && hour <= 11 {
                description = "No caffeine yet - optimal window for first cup"
        } else if hour >= 15 && hour <= 17 {
                description = "No caffeine - consider afternoon boost if needed"
            } else if hour >= 18 {
                description = "No caffeine - good for evening recovery"
            } else {
                description = "No caffeine consumed today"
            }
            
            return (baselineScore, description)
        }
        
        // Calculate caffeine impact based on pharmacokinetics
        var totalCaffeineEffect: Double = 0.0
        var latestCoffeeHoursAgo: Double = 24.0
        var morningCoffeeCount = 0
        var afternoonCoffeeCount = 0
        var eveningCoffeeCount = 0
        
        for coffeeLog in todaysCoffee {
            let hoursSinceCoffee = time.timeIntervalSince(coffeeLog.timestamp) / 3600
            let coffeeHour = calendar.component(.hour, from: coffeeLog.timestamp)
            
            // Track timing distribution
            if coffeeHour >= 6 && coffeeHour <= 11 {
                morningCoffeeCount += 1
            } else if coffeeHour >= 12 && coffeeHour <= 15 {
                afternoonCoffeeCount += 1
            } else if coffeeHour >= 16 {
                eveningCoffeeCount += 1
            }
            
            latestCoffeeHoursAgo = min(latestCoffeeHoursAgo, hoursSinceCoffee)
            
            // Model caffeine curve with ~5 hour half-life
            if hoursSinceCoffee < 0 {
                continue // Skip future coffee (shouldn't happen)
            } else if hoursSinceCoffee < 0.5 {
                // Peak onset: 30 min
                totalCaffeineEffect += 1.5 * (hoursSinceCoffee / 0.5) // Ramp up
            } else if hoursSinceCoffee < 3.0 {
                // Peak effect: 30 min - 3 hours
                totalCaffeineEffect += 1.5
            } else if hoursSinceCoffee < 5.0 {
                // First half-life: 3-5 hours
                let decayFactor = (5.0 - hoursSinceCoffee) / 2.0 // Linear decay for simplicity
                totalCaffeineEffect += 1.5 * decayFactor
            } else if hoursSinceCoffee < 10.0 {
                // Second half-life: 5-10 hours
                let decayFactor = (10.0 - hoursSinceCoffee) / 5.0
                totalCaffeineEffect += 0.75 * decayFactor
            }
            // After 10 hours, negligible effect
        }

        // Calculate base score from caffeine effect
        // ✅ Coffee decay is already modeled in totalCaffeineEffect (5-hour half-life)
        var stimulantScore: Double = 4.0 + totalCaffeineEffect
        
        AppLogger.debug("☕ [ENERGY_CACHE] [Neural] Coffee impact calculation: \(todaysCoffee.count) cups today, totalCaffeineEffect: \(String(format: "%.2f", totalCaffeineEffect)), latestCoffeeHoursAgo: \(String(format: "%.1f", latestCoffeeHoursAgo))", category: .neural)
        
        // Apply modifiers based on timing and amount
        
        // Too much coffee penalty (>3 cups) - diminishing returns on alertness
        let totalCups = todaysCoffee.count
        if totalCups > 3 {
            stimulantScore -= Double(totalCups - 3) * 0.5 // Diminishing returns
        }
        
        // ✅ REMOVED: Evening coffee penalty - energy score reflects actual alertness
        // Evening coffee DOES increase alertness (high energy), but this is problematic for sleep
        // The problematic nature is shown via warnings/descriptions, not energy score reduction
        
        // Morning coffee bonus (optimal timing)
        if morningCoffeeCount > 0 && eveningCoffeeCount == 0 {
            stimulantScore += 0.3
        }
        
        // Clamp to valid range
        stimulantScore = clampToEnergyRange(stimulantScore)
        
        AppLogger.debug("☕ [ENERGY_CACHE] [Neural] Final stimulant score: \(String(format: "%.2f", stimulantScore)) (contributes \(String(format: "%.1f", stimulantScore * NeuralConstants.stimulantImpactWeight * 100))% to neural pillar)", category: .neural)
        
        // Generate description
        let description: String
        if totalCups == 0 {
            description = "No caffeine consumed today"
        } else if eveningCoffeeCount > 0 {
            description = "⚠️ Evening caffeine (\(eveningCoffeeCount) cup\(eveningCoffeeCount > 1 ? "s" : "")) - may disrupt sleep"
        } else if totalCups > 3 {
            description = "⚠️ High caffeine intake (\(totalCups) cups) - consider reducing"
        } else if latestCoffeeHoursAgo < 1 {
            description = "☕ Recent caffeine boost - peak energy window"
        } else if latestCoffeeHoursAgo < 3 {
            description = "☕ Active caffeine effect - sustained energy (\(Int(latestCoffeeHoursAgo))h ago)"
        } else if latestCoffeeHoursAgo < 6 {
            description = "☕ Declining caffeine effect (\(Int(latestCoffeeHoursAgo))h ago)"
        } else if morningCoffeeCount > 0 {
            description = "✅ Optimal morning caffeine (\(morningCoffeeCount) cup\(morningCoffeeCount > 1 ? "s" : "")) - well-timed"
        } else {
            description = "☕ \(totalCups) cup\(totalCups > 1 ? "s" : "") consumed today"
        }

        return (stimulantScore, description)
    }
    
    /// Calculate exercise impact on neural resources (BDNF, dopamine, neurotransmitters)
    /// - Parameter date: The date to calculate for
    /// - Parameter currentTime: Optional time to filter exercise data up to (for simulated calculations)
    private func calculateExerciseImpact(for date: Date, currentTime: Date? = nil) async -> (value: Double, description: String) {
        let time = currentTime ?? Date()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: time)
        
        // ✅ FIX: Filter exercise sessions by time instead of using rough estimation
        // Get exercise sessions from ExerciseTrackingManager and filter up to currentTime
        // This ensures accurate time decay: when calculating for hour 2 (2 AM), we don't include exercise from hour 8 (8 AM)
        let exerciseTrackingManager = ExerciseTrackingManager.shared
        let allSessions = exerciseTrackingManager.getAllSessions()
        
        // Filter sessions: same day and start time <= currentTime
        let sessionsUpToTime = allSessions.filter { session in
            calendar.isDate(session.startDate, inSameDayAs: today) && session.startDate <= time
        }
        
        // Calculate total exercise duration from filtered sessions
        let exerciseMinutes = sessionsUpToTime.reduce(0.0) { total, session in
            total + (session.duration / 60.0) // Convert seconds to minutes
        }
        
        var score: Double = 3.0 // Baseline (no exercise)
        
        // Exercise has powerful neuroplasticity and dopamine effects
        if exerciseMinutes >= NeuralConstants.optimalExerciseMinutes {
            score = 6.0 // Optimal BDNF boost
        } else if exerciseMinutes >= NeuralConstants.minExerciseMinutes {
            score = 5.0 // Good neurogenic effect
        } else if exerciseMinutes >= 10 {
            score = 4.0 // Moderate benefit
        } else if exerciseMinutes > 0 {
            score = 3.5 // Some movement
        } else {
            score = 2.5 // Sedentary (slight penalty)
        }
        
        // ✅ RESEARCH-BASED: Time-of-day bonus for exercise
        // Research: Morning exercise (2-6h after wake) has stronger BDNF and dopamine benefits
        // Apply bonus based on when exercise actually occurred, not just current time
        let wakeTime = userPreferencesManager.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        
        // Check if any exercise occurred in the optimal morning window (2-6 hours after wake)
        var hasMorningExercise = false
        var hasGoodMorningExercise = false
        
        for session in sessionsUpToTime {
            let sessionHour = calendar.component(.hour, from: session.startDate)
            var hoursAfterWake = sessionHour - wakeHour
            if hoursAfterWake < 0 { hoursAfterWake += 24 }
            
            if hoursAfterWake >= 2 && hoursAfterWake <= 6 {
                hasMorningExercise = true // Optimal window
            } else if hoursAfterWake >= 6 && hoursAfterWake <= 12 {
                hasGoodMorningExercise = true // Good window
            }
        }
        
        // Apply time-of-day bonus based on when exercise occurred
        if hasMorningExercise && exerciseMinutes > 0 {
            score += 0.5 // Strong morning exercise bonus (optimal BDNF window)
        } else if hasGoodMorningExercise && exerciseMinutes > 0 {
            score += 0.3 // Good morning exercise bonus
        }
        
        // ✅ REMOVED: Past bedtime penalty for exercise - energy score reflects actual BDNF/dopamine boost
        // Exercise after bedtime DOES provide neurological benefits (high energy), even if timing is suboptimal
        // The timing issue is tracked via sleep quality metrics, not energy score reduction
        
        let description: String
        let minutes = Int(exerciseMinutes)
        if minutes >= Int(NeuralConstants.optimalExerciseMinutes) {
            description = "💪 Excellent exercise (\(minutes)min) - optimal BDNF & dopamine boost"
        } else if minutes >= Int(NeuralConstants.minExerciseMinutes) {
            description = "💪 Good exercise (\(minutes)min) - supporting brain health"
        } else if minutes > 0 {
            description = "💪 Some movement (\(minutes)min) - aim for \(Int(NeuralConstants.minExerciseMinutes))+ min"
        } else {
            description = "⚠️ No exercise - missing neuroplastic & mood benefits"
        }
        
        return (clampToEnergyRange(score), description)
    }
    
    /// Calculate active recovery impact (meditation, breathing exercises, mindful walks)
    private func calculateActiveRecovery(for date: Date) async -> (value: Double, description: String) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        
        var totalRecoveryMinutes: Double = 0
        var meditationCount = 0
        var breathingCount = 0
        var walkCount = 0
        var totalRecoveryItemCount = 0 // Track total count of recovery items (sessions + focus blocks)
        
        // ✅ SOURCE 1: Recovery sessions from RecoveryTrackingService
        if let recoveryService = recoveryTrackingService {
            let allSessions = recoveryService.recoveryHistory
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Total recovery history: \(allSessions.count) sessions", category: .neural)
            
            // ✅ ENHANCED: Log all sessions with detailed filtering info
            let currentDateString = DateFormatter.localizedString(from: today, dateStyle: .short, timeStyle: .none)
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Filtering for today: \(currentDateString)", category: .neural)
            
            for (index, session) in allSessions.enumerated() {
                let sessionDateString = DateFormatter.localizedString(from: session.suggestedAt, dateStyle: .short, timeStyle: .none)
                let isSameDay = calendar.isDate(session.suggestedAt, inSameDayAs: today)
                let isCompleted = (session.userResponse == .started || session.userResponse == .completed)
                let activityName = session.selectedActivity?.name ?? "No activity selected"
                let response = session.userResponse.rawValue
                let duration = (session.actualDuration ?? session.suggestedDuration) / 60
                
                AppLogger.debug("🧘 [Neural] [ActiveRecovery] Session \(index + 1): date=\(sessionDateString) (sameDay: \(isSameDay)), response=\(response) (completed: \(isCompleted)), activity=\(activityName), duration=\(String(format: "%.1f", duration))min → INCLUDED: \(isSameDay && isCompleted)", category: .neural)
            }
            
            let todaySessions = allSessions.filter { session in
                let isSameDay = calendar.isDate(session.suggestedAt, inSameDayAs: today)
                let isCompleted = (session.userResponse == .started || session.userResponse == .completed)
                return isSameDay && isCompleted
            }
            
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Today's sessions: \(todaySessions.count) (filtered from \(allSessions.count) total)", category: .neural)
            
            // Log session details for debugging
            for (index, session) in todaySessions.enumerated() {
                let duration = (session.actualDuration ?? session.suggestedDuration) / 60
                let activityName = session.selectedActivity?.name ?? "Unknown"
                let response = session.userResponse.rawValue
                AppLogger.debug("🧘 [Neural] [ActiveRecovery] ✅ INCLUDED Session \(index + 1): \(activityName), duration: \(String(format: "%.1f", duration))min, response: \(response), suggestedAt: \(DateFormatter.localizedString(from: session.suggestedAt, dateStyle: .none, timeStyle: .short))", category: .neural)
            }
            
            for session in todaySessions {
                let duration = (session.actualDuration ?? session.suggestedDuration) / 60
                totalRecoveryMinutes += duration
                totalRecoveryItemCount += 1
                
                // Count by type based on activity name
                if let activityName = session.selectedActivity?.name.lowercased() {
                    if activityName.contains("meditat") {
                        meditationCount += 1
                    } else if activityName.contains("breath") {
                        breathingCount += 1
                    } else if activityName.contains("walk") {
                        walkCount += 1
                    }
                    // Stretching/yoga also counts toward total time but not specific categories
                }
            }
        }
        
        // ✅ SOURCE 2: Recovery focus blocks from FocusBlockManager (created directly, not through RecoverySessionView)
        if let focusBlockManager = focusBlockManager {
            let todayRecoveryBlocks = focusBlockManager.focusBlocks.filter { block in
                let isSameDay = calendar.isDate(block.startTime, inSameDayAs: today)
                let isRecovery = block.type == .recovery
                let isActiveOrCompleted = block.status == .active || block.status == .completed
                return isSameDay && isRecovery && isActiveOrCompleted
            }
            
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Recovery focus blocks: \(todayRecoveryBlocks.count) (from FocusBlockManager)", category: .neural)
            
            for (index, block) in todayRecoveryBlocks.enumerated() {
                let duration = (block.actualDuration ?? block.duration) / 60
                totalRecoveryMinutes += duration
                totalRecoveryItemCount += 1
                
                // Extract activity type from block title
                let titleLower = block.title.lowercased()
                if titleLower.contains("meditat") {
                    meditationCount += 1
                } else if titleLower.contains("breath") {
                    breathingCount += 1
                } else if titleLower.contains("walk") {
                    walkCount += 1
                }
                
                AppLogger.debug("🧘 [Neural] [ActiveRecovery] ✅ INCLUDED Focus Block \(index + 1): \(block.title), duration: \(String(format: "%.1f", duration))min, status: \(block.status)", category: .neural)
            }
        }
        
        AppLogger.debug("🧘 [Neural] [ActiveRecovery] Total recovery minutes: \(String(format: "%.1f", totalRecoveryMinutes)), Types: Meditation=\(meditationCount), Breathing=\(breathingCount), Walk=\(walkCount)", category: .neural)
        
        // Calculate score based on total recovery time
        let baseScore: Double
        if totalRecoveryMinutes >= NeuralConstants.optimalRecoveryMinutes {
            baseScore = 6.0 // Optimal recovery
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Score: 6.0 (Optimal - \(String(format: "%.1f", totalRecoveryMinutes))min >= \(NeuralConstants.optimalRecoveryMinutes)min)", category: .neural)
        } else if totalRecoveryMinutes >= NeuralConstants.minRecoveryMinutes {
            baseScore = 5.0 // Good recovery
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Score: 5.0 (Good - \(String(format: "%.1f", totalRecoveryMinutes))min >= \(NeuralConstants.minRecoveryMinutes)min)", category: .neural)
        } else if totalRecoveryMinutes >= 5 {
            baseScore = 4.0 // Moderate recovery
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Score: 4.0 (Moderate - \(String(format: "%.1f", totalRecoveryMinutes))min >= 5min)", category: .neural)
        } else if totalRecoveryMinutes > 0 {
            baseScore = 3.5 // Some recovery
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Score: 3.5 (Some recovery - \(String(format: "%.1f", totalRecoveryMinutes))min > 0)", category: .neural)
        } else {
            baseScore = 3.0 // No active recovery
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Score: 3.0 (Baseline - no recovery sessions found)", category: .neural)
        }
        
        var score = baseScore
        
        // ✅ NEW: Penalty for recovery activities after bedtime (should be sleeping instead)
        let targetSleepTime = userPreferencesManager.sleepTime
        
        // Check both recovery sessions and focus blocks for bedtime violations
        var recoveryItemsAfterBedtime: Int = 0
        if let recoveryService = recoveryTrackingService {
            let todaySessions = recoveryService.recoveryHistory.filter { session in
                let isSameDay = calendar.isDate(session.suggestedAt, inSameDayAs: today)
                let isCompleted = (session.userResponse == .started || session.userResponse == .completed)
                return isSameDay && isCompleted
            }
            recoveryItemsAfterBedtime += todaySessions.filter { session in
                isPastBedtime(time: session.suggestedAt, targetSleepTime: targetSleepTime)
            }.count
        }
        
        if let focusBlockManager = focusBlockManager {
            let todayRecoveryBlocks = focusBlockManager.focusBlocks.filter { block in
                let isSameDay = calendar.isDate(block.startTime, inSameDayAs: today)
                let isRecovery = block.type == .recovery
                let isActiveOrCompleted = block.status == .active || block.status == .completed
                return isSameDay && isRecovery && isActiveOrCompleted
            }
            recoveryItemsAfterBedtime += todayRecoveryBlocks.filter { block in
                isPastBedtime(time: block.startTime, targetSleepTime: targetSleepTime)
            }.count
        }
        
        // ✅ REMOVED: Past bedtime penalty for recovery items - energy score reflects actual recovery state
        // Recovery activities after bedtime DO provide neural benefits, even if timing is suboptimal
        // The timing issue is tracked via sleep quality metrics, not energy score reduction
        
        // Bonus for variety (meditation + breathing or walk)
        var varietyBonus: Double = 0.0
        if (meditationCount > 0 && breathingCount > 0) || (meditationCount > 0 && walkCount > 0) {
            varietyBonus = 0.3
            score += varietyBonus
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Variety bonus: +\(String(format: "%.2f", varietyBonus)) (multiple recovery types)", category: .neural)
        }
        
        // Bonus for consistency (multiple sessions)
        var consistencyBonus: Double = 0.0
        if totalRecoveryItemCount >= 3 {
            consistencyBonus = 0.2
            score += consistencyBonus
            AppLogger.debug("🧘 [Neural] [ActiveRecovery] Consistency bonus: +\(String(format: "%.2f", consistencyBonus)) (\(totalRecoveryItemCount) items >= 3)", category: .neural)
        }
        
        AppLogger.debug("🧘 [Neural] [ActiveRecovery] Final score calculation: base=\(String(format: "%.2f", baseScore)) + variety=\(String(format: "%.2f", varietyBonus)) + consistency=\(String(format: "%.2f", consistencyBonus)) = \(String(format: "%.2f", score))", category: .neural)
        
        let description: String
        let minutes = Int(totalRecoveryMinutes)
        if minutes >= Int(NeuralConstants.optimalRecoveryMinutes) {
            description = "🧘 Excellent recovery (\(minutes)min, \(totalRecoveryItemCount) items) - optimal stress management"
        } else if minutes >= Int(NeuralConstants.minRecoveryMinutes) {
            description = "🧘 Good recovery (\(minutes)min) - supporting parasympathetic activation"
        } else if minutes > 0 {
            description = "🧘 Some recovery (\(minutes)min) - aim for \(Int(NeuralConstants.minRecoveryMinutes))+ min"
        } else {
            description = "⚠️ No active recovery - missing stress management & HRV benefits"
        }
        
        return (clampToEnergyRange(score), description)
    }

    // MARK: - Helper Methods

    /// Calculate total break time between focus sessions
    private func calculateBreakTime(focusSessions: [FocusSession], currentTime: Date) -> TimeInterval {
        guard focusSessions.count > 1 else { return 0 }

        var totalBreakTime: TimeInterval = 0
        let sortedSessions = focusSessions.sorted { $0.startTime < $1.startTime }

        for i in 1..<sortedSessions.count {
            let previousSession = sortedSessions[i - 1]
            let currentSession = sortedSessions[i]
            let breakDuration = currentSession.startTime.timeIntervalSince(previousSession.endTime)

            if breakDuration > 0 {
                totalBreakTime += breakDuration
            }
        }

        // Add break time from last session to now
        if let lastSession = sortedSessions.last {
            let finalBreak = currentTime.timeIntervalSince(lastSession.endTime)
            if finalBreak > 0 {
                totalBreakTime += finalBreak
            }
        }

        return totalBreakTime
    }

    /// Calculate confidence based on data availability
    private func calculateConfidence(components: [ComponentScore]) -> Double {
        var confidence: Double = 0.3 // Base confidence

        // Dopamine state estimation
        if let dopamineComponent = components.first(where: { $0.name == "dopamine_state" }),
           dopamineComponent.value > 0 {
            confidence += 0.3
        }

        // Focus session data
        if let focusComponent = components.first(where: { $0.name == "focus_capacity" }),
           focusComponent.value > 0 {
            confidence += 0.3
        }

        // Cognitive load assessment
        if let loadComponent = components.first(where: { $0.name == "cognitive_load" }),
           loadComponent.value > 0 {
            confidence += 0.1
        }

        return min(confidence, 1.0)
    }
}

// MARK: - Extensions

extension NeuralResourceCalculator {
    /// Generate neural resource insights
    func generateNeuralInsights(from pillarScore: PillarScore) -> [LightExposureInsight] {
        var insights: [LightExposureInsight] = []

        // Dopamine state insights
        if let dopamineComponent = pillarScore.getComponent("dopamine_state") {
            if dopamineComponent.value < 3.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .improvement,
                    title: "Dopamine Recovery Needed",
                    description: "Your dopamine levels are low. Consider easier tasks or taking a break.",
                    actionText: "Take a 15-minute break or do light activity",
                    priority: 2
                ))
            } else if dopamineComponent.value >= 5.5 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .positive,
                    title: "Peak Dopamine State!",
                    description: "Your dopamine is at peak levels - perfect for challenging tasks.",
                    actionText: "Tackle your most difficult task now",
                    priority: 1
                ))
            }
        }

        // Cognitive load insights
        if let loadComponent = pillarScore.getComponent("cognitive_load") {
            if loadComponent.value < 2.5 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .warning,
                    title: "Cognitive Overload Detected",
                    description: "You've been doing intense cognitive work. Neural fatigue is likely.",
                    actionText: "Take a longer break or switch to easy tasks",
                    priority: 1
                ))
            }
        }

        // Focus capacity insights
        if let capacityComponent = pillarScore.getComponent("focus_capacity") {
            if capacityComponent.value >= 5.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .positive,
                    title: "Excellent Focus Performance!",
                    description: "Your focus sessions are highly productive. Great work!",
                    actionText: nil,
                    priority: 5
                ))
            } else if capacityComponent.value < 3.0 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .improvement,
                    title: "Focus Capacity Low",
                    description: "Consider optimizing your environment or taking a break.",
                    actionText: "Try changing location or reducing distractions",
                    priority: 2
                ))
            }
        }

        return insights
    }
    
    // MARK: - Extended Wakefulness (Adenosine Accumulation)
    
    /// Calculate hours awake since wake time
    private func calculateHoursAwake(currentTime: Date, wakeTime: Date) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: wakeTime)
        let wakeMinute = calendar.component(.minute, from: wakeTime)
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        
        // Calculate precise hours awake (including minutes)
        let wakeTimeOfDay = Double(wakeHour) + Double(wakeMinute) / 60.0
        let currentTimeOfDay = Double(currentHour) + Double(currentMinute) / 60.0
        
        var hoursAwake = currentTimeOfDay - wakeTimeOfDay
        if hoursAwake < 0 {
            hoursAwake += 24.0 // Crossed midnight
        }
        
        return hoursAwake
    }
    
    /// Calculate extended wakefulness penalty based on adenosine accumulation
    /// 
    /// Research-based model:
    /// - 0-12h: Normal wake window, minimal adenosine accumulation
    /// - 12-16h: Moderate adenosine accumulation, increased sleep pressure
    /// - 16-18h: Significant neural depletion (cognitive decline measurable)
    /// - 18-20h: Severe depletion (comparable to alcohol intoxication)
    /// - 20+h: Extreme depletion (even caffeine can't fully counteract)
    ///
    /// Note: Caffeine can mask adenosine receptors (feels alert) but doesn't restore
    /// ATP/glycogen stores. The underlying energy depletion persists.
    private func calculateExtendedWakefulnessPenalty(hoursAwake: Double) -> Double {
        switch hoursAwake {
        case 0..<12:
            return 0.0  // Normal wake window, minimal adenosine
        case 12..<14:
            return 0.3  // Moderate adenosine accumulation begins
        case 14..<16:
            return 0.8  // Increased sleep pressure
        case 16..<18:
            return 1.8  // Significant neural depletion (research shows cognitive decline)
        case 18..<20:
            return 2.8  // Severe depletion (comparable to alcohol intoxication)
        default:
            return 3.8  // Extreme depletion (20+ hours awake)
        }
    }
}

// MARK: - Supporting Types

/// Focus session data for neural calculations
struct FocusSession {
    let id: UUID
    let startTime: Date
    let endTime: Date
    let duration: TimeInterval
    let type: FocusSessionType
    let intensity: Double // 1-10 scale
    let completionRate: Double // 0-1 scale
    let breaksTaken: Int
    let distractions: Int
}

enum FocusSessionType: String, CaseIterable {
    case deepWork = "deep_work"
    case writing = "writing"
    case coding = "coding"
    case reading = "reading"
    case planning = "planning"
    case meditation = "meditation"
    case creative = "creative"
    case learning = "learning"
}