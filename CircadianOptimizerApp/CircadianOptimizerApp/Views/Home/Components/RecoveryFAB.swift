import SwiftUI

// MARK: - Recovery FAB
/// Floating action button for recovery tracking
/// Shows recovery icon with green shamrock
struct RecoveryFAB: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(Color.green.opacity(0.15))
                        .frame(width: 32, height: 32)
                    
                    // Recovery icon - green shamrock
                    Text("☘️")
                        .font(.system(size: 16))
                }
                
                // Small label
                Text("Recovery")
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
    RecoveryFAB(onTap: {})
        .padding()
        .background(Color.gray.opacity(0.1))
}




