import SwiftUI
import Foundation

// MARK: - Widget Background
/// Ocean-themed gradient matching the main app's Color.oceanDepthGradient

struct KawaiiWidgetBackground: View {
    let energyScore: Double
    let isInFocus: Bool

    init(energyScore: Double, isInFocus: Bool = false) {
        self.energyScore = energyScore
        self.isInFocus = isInFocus
    }

    var body: some View {
        ZStack {
            // Ocean depth gradient (matches main app)
            LinearGradient(
                colors: [
                    KawaiiDesign.Colors.oceanTop,
                    KawaiiDesign.Colors.oceanMid,
                    KawaiiDesign.Colors.oceanBottom
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // Subtle energy-tinted glow
            RadialGradient(
                gradient: Gradient(colors: [
                    KawaiiDesign.energyColor(for: energyScore).opacity(0.1),
                    Color.clear
                ]),
                center: .topLeading,
                startRadius: 10,
                endRadius: 100
            )
        }
    }
}

// MARK: - Convenience

extension KawaiiWidgetBackground {
    static func from(entry: EnergyWidgetEntry) -> KawaiiWidgetBackground {
        return KawaiiWidgetBackground(
            energyScore: entry.energyScore,
            isInFocus: entry.isInFocusBlock
        )
    }
}
