import SwiftUI
import Foundation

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
                TCMClockHandPath(radius: radius, lengthRatio: 0.40, width: 6, color: getCurrentHourEnergyColor(hour: hour), angle: angleForHour(hour: hour, minute: minute))
                // Minute hand (分针) - black color
                TCMClockHandPath(radius: radius, lengthRatio: 0.65, width: 4, color: .black, angle: angleForMinute(minute: minute, second: second))
                // Second hand (秒针) - light grey color
                TCMSecondHandPath(radius: radius, lengthRatio: 0.85, color: .gray.opacity(0.6), angle: angleForSecond(second: second))
                Circle()
                    .fill(Color.primaryRed)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.25), radius: 2)
            }
            .frame(width: size, height: size)
        }
        .frame(width: clockRadius * 2, height: clockRadius * 2)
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
    
    // Get energy color for current hour
    private func getCurrentHourEnergyColor(hour: Int) -> Color {
        if showSmartEnergy {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return getEnergyColor(for: energyLevel)
        }
    }
    
    
    // Get energy color for energy level - Thermal scale system
    private func getEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .gray
        }
    }

    // Get smart energy color for score - Thermal scale system
    private func getSmartEnergyColor(for score: Double) -> Color {
        switch score {
        case 0..<1.5: return .blue.opacity(0.7)      // Very Low - Cold
        case 1.5..<2.5: return .blue                 // Low - Cool
        case 2.5..<3.5: return .cyan                 // Medium-Low - Cool-neutral
        case 3.5..<4.5: return .yellow               // Medium - Warm-neutral
        case 4.5..<5.5: return .orange               // Medium-High - Warm
        case 5.5...6.0: return .red                  // High - Hot
        default: return .yellow                      // Default to Medium
        }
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
    
    var body: some View {
        let angle = Double(hour) * 15 - 90 // 360/24 = 15 degrees per hour, -90 to start at top
        let radius: CGFloat = 120
        let isCurrentHour = Calendar.current.component(.hour, from: currentTime) == hour
        let isSelected = selectedHour == hour
        let energyLevel: String = showSmartEnergy ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        let displayColor: Color = showSmartEnergy ?
            getSmartEnergyColor(for: focusBlockManager.getUserEnergyScore(for: hour)) :
            getEnergyColor(for: energyLevel)
        let tcmInfo = getTCMInfo(for: hour)

        VStack {
            ZStack {
                // Background circle with energy-based color
                Circle()
                    .fill(displayColor.opacity(0.9))
                    .frame(width: frameSize, height: frameSize)

                // Chinese character for TCM phase
                Text(tcmInfo.character)
                    .font(.system(size: chineseFontSize, weight: isCurrentHour ? .bold : .medium))
                    .foregroundColor(.white)

                // Performance score indicator (when in scheduling mode)
                if schedulingMode {
                    let performanceScore = getPerformanceScore(for: hour, activity: potentialActivity)
                    Text(performanceScore > 0 ? "\(Int(performanceScore))%" : "")
                        .font(.system(size: 6, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                        .offset(y: frameSize / 2 - 8)
                }
            }
            .shadow(color: isCurrentHour ? .primaryRed.opacity(0.5) : .clear, radius: 6)
            .scaleEffect(isSelected ? 1.2 : (isCurrentHour ? 1.1 : 1.0))
            .animation(.spring(response: 0.3), value: isSelected)
        }
        .offset(x: Foundation.cos(angle * .pi / 180) * radius, y: Foundation.sin(angle * .pi / 180) * radius)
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

    private func getEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .secondary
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
        case .meal: return 3.0          // Medium-low energy
        case .creative: return 6.0      // High energy for creativity
        }
    }

    private func getTCMInfo(for hour: Int) -> (character: String, name: String, description: String) {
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
}

struct TCMHourDetailView: View {
    let hour: Int
    let currentTime: Date
    let potentialActivity: ActivityType
    let schedulingMode: Bool
    let showSmartEnergy: Bool
    let focusBlockManager: FocusBlockManager

    var body: some View {
        let tcmInfo = getTCMInfo(for: hour)

        let energyLevel: String = {
            if showSmartEnergy {
                let focusType = ActivityTypeMapper.focusType(for: potentialActivity)
                let personalScore = focusBlockManager.getUserActivityEnergyScore(for: focusType, hour: hour)
                return convertEnergyScoreToLevel(personalScore)
            } else {
                return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            }
        }()

        let energyColor: Color = {
            if showSmartEnergy {
                let focusType = ActivityTypeMapper.focusType(for: potentialActivity)
                let personalScore = focusBlockManager.getUserActivityEnergyScore(for: focusType, hour: hour)
                return getSmartEnergyColor(for: personalScore)
            } else {
                return .primaryRed
            }
        }()

        let performanceScore = getPerformanceScore(for: hour, activity: potentialActivity)
        
        VStack(spacing: 16) {
            // Hour summary with Chinese character
            HStack {
                // Chinese character circle
                ZStack {
                    Circle()
                        .fill(showSmartEnergy ? energyColor : Color.primaryRed)
                        .frame(width: 50, height: 50)

                    Text(showSmartEnergy ? "S" : tcmInfo.character)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(showSmartEnergy ? "\(hour):00 - Smart Energy" : "\(hour):00 - \(tcmInfo.organName)")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(showSmartEnergy ? "\(energyLevel) Energy" : "\(tcmInfo.energyLevel) Energy • \(tcmInfo.phaseName)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if schedulingMode {
                    VStack(spacing: 4) {
                        Text("\(Int(performanceScore))%")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(getPerformanceColor(score: performanceScore))
                        
                        Text("Performance")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(getPerformanceColor(score: performanceScore).opacity(0.1))
                    .cornerRadius(8)
                }
            }

            // Description section
            if showSmartEnergy {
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

                    Text("Based on your smart energy analysis and activity history, your energy level at \(hour):00 is predicted to be \(energyLevel.lowercased()). This assessment uses AI to analyze your individual circadian rhythm and past performance data.")
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(energyColor.opacity(0.05))
                .cornerRadius(8)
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
                .background(Color.blue.opacity(0.05))
                .cornerRadius(8)

                // Key Actions
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "checkmark.circle")
                            .foregroundColor(.green)
                            .font(.caption)
                        Text("Key Actions")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.green)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(tcmInfo.keyActions, id: \.self) { action in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundColor(.green)
                                    .font(.caption)
                                Text(action)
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

        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primaryRed.opacity(0.2), lineWidth: 1)
        )
    }
    
    private func getPerformanceColor(score: Double) -> Color {
        if score >= 80 { return .green }
        if score >= 60 { return .orange }
        return .red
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
        case .meal: return 3.0          // Medium-low energy
        case .creative: return 6.0      // High energy for creativity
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
    
    var body: some View {
        ForEach(0..<24, id: \.self) { hour in
            let angle = Double(hour) * 15.0 - 90.0 // 360/24 = 15 degrees per hour, -90 to start at top
            let radians = angle * .pi / 180
            let labelRadius = radius + 40 // Position labels outside the hour circles
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let energyColor = getEnergyColor(for: energyLevel)
            
            Text("\(hour)")
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(energyColor)
                .offset(x: Foundation.cos(radians) * labelRadius,
                        y: Foundation.sin(radians) * labelRadius)
        }
    }

    private func getEnergyColor(for energyLevel: String) -> Color {
        switch energyLevel {
        case "High": return .red                    // Peak Energy - Hot
        case "Medium-High": return .orange          // High Energy - Warm
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy - Cool
        case "Very Low": return .blue.opacity(0.7)  // Very Low Energy - Cold
        default: return .secondary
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
                TCMEnergyLegendItem(color: .red, label: "Peak Energy")
                TCMEnergyLegendItem(color: .orange, label: "High Energy")
                TCMEnergyLegendItem(color: .yellow, label: "Moderate")
                TCMEnergyLegendItem(color: .cyan, label: "Medium-Low")
                TCMEnergyLegendItem(color: .blue, label: "Low Energy")
                TCMEnergyLegendItem(color: .blue.opacity(0.7), label: "Very Low")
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
                    clockRadius: 130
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
        .fill(Color.blue.opacity(0.2)) // Light blue for daytime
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

private func convertEnergyScoreToLevel(_ score: Double) -> String {
    switch score {
    case 0..<1.5: return "Very Low"
    case 1.5..<2.5: return "Low"
    case 2.5..<3.5: return "Medium-Low"
    case 3.5..<4.5: return "Medium"
    case 4.5..<5.5: return "Medium-High"
    case 5.5...6.0: return "High"
    default: return "Medium"
    }
}

private func getSmartEnergyColor(for score: Double) -> Color {
    switch score {
    case 0..<1.5: return .blue.opacity(0.7)      // Very Low - Cold
    case 1.5..<2.5: return .blue                 // Low - Cool
    case 2.5..<3.5: return .cyan                 // Medium-Low - Cool-neutral
    case 3.5..<4.5: return .yellow               // Medium - Warm-neutral
    case 4.5..<5.5: return .orange               // Medium-High - Warm
    case 5.5...6.0: return .red                  // High - Hot
    default: return .yellow                      // Default to Medium
    }
}
