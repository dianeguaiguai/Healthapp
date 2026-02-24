import SwiftUI

// MARK: - Sleep View Button
/// View button that opens sleep detail sheet
struct SleepViewButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "eye.fill")
                .font(.title3)
                .foregroundColor(.indigo)  // ✅ Changed from .blue to .indigo
        }
        .buttonStyle(.plain)
    }
}

