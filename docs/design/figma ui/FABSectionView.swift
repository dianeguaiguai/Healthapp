import SwiftUI

// MARK: - FAB Section View
struct FABSectionView: View {
    let healthData: HealthData
    let currentTime: Date
    let onFABClick: (ActionType) -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Daily Health Actions")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("Current time: \(formattedTime)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.bottom, 24)
            
            // FAB Items
            VStack(spacing: 12) {
                FABWithTimelineView(
                    type: .water,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .meals,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .coffee,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .exercise,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .sleep,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .light,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABWithTimelineView(
                    type: .recovery,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
            }
        }
    }
    
    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: currentTime)
    }
}

// MARK: - FAB With Timeline View
struct FABWithTimelineView: View {
    let type: ActionType
    let healthData: HealthData
    let currentTime: Date
    let onAction: (ActionType) -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        HStack(spacing: 12) {
            // FAB Button
            Button(action: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    isPressed = true
                }
                onAction(type)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    isPressed = false
                }
            }) {
                ZStack {
                    Circle()
                        .fill(type.color)
                        .frame(width: 56, height: 56)
                        .shadow(color: type.color.opacity(0.3), radius: 8, x: 0, y: 4)
                    
                    Text(type.emoji)
                        .font(.title2)
                }
            }
            .scaleEffect(isPressed ? 0.9 : 1.0)
            
            // Timeline with Label
            VStack(alignment: .leading, spacing: 8) {
                // Label and count
                HStack {
                    Text(type.label)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Text("\(healthData.totalCount(for: type))")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(type.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(type.color.opacity(0.2))
                        .cornerRadius(8)
                }
                
                // Timeline Bar
                TimelineBarView(
                    type: type,
                    healthData: healthData,
                    currentTime: currentTime
                )
            }
            .frame(maxWidth: .infinity)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.7))
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }
}

// MARK: - Timeline Bar View
struct TimelineBarView: View {
    let type: ActionType
    let healthData: HealthData
    let currentTime: Date
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.15))
                    .frame(height: 32)
                
                // Optimal time windows
                optimalWindows(width: geometry.size.width)
                
                // Activity markers
                activityMarkers(width: geometry.size.width)
                
                // Current time indicator
                currentTimeIndicator(width: geometry.size.width)
                    .frame(height: 32)
            }
        }
        .frame(height: 32)
    }
    
    @ViewBuilder
    private func optimalWindows(width: CGFloat) -> some View {
        let windows = getOptimalWindows(for: type)
        ForEach(windows.indices, id: \.self) { index in
            let window = windows[index]
            RoundedRectangle(cornerRadius: 6)
                .fill(type.color.opacity(0.2))
                .frame(
                    width: width * CGFloat(window.end - window.start) / 24,
                    height: 28
                )
                .offset(x: width * CGFloat(window.start) / 24)
        }
    }
    
    @ViewBuilder
    private func activityMarkers(width: CGFloat) -> some View {
        let data = getData(for: type)
        ForEach(0..<24, id: \.self) { hour in
            if data[hour] > 0 {
                Circle()
                    .fill(type.color)
                    .frame(width: 8, height: 8)
                    .overlay(
                        data[hour] > 1 ?
                        Text("\(data[hour])")
                            .font(.system(size: 6))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        : nil
                    )
                    .offset(x: width * (CGFloat(hour) + 0.5) / 24 - 4)
            }
        }
    }
    
    @ViewBuilder
    private func currentTimeIndicator(width: CGFloat) -> some View {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        let hourFraction = Double(hour) + Double(minute) / 60.0
        
        Rectangle()
            .fill(Color.red)
            .frame(width: 2)
            .offset(x: width * CGFloat(hourFraction) / 24 - 1)
    }
    
    private func getData(for type: ActionType) -> [Int] {
        switch type {
        case .water: return healthData.water
        case .meals: return healthData.meals
        case .coffee: return healthData.coffee
        case .exercise: return healthData.exercise
        case .light: return healthData.light
        case .recovery: return healthData.recovery
        case .sleep: return Array(repeating: 0, count: 24)
        }
    }
    
    private func getOptimalWindows(for type: ActionType) -> [(start: Double, end: Double)] {
        switch type {
        case .water:
            return [(6, 22)] // All day hydration
        case .meals:
            return [(7, 9), (12, 14), (18, 20)] // Breakfast, lunch, dinner
        case .coffee:
            return [(7, 14)] // Morning to early afternoon
        case .exercise:
            return [(6, 10), (16, 19)] // Morning or evening
        case .sleep:
            return [(22, 24), (0, 8)] // Night sleep
        case .light:
            return [(6, 10), (15, 18)] // Morning and afternoon
        case .recovery:
            return [(19, 22)] // Evening wind-down
        }
    }
}

// MARK: - Preview
struct FABSectionView_Previews: PreviewProvider {
    static var previews: some View {
        FABSectionView(
            healthData: .empty,
            currentTime: Date(),
            onFABClick: { _ in }
        )
        .padding()
        .background(Color.gray.opacity(0.1))
    }
}
