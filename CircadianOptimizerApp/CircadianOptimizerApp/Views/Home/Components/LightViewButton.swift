import SwiftUI

// MARK: - Light View Button
/// View button that opens light insights view
struct LightViewButton: View {
    let onTap: () -> Void
    
    var body: some View {
        Button(action: {
            onTap()
            HapticManager.shared.impact(style: .light)
        }) {
            Image(systemName: "eye.fill")
                .font(.title3)
                .foregroundColor(.yellow)
        }
        .buttonStyle(.plain)
    }
}








