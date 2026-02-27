import SwiftUI

/// Card displaying optimized work schedule with energy profile comparison
/// Matches the style of IntegratedRecommendationCard for consistency
struct OptimizedScheduleCard: View {
    let schedule: OptimizedWorkSchedule
    let baselineScores: [Double]
    let optimizedScheduleScores: [Double]
    let wakeHour: Int
    
    // Convert scores to percentages using linear conversion (matching OnboardingEnergyComparisonChart)
    // ✅ FIX: Use linear conversion for consistency with main chart
    private var baselinePercentages: [Int] {
        baselineScores.map { score in
            // ✅ VALIDATION: Handle edge cases
            guard score.isFinite else {
                AppLogger.warning("📊 [SCHEDULE_CARD_VALIDATION] Invalid baseline score: \(score)", category: .energy)
                return 0
            }
            let percentage = max(0.0, min(120.0, (score / 6.0) * 100.0))
            return Int(round(percentage))
        }
    }

    private var optimizedPercentages: [Int] {
        optimizedScheduleScores.map { score in
            // ✅ VALIDATION: Handle edge cases
            guard score.isFinite else {
                AppLogger.warning("📊 [SCHEDULE_CARD_VALIDATION] Invalid optimized score: \(score)", category: .energy)
                return 0
            }
            let percentage = max(0.0, min(120.0, (score / 6.0) * 100.0))
            return Int(round(percentage))
        }
    }
    
    // Calculate metrics
    private var baselineMetrics: DailyEnergyMetrics {
        OnboardingEnergyComparisonChart.calculateMetricsFromScores(baselineScores)
    }
    
    private var optimizedMetrics: DailyEnergyMetrics {
        OnboardingEnergyComparisonChart.calculateMetricsFromScores(optimizedScheduleScores)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header (matching IntegratedRecommendationCard style)
            HStack(alignment: .top, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(Color.purple.opacity(0.15))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 20))
                        .foregroundColor(.purple)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Optimized Work Schedule")
                        .font(.headline)
                        .foregroundColor(.black)
                    
                    Text("Maximize your work energy with strategic activity timing")
                        .font(.subheadline)
                        .foregroundColor(.black.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text("Strategy: \(schedule.strategy)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.6))
                        .padding(.top, 2)
                }
            }
            .padding(16)
            
            Divider()
                .background(Color.gray.opacity(0.2))
                .padding(.horizontal, 16)
            
            // Activities List (sorted by time)
            if !schedule.activities.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(schedule.activities.sorted { $0.startTime < $1.startTime }.enumerated()), id: \.offset) { index, activity in
                        ActivityScheduleRow(activity: activity, index: index)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            
            // Removed: Energy Profile Chart and Energy Quality Metrics
            /*
                HStack {
                    Text("Energy Profile")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 6, height: 6)
                            Text("Current")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.purple)
                                .frame(width: 6, height: 6)
                            Text("Optimized Schedule")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                
                // Mini chart
                HStack(alignment: .top, spacing: 4) {
                    // Y-axis labels (0%, 60%, 120%) - matching main chart scale
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("120%")
                            .font(.system(size: 7))
                            .foregroundColor(.secondary)
                            .frame(height: 0, alignment: .topTrailing)
                            .padding(.top, 0)

                        Spacer()

                        Text("60%")
                            .font(.system(size: 7))
                            .foregroundColor(.secondary)
                            .frame(height: 0, alignment: .center)

                        Spacer()

                        Text("0%")
                            .font(.system(size: 7))
                            .foregroundColor(.secondary)
                            .frame(height: 0, alignment: .bottomTrailing)
                            .padding(.bottom, 0)
                    }
                    .frame(width: 24, height: 80)
                    .padding(.leading, 16)
                    
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            // Grid lines
                            Path { path in
                                let height = geometry.size.height
                                path.move(to: CGPoint(x: 0, y: 0))
                                path.addLine(to: CGPoint(x: geometry.size.width, y: 0))
                                path.move(to: CGPoint(x: 0, y: height / 2))
                                path.addLine(to: CGPoint(x: geometry.size.width, y: height / 2))
                                path.move(to: CGPoint(x: 0, y: height))
                                path.addLine(to: CGPoint(x: geometry.size.width, y: height))
                            }
                            .stroke(Color.gray.opacity(0.2), lineWidth: 0.5)
                            
                            // Baseline line
                            miniEnergyLine(
                                percentages: baselinePercentages,
                                color: .orange,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Optimized schedule line
                            miniEnergyLine(
                                percentages: optimizedPercentages,
                                color: .purple,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                        }
                    }
                    .frame(height: 80)
                    .padding(.trailing, 16)
                }
                
                // X-axis labels
                HStack(spacing: 0) {
                    Text("")
                        .frame(width: 24)
                        .padding(.leading, 16)
                    
                    HStack(spacing: 0) {
                        ForEach([6, 12, 18], id: \.self) { hour in
                            Spacer()
                            Text(formatHourForXAxis(hour))
                                .font(.system(size: 7))
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                    }
                    .padding(.trailing, 16)
                }
                .padding(.bottom, 8)
                
                // Metrics
                VStack(alignment: .leading, spacing: 8) {
                    Text("Energy Quality Metrics")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Work Energy")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                            HStack(spacing: 8) {
                                Text("\(baselineMetrics.workEnergyPercentage)%")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text("→")
                                    .foregroundColor(.secondary)
                                Text("\(optimizedMetrics.workEnergyPercentage)%")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.purple)
                            }
                        }
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            */
        }
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
    
    private func formatHourForXAxis(_ hour: Int) -> String {
        if hour == 0 {
            return "12 AM"
        } else if hour == 12 {
            return "12 PM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else {
            return "\(hour - 12) PM"
        }
    }
    
    private func miniEnergyLine(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard !percentages.isEmpty else { return }
            
            let stepX = width / CGFloat(percentages.count - 1)
            
            for (index, percentage) in percentages.enumerated() {
                let x = CGFloat(index) * stepX
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))  // Clamp to 0-1 range
                let y = height - (clampedPercentage * height)

                if index == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
        }
        .stroke(color, lineWidth: 2)
    }
}



