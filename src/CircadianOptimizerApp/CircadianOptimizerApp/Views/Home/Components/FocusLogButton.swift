import SwiftUI

// MARK: - Focus Log Button
/// Compact + button that directly opens focus block creation
struct FocusLogButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "plus.circle.fill")
                .font(.title2)
                .foregroundColor(.red)
        }
        .buttonStyle(.plain)
    }
}








