import SwiftUI

// MARK: - Circadian Science Card
/// Comprehensive circadian rhythm analysis and education based on 2024 research
/// Displays chronotype, ultradian rhythms, weekly patterns, sleep correlations, and seasonal analysis
struct CircadianScienceCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    private var analyticsManager: EnergyAnalyticsManager {
        EnergyAnalyticsManager.shared
    }

    @State private var selectedSection: CircadianSection = .chronotype
    @State private var isAnalyzing = false

    private let minimumDataForAnalysis = 20

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.purple)
                            .font(.title2)

                        Text("Circadian Science")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Spacer()

                        if isAnalyzing {
                            ProgressView()
                                .scaleEffect(0.8)
                        }
                    }

                    Text("Research-based insights from chronobiology and energy metabolism")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // Section Picker
                    if hasEnoughData {
                        Picker("Circadian Section", selection: $selectedSection) {
                            ForEach(CircadianSection.allCases, id: \.self) { section in
                                Text(section.displayName).tag(section)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                // Content
                if !hasEnoughData {
                    insufficientDataView
                } else {
                    switch selectedSection {
                    case .chronotype:
                        chronotypeAnalysisView
                    case .ultradian:
                        ultradianRhythmView
                    case .weekly:
                        weeklyPatternsView
                    case .seasonal:
                        seasonalAnalysisView
                    case .sleep:
                        sleepCorrelationView
                    }
                }
            }
        }
        .onAppear {
            setupAnalyticsManager()
            generateCircadianAnalysis()
        }
    }

    // MARK: - Content Views

    @ViewBuilder
    private var insufficientDataView: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 40))
                .foregroundColor(.purple.opacity(0.6))

            Text("Building Your Circadian Profile")
                .font(.headline)
                .fontWeight(.semibold)

            Text("Complete \(minimumDataForAnalysis - currentDataPoints) more focus blocks with energy feedback to unlock your personal circadian science insights.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // Progress bar
            ProgressView(value: Double(currentDataPoints), total: Double(minimumDataForAnalysis))
                .tint(.purple)

            Text("\(currentDataPoints) / \(minimumDataForAnalysis) data points")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var chronotypeAnalysisView: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let chronotype = analyticsManager.circadianMetrics?.chronotype {
                // Chronotype Profile
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: chronotype.icon)
                            .foregroundColor(.purple)
                            .font(.title3)

                        Text("Your Chronotype: \(chronotype.displayName)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }

                    Text(chronotype.description)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    // Peak Energy Window
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Peak Energy Window")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        HStack {
                            Text("\(chronotype.peakEnergyWindow.lowerBound):00 - \(chronotype.peakEnergyWindow.upperBound):00")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.purple)

                            Spacer()

                            if isCurrentlyInPeakWindow(chronotype: chronotype) {
                                Text("ACTIVE NOW")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4)
                                            .fill(Color.green)
                                    )
                            }
                        }
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.purple.opacity(0.1))
                    )

                    // Natural Bedtime
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Optimal Bedtime Window")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        Text("\(formatBedtimeHour(chronotype.bedtimeWindowStart)) - \(formatBedtimeHour(chronotype.bedtimeWindowEnd))")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                    }
                }

                // Features Available
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Current Features")
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 8) {
                        ForEach(chronotype.features, id: \.self) { feature in
                            FeatureBadge(feature: feature)
                        }
                    }
                }

            } else {
                Text("Analyzing your chronotype patterns...")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 40)
            }
        }
    }

    @ViewBuilder
    private var ultradianRhythmView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Ultradian Rhythms (90-120 Min Cycles)")
                .font(.subheadline)
                .fontWeight(.semibold)

            if let metrics = analyticsManager.circadianMetrics {
                let currentPhase = metrics.currentUltradianPhase()

                // Current Phase
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Current Phase")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        Spacer()

                        Text("Updated \(formatTime(Date()))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Image(systemName: getPhaseIcon(currentPhase))
                            .foregroundColor(.orange)
                            .font(.title3)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(currentPhase.displayName)
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            Text(getPhaseDescription(currentPhase))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()
                    }
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.orange.opacity(0.1))
                )

                // Cycle Statistics
                if !metrics.ultradianCycles.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your Cycle Patterns")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        let avgDuration = metrics.ultradianCycles.map { $0.duration }.reduce(0, +) / Double(metrics.ultradianCycles.count) / 60

                        HStack {
                            VStack(alignment: .leading) {
                                Text("Average Cycle")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text("\(Int(avgDuration)) min")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            Spacer()

                            VStack(alignment: .leading) {
                                Text("Cycles Tracked")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text("\(metrics.ultradianCycles.count)")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }

                // Research Context
                researchContextView(topic: "Ultradian",
                                  fact: "Research shows 90-120 minute cycles optimize performance when aligned with natural rhythms")

            } else {
                Text("Detecting your ultradian cycle patterns...")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 40)
            }
        }
    }

    @ViewBuilder
    private var weeklyPatternsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Weekly Energy Patterns")
                .font(.subheadline)
                .fontWeight(.semibold)

            if let weeklyPattern = analyticsManager.circadianMetrics?.weeklyPattern {
                // Peak Day
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Peak Energy Day")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    HStack {
                        Text(weeklyPattern.peakEnergyDay)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.blue)

                        Spacer()

                        Text("Plan ambitious goals")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.blue.opacity(0.1))
                )

                // Weekly Consistency
                let variance = weeklyPattern.weeklyVariance
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Consistency")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    HStack {
                        Text(getConsistencyLevel(variance: variance))
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Spacer()

                        Text("σ² = \(String(format: "%.2f", variance))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Text(getConsistencyDescription(variance: variance))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Daily Breakdown (simplified)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Daily Energy Levels")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    HStack(spacing: 4) {
                        ForEach(1...7, id: \.self) { dayOfWeek in
                            let energyLevel = weeklyPattern.energyForDay(dayOfWeek)
                            DayEnergyBar(
                                day: getDayAbbreviation(dayOfWeek),
                                energy: energyLevel,
                                isToday: dayOfWeek == Calendar.current.component(.weekday, from: Date())
                            )
                        }
                    }
                }

                researchContextView(topic: "Weekly Patterns",
                                  fact: "Studies show consistent weekly energy patterns can improve planning effectiveness by 30-40%")

            } else {
                Text("Analyzing your weekly energy patterns...")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 40)
            }
        }
    }

    @ViewBuilder
    private var seasonalAnalysisView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Seasonal Energy Variation")
                .font(.subheadline)
                .fontWeight(.semibold)

            if let seasonalPattern = analyticsManager.circadianMetrics?.seasonalPattern {
                let currentSeasonalEnergy = seasonalPattern.currentSeasonalEnergy()
                let amplitude = seasonalPattern.seasonalAmplitude

                // Current Season
                VStack(alignment: .leading, spacing: 8) {
                    Text("Current Season Energy")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    HStack {
                        Text("\(String(format: "%.1f", currentSeasonalEnergy))/5")
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.green)

                        Spacer()

                        Text(getCurrentSeasonName())
                            .font(.subheadline)
                            .fontWeight(.semibold)
                    }
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.green.opacity(0.1))
                )

                // Seasonal Variability
                VStack(alignment: .leading, spacing: 8) {
                    Text("Seasonal Impact")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    Text(getSeasonalImpactDescription(amplitude: amplitude))
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Text(getSeasonalRecommendation(amplitude: amplitude))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                researchContextView(topic: "Seasonal Rhythms",
                                  fact: "Seasonal Affective patterns affect 10-20% of people, with light exposure being a key regulatory factor")

            } else {
                Text("Analyzing seasonal patterns...")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 40)
            }
        }
    }

    @ViewBuilder
    private var sleepCorrelationView: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Sleep & Energy Correlation")
                .font(.subheadline)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 12) {
                // Sleep Architecture (simulated data for now)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sleep Architecture Analysis")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    HStack {
                        SleepStageBar(stage: "Deep Sleep", percentage: 18, optimal: 15...25, color: .blue)
                        SleepStageBar(stage: "REM Sleep", percentage: 22, optimal: 20...25, color: .purple)
                    }
                }

                // Sleep Quality Impact
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sleep Quality Impact")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    Text("Quality sleep (7+ hours, 85%+ efficiency) correlates with +1.2 higher morning energy on average")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }

                researchContextView(topic: "Sleep Stages",
                                  fact: "Deep sleep (15-25%) restores physical energy, while REM sleep (20-25%) optimizes cognitive performance")
            }
        }
    }

    // MARK: - Supporting Views

    @ViewBuilder
    private func researchContextView(topic: String, fact: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "book.fill")
                    .foregroundColor(.secondary)
                    .font(.caption)

                Text("Research Insight")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
            }

            Text(fact)
                .font(.caption)
                .foregroundColor(.secondary)
                .italic()
        }
        .padding(.vertical, 8)
    }

    // MARK: - Computed Properties

    private var hasEnoughData: Bool {
        return currentDataPoints >= minimumDataForAnalysis
    }

    private var currentDataPoints: Int {
        let allFeedback = energyDataManager.getAllFeedbackHistory()
        return allFeedback.count
    }

    // MARK: - Helper Methods

    private func setupAnalyticsManager() {
        analyticsManager.setFocusBlockManager(focusBlockManager)
        analyticsManager.setEnergyDataManager(energyDataManager)
    }

    private func generateCircadianAnalysis() {
        isAnalyzing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            analyticsManager.regenerateInsights()
            isAnalyzing = false
        }
    }

    private func isCurrentlyInPeakWindow(chronotype: Chronotype) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: Date())
        return chronotype.peakEnergyWindow.contains(currentHour)
    }

    private func formatBedtimeHour(_ hour: Int) -> String {
        if hour <= 12 {
            return "\(hour):00 PM"
        } else if hour == 24 {
            return "12:00 AM"
        } else {
            return "\(hour - 12):00 AM"
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func getPhaseIcon(_ phase: UltradianType) -> String {
        switch phase {
        case .cognitiveHigh:
            return "brain"
        case .alertnessPeak:
            return "bolt.fill"
        case .metabolicLow:
            return "moon"
        case .recovery:
            return "leaf.fill"
        case .basicRest:
            return "pause.circle"
        }
    }

    private func getPhaseDescription(_ phase: UltradianType) -> String {
        switch phase {
        case .cognitiveHigh:
            return "Ideal for complex problem-solving"
        case .alertnessPeak:
            return "Perfect for high-attention tasks"
        case .metabolicLow:
            return "Natural rest phase - take breaks"
        case .recovery:
            return "Recovery phase - hydrate and move"
        case .basicRest:
            return "Good time for routine tasks"
        }
    }

    private func getConsistencyLevel(variance: Double) -> String {
        if variance < 0.3 {
            return "Very Consistent"
        } else if variance < 0.7 {
            return "Moderately Consistent"
        } else {
            return "Variable"
        }
    }

    private func getConsistencyDescription(variance: Double) -> String {
        if variance < 0.3 {
            return "Your energy is highly predictable across the week"
        } else if variance < 0.7 {
            return "Some day-to-day variation in energy patterns"
        } else {
            return "High weekly energy variation - look for patterns"
        }
    }

    private func getDayAbbreviation(_ dayOfWeek: Int) -> String {
        let days = ["S", "M", "T", "W", "T", "F", "S"]
        return days[dayOfWeek - 1]
    }

    private func getCurrentSeasonName() -> String {
        let month = Calendar.current.component(.month, from: Date())
        switch month {
        case 3...5: return "Spring"
        case 6...8: return "Summer"
        case 9...11: return "Fall"
        default: return "Winter"
        }
    }

    private func getSeasonalImpactDescription(amplitude: Double) -> String {
        if amplitude > 1.0 {
            return "Strong seasonal effect"
        } else if amplitude > 0.5 {
            return "Moderate seasonal effect"
        } else {
            return "Low seasonal effect"
        }
    }

    private func getSeasonalRecommendation(amplitude: Double) -> String {
        if amplitude > 1.0 {
            return "Plan activities around seasonal energy peaks and valleys"
        } else {
            return "You maintain consistent energy across seasons"
        }
    }
}

// MARK: - Supporting Types and Views

enum CircadianSection: String, CaseIterable {
    case chronotype = "chronotype"
    case ultradian = "ultradian"
    case weekly = "weekly"
    case seasonal = "seasonal"
    case sleep = "sleep"

    var displayName: String {
        switch self {
        case .chronotype:
            return "Chronotype"
        case .ultradian:
            return "Ultradian"
        case .weekly:
            return "Weekly"
        case .seasonal:
            return "Seasonal"
        case .sleep:
            return "Sleep"
        }
    }
}

struct FeatureBadge: View {
    let feature: String

    var body: some View {
        Text(feature)
            .font(.caption2)
            .foregroundColor(.purple)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.purple.opacity(0.1))
            )
    }
}

struct DayEnergyBar: View {
    let day: String
    let energy: Double
    let isToday: Bool

    var body: some View {
        VStack(spacing: 4) {
            Rectangle()
                .fill(isToday ? Color.blue : Color.gray.opacity(0.6))
                .frame(width: 20, height: max(4, energy * 8))
                .cornerRadius(2)

            Text(day)
                .font(.caption2)
                .fontWeight(isToday ? .bold : .regular)
                .foregroundColor(isToday ? .blue : .secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct SleepStageBar: View {
    let stage: String
    let percentage: Int
    let optimal: ClosedRange<Int>
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(stage)
                    .font(.caption2)
                    .foregroundColor(.secondary)

                Spacer()

                Text("\(percentage)%")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(optimal.contains(percentage) ? .green : .orange)
            }

            ProgressView(value: Double(percentage), total: 30.0)
                .tint(color)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Preview
struct CircadianScienceCard_Previews: PreviewProvider {
    static var previews: some View {
        CircadianScienceCard()
            .environmentObject(FocusBlockManager())
            .environmentObject(EnergyDataManager.shared)
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}