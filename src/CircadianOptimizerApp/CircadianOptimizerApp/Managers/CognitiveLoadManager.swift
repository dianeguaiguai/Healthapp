import SwiftUI
import Foundation

// MARK: - Cognitive Load Manager

/// Manages neural resource state tracking with cognitive load, attention fatigue, and circadian modulation
/// Enhanced version of AttentionFatigueManager with neural resource management
class CognitiveLoadManager: ObservableObject {
    static let shared = CognitiveLoadManager()
    
    @Published var currentState: CognitiveLoadState
    
    private let saveKey = "cognitiveLoadState.v1"
    private let legacySaveKey = "attentionFatigueState.v1"  // For migration
    
    // MARK: - Dependencies
    
    private let userPreferencesManager: UserPreferencesManager
    private let dopamineManager: DopamineManager?
    private let circadianAlignmentManager: CircadianAlignmentManager?
    private var adaptiveLearningEngine: AdaptiveCrossTalkLearningEngine?
    
    // MARK: - Configuration
    
    private struct CognitiveConstants {
        static let sessionFatigueRate: Double = 0.15      // Per session fatigue
        static let maxSessionFatigue: Double = 0.8
        static let timeFatigueRate: Double = 1.0 / 120.0   // Per minute (2h = 60%)
        static let maxTimeFatigue: Double = 0.6
        static let flowStateThreshold: Double = 0.3        // Low fatigue + high capacity
        static let contextSwitchPenalty: Double = 0.2      // Per switch
    }
    
    // MARK: - Initialization
    
    private init(
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared,
        dopamineManager: DopamineManager? = nil,
        circadianAlignmentManager: CircadianAlignmentManager? = nil
    ) {
        self.userPreferencesManager = userPreferencesManager
        self.dopamineManager = dopamineManager
        self.circadianAlignmentManager = circadianAlignmentManager
        
        // Initialize state
        self.currentState = CognitiveLoadState(
            attentionFatigue: 0.0,
            cognitiveCapacity: 0.75,  // Default capacity
            taskComplexity: 0.5,
            flowStateActive: false,
            contextSwitchingPenalty: 0.0,
            timeInCurrentTask: 0.0
        )
        
        loadState()
        checkDailyReset()
    }
    
    // MARK: - Public API
    
    /// Update cognitive load after a focus session completes
    func updateAfterSession(focusBlock: FocusBlock) {
        // Update attention fatigue (legacy calculation)
        let attentionFatigue = calculateAttentionFatigue(
            sessionCount: getTotalSessions(),
            timeSinceBreak: getTimeSinceLastBreak()
        )
        
        // Calculate cognitive capacity (circadian-adjusted)
        let cognitiveCapacity = calculateCognitiveCapacity()
        
        // Detect flow state
        let flowStateActive = detectFlowState(
            attentionFatigue: attentionFatigue,
            cognitiveCapacity: cognitiveCapacity,
            focusBlock: focusBlock
        )
        
        // Update context switching penalty
        let contextPenalty = calculateContextSwitchingPenalty()
        
        // Update state
        currentState = CognitiveLoadState(
            attentionFatigue: attentionFatigue,
            cognitiveCapacity: cognitiveCapacity,
            taskComplexity: estimateTaskComplexity(focusBlock.type),
            flowStateActive: flowStateActive,
            contextSwitchingPenalty: contextPenalty,
            timeInCurrentTask: focusBlock.duration
        )
        
        saveState()
        
        AppLogger.debug(
            "🧠 Updated cognitive load: fatigue=\(String(format: "%.2f", attentionFatigue)), " +
            "capacity=\(String(format: "%.2f", cognitiveCapacity)), " +
            "flow=\(flowStateActive)",
            category: .energy
        )
    }
    
    /// Record when user takes a break to reduce cognitive load
    func recordBreak(duration: TimeInterval) {
        // Break reduces attention fatigue
        let breakMinutes = duration / 60.0
        let fatigueReduction = min(breakMinutes / 30.0, 0.5)  // Max 50% reduction for 30min break
        
        let newFatigue = max(0.0, currentState.attentionFatigue - fatigueReduction)
        
        currentState = CognitiveLoadState(
            attentionFatigue: newFatigue,
            cognitiveCapacity: currentState.cognitiveCapacity,
            taskComplexity: currentState.taskComplexity,
            flowStateActive: currentState.flowStateActive,
            contextSwitchingPenalty: max(0.0, currentState.contextSwitchingPenalty - 0.1),
            timeInCurrentTask: 0.0  // Reset time in task
        )
        
        saveState()
        
        AppLogger.debug(
            "🌱 Recorded break of \(Int(breakMinutes)) minutes, " +
            "fatigue now: \(String(format: "%.2f", newFatigue))",
            category: .energy
        )
    }
    
    /// Record task switching for penalty calculation
    func recordTaskSwitch(from: String, to: String) {
        let currentPenalty = currentState.contextSwitchingPenalty
        let newPenalty = min(1.0, currentPenalty + CognitiveConstants.contextSwitchPenalty)
        
        currentState = CognitiveLoadState(
            attentionFatigue: currentState.attentionFatigue,
            cognitiveCapacity: currentState.cognitiveCapacity,
            taskComplexity: currentState.taskComplexity,
            flowStateActive: false,  // Switching breaks flow
            contextSwitchingPenalty: newPenalty,
            timeInCurrentTask: 0.0  // Reset time
        )
        
        saveState()
    }
    
    /// Calculate current neural resource score (0-6 energy range)
    func calculateNeuralResourceScore() -> Double {
        return currentState.calculateNeuralResourceScore()
    }
    
    /// Get neural resource availability as energy factor
    func getNeuralResourceEnergyImpact() -> Double {
        // Convert to 0-1 scale for energy impact
        let score = calculateNeuralResourceScore()
        return (score - 1.0) / 5.0  // Map 1-6 to 0-1
    }
    
    /// Check if current state is optimal for deep work
    func isOptimalForDeepWork() -> Bool {
        return currentState.isOptimalForDeepWork
    }
    
    /// Get current cognitive load level
    func getCurrentCognitiveLoad() -> CognitiveLoadLevel {
        let totalLoad = currentState.attentionFatigue + 
                       (1.0 - currentState.cognitiveCapacity) + 
                       currentState.contextSwitchingPenalty
        
        if totalLoad < 0.3 {
            return .minimal
        } else if totalLoad < 0.5 {
            return .light
        } else if totalLoad < 0.7 {
            return .moderate
        } else if totalLoad < 0.9 {
            return .heavy
        } else {
            return .extreme
        }
    }
    
    // MARK: - Private Methods
    
    /// Calculate attention fatigue from sessions and time
    private func calculateAttentionFatigue(sessionCount: Int, timeSinceBreak: TimeInterval) -> Double {
        // Session-based fatigue
        let sessionFatigue = min(Double(sessionCount) * CognitiveConstants.sessionFatigueRate, 
                                 CognitiveConstants.maxSessionFatigue)
        
        // Time-based fatigue
        let timeFatigue = min(timeSinceBreak / 60.0 * CognitiveConstants.timeFatigueRate,
                             CognitiveConstants.maxTimeFatigue)
        
        return min(sessionFatigue + timeFatigue, 1.0)
    }
    
    /// Calculate cognitive capacity (circadian-adjusted)
    private func calculateCognitiveCapacity() -> Double {
        // Base capacity
        var capacity: Double = 0.75
        
        // Adjust for time of day (circadian rhythm)
        let hour = Calendar.current.component(.hour, from: Date())
        
        // Peak cognitive hours: 9-11 AM and 2-4 PM
        if (9...11).contains(hour) || (14...16).contains(hour) {
            capacity = 0.9  // Peak capacity
        } else if (6...8).contains(hour) || (17...19).contains(hour) {
            capacity = 0.8  // Good capacity
        } else if (20...22).contains(hour) {
            capacity = 0.6  // Reduced capacity
        } else {
            capacity = 0.5  // Low capacity (late night/early morning)
        }
        
        // Adjust for circadian alignment if available
        if let alignment = circadianAlignmentManager?.currentAlignment {
            let alignmentFactor = EnergyScoringEngine.convertEnergyScoreToProgress(alignment.alignmentScore)
            capacity = capacity * (0.7 + alignmentFactor * 0.3)  // 10-30% adjustment
        }
        
        return min(max(capacity, 0.0), 1.0)
    }
    
    /// Detect flow state (deep work state)
    private func detectFlowState(
        attentionFatigue: Double,
        cognitiveCapacity: Double,
        focusBlock: FocusBlock
    ) -> Bool {
        // Flow state: low fatigue + high capacity + sufficient time in task
        let timeInTask = focusBlock.duration / 3600.0  // Hours
        
        return attentionFatigue < CognitiveConstants.flowStateThreshold &&
               cognitiveCapacity > 0.7 &&
               timeInTask >= 0.5 &&  // At least 30 minutes
               currentState.contextSwitchingPenalty < 0.2
    }
    
    /// Calculate context switching penalty
    private func calculateContextSwitchingPenalty() -> Double {
        // Penalty decays over time
        let hoursSinceLastSwitch = currentState.timeInCurrentTask / 3600.0
        
        if hoursSinceLastSwitch >= 1.0 {
            // Penalty fully decayed after 1 hour
            return max(0.0, currentState.contextSwitchingPenalty - 0.1)
        } else {
            // Gradual decay
            return currentState.contextSwitchingPenalty * (1.0 - hoursSinceLastSwitch)
        }
    }
    
    /// Estimate task complexity from activity type
    private func estimateTaskComplexity(_ activityType: FocusBlockType) -> Double {
        switch activityType {
        case .deepWork, .creative:
            return 0.8  // High complexity
        case .learning:
            return 0.6  // Moderate complexity
        case .admin, .meeting:
            return 0.4  // Lower complexity
        default:
            return 0.5  // Default complexity
        }
    }
    
    /// Get total sessions today (for migration from legacy)
    private func getTotalSessions() -> Int {
        // This would come from FocusBlockManager in real implementation
        // For now, estimate from current state
        return Int(currentState.attentionFatigue / CognitiveConstants.sessionFatigueRate)
    }
    
    /// Get time since last break (for migration from legacy)
    private func getTimeSinceLastBreak() -> TimeInterval {
        // Estimate from attention fatigue
        return currentState.attentionFatigue / CognitiveConstants.timeFatigueRate * 60.0
    }
    
    /// Check and perform daily reset
    private func checkDailyReset() {
        let calendar = Calendar.current
        let lastUpdate = UserDefaults.standard.object(forKey: "cognitiveLoadLastUpdate") as? Date ?? Date()
        
        if !calendar.isDate(lastUpdate, inSameDayAs: Date()) {
            // New day - reset state
            currentState = CognitiveLoadState(
                attentionFatigue: 0.0,
                cognitiveCapacity: calculateCognitiveCapacity(),
                taskComplexity: 0.5,
                flowStateActive: false,
                contextSwitchingPenalty: 0.0,
                timeInCurrentTask: 0.0
            )
            
            saveState()
            UserDefaults.standard.set(Date(), forKey: "cognitiveLoadLastUpdate")
            
            AppLogger.info("🗓️ Daily cognitive load reset", category: .energy)
        }
    }
    
    /// Save state to UserDefaults
    private func saveState() {
        if let encoded = try? JSONEncoder().encode(currentState) {
            UserDefaults.standard.set(encoded, forKey: saveKey)
        }
    }
    
    /// Load state from UserDefaults (with legacy migration)
    private func loadState() {
        // Try to load new format first
        if let data = UserDefaults.standard.data(forKey: saveKey),
           let decoded = try? JSONDecoder().decode(CognitiveLoadState.self, from: data) {
            currentState = decoded
            return
        }
        
        // Migrate from legacy AttentionFatigueState
        if let legacyData = UserDefaults.standard.data(forKey: legacySaveKey),
           let legacyState = try? JSONDecoder().decode(AttentionFatigueState.self, from: legacyData) {
            // Convert legacy state to new format
            let attentionFatigue = legacyState.currentFatigue
            let cognitiveCapacity = calculateCognitiveCapacity()
            
            currentState = CognitiveLoadState(
                attentionFatigue: attentionFatigue,
                cognitiveCapacity: cognitiveCapacity,
                taskComplexity: 0.5,
                flowStateActive: false,
                contextSwitchingPenalty: Double(legacyState.recentSwitches) * CognitiveConstants.contextSwitchPenalty,
                timeInCurrentTask: Double(legacyState.timeSinceLastBreak) * 60.0
            )
            
            saveState()
            AppLogger.info("🔄 Migrated from AttentionFatigueState to CognitiveLoadState", category: .energy)
        }
    }
    
    // MARK: - Cross-Talk Learning Integration
    
    /// Set adaptive learning engine for cross-talk integration
    func setAdaptiveLearningEngine(_ engine: AdaptiveCrossTalkLearningEngine) {
        self.adaptiveLearningEngine = engine
    }
    
    /// Get neural resource score for cross-talk calculations (with learned weights)
    func getNeuralResourceForCrossTalk() -> Double {
        let baseScore = calculateNeuralResourceScore()
        
        // Apply learned cross-talk weights if available
        if let weights = adaptiveLearningEngine?.getCurrentWeights() {
            // Neural-circadian cross-talk weight affects neural contribution
            return baseScore * (0.8 + weights.neuralCircadianWeight * 0.2)
        }
        
        return baseScore
    }
    
    /// Record neural resource state for learning feedback
    func recordForLearning(at time: Date, actualEnergy: Double?) {
        guard let actualEnergy = actualEnergy else { return }
        
        AppLogger.debug(
            "📊 Neural learning: score=\(String(format: "%.2f", calculateNeuralResourceScore())), " +
            "actual=\(String(format: "%.2f", actualEnergy))",
            category: .energy
        )
    }
}

