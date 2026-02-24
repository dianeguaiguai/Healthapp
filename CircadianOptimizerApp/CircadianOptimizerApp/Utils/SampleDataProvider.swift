//
//  SampleDataProvider.swift
//  CircadianOptimizerApp
//
//  Created for Enhanced Onboarding - Phase 1.1
//  Generates realistic sample focus blocks for demonstration during first 7 days
//

import Foundation
import SwiftUI

class SampleDataProvider {
    
    // MARK: - Sample Data Decision

    /// Check if user should see sample data
    /// Shows sample data if user has < 5 blocks AND < 7 days since onboarding
    static func shouldShowSampleData(completedBlocks: Int, daysSinceOnboarding: Int) -> Bool {
        return completedBlocks < 5 && daysSinceOnboarding < 7
    }
    
    // MARK: - Sample Block Generation
    
    /// Generate realistic sample focus blocks based on user's onboarding preferences
    static func getSampleBlocks(for userPreferences: UserPreferencesManager) -> [FocusBlock] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)
        
        // Get today's date at specific times
        let today = Date()
        
        var sampleBlocks: [FocusBlock] = []
        
        // Morning deep work (2-3 hours after waking)
        if let morningTime = calendar.date(bySettingHour: wakeHour + 2, minute: 0, second: 0, of: today) {
            let morningBlock = createSampleBlock(
                title: "Deep Work Session",
                startTime: morningTime,
                duration: 90 * 60, // 90 minutes
                type: .deepWork,
                energyLevel: 5,
                contextTags: [.motivated, .goodSleep]
            )
            sampleBlocks.append(morningBlock)
        }
        
        // Mid-morning creative (3-4 hours after waking)
        if let midMorningTime = calendar.date(bySettingHour: wakeHour + 3, minute: 30, second: 0, of: today) {
            let creativeBlock = createSampleBlock(
                title: "Creative Brainstorming",
                startTime: midMorningTime,
                duration: 60 * 60, // 60 minutes
                type: .creative,
                energyLevel: 4,
                contextTags: [.hadCoffee, .motivated]
            )
            sampleBlocks.append(creativeBlock)
        }
        
        // Afternoon learning or admin (post-lunch)
        if let afternoonTime = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) {
            let afternoonBlock = createSampleBlock(
                title: "Learning Session",
                startTime: afternoonTime,
                duration: 45 * 60, // 45 minutes
                type: .learning,
                energyLevel: 3,
                contextTags: [.postMeal]
            )
            sampleBlocks.append(afternoonBlock)
        }
        
        // Late afternoon admin (lower energy)
        if let lateAfternoonTime = calendar.date(bySettingHour: 16, minute: 0, second: 0, of: today) {
            let adminBlock = createSampleBlock(
                title: "Email & Admin Tasks",
                startTime: lateAfternoonTime,
                duration: 30 * 60, // 30 minutes
                type: .admin,
                energyLevel: 3,
                contextTags: []
            )
            sampleBlocks.append(adminBlock)
        }
        
        return sampleBlocks
    }
    
    // MARK: - Helper Method
    
    /// Create a sample focus block with feedback already submitted
    private static func createSampleBlock(
        title: String,
        startTime: Date,
        duration: TimeInterval,
        type: FocusBlockType,
        energyLevel: Int,
        contextTags: [ContextTag]
    ) -> FocusBlock {
        // Get TCM phase for the time
        let hour = Calendar.current.component(.hour, from: startTime)
        let tcmPhase = SmartRecommendationEngine.getTCMPhaseForHour(hour)
        
        // Create block
        var block = FocusBlock(
            title: title,
            startTime: startTime,
            duration: duration,
            tcmPhase: tcmPhase,
            type: type,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil
        )
        
        // Add feedback (simulate completed block)
        block.reportedEnergyLevel = energyLevel
        block.contextTags = contextTags
        block.feedbackSubmittedAt = startTime.addingTimeInterval(duration)
        
        return block
    }
    
    // MARK: - Sample Energy Patterns
    
    /// Generate sample energy pattern data for demonstration
    static func getSampleEnergyPatterns() -> [EnergyProfile] {
        var patterns: [EnergyProfile] = []
        
        // Create sample patterns for key hours
        let sampleHours: [(hour: Int, score: Double, samples: Int)] = [
            (6, 2.5, 3),  // Early morning - low
            (7, 3.0, 5),  // Waking up - medium
            (8, 3.5, 6),  // Rising energy
            (9, 4.5, 8),  // Peak morning energy
            (10, 4.8, 7), // Peak continues
            (11, 4.2, 6), // Still high
            (12, 3.5, 5), // Lunch dip
            (13, 3.0, 6), // Post-lunch low
            (14, 3.2, 7), // Recovery
            (15, 3.8, 5), // Afternoon boost
            (16, 3.5, 6), // Declining
            (17, 3.0, 4), // Low
            (18, 2.8, 3), // Evening low
            (19, 2.5, 3), // Dinner time
            (20, 2.0, 2), // Winding down
        ]
        
        for (hour, score, sampleCount) in sampleHours {
            var profile = EnergyProfile(hour: hour)
            profile.avgReportedScore = score
            profile.samples = sampleCount
            profile.lastUpdated = Date()
            patterns.append(profile)
        }
        
        return patterns
    }
    
    // MARK: - Sample Insights
    
    /// Generate sample insights for demonstration
    static func getSampleInsights(for userPreferences: UserPreferencesManager) -> [EnergyInsight] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)
        let peakHour = wakeHour + 2
        
        return [
            EnergyInsight(
                type: .energyPeak,
                title: "Morning Peak Detected",
                message: "Your energy is consistently highest around \(peakHour):00 AM. Perfect for deep work!",
                confidence: 0.85,
                actionable: true,
                relevantHours: [peakHour, peakHour + 1],
                relevantTags: [.motivated, .goodSleep]
            ),
            EnergyInsight(
                type: .energyDip,
                title: "Post-Lunch Energy Dip",
                message: "You typically experience lower energy around 2-3 PM. Schedule lighter tasks during this window.",
                confidence: 0.78,
                actionable: true,
                relevantHours: [14, 15],
                relevantTags: [.postMeal]
            ),
            EnergyInsight(
                type: .contextualPattern,
                title: "Coffee Boosts Performance",
                message: "Blocks tagged with 'Had Coffee' show 15% higher energy scores.",
                confidence: 0.72,
                actionable: false,
                relevantHours: [],
                relevantTags: [.hadCoffee]
            )
        ]
    }
}

