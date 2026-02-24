//
//  EnergyWidget.swift
//  EnergyWidget
//
//  Created by An Dai on 20/11/2025.
//

import WidgetKit
import SwiftUI

struct EnergyWidget: Widget {
    let kind: String = "EnergyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EnergyWidgetProvider()) { entry in
            EnergyWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Energy Status")
        .description("Track your energy level, circadian pillars, and focus blocks")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Main Entry View

struct EnergyWidgetEntryView: View {
    var entry: EnergyWidgetEntry

    @Environment(\.widgetFamily) var family

    var body: some View {
        ZStack {
            KawaiiWidgetBackground.from(entry: entry)

            switch family {
            case .systemSmall:
                smallWidgetView
            case .systemMedium:
                mediumWidgetView
            default:
                mediumWidgetView
            }
        }
        .containerBackground(for: .widget) {
            // Ocean gradient as the container base (matches main app)
            LinearGradient(
                colors: [
                    KawaiiDesign.Colors.oceanTop,
                    KawaiiDesign.Colors.oceanMid,
                    KawaiiDesign.Colors.oceanBottom
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    // MARK: - Small Widget

    private var smallWidgetView: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 0)

            // Energy ring
            LargeEnergyRing.from(entry: entry, size: 58)

            Spacer(minLength: 0)

            // Focus countdown or motivational message
            if entry.isInFocusBlock {
                CuteFocusCountdown.from(entry: entry, isCompact: true)
            } else {
                Text(entry.motivationalMessage)
                    .font(KawaiiDesign.Typography.motivationalText)
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - Medium Widget

    private var mediumWidgetView: some View {
        VStack(spacing: 0) {
            // Top section: Ring + Pillars
            HStack(spacing: 10) {
                // Left: Energy ring
                LargeEnergyRing.from(entry: entry, size: 64)

                // Right: Pillar bars only (no header text)
                VStack(alignment: .leading, spacing: 0) {
                    PillarBars.from(entry: entry, isCompact: true)
                }
                .frame(maxWidth: .infinity)
            }

            Spacer(minLength: 6)

            // Bottom section: Focus countdown or motivational message
            if entry.isInFocusBlock {
                CuteFocusCountdown.from(entry: entry)
            } else {
                Text(entry.motivationalMessage)
                    .font(KawaiiDesign.Typography.motivationalText)
                    .foregroundColor(.white.opacity(0.7))
                    .italic()
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

// MARK: - Previews

#Preview(as: .systemSmall) {
    EnergyWidget()
} timeline: {
    // High energy
    EnergyWidgetEntry(
        energyPercentage: 85,
        energyScore: 5.1,
        energyColor: "green",
        isInFocusBlock: false,
        timingScore: 0.9,
        batteryDepletion: 15.0,
        sparkTrend: 0.4,
        sparkPercentage: 72.0,
        currentHour: 10,
        mascotExpression: "✨",
        motivationalMessage: "Feeling great!"
    )

    // Focus mode
    EnergyWidgetEntry(
        energyPercentage: 65,
        energyScore: 3.9,
        energyColor: "yellow",
        isInFocusBlock: true,
        focusBlockTitle: "Deep Work",
        focusTimeRemaining: 1200,
        focusTotalDuration: 3600,
        timingScore: 0.75,
        batteryDepletion: 35.0,
        sparkTrend: 0.1,
        sparkPercentage: 55.0,
        currentHour: 14,
        mascotExpression: "🎯",
        motivationalMessage: "Stay focused!",
        focusProgressPercentage: 0.6
    )

    // Low energy
    EnergyWidgetEntry(
        energyPercentage: 25,
        energyScore: 1.5,
        energyColor: "orange",
        isInFocusBlock: false,
        timingScore: 0.4,
        batteryDepletion: 75.0,
        sparkTrend: -0.3,
        sparkPercentage: 18.0,
        currentHour: 20,
        mascotExpression: "😴",
        motivationalMessage: "Rest time"
    )
}

#Preview(as: .systemMedium) {
    EnergyWidget()
} timeline: {
    // Focus session active
    EnergyWidgetEntry(
        energyPercentage: 75,
        energyScore: 4.5,
        energyColor: "green",
        isInFocusBlock: true,
        focusBlockTitle: "Creative Session",
        focusTimeRemaining: 900,
        focusTotalDuration: 3600,
        timingScore: 0.85,
        batteryDepletion: 25.0,
        sparkTrend: 0.2,
        sparkPercentage: 65.0,
        currentHour: 9,
        mascotExpression: "🎯",
        motivationalMessage: "Stay focused!",
        focusProgressPercentage: 0.5
    )

    // High energy morning
    EnergyWidgetEntry(
        energyPercentage: 90,
        energyScore: 5.4,
        energyColor: "green",
        isInFocusBlock: false,
        timingScore: 0.95,
        batteryDepletion: 10.0,
        sparkTrend: 0.6,
        sparkPercentage: 82.0,
        currentHour: 8,
        mascotExpression: "✨",
        motivationalMessage: "Feeling great!"
    )

    // Low energy evening
    EnergyWidgetEntry(
        energyPercentage: 29,
        energyScore: 1.76,
        energyColor: "red",
        isInFocusBlock: false,
        timingScore: 0.7,
        batteryDepletion: 79.0,
        sparkTrend: -0.2,
        sparkPercentage: 22.0,
        currentHour: 12,
        mascotExpression: "😴",
        motivationalMessage: "Time for a break"
    )
}
