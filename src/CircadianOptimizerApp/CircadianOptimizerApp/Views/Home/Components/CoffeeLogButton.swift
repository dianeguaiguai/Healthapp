import SwiftUI

// MARK: - Coffee Log Button
/// Compact + button with cup selection for coffee logging
struct CoffeeLogButton: View {
    @State private var showingCupSelector = false
    let onLog: (Int) -> Void // Int = number of cups
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // Main + button
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    showingCupSelector.toggle()
                }
                HapticManager.shared.impact(style: .light)
            }) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .foregroundColor(.brown)
            }
            .buttonStyle(.plain)
            
            // Cup selector overlay (appears when showingCupSelector is true)
            if showingCupSelector {
                HStack(spacing: 8) {
                    CupButton(cups: 1, icon: "cup.and.saucer.fill", onTap: {
                        onLog(1)
                        withAnimation {
                            showingCupSelector = false
                        }
                    })
                    
                    CupButton(cups: 2, icon: "cup.and.saucer.fill", onTap: {
                        onLog(2)
                        withAnimation {
                            showingCupSelector = false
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

// MARK: - Cup Button
private struct CupButton: View {
    let cups: Int
    let icon: String
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(.brown)
                Text("\(cups) cup\(cups > 1 ? "s" : "")")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(width: 50, height: 50)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.brown.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }
}

