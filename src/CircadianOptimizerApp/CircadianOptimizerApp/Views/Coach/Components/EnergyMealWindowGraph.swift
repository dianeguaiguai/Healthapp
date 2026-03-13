import SwiftUI
import Foundation

// MARK: - Energy Meal Window Graph
/// Displays energy waveform over 24 hours with meal window overlays
struct EnergyMealWindowGraph: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared
    let energyDisplayMode: Bool
    
    var body: some View {
        // Only show if IF is active or if we have energy data
        if fastingManager.isActive || hasEnergyData {
            GlassContainer(depth: .deep, cornerRadius: 20) {
                VStack(alignment: .leading, spacing: 20) {
                    // Header
                    HStack {
                        Image(systemName: "waveform.path.ecg")
                            .foregroundColor(.purple)
                            .font(.title2)
                        
                        Text("Energy & Meal Windows")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Spacer()
                    }
                    
                    if fastingManager.isActive {
                        // 24-hour timeline with meal windows
                        energyTimelineWithMealWindows
                    } else {
                        // Just energy timeline
                        energyTimelineOnly
                    }
                    
                    // Legend
                    legendView
                }
                .padding(20)
            }
        }
    }
    
    // MARK: - Energy Timeline with Meal Windows
    private var energyTimelineWithMealWindows: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background: Meal window zones
                ForEach(fastingManager.getMealWindowsForDay()) { window in
                    if window.isEatingWindow {
                        Rectangle()
                            .fill(Color.orange.opacity(0.15))
                            .frame(
                                width: windowWidth(for: window, in: geometry),
                                height: geometry.size.height
                            )
                            .offset(x: windowOffset(for: window, in: geometry))
                    }
                }
                
                // Meal time markers (dots on energy curve)
                let plotWidth = geometry.size.width - 40
                let plotHeight = geometry.size.height - 40
                let padding: CGFloat = 20
                
                ForEach(fastingManager.getMealsForToday()) { meal in
                    let mealX = getMealXPosition(for: meal, in: geometry, plotWidth: plotWidth, padding: padding)
                    // Get energy level at meal time to position dot on curve
                    let mealHour = Calendar.current.component(.hour, from: meal.timestamp)
                    let energyScore = energyScoringEngine.getUserEnergyScore(for: mealHour)
                    let mealY = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energyScore)) / 120.0) * plotHeight
                    
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 8, height: 8)
                        .position(x: mealX, y: mealY)
                }
                
                // Optimal meal timing hints (subtle dashed lines)
                ForEach(getOptimalMealTimes(), id: \.self) { optimalTime in
                    let optimalX = getOptimalMealXPosition(for: optimalTime, in: geometry, plotWidth: plotWidth, padding: padding)
                    
                    // Check if user hasn't logged a meal at this time (within 30 min)
                    let hasMealNearby = fastingManager.getMealsForToday().contains { meal in
                        abs(meal.timestamp.timeIntervalSince(optimalTime)) < 30 * 60 // 30 minutes
                    }
                    
                    if !hasMealNearby {
                        Path { path in
                            path.move(to: CGPoint(x: optimalX, y: padding))
                            path.addLine(to: CGPoint(x: optimalX, y: padding + plotHeight))
                        }
                        .stroke(Color.green.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }
                }
                
                // Energy waveform - smooth curve using Catmull-Rom spline
                Path { path in
                    let dataPoints = getEnergyDataPoints()
                    guard !dataPoints.isEmpty else { return }
                    
                    let plotWidth = geometry.size.width - 40
                    let plotHeight = geometry.size.height - 40
                    let padding: CGFloat = 20
                    
                    // Convert data points to CGPoints
                    var points: [CGPoint] = []
                    for (index, point) in dataPoints.enumerated() {
                        let x = padding + (CGFloat(index) / CGFloat(dataPoints.count - 1)) * plotWidth
                        let y = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(point.energyScore)) / 120.0) * plotHeight
                        points.append(CGPoint(x: x, y: y))
                    }
                    
                    guard !points.isEmpty else { return }
                    
                    // Create smooth interpolated path
                    let smoothPoints = createSmoothPath(points: points, segments: 8)
                    
                    // Draw through all smooth points
                    if let firstPoint = smoothPoints.first {
                        path.move(to: firstPoint)
                        for i in 1..<smoothPoints.count {
                            path.addLine(to: smoothPoints[i])
                        }
                    }
                }
                .stroke(Color.blue, lineWidth: 3)
                .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                
                // Area under curve - smooth curve using Catmull-Rom spline
                Path { path in
                    let dataPoints = getEnergyDataPoints()
                    guard !dataPoints.isEmpty else { return }
                    
                    let plotWidth = geometry.size.width - 40
                    let plotHeight = geometry.size.height - 40
                    let padding: CGFloat = 20
                    
                    // Convert data points to CGPoints
                    var points: [CGPoint] = []
                    for (index, point) in dataPoints.enumerated() {
                        let x = padding + (CGFloat(index) / CGFloat(dataPoints.count - 1)) * plotWidth
                        let y = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(point.energyScore)) / 120.0) * plotHeight
                        points.append(CGPoint(x: x, y: y))
                    }
                    
                    guard !points.isEmpty else { return }
                    
                    // Create smooth interpolated path
                    let smoothPoints = createSmoothPath(points: points, segments: 8)
                    
                    // Start at bottom left
                    path.move(to: CGPoint(x: padding, y: padding + plotHeight))
                    
                    // Draw smooth energy curve
                    if let firstPoint = smoothPoints.first {
                        path.addLine(to: firstPoint)
                        for i in 1..<smoothPoints.count {
                            path.addLine(to: smoothPoints[i])
                        }
                    }
                    
                    // Close at bottom right
                    let lastX = padding + plotWidth
                    path.addLine(to: CGPoint(x: lastX, y: padding + plotHeight))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.3), Color.blue.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                
                // Hour labels
                ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                    let x = 20 + (CGFloat(hour) / 23.0) * (geometry.size.width - 40)
                    Text("\(hour):00")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .position(x: x, y: geometry.size.height - 5)
                }
            }
        }
        .frame(height: 250)
    }
    
    // MARK: - Energy Timeline Only
    private var energyTimelineOnly: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Meal time markers (dots on energy curve)
                let plotWidth = geometry.size.width - 40
                let plotHeight = geometry.size.height - 40
                let padding: CGFloat = 20
                
                ForEach(fastingManager.getMealsForToday()) { meal in
                    let mealX = getMealXPosition(for: meal, in: geometry, plotWidth: plotWidth, padding: padding)
                    // Get energy level at meal time to position dot on curve
                    let mealHour = Calendar.current.component(.hour, from: meal.timestamp)
                    let energyScore = energyScoringEngine.getUserEnergyScore(for: mealHour)
                    let mealY = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energyScore)) / 120.0) * plotHeight
                    
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 8, height: 8)
                        .position(x: mealX, y: mealY)
                }
                
                // Optimal meal timing hints (only if no IF - use standard meal timing)
                if !fastingManager.isActive {
                    ForEach(getOptimalMealTimes(), id: \.self) { optimalTime in
                        let optimalX = getOptimalMealXPosition(for: optimalTime, in: geometry, plotWidth: plotWidth, padding: padding)
                        
                        // Check if user hasn't logged a meal at this time (within 30 min)
                        let hasMealNearby = fastingManager.getMealsForToday().contains { meal in
                            abs(meal.timestamp.timeIntervalSince(optimalTime)) < 30 * 60 // 30 minutes
                        }
                        
                        if !hasMealNearby {
                            Path { path in
                                path.move(to: CGPoint(x: optimalX, y: padding))
                                path.addLine(to: CGPoint(x: optimalX, y: padding + plotHeight))
                            }
                            .stroke(Color.green.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        }
                    }
                }
                
                // Energy waveform - smooth curve using Catmull-Rom spline
                Path { path in
                    let dataPoints = getEnergyDataPoints()
                    guard !dataPoints.isEmpty else { return }
                    
                    let plotWidth = geometry.size.width - 40
                    let plotHeight = geometry.size.height - 40
                    let padding: CGFloat = 20
                    
                    // Convert data points to CGPoints
                    var points: [CGPoint] = []
                    for (index, point) in dataPoints.enumerated() {
                        let x = padding + (CGFloat(index) / CGFloat(dataPoints.count - 1)) * plotWidth
                        let y = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(point.energyScore)) / 120.0) * plotHeight
                        points.append(CGPoint(x: x, y: y))
                    }
                    
                    guard !points.isEmpty else { return }
                    
                    // Create smooth interpolated path
                    let smoothPoints = createSmoothPath(points: points, segments: 8)
                    
                    // Draw through all smooth points
                    if let firstPoint = smoothPoints.first {
                        path.move(to: firstPoint)
                        for i in 1..<smoothPoints.count {
                            path.addLine(to: smoothPoints[i])
                        }
                    }
                }
                .stroke(Color.blue, lineWidth: 3)
                .shadow(color: .blue.opacity(0.3), radius: 4, x: 0, y: 2)
                
                // Area under curve - smooth curve using Catmull-Rom spline
                Path { path in
                    let dataPoints = getEnergyDataPoints()
                    guard !dataPoints.isEmpty else { return }
                    
                    let plotWidth = geometry.size.width - 40
                    let plotHeight = geometry.size.height - 40
                    let padding: CGFloat = 20
                    
                    // Convert data points to CGPoints
                    var points: [CGPoint] = []
                    for (index, point) in dataPoints.enumerated() {
                        let x = padding + (CGFloat(index) / CGFloat(dataPoints.count - 1)) * plotWidth
                        let y = padding + plotHeight - (CGFloat(EnergyScoringEngine.convertEnergyScoreToChartPercentage(point.energyScore)) / 120.0) * plotHeight
                        points.append(CGPoint(x: x, y: y))
                    }
                    
                    guard !points.isEmpty else { return }
                    
                    // Create smooth interpolated path
                    let smoothPoints = createSmoothPath(points: points, segments: 8)
                    
                    // Start at bottom left
                    path.move(to: CGPoint(x: padding, y: padding + plotHeight))
                    
                    // Draw smooth energy curve
                    if let firstPoint = smoothPoints.first {
                        path.addLine(to: firstPoint)
                        for i in 1..<smoothPoints.count {
                            path.addLine(to: smoothPoints[i])
                        }
                    }
                    
                    // Close at bottom right
                    let lastX = padding + plotWidth
                    path.addLine(to: CGPoint(x: lastX, y: padding + plotHeight))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.3), Color.blue.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                
                // Hour labels
                ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                    let x = 20 + (CGFloat(hour) / 23.0) * (geometry.size.width - 40)
                    Text("\(hour):00")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .position(x: x, y: geometry.size.height - 5)
                }
            }
        }
        .frame(height: 250)
    }
    
    // MARK: - Legend
    private var legendView: some View {
        VStack(alignment: .leading, spacing: 8) {
            // First row: Core elements
        HStack(spacing: 20) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 12, height: 12)
                Text("Energy Level")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if fastingManager.isActive {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(Color.orange.opacity(0.3))
                        .frame(width: 12, height: 12)
                    Text("Eating Window")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                }
            }
            
            // Second row: Meal-related indicators
            if !fastingManager.getMealsForToday().isEmpty || !getOptimalMealTimes().isEmpty {
                HStack(spacing: 20) {
                    // Meal markers (orange dots)
                    if !fastingManager.getMealsForToday().isEmpty {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 8, height: 8)
                            Text("Logged Meals")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Optimal meal timing hints (green dashed lines)
                    if !getOptimalMealTimes().isEmpty {
                        // Check if any optimal times don't have nearby meals
                        let hasVisibleHints = getOptimalMealTimes().contains { optimalTime in
                            !fastingManager.getMealsForToday().contains { meal in
                                abs(meal.timestamp.timeIntervalSince(optimalTime)) < 30 * 60
                            }
                        }
                        
                        if hasVisibleHints {
                            HStack(spacing: 6) {
                                Path { path in
                                    path.move(to: CGPoint(x: 0, y: 6))
                                    path.addLine(to: CGPoint(x: 12, y: 6))
                                }
                                .stroke(Color.green.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                .frame(width: 12, height: 12)
                                Text("Optimal Meal Time")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Helpers
    
    /// Creates smooth interpolated points using Catmull-Rom spline interpolation
    private func createSmoothPath(points: [CGPoint], segments: Int = 10) -> [CGPoint] {
        guard points.count >= 2 else { return points }
        
        var smoothPoints: [CGPoint] = []
        
        // Add first point
        smoothPoints.append(points[0])
        
        // Interpolate between each pair of points
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i < points.count - 2 ? points[i + 2] : points[i + 1]
            
            // Generate interpolated points between p1 and p2
            for j in 1..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                let point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                smoothPoints.append(point)
            }
        }
        
        // Add last point
        smoothPoints.append(points[points.count - 1])
        
        return smoothPoints
    }
    
    /// Catmull-Rom spline interpolation
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let x = 0.5 * (
            (2.0 * p1.x) +
            (-p0.x + p2.x) * t +
            (2.0 * p0.x - 5.0 * p1.x + 4.0 * p2.x - p3.x) * t2 +
            (-p0.x + 3.0 * p1.x - 3.0 * p2.x + p3.x) * t3
        )
        
        let y = 0.5 * (
            (2.0 * p1.y) +
            (-p0.y + p2.y) * t +
            (2.0 * p0.y - 5.0 * p1.y + 4.0 * p2.y - p3.y) * t2 +
            (-p0.y + 3.0 * p1.y - 3.0 * p2.y + p3.y) * t3
        )
        
        return CGPoint(x: x, y: y)
    }
    
    private func getEnergyDataPoints() -> [(hour: Int, energyScore: Double)] {
        var points: [(hour: Int, energyScore: Double)] = []
        for hour in 0..<24 {
            let score = energyScoringEngine.getUserEnergyScore(for: hour)
            points.append((hour: hour, energyScore: score))
        }
        return points
    }
    
    private func windowWidth(for window: FastingWindow, in geometry: GeometryProxy) -> CGFloat {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: Date())
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        
        let totalDayDuration = dayEnd.timeIntervalSince(dayStart)
        let windowDuration = window.endTime.timeIntervalSince(window.startTime)
        
        return (CGFloat(windowDuration / totalDayDuration)) * (geometry.size.width - 40)
    }
    
    private func windowOffset(for window: FastingWindow, in geometry: GeometryProxy) -> CGFloat {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: Date())
        
        let totalDayDuration = 24.0 * 3600.0 // 24 hours in seconds
        let timeFromDayStart = window.startTime.timeIntervalSince(dayStart)
        
        // Handle case where window starts before dayStart (previous day)
        let adjustedStart = timeFromDayStart < 0 ? timeFromDayStart + totalDayDuration : timeFromDayStart
        
        return 20 + (CGFloat(adjustedStart / totalDayDuration)) * (geometry.size.width - 40)
    }
    
    private var hasEnergyData: Bool {
        focusBlockManager.focusBlocks.count >= 5
    }
    
    // MARK: - Meal Analysis Helpers
    
    /// Get optimal meal times based on IF status
    private func getOptimalMealTimes() -> [Date] {
        if fastingManager.isActive,
           let eatingStart = fastingManager.eatingWindowStart,
           let eatingEnd = fastingManager.eatingWindowEnd {
            // IF Active: Show hints only within eating window
            let calendar = Calendar.current
            let windowDuration = eatingEnd.timeIntervalSince(eatingStart)
            
            var optimalTimes: [Date] = []
            
            // First meal hint: at eating window start
            optimalTimes.append(eatingStart)
            
            // Additional hints based on window duration
            if windowDuration >= 4 * 3600 { // 4+ hours
                let midPoint = eatingStart.addingTimeInterval(windowDuration / 2)
                optimalTimes.append(midPoint)
            }
            
            if windowDuration >= 6 * 3600 { // 6+ hours (16:8, 18:6)
                let thirdPoint = eatingStart.addingTimeInterval(windowDuration * 0.67)
                optimalTimes.append(thirdPoint)
            }
            
            return optimalTimes
        } else {
            // No IF: Use standard meal timing
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            let mealTimes = MealTimingManager.shared.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
            return [mealTimes.breakfastStart, mealTimes.lunchStart, mealTimes.dinnerStart]
        }
    }
    
    /// Get meal X position on chart
    private func getMealXPosition(for meal: MealLogEntry, in geometry: GeometryProxy, plotWidth: CGFloat, padding: CGFloat) -> CGFloat {
        let calendar = Calendar.current
        let mealHour = calendar.component(.hour, from: meal.timestamp)
        let mealMinute = calendar.component(.minute, from: meal.timestamp)
        let mealSecond = calendar.component(.second, from: meal.timestamp)
        
        // Convert to position on 24-hour timeline
        let totalMinutes = CGFloat(mealHour * 60 + mealMinute) + CGFloat(mealSecond) / 60.0
        let x = padding + (totalMinutes / (24.0 * 60.0)) * plotWidth
        return x
    }
    
    /// Get optimal meal X position on chart
    private func getOptimalMealXPosition(for date: Date, in geometry: GeometryProxy, plotWidth: CGFloat, padding: CGFloat) -> CGFloat {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        
        let totalMinutes = CGFloat(hour * 60 + minute)
        let x = padding + (totalMinutes / (24.0 * 60.0)) * plotWidth
        return x
    }
}

