import SwiftUI

// MARK: - Distraction Toast
// Brief confirmation toast shown when a distraction is logged

struct DistractionToast: View {
    let distractionId: UUID?
    let onDismiss: () -> Void
    
    @EnvironmentObject var distractionManager: DistractionManager
    
    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.title3)
                .foregroundColor(.orange)
            
            Text("Distraction logged")
                .font(.body)
                .fontWeight(.medium)
                .foregroundColor(.textPrimary)
            
            Spacer()
            
            // Undo button
            if let id = distractionId {
                Button(action: {
                    distractionManager.deleteDistraction(distractionId: id)
                    HapticManager.shared.playSuccess()
                    onDismiss()
                }) {
                    Text("Undo")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.primaryRed)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.primaryRed.opacity(0.1))
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            
            // Dismiss button
            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(UIColor.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 10, y: 4)
        )
        .padding(.horizontal)
        .padding(.top, 60) // Position below notch/status bar
    }
}

// MARK: - Preview
struct DistractionToast_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color.gray.opacity(0.1)
            
            DistractionToast(
                distractionId: UUID(),
                onDismiss: {}
            )
            .environmentObject(DistractionManager.shared)
        }
        .previewLayout(.sizeThatFits)
    }
}



