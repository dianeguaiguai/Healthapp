import Foundation

// MARK: - Feedback Data Point

/// Represents a single energy feedback data point with full metadata
///
/// Used by the adaptive learning system to track feedback history
/// and apply stage-specific weighting algorithms.
struct FeedbackDataPoint: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let energyScore: Int  // 1-5 scale
    let duration: TimeInterval?  // nil for quick check-ins
    let contextTags: [FocusBlockManager.ContextTag]
    let performanceScore: Int?  // 1-5 scale, nil for check-ins
    let source: FeedbackSource

    init(
        id: UUID = UUID(),
        timestamp: Date,
        energyScore: Int,
        duration: TimeInterval? = nil,
        contextTags: [FocusBlockManager.ContextTag] = [],
        performanceScore: Int? = nil,
        source: FeedbackSource
    ) {
        self.id = id
        self.timestamp = timestamp
        self.energyScore = energyScore
        self.duration = duration
        self.contextTags = contextTags
        self.performanceScore = performanceScore
        self.source = source
    }

    // MARK: - Computed Properties

    /// Age of the feedback in days
    var ageInDays: Int {
        let interval = Date().timeIntervalSince(timestamp)
        return Int(interval / AppConstants.Duration.oneDay)
    }

    /// Age of the feedback in seconds
    var ageInSeconds: TimeInterval {
        return Date().timeIntervalSince(timestamp)
    }

    /// Day of week (1=Sunday, 7=Saturday)
    var dayOfWeek: Int {
        return Calendar.current.component(.weekday, from: timestamp)
    }

    /// Hour of day (0-23)
    var hour: Int {
        return Calendar.current.component(.hour, from: timestamp)
    }

    /// Whether this is a focus block feedback (has duration)
    var isFocusBlock: Bool {
        return duration != nil
    }

    /// Whether this is a quick check-in (no duration)
    var isQuickCheckIn: Bool {
        return duration == nil
    }
}

// MARK: - Feedback Source

/// Source of the feedback data
enum FeedbackSource: String, Codable {
    case focusBlock = "focusBlock"
    case quickCheckIn = "quickCheckIn"

    /// Base confidence level for this source type
    var baseConfidence: Double {
        switch self {
        case .focusBlock:
            return 1.0  // High confidence (verified activity)
        case .quickCheckIn:
            return 0.7  // Lower confidence (quick self-report)
        }
    }

    var displayName: String {
        switch self {
        case .focusBlock:
            return "Focus Block"
        case .quickCheckIn:
            return "Quick Check-in"
        }
    }
}

// MARK: - Helper Extensions

extension Array where Element == FeedbackDataPoint {
    /// Filter feedback points within a specific time window
    func within(days: Int) -> [FeedbackDataPoint] {
        let cutoff = Date().addingTimeInterval(-Double(days) * AppConstants.Duration.oneDay)
        return self.filter { $0.timestamp >= cutoff }
    }

    /// Filter feedback points for a specific hour
    func forHour(_ hour: Int) -> [FeedbackDataPoint] {
        return self.filter { $0.hour == hour }
    }

    /// Filter feedback points for a specific day of week
    func forDayOfWeek(_ dayOfWeek: Int) -> [FeedbackDataPoint] {
        return self.filter { $0.dayOfWeek == dayOfWeek }
    }

    /// Filter only focus block feedback
    var focusBlocksOnly: [FeedbackDataPoint] {
        return self.filter { $0.isFocusBlock }
    }

    /// Filter only quick check-ins
    var checkInsOnly: [FeedbackDataPoint] {
        return self.filter { $0.isQuickCheckIn }
    }

    /// Calculate weighted average energy score
    func weightedAverage(weights: [Double]) -> Double {
        guard !isEmpty, weights.count == count else { return 3.0 }

        let weightedSum = zip(self, weights).reduce(0.0) { result, pair in
            result + Double(pair.0.energyScore) * pair.1
        }

        let totalWeight = weights.reduce(0.0, +)

        return totalWeight > 0 ? weightedSum / totalWeight : 3.0
    }
}
