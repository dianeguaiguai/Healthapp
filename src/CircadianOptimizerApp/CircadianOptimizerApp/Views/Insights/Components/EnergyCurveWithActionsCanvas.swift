import SwiftUI

// MARK: - Energy Curve with Actions Canvas
/// Draws a daily 24-hour energy curve with health action markers
/// Matches EnergyEvolutionChart styling exactly
struct EnergyCurveWithActionsCanvas: View {
    let energyData: [EnergyPoint]
    let actions: [HealthAction]
    let color: Color // Keep for compatibility but use blue for line
    var memberTimeZone: TimeZone? = nil // Optional: the member's timezone for correct predicted/actual split
    
    // The calendar to use for time calculations — member's timezone if available
    private var effectiveCalendar: Calendar {
        var cal = Calendar.current
        if let tz = memberTimeZone {
            cal.timeZone = tz
        }
        return cal
    }
    
    // Determine which hours are predicted (for today only)
    // Uses the member's timezone to correctly determine their "current hour"
    private var predictedStartHour: Int? {
        guard let firstPoint = energyData.first,
              let timestamp = firstPoint.timestamp else { return nil }
        let cal = effectiveCalendar
        let isToday = cal.isDate(timestamp, inSameDayAs: Date())
        guard isToday else { return nil }
        let currentHour = cal.component(.hour, from: Date())
        return currentHour + 1 // Hours after current are predicted
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Timeline bar with energy line and activity icons (matching EnergyEvolutionChart)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background (matching EnergyEvolutionChart)
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.15))
                        .frame(height: 64)
                    
                    // Background fill area (matching EnergyEvolutionChart)
                    if !energyData.isEmpty {
                        backgroundFillArea(width: geometry.size.width, height: 64)
                    }
                    
                    // Energy score line (matching EnergyEvolutionChart)
                    if !energyData.isEmpty {
                        energyLine(width: geometry.size.width, height: 64)
                    }
                    
                    // Activity icons overlaid on energy line (matching EnergyEvolutionChart)
                    activityIcons(width: geometry.size.width, height: 64)

                    // Current time indicator — only shown for today's chart
                    if predictedStartHour != nil {
                        currentTimeIndicator(width: geometry.size.width)
                    }
                }
            }
            .frame(height: 64) // Matching EnergyEvolutionChart height
            
            // Hour labels positioned OUTSIDE the bar, below it (matching EnergyEvolutionChart)
            hourLabels
        }
    }
    
    // MARK: - Background Fill Area
    
    private func backgroundFillArea(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Draw fill for each hour segment
            ForEach(0..<24, id: \.self) { hour in
                backgroundFillForHour(hour: hour, width: width, height: height)
            }
        }
    }
    
    @ViewBuilder
    private func backgroundFillForHour(hour: Int, width: CGFloat, height: CGFloat) -> some View {
        // ✅ FIX: Find point by hour value, not array index (handles sparse data)
        if let point = energyData.first(where: { $0.hour == hour }) {
            let nextHour = hour + 1
            let nextPoint = energyData.first(where: { $0.hour == nextHour }) ?? point
            
            // ✅ FIX: Use actual hour values for x-positioning
            let x1 = width * CGFloat(hour) / 24.0
            let x2 = width * CGFloat(nextHour) / 24.0
            
            // Calculate y positions using percentage (0-100%)
            let normalizedPercentage1 = CGFloat(point.energy) / 100.0
            let normalizedPercentage2 = CGFloat(nextPoint.energy) / 100.0
            let y1 = height - (height * normalizedPercentage1)
            let y2 = height - (height * normalizedPercentage2)
            
            // Determine if this hour is predicted
            let isPredicted = predictedStartHour != nil && hour >= predictedStartHour!
            
            // Use gray fill for predicted hours, blue for historical/current (matching EnergyEvolutionChart)
            let fillColor = isPredicted ? Color.gray.opacity(0.1) : Color.blue.opacity(0.2)
            
            // Draw filled area under the line
            Path { path in
                path.move(to: CGPoint(x: x1, y: height))
                path.addLine(to: CGPoint(x: x1, y: y1))
                path.addLine(to: CGPoint(x: x2, y: y2))
                path.addLine(to: CGPoint(x: x2, y: height))
                path.closeSubpath()
            }
            .fill(fillColor)
        } else {
            EmptyView()
        }
    }
    
    // MARK: - Energy Line (Matching EnergyEvolutionChart)
    
    private func energyLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Draw historical/current line (solid blue)
            Path { path in
                guard energyData.count >= 2 else { return }
                
                // ✅ FIX: Sort by hour to ensure correct order for sparse data
                let sortedPoints = energyData.sorted { $0.hour < $1.hour }
                
                // Find where predicted data starts
                guard let predictedStart = predictedStartHour else {
                    // No predicted data - draw full line as solid
                    // ✅ FIX: Use point.hour instead of array index
                    let points = sortedPoints.map { point in
                        let x = width * CGFloat(point.hour) / 24.0
                        let normalizedPercentage = CGFloat(point.energy) / 100.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }
                    if points.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: points, segments: 20)
                    }
                    return
                }
                
                // Draw solid line up to first predicted hour
                if predictedStart > 0 {
                    // ✅ FIX: Filter and use point.hour instead of array index
                    let solidPoints = sortedPoints.filter { $0.hour < predictedStart }.map { point in
                        let x = width * CGFloat(point.hour) / 24.0
                        let normalizedPercentage = CGFloat(point.energy) / 100.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }
                    if solidPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: solidPoints, segments: 20)
                    }
                }
            }
            .stroke(Color.blue, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            
            // Draw predicted line (dotted gray)
            if let predictedStart = predictedStartHour {
                Path { path in
                    guard energyData.count >= 2 else { return }
                    
                    // ✅ FIX: Sort and filter by hour value, use point.hour for x-positioning
                    let sortedPoints = energyData.sorted { $0.hour < $1.hour }
                    let predictedPoints = sortedPoints.filter { $0.hour >= predictedStart }.map { point in
                        let x = width * CGFloat(point.hour) / 24.0
                        let normalizedPercentage = CGFloat(point.energy) / 100.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }
                    
                    if predictedPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: predictedPoints, segments: 20)
                    }
                }
                .stroke(Color.gray, style: StrokeStyle(
                    lineWidth: 2.5,
                    lineCap: .round,
                    lineJoin: .round,
                    dash: [5, 5]  // Dotted line pattern
                ))
            }
        }
    }
    
    // MARK: - Activity Icons (Matching EnergyEvolutionChart)
    
    private func activityIcons(width: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geometry in
            ForEach(actions.filter { $0.type != .recovery }, id: \.id) { action in
                // ✅ FIX: Use action.time directly (it's already in hours with 0.5 offset)
                // Don't convert to Int, as this causes misalignment for historical dates
                let xPosition = geometry.size.width * action.time / 24.0
                
                // Get energy at this hour to position icon on the line
                // Use the hour component of action.time for energy lookup
                let hour = Int(action.time)
                let energyPoint = energyData.first(where: { $0.hour == hour }) ?? energyData.first ?? EnergyPoint(hour: 0, energy: 50)
                let normalizedPercentage = CGFloat(energyPoint.energy) / 100.0
                let yPosition = height - (height * normalizedPercentage)
                
                // Future focus actions (scheduled, not yet logged) — dashed outline, no fill
                if action.type == .focus && action.timestamp > Date() {
                    ZStack {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.red.opacity(0.8),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                            .frame(width: 22, height: 22)
                        Text(action.icon)
                            .font(.system(size: 10))
                    }
                    .position(x: xPosition, y: yPosition)
                } else {
                    // Draw icon directly (no circle background, matching EnergyEvolutionChart)
                    Text(action.icon)
                        .font(.system(size: 16))
                        .position(x: xPosition, y: yPosition)
                }
            }
        }
    }
    
    // MARK: - Current Time Indicator (Matching EnergyEvolutionChart)

    private func currentTimeIndicator(width: CGFloat) -> some View {
        let calendar = effectiveCalendar
        let hour = calendar.component(.hour, from: Date())
        let minute = calendar.component(.minute, from: Date())
        let hourFraction = Double(hour) + Double(minute) / 60.0

        return VStack(spacing: 0) {
            Circle()
                .fill(Color.white)
                .frame(width: 10, height: 10)
                .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)
                .overlay(Circle().stroke(Color.blue, lineWidth: 2))
                .offset(y: -3)
            Rectangle()
                .fill(Color.white)
                .frame(width: 3, height: 64)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 0)
        }
        .offset(x: width * CGFloat(hourFraction) / 24 - 1.5, y: 0)
    }

    // MARK: - Hour Labels (Matching EnergyEvolutionChart)
    
    private var hourLabels: some View {
        GeometryReader { geometry in
            // Show key hour labels: 12a, 6a, 12p, 6p - positioned below the bar
            let labelHours = [0, 6, 12, 18]
            ForEach(labelHours, id: \.self) { hour in
                Text(formatHourLabel(hour))
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .offset(x: geometry.size.width * CGFloat(hour) / 24 - 8, y: 0)
            }
        }
        .frame(height: 16)
    }
    
    /// Format hour label to match EnergyEvolutionChart format (12a, 6a, 12p, 6p)
    private func formatHourLabel(_ hour: Int) -> String {
        let period = hour >= 12 ? "p" : "a"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
    
    // MARK: - Catmull-Rom Spline Interpolation (Matching EnergyEvolutionChart)
    
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int) {
        guard points.count >= 2 else { return }
        
        // Start at first point
        path.move(to: points[0])
        
        // For each segment between points, create smooth curve
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            // Create smooth curve between p1 and p2
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                let point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    /// Catmull-Rom spline interpolation formula (matching EnergyEvolutionChart)
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        // Catmull-Rom basis matrix coefficients
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        // Interpolated point
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Preview
struct EnergyCurveWithActionsCanvas_Previews: PreviewProvider {
    static var previews: some View {
        let mockEnergyData = (0..<24).map { hour in
            EnergyPoint(hour: hour, energy: 50.0 + sin(Double(hour) * .pi / 12) * 20, timestamp: Date())
        }
        let mockActions = [
            HealthAction(type: .water, time: 8.0),
            HealthAction(type: .meals, time: 9.0),
            HealthAction(type: .exercise, time: 10.0)
        ]
        
        EnergyCurveWithActionsCanvas(
            energyData: mockEnergyData,
            actions: mockActions,
            color: .blue
        )
        .padding()
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}
