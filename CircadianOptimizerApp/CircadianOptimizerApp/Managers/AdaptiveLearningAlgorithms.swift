import Foundation

// MARK: - Adaptive Learning Algorithms

/// Stage-specific algorithms for the adaptive learning system
///
/// Provides calculation methods for each learning stage:
/// - Stage 1 (Unified): Simple averaging with source confidence
/// - Stage 2 (Quality Weighted): Duration + recency multipliers
/// - Stage 3 (Context Aware): Pattern detection + context analysis
struct AdaptiveLearningAlgorithms {

    // MARK: - Stage 1: Unified (Simple)

    /// Calculate energy score using simple averaging with source confidence
    ///
    /// All feedback is valued, weighted only by source type:
    /// - Focus blocks: 1.0x confidence
    /// - Quick check-ins: 0.7x confidence
    static func calculateUnifiedScore(feedbackHistory: [FeedbackDataPoint]) -> Double {
        guard !feedbackHistory.isEmpty else { return 3.0 }

        // Filter to recent data (last 7 days for fast adaptation)
        let recentFeedback = feedbackHistory.within(days: 7)
        guard !recentFeedback.isEmpty else { return 3.0 }

        // Apply source-based confidence weights
        let weights = recentFeedback.map { $0.source.baseConfidence }

        return recentFeedback.weightedAverage(weights: weights)
    }

    // MARK: - Stage 2: Quality Weighted (Medium)

    /// Calculate energy score with duration and recency weighting
    ///
    /// Longer, more recent feedback gets higher weight:
    /// - Duration: 15min=0.5x to 90+min=2.0x
    /// - Recency: 7 days=1.5x, 30+ days=0.1x
    static func calculateQualityWeightedScore(feedbackHistory: [FeedbackDataPoint]) -> Double {
        guard !feedbackHistory.isEmpty else { return 3.0 }

        // Calculate individual weights for each feedback point
        let weights = feedbackHistory.map { point -> Double in
            var weight = point.source.baseConfidence

            // Duration multiplier (longer sessions = more reliable)
            if let duration = point.duration {
                weight *= durationWeight(duration)
            } else {
                // Check-ins get lower weight since no duration
                weight *= 0.3
            }

            // Recency multiplier (recent data matters more)
            weight *= recencyWeight(point.ageInSeconds)

            return weight
        }

        return feedbackHistory.weightedAverage(weights: weights)
    }

    // MARK: - Stage 3: Context Aware (Advanced)

    /// Calculate energy score with pattern detection and context analysis
    ///
    /// Includes all Quality Weighted features plus:
    /// - Day-of-week patterns
    /// - Context tag analysis
    /// - Performance correlation
    /// - Anomaly detection
    static func calculateContextAwareScore(
        feedbackHistory: [FeedbackDataPoint],
        currentDayOfWeek: Int,
        hour: Int
    ) -> Double {
        guard !feedbackHistory.isEmpty else { return 3.0 }

        // Start with quality-weighted base score
        var score = calculateQualityWeightedScore(feedbackHistory: feedbackHistory)

        // Adjust for day-of-week patterns
        if let dayPattern = detectDayOfWeekPattern(feedbackHistory: feedbackHistory, dayOfWeek: currentDayOfWeek) {
            score += dayPattern.adjustment
        }

        // Adjust for context tag patterns
        if let contextEffect = analyzeContextPatterns(feedbackHistory: feedbackHistory) {
            score += contextEffect
        }

        // Bound to valid range
        return max(0.5, min(6.0, score))
    }

    // MARK: - Helper Functions

    /// Calculate duration weight (0.5x to 2.0x)
    private static func durationWeight(_ duration: TimeInterval) -> Double {
        let minutes = duration / 60.0

        switch minutes {
        case 0..<15:
            return 0.3  // Very short - unreliable
        case 15..<30:
            return 0.5  // Short
        case 30..<60:
            return 1.0  // Standard
        case 60..<90:
            return 1.5  // Long - very reliable
        default:
            return 2.0  // Very long - extremely reliable
        }
    }

    /// Calculate recency weight (1.5x to 0.1x decay)
    private static func recencyWeight(_ ageInSeconds: TimeInterval) -> Double {
        let ageInDays = ageInSeconds / AppConstants.Duration.oneDay

        switch ageInDays {
        case 0..<7:
            return 1.5  // Last week - very relevant
        case 7..<14:
            return 1.0  // Last 2 weeks - relevant
        case 14..<30:
            return 0.5  // Last month - somewhat relevant
        default:
            return 0.1  // Old data - minimal weight
        }
    }

    /// Detect day-of-week energy pattern
    private static func detectDayOfWeekPattern(
        feedbackHistory: [FeedbackDataPoint],
        dayOfWeek: Int
    ) -> DayPattern? {
        // Need at least 12 samples for pattern detection (2 weeks of data minimum)
        guard feedbackHistory.count >= 12 else { return nil }

        // Group by day of week
        let grouped = Dictionary(grouping: feedbackHistory, by: { $0.dayOfWeek })

        guard let todaysSamples = grouped[dayOfWeek], todaysSamples.count >= 3 else {
            return nil
        }

        // Calculate average for this day
        let todaysAverage = todaysSamples.map { Double($0.energyScore) }.reduce(0, +) / Double(todaysSamples.count)

        // Calculate overall average
        let overallAverage = feedbackHistory.map { Double($0.energyScore) }.reduce(0, +) / Double(feedbackHistory.count)

        // Significant deviation threshold (> 15%)
        let deviation = todaysAverage - overallAverage
        if abs(deviation) > 0.75 {  // 0.75 on a 5-point scale ≈ 15%
            return DayPattern(
                dayOfWeek: dayOfWeek,
                adjustment: deviation * 0.3  // Apply 30% of detected pattern
            )
        }

        return nil
    }

    /// Analyze context tag patterns for predictive adjustments
    private static func analyzeContextPatterns(feedbackHistory: [FeedbackDataPoint]) -> Double? {
        // Need significant data for context analysis
        guard feedbackHistory.count >= 20 else { return nil }

        let samplesWithContext = feedbackHistory.filter { !$0.contextTags.isEmpty }
        guard samplesWithContext.count >= 5 else { return nil }

        // Calculate correlation scores for each context tag
        let tagCorrelations = calculateTagCorrelations(feedbackHistory: feedbackHistory)

        // Find tags that appear in recent feedback (last 3 samples)
        let recentSamples = feedbackHistory.sorted { $0.timestamp > $1.timestamp }.prefix(3)
        var recentTags: Set<FocusBlockManager.ContextTag> = []
        for sample in recentSamples {
            recentTags.formUnion(sample.contextTags)
        }

        // Apply adjustments based on detected patterns
        var totalAdjustment: Double = 0.0
        var adjustmentCount = 0

        for tag in recentTags {
            if let correlation = tagCorrelations[tag], abs(correlation.impact) > 0.3 {
                // Only apply significant correlations (>0.3 on 5-point scale)
                totalAdjustment += correlation.impact * 0.5  // Apply 50% of detected correlation
                adjustmentCount += 1
            }
        }

        // Average the adjustments if multiple tags found
        guard adjustmentCount > 0 else { return nil }
        return totalAdjustment / Double(adjustmentCount)
    }

    /// Calculate correlation between context tags and energy scores
    private static func calculateTagCorrelations(
        feedbackHistory: [FeedbackDataPoint]
    ) -> [FocusBlockManager.ContextTag: TagCorrelation] {
        var correlations: [FocusBlockManager.ContextTag: TagCorrelation] = [:]

        // Overall average energy (baseline)
        let overallAverage = feedbackHistory.map { Double($0.energyScore) }.reduce(0, +) / Double(feedbackHistory.count)

        // Analyze each possible tag
        for tag in FocusBlockManager.ContextTag.allCases {
            let samplesWithTag = feedbackHistory.filter { $0.contextTags.contains(tag) }
            let samplesWithoutTag = feedbackHistory.filter { !$0.contextTags.contains(tag) }

            // Need at least 3 samples with the tag to establish correlation
            guard samplesWithTag.count >= 3, samplesWithoutTag.count >= 3 else {
                continue
            }

            // Calculate averages
            let avgWithTag = samplesWithTag.map { Double($0.energyScore) }.reduce(0, +) / Double(samplesWithTag.count)
            let avgWithoutTag = samplesWithoutTag.map { Double($0.energyScore) }.reduce(0, +) / Double(samplesWithoutTag.count)

            // Impact is the difference from baseline
            let impact = avgWithTag - overallAverage
            let confidence = min(1.0, Double(samplesWithTag.count) / 10.0)  // Max confidence at 10+ samples

            correlations[tag] = TagCorrelation(
                tag: tag,
                impact: impact,
                sampleCount: samplesWithTag.count,
                confidence: confidence,
                avgWithTag: avgWithTag,
                avgWithoutTag: avgWithoutTag
            )
        }

        return correlations
    }

    /// Get all significant tag correlations for display
    static func getSignificantTagCorrelations(
        feedbackHistory: [FeedbackDataPoint],
        minimumImpact: Double = 0.3
    ) -> [TagCorrelation] {
        let allCorrelations = calculateTagCorrelations(feedbackHistory: feedbackHistory)

        return allCorrelations.values
            .filter { abs($0.impact) >= minimumImpact && $0.sampleCount >= 3 }
            .sorted { abs($0.impact) > abs($1.impact) }  // Sort by impact magnitude
    }
}

// MARK: - Supporting Types

/// Day-of-week pattern adjustment
struct DayPattern {
    let dayOfWeek: Int
    let adjustment: Double  // -1.0 to +1.0

    var dayName: String {
        let formatter = DateFormatter()
        return formatter.weekdaySymbols[dayOfWeek - 1]
    }
}

/// Context tag correlation data
struct TagCorrelation: Identifiable {
    let id = UUID()
    let tag: FocusBlockManager.ContextTag
    let impact: Double  // Energy difference when tag is present (-2.0 to +2.0)
    let sampleCount: Int
    let confidence: Double  // 0.0 to 1.0
    let avgWithTag: Double
    let avgWithoutTag: Double

    var isPositive: Bool {
        impact > 0
    }

    var impactDescription: String {
        let absImpact = abs(impact)
        if absImpact >= 1.0 {
            return impact > 0 ? "Strong Boost" : "Strong Drain"
        } else if absImpact >= 0.5 {
            return impact > 0 ? "Moderate Boost" : "Moderate Drain"
        } else {
            return impact > 0 ? "Slight Boost" : "Slight Drain"
        }
    }

    var displayText: String {
        let sign = impact > 0 ? "+" : ""
        return "\(tag.rawValue): \(sign)\(String(format: "%.1f", impact)) energy"
    }
}
