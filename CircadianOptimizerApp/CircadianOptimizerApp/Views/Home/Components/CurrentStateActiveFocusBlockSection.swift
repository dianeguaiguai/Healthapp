import Foundation
import SwiftUI

struct CurrentStateActiveFocusBlockSection: View {
    let activeBlock: FocusBlockManager.FocusBlock
    let timeRemaining: TimeInterval
    let progressPercentage: Double
    @ObservedObject var focusBlockManager: FocusBlockManager
    let formatTimeRemaining: (TimeInterval) -> String
    let getEnergyAlignmentText: () -> String
    let getEnergyAlignmentColor: () -> Color
    
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "play.circle.fill")
                    .foregroundColor(.green)
                    .font(.title2)

                Text("Active Focus Block")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Spacer()

                // Large Countdown Timer
                Text(formatTimeRemaining(timeRemaining))
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(.green)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            HStack(spacing: 12) {
                Image(systemName: activeBlock.type.icon)
                    .foregroundColor(.primaryRed)
                    .font(.title2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(activeBlock.title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(activeBlock.tcmPhase)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        
                        Text(getEnergyAlignmentText())
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(getEnergyAlignmentColor())
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer()

                // Progress indicator
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(progressPercentage))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)

                    ProgressView(value: progressPercentage, total: 100)
                        .progressViewStyle(LinearProgressViewStyle(tint: .green))
                        .frame(width: 60)
                }
            }

            // Action Buttons for Active Block
            HStack(spacing: 12) {
                Button("Extend +15m") {
                    print("🔄 Extending focus block: \(activeBlock.title)")
                    focusBlockManager.extendFocusBlock(activeBlock.id, byMinutes: 15)
                    HapticManager.shared.impact(style: .light)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .frame(maxWidth: .infinity)

                Button("Complete") {
                    focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                    HapticManager.shared.impact(style: .medium)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(.green)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(Color.green.opacity(0.05))
        .cornerRadius(12)
    }
}
