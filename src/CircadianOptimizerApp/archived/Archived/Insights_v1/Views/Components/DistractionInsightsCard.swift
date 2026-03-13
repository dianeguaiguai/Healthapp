import SwiftUI

// MARK: - Distraction Insights Card
// Shows analytics about distraction patterns in the Coach tab

struct DistractionInsightsCard: View {
    @EnvironmentObject var distractionManager: DistractionManager
    
    private var analytics: DistractionAnalytics {
        DistractionManager.shared.getDistractionAnalytics()
    }
    
    // Derived analytics for UI (avoid inline calls in ViewBuilder)
    private var counts: (total: Int, manual: Int, system: Int) {
        DistractionManager.shared.getAllDistractionCounts()
    }
    
    private var wowChange: Double? {
        getWeekOverWeekChange()
    }
    
    private var topApps: [(app: String, count: Int)] {
        getTopApps(lastNDays: 7, limit: 3)
    }
    
    // Only show card if there's enough data (at least 5 focus blocks with distractions)
    private var shouldShow: Bool {
        analytics.totalDistractions >= 5
    }
    
    var body: some View {
        if shouldShow {
            CardView {
                VStack(spacing: Spacing.md) {
                    // Header
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .font(.title2)
                            .foregroundColor(.orange)
                        
                        Text("Focus Insights")
                            .font(.h4)
                            .foregroundColor(.textPrimary)
                        
                        Spacer()
                    }
                    
                    // New: Total/breakdown row
                    Text("Total distractions: \(counts.total) (\(counts.manual) manual / \(counts.system) wellbeing)")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    // New: Week-over-week trend (positive means improvement = fewer distractions)
                    if let wow = wowChange {
                        let improvement = Int(wow.rounded())
                        Text("Trend: \(improvement)% vs. last week")
                            .font(.caption)
                            .foregroundColor(improvement >= 0 ? .green : .orange)
                    }

                    // New: Top apps (last 7 days)
                    if !topApps.isEmpty {
                        let topLine = topApps.map { "\($0.app): \($0.count)" }.joined(separator: " | ")
                        Text(topLine)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    // Main stats
                    VStack(spacing: Spacing.sm) {
                        // Average distractions
                        DistractionStatRow(
                            icon: "exclamationmark.circle",
                            label: "Avg. Distractions per Block",
                            value: String(format: "%.1f", analytics.averagePerBlock),
                            color: analytics.averagePerBlock < 3 ? Color.green : (analytics.averagePerBlock < 5 ? Color.orange : Color.red)
                        )
                        
                        // Most common app (preferred) or fallback to type
                        if let topApp = topApps.first {
                            DistractionStatRow(
                                icon: "apps.iphone",
                                label: "Most Common",
                                value: topApp.app,
                                color: Color.primaryRed
                            )
                        } else if let mostCommon = analytics.mostCommonType {
                            DistractionStatRow(
                                icon: mostCommon.icon,
                                label: "Most Common",
                                value: mostCommon.rawValue,
                                color: Color.primaryRed
                            )
                        }
                        
                        // Longest focus streak
                        if analytics.longestFocusStreak > 0 {
                            let minutes = Int(analytics.longestFocusStreak / 60)
                            DistractionStatRow(
                                icon: "timer",
                                label: "Longest Focus Streak",
                                value: "\(minutes) min",
                                color: Color.blue
                            )
                        }
                        
                        // Improvement
                        if let improvement = analytics.improvementPercentage {
                            ImprovementRow(improvement: improvement)
                        }
                    }
                    
                    // Insight message
                    InsightMessage(analytics: analytics)
                }
                .cardPadding()
            }
        }
    }
}

// MARK: - Distraction Stat Row
private struct DistractionStatRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 24)
            
            Text(label)
                .font(.body)
                .foregroundColor(.textSecondary)
            
            Spacer()
            
            Text(value)
                .font(.body)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
    }
}

// MARK: - Improvement Row
private struct ImprovementRow: View {
    let improvement: Double
    
    private var isImproving: Bool {
        improvement > 0
    }
    
    private var improvementText: String {
        let absValue = abs(improvement)
        return String(format: "%.0f%%", absValue)
    }
    
    var body: some View {
        HStack {
            Image(systemName: isImproving ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                .foregroundColor(isImproving ? .green : .orange)
                .frame(width: 24)
            
            Text("vs. Last Week")
                .font(.body)
                .foregroundColor(.textSecondary)
            
            Spacer()
            
            HStack(spacing: 4) {
                Text(isImproving ? "-" : "+")
                Text(improvementText)
            }
            .font(.body)
            .fontWeight(.semibold)
            .foregroundColor(isImproving ? .green : .orange)
        }
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill((isImproving ? Color.green : Color.orange).opacity(0.1))
        )
        .padding(.top, Spacing.xs)
    }
}

// MARK: - Insight Message
private struct InsightMessage: View {
    let analytics: DistractionAnalytics
    
    private var message: String {
        if let improvement = analytics.improvementPercentage, improvement > 0 {
            return "Great job! Your focus is improving. You're logging \(Int(improvement))% fewer distractions this week."
        } else if analytics.averagePerBlock < 2 {
            return "Excellent focus! You're maintaining high concentration with minimal distractions."
        } else if analytics.averagePerBlock < 4 {
            return "Good progress. Try to identify patterns in your most common distractions."
        } else {
            return "Logging distractions increases awareness. Keep tracking to improve your focus over time."
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: "lightbulb.fill")
                .font(.caption)
                .foregroundColor(.yellow)
            
            Text(message)
                .font(.caption)
                .foregroundColor(.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.yellow.opacity(0.1))
        )
        .padding(.top, Spacing.xs)
    }
}

// MARK: - Preview
struct DistractionInsightsCard_Previews: PreviewProvider {
    static var previews: some View {
        DistractionInsightsCard()
            .environmentObject(DistractionManager.shared)
            .padding()
            .previewLayout(.sizeThatFits)
    }
}

