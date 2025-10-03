import Foundation
import SwiftUI

struct ActiveFocusBlockSection: View {
    let block: FocusBlockManager.FocusBlock
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Active Focus Block", systemImage: "play.circle.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                ActiveFocusBlockCard(
                    block: block,
                    currentTime: currentTime,
                    focusBlockManager: focusBlockManager
                )
            }
            .padding(20)
        }
    }
}
