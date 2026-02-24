//
//  InterventionAnalytics.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import Foundation

/// Analytics service for tracking and analyzing intervention effectiveness
class InterventionAnalytics: ObservableObject {
    static let shared = InterventionAnalytics()
    
    @Published private(set) var weeklyStats: WeeklyInterventionStats?
    @Published private(set) var insights: [InterventionInsight] = []
    
    private init() {
        loadStats()
        generateInsights()
    }
    
    // MARK: - Public Methods
    
    /// Refreshes analytics data
    func refresh() {
        loadStats()
        generateInsights()
    }
    
    /// Gets statistics for a specific time period
    func getStats(for period: TimePeriod) -> InterventionStats {
        let interventionHandler = InterventionHandler.shared
        
        // In a real implementation, you'd query historical data
        // For now, we'll use the current session data
        let total = interventionHandler.totalInterventions
        let saves = interventionHandler.totalSaves
        let bypasses = interventionHandler.totalBypasses
        
        let saveRate = interventionHandler.saveRate
        let estimatedMinutesSaved = saves * 15 // Assume 15 minutes saved per intervention
        
        return InterventionStats(
            totalInterventions: total,
            saves: saves,
            bypasses: bypasses,
            saveRate: saveRate,
            estimatedMinutesSaved: estimatedMinutesSaved,
            mostCommonApp: "Instagram", // Would be calculated from historical data
            peakInterventionHour: 14 // 2 PM - would be calculated from historical data
        )
    }
    
    // MARK: - Private Methods
    
    private func loadStats() {
        let interventionHandler = InterventionHandler.shared
        
        // Calculate weekly stats
        weeklyStats = WeeklyInterventionStats(
            totalInterventions: interventionHandler.totalInterventions,
            saves: interventionHandler.totalSaves,
            bypasses: interventionHandler.totalBypasses,
            saveRate: interventionHandler.saveRate,
            estimatedMinutesSaved: interventionHandler.totalSaves * 15,
            trend: calculateTrend()
        )
    }
    
    private func calculateTrend() -> TrendDirection {
        // In a real implementation, compare this week to last week
        // For now, return neutral
        return .neutral
    }
    
    private func generateInsights() {
        insights = []
        
        guard let stats = weeklyStats else { return }
        
        // Insight 1: Success rate
        if stats.saveRate > 0.7 {
            insights.append(InterventionInsight(
                icon: "checkmark.circle.fill",
                iconColor: .green,
                title: "Great Self-Control!",
                message: "You're resisting distractions \(Int(stats.saveRate * 100))% of the time",
                priority: .high
            ))
        } else if stats.saveRate > 0.5 {
            insights.append(InterventionInsight(
                icon: "chart.line.uptrend.xyaxis",
                iconColor: .blue,
                title: "Making Progress",
                message: "You're saving \(Int(stats.saveRate * 100))% of your peak energy time",
                priority: .medium
            ))
        } else {
            insights.append(InterventionInsight(
                icon: "lightbulb.fill",
                iconColor: .yellow,
                title: "Room for Improvement",
                message: "Try completing the mindfulness challenges to build better habits",
                priority: .medium
            ))
        }
        
        // Insight 2: Time saved
        if stats.estimatedMinutesSaved > 60 {
            let hours = stats.estimatedMinutesSaved / 60
            let minutes = stats.estimatedMinutesSaved % 60
            insights.append(InterventionInsight(
                icon: "clock.fill",
                iconColor: .purple,
                title: "Time Reclaimed",
                message: "You've saved approximately \(hours)h \(minutes)m this week",
                priority: .high
            ))
        }
        
        // Insight 3: Trend
        if stats.trend == .improving {
            insights.append(InterventionInsight(
                icon: "arrow.up.circle.fill",
                iconColor: .green,
                title: "Upward Trend",
                message: "Your save rate is improving compared to last week",
                priority: .medium
            ))
        }
    }
}

// MARK: - Supporting Types

struct InterventionStats {
    let totalInterventions: Int
    let saves: Int
    let bypasses: Int
    let saveRate: Double
    let estimatedMinutesSaved: Int
    let mostCommonApp: String
    let peakInterventionHour: Int
}

struct WeeklyInterventionStats {
    let totalInterventions: Int
    let saves: Int
    let bypasses: Int
    let saveRate: Double
    let estimatedMinutesSaved: Int
    let trend: TrendDirection
}

struct InterventionInsight: Identifiable {
    let id = UUID()
    let icon: String
    let iconColor: Color
    let title: String
    let message: String
    let priority: Priority
    
    enum Priority {
        case high, medium, low
    }
}

enum TrendDirection {
    case improving
    case declining
    case neutral
}

enum TimePeriod {
    case today
    case week
    case month
    case all
}

import SwiftUI



