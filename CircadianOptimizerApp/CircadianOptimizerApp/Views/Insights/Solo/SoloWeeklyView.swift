import SwiftUI

// MARK: - Solo Weekly View
/// Weekly view with week-at-a-glance and daily deep dive
struct SoloWeeklyView: View {
    @ObservedObject var viewModel: SoloModeViewModel
    @State private var selectedDay: Int = 0
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Week at a Glance
                weekAtGlanceSection
                
                // Daily Deep Dive
                if let weekData = viewModel.weekData, !weekData.days.isEmpty {
                    dailyDeepDiveSection(weekData: weekData)
                }
                
                // Week Insights
                if let weekData = viewModel.weekData {
                    weekInsightsSection(weekData: weekData)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
        }
        // Background uses parent's oceanDepthGradient from MainAppView
        .onAppear {
            // ✅ FIX: Removed duplicate sync - already handled by SoloModeContainer
            // Sync is now only triggered once at the container level to avoid duplicate operations
            
            if viewModel.weekData == nil {
                viewModel.loadCurrentWeekData()
            } else {
                // ✅ FIX: If weekData is already loaded, set selection to today (last item)
                if let weekData = viewModel.weekData, !weekData.days.isEmpty {
                    selectedDay = weekData.days.count - 1
                }
            }
        }
        .onChange(of: viewModel.weekData?.days.count) { dayCount in
            // ✅ FIX: Default selection to today (last item) when week data loads
            // Using days.count as the trigger since Int is Equatable
            if let count = dayCount, count > 0 {
                // Today is always the last day (index count - 1)
                selectedDay = count - 1
            }
        }
    }
    
    // MARK: - Week at a Glance Section
    
    private var weekAtGlanceSection: some View {
        Group {
            if let weekData = viewModel.weekData {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Your Week at a Glance")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            
                            Text(dateRangeString(from: weekData.startDate, to: weekData.endDate))
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                    
                    // Combined scrollable view with graph and date boxes aligned
                    ScrollView(.horizontal, showsIndicators: false) {
                        // ✅ FIX: Use exact, consistent calculations that work across all screen sizes
                        // Chart constants - must match WeekContinuousCurveCanvas exactly
                        let chartPaddingLeading: CGFloat = 40
                        let chartPaddingTrailing: CGFloat = 20
                        let numberOfDays: CGFloat = 7 // Chart always uses 7 days
                        let totalPadding = chartPaddingLeading + chartPaddingTrailing // 60
                        
                        // ✅ FIX: Calculate graph width robustly for all screen sizes
                        // Use screen width as base but ensure minimum readable width
                        // Account for container padding (24 on each side = 48 total)
                        let screenWidth = UIScreen.main.bounds.width
                        let containerPadding: CGFloat = 48 // 24 padding on each side from parent
                        let availableWidth = screenWidth - containerPadding
                        
                        // Desired day width for readability
                        let desiredDayWidth: CGFloat = 120
                        let calculatedWidth = CGFloat(weekData.days.count) * desiredDayWidth
                        
                        // Use the larger of: calculated width or available width, but ensure minimum
                        let minGraphWidth: CGFloat = 840
                        let graphWidth = max(minGraphWidth, max(calculatedWidth, availableWidth))
                        
                        // Chart width is 50% of graphWidth
                        let chartWidth = graphWidth * 0.5
                        
                        // Calculate chart dimensions - these must match WeekContinuousCurveCanvas calculations exactly
                        // Use the same formula: size.width - padding.leading - padding.trailing
                        let chartContentWidth = chartWidth - chartPaddingLeading - chartPaddingTrailing
                        let dayWidth = chartContentWidth / numberOfDays
                        
                        VStack(spacing: 0) {
                            // Week curve - use 50% width
                            WeekContinuousCurveCanvas(weekData: weekData)
                                .frame(width: chartWidth)
                            
                            // Week summary cards - align with chart day centers using exact same calculations
                            // Chart day centers: padding.leading + (chartContentWidth / 7) * (dayIndex + 0.5)
                            // Card centers: chartPaddingLeading + dayWidth * (dayIndex + 0.5)
                            // Since dayWidth = chartContentWidth / 7, these match exactly
                            HStack(spacing: 0) {
                                // Leading padding - exactly matches chart padding (40)
                                Color.clear
                                    .frame(width: chartPaddingLeading)
                                
                                // Date boxes - each exactly matches day width in chart
                                ForEach(Array(weekData.days.enumerated()), id: \.offset) { index, day in
                                    DaySummaryCard(
                                        day: day,
                                        isSelected: selectedDay == index,
                                        onTap: {
                                            withAnimation(.spring(response: 0.3)) {
                                                selectedDay = index
                                            }
                                        }
                                    )
                                    .frame(width: dayWidth, alignment: .center) // Explicit center alignment
                                }
                                
                                // Trailing padding - exactly matches chart padding (20)
                                Color.clear
                                    .frame(width: chartPaddingTrailing)
                            }
                            .frame(width: chartWidth, alignment: .leading) // Explicit leading alignment - matches chart width
                        }
                    }
                }
                .padding(24)
                .frame(maxHeight: 250) // Card height is 50% of original (~438px → ~219px, using 250px for better fit)
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 0.95, green: 0.97, blue: 1.0),
                            Color(red: 0.98, green: 0.95, blue: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .cornerRadius(24)
                .shadow(color: Color.purple.opacity(0.15), radius: 12, y: 4)
            } else {
                ProgressView("Loading week data...")
                    .frame(height: 200)
            }
        }
    }
    
    // MARK: - Daily Deep Dive Section
    
    private func dailyDeepDiveSection(weekData: WeekData) -> some View {
        VStack(spacing: 16) {
            // Header without navigation arrows
            HStack {
                Text("Daily Deep Dive")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Swipable day cards with dynamic height
            GeometryReader { geometry in
                TabView(selection: $selectedDay) {
                    ForEach(Array(weekData.days.enumerated()), id: \.offset) { index, day in
                        DailyDetailCard(day: day)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: calculateCardHeight(availableHeight: geometry.size.height))
                .animation(.spring(response: 0.3), value: selectedDay)
            }
            .frame(height: calculateCardHeight(availableHeight: UIScreen.main.bounds.height * 0.6))
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.95, green: 0.97, blue: 1.0),
                    Color(red: 0.98, green: 0.95, blue: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color.purple.opacity(0.15), radius: 12, y: 4)
    }
    
    // Helper function to calculate dynamic card height
    private func calculateCardHeight(availableHeight: CGFloat) -> CGFloat {
        // Account for header, padding, and spacing
        let headerHeight: CGFloat = 60 // Header + spacing
        let padding: CGFloat = 48 // Top and bottom padding (24 * 2)
        let usableHeight = availableHeight - headerHeight - padding
        
        // Use most of the available height, with min/max constraints
        let calculatedHeight = usableHeight * 0.95
        
        // Ensure reasonable bounds
        let minHeight: CGFloat = 650
        let maxHeight: CGFloat = 950
        
        return max(minHeight, min(calculatedHeight, maxHeight))
    }
    
    // MARK: - Week Insights Section
    
    private func weekInsightsSection(weekData: WeekData) -> some View {
        // Calculate totals with actual values from managers (matching FAB bar units)
        // Move calculations outside ViewBuilder to avoid control flow issues
        let calendar = Calendar.current
        let weekStart = weekData.startDate
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        
        // Filter out days without data and calculate Work Energy for each
        let daysWithData = weekData.days.filter { !$0.energyData.isEmpty }
        
        // Calculate Work Energy percentage for each day
        func getWorkEnergyPercentage(for day: DayData) -> Int {
            // Convert EnergyPoint array to scores array
            var scores: [Double] = Array(repeating: 0.0, count: 24)
            for point in day.energyData {
                if point.hour >= 0 && point.hour < 24 {
                    scores[point.hour] = (point.energy / 100.0) * 6.0
                }
            }
            
            // Calculate metrics
            if let metrics = EnergyAnalyticsManager.shared.calculateDailyMetrics(
                from: scores,
                date: day.date
            ) {
                return metrics.workEnergyPercentage
            }
            return 0
        }
        
        let bestDay = daysWithData.max(by: { getWorkEnergyPercentage(for: $0) < getWorkEnergyPercentage(for: $1) })
        let workEnergyValues = daysWithData.map { getWorkEnergyPercentage(for: $0) }
        let weekAverage = workEnergyValues.isEmpty ? 0 : workEnergyValues.reduce(0, +) / workEnergyValues.count
        
        return VStack(spacing: 16) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 20))
                    .foregroundColor(Color(red: 0.96, green: 0.62, blue: 0.04))
                
                Text("This Week's Insights")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Insights grid - only show Best Day and Week Average
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ], spacing: 16) {
                // Only show Best Day if there's data
                if let bestDay = bestDay {
                    InsightCard(
                        emoji: "🏆",
                        title: "Best Day",
                        value: "\(bestDay.day) - \(getWorkEnergyPercentage(for: bestDay))%",
                        subtitle: "Keep up that routine!",
                        color: .green
                    )
                }
                
                InsightCard(
                    emoji: "📊",
                    title: "Week Average",
                    value: daysWithData.isEmpty ? "No Data" : "\(weekAverage)%",
                    subtitle: "Work Energy",
                    color: .purple
                )
            }
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.98, blue: 0.93),
                    Color(red: 0.99, green: 0.95, blue: 0.87)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.2), radius: 12, y: 4)
    }
    
    // MARK: - Helpers
    
    private func dateRangeString(from startDate: Date, to endDate: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let start = formatter.string(from: startDate)
        let end = formatter.string(from: endDate)
        return "\(start) - \(end)"
    }
    
}

// MARK: - Preview
struct SoloWeeklyView_Previews: PreviewProvider {
    static var previews: some View {
        SoloWeeklyView(viewModel: SoloModeViewModel())
    }
}
