import SwiftUI

// MARK: - Week Continuous Curve Canvas
/// Draws a 168-hour continuous energy curve for the entire week
struct WeekContinuousCurveCanvas: View {
    let weekData: WeekData
    
    var body: some View {
        Canvas { context, size in
            let padding = EdgeInsets(top: 20, leading: 40, bottom: 30, trailing: 20) // Reduced leading and trailing to make graph wider
            let chartWidth = size.width - padding.leading - padding.trailing
            let chartHeight = size.height - padding.top - padding.bottom
            
        // Draw grid
        drawGrid(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
        
        // Draw day separators
        drawDaySeparators(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
        
        // Draw continuous curve
        drawContinuousCurve(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
        
        // REMOVED: Draw day labels - dates are shown in cards below instead
        // drawDayLabels(context: context, size: size, padding: padding, chartWidth: chartWidth)
        }
        .frame(height: 100)
    }
    
    // MARK: - Drawing Methods
    
    private func drawGrid(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        var gridPath = Path()
        
        // Horizontal grid lines (energy levels)
        for i in 0...4 {
            let y = padding.top + (chartHeight / 4) * CGFloat(i)
            gridPath.move(to: CGPoint(x: padding.leading, y: y))
            gridPath.addLine(to: CGPoint(x: padding.leading + chartWidth, y: y))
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
    
    private func drawDaySeparators(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        var separatorPath = Path()
        
        // Draw vertical lines for each day (7 days = 6 separators)
        for dayIndex in 1..<7 {
            let x = padding.leading + (chartWidth / 7) * CGFloat(dayIndex)
            separatorPath.move(to: CGPoint(x: x, y: padding.top))
            separatorPath.addLine(to: CGPoint(x: x, y: padding.top + chartHeight))
        }
        
        context.stroke(separatorPath, with: .color(Color(red: 0.85, green: 0.87, blue: 0.89)), lineWidth: 1)
    }
    
    private func drawContinuousCurve(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        guard !weekData.days.isEmpty else { return }
        
        var curvePath = Path()
        var gradientPath = Path()
        
        // Collect all energy points across the week (168 hours)
        var allPoints: [(x: CGFloat, y: CGFloat)] = []
        
        for (dayIndex, day) in weekData.days.enumerated() {
            let dayStartX = padding.leading + (chartWidth / 7) * CGFloat(dayIndex)
            let dayWidth = chartWidth / 7
            
            for (hourIndex, energyPoint) in day.energyData.enumerated() {
                let hourInWeek = (dayIndex * 24) + hourIndex
                let x = dayStartX + (dayWidth / 24) * CGFloat(hourIndex)
                let y = padding.top + chartHeight - (chartHeight * CGFloat(energyPoint.energy)) / 100
                
                allPoints.append((x: x, y: y))
            }
        }
        
        guard !allPoints.isEmpty else { return }
        
        // Draw the curve
        for (index, point) in allPoints.enumerated() {
            if index == 0 {
                curvePath.move(to: CGPoint(x: point.x, y: point.y))
                gradientPath.move(to: CGPoint(x: point.x, y: padding.top + chartHeight))
                gradientPath.addLine(to: CGPoint(x: point.x, y: point.y))
            } else {
                curvePath.addLine(to: CGPoint(x: point.x, y: point.y))
                gradientPath.addLine(to: CGPoint(x: point.x, y: point.y))
            }
        }
        
        // Close gradient path
        if let lastPoint = allPoints.last {
            gradientPath.addLine(to: CGPoint(x: lastPoint.x, y: padding.top + chartHeight))
            gradientPath.closeSubpath()
        }
        
        // Draw gradient fill (using solid color with opacity for compatibility)
        context.fill(gradientPath, with: .color(Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.2)))
        
        // Draw curve line
        context.stroke(
            curvePath,
            with: .color(Color(red: 0.06, green: 0.73, blue: 0.51)),
            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
        )
    }
    
    private func drawDayLabels(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat) {
        for (dayIndex, day) in weekData.days.enumerated() {
            let dayCenterX = padding.leading + (chartWidth / 7) * (CGFloat(dayIndex) + 0.5)
            
            var labelContext = context
            labelContext.translateBy(x: dayCenterX, y: size.height - 15)
            
            let text = Text(day.day)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(Color(red: 0.61, green: 0.64, blue: 0.69))
            
            labelContext.draw(text, at: .zero, anchor: .center)
        }
    }
}

// MARK: - Preview
struct WeekContinuousCurveCanvas_Previews: PreviewProvider {
    static var previews: some View {
        WeekContinuousCurveCanvas(weekData: WeekData.mockData())
            .padding()
            .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}

