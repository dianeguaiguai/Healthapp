import Foundation
import SwiftUI

struct PerformanceScoreSection: View {
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Performance Score", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                VStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis.circle")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    
                    Text("Coming Soon")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Text("Track your performance patterns and get personalized insights")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
            .padding(20)
        }
    }
}
