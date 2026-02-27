import SwiftUI

// MARK: - Meal Log Button
/// Compact + button that directly opens meal input sheet
struct MealLogButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "plus.circle.fill")
                .font(.title2)
                .foregroundColor(.orange)
        }
        .buttonStyle(.plain)
    }
}

