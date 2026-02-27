import SwiftUI

// MARK: - Recovery Log Button
/// Compact + button that directly opens recovery session scheduling
struct RecoveryLogButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "plus.circle.fill")
                .font(.title2)
                .foregroundColor(.green.opacity(0.7)) // ✅ Green with transparency to match FAB icon
        }
        .buttonStyle(.plain)
    }
}

