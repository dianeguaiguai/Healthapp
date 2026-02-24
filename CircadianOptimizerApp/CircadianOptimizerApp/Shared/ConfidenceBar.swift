import SwiftUI

// MARK: - Confidence Bar
/// Visual representation of AI insight confidence level
struct ConfidenceBar: View {
    let confidence: Double // 0.0 - 1.0
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Confidence:")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text(confidenceLabel)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(getConfidenceColor())
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background bar
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.secondary.opacity(0.2))
                        .frame(height: 4)
                    
                    // Confidence fill
                    RoundedRectangle(cornerRadius: 2)
                        .fill(getConfidenceColor())
                        .frame(width: geometry.size.width * CGFloat(confidence), height: 4)
                        .animation(.easeInOut(duration: 0.5), value: confidence)
                }
            }
            .frame(height: 4)
        }
    }
    
    private var confidenceLabel: String {
        "\(Int(confidence * 100))%"
    }
    
    private func getConfidenceColor() -> Color {
        switch confidence {
        case 0.9...1.0: return .emeraldGreen
        case 0.75..<0.9: return .blue
        case 0.6..<0.75: return Color.skyBlue
        case 0.4..<0.6: return .orange
        default: return .secondary
        }
    }
}

// MARK: - Preview
struct ConfidenceBar_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            ConfidenceBar(confidence: 0.95)
            ConfidenceBar(confidence: 0.85)
            ConfidenceBar(confidence: 0.70)
            ConfidenceBar(confidence: 0.50)
            ConfidenceBar(confidence: 0.30)
        }
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}

