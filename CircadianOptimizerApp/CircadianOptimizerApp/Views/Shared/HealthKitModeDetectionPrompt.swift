import SwiftUI

struct HealthKitModeDetectionPrompt: View {
    let dataQuality: HealthKitManager.HealthKitDataQuality
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 24) {
            // Icon
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.2))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "heart.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.green)
            }
            
            // Title
            Text("HealthKit Data Quality Improved")
                .font(.title2)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
            
            // Description
            VStack(spacing: 12) {
                Text("Your HealthKit data quality has improved:")
                    .font(.body)
                    .foregroundColor(.secondary)
                
                Text(dataQuality.description)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .padding(.horizontal)
            }
            .multilineTextAlignment(.center)
            
            // Action buttons
            VStack(spacing: 12) {
                Button(action: {
                    // Handle upgrade to automatic mode
                    dismiss()
                }) {
                    Text("Switch to Automatic Mode")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green)
                        .cornerRadius(12)
                }
                
                Button(action: {
                    dismiss()
                }) {
                    Text("Keep Manual Mode")
                        .font(.body)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(32)
        .background(Color(.systemBackground))
        .cornerRadius(20)
        .shadow(radius: 20)
    }
}
