import SwiftUI
import Foundation

// MARK: - Large Energy Ring
/// Single large circular ring showing the overall energy percentage

struct LargeEnergyRing: View {
    let percentage: Int
    let energyScore: Double
    let mascotExpression: String
    let size: CGFloat

    init(percentage: Int, energyScore: Double, mascotExpression: String, size: CGFloat = 80) {
        self.percentage = percentage
        self.energyScore = energyScore
        self.mascotExpression = mascotExpression
        self.size = size
    }

    var body: some View {
        ZStack {
            // Background track (translucent white on ocean)
            Circle()
                .stroke(Color.white.opacity(0.15), lineWidth: ringLineWidth)
                .frame(width: size, height: size)

            // Progress ring
            Circle()
                .trim(from: 0, to: Double(percentage) / 100.0)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [ringColor, ringColor.opacity(0.6)]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: ringLineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size, height: size)

            // Center content
            VStack(spacing: 1) {
                Text(mascotExpression)
                    .font(.system(size: size * 0.18))
                
                Text("\(percentage)%")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
        }
    }

    private var ringLineWidth: CGFloat {
        size * 0.075
    }

    private var ringColor: Color {
        KawaiiDesign.energyColor(for: energyScore)
    }
}

// MARK: - Pillar Progress Bars
/// Three horizontal progress bars for Timing, Battery, and Spark
/// All pillars display as percentages

struct PillarBars: View {
    let timingScore: Double          // 0-1
    let batteryRemaining: Double     // 0-1 (1 = full, 0 = empty)
    let sparkPercentage: Double      // 0-100
    let isCompact: Bool

    init(timingScore: Double, batteryRemaining: Double, sparkPercentage: Double, isCompact: Bool = false) {
        self.timingScore = timingScore
        self.batteryRemaining = batteryRemaining
        self.sparkPercentage = sparkPercentage
        self.isCompact = isCompact
    }

    var body: some View {
        VStack(spacing: isCompact ? 4 : 6) {
            pillarRow(
                icon: "🕐",
                label: "Timing",
                value: Int(timingScore * 100),
                progress: timingScore,
                color: KawaiiDesign.Colors.timingBar
            )

            pillarRow(
                icon: "🔋",
                label: "Battery",
                value: Int(batteryRemaining * 100),
                progress: batteryRemaining,
                color: KawaiiDesign.Colors.batteryBar
            )

            pillarRow(
                icon: "⚡",
                label: "Spark",
                value: Int(sparkPercentage),
                progress: sparkPercentage / 100.0,
                color: KawaiiDesign.Colors.sparkBar
            )
        }
    }

    private func pillarRow(
        icon: String,
        label: String,
        value: Int,
        progress: Double,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 3) {
                Text(icon)
                    .font(.system(size: isCompact ? 8 : 10))

                Text(label)
                    .font(KawaiiDesign.Typography.pillarLabel)
                    .foregroundColor(.white.opacity(0.7))

                Spacer()

                Text("\(value)%")
                    .font(KawaiiDesign.Typography.pillarValue)
                    .foregroundColor(color)
            }

            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: KawaiiDesign.Layout.pillarBarCornerRadius)
                        .fill(Color.white.opacity(0.15))
                        .frame(height: KawaiiDesign.Layout.pillarBarHeight)

                    RoundedRectangle(cornerRadius: KawaiiDesign.Layout.pillarBarCornerRadius)
                        .fill(color)
                        .frame(
                            width: max(0, geometry.size.width * min(1.0, max(0, progress))),
                            height: KawaiiDesign.Layout.pillarBarHeight
                        )
                }
            }
            .frame(height: KawaiiDesign.Layout.pillarBarHeight)
        }
    }
}

// MARK: - Convenience Initializers

extension LargeEnergyRing {
    static func from(entry: EnergyWidgetEntry, size: CGFloat = 80) -> LargeEnergyRing {
        return LargeEnergyRing(
            percentage: entry.energyPercentage,
            energyScore: entry.energyScore,
            mascotExpression: entry.mascotExpression,
            size: size
        )
    }
}

extension PillarBars {
    static func from(entry: EnergyWidgetEntry, isCompact: Bool = false) -> PillarBars {
        return PillarBars(
            timingScore: entry.timingScore,
            batteryRemaining: entry.batteryRemaining,
            sparkPercentage: entry.sparkPercentage,
            isCompact: isCompact
        )
    }
}

// MARK: - Preview

#Preview("Energy Ring + Pillar Bars") {
    VStack(spacing: 20) {
        HStack(spacing: 16) {
            LargeEnergyRing(
                percentage: 75,
                energyScore: 4.5,
                mascotExpression: "😊",
                size: 90
            )

            VStack(alignment: .leading) {
                PillarBars(
                    timingScore: 0.85,
                    batteryRemaining: 0.75,
                    sparkPercentage: 65.0
                )
            }
            .frame(maxWidth: .infinity)
        }
        .padding()

        HStack(spacing: 16) {
            LargeEnergyRing(
                percentage: 29,
                energyScore: 1.76,
                mascotExpression: "😴",
                size: 90
            )

            VStack(alignment: .leading) {
                PillarBars(
                    timingScore: 0.7,
                    batteryRemaining: 0.71,
                    sparkPercentage: 22.0
                )
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
    }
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
