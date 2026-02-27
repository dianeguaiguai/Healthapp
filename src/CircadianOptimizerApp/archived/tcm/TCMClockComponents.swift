import SwiftUI
import Foundation

// MARK: - Energy Score Circle Component (matches Energy FAB style)
struct EnergyScoreCircle: View {
    let energyScore: Double // 0-10 scale
    let size: CGFloat
    let showPercentage: Bool
    
    init(energyScore: Double, size: CGFloat = 32, showPercentage: Bool = true) {
        self.energyScore = energyScore
        self.size = size
        self.showPercentage = showPercentage
    }
    
    // Calculate energy progress (same logic as Energy FAB)
    private var energyProgress: Double {
        let score = energyScore
        switch score {
        case 0..<1.5:     return score / 1.5 * 0.1        // Very Low: 0-10%
        case 1.5..<2.5:   return 0.1 + (score - 1.5) / 1.0 * 0.15  // Low: 10-25%
        case 2.5..<3.5:   return 0.25 + (score - 2.5) / 1.0 * 0.25 // Medium-Low: 25-50%
        case 3.5..<4.5:   return 0.50 + (score - 3.5) / 1.0 * 0.25 // Medium: 50-75%
        case 4.5..<5.5:   return 0.75 + (score - 4.5) / 1.0 * 0.20 // Medium-High: 75-95%
        case 5.5...6.0:   return 0.95 + (score - 5.5) / 0.5 * 0.05 // High: 95-100%
        default:          return min(max(score / 6.0, 0), 1)        // Fallback
        }
    }
    
    private var energyColor: Color {
        EnergyScoringEngine.getSmartEnergyColor(for: energyScore)
    }
    
    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                // Background circle
                Circle()
                    .fill(energyColor.opacity(0.15))
                    .frame(width: size, height: size)
                
                // Circular progress ring (background track)
                Circle()
                    .stroke(energyColor.opacity(0.2), lineWidth: 2.5)
                    .frame(width: size - 4, height: size - 4)
                
                // Circular progress ring (fill)
                Circle()
                    .trim(from: 0, to: energyProgress)
                    .stroke(energyColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: size - 4, height: size - 4)
                
                // Energy bolt icon overlay
                Image(systemName: "bolt.fill")
                    .font(.system(size: size * 0.375))
                    .foregroundColor(energyColor)
            }
            
            // Small label showing energy percentage
            if showPercentage {
                Text("\(Int(energyProgress * 100))%")
                    .font(.system(size: size * 0.25))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

// MARK: - Smart Energy Detail Content
struct SmartEnergyDetailContent: View {
    let hour: Int
    let energyLevel: String
    let energyColor: Color
    let focusBlockManager: FocusBlockManager
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Smart Energy Analysis
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "person.circle")
                        .foregroundColor(energyColor)
                        .font(.caption)
                    Text("Smart Energy Analysis")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(energyColor)
                }

                Text("Based on your smart energy analysis and activity history, your energy level at \(hour):00 is predicted to be \(energyLevel.lowercased()).")
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(energyColor.opacity(0.05))
            .cornerRadius(8)
            
            // User's Usual Activities
            if !getUserUsualActivities().isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundColor(.blue)
                            .font(.caption)
                        Text("Your Usual Activities")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(getUserUsualActivities(), id: \.activity) { activity in
                            HStack {
                                Text("• \(activity.activity)")
                                    .font(.caption)
                                    .foregroundColor(.primary)
                                Spacer()
                                Text(activity.times)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.05))
                .cornerRadius(8)
            }
            
            // Recommended Activities for Now
            let recommendations = getActivityRecommendations(for: hour)
            if !recommendations.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.orange)
                            .font(.caption)
                        Text("Recommended Activities for Now")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.orange)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(recommendations, id: \.activity) { recommendation in
                            HStack(alignment: .top) {
                                Text("• \(recommendation.activity)")
                                    .font(.caption)
                                    .foregroundColor(.primary)
                                Spacer()
                                Text(recommendation.reason)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.05))
                .cornerRadius(8)
            }
        }
    }
    
    // MARK: - Helper Functions
    
    private func getUserUsualActivities() -> [(activity: String, times: String)] {
        let recentBlocks = focusBlockManager.focusBlocks.filter { block in
            // Get blocks from last 30 days
            let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            return block.startTime >= thirtyDaysAgo
        }
        
        // Group by activity type and hour
        var activityHours: [FocusBlockType: Set<Int>] = [:]
        
        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            activityHours[block.type, default: Set<Int>()].insert(hour)
        }
        
        // Convert to display format
        var usualActivities: [(activity: String, times: String)] = []
        
        for (activityType, hours) in activityHours {
            if hours.count >= 3 { // Only show if user has done this activity 3+ times
                let sortedHours = hours.sorted()
                let timeRanges = groupConsecutiveHours(sortedHours)
                let timeString = timeRanges.map { range in
                    if range.count == 1 {
                        return "\(range.first!):00"
                    } else {
                        return "\(range.first!)-\(range.last!):00"
                    }
                }.joined(separator: ", ")
                
                usualActivities.append((
                    activity: activityType.rawValue,
                    times: timeString
                ))
            }
        }
        
        return usualActivities.sorted { $0.activity < $1.activity }
    }
    
    private func groupConsecutiveHours(_ hours: [Int]) -> [[Int]] {
        var groups: [[Int]] = []
        var currentGroup: [Int] = []
        
        for hour in hours {
            if currentGroup.isEmpty || (currentGroup.last.map { hour == $0 + 1 } ?? false) {
                currentGroup.append(hour)
            } else {
                if !currentGroup.isEmpty {
                    groups.append(currentGroup)
                }
                currentGroup = [hour]
            }
        }
        
        if !currentGroup.isEmpty {
            groups.append(currentGroup)
        }
        
        return groups
    }
    
    private func getActivityRecommendations(for hour: Int) -> [(activity: String, reason: String)] {
        // ✅ FIX: Simplified to use energyLevel string instead of calculating scores
        // This prevents dependency on energyScoringEngine which doesn't exist in this scope
        var recommendations: [(activity: String, reason: String)] = []
        
        // Get all activity types
        let activityTypes: [(type: FocusBlockType, name: String)] = [
            (.deepWork, "Deep Work"),
            (.creative, "Creative Work"),
            (.exercise, "Physical Activity"),
            (.learning, "Learning"),
            (.meeting, "Social Activity"),
            (.admin, "Administrative Tasks"),
            (.recovery, "Recovery")
        ]
        
        // Filter activities based on energy level and time appropriateness
        for activity in activityTypes {
            // Skip inappropriate activities based on time
            if !isActivityAppropriateForTime(activity.type, hour: hour) {
                continue
            }
            
            // Simple energy level matching
            let isGoodMatch: Bool
            switch energyLevel {
            case "Very High", "High":
                isGoodMatch = [.deepWork, .creative, .exercise, .learning].contains(activity.type)
            case "Medium-High", "Medium":
                isGoodMatch = [.learning, .meeting, .admin, .creative].contains(activity.type)
            case "Medium-Low", "Low":
                isGoodMatch = [.admin, .recovery, .meeting].contains(activity.type)
            case "Very Low":
                isGoodMatch = [.recovery].contains(activity.type)
            default:
                isGoodMatch = [.admin, .meeting].contains(activity.type)
            }
            
            if isGoodMatch {
                let reason = "Good match for \(energyLevel.lowercased()) energy"
                recommendations.append((activity: activity.name, reason: reason))
            }
        }
        
        // Return top 3 recommendations
        return Array(recommendations.prefix(3))
    }
    
    private func isActivityAppropriateForTime(_ activityType: FocusBlockType, hour: Int) -> Bool {
        switch activityType {
        case .exercise:
            // No intense exercise after 21:00 (9 PM) or before 6:00 (6 AM)
            return hour >= 6 && hour <= 21
        case .deepWork:
            // No deep work after 22:00 (10 PM) or before 6:00 (6 AM)
            return hour >= 6 && hour <= 22
        case .creative:
            // No creative work after 22:00 (10 PM) or before 6:00 (6 AM)
            return hour >= 6 && hour <= 22
        case .learning:
            // No learning after 22:00 (10 PM) or before 6:00 (6 AM)
            return hour >= 6 && hour <= 22
        case .meeting:
            // No meetings after 20:00 (8 PM) or before 8:00 (8 AM)
            return hour >= 8 && hour <= 20
        case .admin, .recovery:
            // Admin and recovery are appropriate at any time
            return true
        }
    }
    
    private func adjustMatchScoreForTime(_ baseScore: Double, activityType: FocusBlockType, hour: Int) -> Double {
        var adjustedScore = baseScore
        
        // Bedtime adjustments (22:00-23:59 and 0:00-5:59)
        if hour >= 22 || hour <= 5 {
            switch activityType {
            case .recovery:
                // Recovery gets a boost near bedtime
                adjustedScore = min(100, baseScore + 20)
            case .deepWork, .creative, .learning:
                // Cognitive activities get penalized near bedtime
                adjustedScore = max(0, baseScore - 30)
            case .exercise:
                // Exercise gets heavily penalized near bedtime
                adjustedScore = max(0, baseScore - 50)
                // Meals are inappropriate near bedtime
                adjustedScore = 0
            case .meeting:
                // Meetings are inappropriate near bedtime
                adjustedScore = max(0, baseScore - 40)
            case .admin:
                // Admin tasks get slight penalty near bedtime
                adjustedScore = max(0, baseScore - 10)
            }
        }
        
        return adjustedScore
    }
    
    private func getRecommendationReason(for activityType: FocusBlockType, hour: Int, matchScore: Double) -> String {
        switch activityType {
        case .deepWork:
            return "High energy period"
        case .creative:
            return "Creative peak time"
        case .exercise:
            return "Physical energy optimal"
        case .learning:
            return "Learning window"
        case .meeting:
            return "Social energy good"
        case .admin:
            return "Light task time"
        case .recovery:
            return "Rest period"
        }
    }
}

// MARK: - TCM Energy Clock Components

struct TCMClockTickMarksView: View {
    let radius: CGFloat
    private let tickCount = 24

    var body: some View {
        ForEach(0..<tickCount, id: \.self) { index in
            let angle = Double(index) * 15.0 - 90.0
            let radians = angle * .pi / 180
            let tipRadius = radius - 8
            let baseRadius = radius - 20
            let baseHalfWidth: CGFloat = 6

            let tip = CGPoint(x: radius + Foundation.cos(radians) * tipRadius,
                              y: radius + Foundation.sin(radians) * tipRadius)
            let baseCenter = CGPoint(x: radius + Foundation.cos(radians) * baseRadius,
                                     y: radius + Foundation.sin(radians) * baseRadius)
            let perpendicular = radians + .pi / 2
            let baseLeft = CGPoint(x: baseCenter.x + Foundation.cos(perpendicular) * baseHalfWidth,
                                   y: baseCenter.y + Foundation.sin(perpendicular) * baseHalfWidth)
            let baseRight = CGPoint(x: baseCenter.x - Foundation.cos(perpendicular) * baseHalfWidth,
                                    y: baseCenter.y - Foundation.sin(perpendicular) * baseHalfWidth)

            Path { path in
                path.move(to: tip)
                path.addLine(to: baseLeft)
                path.addLine(to: baseRight)
                path.closeSubpath()
            }
            .fill(Color.gray.opacity(0.25))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct TCMClockMinuteTickMarksView: View {
    let radius: CGFloat

    var body: some View {
        ForEach(0..<60, id: \.self) { minute in
            let angle = Double(minute) * 6.0 - 90.0
            let dotRadius: CGFloat = minute % 5 == 0 ? 3 : 2
            Circle()
                .fill(Color.black) // Black color for minute tick marks (分针刻度)
                .frame(width: dotRadius, height: dotRadius)
                .offset(x: Foundation.cos(angle * .pi / 180) * (radius - 30),
                        y: Foundation.sin(angle * .pi / 180) * (radius - 30))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct TCMClockMinuteLabelsView: View {
    let radius: CGFloat

    var body: some View {
        ForEach(0..<12, id: \.self) { index in
            let minute = index * 5
            let angle = Double(minute) * 6.0 - 90.0
            Text("\(minute)")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.gray)
                .offset(x: Foundation.cos(angle * .pi / 180) * (radius - 34),
                        y: Foundation.sin(angle * .pi / 180) * (radius - 34))
        }
        .frame(width: radius * 2, height: radius * 2)
    }
}

struct TCMRealTimeClockPointer: View {
    let currentTime: Date
    let clockRadius: CGFloat
    let showSmartEnergy: Bool
    let focusBlockManager: FocusBlockManager
    let potentialActivity: ActivityType
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    // Cached energy values for synchronous access
    @State private var cachedEnergyColor: Color = .orange
    @State private var lastUpdateHour: Int = -1

    var body: some View {
        GeometryReader { geometry in
            let calendar = Calendar.current
            let hour = calendar.component(.hour, from: currentTime)
            let minute = calendar.component(.minute, from: currentTime)
            let second = calendar.component(.second, from: currentTime)

            let size = min(geometry.size.width, geometry.size.height)
            let radius = size / 2

            ZStack {
                // Hour hand (时针) - color matches current hour's energy level
                TCMClockHandPath(radius: radius, lengthRatio: 0.40, width: 6, color: currentHourEnergyColor, angle: angleForHour(hour: hour, minute: minute))
                // Minute hand (分针) - grey color, shorter length
                TCMClockHandPath(radius: radius, lengthRatio: 0.55, width: 4, color: .gray, angle: angleForMinute(minute: minute, second: second))
                // Second hand (秒针) - REMOVED for cleaner display
                /*
                TCMSecondHandPath(radius: radius, lengthRatio: 0.85, color: .gray.opacity(0.6), angle: angleForSecond(second: second))
                */
                Circle()
                    .fill(Color.primaryRed)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.25), radius: 2)
            }
            .frame(width: size, height: size)
        }
        .frame(width: clockRadius * 2, height: clockRadius * 2)
        .task(id: Calendar.current.component(.hour, from: currentTime)) {
            await updateEnergyColor()
        }
    }

    private func angleForHour(hour: Int, minute: Int) -> Double {
        Double(hour % 24) * 15.0 + Double(minute) * 0.25 - 90.0
    }

    private func angleForMinute(minute: Int, second: Int) -> Double {
        Double(minute) * 6.0 + Double(second) * 0.1 - 90.0
    }

    private func angleForSecond(second: Int) -> Double {
        Double(second) * 6.0 - 90.0
    }
    
    // Get energy color for current time (uses cached value updated via .task)
    private var currentHourEnergyColor: Color {
        return cachedEnergyColor
    }
    
    // Update cached energy color using UnifiedEnergyService
    private func updateEnergyColor() async {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        
        // Use UnifiedEnergyService for consistent calculations
        let color = await unifiedEnergyService.getCurrentEnergyColor(at: currentTime, energyDisplayMode: showSmartEnergy)
        
        await MainActor.run {
            cachedEnergyColor = color
            lastUpdateHour = hour
        }
        
        AppLogger.debug("🎯 [TCMClock] Updated energy color at \(hour):\(String(format: "%02d", minute)) | Mode: \(showSmartEnergy ? "Enhanced" : "TCM")", category: .energy)
    }
}

private struct TCMClockHandPath: View {
    let radius: CGFloat
    let lengthRatio: CGFloat
    let width: CGFloat
    let color: Color
    let angle: Double

    var body: some View {
        Path { path in
            let length = radius * lengthRatio
            let radians = angle * .pi / 180
            let start = CGPoint(x: radius, y: radius)
            let end = CGPoint(
                x: start.x + Foundation.cos(radians) * length,
                y: start.y + Foundation.sin(radians) * length
            )
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

private struct TCMSecondHandPath: View {
    let radius: CGFloat
    let lengthRatio: CGFloat
    let color: Color
    let angle: Double

    var body: some View {
        let length = radius * lengthRatio
        let radians = angle * .pi / 180
        let start = CGPoint(x: radius, y: radius)
        let end = CGPoint(
            x: start.x + Foundation.cos(radians) * length,
            y: start.y + Foundation.sin(radians) * length
        )
        let headLength: CGFloat = 12
        let base = CGPoint(
            x: end.x - Foundation.cos(radians) * headLength,
            y: end.y - Foundation.sin(radians) * headLength
        )
        let perpendicular = radians + .pi / 2
        let headWidth = headLength * 0.6
        let left = CGPoint(
            x: base.x + Foundation.cos(perpendicular) * headWidth,
            y: base.y + Foundation.sin(perpendicular) * headWidth
        )
        let right = CGPoint(
            x: base.x - Foundation.cos(perpendicular) * headWidth,
            y: base.y - Foundation.sin(perpendicular) * headWidth
        )

        return ZStack {
            Path { path in
                path.move(to: start)
                path.addLine(to: base)
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))

            Path { path in
                path.move(to: end)
                path.addLine(to: left)
                path.addLine(to: right)
                path.closeSubpath()
            }
            .fill(color)
        }
    }
}

struct TCMHourView: View {
    let hour: Int
    let currentTime: Date
    let selectedHour: Int?
    let potentialActivity: ActivityType
    let schedulingMode: Bool
    let sunrise: Date?
    let sunset: Date?
    let showSmartEnergy: Bool
    let focusBlockManager: FocusBlockManager
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    // Cached energy values
    @State private var cachedEnergyScore: Double = 0.0
    @State private var cachedEnergyLevel: String = "Medium"
    @State private var cachedEnergyColor: Color = .orange
    
    var body: some View {
        let angle = Double(hour) * 15 - 90 // 360/24 = 15 degrees per hour, -90 to start at top
        let radius: CGFloat = 120
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        let isSelected = selectedHour == hour

        // Use cached energy data (updated via .task)
        let energyData: (score: Double, level: String, color: Color) = (cachedEnergyScore, cachedEnergyLevel, cachedEnergyColor)

        VStack {
            EnergyScoreCircle(
                energyScore: energyData.score,
                size: frameSize,
                showPercentage: false
            )
            .shadow(color: isCurrentHour ? .primaryRed.opacity(0.5) : .clear, radius: 6)
            .scaleEffect(isSelected ? 1.2 : (isCurrentHour ? 1.1 : 1.0))
            .animation(.spring(response: 0.3), value: isSelected)
            
            // Performance score indicator (when in scheduling mode)
            if schedulingMode {
                let performanceScore = getPerformanceScore(for: hour, activity: potentialActivity)
                if performanceScore > 0 {
                    Text("\(Int(performanceScore))%")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundColor(.secondary)
                        .offset(y: -frameSize / 2 - 4)
                }
            }
        }
        .offset(x: Foundation.cos(angle * .pi / 180) * radius, y: Foundation.sin(angle * .pi / 180) * radius)
        .task(id: hour) {
            // ✅ FIX: Add small delay to stagger updates and prevent 24 concurrent calls
            // Stagger by hour number to spread load (0-23 hours = 0-1150ms delay)
            if hour != Calendar.current.component(.hour, from: currentTime) {
                try? await Task.sleep(nanoseconds: UInt64(hour) * 50_000_000) // 50ms delay per hour
            }
            await updateEnergyData()
        }
    }
    
    // Update cached energy data using UnifiedEnergyService
    private func updateEnergyData() async {
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        
        // ✅ FIX: Use correct method for future hours to prevent 24 concurrent calculations
        let score: Double
        if isCurrentHour {
            // Current hour: Use precise time-based calculation
            score = await unifiedEnergyService.getCurrentEnergyScore(at: currentTime, energyDisplayMode: showSmartEnergy)
        } else {
            // ✅ FIX: Future hours should use hour-based method, not getCurrentEnergyScore
            // This prevents triggering 24 concurrent mitochondrial calculations
            score = await unifiedEnergyService.getEnergyScore(for: hour, energyDisplayMode: showSmartEnergy)
        }
        
        let level = EnergyHelpers.convertEnergyScoreToLevel(score)
        
        // ✅ FIX: Use hour-based method for future hours to leverage cache
        let color: Color
        if isCurrentHour {
            color = await unifiedEnergyService.getCurrentEnergyColor(at: currentTime, energyDisplayMode: showSmartEnergy)
        } else {
            color = await unifiedEnergyService.getEnergyColor(for: hour, energyDisplayMode: showSmartEnergy)
        }
        
        await MainActor.run {
            cachedEnergyScore = score
            cachedEnergyLevel = level
            cachedEnergyColor = color
        }
    }

    private var frameSize: CGFloat {
        if Calendar.current.component(.hour, from: currentTime) == hour { return 32 }
        if selectedHour == hour { return 28 }
        return 24
    }

    private var chineseFontSize: CGFloat {
        if Calendar.current.component(.hour, from: currentTime) == hour { return 12 }
        if selectedHour == hour { return 11 }
        return 10
    }

    private func getPerformanceScore(for hour: Int, activity: ActivityType) -> Double {
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        let energyCompatibility = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel),
            activityType: activity
        ) / 100
        return energyCompatibility * 100
    }


    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0      // High energy required
        case .physical: return 6.0      // High energy required
        case .learning: return 5.0      // High energy for focus
        case .administrative: return 3.5 // Medium energy
        case .social: return 4.0        // Medium energy
        case .recovery: return 2.0      // Low energy
        case .creative: return 6.0      // High energy for creativity
        }
    }

}

// MARK: - Shared TCM Helper Functions

/// Get simple TCM information for hour circles and basic displays
func getSimpleTCMInfo(for hour: Int) -> (character: String, name: String, description: String) {
    switch hour {
    case 5..<7: return ("大", "Large Intestine Time", "Elimination and morning preparation")
    case 7..<9: return ("胃", "Stomach Time", "Best time for breakfast and digestion")
    case 9..<11: return ("脾", "Spleen Time", "Peak mental clarity and focus")
    case 11..<13: return ("心", "Heart Time", "Heart energy peaks, good for meetings")
    case 13..<15: return ("小", "Small Intestine Time", "Time for lunch and light activity")
    case 15..<17: return ("膀", "Bladder Time", "Optimal for deep work and study")
    case 17..<19: return ("肾", "Kidney Time", "Wind down and prepare for evening")
    case 19..<21: return ("心", "Pericardium Time", "Social time and light activities")
    case 21..<23: return ("三", "Triple Burner Time", "Begin sleep preparation")
    case 23, 0: return ("胆", "Gallbladder Time", "Decision making and planning")
    case 1..<3: return ("肝", "Liver Time", "Deep sleep and detoxification")
    case 3..<5: return ("肺", "Lung Time", "Breathing and oxygen circulation")
    default: return ("转", "Transition Phase", "Energy transition period")
    }
}

struct TCMHourDetailView: View {
    let hour: Int
    let currentTime: Date
    let potentialActivity: ActivityType
    let schedulingMode: Bool
    let showSmartEnergy: Bool
    let focusBlockManager: FocusBlockManager
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    // Cached energy values
    @State private var cachedEnergyLevel: String = "Medium"
    @State private var cachedEnergyScore: Double = 0.0
    @State private var cachedEnergyColor: Color = .orange

    var body: some View {
        let tcmInfo = getTCMInfo(for: hour)
        let performanceScore = getPerformanceScore(for: hour, activity: potentialActivity)
        
        VStack(spacing: 16) {
            // Hour summary with energy score circle
            HStack {
                // Energy score circle (matches Energy FAB style)
                EnergyScoreCircle(
                    energyScore: cachedEnergyScore,
                    size: 50,
                    showPercentage: true
                )

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(hour):00")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(showSmartEnergy ? "\(cachedEnergyLevel) Energy" : "\(cachedEnergyLevel) Energy • \(tcmInfo.organName)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if schedulingMode {
                    VStack(spacing: 4) {
                        Text("\(Int(performanceScore))%")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(EnergyColorSystem.getPerformanceColor(score: performanceScore))

                        Text("Performance")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(EnergyColorSystem.getPerformanceColor(score: performanceScore).opacity(0.1))
                    .cornerRadius(8)
                }
            }

            // Description section
            if showSmartEnergy {
                SmartEnergyDetailContent(
                    hour: hour,
                    energyLevel: cachedEnergyLevel,
                    energyColor: cachedEnergyColor,
                    focusBlockManager: focusBlockManager,
                    unifiedEnergyService: unifiedEnergyService
                )
            } else {
                Text(tcmInfo.description)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // TCM-specific sections (only show when not in smart energy mode)
            if !showSmartEnergy {
                // Huberman Context
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.blue)
                            .font(.caption)
                        Text("Neuroscience Context")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }

                    Text(tcmInfo.hubermanContext)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.05))
                .cornerRadius(8)

                // Recommended Activities (data-driven for both TCM and Smart modes)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "star.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)
                        Text("Recommended Activities")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.green)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(getRecommendedActivities(for: hour), id: \.self) { activity in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundColor(.green)
                                    .font(.caption)
                                Text(activity)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.green.opacity(0.05))
                .cornerRadius(8)
            }

            // Smart Energy-specific sections (show when in smart energy mode)
            if showSmartEnergy {
                // Neuroscience Context for Smart Mode
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.blue)
                            .font(.caption)
                        Text("Neuroscience Context")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }

                    Text(getSmartNeuroscienceContext(for: hour))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.05))
                .cornerRadius(8)
            }

        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primaryRed.opacity(0.2), lineWidth: 1)
        )
        .task(id: hour) {
            await updateEnergyData()
        }
    }
    
    // Update cached energy data using UnifiedEnergyService
    private func updateEnergyData() async {
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        
        // ✅ FIX: Use correct method for future hours to prevent concurrent calculations
        let score: Double
        if isCurrentHour {
            // Current hour: Use precise time-based calculation
            score = await unifiedEnergyService.getCurrentEnergyScore(at: currentTime, energyDisplayMode: showSmartEnergy)
        } else {
            // ✅ FIX: Future hours should use hour-based method, not getCurrentEnergyScore
            score = await unifiedEnergyService.getEnergyScore(for: hour, energyDisplayMode: showSmartEnergy)
        }
        
        let level = EnergyHelpers.convertEnergyScoreToLevel(score)
        
        // ✅ FIX: Use hour-based method for future hours to leverage cache
        let color: Color
        if isCurrentHour {
            color = await unifiedEnergyService.getCurrentEnergyColor(at: currentTime, energyDisplayMode: showSmartEnergy)
        } else {
            color = await unifiedEnergyService.getEnergyColor(for: hour, energyDisplayMode: showSmartEnergy)
        }
        
        await MainActor.run {
            cachedEnergyScore = score
            cachedEnergyLevel = level
            cachedEnergyColor = color
        }
    }
    
    private func getPerformanceScore(for hour: Int, activity: ActivityType) -> Double {
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        let energyCompatibility = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: SmartRecommendationEngine.convertEnergyLevelToScore(energyLevel),
            activityType: activity
        ) / 100
        return energyCompatibility * 100
    }


    private func getActivityEnergyRequirement(_ activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0      // High energy required
        case .physical: return 6.0      // High energy required
        case .learning: return 5.0      // High energy for focus
        case .administrative: return 3.5 // Medium energy
        case .social: return 4.0        // Medium energy
        case .recovery: return 2.0      // Low energy
        case .creative: return 6.0      // High energy for creativity
        }
    }

    // Get data-driven activity recommendations based on energy level
    private func getRecommendedActivities(for hour: Int) -> [String] {
        // Simple energy-level based recommendations
        // TODO: Re-integrate with UnifiedEnergyService for historical performance data
        let energyLevel = cachedEnergyLevel
        
        switch energyLevel {
        case "High", "Very High":
            return ["Deep Work (90% match)", "Creative Tasks (85% match)", "Learning & Study (80% match)", "Physical Exercise (75% match)"]
        case "Medium-High":
            return ["Creative Tasks (80% match)", "Learning & Study (75% match)", "Meetings (70% match)", "Deep Work (65% match)"]
        case "Medium":
            return ["Administrative Work (80% match)", "Meetings (75% match)", "Learning & Study (60% match)", "Creative Tasks (55% match)"]
        case "Medium-Low":
            return ["Administrative Work (75% match)", "Routine Tasks (70% match)", "Light Meetings (60% match)", "Recovery (55% match)"]
        case "Low", "Very Low":
            return ["Recovery (90% match)", "Light Tasks (70% match)", "Administrative Work (55% match)", "Short Walks (50% match)"]
        default:
            return ["Administrative Work (75% match)", "Routine Tasks (70% match)", "Meetings (60% match)", "Recovery (55% match)"]
        }
    }

    private func getActivityDisplayName(_ activity: FocusBlockType) -> String {
        switch activity {
        case .deepWork: return "Deep Work"
        case .creative: return "Creative Tasks"
        case .admin: return "Administrative Work"
        case .learning: return "Learning & Study"
        case .exercise: return "Physical Exercise"
        case .meeting: return "Meetings & Social"
        case .recovery: return "Rest & Recovery"
        }
    }

    // Get neuroscience context for Smart Energy mode
    private func getSmartNeuroscienceContext(for hour: Int) -> String {
        switch hour {
        case 5..<7: return "Temperature minimum and critical circadian reset window. Cortisol begins rising to promote wakefulness."
        case 7..<9: return "Post-cortisol peak optimal feeding window. Ghrelin (hunger hormone) naturally elevated, supporting nutrient absorption."
        case 9..<11: return "4-6 hours post-temperature minimum. Peak alertness and dopamine sensitivity support complex cognitive tasks."
        case 11..<13: return "Sustained cognitive peak period. Cortisol levels remain elevated, maintaining focus and alertness."
        case 13..<15: return "Natural post-lunch adenosine accumulation causes alertness dip. Body temperature plateaus, reducing arousal."
        case 15..<17: return "Afternoon body temperature peak. Optimal cardiovascular efficiency and muscle strength for physical performance."
        case 17..<19: return "Secondary cognitive alertness window. Cortisol declining but still sufficient for learning and skill acquisition."
        case 19..<21: return "Evening transition begins. Melatonin onset approaching. Light activities support natural wind-down."
        case 21..<23: return "Melatonin production increases. Body temperature drops. Sleep pressure accumulates for optimal rest."
        case 23, 0: return "Deep sleep phase. Growth hormone release peaks. Cellular repair and memory consolidation active."
        case 1..<3: return "Deepest sleep stage. Liver detoxification active. Lowest body temperature of circadian cycle."
        case 3..<5: return "REM sleep predominates. Breathing regulation critical. Preparing for natural circadian temperature rise."
        default: return "Circadian rhythm transition period. Energy levels adjusting based on your personal patterns."
        }
    }

    private func getTCMInfo(for hour: Int) -> (organName: String, phaseName: String, character: String, description: String, hubermanContext: String, keyActions: [String], energyLevel: String) {
        switch hour {
        case 5..<7: return (
            "Large Intestine", 
            "大肠经 - Elimination", 
            "大", 
            "Elimination and morning preparation. Clear your mind and body.",
            "Temperature minimum, critical circadian reset window",
            ["Get 10-30 minutes outdoor light exposure", "Hydrate with warm water (16-32oz)", "Natural elimination and gentle awakening"],
            "Medium-Low"
        )
        case 7..<9: return (
            "Stomach", 
            "胃经 - Digestion", 
            "胃", 
            "Best time for breakfast and digestion. Nourish your body.",
            "Post-cortisol peak optimal feeding window",
            ["Largest meal of the day (30-40% daily calories)", "High protein (25-40g) + vegetables + healthy fats", "Warm, cooked foods preferred", "First caffeine intake acceptable now"],
            "Medium"
        )
        case 9..<11: return (
            "Spleen", 
            "脾经 - Peak Performance", 
            "脾", 
            "Peak mental clarity and focus. Ideal for deep work and learning.",
            "4-6 hours post-temperature minimum",
            ["Most challenging cognitive tasks", "Creative work and problem-solving", "Important decisions and strategic thinking", "Protect this time block ruthlessly"],
            "HIGH"
        )
        case 11..<13: return (
            "Heart", 
            "心经 - Social Connection", 
            "心", 
            "Heart energy peaks, good for meetings and social interactions.",
            "Sustained cognitive peak period",
            ["Administrative tasks and planning", "Collaborative work and meetings", "Social interaction and conversation", "Avoid heavy decision-making"],
            "High"
        )
        case 13..<15: return (
            "Small Intestine", 
            "小肠经 - Absorption", 
            "小", 
            "Time for lunch and light activity. Focus on nutrient absorption.",
            "Natural post-lunch alertness dip",
            ["Moderate meal (20-30% daily calories)", "NSDR (Non-Sleep Deep Rest) 10-20 minutes", "Light meditation or quiet time", "Avoid important decisions"],
            "Medium-Low"
        )
        case 15..<17: return (
            "Bladder", 
            "膀胱经 - Exercise Peak", 
            "膀", 
            "Optimal for deep work and study. Focus and concentration are high.",
            "Afternoon body temperature peak",
            ["Most intense physical activity of the day", "Cardio, strength training, or sports", "Peak coordination and power output", "Hydrate well during and after"],
            "HIGH"
        )
        case 17..<19: return (
            "Kidney", 
            "肾经 - Learning", 
            "肾", 
            "Wind down and prepare for evening. Conserve energy.",
            "Secondary cognitive alertness window",
            ["Skill practice and learning new material", "Study sessions or training", "Reflection and planning", "Knowledge consolidation"],
            "Medium-High"
        )
        case 19..<21: return (
            "Pericardium", 
            "心包经 - Social Time", 
            "心", 
            "Social time and light activities. Connect with others.",
            "Light exposure reduction begins",
            ["Family time and social connection", "Light reading or gentle activities", "Lightest meal of the day (20-25% calories)", "Begin reducing light exposure"],
            "Medium-Low"
        )
        case 21..<23: return (
            "Triple Burner", 
            "三焦经 - Sleep Prep", 
            "三", 
            "Begin sleep preparation. Relax and unwind.",
            "Critical sleep preparation window",
            ["Dim all lights (use lamps, not overhead)", "No screens or minimal blue light", "Meditation, journaling, or reading", "Cool bedroom environment"],
            "Low"
        )
        case 23, 0: return (
            "Gallbladder", 
            "胆经 - Deep Sleep", 
            "胆", 
            "Deep rest and detoxification. Important for decision making.",
            "Critical deep sleep and growth hormone release",
            ["Complete darkness and silence", "No interruptions or alarms if possible", "Cool temperature (65-68°F)", "In bed by 11:00 PM"],
            "Very Low"
        )
        case 1..<3: return (
            "Liver", 
            "肝经 - Detoxification", 
            "肝", 
            "Deep sleep and detoxification. Essential for renewal.",
            "Memory consolidation and cellular repair",
            ["Complete darkness and silence", "No interruptions or alarms if possible", "Cool temperature (65-68°F)", "Essential for emotional processing"],
            "Restoration"
        )
        case 3..<5: return (
            "Lung", 
            "肺经 - Immune Function", 
            "肺", 
            "Breathing and oxygen circulation. Often associated with waking.",
            "Final restoration cycles before temperature minimum",
            ["Complete darkness and silence", "No interruptions or alarms if possible", "Cool temperature (65-68°F)", "Immune function and respiratory regulation"],
            "Restoration"
        )
        default: return (
            "Transition", 
            "Transition Phase", 
            "转", 
            "Energy transition period. Be mindful of changes.",
            "Energy transition period",
            ["Be mindful of energy changes", "Adjust activities accordingly", "Listen to your body"],
            "Medium"
        )
        }
    }
}

struct TCMHourLabelsView: View {
    let radius: CGFloat
    let showSmartEnergy: Bool
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    var body: some View {
        ForEach(0..<24, id: \.self) { hour in
            let angle = Double(hour) * 15.0 - 90.0 // 360/24 = 15 degrees per hour, -90 to start at top
            let radians = angle * .pi / 180
            let labelRadius = radius + 40 // Position labels outside the hour circles
            
            TCMHourLabel(
                hour: hour,
                radians: radians,
                labelRadius: labelRadius,
                showSmartEnergy: showSmartEnergy,
                unifiedEnergyService: unifiedEnergyService
            )
        }
    }
}

// Helper view for individual hour label with cached energy color
private struct TCMHourLabel: View {
    let hour: Int
    let radians: Double
    let labelRadius: CGFloat
    let showSmartEnergy: Bool
    let unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService
    
    @State private var cachedEnergyColor: Color = .orange
    
    var body: some View {
        Text("\(hour)")
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(cachedEnergyColor)
            .offset(x: Foundation.cos(radians) * labelRadius,
                    y: Foundation.sin(radians) * labelRadius)
            .task(id: hour) {
                await updateEnergyColor()
            }
    }
    
    private func updateEnergyColor() async {
        // ✅ FIX: Use hour-based method to leverage cache and prevent concurrent calculations
        let color = await unifiedEnergyService.getEnergyColor(for: hour, energyDisplayMode: showSmartEnergy)
        
        await MainActor.run {
            cachedEnergyColor = color
        }
    }
}

struct TCMEnergyLegend: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Energy Levels")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                Spacer()
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
                TCMEnergyLegendItem(color: .red, label: "High")
                TCMEnergyLegendItem(color: .orange, label: "Medium-High")
                TCMEnergyLegendItem(color: .yellow, label: "Medium")
                TCMEnergyLegendItem(color: .cyan, label: "Medium-Low")
                TCMEnergyLegendItem(color: .blue, label: "Low")
                TCMEnergyLegendItem(color: .blue.opacity(0.7), label: "Very Low")
                TCMEnergyLegendItem(color: .purple.opacity(0.5), label: "Sleep")
            }
        }
        .font(.caption2)
    }
}

struct TCMEnergyLegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            Spacer()
        }
    }
}



struct TCMLegendItem: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct ActivityTypeSelector: View {
    @Binding var selectedType: ActivityType

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Select Activity Type")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.primary)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach([ActivityType.deepWork, .physical, .learning, .administrative, .social, .recovery], id: \.self) { activity in
                    ActivityTypeButton(
                        activityType: activity,
                        isSelected: selectedType == activity
                    ) {
                        selectedType = activity
                        HapticManager.shared.impact(style: .light)
                    }
                }
            }
        }
    }
}

// MARK: - Sun-Based Components

struct SunBasedBackgroundCircle: View {
    let sunrise: Date?
    let sunset: Date?
    let currentTime: Date
    let clockRadius: CGFloat

    var body: some View {
        ZStack {
            // Base circle stroke
            Circle()
                .stroke(Color.gray.opacity(0.1), lineWidth: 2)

            // Day/Night background sectors
            if let sunrise = sunrise, let sunset = sunset {
                DayNightBackgroundSectors(
                    sunrise: sunrise,
                    sunset: sunset,
                    clockRadius: clockRadius
                )
            }
        }
    }
}

struct DayNightBackgroundSectors: View {
    let sunrise: Date
    let sunset: Date
    let clockRadius: CGFloat
    
    var body: some View {
        let calendar = Calendar.current
        let sunriseHour = calendar.component(.hour, from: sunrise)
        let sunriseMinute = calendar.component(.minute, from: sunrise)
        let sunsetHour = calendar.component(.hour, from: sunset)
        let sunsetMinute = calendar.component(.minute, from: sunset)
        
        // Calculate angles for sunrise and sunset
        let sunriseAngle = (Double(sunriseHour) + Double(sunriseMinute) / 60.0) * 15 - 90
        let sunsetAngle = (Double(sunsetHour) + Double(sunsetMinute) / 60.0) * 15 - 90
        
        ZStack {
            // Day sector (light blue)
            if sunriseAngle < sunsetAngle {
                // Normal case: sunrise before sunset
                DaySector(
                    startAngle: sunriseAngle,
                    endAngle: sunsetAngle,
                    clockRadius: clockRadius
                )
            } else {
                // Sunset crosses midnight
                DaySector(
                    startAngle: sunriseAngle,
                    endAngle: 360 - 90, // End at top of circle
                    clockRadius: clockRadius
                )
                DaySector(
                    startAngle: -90, // Start at top of circle
                    endAngle: sunsetAngle,
                    clockRadius: clockRadius
                )
            }
        }
    }
}

struct DaySector: View {
    let startAngle: Double
    let endAngle: Double
    let clockRadius: CGFloat
    
    var body: some View {
        Path { path in
            let center = CGPoint(x: clockRadius, y: clockRadius)
            let radius = clockRadius - 10 // Inner radius for the background
            
            path.move(to: center)
            path.addArc(
                center: center,
                radius: radius,
                startAngle: .degrees(startAngle),
                endAngle: .degrees(endAngle),
                clockwise: false
            )
            path.closeSubpath()
        }
        .fill(Color.accentColor.opacity(0.2)) // Light blue for daytime
    }
}

struct SunriseSunsetMarkers: View {
    let sunrise: Date
    let sunset: Date
    let clockRadius: CGFloat
    
    var body: some View {
        ZStack {
            // Sunrise marker
            SunriseMarker(
                time: sunrise,
                clockRadius: clockRadius
            )
            
            // Sunset marker
            SunsetMarker(
                time: sunset,
                clockRadius: clockRadius
            )
        }
    }
}

struct SunriseMarker: View {
    let time: Date
    let clockRadius: CGFloat
    
    var body: some View {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)
        let angle = (Double(hour) + Double(minute) / 60.0) * 15 - 90
        
        ZStack {
            // Sunrise icon
            Image(systemName: "sunrise.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.orange)
                .offset(x: cos(angle * .pi / 180) * (clockRadius + 20), y: sin(angle * .pi / 180) * (clockRadius + 20))
            
            // Connecting line
            Rectangle()
                .fill(Color.orange.opacity(0.6))
                .frame(width: 2, height: 15)
                .offset(x: cos(angle * .pi / 180) * (clockRadius + 10), y: sin(angle * .pi / 180) * (clockRadius + 10))
        }
    }
}

struct SunsetMarker: View {
    let time: Date
    let clockRadius: CGFloat
    
    var body: some View {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let minute = calendar.component(.minute, from: time)
        let angle = (Double(hour) + Double(minute) / 60.0) * 15 - 90
        
        ZStack {
            // Sunset icon
            Image(systemName: "sunset.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.purple)
                .offset(x: cos(angle * .pi / 180) * (clockRadius + 20), y: sin(angle * .pi / 180) * (clockRadius + 20))
            
            // Connecting line
            Rectangle()
                .fill(Color.purple.opacity(0.6))
                .frame(width: 2, height: 15)
                .offset(x: cos(angle * .pi / 180) * (clockRadius + 10), y: sin(angle * .pi / 180) * (clockRadius + 10))
        }
    }
}



// MARK: - Smart Energy Helper Functions

