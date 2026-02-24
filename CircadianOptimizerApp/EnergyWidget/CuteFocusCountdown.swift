import SwiftUI
import Foundation

// MARK: - Focus Countdown
/// Focus block countdown with live timer support for WidgetKit
/// White text on ocean background

struct CuteFocusCountdown: View {
    let title: String
    let focusEndDate: Date?
    let totalDuration: TimeInterval?
    let progress: Double
    let isCompact: Bool

    init(
        title: String,
        focusEndDate: Date?,
        totalDuration: TimeInterval? = nil,
        progress: Double = 0.0,
        isCompact: Bool = false
    ) {
        self.title = title
        self.focusEndDate = focusEndDate
        self.totalDuration = totalDuration
        self.progress = progress
        self.isCompact = isCompact
    }

    /// Format total duration as e.g. "60 min" or "90 min"
    private var durationLabel: String? {
        guard let dur = totalDuration, dur > 0 else { return nil }
        let mins = Int(dur / 60)
        return "\(mins) min"
    }

    var body: some View {
        if isCompact {
            compactLayout
        } else {
            fullLayout
        }
    }

    // MARK: - Compact Layout (for small widget)

    private var compactLayout: some View {
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Text(focusEmoji)
                    .font(.system(size: 10))
                Text(title)
                    .font(KawaiiDesign.Typography.smallFont)
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            if let endDate = focusEndDate, endDate > Date() {
                Text(endDate, style: .timer)
                    .font(KawaiiDesign.Typography.bodyFont)
                    .foregroundColor(.white)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: - Full Layout (for medium/large widget)

    private var fullLayout: some View {
        HStack(spacing: 8) {
            // Left: emoji + title + duration
            Text(focusEmoji)
                .font(.system(size: 11))

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if let dur = durationLabel {
                    Text(dur)
                        .font(.system(size: 8, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.6))
                }
            }

            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 5)

                    RoundedRectangle(cornerRadius: 3)
                        .fill(progressColor)
                        .frame(width: max(0, geometry.size.width * progress), height: 5)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 5)

            // Live countdown
            if let endDate = focusEndDate, endDate > Date() {
                Text(endDate, style: .timer)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .monospacedDigit()
            } else {
                Text("Done!")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: KawaiiDesign.Layout.smallCornerRadius, style: .continuous)
                .fill(Color.white.opacity(0.1))
        )
    }

    // MARK: - Computed Properties

    private var progressColor: Color {
        switch progress {
        case 0.8...: return KawaiiDesign.Colors.energyHigh
        case 0.6..<0.8: return KawaiiDesign.Colors.energyGood
        case 0.3..<0.6: return KawaiiDesign.Colors.energyMedium
        default: return Color.white
        }
    }

    private var focusEmoji: String {
        switch progress {
        case 0.9...: return "🎉"
        case 0.75..<0.9: return "💪"
        case 0.5..<0.75: return "🔥"
        case 0.25..<0.5: return "⚡"
        default: return "🎯"
        }
    }

    private var motivationalMessage: String {
        switch progress {
        case 0.9...: return "Almost there!"
        case 0.75..<0.9: return "Strong finish!"
        case 0.5..<0.75: return "In the zone!"
        case 0.25..<0.5: return "Keep going!"
        default: return "Stay focused!"
        }
    }
}

// MARK: - Convenience Initializers

extension CuteFocusCountdown {

    /// Create countdown from widget entry
    static func from(entry: EnergyWidgetEntry, isCompact: Bool = false) -> CuteFocusCountdown {
        return CuteFocusCountdown(
            title: entry.focusBlockTitle ?? "Focus Session",
            focusEndDate: entry.focusEndDate,
            totalDuration: entry.focusTotalDuration,
            progress: entry.focusProgressPercentage,
            isCompact: isCompact
        )
    }
}

// MARK: - Preview

#Preview("Focus Countdown") {
    VStack(spacing: 20) {
        Text("Focus Countdown")
            .font(KawaiiDesign.Typography.titleFont)
            .foregroundColor(.white)

        // Full layout
        CuteFocusCountdown(
            title: "Deep Work Session",
            focusEndDate: Date().addingTimeInterval(1500),
            totalDuration: 3600,
            progress: 0.4
        )

        CuteFocusCountdown(
            title: "Exercise",
            focusEndDate: Date().addingTimeInterval(480),
            totalDuration: 3600,
            progress: 0.75
        )

        // Compact
        CuteFocusCountdown(
            title: "Learning Session",
            focusEndDate: Date().addingTimeInterval(900),
            progress: 0.6,
            isCompact: true
        )
    }
    .padding()
    .background(
        LinearGradient(
            colors: [
                KawaiiDesign.Colors.oceanTop,
                KawaiiDesign.Colors.oceanMid,
                KawaiiDesign.Colors.oceanBottom
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    )
}
