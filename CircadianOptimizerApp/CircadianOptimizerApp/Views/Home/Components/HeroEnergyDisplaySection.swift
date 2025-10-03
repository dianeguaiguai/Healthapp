import Foundation
import SwiftUI

struct HeroEnergyDisplaySection: View {
    let currentTime: Date
    let activeBlock: FocusBlockManager.FocusBlock?
    let getCurrentEnergyColor: () -> Color
    let getCurrentTCMPhase: () -> (character: String, name: String, description: String)
    let getCurrentEnergyLevel: () -> String
    let getOptimalActivitySuggestion: () -> String
    let getSimplifiedActivitySuggestion: () -> String
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                // Large Chinese Character Circle
                ZStack {
                    Circle()
                        .fill(getCurrentEnergyColor())
                        .frame(width: 80, height: 80)

                    Text(getCurrentTCMPhase().character)
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    // Simplified Energy Level + Time Display
                    HStack(spacing: 6) {
                        Text(getCurrentEnergyLevel())
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(getCurrentEnergyColor())
                            .lineLimit(1)

                        Text("•")
                            .foregroundColor(.secondary)

                        Text(currentTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                    }

                    // Short TCM Phase Context
                    Text(getCurrentTCMPhase().name)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    // Always show activity suggestion (even with active block)
                    Text(getSimplifiedActivitySuggestion())
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()
            }
        }
    }
}
