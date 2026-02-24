import SwiftUI

/// 24-hour energy profile comparison chart for onboarding
/// Shows baseline (user's current) vs optimal (with health actions) energy profiles
/// Uses the new universal TCM-based modifier system
struct OnboardingEnergyComparisonChart: View {
    let baselineScores: [Double] // 24-hour baseline scores
    let optimalScores: [Double] // 24-hour optimal scores
    let wakeHour: Int
    
    private let minScore: Double = 2.0
    private let maxScore: Double = 6.0
    private var scoreRange: Double { maxScore - minScore }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Your Energy Profile")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Current vs. Optimal with Health Actions")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // Chart
            GeometryReader { geometry in
                let chartWidth = geometry.size.width
                let chartHeight = geometry.size.height
                let padding: CGFloat = 40
                let plotWidth = chartWidth - (padding * 2)
                let plotHeight = chartHeight - (padding * 2)
                
                ZStack {
                    // Background
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.systemGray6))
                    
                    // Grid lines (vertical for hours)
                    ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                        let x = padding + (CGFloat(hour) / 23.0) * plotWidth
                        Path { path in
                            path.move(to: CGPoint(x: x, y: padding))
                            path.addLine(to: CGPoint(x: x, y: chartHeight - padding))
                        }
                        .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                    }
                    
                    // Grid lines (horizontal for energy scores)
                    ForEach([2, 3, 4, 5, 6], id: \.self) { score in
                        let y = padding + plotHeight - ((CGFloat(score) - minScore) / scoreRange) * plotHeight
                        Path { path in
                            path.move(to: CGPoint(x: padding, y: y))
                            path.addLine(to: CGPoint(x: chartWidth - padding, y: y))
                        }
                        .stroke(Color.gray.opacity(0.1), lineWidth: 1)
                    }
                    
                    // Y-axis labels (energy scores)
                    ForEach([2, 3, 4, 5, 6], id: \.self) { score in
                        let y = padding + plotHeight - ((CGFloat(score) - minScore) / scoreRange) * plotHeight
                        Text("\(Int(score))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .position(x: padding - 20, y: y)
                    }
                    
                    // Optimal energy line (green)
                    if !optimalScores.isEmpty {
                        optimalEnergyLine(
                            width: plotWidth,
                            height: plotHeight,
                            padding: padding
                        )
                    }
                    
                    // Baseline energy line (orange/red)
                    if !baselineScores.isEmpty {
                        baselineEnergyLine(
                            width: plotWidth,
                            height: plotHeight,
                            padding: padding
                        )
                    }
                    
                    // Hour labels on X-axis
                    ForEach([0, 6, 12, 18], id: \.self) { hour in
                        let x = padding + (CGFloat(hour) / 23.0) * plotWidth
                        Text(hourLabel(hour))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .position(x: x, y: chartHeight - padding + 20)
                    }
                }
            }
            .frame(height: 250)
            
            // Legend
            HStack(spacing: 20) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 8, height: 8)
                    Text("Current")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Optimal")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Optimization highlights
            optimizationHighlights
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(16)
    }
    
    // MARK: - Chart Lines
    
    private func baselineEnergyLine(width: CGFloat, height: CGFloat, padding: CGFloat) -> some View {
        Path { path in
            for (index, score) in baselineScores.enumerated() {
                let x = padding + (CGFloat(index) / 23.0) * width
                let normalizedScore = (score - minScore) / scoreRange
                let y = padding + height - (normalizedScore * height)
                
                if index == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
        }
        .stroke(Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }
    
    private func optimalEnergyLine(width: CGFloat, height: CGFloat, padding: CGFloat) -> some View {
        Path { path in
            for (index, score) in optimalScores.enumerated() {
                let x = padding + (CGFloat(index) / 23.0) * width
                let normalizedScore = (score - minScore) / scoreRange
                let y = padding + height - (normalizedScore * height)
                
                if index == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
        }
        .stroke(Color.green, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
    }
    
    // MARK: - Helpers
    
    private func hourLabel(_ hour: Int) -> String {
        switch hour {
        case 0: return "12a"
        case 6: return "6a"
        case 12: return "12p"
        case 18: return "6p"
        default: return "\(hour)"
        }
    }
    
    // MARK: - Optimization Highlights
    
    private var optimizationHighlights: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Key Optimization Opportunities")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            // Find hours with biggest gaps
            let gaps = zip(baselineScores, optimalScores).enumerated().map { index, scores in
                (hour: index, gap: scores.1 - scores.0)
            }.sorted { $0.gap > $1.gap }.prefix(3)
            
            ForEach(Array(gaps), id: \.hour) { gap in
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.circle.fill")
                        .foregroundColor(.green)
                        .font(.caption)
                    
                    Text("Hour \(gap.hour): +\(String(format: "%.1f", gap.gap)) energy with optimal actions")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.top, 8)
    }
}

