import SwiftUI

/// Learning stage progress card showing current adaptive learning stage
///
/// Displays:
/// - Current stage (Building Profile / Learning Patterns / Expert Mode)
/// - Progress to next stage
/// - Active features checklist
/// - Requirements for next unlock
struct LearningStageCard: View {
    // Phase 2: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine

    var body: some View {
        let stage = energyScoringEngine.getCurrentLearningStage()
        let metrics = energyScoringEngine.getSystemMetrics()
        let progress = metrics.progressToNextStage(currentStage: stage)

        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: stage.icon)
                        .foregroundColor(stageColor(stage))
                        .font(.title2)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Learning Stage")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(stage.displayName)
                            .font(.headline)
                            .fontWeight(.semibold)
                    }

                    Spacer()

                    StageBadge(stage: stage)
                }

                // Description
                Text(stage.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()

                // Progress to next stage
                if stage != .contextAware {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Next Unlock:")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("\(Int(progress * 100))%")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(stageColor(stage))
                        }

                        // Progress bar
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 8)

                                RoundedRectangle(cornerRadius: 4)
                                    .fill(stageColor(stage))
                                    .frame(width: geometry.size.width * CGFloat(progress), height: 8)
                            }
                        }
                        .frame(height: 8)

                        if let remaining = metrics.remainingSamplesForNextStage(currentStage: stage) {
                            Text("\(remaining) more feedback samples needed")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }

                    Divider()
                }

                // Features checklist
                VStack(alignment: .leading, spacing: 8) {
                    Text("Active Features")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)

                    ForEach(stage.features, id: \.self) { feature in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.emeraldGreen)
                                .font(.caption)

                            Text(feature)
                                .font(.caption)
                                .foregroundColor(.primary)
                        }
                    }

                    // Show locked features from next stage
                    if stage != .contextAware {
                        let nextStageFeatures = nextStage(stage).features.filter { !stage.features.contains($0) }

                        ForEach(nextStageFeatures.prefix(2), id: \.self) { feature in
                            HStack(spacing: 8) {
                                Image(systemName: "lock.circle.fill")
                                    .foregroundColor(.gray)
                                    .font(.caption)

                                Text(feature)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                // Phase 3: Context Insights (only show in Stage 3)
                if stage == .contextAware {
                    let contextInsights = energyScoringEngine.getContextInsights()

                    if !contextInsights.isEmpty {
                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "brain.head.profile")
                                    .foregroundColor(.purple)
                                    .font(.caption)

                                Text("Your Energy Patterns")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                            }

                            ForEach(contextInsights.prefix(5)) { correlation in
                                ContextInsightRow(correlation: correlation)
                            }

                            if contextInsights.count > 5 {
                                Text("+ \(contextInsights.count - 5) more patterns detected")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .padding(.top, 4)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func stageColor(_ stage: LearningStage) -> Color {
        switch stage {
        case .unified:
            return .blue
        case .qualityWeighted:
            return .orange
        case .contextAware:
            return .purple
        }
    }

    private func nextStage(_ current: LearningStage) -> LearningStage {
        switch current {
        case .unified:
            return .qualityWeighted
        case .qualityWeighted:
            return .contextAware
        case .contextAware:
            return .contextAware
        }
    }
}

// MARK: - Stage Badge

struct StageBadge: View {
    let stage: LearningStage

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: stage.icon)
                .font(.caption2)

            Text(badgeText)
                .font(.caption2)
                .fontWeight(.semibold)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(badgeColor)
        .cornerRadius(6)
    }

    private var badgeText: String {
        switch stage {
        case .unified:
            return "Basic"
        case .qualityWeighted:
            return "Advanced"
        case .contextAware:
            return "Expert"
        }
    }

    private var badgeColor: Color {
        switch stage {
        case .unified:
            return .blue
        case .qualityWeighted:
            return .orange
        case .contextAware:
            return .purple
        }
    }
}

// MARK: - Context Insight Row (Phase 3)

struct ContextInsightRow: View {
    let correlation: TagCorrelation

    var body: some View {
        HStack(spacing: 8) {
            // Impact indicator
            Image(systemName: correlation.isPositive ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                .foregroundColor(correlation.isPositive ? .emeraldGreen : .primaryRed)
                .font(.caption)

            // Tag name with icon
            HStack(spacing: 4) {
                Image(systemName: correlation.tag.icon)
                    .font(.caption2)
                Text(correlation.tag.rawValue)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundColor(.primary)

            Spacer()

            // Impact value
            Text(String(format: "%+.1f", correlation.impact))
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(correlation.isPositive ? .emeraldGreen : .primaryRed)

            // Sample count indicator
            Text("(\(correlation.sampleCount))")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}
