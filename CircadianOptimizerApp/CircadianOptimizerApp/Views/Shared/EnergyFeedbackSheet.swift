import Foundation
import SwiftUI

/// Energy feedback sheet shown after completing a focus block
///
/// Allows users to rate their energy level and provide context about the completed block.
/// This data is used to refine smart recommendations and track energy patterns.
struct EnergyFeedbackSheet: View {
    @Environment(\.dismiss) private var dismiss
    // Phase 2: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var feedbackManager: FeedbackManager
    let focusBlock: FocusBlockManager.FocusBlock

    @State private var energyRating: Int? = nil
    @State private var performanceRating: Int? = nil
    @State private var selectedTags: Set<FocusBlockManager.ContextTag> = []
    @State private var notes: String = ""

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header with block info
                    VStack(spacing: 12) {
                        Image(systemName: focusBlock.type.icon)
                            .font(.system(size: 40))
                            .foregroundColor(focusBlock.type.color)

                        Text(focusBlock.title)
                            .font(.title2.bold())
                            .foregroundColor(.primary)

                        Text("\(focusBlock.startTime, style: .time) - \(focusBlock.actualEndTime, style: .time)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Text("Duration: \(FormattingHelpers.formatDuration(focusBlock.actualDuration ?? focusBlock.duration))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)

                    Divider()

                    // Energy Rating
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How was your energy during this block?")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        HStack(spacing: 12) {
                            ForEach(1...5, id: \.self) { rating in
                                Button(action: {
                                    energyRating = rating
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    VStack(spacing: 4) {
                                        Text(EnergyHelpers.getEnergyEmoji(for: rating))
                                            .font(.title2)

                                        Text("\(rating)")
                                            .font(.caption2.bold())
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(energyRating == rating ? Color.primaryRed.opacity(0.15) : Color.gray.opacity(0.1))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(energyRating == rating ? Color.primaryRed : Color.clear, lineWidth: 2)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    // Performance Rating
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How productive was this session?")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        HStack(spacing: 12) {
                            ForEach(1...5, id: \.self) { rating in
                                Button(action: {
                                    performanceRating = rating
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    VStack(spacing: 4) {
                                        Text(getPerformanceEmoji(for: rating))
                                            .font(.title2)

                                        Text("\(rating)")
                                            .font(.caption2.bold())
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(performanceRating == rating ? Color.emeraldGreen.opacity(0.15) : Color.gray.opacity(0.1))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(performanceRating == rating ? Color.emeraldGreen : Color.clear, lineWidth: 2)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    // Context Tags (Optional)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("What influenced this session? (Optional)")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        FlowLayout(spacing: 8) {
                            ForEach(FocusBlockManager.ContextTag.allCases, id: \.self) { tag in
                                ContextTagButton(
                                    tag: tag,
                                    isSelected: selectedTags.contains(tag),
                                    onTap: {
                                        if selectedTags.contains(tag) {
                                            selectedTags.remove(tag)
                                        } else {
                                            selectedTags.insert(tag)
                                        }
                                        HapticManager.shared.impact(style: .light)
                                    }
                                )
                            }
                        }
                    }

                    // Submit Button
                    Button(action: submitFeedback) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Submit Feedback")
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.primaryRed, Color.primaryRed.opacity(0.8)]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(12)
                        .opacity(canSubmit() ? 1.0 : 0.5)
                    }
                    .disabled(!canSubmit())
                    .padding(.top, 8)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .navigationTitle("Focus Block Feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Skip") {
                        // Mark feedback as skipped so this block doesn't appear again
                        feedbackManager.skipFeedback(for: focusBlock.id)
                        dismiss()
                    }
                    .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Helper Functions

    private func canSubmit() -> Bool {
        energyRating != nil && performanceRating != nil
    }

    private func submitFeedback() {
        guard let energyRating = energyRating,
              let performanceRating = performanceRating else { return }

        // Phase 2: Submit via FeedbackManager with performanceScore included!
        feedbackManager.submitEnergyFeedback(
            for: focusBlock.id,
            energyLevel: energyRating,
            performanceScore: performanceRating,  // BUG FIX: Now actually passing performance!
            contextTags: Array(selectedTags)
        )

        // Record streak activity
        StreakManager.shared.recordActivity()

        HapticManager.shared.notification(type: .success)
        dismiss()
    }

    private func getPerformanceEmoji(for rating: Int) -> String {
        switch rating {
        case 5: return "🎯"  // Perfect focus
        case 4: return "✨"  // Great productivity
        case 3: return "👍"  // Decent work
        case 2: return "😐"  // Struggled
        case 1: return "😞"  // Very difficult
        default: return "❓"
        }
    }
}

// MARK: - Context Tag Button

struct ContextTagButton: View {
    let tag: FocusBlockManager.ContextTag
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: tag.icon)
                    .font(.caption)
                Text(tag.rawValue)
                    .font(.caption)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.blue.opacity(0.15) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1.5)
            )
            .foregroundColor(isSelected ? .blue : .secondary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Flow Layout for Tags

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(in: proposal.replacingUnspecifiedDimensions().width, subviews: subviews, spacing: spacing)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(in: bounds.width, subviews: subviews, spacing: spacing)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.frames[index].minX, y: bounds.minY + result.frames[index].minY), proposal: .unspecified)
        }
    }

    struct FlowResult {
        var frames: [CGRect] = []
        var size: CGSize = .zero

        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var currentX: CGFloat = 0
            var currentY: CGFloat = 0
            var lineHeight: CGFloat = 0

            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)

                if currentX + size.width > maxWidth && currentX > 0 {
                    currentX = 0
                    currentY += lineHeight + spacing
                    lineHeight = 0
                }

                frames.append(CGRect(origin: CGPoint(x: currentX, y: currentY), size: size))
                lineHeight = max(lineHeight, size.height)
                currentX += size.width + spacing
            }

            self.size = CGSize(width: maxWidth, height: currentY + lineHeight)
        }
    }
}
