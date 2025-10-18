import SwiftUI

// MARK: - Coaching Insights Card
struct CoachingInsightsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @ObservedObject private var userPrefs = UserPreferencesManager.shared

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(Color.primaryRed)
                        .font(.title2)
                    Text("Coaching Insights")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                let insights = generateInsights()

                if insights.isEmpty {
                    // Empty state with progress
                    let completedBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count
                    let minimumBlocksNeeded = 3
                    let blocksRemaining = max(0, minimumBlocksNeeded - completedBlocks)

                    VStack(spacing: 12) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.largeTitle)
                            .foregroundColor(.secondary.opacity(0.5))

                        if blocksRemaining > 0 {
                            Text("Complete \(blocksRemaining) more block\(blocksRemaining == 1 ? "" : "s") to unlock coaching insights")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Keep completing focus blocks to unlock insights")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(insights) { insight in
                            CoachingTip(
                                type: insight.type,
                                title: insight.title,
                                message: insight.message
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Insight Generation

    private func generateInsights() -> [CoachingInsight] {
        var insights: [CoachingInsight] = []
        let recentBlocks = getRecentBlocks(days: 7)

        guard !recentBlocks.isEmpty else { return [] }

        // Insight 1: Energy Alignment Quality
        if let alignmentInsight = calculateEnergyAlignment(blocks: recentBlocks) {
            insights.append(alignmentInsight)
        }

        // Insight 2: Schedule Optimization Opportunity
        if let scheduleInsight = findScheduleOptimization(blocks: recentBlocks) {
            insights.append(scheduleInsight)
        }

        // Insight 3: Energy Debt Warning
        if let debtInsight = checkEnergyDebt(blocks: recentBlocks) {
            insights.append(debtInsight)
        }

        return Array(insights.prefix(3))
    }

    private func getRecentBlocks(days: Int) -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter {
            $0.startTime >= cutoffDate && $0.status == .completed
        }
    }

    private func calculateEnergyAlignment(blocks: [FocusBlockManager.FocusBlock]) -> CoachingInsight? {
        let highDemandActivities: [FocusBlockManager.FocusBlockType] = [.deepWork, .creative, .learning]
        let highDemandBlocks = blocks.filter { highDemandActivities.contains($0.type) }

        guard !highDemandBlocks.isEmpty else { return nil }

        // Calculate how many are during peak hours
        let userPeakHours = userPrefs.peakEnergyHours
        let alignedCount = highDemandBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            return userPeakHours.contains(hour)
        }.count

        let alignmentRate = Double(alignedCount) / Double(highDemandBlocks.count)

        if alignmentRate >= 0.8 {
            return CoachingInsight(
                type: .success,
                title: "Excellent Energy Alignment!",
                message: "You've scheduled \(Int(alignmentRate * 100))% of your deep work during peak energy hours this week."
            )
        } else if alignmentRate >= 0.5 {
            let misalignedCount = highDemandBlocks.count - alignedCount
            return CoachingInsight(
                type: .suggestion,
                title: "Good Energy Alignment",
                message: "\(Int(alignmentRate * 100))% of deep work is well-timed. Try scheduling \(misalignedCount) more block\(misalignedCount == 1 ? "" : "s") during peak hours."
            )
        } else {
            return CoachingInsight(
                type: .warning,
                title: "Energy Misalignment",
                message: "Only \(Int(alignmentRate * 100))% of demanding work is during peak hours. Reschedule for better results."
            )
        }
    }

    private func findScheduleOptimization(blocks: [FocusBlockManager.FocusBlock]) -> CoachingInsight? {
        // Find time periods with energy dips that have activity
        var hourActivity: [Int: Int] = [:]
        for block in blocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            hourActivity[hour, default: 0] += 1
        }

        // Find afternoon hours (13-16) with activity
        let afternoonHours = (13...16).filter { hourActivity[$0] ?? 0 > 0 }

        if !afternoonHours.isEmpty {
            let avgEnergy = afternoonHours.map { hour in
                energyDisplayMode ?
                    focusBlockManager.getUserEnergyScore(for: hour) :
                    SmartRecommendationEngine.convertEnergyLevelToScore(
                        SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
                    )
            }.reduce(0.0, +) / Double(afternoonHours.count)

            if avgEnergy < 3.5 {
                let hourRange = "\(afternoonHours.min() ?? 13):00-\(afternoonHours.max() ?? 16):00"
                return CoachingInsight(
                    type: .suggestion,
                    title: "Optimize Afternoon Schedule",
                    message: "Your energy dips during \(hourRange). Consider lighter tasks or breaks during this time."
                )
            }
        }

        return nil
    }

    private func checkEnergyDebt(blocks: [FocusBlockManager.FocusBlock]) -> CoachingInsight? {
        let highDemandActivities: [FocusBlockManager.FocusBlockType] = [.deepWork, .creative, .learning]

        var misalignedBlocks: [FocusBlockManager.FocusBlock] = []

        for block in blocks where highDemandActivities.contains(block.type) {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(
                    SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
                )

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(
                for: ActivityTypeMapper.activityType(for: block.type)
            )

            if requiredEnergy > availableEnergy + 1.0 {
                misalignedBlocks.append(block)
            }
        }

        if misalignedBlocks.count >= 3 {
            return CoachingInsight(
                type: .warning,
                title: "Energy Debt Alert",
                message: "\(misalignedBlocks.count) high-demand tasks scheduled during low energy periods. Consider rescheduling."
            )
        } else if misalignedBlocks.count > 0 {
            return CoachingInsight(
                type: .suggestion,
                title: "Minor Energy Misalignment",
                message: "\(misalignedBlocks.count) task\(misalignedBlocks.count == 1 ? "" : "s") could be better timed for higher energy periods."
            )
        }

        return nil
    }
}

// MARK: - Coaching Insight Model
struct CoachingInsight: Identifiable {
    let id = UUID()
    let type: CoachingTip.TipType
    let title: String
    let message: String
}

// MARK: - Coaching Tip
struct CoachingTip: View {
    enum TipType {
        case success, suggestion, warning

        var color: Color {
            switch self {
            case .success: return Color.emeraldGreen
            case .suggestion: return Color.skyBlue
            case .warning: return .orange
            }
        }

        var icon: String {
            switch self {
            case .success: return "checkmark.circle.fill"
            case .suggestion: return "lightbulb.fill"
            case .warning: return "exclamationmark.triangle.fill"
            }
        }
    }

    let type: TipType
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: type.icon)
                .foregroundColor(type.color)
                .font(.title3)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(message)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Energy Optimization Tips Card
