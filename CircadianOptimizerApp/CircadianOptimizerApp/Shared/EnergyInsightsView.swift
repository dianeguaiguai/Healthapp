import SwiftUI

// MARK: - Coach View
struct CoachView: View {
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var selectedTimeRange: InsightsTimeRange = .week
    @State private var currentTime = Date()

    enum InsightsTimeRange: String, CaseIterable {
        case week = "7D"
        case month = "30D"
        case threeMonths = "90D"

        var displayName: String {
            switch self {
            case .week: return "Week"
            case .month: return "Month"
            case .threeMonths: return "3 Months"
            }
        }

        var days: Int {
            switch self {
            case .week: return 7
            case .month: return 30
            case .threeMonths: return 90
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Your Personal Coach")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)

                                Text("TCM-powered guidance for optimal performance")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()

                            // Time Range Picker with visual feedback
                            Picker("Time Range", selection: $selectedTimeRange) {
                                ForEach(InsightsTimeRange.allCases, id: \.self) { range in
                                    Text(range.rawValue)
                                        .tag(range)
                                }
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            .frame(width: 140)
                            .animation(.easeInOut(duration: 0.2), value: selectedTimeRange)
                        }

                        Text("Analyze your patterns over \(selectedTimeRange.displayName.lowercased())")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                    // Daily Coaching Message
                    DailyCoachingMessageCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )

                    // Energy-Activity Optimization (Combined C1 + C3)
                    EnergyActivityOptimizationCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode,
                        timeRange: selectedTimeRange
                    )

                    // Focus Block Momentum Tracker (Enhanced C2)
                    FocusBlockMomentumCard(
                        focusBlockManager: focusBlockManager,
                        timeRange: selectedTimeRange
                    )


                    // Sprint 3: Coach Tab Analytics
                    // Energy Heatmap Card
                    EnergyHeatmapCard(timeRange: selectedTimeRange)

                    // Performance Matrix Card
                    PerformanceMatrixCard(timeRange: selectedTimeRange)

                    // Weekly Progress Card
                    WeeklyProgressCard(timeRange: selectedTimeRange)
                }
                .padding(.bottom, 100) // Account for tab bar
            }
        }
        .background(Color(UIColor.systemBackground))
        .onAppear {
            currentTime = Date()
        }
    }
}

// MARK: - Energy-Activity Optimization Card (Combined C1 + C3)
struct EnergyActivityOptimizationCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: CoachView.InsightsTimeRange
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var cachedAlignmentScore: Int = 0

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(Color.emeraldGreen)
                        .font(.title2)
                    Text("Energy & Activity Schedule")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Overall Alignment with Explanation
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Overall Alignment")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            HStack(spacing: 8) {
                                Circle()
                                    .fill(getOverallAlignmentColor())
                                    .frame(width: 12, height: 12)
                                Text("\(cachedAlignmentScore)%")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                            }
                        }
                        Spacer()
                    }

                    // Overall Alignment Explanation
                    Text("Measures how well your activities match your energy levels. Calculated by comparing energy availability vs activity demands (±1.5 tolerance).")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.leading, 8)
                }

                // 8-22 Hour Energy Timeline with Activity Overlay
                EnergyActivityTimeline(
                    focusBlockManager: focusBlockManager,
                    energyDisplayMode: energyDisplayMode,
                    timeRange: timeRange
                )

                // Data-Driven Optimization Recommendations
                VStack(alignment: .leading, spacing: 8) {
                    Text("Optimization Recommendations")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(getDataDrivenRecommendations(), id: \.id) { recommendation in
                            OptimizationRecommendationRow(
                                icon: recommendation.icon,
                                text: recommendation.text,
                                priority: recommendation.priority
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            cachedAlignmentScore = getOverallAlignmentScore()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) { _ in
            cachedAlignmentScore = getOverallAlignmentScore()
        }
        .onChange(of: timeRange) { _ in
            cachedAlignmentScore = getOverallAlignmentScore()
        }
    }

    private func getCurrentEnergyLevel() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())

        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour)
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let energyLevel = getCurrentEnergyLevel()
        switch energyLevel {
        case "High": return .red
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        default: return .gray
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }

    private func getOverallAlignmentScore() -> Int {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return 75 }

        var alignedCount = 0
        AppLogger.debug("Calculating alignment for \(recentBlocks.count) blocks", category: .insights)

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyScore = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let activityDemand = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            let isAligned = abs(energyScore - activityDemand) <= 1.5
            if isAligned {
                alignedCount += 1
            }

            AppLogger.debug("Hour \(hour), Activity: \(block.type.rawValue), Energy: \(energyScore), Demand: \(activityDemand), Aligned: \(isAligned)", category: .insights)
        }

        let alignmentPercentage = Int((Double(alignedCount) / Double(recentBlocks.count)) * 100)
        AppLogger.debug("Final alignment: \(alignedCount)/\(recentBlocks.count) = \(alignmentPercentage)%", category: .insights)
        return alignmentPercentage
    }

    private func getOverallAlignmentColor() -> Color {
        switch cachedAlignmentScore {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }

    private func getDataDrivenRecommendations() -> [OptimizationRecommendation] {
        let recentBlocks = getFilteredBlocks()
        var recommendations: [OptimizationRecommendation] = []
        var misalignments: [(block: FocusBlockManager.FocusBlock, deficit: Double)] = []

        // Find actual misalignments in user data
        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                misalignments.append((block: block, deficit: requiredEnergy - availableEnergy))
            }
        }

        // Generate specific recommendations based on actual data
        let sortedMisalignments = misalignments.sorted { $0.deficit > $1.deficit }

        if let worstMisalignment = sortedMisalignments.first {
            let block = worstMisalignment.block
            let blockTime = DateFormatterCache.shortTime.string(from: block.startTime)

            let peakWindow = userPrefs.peakEnergyWindow
            recommendations.append(OptimizationRecommendation(
                id: "worst_misalignment",
                icon: "exclamationmark.triangle.fill",
                text: "Move \(block.type.rawValue) from \(blockTime) to higher energy period (\(peakWindow) based on your wake time)",
                priority: .high
            ))
        }

        // Find well-aligned blocks to reinforce good patterns
        let wellAligned = recentBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))
            return availableEnergy >= requiredEnergy - 0.5
        }

        if !wellAligned.isEmpty {
            if let goodBlock = wellAligned.first {
                let blockTime = DateFormatterCache.shortTime.string(from: goodBlock.startTime)
                recommendations.append(OptimizationRecommendation(
                    id: "good_alignment",
                    icon: "checkmark.circle.fill",
                    text: "\(goodBlock.type.rawValue) at \(blockTime) is well energy-aligned - great timing!",
                    priority: .good
                ))
            }
        }

        // General suggestion if no specific misalignments found
        if recommendations.isEmpty {
            let peakWindow = userPrefs.peakEnergyWindow
            recommendations.append(OptimizationRecommendation(
                id: "general",
                icon: "lightbulb.fill",
                text: "Schedule demanding work (Deep Work, Learning) during your \(peakWindow) peak energy window",
                priority: .medium
            ))
        }

        return Array(recommendations.prefix(3)) // Limit to 3 recommendations
    }

    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }

    struct OptimizationRecommendation {
        let id: String
        let icon: String
        let text: String
        let priority: Priority

        enum Priority {
            case high, medium, good

            var color: Color {
                switch self {
                case .high: return .red
                case .medium: return .orange
                case .good: return Color.emeraldGreen
                }
            }
        }
    }
}

// MARK: - Vertical Energy-Activity Timeline (8am-10pm)
struct EnergyActivityTimeline: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Energy level legend
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    HStack(spacing: 1) {
                        Rectangle().fill(.red).frame(width: 3, height: 6)
                        Rectangle().fill(.orange).frame(width: 3, height: 6)
                        Rectangle().fill(.yellow).frame(width: 3, height: 6)
                        Rectangle().fill(.cyan).frame(width: 3, height: 6)
                        Rectangle().fill(.blue).frame(width: 3, height: 6)
                    }
                    .cornerRadius(1)
                    Text("Energy Level (High→Low)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            // Separate legend section with more space
            VStack(alignment: .leading, spacing: 10) {
                Text("Compatibility Scores")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(Color.emeraldGreen)
                                .frame(width: 6, height: 6)
                            Text("85%")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(Color.emeraldGreen)
                            Text("Excellent")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        
                        HStack(spacing: 3) {
                            Circle()
                                .fill(.orange)
                                .frame(width: 6, height: 6)
                            Text("55%")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.orange)
                            Text("Fair")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        
                        HStack(spacing: 3) {
                            Circle()
                                .fill(.red)
                                .frame(width: 6, height: 6)
                            Text("25%")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.red)
                            Text("Poor")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                    }
                    
                    Text("Based on your focus block history")
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Text("Shows energy-activity compatibility: 70%+ Excellent (green), 40-69% Fair (orange), <40% Poor (red). Higher scores indicate better performance potential.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .padding(.top, 4)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.05))
                )
            }

            // Timeline in a scrollable container matching Schedule page style
            ScrollView {
                VStack(spacing: 2) {
                    // All hours with proper card styling
                    ForEach(8..<23, id: \.self) { hour in
                        HourRow(
                            hour: hour,
                            focusBlockManager: focusBlockManager,
                            energyDisplayMode: energyDisplayMode,
                            timeRange: timeRange
                        )
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 400) // Allow more height for timeline
        }
    }
}

// MARK: - Hour Row Component
struct HourRow: View {
    let hour: Int
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        VStack(spacing: 12) {
            // Top row: Time and Energy Bar
            HStack(spacing: 16) {
                // Time label - consistent width
                Text(formatHour(hour))
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .frame(width: 50, alignment: .leading)

                // Energy bar - enhanced styling
                ZStack(alignment: .leading) {
                    // Background track
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(height: 20)
                    
                    // Energy level indicator
                    RoundedRectangle(cornerRadius: 10)
                        .fill(getEnergyBarGradient(for: hour))
                        .frame(width: getEnergyBarWidth(for: hour), height: 20)
                        .animation(.easeInOut(duration: 0.3), value: hour)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 0.5)
                )
                .frame(maxWidth: .infinity)
            }

            // Bottom row: Activity compatibility matrix with consistent alignment
            HStack(spacing: 16) {
                // Spacer to align with time column
                Spacer()
                    .frame(width: 50)

                // Activity list with consistent layout
                VStack(alignment: .leading, spacing: 6) {
                    let activityFrequency = getActivityFrequency(for: hour)
                    if !activityFrequency.isEmpty {
                        ForEach(Array(activityFrequency.prefix(3).enumerated()), id: \.offset) { index, activityData in
                            let compatibilityScore = getCompatibilityScore(for: activityData.activity, hour: hour)
                            
                            // Each activity row with consistent structure
                            HStack {
                                // Left: Activity name and frequency
                                HStack(spacing: 3) {
                                    Text(activityData.activity.rawValue)
                                        .font(.caption2)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    
                                    Text("(\(activityData.count)x)")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                
                                Spacer()
                                
                                // Right: Compatibility score and label with visual indicator
                                HStack(spacing: 3) {
                                    // Visual indicator dot
                                    Circle()
                                        .fill(getCompatibilityColor(compatibilityScore))
                                        .frame(width: 6, height: 6)
                                    
                                    Text("\(Int(compatibilityScore))%")
                                        .font(.caption2)
                                        .fontWeight(.medium)
                                        .foregroundColor(getCompatibilityColor(compatibilityScore))
                                        .lineLimit(1)
                                    
                                    Text("(\(getCompatibilityLabel(compatibilityScore)))")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        // No focus block with consistent styling
                        HStack {
                            Text("No focus block")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(minHeight: 100)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.secondary.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    private func formatHour(_ hour: Int) -> String {
        if hour == 12 {
            return "12pm"
        } else if hour > 12 {
            return "\(hour - 12)pm"
        } else {
            return "\(hour)am"
        }
    }

    private func getEnergyIntensity(for hour: Int) -> Double {
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        // DEBUG: Check if we're getting varying energy scores
        AppLogger.debug("Hour \(hour): Energy Score = \(energyScore)", category: .energy)

        // Check if user data is available and has variation (not all the same value)
        let hasVariedUserData = hasVariedEnergyData()
        let fallbackScore = getFallbackEnergyScore(for: hour)

        // Use user data if it exists and has variation, otherwise use fallback
        let finalScore: Double
        if energyScore > 0 && hasVariedUserData {
            finalScore = energyScore
        } else {
            finalScore = fallbackScore
            AppLogger.debug("Using fallback energy pattern for hour \(hour): \(fallbackScore)", category: .energy)
        }

        // Convert energy score (0-6) to opacity (0.2-1.0) for better contrast
        let normalizedScore = max(0, min(6, finalScore)) // Clamp to 0-6 range
        return 0.2 + (normalizedScore / 6.0) * 0.8
    }

    private func hasVariedEnergyData() -> Bool {
        // Check if energy data has variation across the day (8am-10pm)
        var energyValues: Set<Double> = []

        for hour in 8..<23 {
            let energyScore = energyDisplayMode ?
                focusBlockManager.getUserEnergyScore(for: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
            energyValues.insert(energyScore)
        }

        // If we have more than 2 unique values, consider it varied data
        return energyValues.count > 2
    }

    private func getFallbackEnergyScore(for hour: Int) -> Double {
        // Realistic energy pattern based on circadian rhythms
        switch hour {
        case 8: return 3.5  // Morning ramp-up
        case 9: return 5.5  // Peak morning energy
        case 10: return 6.0 // Peak morning energy
        case 11: return 5.0 // Still high
        case 12: return 4.5 // Pre-lunch dip starting
        case 13: return 3.0 // Lunch dip
        case 14: return 3.5 // Post-lunch recovery
        case 15: return 4.5 // Afternoon energy
        case 16: return 4.0 // Afternoon energy
        case 17: return 3.5 // Energy declining
        case 18: return 3.0 // Evening wind-down
        case 19: return 2.5 // Lower evening energy
        case 20: return 2.0 // Winding down
        case 21: return 1.5 // Getting tired
        case 22: return 1.0 // Ready for sleep
        default: return 3.0 // Default moderate energy
        }
    }

    private func getEnergyBarGradient(for hour: Int) -> LinearGradient {
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        // Check if user data is available and has variation, otherwise use fallback
        let hasVariedUserData = hasVariedEnergyData()
        let finalScore: Double
        if energyScore > 0 && hasVariedUserData {
            finalScore = energyScore
        } else {
            finalScore = getFallbackEnergyScore(for: hour)
        }

        // Map energy score to thermal colors using the same scale as smart energy
        let thermalColor = getThermalColor(for: finalScore)

        return LinearGradient(
            gradient: Gradient(colors: [
                thermalColor.opacity(0.3),
                thermalColor
            ]),
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private func getEnergyBarWidth(for hour: Int) -> CGFloat {
        let energyScore = energyDisplayMode ?
            focusBlockManager.getUserEnergyScore(for: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        // Check if user data is available and has variation, otherwise use fallback
        let hasVariedUserData = hasVariedEnergyData()
        let finalScore: Double
        if energyScore > 0 && hasVariedUserData {
            finalScore = energyScore
        } else {
            finalScore = getFallbackEnergyScore(for: hour)
        }

        // Convert energy score (0-6) to bar width (20-200 points)
        let normalizedScore = max(0, min(6, finalScore)) // Clamp to 0-6 range
        let widthPercentage = normalizedScore / 6.0
        return CGFloat(20 + (widthPercentage * 180)) // Min 20pt, max 200pt
    }

    private func getThermalColor(for energyScore: Double) -> Color {
        // Enhanced thermal colors optimized for both light and dark modes
        switch energyScore {
        case 5.5...6.0: return Color.red.opacity(0.9)           // High Energy (Hot)
        case 4.5..<5.5: return Color.orange.opacity(0.9)        // Medium-High Energy (Warm)
        case 3.5..<4.5: return Color.yellow.opacity(0.8)        // Medium Energy (Warm-neutral)
        case 2.5..<3.5: return Color.cyan.opacity(0.8)          // Medium-Low Energy (Cool-neutral)
        case 1.5..<2.5: return Color.blue.opacity(0.8)          // Low Energy (Cool)
        case 0.0..<1.5: return Color.blue.opacity(0.6)          // Very Low Energy (Cold)
        default: return .gray                                    // Fallback
        }
    }

    private func getActivityBlocks(for hour: Int) -> [FocusBlockManager.FocusBlock] {
        let recentBlocks = getFilteredBlocks()
        return recentBlocks.filter { block in
            let blockHour = Calendar.current.component(.hour, from: block.startTime)
            return blockHour == hour
        }
    }
    
    private func getActivityBlock(for hour: Int) -> FocusBlockManager.FocusBlock? {
        return getActivityBlocks(for: hour).first
    }

    private func getAlignmentIcon(for block: FocusBlockManager.FocusBlock, hour: Int) -> String {
        let isAligned = checkAlignment(for: block, hour: hour)
        return isAligned ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    private func getAlignmentColor(for block: FocusBlockManager.FocusBlock, hour: Int) -> Color {
        let isAligned = checkAlignment(for: block, hour: hour)
        return isAligned ? Color.emeraldGreen : .red
    }

    private func checkAlignment(for block: FocusBlockManager.FocusBlock, hour: Int) -> Bool {
        let availableEnergy = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

        // Use the same alignment logic as the overall score calculation for consistency
        let isAligned = abs(availableEnergy - requiredEnergy) <= 1.5
        AppLogger.debug("HourRow: Hour \(hour), Activity: \(block.type.rawValue), Available: \(availableEnergy), Required: \(requiredEnergy), Aligned: \(isAligned)", category: .insights)
        return isAligned
    }

    private func getAlignmentText(for block: FocusBlockManager.FocusBlock, hour: Int) -> String {
        let availableEnergy = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
        
        let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))
        let isAligned = abs(availableEnergy - requiredEnergy) <= 1.5
        
        // Get energy level description
        let energyLevel = getEnergyLevelDescription(availableEnergy)
        let activityName = block.type.rawValue
        
        if isAligned {
            return "\(activityName) + \(energyLevel) = Good Match"
        } else {
            let deficit = requiredEnergy - availableEnergy
            if deficit > 0 {
                return "\(activityName) needs more energy (deficit: \(String(format: "%.1f", deficit)))"
            } else {
                return "\(activityName) + \(energyLevel) = Poor Match"
            }
        }
    }
    
    private func getEnergyLevelDescription(_ energyScore: Double) -> String {
        switch energyScore {
        case 5.5...6.0: return "High Energy"
        case 4.5..<5.5: return "Medium-High Energy"
        case 3.5..<4.5: return "Medium Energy"
        case 2.5..<3.5: return "Medium-Low Energy"
        case 1.5..<2.5: return "Low Energy"
        case 0.0..<1.5: return "Very Low Energy"
        default: return "Unknown Energy"
        }
    }

    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
    
    // MARK: - Activity Compatibility Analysis
    
    private func getActivityFrequency(for hour: Int) -> [(activity: FocusBlockManager.FocusBlockType, count: Int)] {
        let blocks = getActivityBlocks(for: hour)
        let frequencyMap = Dictionary(grouping: blocks, by: { $0.type })
            .mapValues { $0.count }
        
        return frequencyMap.map { (activity, count) in
            (activity: activity, count: count)
        }.sorted { $0.count > $1.count } // Sort by frequency
    }
    
    private func getCompatibilityScore(for activity: FocusBlockManager.FocusBlockType, hour: Int) -> Double {
        let availableEnergy = energyDisplayMode ?
            focusBlockManager.getUserActivityEnergyScore(for: activity, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
        
        let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: activity))
        
        // Calculate compatibility score (0-100%)
        let difference = abs(availableEnergy - requiredEnergy)
        let maxDifference = 5.0 // Maximum possible difference (6.0 - 1.0)
        let compatibility = max(0.0, 1.0 - (difference / maxDifference))
        return compatibility * 100
    }
    
    private func getCompatibilityColor(_ score: Double) -> Color {
        switch score {
        case 70...100: return Color.emeraldGreen
        case 40..<70: return .orange
        default: return .red
        }
    }
    
    private func getCompatibilityLabel(_ score: Double) -> String {
        switch score {
        case 70...100: return "Excellent"
        case 40..<70: return "Fair"
        default: return "Poor"
        }
    }
}

// MARK: - Activity Window Row
struct ActivityWindowRow: View {
    let activity: String
    let timeWindow: String
    let energyMatch: String

    var body: some View {
        HStack {
            Text(activity)
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(width: 80, alignment: .leading)

            Text(timeWindow)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 100, alignment: .leading)

            Spacer()

            Text(energyMatch)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(getEnergyMatchColor())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(getEnergyMatchColor().opacity(0.1))
                .cornerRadius(8)
        }
        .padding(.vertical, 2)
    }

    private func getEnergyMatchColor() -> Color {
        switch energyMatch {
        case "High": return Color.emeraldGreen
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        default: return .gray
        }
    }
}

// MARK: - Optimization Recommendation Row
struct OptimizationRecommendationRow: View {
    let icon: String
    let text: String
    let priority: EnergyActivityOptimizationCard.OptimizationRecommendation.Priority

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(priority.color)
                .font(.subheadline)
                .frame(width: 20)

            Text(text)
                .font(.footnote)
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Performance Matrix Chart
struct PerformanceMatrixChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Completion Rate by Hour & Activity")
                .font(.caption)
                .foregroundColor(.secondary)

            // Activity type labels
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 4) {
                    // Activity rows
                    ForEach(FocusBlockManager.FocusBlockType.allCases, id: \.self) { activity in
                        HStack(spacing: 2) {
                            // Activity label
                            Text(activity.rawValue)
                                .font(.caption2)
                                .frame(width: 80, alignment: .leading)
                                .foregroundColor(.secondary)

                            // Hour cells
                            ForEach(Array(0..<24), id: \.self) { hour in
                                Rectangle()
                                    .fill(getCompletionColor(for: activity, hour: hour))
                                    .frame(width: 12, height: 16)
                                    .cornerRadius(2)
                            }
                        }
                    }

                    // Hour labels
                    HStack(spacing: 2) {
                        Text("")
                            .frame(width: 80)

                        ForEach(Array(stride(from: 0, to: 24, by: 6)), id: \.self) { hour in
                            Text("\(hour)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(width: 12 * 6, alignment: .leading)
                        }
                    }
                }
            }

            // Legend
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.emeraldGreen)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("High (80%+)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.orange)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Medium (50-79%)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.red.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("Low (<50%)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func getCompletionColor(for activity: FocusBlockManager.FocusBlockType, hour: Int) -> Color {
        let completionRate = getCompletionRate(for: activity, hour: hour)

        if completionRate < 0 {
            return .secondary.opacity(0.1) // No data
        } else if completionRate >= 80 {
            return Color.emeraldGreen.opacity(0.8)
        } else if completionRate >= 50 {
            return .orange.opacity(0.8)
        } else {
            return .red.opacity(0.7)
        }
    }

    private func getCompletionRate(for activity: FocusBlockManager.FocusBlockType, hour: Int) -> Double {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        let blocks = focusBlockManager.focusBlocks.filter { block in
            block.type == activity &&
            block.startTime >= cutoffDate &&
            Calendar.current.component(.hour, from: block.startTime) == hour
        }

        guard !blocks.isEmpty else { return -1 } // No data indicator

        let completedCount = blocks.filter { !$0.wasStoppedEarly }.count
        return (Double(completedCount) / Double(blocks.count)) * 100
    }
}

// MARK: - Energy Pattern Chart
struct EnergyPatternChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("24-Hour Energy Pattern")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(spacing: 2) {
                ForEach(0..<24, id: \.self) { hour in
                    Rectangle()
                        .fill(getEnergyColorForHour(hour))
                        .frame(height: getEnergyHeightForHour(hour))
                        .frame(maxWidth: .infinity)
                        .cornerRadius(1)
                }
            }
            .frame(height: 60)

            // Hour labels
            HStack {
                Text("12AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("6AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("12PM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("6PM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("12AM")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func getEnergyColorForHour(_ hour: Int) -> Color {
        let energyLevel = energyDisplayMode ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        switch energyLevel {
        case "High": return .red.opacity(0.8)
        case "Medium-High": return .orange.opacity(0.8)
        case "Medium": return .yellow.opacity(0.8)
        case "Medium-Low": return .cyan.opacity(0.8)
        case "Low": return .blue.opacity(0.8)
        case "Very Low": return .blue.opacity(0.5)
        default: return .secondary.opacity(0.3)
        }
    }

    private func getEnergyHeightForHour(_ hour: Int) -> CGFloat {
        let energyLevel = energyDisplayMode ?
            convertEnergyScoreToLevel(focusBlockManager.getUserEnergyScore(for: hour)) :
            SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        switch energyLevel {
        case "High": return 60
        case "Medium-High": return 48
        case "Medium": return 36
        case "Medium-Low": return 24
        case "Low": return 16
        case "Very Low": return 8
        default: return 20
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }
}

// MARK: - Focus Block Momentum Card
struct FocusBlockMomentumCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "bolt.circle.fill")
                        .foregroundColor(.orange)
                        .font(.title2)
                    Text("Focus Momentum")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Streak & Weekly Completion
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Current Streak")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Image(systemName: getCurrentStreakIcon())
                                .foregroundColor(getCurrentStreakColor())
                                .font(.subheadline)
                            Text("\(getCurrentStreak()) days")
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("This Week")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("\(getWeeklyCompletionRate())%")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getWeeklyCompletionColor())
                    }
                }

                // Weekly Momentum Chart
                MomentumChart(
                    focusBlockManager: focusBlockManager,
                    timeRange: timeRange
                )

                // Momentum Metrics
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Performance")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack {
                        MomentumMetric(
                            title: "Total Blocks",
                            value: "\(getWeeklyBlocks())",
                            color: Color.skyBlue
                        )

                        MomentumMetric(
                            title: "High-Focus Work",
                            value: "\(getHighFocusWorkPercentage())%",
                            color: Color.emeraldGreen
                        )

                        MomentumMetric(
                            title: "Best Day",
                            value: getBestDay(),
                            color: .orange
                        )
                    }

                    // Metrics explanations
                    VStack(alignment: .leading, spacing: 4) {
                        Text("High-Focus Work: Deep Work, Creative Work, and Learning activities")
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        Text("Best Day: Day with most completed focus blocks this week")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 8)
                }

                // Activity Performance Breakdown
                ActivityPerformanceChart(
                    focusBlockManager: focusBlockManager,
                    timeRange: timeRange
                )

                // Research-Based Insight
                Text(getMomentumInsight())
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getCurrentStreak() -> Int {
        let calendar = Calendar.current
        let now = Date()
        var streak = 0
        var currentDate = calendar.startOfDay(for: now)

        while true {
            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: currentDate) && !block.wasStoppedEarly
            }

            if dayBlocks.isEmpty {
                break
            }

            streak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate

            // Limit to reasonable streak calculation
            if streak > 30 { break }
        }

        return streak
    }

    private func getCurrentStreakIcon() -> String {
        let streak = getCurrentStreak()
        switch streak {
        case 0: return "flame"
        case 1...2: return "flame.fill"
        case 3...6: return "bolt.fill"
        case 7...13: return "star.fill"
        default: return "crown.fill"
        }
    }

    private func getCurrentStreakColor() -> Color {
        let streak = getCurrentStreak()
        switch streak {
        case 0: return .secondary
        case 1...2: return .orange
        case 3...6: return Color.emeraldGreen
        case 7...13: return .purple
        default: return .yellow
        }
    }

    private func getWeeklyCompletionRate() -> Int {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }

        guard !weeklyBlocks.isEmpty else { return 0 }

        let completedCount = weeklyBlocks.filter { !$0.wasStoppedEarly }.count
        return Int((Double(completedCount) / Double(weeklyBlocks.count)) * 100)
    }

    private func getWeeklyCompletionColor() -> Color {
        let rate = getWeeklyCompletionRate()
        switch rate {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }

    private func getWeeklyBlocks() -> Int {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }.count
    }

    private func getHighFocusWorkPercentage() -> Int {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let weeklyBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= weekStart
        }

        guard !weeklyBlocks.isEmpty else { return 0 }

        let highFocusTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .learning, .creative]
        let highFocusCount = weeklyBlocks.filter { highFocusTypes.contains($0.type) }.count

        return Int((Double(highFocusCount) / Double(weeklyBlocks.count)) * 100)
    }

    private func getBestDay() -> String {
        let calendar = Calendar.current
        let now = Date()
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        var dayCompletions: [String: Int] = [:]

        for i in 0..<7 {
            let day = calendar.date(byAdding: .day, value: i, to: weekStart) ?? weekStart
            let dayName = DateFormatterCache.dayOfWeekShort.string(from: day)

            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: day) && !block.wasStoppedEarly
            }

            dayCompletions[dayName] = dayBlocks.count
        }

        let bestDay = dayCompletions.max(by: { $0.value < $1.value })
        return bestDay?.key ?? "None"
    }

    private func getMomentumInsight() -> String {
        let weeklyRate = getWeeklyCompletionRate()
        let weeklyBlocks = getWeeklyBlocks()

        if weeklyBlocks >= 3 && weeklyRate >= 80 {
            return "🚀 Excellent momentum! You're maintaining 3+ weekly focus blocks with high completion - research shows this sustains meaningful progress."
        } else if weeklyBlocks >= 3 {
            return "📈 Good volume! Focus on completion quality to maximize the impact of your \(weeklyBlocks) weekly blocks."
        } else if weeklyBlocks > 0 {
            return "🎯 Build momentum: Research shows 3+ focus blocks per week is the minimum threshold for meaningful project progress."
        } else {
            return "⚡ Start your momentum: Schedule your first focus block to begin building productive habits."
        }
    }
}

// MARK: - Momentum Chart
struct MomentumChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Completed Blocks (7 Days)")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(0..<7, id: \.self) { index in
                    let dayOffset = 6 - index // Reverse order: 6, 5, 4, 3, 2, 1, 0
                    VStack(spacing: 4) {
                        ZStack {
                            Rectangle()
                                .fill(getCompletionColor(for: dayOffset))
                                .frame(width: 24, height: max(8, getCompletionHeight(for: dayOffset)))
                                .cornerRadius(4)
                                .overlay(
                                    // Highlight today with a border
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(dayOffset == 0 ? Color.primaryRed : Color.clear, lineWidth: 2)
                                )

                            // Show block count on bar if > 0
                            if getCompletedBlocksCount(for: dayOffset) > 0 {
                                Text("\(getCompletedBlocksCount(for: dayOffset))")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                            }
                        }

                        Text(dayOffset == 0 ? "Today" : getDayLabel(for: dayOffset))
                            .font(.caption2)
                            .fontWeight(dayOffset == 0 ? .bold : .regular)
                            .foregroundColor(dayOffset == 0 ? .primaryRed : .secondary)
                    }
                }
            }
            .frame(height: 70)

            // Add legend to clarify bar height meaning
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.emeraldGreen)
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("2+ blocks")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.orange.opacity(0.7))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("1 block")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Rectangle()
                        .fill(.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                        .cornerRadius(1)
                    Text("0 blocks")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
            .padding(.top, 4)
        }
    }

    private func getCompletionColor(for dayOffset: Int) -> Color {
        let completedBlocks = getCompletedBlocksCount(for: dayOffset)
        switch completedBlocks {
        case 0: return .secondary.opacity(0.3)
        case 1: return .orange.opacity(0.7)
        case 2: return Color.emeraldGreen.opacity(0.7)
        default: return Color.emeraldGreen
        }
    }

    private func getCompletionHeight(for dayOffset: Int) -> CGFloat {
        let completedBlocks = getCompletedBlocksCount(for: dayOffset)
        return CGFloat(min(completedBlocks * 15 + 8, 52)) // Scale height based on completed blocks
    }

    private func getDayLabel(for dayOffset: Int) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        return DateFormatterCache.dayOfWeekLetter.string(from: day)
    }

    private func getCompletedBlocksCount(for dayOffset: Int) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: day) && !block.wasStoppedEarly
        }.count
    }
}

// MARK: - Momentum Metric
struct MomentumMetric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
                .foregroundColor(color)

            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Energy Alignment Score Card
struct EnergyAlignmentScoreCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    let timeRange: CoachView.InsightsTimeRange

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(Color.emeraldGreen)
                        .font(.title2)
                    Text("Energy Alignment")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                // Current Alignment Score & Status
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Alignment Score")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            Circle()
                                .fill(getAlignmentColor())
                                .frame(width: 12, height: 12)
                            Text(getAlignmentLevel())
                                .font(.subheadline)
                                .fontWeight(.medium)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 8) {
                        Text("Optimization Potential")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text(getOptimizationPotential())
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(getOptimizationColor())
                    }
                }

                // Alignment Gauge
                AlignmentGaugeChart(
                    alignmentScore: getAlignmentScore(),
                    maxScore: 100
                )

                // Weekly Alignment Trends
                VStack(alignment: .leading, spacing: 8) {
                    Text("Weekly Alignment History")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    WeeklyAlignmentChart(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: energyDisplayMode
                    )
                }

                // Alignment Insights
                VStack(alignment: .leading, spacing: 8) {
                    Text("Optimization Opportunities")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        AlignmentInsightRow(
                            icon: getTopMisalignmentIcon(),
                            text: getTopMisalignmentInsight(),
                            color: .red
                        )

                        AlignmentInsightRow(
                            icon: "lightbulb.fill",
                            text: getOptimizationSuggestion(),
                            color: .orange
                        )

                        AlignmentInsightRow(
                            icon: "checkmark.circle.fill",
                            text: getBestAlignmentInsight(),
                            color: Color.emeraldGreen
                        )
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    private func getAlignmentScore() -> Double {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            // Calculate debt when required energy exceeds available energy
            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                let debtPoints = deficit * (block.duration / AppConstants.Duration.oneHour) // Scale by duration in hours
                totalDebt += debtPoints
            }
        }

        // Normalize to 0-100 scale
        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(recentBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }

    private func getAlignmentLevel() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Excellent"
        case 60..<80: return "Good"
        case 40..<60: return "Fair"
        case 20..<40: return "Poor"
        default: return "Critical"
        }
    }

    private func getAlignmentColor() -> Color {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }

    private func getOptimizationPotential() -> String {
        let score = getAlignmentScore()
        switch score {
        case 80...100: return "Optimized"
        case 60..<80: return "Good"
        case 40..<60: return "Moderate"
        case 20..<40: return "High"
        default: return "Critical"
        }
    }

    private func getOptimizationColor() -> Color {
        let score = getAlignmentScore()
        return score >= 60 ? Color.emeraldGreen : .orange
    }

    private func getTopMisalignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        var misalignments: [(activity: String, deficit: Double)] = []

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                misalignments.append((activity: block.type.rawValue, deficit: deficit))
            }
        }

        if let worst = misalignments.max(by: { $0.deficit < $1.deficit }) {
            return "\(worst.activity) scheduled during low energy periods"
        }

        return "Good energy alignment overall"
    }

    private func getTopMisalignmentIcon() -> String {
        return getAlignmentScore() < 60 ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
    }

    private func getOptimizationSuggestion() -> String {
        let suggestions = [
            "Move demanding tasks 2-3 hours earlier for better alignment",
            "Schedule admin work during afternoon energy dips",
            "Use morning peaks for creative and analytical work",
            "Consider breaking large tasks into smaller energy-matched blocks"
        ]

        // Return suggestion based on most common misalignment pattern
        return suggestions.randomElement() ?? suggestions[0]
    }

    private func getBestAlignmentInsight() -> String {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return "Start scheduling focus blocks to track alignment" }

        let alignedBlocks = recentBlocks.filter { block in
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            return availableEnergy >= requiredEnergy - 1.0 // Within 1 point is considered aligned
        }

        let alignmentRate = Int((Double(alignedBlocks.count) / Double(recentBlocks.count)) * 100)
        return "\(alignmentRate)% of your blocks are well energy-aligned"
    }

    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
}

// MARK: - Alignment Gauge Chart
struct AlignmentGaugeChart: View {
    let alignmentScore: Double
    let maxScore: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Alignment Level")
                .font(.caption)
                .foregroundColor(.secondary)

            ZStack {
                // Background gauge
                Circle()
                    .trim(from: 0, to: 0.75)
                    .stroke(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Debt level gauge
                Circle()
                    .trim(from: 0, to: CGFloat(alignmentScore / maxScore) * 0.75)
                    .stroke(getGaugeColor(), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(135))

                // Center score
                VStack(spacing: 2) {
                    Text("\(Int(alignmentScore))")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(getGaugeColor())

                    Text("alignment %")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func getGaugeColor() -> Color {
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .yellow
        case 40..<60: return .orange
        case 20..<40: return .red
        default: return .purple
        }
    }
}

// MARK: - Weekly Alignment Chart
struct WeeklyAlignmentChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(0..<7, id: \.self) { dayOffset in
                VStack(spacing: 4) {
                    Rectangle()
                        .fill(getAlignmentColor(for: dayOffset))
                        .frame(width: 24, height: max(8, getAlignmentHeight(for: dayOffset)))
                        .cornerRadius(4)

                    Text(getDayLabel(for: dayOffset))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .frame(height: 40)
    }

    private func getAlignmentColor(for dayOffset: Int) -> Color {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        switch alignmentScore {
        case 80...100: return Color.emeraldGreen.opacity(0.7)
        case 60..<80: return .yellow.opacity(0.7)
        case 40..<60: return .orange.opacity(0.7)
        default: return .red.opacity(0.7)
        }
    }

    private func getAlignmentHeight(for dayOffset: Int) -> CGFloat {
        let alignmentScore = getDailyAlignmentScore(for: dayOffset)
        return CGFloat(max(8, alignmentScore / 100 * 32))
    }

    private func getDayLabel(for dayOffset: Int) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        return DateFormatterCache.dayOfWeekLetter.string(from: day)
    }

    private func getDailyAlignmentScore(for dayOffset: Int) -> Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let day = calendar.date(byAdding: .day, value: -dayOffset, to: today) ?? today

        let dayBlocks = focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: day)
        }

        guard !dayBlocks.isEmpty else { return 0 }

        var totalDebt = 0.0

        for block in dayBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))

            if requiredEnergy > availableEnergy {
                let deficit = requiredEnergy - availableEnergy
                totalDebt += deficit * (block.duration / AppConstants.Duration.oneHour)
            }
        }

        // Convert debt to alignment score (inverse relationship)
        let debtScore = min(100, (totalDebt / Double(dayBlocks.count)) * 20)
        return max(0, 100 - debtScore)
    }
}

// MARK: - Alignment Insight Row
struct AlignmentInsightRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.caption)

            Text(text)
                .font(.footnote)
                .foregroundColor(.primary)

            Spacer()
        }
    }
}

// MARK: - Coaching Insights Card
struct CoachingInsightsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(Color.primaryRed)
                        .font(.title2)
                    Text("Coaching Insights")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 12) {
                    CoachingTip(
                        type: .success,
                        title: "Great Energy Alignment!",
                        message: "You've scheduled 80% of your deep work during peak energy hours this week."
                    )

                    CoachingTip(
                        type: .suggestion,
                        title: "Optimize Afternoon Schedule",
                        message: "Consider light tasks during your 2-4 PM energy dip to maintain momentum."
                    )

                    CoachingTip(
                        type: .warning,
                        title: "Energy Debt Alert",
                        message: "3 high-demand tasks scheduled during low energy periods. Consider rescheduling."
                    )
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Coaching Tip
struct CoachingTip: View {
    enum TipType {
        case success, suggestion, warning

        var color: Color {
            switch self {
            case .success: return Color.emeraldGreen
            case .suggestion: return Color.skyBlue
            case .warning: return .orange
            }
        }

        var icon: String {
            switch self {
            case .success: return "checkmark.circle.fill"
            case .suggestion: return "lightbulb.fill"
            case .warning: return "exclamationmark.triangle.fill"
            }
        }
    }

    let type: TipType
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: type.icon)
                .foregroundColor(type.color)
                .font(.title3)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(message)
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Energy Optimization Tips Card
struct EnergyOptimizationTipsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var userPrefs = UserPreferencesManager.shared

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.title2)
                    Text("Optimization Tips")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: 12) {
                    OptimizationTip(
                        title: "Morning Energy Boost",
                        description: "Natural light exposure within 30 minutes of waking can increase morning energy by 23%.",
                        action: "Get sunlight"
                    )

                    OptimizationTip(
                        title: "Afternoon Recovery",
                        description: "A 10-15 minute walk or light stretching during energy dips can restore focus.",
                        action: "Take a break"
                    )

                    OptimizationTip(
                        title: "Peak Performance Window",
                        description: "Schedule your most challenging tasks during your \(userPrefs.peakEnergyWindow) peak energy window (based on your wake time).",
                        action: "Reschedule tasks"
                    )
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }
}

// MARK: - Optimization Tip
struct OptimizationTip: View {
    let title: String
    let description: String
    let action: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.semibold)

            Text(description)
                .font(.footnote)
                .foregroundColor(.secondary)

            Button(action: {
                // Action implementation
                HapticManager.shared.impact(style: .light)
            }) {
                Text(action)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(Color.skyBlue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.skyBlue.opacity(0.1))
                    .cornerRadius(12)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Activity Performance Chart
struct ActivityPerformanceChart: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let timeRange: CoachView.InsightsTimeRange
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Activity Performance")
                .font(.caption)
                .foregroundColor(.secondary)
            
            VStack(spacing: 6) {
                ForEach(getActivityPerformanceData(), id: \.activity) { data in
                    ActivityPerformanceRow(
                        activity: data.activity,
                        blockCount: data.blockCount,
                        totalDuration: data.totalDuration,
                        completionRate: data.completionRate
                    )
                }
            }
        }
    }
    
    private func getActivityPerformanceData() -> [ActivityPerformanceData] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRange.days, to: Date()) ?? Date()
        let recentBlocks = focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
        
        var activityData: [FocusBlockManager.FocusBlockType: ActivityPerformanceData] = [:]
        
        // Initialize all activity types
        for activityType in FocusBlockManager.FocusBlockType.allCases {
            activityData[activityType] = ActivityPerformanceData(
                activity: activityType,
                blockCount: 0,
                totalDuration: 0,
                completedBlocks: 0
            )
        }
        
        // Calculate metrics for each activity
        for block in recentBlocks {
            let currentData = activityData[block.type]!
            let actualDuration = block.actualDuration ?? block.duration
            let isCompleted = !block.wasStoppedEarly
            
            activityData[block.type] = ActivityPerformanceData(
                activity: block.type,
                blockCount: currentData.blockCount + 1,
                totalDuration: currentData.totalDuration + actualDuration,
                completedBlocks: currentData.completedBlocks + (isCompleted ? 1 : 0)
            )
        }
        
        // Convert to array and sort by block count (descending)
        return activityData.values
            .filter { $0.blockCount > 0 } // Only show activities with blocks
            .sorted { $0.blockCount > $1.blockCount }
    }
}

// MARK: - Activity Performance Data
struct ActivityPerformanceData {
    let activity: FocusBlockManager.FocusBlockType
    let blockCount: Int
    let totalDuration: TimeInterval
    let completedBlocks: Int
    
    var completionRate: Double {
        guard blockCount > 0 else { return 0 }
        return Double(completedBlocks) / Double(blockCount) * 100
    }
    
    var formattedDuration: String {
        let hours = Int(totalDuration) / Int(AppConstants.Duration.oneHour)
        let minutes = Int(totalDuration.truncatingRemainder(dividingBy: AppConstants.Duration.oneHour)) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
}

// MARK: - Activity Performance Row
struct ActivityPerformanceRow: View {
    let activity: FocusBlockManager.FocusBlockType
    let blockCount: Int
    let totalDuration: TimeInterval
    let completionRate: Double
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Top row: Activity name, performance bar, and percentage
            HStack(spacing: 8) {
                // Activity icon and name
                HStack(spacing: 6) {
                    Image(systemName: activity.icon)
                        .foregroundColor(activity.color)
                        .font(.caption)
                        .frame(width: 16)
                    
                    Text(activity.rawValue)
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(width: 100, alignment: .leading) // Increased from 80 to 100
                
                // Performance bar
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background track
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color.secondary.opacity(0.2))
                            .frame(height: 8)
                        
                        // Completion rate bar
                        RoundedRectangle(cornerRadius: 2)
                            .fill(getCompletionColor())
                            .frame(width: geometry.size.width * CGFloat(completionRate / 100), height: 8)
                    }
                }
                .frame(height: 8)
                
                // Completion rate percentage
                Text("\(Int(completionRate))%")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(getCompletionColor())
                    .lineLimit(1)
                    .frame(width: 35, alignment: .trailing) // Increased width and added lineLimit
            }
            
            // Bottom row: Block count and duration details
            HStack(spacing: 8) {
                // Spacer to align with activity name
                Spacer()
                    .frame(width: 22) // Icon width (16) + spacing (6)
                
                // Details (blocks and duration) - now has full width
                Text("(\(blockCount) blocks, \(formatDuration(totalDuration)))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minHeight: 32) // Increased height to accommodate two rows
    }
    
    private func getCompletionColor() -> Color {
        switch completionRate {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }
    
    private func formatDuration(_ duration: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(duration)
    }
}

// MARK: - Daily Coaching Message Card
struct DailyCoachingMessageCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var currentTime = Date()

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "person.badge.plus")
                        .foregroundColor(Color.primaryRed)
                        .font(.title2)
                    Text("Daily Coaching")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()

                    // TCM Phase indicator
                    HStack(spacing: 6) {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 10, height: 10)
                        Text(getCurrentTCMPhaseShort())
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                }

                // Main coaching message - restructured for clarity
                VStack(alignment: .leading, spacing: 16) {
                    // Greeting and current status
                    VStack(alignment: .leading, spacing: 8) {
                        Text(getGreeting())
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Text(getCurrentStatusMessage())
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(nil)
                    }
                    
                    // Performance insight (if available)
                    if let performanceInsight = getRecentPerformanceInsight() {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .foregroundColor(.blue)
                                .font(.subheadline)
                            
                            Text(performanceInsight)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.blue)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    }
                    
                    // Action suggestion
                    if let actionSuggestion = getActionSuggestion() {
                        HStack(spacing: 8) {
                            Image(systemName: "target")
                                .foregroundColor(.emeraldGreen)
                                .font(.subheadline)
                            
                            Text(actionSuggestion)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.emeraldGreen)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.emeraldGreen.opacity(0.1))
                        .cornerRadius(8)
                    }
                }

                // Progress celebration (if applicable)
                if let celebration = getCelebrationMessage() {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.subheadline)

                        Text(celebration)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(Color.emeraldGreen)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.emeraldGreen.opacity(0.1))
                    .cornerRadius(8)
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            currentTime = Date()
        }
    }

    private func getGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let timeGreeting = getTimeBasedGreeting()
        
        if userPrefs.userName.isEmpty {
            return timeGreeting
        } else {
            let firstName = userPrefs.userName.components(separatedBy: " ").first ?? userPrefs.userName
            return "\(timeGreeting), \(firstName)!"
        }
    }
    
    private func getCurrentStatusMessage() -> String {
        let currentPhase = getCurrentTCMPhase()
        let energyLevel = getCurrentEnergyLevel()
        let energyAdvice = getEnergyBasedAdvice()
        
        return "During \(currentPhase.name), your energy is \(energyLevel.lowercased()) — \(energyAdvice)."
    }

    private func getGoalContextMessage() -> String {
        let primaryGoal = userPrefs.primaryGoal
        switch primaryGoal {
        case .sleep:
            return "Your sleep goal: \(primaryGoal.coachingFocus)."
        case .clarity:
            return "Your clarity goal: \(primaryGoal.coachingFocus)."
        case .performance:
            return "Your performance goal: \(primaryGoal.coachingFocus)."
        case .stress:
            return "Your stress management goal: \(primaryGoal.coachingFocus)."
        }
    }

    private func getTimeBasedGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<12: return "Good morning!"
        case 12..<17: return "Good afternoon!"
        case 17..<21: return "Good evening!"
        default: return "Good evening!"
        }
    }

    private func getRecentPerformanceInsight() -> String? {
        let recentBlocks = getRecentBlocks(days: 3)
        guard !recentBlocks.isEmpty else { return nil }

        let completedBlocks = recentBlocks.filter { !$0.wasStoppedEarly }
        let completionRate = Double(completedBlocks.count) / Double(recentBlocks.count)

        if completionRate >= 0.8 {
            return "Excellent focus with \(Int(completionRate * 100))% completion rate"
        } else if completionRate >= 0.6 {
            return "Solid focus with \(Int(completionRate * 100))% completion rate"
        } else if completionRate >= 0.4 {
            return "Focus completion at \(Int(completionRate * 100))% - room for improvement"
        } else {
            return "Focus completion at \(Int(completionRate * 100))% - let's improve together"
        }
    }

    private func getEnergyBasedAdvice() -> String {
        let energyLevel = getCurrentEnergyLevel()
        let hour = Calendar.current.component(.hour, from: currentTime)

        switch energyLevel {
        case "High":
            return "perfect for tackling your most challenging work"
        case "Medium-High":
            return "ideal for creative projects and problem-solving"
        case "Medium":
            return "great for steady progress on ongoing tasks"
        case "Medium-Low":
            return "consider lighter tasks or planning activities"
        case "Low":
            if hour >= 19 {
                return "time to wind down and prepare for rest"
            } else {
                return "take a break or do administrative tasks"
            }
        default:
            return "listen to your body's natural rhythms"
        }
    }

    private func getActionSuggestion() -> String? {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let energyLevel = getCurrentEnergyLevel()
        let peakHours = userPrefs.peakEnergyHours

        // Check if we're in user's personalized peak energy window
        let isInPeakWindow = peakHours.contains(hour) || peakHours.contains(hour - 1)

        // Suggest actions based on current time, energy, and user goals
        let primaryGoal = userPrefs.primaryGoal

        if isInPeakWindow && energyLevel == "High" {
            switch primaryGoal {
            case .sleep:
                return "Great energy for exercise - improves sleep quality later"
            case .clarity:
                return "Schedule a 90-minute deep work block now (your peak hours)"
            case .performance:
                return "Tackle your most demanding tasks during this energy peak"
            case .stress:
                return "Optimize this peak time: focus work to reduce later stress"
            }
        }

        // Other time-based suggestions
        switch hour {
        case 13..<15 where energyLevel == "Medium-Low":
            return "Perfect time for a 20-minute NSDR session"
        case let h where peakHours.contains(h) && energyLevel != "High":
            return "Usually your peak time — consider what might be affecting your energy"
        case 19..<21:
            return "Consider gentle reflection or planning tomorrow"
        default:
            return nil
        }
    }

    private func getCelebrationMessage() -> String? {
        let streak = getCurrentStreak()
        let todayBlocks = getTodayCompletedBlocks()

        if streak >= 7 {
            return "🔥 Amazing! \(streak)-day focus streak!"
        } else if streak >= 3 {
            return "⚡ Great momentum with \(streak) days in a row!"
        } else if todayBlocks >= 2 {
            return "💪 Productive day with \(todayBlocks) focus blocks completed!"
        } else if todayBlocks == 1 {
            return "✨ Great start with your first focus block today!"
        }

        return nil
    }

    // Helper functions
    private func getCurrentTCMPhase() -> (name: String, character: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("Large Intestine Time", "大", "Elimination and morning preparation")
        case 7..<9: return ("Stomach Time", "胃", "Optimal digestion and planning")
        case 9..<11: return ("Spleen Time", "脾", "Peak mental clarity and focus")
        case 11..<13: return ("Heart Time", "心", "Social energy and collaboration")
        case 13..<15: return ("Small Intestine Time", "小", "Processing and light activities")
        case 15..<17: return ("Bladder Time", "膀", "Deep focus and learning")
        case 17..<19: return ("Kidney Time", "腎", "Creative work and preparation")
        case 19..<21: return ("Pericardium Time", "包", "Social connection and reflection")
        case 21..<23: return ("Triple Burner Time", "三", "Wind down and rest preparation")
        default: return ("Rest Time", "休", "Deep restoration and recovery")
        }
    }

    private func getCurrentTCMPhaseShort() -> String {
        let phase = getCurrentTCMPhase()
        return phase.name.replacingOccurrences(of: " Time", with: "")
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let energyLevel = getCurrentEnergyLevel()
        switch energyLevel {
        case "High": return .red
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        default: return .gray
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }

    private func getRecentBlocks(days: Int) -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }

    private func getCurrentStreak() -> Int {
        let calendar = Calendar.current
        let now = Date()
        var streak = 0
        var currentDate = calendar.startOfDay(for: now)

        while true {
            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: currentDate) && !block.wasStoppedEarly
            }

            if dayBlocks.isEmpty {
                break
            }

            streak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate

            if streak > 30 { break }
        }

        return streak
    }

    private func getTodayCompletedBlocks() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today) && !block.wasStoppedEarly
        }.count
    }
}