import SwiftUI

// MARK: - Energy Profile Graph
/// Displays a line/area chart comparing baseline vs optimal energy profiles throughout the day
struct EnergyProfileGraph: View {
    let baselineProfile: [Int: Double] // hour -> energy score
    let optimalProfile: [Int: Double] // hour -> energy score
    
    private let chartHeight: CGFloat = 200
    private let chartPadding: CGFloat = 40
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Energy Evolution")
                .font(.title3)
                .fontWeight(.bold)
            
            // Chart
            ZStack {
                // Y-axis labels
                VStack {
                    ForEach([100, 75, 50, 25, 0], id: \.self) { percentage in
                        HStack {
                            Text("\(percentage)%")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: chartPadding - 8, alignment: .trailing)
                            Spacer()
                        }
                        if percentage > 0 {
                            Spacer()
                        }
                    }
                }
                .frame(height: chartHeight)
                
                // Chart area
                GeometryReader { geometry in
                    let width = geometry.size.width - chartPadding
                    let height = geometry.size.height
                    
                    ZStack {
                        // Grid lines
                        ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { yPosition in
                            Path { path in
                                let y = height * (1.0 - yPosition)
                                path.move(to: CGPoint(x: chartPadding, y: y))
                                path.addLine(to: CGPoint(x: width + chartPadding, y: y))
                            }
                            .stroke(Color.gray.opacity(0.2), lineWidth: 1)
                        }
                        
                        // Optimal area (green)
                        if !optimalProfile.isEmpty {
                            OptimalEnergyArea(
                                profile: optimalProfile,
                                width: width,
                                height: height,
                                padding: chartPadding
                            )
                            .fill(
                                LinearGradient(
                                    colors: [Color.green.opacity(0.3), Color.green.opacity(0.1)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            
                            // Optimal line
                            OptimalEnergyLine(
                                profile: optimalProfile,
                                width: width,
                                height: height,
                                padding: chartPadding
                            )
                            .stroke(Color.green, lineWidth: 2)
                        }
                        
                        // Baseline area (orange)
                        if !baselineProfile.isEmpty {
                            BaselineEnergyArea(
                                profile: baselineProfile,
                                width: width,
                                height: height,
                                padding: chartPadding
                            )
                            .fill(
                                LinearGradient(
                                    colors: [Color.orange.opacity(0.3), Color.orange.opacity(0.1)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            
                            // Baseline line
                            BaselineEnergyLine(
                                profile: baselineProfile,
                                width: width,
                                height: height,
                                padding: chartPadding
                            )
                            .stroke(Color.orange, lineWidth: 2)
                        }
                    }
                }
                .frame(height: chartHeight)
            }
            
            // X-axis labels
            HStack {
                Spacer()
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text(formatHour(hour))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    if hour < 18 {
                        Spacer()
                    }
                }
                Spacer()
            }
            .padding(.leading, chartPadding)
            
            // Legend
            HStack(spacing: 16) {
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
                
                Spacer()
            }
            .padding(.top, 8)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour == 0 {
            return "12a"
        } else if hour < 12 {
            return "\(hour)a"
        } else if hour == 12 {
            return "12p"
        } else {
            return "\(hour - 12)p"
        }
    }
    
    private func normalizeEnergyScore(_ score: Double) -> Double {
        // Normalize using 7.2 anchor + power curve (consistent with Logbook DailyEnergyMetrics)
        return Double(EnergyScoringEngine.convertEnergyScoreToChartPercentage(score)) / 120.0
    }
}

// MARK: - Baseline Energy Line
struct BaselineEnergyLine: Shape {
    let profile: [Int: Double]
    let width: CGFloat
    let height: CGFloat
    let padding: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard !profile.isEmpty else { return path }
        
        let sortedHours = profile.keys.sorted()
        guard let firstHour = sortedHours.first else { return path }
        
        let xStep = width / 24.0
        var isFirstPoint = true
        
        for hour in 0..<24 {
            let energy = profile[hour] ?? 0.0
            let normalized = Double(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energy)) / 120.0
            let x = padding + CGFloat(hour) * xStep
            let y = height * (1.0 - normalized)
            
            if isFirstPoint {
                path.move(to: CGPoint(x: x, y: y))
                isFirstPoint = false
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        
        return path
    }
}

// MARK: - Optimal Energy Line
struct OptimalEnergyLine: Shape {
    let profile: [Int: Double]
    let width: CGFloat
    let height: CGFloat
    let padding: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard !profile.isEmpty else { return path }
        
        let xStep = width / 24.0
        var isFirstPoint = true
        
        for hour in 0..<24 {
            let energy = profile[hour] ?? 0.0
            let normalized = Double(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energy)) / 120.0
            let x = padding + CGFloat(hour) * xStep
            let y = height * (1.0 - normalized)
            
            if isFirstPoint {
                path.move(to: CGPoint(x: x, y: y))
                isFirstPoint = false
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        
        return path
    }
}

// MARK: - Baseline Energy Area
struct BaselineEnergyArea: Shape {
    let profile: [Int: Double]
    let width: CGFloat
    let height: CGFloat
    let padding: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard !profile.isEmpty else { return path }
        
        let xStep = width / 24.0
        
        // Start at bottom left
        path.move(to: CGPoint(x: padding, y: height))
        
        // Draw line along energy curve
        for hour in 0..<24 {
            let energy = profile[hour] ?? 0.0
            let normalized = Double(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energy)) / 120.0
            let x = padding + CGFloat(hour) * xStep
            let y = height * (1.0 - normalized)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        
        // Close path to bottom right, then back to start
        path.addLine(to: CGPoint(x: padding + width, y: height))
        path.closeSubpath()
        
        return path
    }
}

// MARK: - Optimal Energy Area
struct OptimalEnergyArea: Shape {
    let profile: [Int: Double]
    let width: CGFloat
    let height: CGFloat
    let padding: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard !profile.isEmpty else { return path }
        
        let xStep = width / 24.0
        
        // Start at bottom left
        path.move(to: CGPoint(x: padding, y: height))
        
        // Draw line along energy curve
        for hour in 0..<24 {
            let energy = profile[hour] ?? 0.0
            let normalized = Double(EnergyScoringEngine.convertEnergyScoreToChartPercentage(energy)) / 120.0
            let x = padding + CGFloat(hour) * xStep
            let y = height * (1.0 - normalized)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        
        // Close path to bottom right, then back to start
        path.addLine(to: CGPoint(x: padding + width, y: height))
        path.closeSubpath()
        
        return path
    }
}









