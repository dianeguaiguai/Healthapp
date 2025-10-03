import Foundation
import SwiftUI

struct ScheduleFocusBlockCTA: View {
    @Binding var showingSmartCreator: Bool
    let getOptimalActivityType: () -> String
    
    var body: some View {
        VStack(spacing: 12) {
            Button(action: {
                showingSmartCreator = true
                HapticManager.shared.impact(style: .medium)
            }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                    Text("Schedule Focus Block")
                        .fontWeight(.semibold)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                }
                .foregroundColor(.white)
                .padding()
                .background(Color.primaryRed)
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())

            Text("Optimal for \(getOptimalActivityType()) right now")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}
