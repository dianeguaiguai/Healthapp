import SwiftUI

// MARK: - Water Log Button
/// Compact + button with amount selection for water logging
struct WaterLogButton: View {
    @State private var showingAmountSelector = false
    let onLog: (Int) -> Void
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // Main + button
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    showingAmountSelector.toggle()
                }
                HapticManager.shared.impact(style: .light)
            }) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
            }
            .buttonStyle(.plain)
            
            // Amount selector overlay (appears when showingAmountSelector is true)
            if showingAmountSelector {
                HStack(spacing: 8) {
                    AmountButton(amount: 250, icon: "drop.fill", onTap: {
                        onLog(250)
                        withAnimation {
                            showingAmountSelector = false
                        }
                    })
                    
                    AmountButton(amount: 500, icon: "drop.fill", onTap: {
                        onLog(500)
                        withAnimation {
                            showingAmountSelector = false
                        }
                    })
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemBackground))
                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
                )
                .transition(.scale.combined(with: .opacity))
                .offset(x: -120) // Position to the left of the + button
            }
        }
    }
}

// MARK: - Amount Button
private struct AmountButton: View {
    let amount: Int
    let icon: String
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(.blue)
                Text("\(amount)ml")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(width: 50, height: 50)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.blue.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }
}

