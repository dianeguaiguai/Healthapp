import SwiftUI

// MARK: - Metric Explanation Sheet
/// Shows detailed explanation for a specific metric
struct MetricExplanationSheet: View {
    let explanation: MetricExplanation
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header with current value
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(explanation.type.title)
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Spacer()
                            
                            // Status badge
                            let status = explanation.status
                            HStack(spacing: 4) {
                                Image(systemName: status.icon)
                                    .font(.caption)
                                Text(status.message)
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }
                            .foregroundColor(status.color)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(status.color.opacity(0.1))
                            )
                        }
                        
                        // Current value
                        HStack(alignment: .bottom, spacing: 8) {
                            Text(formatValue(explanation.currentValue))
                                .font(.system(size: 48, weight: .bold))
                                .foregroundColor(explanation.status.color)
                            
                            if let baseline = explanation.baselineValue {
                                let change = explanation.currentValue - baseline
                                HStack(spacing: 4) {
                                    Image(systemName: change >= 0 ? "arrow.up" : "arrow.down")
                                        .font(.caption)
                                    Text("\(String(format: "%.1f", abs(change)))")
                                        .font(.subheadline)
                                }
                                .foregroundColor(change >= 0 ? .emeraldGreen : .orange)
                            }
                        }
                    }
                    .padding(.bottom, 8)
                    
                    Divider()
                    
                    // Short description
                    VStack(alignment: .leading, spacing: 8) {
                        Text("What it measures:")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text(explanation.type.shortDescription)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Divider()
                    
                    // Detailed explanation
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Detailed Explanation")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text(explanation.type.detailedExplanation)
                            .font(.body)
                            .foregroundColor(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    
                    Divider()
                    
                    // Targets
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Targets")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        HStack(spacing: 16) {
                            TargetBadge(
                                label: "Good",
                                value: formatThreshold(explanation.type.goodThreshold),
                                color: .blue,
                                isLowerBetter: explanation.type.isLowerBetter
                            )
                            
                            TargetBadge(
                                label: "Excellent",
                                value: formatThreshold(explanation.type.excellentThreshold),
                                color: .emeraldGreen,
                                isLowerBetter: explanation.type.isLowerBetter
                            )
                        }
                    }
                }
                .padding(20)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func formatValue(_ value: Double) -> String {
        if value >= 100 {
            return String(format: "%.0f", value)
        } else if value >= 10 {
            return String(format: "%.1f", value)
        } else {
            return String(format: "%.2f", value)
        }
    }
    
    private func formatThreshold(_ threshold: Double) -> String {
        if threshold >= 100 {
            return String(format: "%.0f", threshold)
        } else if threshold >= 10 {
            return String(format: "%.1f", threshold)
        } else {
            return String(format: "%.2f", threshold)
        }
    }
}

struct TargetBadge: View {
    let label: String
    let value: String
    let color: Color
    let isLowerBetter: Bool
    
    var body: some View {
        VStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(color.opacity(0.1))
        )
    }
}

