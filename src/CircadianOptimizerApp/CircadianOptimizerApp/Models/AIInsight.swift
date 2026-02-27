import Foundation
import SwiftUI

// MARK: - AI Insight Model
/// Represents an AI-detected pattern or insight from user's focus block data
struct AIInsight: Identifiable {
    let id: String
    let type: InsightType
    let title: String
    let explanation: String
    let expectedImpact: Int? // Percentage improvement expected
    let confidence: Double // 0.0 - 1.0
    let dataPoints: Int // Number of blocks analyzed
    
    enum InsightType {
        case pattern        // Detected pattern (e.g., Monday struggles)
        case optimization   // Optimization opportunity (e.g., activity timing swap)
        case warning        // Warning about negative pattern (e.g., overload)
        
        var color: Color {
            switch self {
            case .pattern: return .blue
            case .optimization: return .emeraldGreen
            case .warning: return .orange
            }
        }
        
        var icon: String {
            switch self {
            case .pattern: return "chart.line.uptrend.xyaxis"
            case .optimization: return "lightbulb.fill"
            case .warning: return "exclamationmark.triangle.fill"
            }
        }
    }
    
    var confidenceLevel: String {
        switch confidence {
        case 0.9...1.0: return "Very High"
        case 0.7..<0.9: return "High"
        case 0.5..<0.7: return "Moderate"
        default: return "Low"
        }
    }
}

