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
    let focusBlock: FocusBlock

    @State private var energyRating: Int? = nil
    @State private var performanceRating: Int? = nil
    @State private var selectedTags: Set<ContextTag> = []
    @State private var autoDetectedTags: Set<ContextTag> = []
    @State private var notes: String = ""

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header with block info
                    VStack(spacing: 12) {
                        Image(systemName: focusBlock.type.icon)
                            .font(.system(size: 40))
                            .foregroundColor(headerIconColor)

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
                        Text(energyQuestionText)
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
                                            .fill(energyRating == rating ? energyRatingColor.opacity(0.15) : Color.gray.opacity(0.1))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(energyRating == rating ? energyRatingColor : Color.clear, lineWidth: 2)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    // Recovery Effect / Performance Rating
                    VStack(alignment: .leading, spacing: 12) {
                        Text(recoveryEffectQuestionText)
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        HStack(spacing: 12) {
                            ForEach(1...5, id: \.self) { rating in
                                Button(action: {
                                    performanceRating = rating
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    VStack(spacing: 4) {
                                        Text(getRecoveryEffectEmoji(for: rating))
                                            .font(.title2)

                                        Text("\(rating)")
                                            .font(.caption2.bold())
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(performanceRating == rating ? recoveryEffectColor.opacity(0.15) : Color.gray.opacity(0.1))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(performanceRating == rating ? recoveryEffectColor : Color.clear, lineWidth: 2)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    // Smart Context Suggestions
                    SmartContextSuggestions(
                        selectedTags: $selectedTags,
                        currentTime: focusBlock.startTime
                    )

                    // Context Tags (Required)
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("What influenced this session?")
                                .font(.subheadline.bold())
                                .foregroundColor(.primary)

                            if !autoDetectedTags.isEmpty {
                                HStack(spacing: 4) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundColor(.green)
                                    Text("\(autoDetectedTags.count) factor\(autoDetectedTags.count == 1 ? "" : "s") detected automatically")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }

                        // Energy Boosters Section
                        ContextTagSection(
                            title: "Energy Boosters",
                            subtitle: "Factors that increase your energy",
                            tags: ContextTag.allCases.filter { $0.category == .energyBooster },
                            selectedTags: $selectedTags,
                            autoDetectedTags: autoDetectedTags
                        )

                        // Energy Drainers Section
                        ContextTagSection(
                            title: "Energy Drainers",
                            subtitle: "Factors that decrease your energy",
                            tags: ContextTag.allCases.filter { $0.category == .energyDrainer },
                            selectedTags: $selectedTags,
                            autoDetectedTags: autoDetectedTags
                        )

                        // Mixed/Other Factors Section (hidden for recovery blocks)
                        if focusBlock.type != .recovery {
                            ContextTagSection(
                                title: "Other Factors",
                                subtitle: "Context-dependent factors",
                                tags: ContextTag.allCases.filter { $0.category == .mixed },
                                selectedTags: $selectedTags,
                                autoDetectedTags: autoDetectedTags
                            )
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
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                performAutoDetection()
            }
        }
    }

    // MARK: - Helper Functions

    private func performAutoDetection() {
        let autoDetector = ContextTagAutoDetector()
        var detectedTags = autoDetector.detectContextTags(at: focusBlock.startTime)

        // For recovery blocks, filter out mixed category tags (context-dependent factors)
        if focusBlock.type == .recovery {
            detectedTags = detectedTags.filter { $0.category != .mixed }
        }

        // Store auto-detected tags separately for visual distinction
        autoDetectedTags = detectedTags

        // Pre-select auto-detected tags
        selectedTags = detectedTags

        AppLogger.info("Auto-detected \(detectedTags.count) context tags for feedback: \(detectedTags.map { $0.rawValue }.joined(separator: ", "))", category: .feedback)
    }

    private func canSubmit() -> Bool {
        guard energyRating != nil && performanceRating != nil else { return false }
        
        // For recovery blocks, ensure we have non-mixed tags
        if focusBlock.type == .recovery {
            let nonMixedTags = selectedTags.filter { $0.category != .mixed }
            return !nonMixedTags.isEmpty
        }
        
        return !selectedTags.isEmpty
    }

    private func submitFeedback() {
        guard let energyRating = energyRating,
              let performanceRating = performanceRating else { return }

        // For recovery blocks, filter out mixed category tags (context-dependent factors)
        var tagsToSubmit = selectedTags
        if focusBlock.type == .recovery {
            tagsToSubmit = tagsToSubmit.filter { $0.category != .mixed }
        }
        
        guard !tagsToSubmit.isEmpty else { return }

        // Phase 2: Submit via FeedbackManager with performanceScore included!
        feedbackManager.submitEnergyFeedback(
            for: focusBlock.id,
            energyLevel: energyRating,
            performanceScore: performanceRating,  // BUG FIX: Now actually passing performance!
            contextTags: Array(tagsToSubmit)
        )

        // Record streak activity
        StreakManager.shared.recordActivity()

        HapticManager.shared.notification(type: .success)
        
        // Dismiss with a small delay to ensure feedback is processed
        // This prevents the app from being in a blocked state
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            dismiss()
        }
    }

    private func getRecoveryEffectEmoji(for rating: Int) -> String {
        if focusBlock.type == .recovery {
            // Recovery-focused emojis
            switch rating {
            case 5: return "🌟"  // Extremely restorative
            case 4: return "😊"  // Very refreshing
            case 3: return "🙂"  // Moderately helpful
            case 2: return "😕"  // Somewhat helpful
            case 1: return "😴"  // Not very helpful
            default: return "❓"
            }
        } else {
            // Performance-focused emojis for other block types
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
    
    /// Color for recovery effect rating (green for recovery, emerald for others)
    private var recoveryEffectColor: Color {
        focusBlock.type == .recovery ? Color.green : Color.emeraldGreen
    }

    /// Energy question text that adapts based on focus block type
    private var energyQuestionText: String {
        switch focusBlock.type {
        case .recovery:
            return "How was your energy after this recovery?"
        default:
            return "How was your energy during this block?"
        }
    }

    /// Recovery effect / Performance question text that adapts based on focus block type
    private var recoveryEffectQuestionText: String {
        switch focusBlock.type {
        case .recovery:
            return "How effective was this recovery session?"
        case .exercise:
            return "How was your workout intensity/performance?"
        default:
            return "How productive was this session?"
        }
    }
    
    /// Navigation title that adapts based on focus block type
    private var navigationTitle: String {
        switch focusBlock.type {
        case .recovery:
            return "Recovery Feedback"
        default:
            return "Focus Block Feedback"
        }
    }
    
    /// Header icon color (green for recovery to match recovery UI theme)
    private var headerIconColor: Color {
        focusBlock.type == .recovery ? Color.green : focusBlock.type.color
    }
    
    /// Energy rating color (green for recovery, red for others)
    private var energyRatingColor: Color {
        focusBlock.type == .recovery ? Color.green : Color.primaryRed
    }
}

// MARK: - Context Tag Button

struct ContextTagButton: View {
    let tag: ContextTag
    let isSelected: Bool
    let isAutoDetected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: tag.icon)
                    .font(.caption)
                Text(tag.rawValue)
                    .font(.caption)

                // Show auto-detection indicator
                if isAutoDetected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(backgroundColorForTag)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(borderColorForTag, lineWidth: isSelected ? 2.0 : 1.0)
            )
            .foregroundColor(foregroundColorForTag)
        }
        .buttonStyle(.plain)
    }

    private var backgroundColorForTag: Color {
        if isAutoDetected && isSelected {
            return Color.green.opacity(0.15)
        } else if isSelected {
            return Color.blue.opacity(0.15)
        } else {
            return Color.gray.opacity(0.1)
        }
    }

    private var borderColorForTag: Color {
        if isAutoDetected && isSelected {
            return Color.green
        } else if isSelected {
            return Color.blue
        } else {
            return Color.clear
        }
    }

    private var foregroundColorForTag: Color {
        if isAutoDetected && isSelected {
            return .green
        } else if isSelected {
            return .blue
        } else {
            return .secondary
        }
    }
}

// MARK: - Context Tag Section

struct ContextTagSection: View {
    let title: String
    let subtitle: String
    let tags: [ContextTag]
    @Binding var selectedTags: Set<ContextTag>
    let autoDetectedTags: Set<ContextTag>
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.bold())
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            FlowLayout(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    ContextTagButton(
                        tag: tag,
                        isSelected: selectedTags.contains(tag),
                        isAutoDetected: autoDetectedTags.contains(tag),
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
