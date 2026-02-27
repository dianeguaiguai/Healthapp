import Foundation

// MARK: - Learning Stage

/// Represents the current learning stage of the adaptive energy prediction system
///
/// The system automatically evolves through these stages as more feedback is collected:
/// - Unified: Simple averaging, all feedback valued equally
/// - Quality Weighted: Duration and recency affect feedback weight
/// - Context Aware: Pattern detection and context analysis active
enum LearningStage: String, Codable {
    case unified = "unified"
    case qualityWeighted = "qualityWeighted"
    case contextAware = "contextAware"

    var displayName: String {
        switch self {
        case .unified:
            return "Building Profile"
        case .qualityWeighted:
            return "Learning Patterns"
        case .contextAware:
            return "Expert Mode"
        }
    }

    var icon: String {
        switch self {
        case .unified:
            return "chart.bar.fill"
        case .qualityWeighted:
            return "chart.line.uptrend.xyaxis"
        case .contextAware:
            return "brain.head.profile"
        }
    }

    var description: String {
        switch self {
        case .unified:
            return "Collecting initial data. All feedback counts equally."
        case .qualityWeighted:
            return "Analyzing patterns. Duration and recency now matter."
        case .contextAware:
            return "Advanced intelligence. Pattern detection and context analysis active."
        }
    }

    /// Features available in this stage
    var features: [String] {
        switch self {
        case .unified:
            return [
                "TCM base predictions",
                "Onboarding preferences (50%)",
                "Sleep debt adjustment",
                "Simple feedback averaging"
            ]
        case .qualityWeighted:
            return [
                "All Unified features",
                "Duration weighting",
                "Recency boost (7-day)",
                "Quality confidence scoring"
            ]
        case .contextAware:
            return [
                "All Quality Weighted features",
                "Day-of-week patterns",
                "Context tag analysis",
                "Performance correlation",
                "Anomaly detection"
            ]
        }
    }

    /// Next stage unlock threshold
    var nextStageRequirement: String? {
        switch self {
        case .unified:
            return "20 feedback samples + 5 hours covered"
        case .qualityWeighted:
            return "100 feedback samples + 10 hours covered"
        case .contextAware:
            return nil  // Final stage
        }
    }
}

// MARK: - System Metrics

/// Metrics used to determine learning stage and track system health
struct SystemMetrics {
    let totalSamples: Int
    let hoursCovered: Int  // Hours with at least 1 sample
    let contextTagUsage: Double  // % of samples with context tags
    let avgSamplesPerHour: Double
    let focusBlockRatio: Double  // % of samples from focus blocks vs check-ins
    let recentActivityDays: Int  // Days with activity in last 30 days

    /// Calculate current learning stage based on metrics
    func determineLearningStage() -> LearningStage {
        // Stage 3: Context Aware (most advanced)
        if totalSamples >= 100
            && hoursCovered >= 10
            && contextTagUsage >= 0.20 {
            return .contextAware
        }

        // Stage 2: Quality Weighted (intermediate)
        if totalSamples >= 20
            && hoursCovered >= 5 {
            return .qualityWeighted
        }

        // Stage 1: Unified (beginner)
        return .unified
    }

    /// Progress to next stage (0.0 to 1.0)
    func progressToNextStage(currentStage: LearningStage) -> Double {
        switch currentStage {
        case .unified:
            // Need 20 samples + 5 hours
            let sampleProgress = min(1.0, Double(totalSamples) / 20.0)
            let hourProgress = min(1.0, Double(hoursCovered) / 5.0)
            return (sampleProgress + hourProgress) / 2.0

        case .qualityWeighted:
            // Need 100 samples + 10 hours + 20% context usage
            let sampleProgress = min(1.0, Double(totalSamples) / 100.0)
            let hourProgress = min(1.0, Double(hoursCovered) / 10.0)
            let contextProgress = min(1.0, contextTagUsage / 0.20)
            return (sampleProgress + hourProgress + contextProgress) / 3.0

        case .contextAware:
            // Already at max stage
            return 1.0
        }
    }

    /// Remaining samples needed for next stage
    func remainingSamplesForNextStage(currentStage: LearningStage) -> Int? {
        switch currentStage {
        case .unified:
            return max(0, 20 - totalSamples)
        case .qualityWeighted:
            return max(0, 100 - totalSamples)
        case .contextAware:
            return nil  // Final stage
        }
    }
}

// MARK: - Learning Stage Engine

/// Engine for calculating system metrics and determining learning stage
class LearningStageEngine {
    /// Calculate system metrics from energy profiles
    static func calculateMetrics(from profiles: [Int: EnergyProfile]) -> SystemMetrics {
        var totalSamples = 0
        var hoursCovered = 0
        var totalContextTags = 0
        var samplesWithContext = 0
        var focusBlockCount = 0
        var checkInCount = 0
        var uniqueActiveDays = Set<String>()

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"

        for (_, profile) in profiles {
            if profile.samples > 0 {
                hoursCovered += 1
                totalSamples += profile.samples

                // Analyze feedback history
                for point in profile.feedbackHistory {
                    // Context tag usage
                    if !point.contextTags.isEmpty {
                        samplesWithContext += 1
                        totalContextTags += point.contextTags.count
                    }

                    // Source breakdown
                    switch point.source {
                    case .focusBlock:
                        focusBlockCount += 1
                    case .quickCheckIn:
                        checkInCount += 1
                    case .morningReflection:
                        checkInCount += 1 // Count morning reflections as check-ins for stage analysis
                    case .eveningReflection:
                        checkInCount += 1 // Count evening reflections as check-ins for stage analysis
                    }

                    // Recent activity tracking
                    let dayKey = dateFormatter.string(from: point.timestamp)
                    if point.ageInDays <= 30 {
                        uniqueActiveDays.insert(dayKey)
                    }
                }
            }
        }

        let contextTagUsage = totalSamples > 0 ? Double(samplesWithContext) / Double(totalSamples) : 0.0
        let avgSamplesPerHour = hoursCovered > 0 ? Double(totalSamples) / Double(hoursCovered) : 0.0
        let focusBlockRatio = totalSamples > 0 ? Double(focusBlockCount) / Double(totalSamples) : 0.0

        return SystemMetrics(
            totalSamples: totalSamples,
            hoursCovered: hoursCovered,
            contextTagUsage: contextTagUsage,
            avgSamplesPerHour: avgSamplesPerHour,
            focusBlockRatio: focusBlockRatio,
            recentActivityDays: uniqueActiveDays.count
        )
    }
}
