import SwiftUI
import Foundation

// MARK: - Kawaii Energy Mascot
/// Simple mascot expression component (now integrated into LargeEnergyRing center)
/// Kept as a standalone component for potential future use

struct KawaiiEnergyMascot: View {
    let energyScore: Double
    let expression: String
    let isInFocus: Bool
    let size: CGFloat

    init(energyScore: Double, expression: String, isInFocus: Bool = false, size: CGFloat = KawaiiDesign.Mascot.mediumSize) {
        self.energyScore = energyScore
        self.expression = expression
        self.isInFocus = isInFocus
        self.size = size
    }

    var body: some View {
        Text(expression)
            .font(.system(size: size * 0.6))
    }
}

// MARK: - Convenience Initializers

extension KawaiiEnergyMascot {
    static func from(entry: EnergyWidgetEntry, size: CGFloat = KawaiiDesign.Mascot.mediumSize) -> KawaiiEnergyMascot {
        return KawaiiEnergyMascot(
            energyScore: entry.energyScore,
            expression: entry.mascotExpression,
            isInFocus: entry.isInFocusBlock,
            size: size
        )
    }

    static func withAutoExpression(
        energyScore: Double,
        isInFocus: Bool = false,
        size: CGFloat = KawaiiDesign.Mascot.mediumSize
    ) -> KawaiiEnergyMascot {
        let expression = KawaiiDesign.Mascot.Expression.from(
            energyScore: energyScore,
            isInFocus: isInFocus
        ).rawValue

        return KawaiiEnergyMascot(
            energyScore: energyScore,
            expression: expression,
            isInFocus: isInFocus,
            size: size
        )
    }
}
