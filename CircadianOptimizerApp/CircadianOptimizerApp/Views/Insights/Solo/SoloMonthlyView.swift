import SwiftUI

// MARK: - Solo Monthly View
/// Monthly overview with calendar heatmap, trends, and insights
struct SoloMonthlyView: View {
    @ObservedObject var viewModel: SoloModeViewModel
    @State private var selectedDay: DayData?
    @State private var showAIChat = false
    @State private var derivedMonthData: MonthData?
    
    var body: some View {
        let data = derivedMonthData
        ScrollView {
            VStack(spacing: 24) {
                if let data {
                    // Month navigation
                    monthNavigationSection(data: data)
                    
                    // Calendar work energy rings
                    calendarWorkEnergyRingsSection(data: data)
                    
                    // Monthly insights
                    monthlyInsightsSection(data: data)
                    
                } else {
                    ProgressView("Loading monthly data...")
                        .frame(height: 200)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .sheet(isPresented: $showAIChat) {
            AIChatView()
        }
        .onAppear {
            if derivedMonthData == nil {
                if let monthlyData = viewModel.monthlyData {
                    derivedMonthData = MonthData.from(monthlyData: monthlyData)
                } else {
                    viewModel.loadCurrentMonthData()
                }
            }
        }
        .onChange(of: viewModel.monthlyData?.month) { _ in
            if let monthlyData = viewModel.monthlyData {
                derivedMonthData = MonthData.from(monthlyData: monthlyData)
            } else {
                derivedMonthData = nil
            }
        }
        .onChange(of: viewModel.monthlyDataRefreshTrigger) { _ in
            // ✅ FIX: Refresh derived data when monthlyData is updated (even if month hasn't changed)
            if let monthlyData = viewModel.monthlyData {
                derivedMonthData = MonthData.from(monthlyData: monthlyData)
            }
        }
    }
    
    // MARK: - Month Navigation
    
    private func monthNavigationSection(data: MonthData) -> some View {
        HStack {
            Button(action: {
                withAnimation {
                    viewModel.loadPreviousMonth()
                }
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
            }
            .disabled(!viewModel.canLoadPreviousMonth())
            
            Spacer()
            
            VStack(spacing: 4) {
                Text(data.monthName)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.primary)
                
                Text(String(data.year))
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: {
                withAnimation {
                    viewModel.loadNextMonth()
                }
            }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
            }
            .disabled(!viewModel.canLoadNextMonth())
        }
        .padding(.vertical, 8)
    }
    
    // MARK: - Calendar Work Energy Rings Section
    
    private func calendarWorkEnergyRingsSection(data: MonthData) -> some View {
        VStack(spacing: 16) {
            HStack {
                Text("Monthly Overview")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            CalendarWorkEnergyRingsView(monthData: data, selectedDay: $selectedDay)
        }
        .padding(20)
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
    
    // MARK: - Monthly Insights Section
    
    private func monthlyInsightsSection(data: MonthData) -> some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.orange)
                
                Text("Monthly Insights")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            HStack(spacing: 12) {
                // Best Day - calculate Work Energy
                let bestDayWorkEnergy: Int = {
                    guard let bestDay = data.bestDay, !bestDay.energyData.isEmpty else { return 0 }
                    // Convert EnergyPoint array to scores array
                    var scores: [Double] = Array(repeating: 0.0, count: 24)
                    for point in bestDay.energyData {
                        if point.hour >= 0 && point.hour < 24 {
                            scores[point.hour] = (point.energy / 100.0) * 6.0
                        }
                    }
                    // Calculate metrics
                    if let metrics = EnergyAnalyticsManager.shared.calculateDailyMetrics(
                        from: scores,
                        date: bestDay.date
                    ) {
                        return metrics.workEnergyPercentage
                    }
                    return 0
                }()
                
                // Monthly Average - calculate average Work Energy for all days with data
                let monthlyWorkEnergyAverage: Int = {
                    let allDays = data.calendarDays.compactMap { $0.dayData }.filter { !$0.energyData.isEmpty }
                    guard !allDays.isEmpty else { return 0 }
                    
                    let workEnergyValues = allDays.map { day -> Int in
                        var scores: [Double] = Array(repeating: 0.0, count: 24)
                        for point in day.energyData {
                            if point.hour >= 0 && point.hour < 24 {
                                scores[point.hour] = (point.energy / 100.0) * 6.0
                            }
                        }
                        if let metrics = EnergyAnalyticsManager.shared.calculateDailyMetrics(
                            from: scores,
                            date: day.date
                        ) {
                            return metrics.workEnergyPercentage
                        }
                        return 0
                    }
                    return workEnergyValues.reduce(0, +) / workEnergyValues.count
                }()
                
                MonthlyInsightCard(
                    emoji: "🏆",
                    title: "Best Day",
                    value: data.bestDay != nil ? "\(bestDayWorkEnergy)%" : "N/A",
                    subtitle: data.bestDay != nil ? formatDate(data.bestDay!.date) : "No data",
                    color: .green
                )
                
                MonthlyInsightCard(
                    emoji: "📈",
                    title: "Monthly Average",
                    value: "\(monthlyWorkEnergyAverage)%",
                    subtitle: "Work Energy",
                    color: .blue
                )
            }
        }
        .padding(20)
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
        .shadow(color: Color.orange.opacity(0.15), radius: 12, y: 4)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
    
}

// MARK: - Calendar Work Energy Rings View

struct CalendarWorkEnergyRingsView: View {
    let monthData: MonthData
    @Binding var selectedDay: DayData?
    
    private let daysOfWeek = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    
    var body: some View {
        VStack(spacing: 8) {
            // Days of week header
            HStack(spacing: 0) {
                ForEach(daysOfWeek, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 4)
            
            // Calendar grid with work energy rings
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(monthData.calendarDays) { calendarDay in
                    CalendarWorkEnergyRingCell(
                        calendarDay: calendarDay,
                        isSelected: selectedDay?.id == calendarDay.dayData?.id,
                        onTap: {
                            if let dayData = calendarDay.dayData {
                                withAnimation(.spring(response: 0.3)) {
                                    selectedDay = dayData
                                }
                            }
                        }
                    )
                }
            }
            
            // Selected day detail
            if let day = selectedDay {
                SelectedDayDetail(day: day, onClose: {
                    withAnimation {
                        selectedDay = nil
                    }
                })
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }
}

// MARK: - Calendar Work Energy Ring Cell

struct CalendarWorkEnergyRingCell: View {
    let calendarDay: CalendarDay
    let isSelected: Bool
    let onTap: () -> Void
    
    // Calculate Work Energy for this day (same as DaySummaryCard)
    private var workEnergyPercentage: Int {
        guard let day = calendarDay.dayData, !day.energyData.isEmpty else { return 0 }
        var scores: [Double] = Array(repeating: 0.0, count: 24)
        for point in day.energyData where point.hour >= 0 && point.hour < 24 {
            scores[point.hour] = (point.energy / 100.0) * 6.0
        }
        
        let metrics = EnergyAnalyticsManager.shared.calculateDailyMetrics(
            from: scores,
            date: day.date
        )
        return metrics?.workEnergyPercentage ?? 0
    }
    
    var body: some View {
        let workEnergyValue = workEnergyPercentage
        let isFromOtherMonth = calendarDay.isFromPreviousMonth || calendarDay.isFromNextMonth
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text("\(calendarDay.dayNumber)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(
                        isSelected ? .white :
                        (isFromOtherMonth ? .gray.opacity(0.4) :
                         (calendarDay.dayData != nil ? .primary : .gray.opacity(0.3)))
                    )
                
                if isFromOtherMonth {
                    // Days from previous/next month - show empty circle in grayed style
                    Circle()
                        .fill(Color.gray.opacity(0.05))
                        .frame(width: 30, height: 30)
                } else if let day = calendarDay.dayData, !day.energyData.isEmpty {
                    // Has data - show work energy ring (matches weekly view behavior)
                    // Show ring even if work energy is 0% for historical dates
                    ZStack {
                        // Background ring (smaller)
                        Circle()
                            .stroke(
                                (isSelected ? Color.white.opacity(0.3) : (calendarDay.isToday ? Color.white.opacity(0.3) : Color.gray.opacity(0.2))),
                                lineWidth: 3
                            )
                            .frame(width: 30, height: 30)
                        
                        // Progress ring (smaller)
                        Circle()
                            .trim(from: 0, to: CGFloat(workEnergyPercentage) / 100.0)
                            .stroke(
                                isSelected ? Color.white : (calendarDay.isToday ? Color.white : Color(red: 0.06, green: 0.73, blue: 0.51)),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .frame(width: 30, height: 30)
                            .rotationEffect(.degrees(-90))
                        
                        // Percentage text
                        Text("\(workEnergyPercentage)%")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(isSelected ? .white : (calendarDay.isToday ? .white : .primary))
                    }
                } else if calendarDay.dayNumber > 0 {
                    // ✅ FIX: Future day, date before onboarding, or no work energy data - show blank
                    // This includes today when all work hours are in the future (workEnergyPercentage == 0)
                    Circle()
                        .fill(Color.gray.opacity(0.1))
                        .frame(width: 30, height: 30)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51) :
                        (isFromOtherMonth ? Color.gray.opacity(0.05) :
                         (calendarDay.isToday ? Color(red: 0.06, green: 0.73, blue: 0.51) :
                          (calendarDay.dayData != nil ? Color.white : Color.gray.opacity(0.1))))
                    )
                    .shadow(color: isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.3) : Color.clear, radius: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        calendarDay.isToday ? Color(red: 0.06, green: 0.73, blue: 0.51) : Color.clear,
                        lineWidth: 2
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isFromOtherMonth || calendarDay.dayData == nil || calendarDay.dayData?.energyData.isEmpty ?? true)
    }
}

// MARK: - Selected Day Detail

struct SelectedDayDetail: View {
    let day: DayData
    let onClose: () -> Void
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(day.emoji)
                    .font(.system(size: 24))
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(day.day)
                        .font(.system(size: 16, weight: .semibold))
                    
                    Text(formatDate(day.date))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(Int(day.avgEnergy))%")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(day.energyLevel.color)
                    
                    Text("Energy")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.secondary)
                }
            }
            
            Divider()
            
            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Text("💧")
                    Text("\(day.waterCount)")
                        .font(.system(size: 14, weight: .semibold))
                }
                
                HStack(spacing: 4) {
                    Text("🍽️")
                    Text("\(day.mealCount)")
                        .font(.system(size: 14, weight: .semibold))
                }
                
                HStack(spacing: 4) {
                    Text("💪")
                    Text("\(day.workoutCount)")
                        .font(.system(size: 14, weight: .semibold))
                }
                
                Spacer()
            }
        }
        .padding(16)
        .background(Color.purple.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.purple.opacity(0.3), lineWidth: 1)
        )
        .padding(.top, 8)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - Monthly Curve Canvas

struct MonthlyCurveCanvas: View {
    let monthData: MonthData
    
    var body: some View {
        Canvas { context, size in
            let padding = EdgeInsets(top: 15, leading: 50, bottom: 30, trailing: 30)
            let chartWidth = size.width - padding.leading - padding.trailing
            let chartHeight = size.height - padding.top - padding.bottom
            
            // Get all days of the month (not just days with data)
            let allDays = monthData.calendarDays.filter { $0.dayNumber > 0 }
            guard !allDays.isEmpty else { return }
            
            // Create a map of day number to energy for days with data
            let energyByDay = Dictionary(uniqueKeysWithValues: allDays.compactMap { day -> (Int, Double)? in
                guard let dayData = day.dayData, !dayData.energyData.isEmpty else { return nil }
                return (day.dayNumber, dayData.avgEnergy)
            })
            
            // Draw grid for all days of month
            drawGrid(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight, allDays: allDays)
            
            // Draw curve only for days with data
            drawCurve(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight, allDays: allDays, energyByDay: energyByDay)
            
            // Draw date labels for all days
            drawDateLabels(context: context, size: size, padding: padding, chartWidth: chartWidth, allDays: allDays)
        }
        .frame(height: 180)
    }
    
    private func drawGrid(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat, allDays: [CalendarDay]) {
        var gridPath = Path()
        
        // Horizontal grid lines
        for i in 0...4 {
            let y = padding.top + (chartHeight / 4) * CGFloat(i)
            gridPath.move(to: CGPoint(x: padding.leading, y: y))
            gridPath.addLine(to: CGPoint(x: padding.leading + chartWidth, y: y))
        }
        
        // Vertical grid lines for each day of the month
        let dayCount = allDays.count
        if dayCount > 1 {
            for (index, _) in allDays.enumerated() {
                let x = padding.leading + (chartWidth * CGFloat(index)) / CGFloat(dayCount - 1)
                gridPath.move(to: CGPoint(x: x, y: padding.top))
                gridPath.addLine(to: CGPoint(x: x, y: padding.top + chartHeight))
            }
        }
        
        context.stroke(gridPath, with: .color(Color(red: 0.9, green: 0.91, blue: 0.92)), lineWidth: 1)
        
        // Draw y-axis labels
        let energyLevels = [100, 75, 50, 25, 0]
        for (index, level) in energyLevels.enumerated() {
            let y = padding.top + (chartHeight / 4) * CGFloat(index)
            
            var labelContext = context
            labelContext.translateBy(x: padding.leading - 8, y: y)
            
            let text = Text("\(level)%")
                .font(.system(size: 10))
                .foregroundColor(Color(red: 0.61, green: 0.64, blue: 0.69))
            
            labelContext.draw(text, at: .zero, anchor: .trailing)
        }
    }
    
    private func drawCurve(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat, allDays: [CalendarDay], energyByDay: [Int: Double]) {
        var curvePath = Path()
        
        let dayCount = allDays.count
        guard dayCount > 0 else { return }
        
        // Collect all data points (only days with data)
        var dataPoints: [(index: Int, point: CGPoint)] = []
        
        for (index, calendarDay) in allDays.enumerated() {
            if let energy = energyByDay[calendarDay.dayNumber] {
                let x = padding.leading + (chartWidth * CGFloat(index)) / CGFloat(max(dayCount - 1, 1))
                let y = padding.top + chartHeight - (chartHeight * CGFloat(energy)) / 100
                let point = CGPoint(x: x, y: y)
                dataPoints.append((index: index, point: point))
            }
        }
        
        // Only draw lines between consecutive data points (no horizontal continuation for missing data)
        guard dataPoints.count > 1 else {
            // If only one data point, just draw a circle
            if let firstPoint = dataPoints.first {
                let circlePath = Path(ellipseIn: CGRect(x: firstPoint.point.x - 4, y: firstPoint.point.y - 4, width: 8, height: 8))
                context.fill(circlePath, with: .color(Color(red: 0.06, green: 0.73, blue: 0.51)))
            }
            return
        }
        
        // Draw lines only between consecutive data points
        for i in 0..<(dataPoints.count - 1) {
            let currentPoint = dataPoints[i].point
            let nextPoint = dataPoints[i + 1].point
            
            if i == 0 {
                curvePath.move(to: currentPoint)
            }
            curvePath.addLine(to: nextPoint)
        }
        
        // Draw the line
        if !curvePath.isEmpty {
            context.stroke(curvePath, with: .color(Color(red: 0.06, green: 0.73, blue: 0.51)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        
        // Draw circles for each data point
        for dataPoint in dataPoints {
            let circlePath = Path(ellipseIn: CGRect(x: dataPoint.point.x - 4, y: dataPoint.point.y - 4, width: 8, height: 8))
            context.fill(circlePath, with: .color(Color(red: 0.06, green: 0.73, blue: 0.51)))
        }
    }
    
    private func drawDateLabels(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, allDays: [CalendarDay]) {
        let dayCount = allDays.count
        guard dayCount > 1 else { return }
        
        // Show labels for every 5th day or at start/end
        var labelIndices: [Int] = [0]
        labelIndices.append(contentsOf: stride(from: 4, to: dayCount, by: 5).map { $0 })
        if dayCount > 1 && !labelIndices.contains(dayCount - 1) {
            labelIndices.append(dayCount - 1)
        }
        
        for index in labelIndices where index < dayCount {
            let x = padding.leading + (chartWidth * CGFloat(index)) / CGFloat(dayCount - 1)
            
            var labelContext = context
            labelContext.translateBy(x: x, y: size.height - 10)
            
            let text = Text("\(allDays[index].dayNumber)")
                .font(.system(size: 11))
                .foregroundColor(Color(red: 0.61, green: 0.64, blue: 0.69))
            
            labelContext.draw(text, at: .zero, anchor: .center)
        }
    }
}

// MARK: - Monthly Insight Card

struct MonthlyInsightCard: View {
    let emoji: String
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(emoji)
                .font(.system(size: 28))
            
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white)
        .cornerRadius(16)
    }
}


// MARK: - Preview

struct SoloMonthlyView_Previews: PreviewProvider {
    static var previews: some View {
        SoloMonthlyView(viewModel: SoloModeViewModel())
    }
}

