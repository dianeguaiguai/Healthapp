import SwiftUI

// MARK: - Day Summary Card
/// Card showing day summary in week view
struct DaySummaryCard: View {
    let day: DayData
    let isSelected: Bool
    let onTap: () -> Void
    
    // Calculate Work Energy for this day
    private var workEnergyPercentage: Int {
        guard !day.energyData.isEmpty else { return 0 }
        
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
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(day.day)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .primary)
                
                // Circle ring showing Work Energy
                ZStack {
                    // Background ring
                    Circle()
                        .stroke(
                            (isSelected ? Color.white.opacity(0.3) : Color.gray.opacity(0.2)),
                            lineWidth: 3
                        )
                        .frame(width: 25, height: 25)
                    
                    // Progress ring
                    Circle()
                        .trim(from: 0, to: CGFloat(workEnergyPercentage) / 100.0)
                        .stroke(
                            isSelected ? Color.white : Color(red: 0.06, green: 0.73, blue: 0.51),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round)
                        )
                        .frame(width: 25, height: 25)
                        .rotationEffect(.degrees(-90))
                    
                    // Percentage text
                    Text("\(workEnergyPercentage)%")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(isSelected ? .white : .primary)
                }
            }
            .frame(width: 40)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51) : Color.white)
                    .shadow(
                        color: isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.4) : Color.black.opacity(0.1),
                        radius: isSelected ? 4 : 2,
                        y: 1
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .scaleEffect(isSelected ? 1.05 : 1.0)
        .animation(.spring(response: 0.3), value: isSelected)
    }
}

// MARK: - Preview
struct DaySummaryCard_Previews: PreviewProvider {
    static var previews: some View {
        HStack {
            DaySummaryCard(
                day: WeekData.mockData().days[0],
                isSelected: false,
                onTap: {}
            )
            DaySummaryCard(
                day: WeekData.mockData().days[1],
                isSelected: true,
                onTap: {}
            )
        }
        .padding()
    }
}

