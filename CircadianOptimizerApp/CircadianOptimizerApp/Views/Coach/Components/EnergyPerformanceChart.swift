import Foundation
import SwiftUI

struct EnergyPerformanceChart: View {
    let timeRange: PerformanceView.TimeRange
    let focusBlockManager: FocusBlockManager
    
    @State private var selectedHour: Int? = nil
    @State private var showTooltip = false
    @State private var tooltipPosition: CGPoint = .zero
    @State private var animationProgress: Double = 0.0
    
    // Professional color palette
    private let backgroundColor = Color(hex: "#F8FAFC")
    private let primaryTextColor = Color(hex: "#1F2937")
    private let secondaryTextColor = Color(hex: "#6B7280")
    private let gridLineColor = Color(hex: "#E5E7EB")
    
    // Energy gradient colors (blue to red)
    private let energyGradientColors = [
        Color(hex: "#3B82F6"), // Blue
        Color(hex: "#EF4444")  // Red
    ]
    
    private let performanceColor = Color(hex: "#8B5CF6") // Purple
    
    // TCM Energy zone colors with transparency
    private let tcmZoneColors = [
        Color.blue.opacity(0.15),      // Low Energy (0-25%) - Blue
        Color.green.opacity(0.15),     // Moderate (25-50%) - Green  
        Color.orange.opacity(0.15),    // High Energy (50-75%) - Orange
        Color.red.opacity(0.15)        // Peak Energy (75-100%) - Red
    ]
    
    private let energyZoneColors = [
        Color(hex: "#3b82f6").opacity(0.1),      // Low Energy (0-25%) - Blue
        Color(hex: "#10b981").opacity(0.1),      // Moderate (25-50%) - Green  
        Color(hex: "#f59e0b").opacity(0.1),      // High Energy (50-75%) - Orange
        Color(hex: "#ef4444").opacity(0.1)       // Peak Energy (75-100%) - Red
    ]
    
    private var chartData: [(hour: Int, energyLevel: String, energyScore: Double, performanceScore: Double)] {
        var data: [(hour: Int, energyLevel: String, energyScore: Double, performanceScore: Double)] = []
        let filteredBlocks = getFilteredFocusBlocks()
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyScore = SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel)
            
            // Calculate performance based on actual focus blocks at this hour
            let blocksAtHour = filteredBlocks.filter { 
                Calendar.current.component(.hour, from: $0.startTime) == hour 
            }
            
            let performanceScore: Double
            if blocksAtHour.isEmpty {
                // If no blocks at this hour, calculate theoretical performance
                let activityTypes = FocusBlockManager.FocusBlockType.allCases
                let totalScore = activityTypes.reduce(0.0) { total, activity in
                    let activityType = ActivityTypeMapper.activityType(for: activity)
                    let compatibility = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType) / 100
                    return total + (compatibility * 100)
                }
                performanceScore = totalScore / Double(activityTypes.count)
            } else {
                // Calculate actual performance from focus blocks
                let totalScore = blocksAtHour.reduce(0.0) { total, block in
                    let activityType = ActivityTypeMapper.activityType(for: block.type)
                    let requirement = ScheduleView.getActivityEnergyRequirementStatic(activityType)
                    let compatibility = max(0.0, 1.0 - abs(energyScore - requirement) / 5.0)
                    return total + (compatibility * 100)
                }
                performanceScore = totalScore / Double(blocksAtHour.count)
            }
            
            data.append((hour: hour, energyLevel: energyLevel, energyScore: energyScore, performanceScore: performanceScore))
        }
        
        return data
    }
    
    private func getFilteredFocusBlocks() -> [FocusBlockManager.FocusBlock] {
        let calendar = Calendar.current
        let now = Date()
        
        switch timeRange {
        case .day:
            let startOfDay = calendar.startOfDay(for: now)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfDay && block.startTime < endOfDay
            }
        case .week:
            let startOfWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
            let endOfWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: startOfWeek) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfWeek && block.startTime < endOfWeek
            }
        case .month:
            let startOfMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let endOfMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) ?? now
            return focusBlockManager.focusBlocks.filter { block in
                block.startTime >= startOfMonth && block.startTime < endOfMonth
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Enhanced Header with gradient background
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Energy Schedule")
                            .font(.system(size: 24, weight: .bold, design: .default))
                            .foregroundColor(.white)
                        
                        Text("Your personalized energy pattern for today")
                            .font(.system(size: 14, weight: .medium, design: .default))
                            .foregroundColor(.white.opacity(0.9))
                    }
                    
                    Spacer()
                    
                    // Energy status indicator
                    VStack(spacing: 3) {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 10, height: 10)
                        Text("Now")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                
                // Quick stats row
                HStack(spacing: 16) {
                    QuickStatView(
                        title: "Peak",
                        value: getPeakEnergyTime(),
                        color: .red
                    )
                    QuickStatView(
                        title: "Current",
                        value: "\(Int(getCurrentEnergyPercentage()))%",
                        color: getCurrentEnergyColor()
                    )
                    QuickStatView(
                        title: "Trend",
                        value: getEnergyTrend(),
                        color: getTrendColor()
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color(hex: "#667eea"),
                        Color(hex: "#764ba2")
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(20, corners: [.topLeft, .topRight])
            
            // Enhanced Chart Container with modern design
            VStack(spacing: 0) {
                GeometryReader { geometry in
                    let chartWidth = geometry.size.width
                    let chartHeight = geometry.size.height
                    let padding: CGFloat = 40
                    let plotWidth = chartWidth - (padding * 2)
                    let plotHeight = chartHeight - (padding * 2)
                    
                    ZStack {
                        // Modern background with subtle gradient
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color.white,
                                        Color(hex: "#f8fafc")
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        
                        // Background energy zones removed for cleaner look
                        
                        // Enhanced grid lines with better styling
                        ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                            let y = padding + (CGFloat(hour) / 23.0) * plotHeight
                            
                            Path { path in
                                path.move(to: CGPoint(x: padding, y: y))
                                path.addLine(to: CGPoint(x: chartWidth - padding, y: y))
                            }
                            .stroke(
                                Color(hex: "#e2e8f0"),
                                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                            )
                        }
                        
                        // Enhanced Energy Line with gradient and glow effect
                        Path { path in
                            let data = chartData
                            var points: [CGPoint] = []
                            
                            for (index, dataPoint) in data.enumerated() {
                                let energyPercentage = (dataPoint.energyScore / 5.0) * 100.0
                                let x = padding + (CGFloat(energyPercentage) / 100.0) * plotWidth
                                let y = padding + (CGFloat(index) / 23.0) * plotHeight
                                points.append(CGPoint(x: x, y: y))
                            }
                            
                            if !points.isEmpty {
                                path.move(to: points[0])
                                for i in 1..<points.count {
                                    let previousPoint = points[i-1]
                                    let currentPoint = points[i]
                                    let controlPoint1 = CGPoint(
                                        x: previousPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.3
                                    )
                                    let controlPoint2 = CGPoint(
                                        x: currentPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.7
                                    )
                                    path.addCurve(to: currentPoint, control1: controlPoint1, control2: controlPoint2)
                                }
                            }
                        }
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.blue,      // Low energy
                                    Color.yellow,    // Medium energy  
                                    Color.orange,    // High energy
                                    Color.red        // Peak energy
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                        .scaleEffect(x: animationProgress)
                        .animation(.easeInOut(duration: 1.5), value: animationProgress)
                        .shadow(color: Color.red.opacity(0.3), radius: 8, x: 0, y: 2)
                        
                        // Enhanced Performance Line with modern styling
                        Path { path in
                            let data = chartData
                            var points: [CGPoint] = []
                            
                            for (index, dataPoint) in data.enumerated() {
                                let x = padding + (CGFloat(dataPoint.performanceScore) / 100.0) * plotWidth
                                let y = padding + (CGFloat(index) / 23.0) * plotHeight
                                points.append(CGPoint(x: x, y: y))
                            }
                            
                            if !points.isEmpty {
                                path.move(to: points[0])
                                for i in 1..<points.count {
                                    let previousPoint = points[i-1]
                                    let currentPoint = points[i]
                                    let controlPoint1 = CGPoint(
                                        x: previousPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.3
                                    )
                                    let controlPoint2 = CGPoint(
                                        x: currentPoint.x,
                                        y: previousPoint.y + (currentPoint.y - previousPoint.y) * 0.7
                                    )
                                    path.addCurve(to: currentPoint, control1: controlPoint1, control2: controlPoint2)
                                }
                            }
                        }
                        .stroke(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color(hex: "#9c27b0"),
                                    Color(hex: "#673ab7")
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [12, 6])
                        )
                        .scaleEffect(x: animationProgress)
                        .animation(.easeInOut(duration: 1.5), value: animationProgress)
                        .shadow(color: Color(hex: "#9c27b0").opacity(0.3), radius: 8, x: 0, y: 2)
                        
                        // Interactive data points with hover tooltips
                        ForEach(Array(chartData.enumerated()), id: \.offset) { index, dataPoint in
                            let energyPercentage = (dataPoint.energyScore / 5.0) * 100.0
                            let x = padding + (CGFloat(energyPercentage) / 100.0) * plotWidth
                            let y = padding + (CGFloat(index) / 23.0) * plotHeight
                            
                            Circle()
                                .fill(Color.white)
                                .frame(width: 8, height: 8)
                                .overlay(
                                    Circle()
                                        .stroke(getTCMEnergyColorForScore(dataPoint.energyScore), lineWidth: 2)
                                )
                                .position(x: x, y: y)
                                .scaleEffect(animationProgress)
                                .animation(.easeInOut(duration: 1.5).delay(Double(index) * 0.05), value: animationProgress)
                                .onTapGesture {
                                    selectedHour = index
                                    tooltipPosition = CGPoint(x: x, y: y - 60)
                                    showTooltip = true
                                }
                        }
                        
                        // Enhanced Time Labels with better typography
                        ForEach([0, 6, 12, 18, 23], id: \.self) { hour in
                            let y = padding + (CGFloat(hour) / 23.0) * plotHeight
                            let timeText = hour == 0 ? "12 AM" : 
                                          hour == 6 ? "6 AM" : 
                                          hour == 12 ? "12 PM" : 
                                          hour == 18 ? "6 PM" : "11 PM"
                            
                            Text(timeText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Color(hex: "#475569"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(Color.white.opacity(0.9))
                                        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
                                )
                                .position(x: 18, y: y)
                        }
                        
                        // Enhanced Energy Level Labels - aligned with TCM colors
                        ForEach([(20, "Low", Color.blue), 
                                 (40, "Medium", Color.green), 
                                 (60, "High", Color.orange), 
                                 (80, "Peak", Color.red)], 
                                id: \.0) { level in
                            let x = padding + (CGFloat(level.0) / 100.0) * plotWidth
                            
                            VStack(spacing: 3) {
                                Circle()
                                    .fill(level.2)
                                    .frame(width: 6, height: 6)
                                Text(level.1)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(Color(hex: "#475569"))
                            }
                            .position(x: x, y: chartHeight - 16)
                        }
                        
                        // Enhanced current time indicator with modern design
                        let currentHour = Calendar.current.component(.hour, from: Date())
                        let currentY = padding + (CGFloat(currentHour) / 23.0) * plotHeight
                        
                        VStack(spacing: 0) {
                            Path { path in
                                path.move(to: CGPoint(x: padding, y: currentY))
                                path.addLine(to: CGPoint(x: chartWidth - padding, y: currentY))
                            }
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color(hex: "#ef4444"),
                                        Color(hex: "#dc2626")
                                    ]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round)
                            )
                            .shadow(color: Color(hex: "#ef4444").opacity(0.5), radius: 4, x: 0, y: 0)
                            
                            // Current time label
                            Text("NOW")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(Color(hex: "#ef4444"))
                                )
                                .position(x: chartWidth - 30, y: currentY)
                        }
                        
                        // Enhanced Tooltip with detailed information
                        if showTooltip, let hour = selectedHour {
                            let dataPoint = chartData[hour]
                            let timeText = hour == 0 ? "12:00 AM" : 
                                          hour < 12 ? "\(hour):00 AM" : 
                                          hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
                            
                            VStack(spacing: 10) {
                                // Header
                                HStack {
                                    Text("Time: \(timeText)")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(Color(hex: "#1e293b"))
                                    Spacer()
                                    Button(action: { showTooltip = false }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundColor(Color(hex: "#94a3b8"))
                                    }
                                }
                                
                                Divider()
                                
                                // Energy Level
                                HStack {
                                    Circle()
                                        .fill(getTCMEnergyColorForScore(dataPoint.energyScore))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Natural Energy")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text("\(Int(dataPoint.energyScore * 20))% - \(getEnergyLevelName(dataPoint.energyScore))")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                                
                                // Performance Score
                                HStack {
                                    Circle()
                                        .fill(Color(hex: "#9c27b0"))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Task Performance")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text("\(Int(dataPoint.performanceScore))% - \(getPerformanceDescription(dataPoint.performanceScore))")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                                
                                // TCM Phase Info
                                HStack {
                                    Circle()
                                        .fill(Color(hex: "#f59e0b"))
                                        .frame(width: 10, height: 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("TCM Phase")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(hex: "#64748b"))
                                        Text(getTCMPhaseForHour(hour))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Color(hex: "#1e293b"))
                                    }
                                    Spacer()
                                }
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white)
                                    .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 8)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color(hex: "#e2e8f0"), lineWidth: 1)
                            )
                            .position(x: tooltipPosition.x, y: tooltipPosition.y)
                        }
                    }
                }
                .frame(height: 500) // Increased height for better proportions
            }
            .background(Color.white)
            .cornerRadius(20)
            .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 6)
            .padding(.horizontal, 12) // Reduced padding to make chart wider
            .onAppear {
                withAnimation(.easeInOut(duration: 1.5)) {
                    animationProgress = 1.0
                }
            }
            .onTapGesture {
                showTooltip = false
            }
            
            // Enhanced Legend with TCM colors and explanation
            VStack(spacing: 12) {
                HStack(spacing: 24) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue, Color.green, Color.orange, Color.red]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: 20, height: 3)
                            .cornerRadius(1.5)
                        Text("Natural Energy (TCM)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                    }
                    
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(Color(hex: "#9c27b0"))
                            .frame(width: 20, height: 3)
                            .cornerRadius(1.5)
                            .overlay(
                                Rectangle()
                                    .fill(Color.clear)
                                    .frame(width: 20, height: 3)
                                    .background(
                                        Path { path in
                                            path.move(to: CGPoint(x: 0, y: 1.5))
                                            path.addLine(to: CGPoint(x: 5, y: 1.5))
                                            path.move(to: CGPoint(x: 7, y: 1.5))
                                            path.addLine(to: CGPoint(x: 12, y: 1.5))
                                            path.move(to: CGPoint(x: 14, y: 1.5))
                                            path.addLine(to: CGPoint(x: 20, y: 1.5))
                                        }
                                        .stroke(Color(hex: "#9c27b0"), lineWidth: 3)
                                    )
                            )
                        Text("Task Performance")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                    }
                    
                    Spacer()
                }
                
                // Explanation text
                Text("Task Performance shows how well you can perform different activities based on your natural energy levels and focus blocks")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(Color(hex: "#94A3B8"))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            // Bottom Color Legend - Shows TCM energy zones
            HStack(spacing: 0) {
                ForEach([(Color.blue, "Low Energy\n0-25%"), 
                         (Color.yellow, "Medium\n25-50%"), 
                         (Color.orange, "High Energy\n50-75%"), 
                         (Color.red, "Peak Energy\n75-100%")], 
                        id: \.1) { color, label in
                    VStack(spacing: 6) {
                        Circle()
                            .fill(color)
                            .frame(width: 10, height: 10)
                        Text(label)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(Color(hex: "#64748B"))
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(color.opacity(0.1))
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            
            // Enhanced Insights Section with modern design
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Key Insights")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(primaryTextColor)
                    
                    Spacer()
                    
                    // Insight type selector
                    HStack(spacing: 8) {
                        Text("Today")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "#667eea"))
                            )
                        
                        Text("Week")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Color(hex: "#64748b"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "#f1f5f9"))
                            )
                    }
                }
                .padding(.horizontal, 24)
                
                // Enhanced insights grid
                VStack(spacing: 16) {
                    // Top row - Main insights
                    HStack(spacing: 16) {
                        EnhancedInsightCard(
                            title: "Peak Performance",
                            value: getPeakEnergyTime(),
                            subtitle: "Best for deep work",
                            color: Color(hex: "#ef4444"),
                            icon: "arrow.up.circle.fill",
                            trend: getPerformanceTrend()
                        )
                        
                        EnhancedInsightCard(
                            title: "Energy Dip",
                            value: getEnergyDipTime(),
                            subtitle: "Take a break",
                            color: Color(hex: "#3b82f6"),
                            icon: "arrow.down.circle.fill",
                            trend: nil
                        )
                    }
                    
                    // Bottom row - Additional insights
                    HStack(spacing: 16) {
                        EnhancedInsightCard(
                            title: "Optimal Window",
                            value: getOptimalWindow(),
                            subtitle: "High performance zone",
                            color: Color(hex: "#10b981"),
                            icon: "clock.fill",
                            trend: nil
                        )
                        
                        EnhancedInsightCard(
                            title: "Current Status",
                            value: "\(Int(getCurrentEnergyPercentage()))%",
                            subtitle: getEnergyTrend(),
                            color: getCurrentEnergyColor(),
                            icon: "battery.100.bolt",
                            trend: nil
                        )
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.top, 32)
        }
    }
    
    // Helper function to get TCM color for performance score
    private func getTCMColorForPerformance(_ score: Double) -> Color {
        switch score {
        case 80...100:
            return Color.emeraldGreen  // Peak Performance
        case 60..<80:
            return Color.orange   // High Performance
        case 40..<60:
            return Color.green    // Moderate Performance
        case 20..<40:
            return Color.blue     // Low Performance
        default:
            return Color.blue.opacity(0.7)  // Very Low Performance
        }
    }
    
    // Helper function to get energy level colors for grid lines
    private func getEnergyLevelColor(for percentage: Int) -> Color {
        switch percentage {
        case 75...100:
            return Color.red      // Peak Energy
        case 50..<75:
            return Color.orange   // High Energy
        case 25..<50:
            return Color.yellow   // Moderate Energy
        default:
            return Color.blue     // Low Energy
        }
    }
    
    // Insight calculation functions
    private func getPeakEnergyTime() -> String {
        let data = chartData
        let maxEnergy = data.max { $0.energyScore < $1.energyScore }
        guard let peak = maxEnergy else { return "N/A" }
        
        let hour = peak.hour
        let timeText = hour == 0 ? "12:00 AM" : 
                      hour < 12 ? "\(hour):00 AM" : 
                      hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
        return timeText
    }
    
    private func getEnergyDipTime() -> String {
        let data = chartData
        let minEnergy = data.min { $0.energyScore < $1.energyScore }
        guard let dip = minEnergy else { return "N/A" }
        
        let hour = dip.hour
        let timeText = hour == 0 ? "12:00 AM" : 
                      hour < 12 ? "\(hour):00 AM" : 
                      hour == 12 ? "12:00 PM" : "\(hour - 12):00 PM"
        return timeText
    }
    
    private func getPerformanceGap() -> String {
        let data = chartData
        let avgEnergy = data.map { $0.energyScore * 20 }.reduce(0, +) / Double(data.count)
        let avgPerformance = data.map { $0.performanceScore }.reduce(0, +) / Double(data.count)
        let gap = avgEnergy - avgPerformance
        
        if gap > 0 {
            return "\(Int(gap))% below optimal"
        } else {
            return "\(Int(-gap))% above optimal"
        }
    }
    
    private func getOptimalWindow() -> String {
        let data = chartData
        let highEnergyHours = data.filter { $0.energyScore >= 4.0 }
        
        if highEnergyHours.count >= 2,
           let firstHour = highEnergyHours.first,
           let lastHour = highEnergyHours.last {
            let startHour = firstHour.hour
            let endHour = lastHour.hour
            
            let startText = startHour == 0 ? "12 AM" : 
                           startHour < 12 ? "\(startHour) AM" : 
                           startHour == 12 ? "12 PM" : "\(startHour - 12) PM"
            let endText = endHour == 0 ? "12 AM" : 
                         endHour < 12 ? "\(endHour) AM" : 
                         endHour == 12 ? "12 PM" : "\(endHour - 12) PM"
            
            return "\(startText) - \(endText)"
        }
        
        return "Variable"
    }
    
    // New helper functions for enhanced chart
    private func getCurrentEnergyPercentage() -> Double {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        if let currentData = data.first(where: { $0.hour == currentHour }) {
            return currentData.energyScore * 20 // Convert to percentage
        }
        return 50.0 // Default
    }
    
    private func getEnergyTrend() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        
        if currentHour > 0 && currentHour < 23 {
            let currentEnergy = data.first(where: { $0.hour == currentHour })?.energyScore ?? 0
            let nextEnergy = data.first(where: { $0.hour == currentHour + 1 })?.energyScore ?? 0
            
            if nextEnergy > currentEnergy + 0.5 {
                return "↗️ Rising"
            } else if nextEnergy < currentEnergy - 0.5 {
                return "↘️ Falling"
            } else {
                return "→ Stable"
            }
        }
        return "→ Stable"
    }
    
    private func getTrendColor() -> Color {
        let trend = getEnergyTrend()
        if trend.contains("↗️") {
            return .green
        } else if trend.contains("↘️") {
            return .red
        } else {
            return .blue
        }
    }
    
    private func getEnergyColorForScore(_ score: Double) -> Color {
        switch score {
        case 0..<1.5: return Color(hex: "#3b82f6")      // Low
        case 1.5..<2.5: return Color(hex: "#10b981")    // Medium-Low
        case 2.5..<3.5: return Color(hex: "#f59e0b")    // Medium
        case 3.5..<4.5: return Color(hex: "#f97316")    // Medium-High
        case 4.5...5.0: return Color(hex: "#ef4444")    // High
        default: return Color(hex: "#6b7280")           // Default
        }
    }
    
    private func getTCMEnergyColorForScore(_ score: Double) -> Color {
        switch score {
        case 0..<1.0: return Color.blue.opacity(0.7)    // Very Low - Cold
        case 1.0..<1.5: return Color.blue               // Low - Cool
        case 1.5..<2.5: return Color.cyan               // Medium-Low - Cool-neutral
        case 2.5..<3.5: return Color.yellow             // Medium - Warm-neutral
        case 3.5..<4.5: return Color.orange             // Medium-High - Warm
        case 4.5...5.0: return Color.red                // High - Hot
        default: return Color.gray                       // Default
        }
    }
    
    private func getPerformanceTrend() -> String? {
        let data = chartData
        let currentHour = Calendar.current.component(.hour, from: Date())
        
        if currentHour > 0 && currentHour < 23 {
            let currentPerformance = data.first(where: { $0.hour == currentHour })?.performanceScore ?? 0
            let nextPerformance = data.first(where: { $0.hour == currentHour + 1 })?.performanceScore ?? 0
            
            if nextPerformance > currentPerformance + 10 {
                return "↗️ +\(Int(nextPerformance - currentPerformance))%"
            } else if nextPerformance < currentPerformance - 10 {
                return "↘️ -\(Int(currentPerformance - nextPerformance))%"
            }
        }
        return nil
    }
    
    private func getCurrentEnergyColor() -> Color {
        let currentHour = Calendar.current.component(.hour, from: Date())
        let data = chartData
        if let currentData = data.first(where: { $0.hour == currentHour }) {
            return getTCMEnergyColorForScore(currentData.energyScore)
        }
        return Color.gray // Default gray
    }
    
    private func getEnergyLevelName(_ score: Double) -> String {
        switch score {
        case 0..<1.5: return "Low"
        case 1.5..<2.5: return "Medium-Low"
        case 2.5..<3.5: return "Medium"
        case 3.5..<4.5: return "Medium-High"
        case 4.5...5.0: return "High"
        default: return "Unknown"
        }
    }
    
    private func getPerformanceDescription(_ score: Double) -> String {
        switch score {
        case 0..<20: return "Poor"
        case 20..<40: return "Low"
        case 40..<60: return "Fair"
        case 60..<80: return "Good"
        case 80...100: return "Excellent"
        default: return "Unknown"
        }
    }
    
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        switch hour {
        case 23, 0: return "Gallbladder (胆) - Decision making"
        case 1..<3: return "Liver (肝) - Deep sleep"
        case 3..<5: return "Lung (肺) - Breathing"
        case 5..<7: return "Large Intestine (大肠) - Elimination"
        case 7..<9: return "Stomach (胃) - Digestion"
        case 9..<11: return "Spleen (脾) - Mental clarity"
        case 11..<13: return "Heart (心) - Social energy"
        case 13..<15: return "Small Intestine (小肠) - Processing"
        case 15..<17: return "Bladder (膀胱) - Focus"
        case 17..<19: return "Kidney (肾) - Willpower"
        case 19..<21: return "Pericardium (心包) - Emotional"
        case 21..<23: return "Triple Burner (三焦) - Preparation"
        default: return "Transition Phase"
        }
    }
}

// Color extension for hex colors
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// View extension for corner radius
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// Professional Insight Card component
struct ProfessionalInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon with background
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(hex: "#F3F4F6"))
                    .frame(width: 40, height: 40)
                
                Text(icon)
                    .font(.system(size: 20))
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: "#1F2937"))
                
                Text(value)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(color)
                
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(Color(hex: "#6B7280"))
            }
            
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.1), radius: 3, x: 0, y: 1)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(hex: "#E5E7EB"), lineWidth: 1)
                )
        )
    }
}

// Improved Insight Card component with better layout
struct ImprovedInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with icon and title
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(color.opacity(0.1))
                        .frame(width: 44, height: 44)
                    
                    Text(icon)
                        .font(.system(size: 22))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Color(hex: "#1F2937"))
                    
                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(Color(hex: "#6B7280"))
                }
                
                Spacer()
            }
            
            // Value with emphasis
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color(hex: "#F3F4F6"), lineWidth: 1)
                )
        )
    }
}

// Rise-inspired Insight Card - Clean and minimal with wider layout
struct RiseInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: "#64748B"))
            
            Text(value)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#94A3B8"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(hex: "#F8FAFC"))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color(hex: "#E2E8F0"), lineWidth: 1)
                )
        )
    }
}

// Enhanced Insight Card with modern design
struct EnhancedInsightCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    let icon: String
    let trend: String?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(color)
                
                Spacer()
                
                if let trend = trend {
                    Text(trend)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(trend.contains("↗️") ? .green : .red)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill((trend.contains("↗️") ? Color.green : Color.red).opacity(0.1))
                        )
                }
            }
            
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Color(hex: "#64748B"))
            
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(Color(hex: "#94A3B8"))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(color.opacity(0.2), lineWidth: 1)
        )
    }
}


// Legacy Insight Card component (keeping for compatibility)
struct InsightCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(icon)
                    .font(.title2)
                Spacer()
            }
            
            Text(title)
                .font(.system(size: 12, weight: .medium, design: .default))
                .foregroundColor(.secondary)
            
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .default))
                .foregroundColor(color)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.05), radius: 2, x: 0, y: 1)
        )
    }
}
