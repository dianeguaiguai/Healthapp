import SwiftUI

// MARK: - Exercise View Button
/// View button that opens exercise detail sheet
struct ExerciseViewButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "eye.fill")
                .font(.title3)
                .foregroundColor(.pink.opacity(0.7)) // ✅ Pink with transparency to match FAB icon
        }
        .buttonStyle(.plain)
    }
}

