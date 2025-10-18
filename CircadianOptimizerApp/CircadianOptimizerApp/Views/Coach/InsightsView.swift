import SwiftUI

// MARK: - Insights View (Renamed from Coach)
/// Consolidated insights tab with AI-powered pattern detection
/// NO action buttons - pure learning and analytics
struct InsightsView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Insights")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Learn from your patterns")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 16)
                
                // Single scrollable content (no sub-tabs)
                WeekSummaryCard()
                    .padding(.horizontal, 24)
                
                EnergyPatternsCard()
                    .padding(.horizontal, 24)
                
                AIInsightsCard()
                    .padding(.horizontal, 24)
            }
            .padding(.bottom, 100) // Account for tab bar
        }
        .background(Color(UIColor.systemGroupedBackground))
    }
}