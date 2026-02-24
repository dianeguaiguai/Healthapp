import Foundation
import SwiftUI

// MARK: - Distraction Log Model
// Tracks when users log distractions during focus blocks

struct DistractionLog: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let blockId: UUID
    let distractionType: DistractionType?
    let source: DistractionSource
    let appName: String?
    
    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        blockId: UUID,
        distractionType: DistractionType? = nil,
        source: DistractionSource,
        appName: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.blockId = blockId
        self.distractionType = distractionType
        self.source = source
        self.appName = appName
    }
}

// MARK: - Distraction Type Enum
enum DistractionType: String, Codable, CaseIterable {
    case phone = "Phone"
    case person = "Person"
    case mindWandering = "Mind Wandering"
    case physical = "Physical Need"
    case other = "Other"
    
    var icon: String {
        switch self {
        case .phone: return "iphone"
        case .person: return "person.2"
        case .mindWandering: return "cloud"
        case .physical: return "figure.walk"
        case .other: return "ellipsis.circle"
        }
    }
}

// MARK: - Distraction Source
// Source type for a logged distraction: manual (user), automatic (system), or wellbeing intervention
enum DistractionSource: String, Codable, CaseIterable {
    case user
    case system
    case wellbeing // Triggered by smart alerts/shortcuts intervention
}

// MARK: - Distraction Analytics
struct DistractionAnalytics {
    let totalDistractions: Int
    let averagePerBlock: Double
    let mostCommonType: DistractionType?
    let longestFocusStreak: TimeInterval // Longest time without distraction
    let improvementPercentage: Double? // Comparison to previous week
}

// MARK: - Focus Insights
struct FocusInsight: Identifiable {
    let id = UUID()
    let type: FocusInsightType
    let title: String
    let message: String
    let icon: String
    let color: Color
}

/// Types of focus insights
enum FocusInsightType {
    case excellent
    case good
    case needsImprovement
    case poor
    case pattern
    case improvement
    case decline
}

// MARK: - Distraction App Model
struct DistractionApp: Identifiable {
    let id = UUID()
    let name: String
    let icon: String
    let category: DistractionCategory
}

// MARK: - Distraction Category Enum
enum DistractionCategory {
    case social
    case entertainment
    case news
    case games
    
    var displayName: String {
        switch self {
        case .social: return "Social Media"
        case .entertainment: return "Entertainment"
        case .news: return "News & Reading"
        case .games: return "Games"
        }
    }
}

