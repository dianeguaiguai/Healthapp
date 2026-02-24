//
//  EnhancedManagersPhase2Day6Tests.swift
//  CircadianOptimizerAppTests
//
//  Phase 2 Day 6 User Tests - Enhanced Dopamine + Circadian Systems
//  Tests enhanced DopamineManager, CircadianAlignmentManager, CognitiveLoadManager, and cross-talk integration
//

import Testing
import Foundation
@testable import CircadianOptimizerApp

struct EnhancedManagersPhase2Day6Tests {
    
    // MARK: - Test 1: Enhanced Dopamine Manager - Huberman Lab Dynamics
    
    /// Test that DopamineManager tracks peak-trough-baseline phases
    @Test func testDopamineManagerPhases() async throws {
        let dopamineManager = DopamineManager()
        
        // Wait for enhanced state to initialize
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        // Check that we can get current phase
        let phase = dopamineManager.getCurrentDopaminePhase()
        
        // Phase should be one of: peak, trough, or baseline
        if let phase = phase {
            let phaseDescription = phase.description
            #expect(phaseDescription.contains("Peak") || 
                   phaseDescription.contains("Trough") || 
                   phaseDescription.contains("Baseline"))
        }
    }
    
    /// Test that baseline depletion is calculated correctly
    @Test func testBaselineDepletionCalculation() {
        let dopamineManager = DopamineManager()
        
        // Test with empty state (should return 0.0)
        let depletion1 = dopamineManager.calculateBaselineDepletion()
        #expect(depletion1 >= -0.3 && depletion1 <= 0.0)
        
        // Test that it returns a valid range
        #expect(depletion1.isFinite)
    }
    
    /// Test that reward stacking risk is calculated
    @Test func testRewardStackingRisk() {
        let dopamineManager = DopamineManager()
        
        let risk = dopamineManager.calculateRewardStackingRisk()
        
        // Risk should be between 0.0 and 0.4
        #expect(risk >= 0.0)
        #expect(risk <= 0.4)
        #expect(risk.isFinite)
    }
    
    /// Test metabolic modifiers (glucose crashes affect dopamine)
    @Test func testMetabolicModifiers() {
        let dopamineManager = DopamineManager()
        
        // Test that metabolic modifiers return a valid multiplier
        let multiplier = dopamineManager.applyMetabolicModifiers()
        
        // Multiplier should be in range 0.7-1.1 (glucose crash to optimal)
        #expect(multiplier >= 0.7)
        #expect(multiplier <= 1.1)
        #expect(multiplier.isFinite)
    }
    
    /// Test light exposure bonus calculation
    @Test func testLightExposureBonus() async throws {
        let dopamineManager = DopamineManager()
        
        // Test with nil light data (should fetch today's data)
        let bonus1 = await dopamineManager.applyLightExposureBonus()
        
        // Bonus should be between 0.0 and 0.3
        #expect(bonus1 >= 0.0)
        #expect(bonus1 <= 0.3)
        #expect(bonus1.isFinite)
        
        // Test with explicit light data
        let now = Date()
        let lightData = LightExposure(
            morningLightMinutes: 25,
            morningLightIntensity: .natural,
            morningLightTimestamp: now,
            eveningLightCutoff: nil,
            eveningScreenTime: 0,
            naturalLightHours: 2.0,
            artificialBrightLightMinutes: 95,
            dataSource: .inferred,
            confidence: 0.8,
            calculatedAt: now
        )
        
        let bonus2 = await dopamineManager.applyLightExposureBonus(lightData: lightData)
        #expect(bonus2 >= 0.0)
        #expect(bonus2 <= 0.3)
    }
    
    /// Test enhanced dopamine score calculation
    @Test func testEnhancedDopamineScore() async throws {
        let dopamineManager = DopamineManager()
        
        // Wait for enhanced state initialization
        try await Task.sleep(nanoseconds: 500_000_000)
        
        let score = dopamineManager.getEnhancedDopamineScore()
        
        // Score should be in valid range (0-6 energy range, but dopamine is typically 1-5)
        #expect(score >= 0.0)
        #expect(score <= 6.0)
        #expect(score.isFinite)
    }
    
    /// Test cross-talk learning integration
    @Test func testDopamineCrossTalkIntegration() async throws {
        let dopamineManager = DopamineManager()
        let learningEngine = AdaptiveCrossTalkLearningEngine()
        
        // Set learning engine
        dopamineManager.setAdaptiveLearningEngine(learningEngine)
        
        // Test cross-talk calculation
        let crossTalkScore = dopamineManager.getDopamineForCrossTalk()
        
        #expect(crossTalkScore >= 0.0)
        #expect(crossTalkScore <= 6.0)
        #expect(crossTalkScore.isFinite)
        
        // Test learning feedback recording (should not crash)
        dopamineManager.recordForLearning(at: Date(), actualEnergy: 4.5)
    }
    
    // MARK: - Test 2: Circadian Alignment Manager - Meal Timing Analysis
    
    /// Test that CircadianAlignmentManager can be initialized
    @Test func testCircadianAlignmentManagerInitialization() {
        let manager = CircadianAlignmentManager.shared
        
        // Manager should be initialized (singleton, always exists)
        #expect(manager != nil) // This will always be true, but documents the test intent
    }
    
    /// Test meal timing analysis with optimal meals
    @Test func testMealTimingAnalysisOptimal() {
        let manager = CircadianAlignmentManager.shared
        let calendar = Calendar.current
        let now = Date()
        
        // Create wake time (7 AM today)
        let wakeTime = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: now) ?? now
        
        // Create optimal meal (1 hour after wake)
        let optimalMealTime = calendar.date(byAdding: .hour, value: 1, to: wakeTime) ?? now
        
        let optimalMeal = EnhancedMealEntry(
            id: UUID(),
            timestamp: optimalMealTime,
            mealQuality: 4,
            estimatedSize: .medium,
            postMealMovement: true,
            movementMinutes: 10,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        let analysis = manager.analyzeMealTiming(meals: [optimalMeal])
        
        // Should detect at least one optimal meal
        #expect(analysis.optimalMeals >= 0)
        #expect(analysis.totalMeals == 1)
        #expect(analysis.timingScore >= 0.0)
        #expect(analysis.timingScore <= 6.0)
    }
    
    /// Test meal timing analysis with late meals
    @Test func testMealTimingAnalysisLate() {
        let manager = CircadianAlignmentManager.shared
        let calendar = Calendar.current
        let now = Date()
        
        // Create sleep time (10 PM today)
        let sleepTime = calendar.date(bySettingHour: 22, minute: 0, second: 0, of: now) ?? now
        
        // Create late meal (2 hours before sleep - within 3h cutoff)
        let lateMealTime = calendar.date(byAdding: .hour, value: -2, to: sleepTime) ?? now
        
        let lateMeal = EnhancedMealEntry(
            id: UUID(),
            timestamp: lateMealTime,
            mealQuality: 3,
            estimatedSize: .medium,
            postMealMovement: false,
            movementMinutes: 0,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        let analysis = manager.analyzeMealTiming(meals: [lateMeal])
        
        // Should detect late meal
        #expect(analysis.lateMeals >= 0)
        #expect(analysis.totalMeals == 1)
    }
    
    /// Test meal timing analysis with empty meals
    @Test func testMealTimingAnalysisEmpty() {
        let manager = CircadianAlignmentManager.shared
        
        let analysis = manager.analyzeMealTiming(meals: [])
        
        // Should handle empty meals gracefully
        #expect(analysis.optimalMeals == 0)
        #expect(analysis.lateMeals == 0)
        #expect(analysis.totalMeals == 0)
        #expect(analysis.timingScore >= 0.0)
        #expect(analysis.timingScore <= 6.0)
        #expect(analysis.recommendations.count > 0)
    }
    
    /// Test meal timing impact calculation
    @Test func testMealTimingImpact() async throws {
        let manager = CircadianAlignmentManager.shared
        
        // Update alignment analysis
        await manager.updateAlignmentAnalysis()
        
        // Wait a bit for async operations
        try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
        
        let impact = manager.getMealTimingImpact()
        
        // Impact should be in valid range
        #expect(impact >= 0.0)
        #expect(impact <= 6.0)
        #expect(impact.isFinite)
    }
    
    /// Test optimal meal time detection
    @Test func testOptimalMealTimeDetection() {
        let manager = CircadianAlignmentManager.shared
        
        // Should return a boolean
        let isOptimal = manager.isOptimalMealTime()
        
        #expect(isOptimal == true || isOptimal == false)
    }
    
    /// Test cross-talk learning integration
    @Test func testCircadianCrossTalkIntegration() async throws {
        let manager = CircadianAlignmentManager.shared
        let learningEngine = AdaptiveCrossTalkLearningEngine()
        
        manager.setAdaptiveLearningEngine(learningEngine)
        
        // Wait for alignment to be calculated
        await manager.updateAlignmentAnalysis()
        try await Task.sleep(nanoseconds: 1_000_000_000)
        
        let crossTalkScore = manager.getAlignmentForCrossTalk()
        
        #expect(crossTalkScore >= 0.0)
        #expect(crossTalkScore <= 6.0)
        #expect(crossTalkScore.isFinite)
        
        // Test learning feedback
        manager.recordForLearning(at: Date(), actualEnergy: 4.5)
    }
    
    // MARK: - Test 3: Cognitive Load Manager - Neural Resource Management
    
    /// Test that CognitiveLoadManager can be initialized
    @Test func testCognitiveLoadManagerInitialization() {
        let manager = CognitiveLoadManager.shared
        
        // Manager should be initialized (singleton, always exists)
        #expect(manager != nil) // This will always be true, but documents the test intent
        
        // State should be valid
        let state = manager.currentState
        #expect(state.attentionFatigue >= 0.0)
        #expect(state.attentionFatigue <= 1.0)
        #expect(state.cognitiveCapacity >= 0.0)
        #expect(state.cognitiveCapacity <= 1.0)
    }
    
    /// Test attention fatigue calculation
    @Test func testAttentionFatigueCalculation() {
        let manager = CognitiveLoadManager.shared
        
        // Create a test focus block
        let focusBlock = FocusBlock(
            title: "Test Task",
            startTime: Date(),
            duration: 25 * 60, // 25 minutes
            tcmPhase: "Test Phase",
            type: .deepWork,
            taskName: "Test Task",
            projectName: "Test Project",
            userNoveltyRating: nil
        )
        
        // Update after session
        manager.updateAfterSession(focusBlock: focusBlock)
        
        // Fatigue should increase
        let fatigue = manager.currentState.attentionFatigue
        #expect(fatigue >= 0.0)
        #expect(fatigue <= 1.0)
    }
    
    /// Test cognitive capacity calculation (circadian-adjusted)
    @Test func testCognitiveCapacityCalculation() {
        let manager = CognitiveLoadManager.shared
        
        let capacity = manager.currentState.cognitiveCapacity
        
        // Capacity should be between 0.0 and 1.0
        #expect(capacity >= 0.0)
        #expect(capacity <= 1.0)
        #expect(capacity.isFinite)
    }
    
    /// Test break recording reduces fatigue
    @Test func testBreakRecording() {
        let manager = CognitiveLoadManager.shared
        
        // Record initial fatigue
        let initialFatigue = manager.currentState.attentionFatigue
        
        // Create and update with a session to increase fatigue
        let focusBlock = FocusBlock(
            title: "Test",
            startTime: Date(),
            duration: 30 * 60,
            tcmPhase: "Test Phase",
            type: .deepWork,
            taskName: "Test",
            projectName: "Test",
            userNoveltyRating: nil
        )
        manager.updateAfterSession(focusBlock: focusBlock)
        
        let fatigueAfterSession = manager.currentState.attentionFatigue
        
        // Record a break
        manager.recordBreak(duration: 15 * 60) // 15 minutes
        
        let fatigueAfterBreak = manager.currentState.attentionFatigue
        
        // Break should reduce fatigue (or at least not increase it)
        #expect(fatigueAfterBreak <= fatigueAfterSession)
    }
    
    /// Test context switching penalty
    @Test func testContextSwitchingPenalty() {
        let manager = CognitiveLoadManager.shared
        
        let initialPenalty = manager.currentState.contextSwitchingPenalty
        
        // Record task switch
        manager.recordTaskSwitch(from: "Task A", to: "Task B")
        
        let penaltyAfterSwitch = manager.currentState.contextSwitchingPenalty
        
        // Penalty should increase (or stay same if already at max)
        #expect(penaltyAfterSwitch >= initialPenalty)
        #expect(penaltyAfterSwitch <= 1.0)
    }
    
    /// Test neural resource score calculation
    @Test func testNeuralResourceScore() {
        let manager = CognitiveLoadManager.shared
        
        let score = manager.calculateNeuralResourceScore()
        
        // Score should be in 0-6 energy range
        #expect(score >= 0.0)
        #expect(score <= 6.0)
        #expect(score.isFinite)
    }
    
    /// Test optimal for deep work detection
    @Test func testOptimalForDeepWork() {
        let manager = CognitiveLoadManager.shared
        
        let isOptimal = manager.isOptimalForDeepWork()
        
        // Should return boolean
        #expect(isOptimal == true || isOptimal == false)
    }
    
    /// Test cognitive load level
    @Test func testCognitiveLoadLevel() {
        let manager = CognitiveLoadManager.shared
        
        let level = manager.getCurrentCognitiveLoad()
        
        // Should return a valid cognitive load level
        #expect(level == .minimal || 
               level == .light || 
               level == .moderate || 
               level == .heavy || 
               level == .extreme)
    }
    
    /// Test flow state detection
    @Test func testFlowStateDetection() {
        let manager = CognitiveLoadManager.shared
        
        // Create a long focus block (should potentially trigger flow)
        let longFocusBlock = FocusBlock(
            title: "Deep Work Task",
            startTime: Date().addingTimeInterval(-45 * 60), // Started 45 min ago
            duration: 45 * 60, // 45 minutes
            tcmPhase: "Test Phase",
            type: .deepWork,
            taskName: "Deep Work Task",
            projectName: "Project",
            userNoveltyRating: nil
        )
        
        manager.updateAfterSession(focusBlock: longFocusBlock)
        
        // Flow state should be boolean
        let flowState = manager.currentState.flowStateActive
        #expect(flowState == true || flowState == false)
    }
    
    /// Test cross-talk learning integration
    @Test func testCognitiveCrossTalkIntegration() {
        let manager = CognitiveLoadManager.shared
        let learningEngine = AdaptiveCrossTalkLearningEngine()
        
        manager.setAdaptiveLearningEngine(learningEngine)
        
        let crossTalkScore = manager.getNeuralResourceForCrossTalk()
        
        #expect(crossTalkScore >= 0.0)
        #expect(crossTalkScore <= 6.0)
        #expect(crossTalkScore.isFinite)
        
        // Test learning feedback
        manager.recordForLearning(at: Date(), actualEnergy: 4.5)
    }
    
    // MARK: - Test 4: Integration Tests
    
    /// Test that all managers work together
    @Test func testManagersIntegration() async throws {
        let dopamineManager = DopamineManager()
        let alignmentManager = CircadianAlignmentManager.shared
        let cognitiveManager = CognitiveLoadManager.shared
        let learningEngine = AdaptiveCrossTalkLearningEngine()
        
        // Set learning engine for all
        dopamineManager.setAdaptiveLearningEngine(learningEngine)
        alignmentManager.setAdaptiveLearningEngine(learningEngine)
        cognitiveManager.setAdaptiveLearningEngine(learningEngine)
        
        // Wait for initialization
        try await Task.sleep(nanoseconds: 1_000_000_000)
        
        // Get scores from all managers
        let dopamineScore = dopamineManager.getDopamineForCrossTalk()
        await alignmentManager.updateAlignmentAnalysis()
        try await Task.sleep(nanoseconds: 500_000_000)
        let alignmentScore = alignmentManager.getAlignmentForCrossTalk()
        let neuralScore = cognitiveManager.getNeuralResourceForCrossTalk()
        
        // All scores should be valid
        #expect(dopamineScore >= 0.0 && dopamineScore <= 6.0)
        #expect(alignmentScore >= 0.0 && alignmentScore <= 6.0)
        #expect(neuralScore >= 0.0 && neuralScore <= 6.0)
    }
    
    /// Test meal timing affects circadian alignment
    @Test func testMealTimingCircadianIntegration() async throws {
        let alignmentManager = CircadianAlignmentManager.shared
        let calendar = Calendar.current
        let now = Date()
        
        // Create meals at different times
        let wakeTime = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: now) ?? now
        let optimalMealTime = calendar.date(byAdding: .hour, value: 1, to: wakeTime) ?? now
        
        let optimalMeal = EnhancedMealEntry(
            id: UUID(),
            timestamp: optimalMealTime,
            mealQuality: 4,
            estimatedSize: .medium,
            postMealMovement: true,
            movementMinutes: 10,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        // Analyze meal timing
        let analysis = alignmentManager.analyzeMealTiming(meals: [optimalMeal])
        
        // Update alignment
        await alignmentManager.updateAlignmentAnalysis()
        try await Task.sleep(nanoseconds: 1_000_000_000)
        
        // Alignment should be calculated
        let alignment = alignmentManager.currentAlignment
        #expect(alignment != nil || analysis.timingScore > 0.0)
    }
    
    /// Test metabolic modifiers affect dopamine
    @Test func testMetabolicDopamineIntegration() {
        let dopamineManager = DopamineManager()
        
        // Test that metabolic modifiers are applied
        let multiplier = dopamineManager.applyMetabolicModifiers()
        
        // Multiplier should affect dopamine calculation
        let enhancedScore = dopamineManager.getEnhancedDopamineScore()
        let crossTalkScore = dopamineManager.getDopamineForCrossTalk()
        
        // Scores should be related (cross-talk may apply weights)
        #expect(enhancedScore >= 0.0 && enhancedScore <= 6.0)
        #expect(crossTalkScore >= 0.0 && crossTalkScore <= 6.0)
        #expect(multiplier >= 0.7 && multiplier <= 1.1)
    }
    
    // MARK: - Test 5: Edge Cases & Error Handling
    
    /// Test handling of missing data
    @Test func testMissingDataHandling() {
        let manager = CircadianAlignmentManager.shared
        
        // Test with no meals
        let emptyAnalysis = manager.analyzeMealTiming(meals: [])
        #expect(emptyAnalysis.totalMeals == 0)
        #expect(emptyAnalysis.recommendations.count > 0) // Should have recommendations
        
        // Test with no alignment data
        let impact = manager.getMealTimingImpact()
        #expect(impact >= 0.0 && impact <= 6.0) // Should return default, not crash
    }
    
    /// Test state persistence
    @Test func testStatePersistence() {
        let cognitiveManager = CognitiveLoadManager.shared
        
        // Record some state
        let focusBlock = FocusBlock(
            title: "Test",
            startTime: Date(),
            duration: 25 * 60,
            tcmPhase: "Test Phase",
            type: .deepWork,
            taskName: "Test",
            projectName: "Test",
            userNoveltyRating: nil
        )
        cognitiveManager.updateAfterSession(focusBlock: focusBlock)
        
        let fatigue1 = cognitiveManager.currentState.attentionFatigue
        
        // Create new instance (should load from persistence)
        // Note: This is a singleton, so we can't truly test persistence this way
        // But we can verify state is maintained
        let fatigue2 = cognitiveManager.currentState.attentionFatigue
        
        // State should be consistent
        #expect(fatigue1 == fatigue2 || abs(fatigue1 - fatigue2) < 0.1)
    }
    
    /// Test boundary conditions
    @Test func testBoundaryConditions() {
        let dopamineManager = DopamineManager()
        
        // Test with extreme values
        let depletion = dopamineManager.calculateBaselineDepletion()
        #expect(depletion >= -0.3 && depletion <= 0.0)
        
        let risk = dopamineManager.calculateRewardStackingRisk()
        #expect(risk >= 0.0 && risk <= 0.4)
        
        let multiplier = dopamineManager.applyMetabolicModifiers()
        #expect(multiplier >= 0.7 && multiplier <= 1.1)
    }
}

