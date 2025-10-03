import Foundation
import SwiftUI

struct RecommendationChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primaryRed.opacity(0.1))
            .foregroundColor(.primaryRed)
            .cornerRadius(20)
    }
}
