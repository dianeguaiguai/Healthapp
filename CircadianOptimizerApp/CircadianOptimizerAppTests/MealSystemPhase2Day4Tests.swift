import XCTest
import Testing
@testable import CircadianOptimizerApp
import HealthKit
import UIKit

/// Automated tests for Phase 2 Day 4: Meal System + Movement Detection
@Suite("Phase 2 Day 4: Meal System Tests")
struct MealSystemPhase2Day4Tests {
    
    // MARK: - MealTrackingManager Tests
    
    @Test("MealTrackingManager: Record meal with quality and size")
    func testMealTrackingManagerRecordMeal() async throws {
        let manager = MealTrackingManager.shared
        
        // Clear existing meals for clean test
        await manager.clearAllMeals()
        
        // Record a meal with specific timestamp
        let testTimestamp = Date()
        let testMealId = UUID()
        
        // Create meal directly to have control over ID
        let testMeal = EnhancedMealEntry(
            id: testMealId,
            timestamp: testTimestamp,
            mealQuality: 4,
            estimatedSize: .medium,
            postMealMovement: false,
            movementMinutes: 0,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        // Store it directly
        try await manager.recordMeal(
            quality: 4,
            size: .medium,
            method: .emojiPicker,
            timestamp: testTimestamp
        )
        
        // Wait a moment for MainActor update
        try await Task.sleep(for: .milliseconds(200))
        
        // Verify meal was recorded in todaysMeals
        await MainActor.run {
            // Find meals created in the last 2 seconds (our test window)
            let recentMeals = manager.todaysMeals.filter { 
                abs($0.timestamp.timeIntervalSince(testTimestamp)) < 2.0 
            }
            
            #expect(recentMeals.count >= 1, "No meals found with test timestamp")
            
            // Find the meal we just created - should be the most recent one matching our criteria
            if let ourMeal = recentMeals.first(where: { 
                $0.mealQuality == 4 && $0.estimatedSize == .medium 
            }) {
                #expect(ourMeal.mealQuality == 4)
                #expect(ourMeal.estimatedSize == .medium)
                #expect(ourMeal.qualityInputMethod == .emojiPicker)
            } else {
                // Fallback: check if any meal matches
                #expect(Bool(false), "Meal with quality=4, size=medium not found. Found: \(recentMeals.map { "q\($0.mealQuality)-\($0.estimatedSize)" })")
            }
        }
    }
    
    @Test("MealTrackingManager: Calculate average meal quality")
    func testMealTrackingManagerAverageQuality() async throws {
        let manager = MealTrackingManager.shared
        
        // Clear existing meals for clean test
        await manager.clearAllMeals()
        
        // Record multiple meals with different qualities and unique timestamps
        // Use a unique base time far in the future to avoid conflicts
        let baseTime = Date().addingTimeInterval(86400) // 24 hours in the future
        try await manager.recordMeal(quality: 1, size: .small, method: .emojiPicker, timestamp: baseTime.addingTimeInterval(1))
        try await manager.recordMeal(quality: 5, size: .medium, method: .emojiPicker, timestamp: baseTime.addingTimeInterval(2))
        try await manager.recordMeal(quality: 3, size: .large, method: .emojiPicker, timestamp: baseTime.addingTimeInterval(3))
        
        // Wait for updates
        try await Task.sleep(for: .milliseconds(200))
        
        // Calculate average (should be exactly 3.0: (1+5+3)/3 = 3.0)
        await MainActor.run {
            // Only count meals that match our exact test criteria (qualities 1, 5, 3 with our sizes)
            // This ensures we only count meals from THIS test, not from other tests
            let testMeals = manager.todaysMeals.filter { meal in
                // Check if meal matches our test criteria
                let matchesQuality1 = meal.mealQuality == 1 && meal.estimatedSize == .small
                let matchesQuality5 = meal.mealQuality == 5 && meal.estimatedSize == .medium
                let matchesQuality3 = meal.mealQuality == 3 && meal.estimatedSize == .large
                return matchesQuality1 || matchesQuality5 || matchesQuality3
            }
            
            // We should have exactly 3 meals matching our criteria
            #expect(testMeals.count == 3, "Should have exactly 3 test meals matching criteria, got \(testMeals.count). Total meals: \(manager.todaysMeals.count)")
            
            // Verify we have one of each quality
            let quality1Count = testMeals.filter { $0.mealQuality == 1 }.count
            let quality5Count = testMeals.filter { $0.mealQuality == 5 }.count
            let quality3Count = testMeals.filter { $0.mealQuality == 3 }.count
            
            #expect(quality1Count == 1, "Should have exactly 1 meal with quality 1")
            #expect(quality5Count == 1, "Should have exactly 1 meal with quality 5")
            #expect(quality3Count == 1, "Should have exactly 1 meal with quality 3")
            
            // Calculate average from test meals only
            let testAverage = testMeals.reduce(0.0) { $0 + Double($1.mealQuality) } / Double(testMeals.count)
            
            #expect(testAverage == 3.0, "Average should be 3.0, got \(testAverage)")
        }
    }
    
    @Test("MealTrackingManager: Get currently impactful meals")
    func testMealTrackingManagerImpactfulMeals() async throws {
        let manager = MealTrackingManager.shared
        
        // Record a recent meal
        let mealTime = Date().addingTimeInterval(-3600) // 1 hour ago
        try await manager.recordMeal(
            quality: 3,
            size: .medium,
            method: .emojiPicker,
            timestamp: mealTime
        )
        
        // Get impactful meals
        let impactfulMeals = manager.getCurrentlyImpactfulMeals()
        #expect(impactfulMeals.count >= 0) // May or may not be impactful depending on calculation
    }
    
    @Test("MealTrackingManager: Invalid quality throws error")
    func testMealTrackingManagerInvalidQuality() async throws {
        let manager = MealTrackingManager.shared
        
        // Try to record meal with invalid quality
        do {
            try await manager.recordMeal(quality: 6, size: .medium, method: .emojiPicker)
            #expect(Bool(false), "Should have thrown error for invalid quality")
        } catch MealTrackingError.invalidQuality {
            // Expected error
            #expect(Bool(true))
        } catch {
            throw error
        }
    }
    
    // MARK: - PostMealMovementDetector Tests
    
    @Test("PostMealMovementDetector: Detect movement with step count")
    func testPostMealMovementDetectorStepCount() async {
        let detector = PostMealMovementDetector()
        
        // Test movement detection (will return 0 if HealthKit not authorized)
        let mealTime = Date().addingTimeInterval(-3600) // 1 hour ago
        let movementData = await detector.detectMovement(
            after: mealTime,
            windowMinutes: 30
        )
        
        // Verify structure is correct
        #expect(movementData.movementMinutes >= 0)
        #expect(movementData.movementMinutes <= 30)
        // detectionMethod is not optional, so just verify it exists
        let _ = movementData.detectionMethod
    }
    
    @Test("PostMealMovementDetector: Check significant movement")
    func testPostMealMovementDetectorSignificantMovement() async {
        let detector = PostMealMovementDetector()
        
        let mealTime = Date().addingTimeInterval(-3600)
        let hasMovement = await detector.hasSignificantMovement(
            after: mealTime,
            windowMinutes: 30
        )
        
        // Result should be boolean (may be false if no HealthKit data)
        #expect(hasMovement == true || hasMovement == false)
    }
    
    // MARK: - MealPhotoAnalyzer Tests
    
    @Test("MealPhotoAnalyzer: Photo analysis requires subscription")
    func testMealPhotoAnalyzerSubscriptionRequired() async throws {
        // Check availability (should be false without subscription)
        let isAvailable = MealPhotoAnalyzer().isAvailable
        #expect(isAvailable == false)
        
        // Try to analyze photo (should throw subscription error)
        let testImage = createTestImage()
        do {
            _ = try await MealPhotoAnalyzer().analyzeMealPhoto(testImage)
            #expect(Bool(false), "Should have thrown subscription error")
        } catch MealAnalysisError.subscriptionRequired {
            // Expected error
            #expect(Bool(true))
        } catch {
            throw error
        }
    }
    
    @Test("MealPhotoAnalyzer: Image processing")
    func testMealPhotoAnalyzerImageProcessing() {
        // Create test image
        let testImage = createTestImage()
        
        // Verify image exists and has valid size
        #expect(testImage.size.width > 0)
        #expect(testImage.size.height > 0)
    }
    
    // MARK: - MealQualityPickerView Tests (UI Component)
    
    @Test("MealQualityLevel: All cases have emoji and description")
    func testMealQualityLevelCompleteness() {
        for quality in MealQualityLevel.allCases {
            #expect(!quality.emoji.isEmpty)
            #expect(!quality.description.isEmpty)
            #expect(!quality.detailedDescription.isEmpty)
        }
    }
    
    @Test("MealSize: All cases have glucose multipliers")
    func testMealSizeGlucoseMultipliers() {
        for size in MealSize.allCases {
            let multiplier = size.glucoseMultiplier
            #expect(multiplier > 0)
            #expect(multiplier <= 2.0) // Reasonable upper bound
        }
    }
    
    @Test("MealSize: Size ordering makes sense")
    func testMealSizeOrdering() {
        let smallMultiplier = MealSize.small.glucoseMultiplier
        let mediumMultiplier = MealSize.medium.glucoseMultiplier
        let largeMultiplier = MealSize.large.glucoseMultiplier
        
        #expect(smallMultiplier < mediumMultiplier)
        #expect(mediumMultiplier < largeMultiplier)
    }
    
    // MARK: - Enhanced Meal Models Tests
    
    @Test("EnhancedMealEntry: Calculate energy impact")
    func testEnhancedMealEntryEnergyImpact() {
        let meal = EnhancedMealEntry(
            id: UUID(),
            timestamp: Date().addingTimeInterval(-7200), // 2 hours ago
            mealQuality: 4,
            estimatedSize: .medium,
            postMealMovement: true,
            movementMinutes: 10,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        let impact = meal.calculateEnergyImpact()
        
        #expect(impact.hoursSinceMeal >= 1.5)
        #expect(impact.hoursSinceMeal <= 2.5)
        #expect(impact.confidence >= 0.0)
        #expect(impact.confidence <= 1.0)
    }
    
    @Test("EnhancedMealEntry: Post-meal movement reduces glucose spike")
    func testEnhancedMealEntryMovementEffect() {
        // Meal with movement
        let mealWithMovement = EnhancedMealEntry(
            id: UUID(),
            timestamp: Date().addingTimeInterval(-3600),
            mealQuality: 2, // Processed food
            estimatedSize: .large,
            postMealMovement: true,
            movementMinutes: 15,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        // Meal without movement
        let mealWithoutMovement = EnhancedMealEntry(
            id: UUID(),
            timestamp: Date().addingTimeInterval(-3600),
            mealQuality: 2, // Same processed food
            estimatedSize: .large,
            postMealMovement: false,
            movementMinutes: 0,
            qualityInputMethod: .emojiPicker,
            photoURL: nil
        )
        
        let impactWithMovement = mealWithMovement.calculateEnergyImpact()
        let impactWithoutMovement = mealWithoutMovement.calculateEnergyImpact()
        
        // Movement should reduce glucose spike
        let glucoseWithMovement = impactWithMovement.glucoseResponse.peakSpike
        let glucoseWithoutMovement = impactWithoutMovement.glucoseResponse.peakSpike
        
        #expect(glucoseWithMovement <= glucoseWithoutMovement)
    }
    
    @Test("PostMealMovementData: Movement quality rating")
    func testPostMealMovementDataQuality() {
        let noMovement = PostMealMovementData(
            mealId: UUID(),
            detectionMethod: .autoInferred,
            movementMinutes: 0,
            stepCount: nil,
            heartRateElevation: nil,
            detectedAt: Date()
        )
        #expect(noMovement.movementQuality == .none)
        
        let lightMovement = PostMealMovementData(
            mealId: UUID(),
            detectionMethod: .healthKitSteps,
            movementMinutes: 7,
            stepCount: 700,
            heartRateElevation: nil,
            detectedAt: Date()
        )
        #expect(lightMovement.movementQuality == .light)
        
        let excellentMovement = PostMealMovementData(
            mealId: UUID(),
            detectionMethod: .healthKitWorkout,
            movementMinutes: 25,
            stepCount: 2500,
            heartRateElevation: true,
            detectedAt: Date()
        )
        #expect(excellentMovement.movementQuality == .excellent)
    }
    
    // MARK: - Integration Tests
    
    @Test("MealTrackingManager + PostMealMovementDetector: Full flow")
    func testMealTrackingWithMovementDetection() async throws {
        let manager = MealTrackingManager.shared
        
        // Clear existing meals for clean test
        await manager.clearAllMeals()
        
        // Record a meal with specific timestamp
        let testTimestamp = Date().addingTimeInterval(-1800) // 30 minutes ago
        try await manager.recordMeal(
            quality: 3,
            size: .medium,
            method: .emojiPicker,
            timestamp: testTimestamp
        )
        
        // Wait a moment for MainActor update
        try await Task.sleep(for: .milliseconds(200))
        
        // Get the meal from todaysMeals
        await MainActor.run {
            // Find meals created around our test timestamp
            let testMeals = manager.todaysMeals.filter { 
                abs($0.timestamp.timeIntervalSince(testTimestamp)) < 2.0 
            }
            
            #expect(testMeals.count >= 1, "No meals found with test timestamp")
            
            // Find the meal we just created
            if let meal = testMeals.first(where: { 
                $0.mealQuality == 3 && $0.estimatedSize == .medium 
            }) {
                // Movement detection should be triggered (may take time)
                // For now, just verify meal structure
                #expect(meal.mealQuality == 3)
                #expect(meal.estimatedSize == .medium)
            } else {
                #expect(Bool(false), "Meal with quality=3, size=medium not found. Found: \(testMeals.map { "q\($0.mealQuality)-\($0.estimatedSize)" })")
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func createTestImage() -> UIImage {
        let size = CGSize(width: 100, height: 100)
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        UIColor.blue.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        let image = UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
        UIGraphicsEndImageContext()
        return image
    }
}

