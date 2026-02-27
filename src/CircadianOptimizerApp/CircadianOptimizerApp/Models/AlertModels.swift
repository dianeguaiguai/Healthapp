import SwiftUI
import Foundation

// MARK: - Circadian Alert Models

struct CircadianAlert {
    let id: UUID
    let type: CircadianAlertType
    let priority: CircadianAlertPriority
    let title: String
    let message: String
    let actionTitle: String
    let timeWindow: String
    let tcmContext: String
}

enum CircadianAlertType {
    case morningLight
    case caffeineDelay
    case nsdr
    case exercisePeak
    case lightReduction
    case sleepPrep
    case lateEating
}

enum CircadianAlertPriority {
    case high
    case medium
    case low

    var color: Color {
        switch self {
        case .high: return .red
        case .medium: return .orange
        case .low: return .blue
        }
    }
}
