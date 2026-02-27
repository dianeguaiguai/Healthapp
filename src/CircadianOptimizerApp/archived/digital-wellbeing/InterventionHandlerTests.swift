import XCTest
import SwiftUI
@testable import CircadianOptimizerApp

// MARK: - InterventionHandler Tests
class InterventionHandlerTests: XCTestCase {
    var interventionHandler: InterventionHandler!
    var mockFocusBlockManager: MockFocusBlockManager!
    var userPreferences: UserPreferencesManager!
    
    override func setUp() {
        super.setUp()
        
        // Reset shared instance state for clean tests
        interventionHandler = InterventionHandler.shared
        
        // Create mock focus block manager
        mockFocusBlockManager = MockFocusBlockManager()
        interventionHandler.setFocusBlockManager(mockFocusBlockManager)
        
        // Get user preferences for manipulation
        userPreferences = UserPreferencesManager.shared
        
        // Reset intervention state
        interventionHandler.dismissIntervention()
        
        // Clear UserDefaults for clean tests
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_Instagram")
    }
    
    override func tearDown() {
        mockFocusBlockManager = nil
        interventionHandler.dismissIntervention()
        super.tearDown()
    }
    
    // MARK: - No Intervention Needed Tests
    
    /// Test that app opens directly when no active block and not high energy
    func testAppOpensDirectlyWhenNoInterventionNeeded() {
        // Given: No active block
        mockFocusBlockManager.testActiveBlock = nil
        mockFocusBlockManager.focusBlocks = []
        
        // Clear any previous intervention cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        // Adjust wake time to ensure current time is in low energy period (>10 hours after waking)
        // Set wake time to 11 hours before current hour to guarantee >10 hours = low energy
        let currentHour = Calendar.current.component(.hour, from: Date())
        let adjustedWakeHour = (currentHour - 11 + 24) % 24 // Wake time 11 hours before current hour
        let adjustedWakeTime = Calendar.current.date(bySettingHour: adjustedWakeHour, minute: 0, second: 0, of: Date())!
        userPreferences.wakeTime = adjustedWakeTime
        
        // Verify we're in low energy period (>10 hours after waking)
        let wakeHour = Calendar.current.component(.hour, from: userPreferences.wakeTime)
        let hoursSinceWaking = (currentHour >= wakeHour) ? (currentHour - wakeHour) : (24 - wakeHour + currentHour)
        XCTAssertTrue(hoursSinceWaking > 10 || hoursSinceWaking < 1, "Should be in low energy period (>10 or <1 hours after waking), got: \(hoursSinceWaking) hours")
        
        // When: User tries to open RedNote
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Then: No intervention should be triggered
        let expectation = XCTestExpectation(description: "App opens directly")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertFalse(self.interventionHandler.showInterventionView, "Intervention should not be shown when no active block and not high energy")
            XCTAssertNil(self.interventionHandler.currentIntervention, "No intervention context should exist")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
    
    /// Test that app opens directly when conditions not met even with medium energy
    func testAppOpensDirectlyWithMediumEnergyNoActiveBlock() {
        // Given: No active block
        mockFocusBlockManager.testActiveBlock = nil
        mockFocusBlockManager.focusBlocks = []
        
        // Clear any previous intervention cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_Instagram")
        
        // Adjust wake time to ensure current time is in medium energy period (5 hours after waking = 4-6 hours = medium)
        // Set wake time to 9 AM so current hour (14 = 2 PM) is 5 hours after waking = medium energy
        let currentHour = Calendar.current.component(.hour, from: Date())
        let adjustedWakeHour = (currentHour - 5 + 24) % 24 // Wake time 5 hours before current hour
        let adjustedWakeTime = Calendar.current.date(bySettingHour: adjustedWakeHour, minute: 0, second: 0, of: Date())!
        userPreferences.wakeTime = adjustedWakeTime
        
        // Verify we're in medium energy period (4-6 hours after waking)
        let wakeHour = Calendar.current.component(.hour, from: userPreferences.wakeTime)
        let hoursSinceWaking = (currentHour >= wakeHour) ? (currentHour - wakeHour) : (24 - wakeHour + currentHour)
        XCTAssertTrue(hoursSinceWaking >= 4 && hoursSinceWaking <= 6, "Should be in medium energy period (4-6 hours after waking)")
        
        // When: User tries to open Instagram
        interventionHandler.triggerIntervention(for: "Instagram", at: Date())
        
        // Then: No intervention should be triggered
        let expectation = XCTestExpectation(description: "No intervention")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertFalse(self.interventionHandler.showInterventionView, "Intervention should not be shown when medium/low energy and no active block")
            XCTAssertNil(self.interventionHandler.currentIntervention, "No intervention context should exist")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - Active Block Intervention Tests
    
    /// Test that intervention triggers when active focus block exists
    func testInterventionTriggersWithActiveBlock() {
        // Given: Active focus block
        let activeBlock = createTestFocusBlock(startTime: Date().addingTimeInterval(-3600), duration: 7200) // 2 hour block started 1 hour ago
        mockFocusBlockManager.testActiveBlock = activeBlock
        mockFocusBlockManager.focusBlocks = [activeBlock]
        
        // When: User tries to open RedNote
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Then: Intervention should be triggered
        let expectation = XCTestExpectation(description: "Intervention triggered")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertTrue(self.interventionHandler.showInterventionView, "Intervention should be shown")
            XCTAssertNotNil(self.interventionHandler.currentIntervention, "Intervention context should exist")
            XCTAssertEqual(self.interventionHandler.currentIntervention?.appName, "RedNote")
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    /// Test intervention type for active block
    /// NOTE: Energy level calculation uses real Date(), so we test with active block which always triggers intervention
    /// The intervention type will match whatever energy level is calculated at test runtime
    func testInterventionTypeForActiveBlock() {
        // Given: Active focus block (intervention always triggers with active block regardless of energy)
        let activeBlock = createTestFocusBlock(startTime: Date(), duration: 3600)
        mockFocusBlockManager.testActiveBlock = activeBlock
        mockFocusBlockManager.focusBlocks = [activeBlock]
        
        // Clear cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_Instagram")
        
        // When: User tries to open Instagram
        interventionHandler.triggerIntervention(for: "Instagram", at: Date())
        
        // Then: Intervention should be triggered with appropriate type based on current energy
        let expectation = XCTestExpectation(description: "Intervention triggered")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertTrue(self.interventionHandler.showInterventionView, "Intervention should be shown with active block")
            XCTAssertNotNil(self.interventionHandler.currentIntervention, "Intervention context should exist")
            
            if let context = self.interventionHandler.currentIntervention {
                // Verify intervention type matches energy level
                switch context.energyLevel {
                case .high:
                    XCTAssertEqual(context.intervention, .breathingExercise, "High energy should trigger breathing exercise")
                case .medium:
                    XCTAssertEqual(context.intervention, .delayTimer, "Medium energy should trigger delay timer")
                case .low:
                    XCTAssertEqual(context.intervention, .simpleReminder, "Low energy should trigger simple reminder")
                }
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - High Energy Intervention Tests
    
    /// Test intervention triggers during high energy period (no active block needed)
    func testInterventionTriggersInHighEnergyPeriod() {
        // Given: No active block, but high energy period
        mockFocusBlockManager.testActiveBlock = nil
        mockFocusBlockManager.focusBlocks = []
        
        // Set wake time
        let wakeTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!
        userPreferences.wakeTime = wakeTime
        
        // Set current time to high energy period (3 hours after waking = 11 AM)
        let highEnergyHour = 11
        let testTime = Calendar.current.date(bySettingHour: highEnergyHour, minute: 0, second: 0, of: Date())!
        
        // Clear any previous intervention time
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        // When: User tries to open RedNote
        interventionHandler.triggerIntervention(for: "RedNote", at: testTime)
        
        // Then: Intervention should be triggered
        let expectation = XCTestExpectation(description: "High energy intervention")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertTrue(self.interventionHandler.showInterventionView, "Intervention should be shown during high energy")
            XCTAssertNotNil(self.interventionHandler.currentIntervention, "Intervention context should exist")
            XCTAssertEqual(self.interventionHandler.currentIntervention?.energyLevel, .high)
            expectation.fulfill()
        }
        
        wait(for: [expectation], timeout: 1.0)
    }
    
    /// Test cooldown prevents intervention if triggered too soon
    func testHighEnergyInterventionCooldown() {
        // Given: No active block
        mockFocusBlockManager.testActiveBlock = nil
        mockFocusBlockManager.focusBlocks = []
        
        // Adjust wake time to ensure current time is in high energy period (3 hours after waking = 2-4 hours = high energy)
        // Set wake time to 3 hours before current hour to guarantee high energy
        let currentHour = Calendar.current.component(.hour, from: Date())
        let adjustedWakeHour = (currentHour - 3 + 24) % 24 // Wake time 3 hours before current hour
        let adjustedWakeTime = Calendar.current.date(bySettingHour: adjustedWakeHour, minute: 0, second: 0, of: Date())!
        userPreferences.wakeTime = adjustedWakeTime
        
        // Verify we're in high energy period (2-4 or 6-8 hours after waking)
        let wakeHour = Calendar.current.component(.hour, from: userPreferences.wakeTime)
        let hoursSinceWaking = (currentHour >= wakeHour) ? (currentHour - wakeHour) : (24 - wakeHour + currentHour)
        let isHighEnergy = (hoursSinceWaking >= 2 && hoursSinceWaking <= 4) || (hoursSinceWaking >= 6 && hoursSinceWaking <= 8)
        XCTAssertTrue(isHighEnergy, "Should be in high energy period (2-4 or 6-8 hours after waking), got: \(hoursSinceWaking) hours")
        
        // Clear cooldown for first intervention
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        // First intervention should trigger
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        var expectation = XCTestExpectation(description: "First intervention")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertTrue(self.interventionHandler.showInterventionView, "First intervention should trigger in high energy period")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
        
        interventionHandler.dismissIntervention()
        
        // When: User tries again immediately (within cooldown)
        // The cooldown check happens in shouldTriggerIntervention
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Then: No intervention (should open directly due to cooldown)
        expectation = XCTestExpectation(description: "Cooldown prevents intervention")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            // Since cooldown prevents intervention, it should allow app to open directly
            XCTAssertFalse(self.interventionHandler.showInterventionView, "Intervention should be skipped due to cooldown")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
    
    // MARK: - Loop Prevention Tests
    
    /// Test loop prevention when no intervention needed
    func testLoopPreventionWithNoIntervention() {
        // Given: No active block
        mockFocusBlockManager.testActiveBlock = nil
        mockFocusBlockManager.focusBlocks = []
        
        // Adjust wake time to ensure current time is in low energy period (>10 hours after waking)
        // Set wake time to 11 hours before current hour to guarantee >10 hours = low energy
        let currentHour = Calendar.current.component(.hour, from: Date())
        let adjustedWakeHour = (currentHour - 11 + 24) % 24 // Wake time 11 hours before current hour
        let adjustedWakeTime = Calendar.current.date(bySettingHour: adjustedWakeHour, minute: 0, second: 0, of: Date())!
        userPreferences.wakeTime = adjustedWakeTime
        
        // Verify we're in low energy period (>10 hours after waking)
        let wakeHour = Calendar.current.component(.hour, from: userPreferences.wakeTime)
        let hoursSinceWaking = (currentHour >= wakeHour) ? (currentHour - wakeHour) : (24 - wakeHour + currentHour)
        XCTAssertTrue(hoursSinceWaking > 10 || hoursSinceWaking < 1, "Should be in low energy period (>10 or <1 hours after waking), got: \(hoursSinceWaking) hours")
        
        // Clear cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        // First open attempt - should succeed without intervention
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        let expectation1 = XCTestExpectation(description: "First open allowed")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertFalse(self.interventionHandler.showInterventionView, "No intervention should be shown when not high energy and no active block")
            expectation1.fulfill()
        }
        wait(for: [expectation1], timeout: 1.0)
        
        // Second open attempt immediately after - loop prevention should handle it
        // Note: The internal loop prevention may delay or block, but we can't directly test that
        // We just verify that no intervention is shown
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        let expectation2 = XCTestExpectation(description: "Second attempt")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertFalse(self.interventionHandler.showInterventionView, "Still no intervention should be shown")
            expectation2.fulfill()
        }
        wait(for: [expectation2], timeout: 1.0)
    }
    
    // MARK: - Analytics Tests
    
    /// Test intervention analytics tracking
    func testInterventionAnalyticsTracking() {
        // Given: Active block
        let activeBlock = createTestFocusBlock(startTime: Date(), duration: 3600)
        mockFocusBlockManager.testActiveBlock = activeBlock
        mockFocusBlockManager.focusBlocks = [activeBlock]
        
        let initialTotal = interventionHandler.totalInterventions
        
        // When: Intervention is triggered
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Then: Analytics should be updated
        let expectation = XCTestExpectation(description: "Analytics updated")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            XCTAssertEqual(self.interventionHandler.totalInterventions, initialTotal + 1, "Total interventions should increment")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1.0)
    }
    
    /// Test save tracking
    func testSaveTracking() {
        // Given: Active intervention
        let activeBlock = createTestFocusBlock(startTime: Date(), duration: 3600)
        mockFocusBlockManager.testActiveBlock = activeBlock
        mockFocusBlockManager.focusBlocks = [activeBlock]
        
        // Clear cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        let initialSaves = interventionHandler.totalSaves
        
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Wait for intervention to be set (it's set asynchronously on main queue)
        let expectation1 = XCTestExpectation(description: "Intervention shown")
        var checkCount = 0
        func checkIntervention() {
            checkCount += 1
            if self.interventionHandler.currentIntervention != nil {
                XCTAssertNotNil(self.interventionHandler.currentIntervention, "Intervention should be set with active block")
                expectation1.fulfill()
            } else if checkCount < 20 { // Check up to 2 seconds (20 * 0.1)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    checkIntervention()
                }
            } else {
                XCTFail("Intervention context was never set")
                expectation1.fulfill()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            checkIntervention()
        }
        wait(for: [expectation1], timeout: 3.0)
        
        // When: User saves (decides not to open)
        interventionHandler.recordSave()
        
        // Then: Saves should increment
        XCTAssertEqual(interventionHandler.totalSaves, initialSaves + 1, "Total saves should increment")
    }
    
    /// Test bypass tracking
    func testBypassTracking() {
        // Given: Active intervention
        let activeBlock = createTestFocusBlock(startTime: Date(), duration: 3600)
        mockFocusBlockManager.testActiveBlock = activeBlock
        mockFocusBlockManager.focusBlocks = [activeBlock]
        
        // Clear cooldown
        UserDefaults.standard.removeObject(forKey: "lastInterventionTime_RedNote")
        
        let initialBypasses = interventionHandler.totalBypasses
        
        interventionHandler.triggerIntervention(for: "RedNote", at: Date())
        
        // Wait for intervention to be set (it's set asynchronously on main queue)
        // Process run loop to allow the DispatchQueue.main.async block to execute
        let maxAttempts = 30
        var attempts = 0
        var interventionSet = false
        
        while attempts < maxAttempts && !interventionSet {
            // Process run loop to execute pending async blocks
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
            
            if interventionHandler.currentIntervention != nil {
                interventionSet = true
            } else {
                attempts += 1
            }
        }
        
        XCTAssertTrue(interventionSet, "Intervention should be set with active block after processing run loop")
        XCTAssertNotNil(interventionHandler.currentIntervention, "Intervention context should exist")
        
        // When: User bypasses (proceeds anyway)
        interventionHandler.recordBypass()
        
        // Then: Bypasses should increment
        XCTAssertEqual(interventionHandler.totalBypasses, initialBypasses + 1, "Total bypasses should increment")
    }
    
    // MARK: - Helper Methods
    
    private func createTestFocusBlock(startTime: Date, duration: TimeInterval) -> FocusBlock {
        // Get TCM phase string for the start time hour
        let hour = Calendar.current.component(.hour, from: startTime)
        let tcmPhase = SmartRecommendationEngine.getTCMPhaseForHour(hour)
        return FocusBlock(
            title: "Test Block",
            startTime: startTime,
            duration: duration,
            tcmPhase: tcmPhase,
            type: .deepWork,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil
        )
    }
}

// MARK: - Mock FocusBlockManager

class MockFocusBlockManager: FocusBlockManager {
    var testActiveBlock: FocusBlock?
    
    override func getActiveBlock() -> FocusBlock? {
        // Return the test active block if set, otherwise use parent implementation
        if let testBlock = testActiveBlock {
            return testBlock
        }
        return super.getActiveBlock()
    }
}


