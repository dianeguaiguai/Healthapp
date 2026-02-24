import SwiftUI

/// Quick feedback widget showing blocks awaiting feedback
///
/// Displays up to 3 completed focus blocks that need energy ratings.
/// Provides inline quick rating buttons for fast feedback submission.
struct QuickFeedbackWidget: View {
    // Phase 2: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var feedbackManager: FeedbackManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var focusBlockManager: FocusBlockManager // Still needed for focusBlocks array

    @State private var selectedBlockId: UUID?
    @State private var showingFullFeedback = false
    @State private var feedbackImpact: FeedbackImpact?
    @State private var showingImpactMessage = false

    var body: some View {
        let blocksNeedingFeedback = feedbackManager.getCompletedBlocksAwaitingFeedback().prefix(3)

        if !blocksNeedingFeedback.isEmpty {
            GlassContainer(depth: .deep, cornerRadius: 18, waterTheme: true) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    HStack {
                        Image(systemName: "chart.bar.fill")
                            .foregroundColor(Color.primaryRed)
                            .font(.title3)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rate Your Recent Blocks")
                                .font(.headline)
                                .fontWeight(.semibold)

                            Text("Help improve your energy predictions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()
                    }

                    // Blocks needing feedback
                    ForEach(Array(blocksNeedingFeedback)) { block in
                        QuickFeedbackRow(
                            block: block,
                            onQuickRate: { energyLevel in
                                submitQuickFeedback(block: block, energyLevel: energyLevel)
                            },
                            onDetailedFeedback: {
                                selectedBlockId = block.id
                                showingFullFeedback = true
                            }
                        )

                        if block.id != blocksNeedingFeedback.last?.id {
                            Divider()
                                .padding(.vertical, 4)
                        }
                    }
                }
                .padding(20)
            }
            .screenPadding()
            .sheet(isPresented: $showingFullFeedback) {
                if let blockId = selectedBlockId,
                   let block = focusBlockManager.focusBlocks.first(where: { $0.id == blockId }) {
                    // Phase 2: Uses @EnvironmentObject, no prop drilling needed
                    EnergyFeedbackSheet(focusBlock: block)
                }
            }
            .alert("Feedback Impact", isPresented: $showingImpactMessage, presenting: feedbackImpact) { impact in
                Button("Great!") {
                    showingImpactMessage = false
                }
            } message: { impact in
                Text(impact.message)
            }
        }
    }

    private func submitQuickFeedback(block: FocusBlock, energyLevel: Int) {
        let hour = Calendar.current.component(.hour, from: block.startTime)

        // Phase 2: Capture before state from EnergyDataManager
        let beforeProfile = energyProfileManager.energyProfiles[hour]
        let beforeScore = beforeProfile?.avgReportedScore ?? 3.0

        // Phase 2: Submit via FeedbackManager
        feedbackManager.submitEnergyFeedback(
            for: block.id,
            energyLevel: energyLevel,
            performanceScore: nil, // Quick feedback doesn't include performance
            contextTags: []
        )

        // Record streak activity
        StreakManager.shared.recordActivity()

        // Phase 2: Capture after state from EnergyDataManager
        let afterProfile = energyProfileManager.energyProfiles[hour]
        let afterScore = afterProfile?.avgReportedScore ?? 3.0
        let scoreChange = afterScore - beforeScore

        // Calculate percentage improvement
        let percentageChange = (scoreChange / 5.0) * 100 // 5.0 is max energy score

        // Show impact message
        let timeStr = DateFormatterCache.shortTime.string(from: block.startTime)
        let impactMessage = generateImpactMessage(hour: hour, percentageChange: percentageChange, timeStr: timeStr)

        feedbackImpact = FeedbackImpact(
            hour: hour,
            percentageChange: percentageChange,
            message: impactMessage
        )

        HapticManager.shared.notification(type: .success)

        // Show impact message with delay to allow UI update
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showingImpactMessage = true
        }
    }

    private func generateImpactMessage(hour: Int, percentageChange: Double, timeStr: String) -> String {
        let absChange = abs(percentageChange)

        if absChange < 0.5 {
            return "✅ Thanks! Your feedback confirmed our prediction for \(hour):00."
        } else if percentageChange > 0 {
            return "✅ Thanks! Your feedback improved recommendations at \(hour):00 by +\(String(format: "%.1f", absChange))%."
        } else {
            return "✅ Thanks! Your feedback adjusted recommendations at \(hour):00 by \(String(format: "%.1f", absChange))%."
        }
    }
}

// MARK: - Quick Feedback Row

struct QuickFeedbackRow: View {
    let block: FocusBlock
    let onQuickRate: (Int) -> Void
    let onDetailedFeedback: () -> Void

    @State private var selectedRating: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Block info
            HStack(spacing: 8) {
                Image(systemName: block.type.icon)
                    .foregroundColor(block.type.color)
                    .font(.caption)

                VStack(alignment: .leading, spacing: 2) {
                    Text(block.title)
                        .font(.subheadline)
                        .fontWeight(.medium)

                    HStack(spacing: 4) {
                        Text("\(block.startTime, style: .time)")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text("•")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text(FormattingHelpers.formatDuration(block.actualDuration ?? block.duration))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()
            }

            // Quick rating buttons
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { rating in
                    Button(action: {
                        selectedRating = rating
                        HapticManager.shared.impact(style: .light)

                        // Submit after a brief delay to show selection
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            onQuickRate(rating)
                        }
                    }) {
                        VStack(spacing: 2) {
                            Text(EnergyHelpers.getEnergyEmoji(for: rating))
                                .font(.title3)

                            Text("\(rating)")
                                .font(.caption2)
                                .fontWeight(.medium)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selectedRating == rating ? Color.primaryRed.opacity(0.15) : Color.gray.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(selectedRating == rating ? Color.primaryRed : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedRating != nil)
                }
            }

            // Detailed feedback link
            if selectedRating == nil {
                Button(action: onDetailedFeedback) {
                    HStack(spacing: 4) {
                        Text("Add context & details")
                            .font(.caption)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                    .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Feedback Impact Model

struct FeedbackImpact: Identifiable {
    let id = UUID()
    let hour: Int
    let percentageChange: Double
    let message: String
}
