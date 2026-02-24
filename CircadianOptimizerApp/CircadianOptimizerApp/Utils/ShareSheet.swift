import SwiftUI
import UIKit

// MARK: - Share Sheet
/// SwiftUI wrapper for UIActivityViewController to share content
struct ShareSheet: Identifiable, UIViewControllerRepresentable {
    let id = UUID()
    let items: [Any]
    let applicationActivities: [UIActivity]? = nil
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: items,
            applicationActivities: applicationActivities
        )
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // No update needed
    }
}

// MARK: - Share Sheet View
/// SwiftUI View wrapper for ShareSheet
struct ShareSheetView: View {
    let items: [Any]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ShareSheet(items: items)
    }
}






