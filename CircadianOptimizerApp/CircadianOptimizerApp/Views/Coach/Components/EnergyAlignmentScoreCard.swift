import SwiftUI

// MARK: - Energy Alignment Score Card
struct EnergyAlignmentScoreCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRangeDays: Int

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(Color.emeraldGreen)
                        .font(.title2)
                    Text("Energy Alignment")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Alignment Score & Status
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Alignment Score")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Circle()
                                .fill(getAlignmentColor())
                                .frame(width: 12, height: 12)
                            Text(getAlignmentLevel())
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("Optimization Potential")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(getOptimizationPotential())
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getOptimizationColor())
                    }
                }

                // Alignment Gauge
                AlignmentGaugeChart(
                    alignmentScore: getAlignmentScore(),
                    maxScore: 100
                )

                // Weekly Alignment Trends
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Alignment History")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    WeeklyAlignmentChart(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )
                }

                // Alignment Insights
                VStack(alignment: .leading, spacing: 8) {
                    Text("Optimization Opportunities")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        AlignmentInsightRow(
                            icon: getTopMisalignmentIcon(),
                            text: getTopMisalignmentInsight(),
                            color: .red
                        )

                        AlignmentInsightRow(
                            icon: "lightbulb.fill",
                            text: getOptimizationSuggestion(),
                            color: .orange
                        )

                        AlignmentInsightRow(
                            icon: "checkmark.circle.fill",
                            text: getBestAlignmentInsight(),
                            color: Color.emeraldGreen
                        )
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getAlignmentScore() -> Double {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            // Calculate debt when required energy exceeds available energy
            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                let debtPoints = deficit * (block.duration / AppConstants.Duration.oneHour) // Scale by duration in hours
                totalDebt += debtPoints
            }
        }

        // Normalize to 0-100 scale
        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(recentBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }

    private func getAlignmentLevel() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Excellent"
        case 60..<80: return "Good"
        case 40..<60: return "Fair"
        case 20..<40: return "Poor"
        default: return "Critical"
        }
    }

    private func getAlignmentColor() -> Color {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }

    private func getOptimizationPotential() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Optimized"
        case 60..<80: return "Good"
        case 40..<60: return "Moderate"
        case 20..<40: return "High"
        default: return "Critical"
        }
    }

    private func getOptimizationColor() -> Color {
        let score = getAlignmentScore()
        return score >= 60 ? Color.emeraldGreen : .orange
    }

    private func getTopMisalignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        var misalignments: [(activity: String, deficit: Double)] = []

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                misalignments.append((activity: block.type.rawValue, deficit: deficit))
            }
        }

        if let worst = misalignments.max(by: { $0.deficit < $1.deficit }) {
            return "\(worst.activity) scheduled during low energy periods"
        }

        return "Good energy alignment overall"
    }

    private func getTopMisalignmentIcon() -> String {
        return getAlignmentScore() < 60 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
    }

    private func getOptimizationSuggestion() -> String {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else {
            return "Start scheduling focus blocks to unlock optimization suggestions"
        }

        // Build hour-level misalignment map
        var hourMisalignments: [Int: (deficit: Double, count: Int, activities: Set<String>)] = [:]

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(
                    SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
                )

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(
                for: ActivityTypeMapper.activityType(for: block.type)
            )

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                var existing = hourMisalignments[hour] ?? (deficit: 0.0, count: 0, activities: Set<String>())
                existing.deficit += deficit
                existing.count += 1
                existing.activities.insert(block.type.rawValue)
                hourMisalignments[hour] = existing
            }
        }

        // Find worst misaligned hour
        guard let worstHour = hourMisalignments.max(by: { $0.value.deficit < $1.value.deficit }) else {
            return "Your energy alignment is excellent - keep up the current scheduling pattern!"
        }

        let hour = worstHour.key
        let deficit = worstHour.value.deficit
        let count = worstHour.value.count
        let activities = Array(worstHour.value.activities).sorted().joined(separator: ", ")

        // Get user's peak hours
        let peakHours = UserPreferencesManager.shared.peakEnergyHours

        // Check if misalignment is during peak hours (wrong activity type) or off-peak (wrong timing)
        if peakHours.contains(hour) {
            // Already during peak time but still misaligned - might be wrong activity or overload
            return "Tasks at \(hour):00 show energy deficit. Consider lighter activities or add breaks during this time."
        } else if let betterHour = peakHours.first {
            // Suggest moving to peak hours
            let hourString = String(format: "%d:00", hour)
            let betterHourString = String(format: "%d:00", betterHour)
            return "Move \(count) block\(count == 1 ? "" : "s") (\(activities)) from \(hourString) to \(betterHourString) for \(String(format: "%.1f", deficit)) more energy points"
        } else {
            // No peak hours set - general advice
            return "Schedule demanding work 2-4 hours after waking for optimal energy alignment"
        }
    }

    private func getBestAlignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return "Start scheduling focus blocks to track alignment" }

        let alignedBlocks = recentBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            return availableEnergy >= requiredEnergy - 1.0 // Within 1 point is considered aligned
        }

        let alignmentRate = Int((Double(alignedBlocks.count) / Double(recentBlocks.count)) * 100)
        return "\(alignmentRate)% of your blocks are well energy-aligned"
    }

    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRangeDays, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
}

// MARK: - Alignment Gauge Chart
struct AlignmentGaugeChart: View {
    let alignmentScore: Double
    let maxScore: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Alignment Level")
                .font(.caption)
                .foregroundColor(.secondary)

            ZStack {
                // Background gauge
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Debt level gauge
                Circle()
                    .trim(from: 0, to: CGFloat(alignmentScore / maxScore) * 0.75)
                    .stroke(getGaugeColor(), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Center score
                VStack(spacing: 2) {
                    Text("\(Int(alignmentScore))")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(getGaugeColor())

                    Text("alignment %")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func getGaugeColor() -> Color {
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }
}

// MARK: - Weekly Alignment Chart
struct WeeklyAlignmentChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            // Iterate from 6 days ago to today (reversed order so today is last/rightmost)
            ForEach((0..<7).reversed(), id: \.self) { dayOffset in
                VStack(spacing: 4) {
                    Rectangle()
                        .fill(getAlignmentColor(for: dayOffset))
                        .frame(width: 24, height: max(8, getAlignmentHeight(for: dayOffset)))
                        .cornerRadius(4)
                        .overlay(
                            // Highlight today with border
                            dayOffset == 0 ?
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color.red, lineWidth: 2) :
                                nil
                        )

                    Text(getDayLabel(for: dayOffset))
                        .font(.caption2)
                        .foregroundColor(dayOffset == 0 ? .red : .secondary)
                        .fontWeight(dayOffset == 0 ? .semibold : .regular)
                }
            }
        }
        .frame(height: 40)
    }

    private func getAlignmentColor(for dayOffset: Int) -> Color {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen.opacity(0.7)
        case 60..<80: return .yellow.opacity(0.7)
        case 40..<60: return .orange.opacity(0.7)
        default: return .red.opacity(0.7)
        }
    }

    private func getAlignmentHeight(for dayOffset: Int) -> CGFloat {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        return CGFloat(max(8, alignmentScore / 100 * 32))
    }

    private func getDayLabel(for dayOffset: Int) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        return DateFormatterCache.dayOfWeekLetter.string(from: day)
    }

    private func getDailyAlignmentScore(for dayOffset: Int) -> Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        let dayBlocks = focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: day)
        }

        guard !dayBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in dayBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                totalDebt += deficit * (block.duration / AppConstants.Duration.oneHour)
            }
        }

        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(dayBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }
}

// MARK: - Alignment Insight Row
struct AlignmentInsightRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.caption)

            Text(text)
                .font(.footnote)
                .foregroundColor(.primary)

            Spacer()
        }
    }
}

// MARK: - Coaching Insights Card
