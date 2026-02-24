import SwiftUI

// MARK: - Streak FAB
/// Floating action button showing current streak number
/// Shows fire emoji with streak count
struct StreakFAB: View {
    @ObservedObject private var streakManager = StreakManager.shared
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 32, height: 32)
                    
                    // Fire icon
                    Text(streakManager.getStreakEmoji())
                        .font(.system(size: 16))
                }
                
                // Small label showing streak number
                Text("\(streakManager.currentStreak)")
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview
#Preview {
    StreakFAB(onTap: {})
        .padding()
        .background(Color.gray.opacity(0.1))
}

