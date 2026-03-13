import SwiftUI


// MARK: - Energy-Activity Optimization Card (Combined C1 + C3)
struct EnergyActivityOptimizationCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool
    let timeRangeDays: Int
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
                    energyProfileManager: energyProfileManager,
                    energyScoringEngine: energyScoringEngine,
                    energyDisplayMode: energyDisplayMode,
                    timeRangeDays: timeRangeDays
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
        .onChange(of: focusBlockManager.focusBlocks.count) {
            cachedAlignmentScore = getOverallAlignmentScore()
        }
    }

    private func getCurrentEnergyLevel() -> String {
        let currentHour = Calendar.current.component(.hour, from: Date())

        if energyDisplayMode {
            let energyScore = energyScoringEngine.getUserEnergyScore(at: Date())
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
        #if DEBUG
        AppLogger.debug("Calculating alignment for \(recentBlocks.count) blocks", category: .insights)
        #endif

        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyScore = energyDisplayMode ?
                self.energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let activityDemand = SmartRecommendationEngine.getPersonalizedActivityDemand(
                for: ActivityTypeMapper.activityType(for: block.type),
                hour: hour,
                energyProfileManager: energyProfileManager
            )

            let isAligned = abs(energyScore - activityDemand) <= 1.5
            if isAligned {
                alignedCount += 1
            }

            #if DEBUG
            AppLogger.debug("Hour \(hour), Activity: \(block.type.rawValue), Energy: \(energyScore), Demand: \(activityDemand), Aligned: \(isAligned)", category: .insights)
            #endif
        }

        let alignmentPercentage = Int((Double(alignedCount) / Double(recentBlocks.count)) * 100)
        #if DEBUG
        AppLogger.debug("Final alignment: \(alignedCount)/\(recentBlocks.count) = \(alignmentPercentage)%", category: .insights)
        #endif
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
        var misalignments: [(block: FocusBlock, deficit: Double)] = []

        // Find actual misalignments in user data
        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let availableEnergy = energyDisplayMode ?
                self.energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getPersonalizedActivityDemand(
                for: ActivityTypeMapper.activityType(for: block.type),
                hour: hour,
                energyProfileManager: energyProfileManager
            )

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
                self.energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour) :
                SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

            let requiredEnergy = SmartRecommendationEngine.getPersonalizedActivityDemand(
                for: ActivityTypeMapper.activityType(for: block.type),
                hour: hour,
                energyProfileManager: energyProfileManager
            )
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

    private func getFilteredBlocks() -> [FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRangeDays, to: Date()) ?? Date()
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
    let energyProfileManager: EnergyDataManager
    let energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool
    let timeRangeDays: Int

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
                            energyProfileManager: self.energyProfileManager,
                            energyScoringEngine: self.energyScoringEngine,
                            energyDisplayMode: energyDisplayMode,
                            timeRangeDays: timeRangeDays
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
    let energyProfileManager: EnergyDataManager
    let energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool
    let timeRangeDays: Int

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
            self.energyScoringEngine.getUserEnergyScore(for: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        // DEBUG: Check if we're getting varying energy scores
        #if DEBUG
        AppLogger.debug("Hour \(hour): Energy Score = \(energyScore)", category: .energy)
        #endif

        // Check if user data is available and has variation (not all the same value)
        let hasVariedUserData = hasVariedEnergyData()
        let fallbackScore = getFallbackEnergyScore(for: hour)

        // Use user data if it exists and has variation, otherwise use fallback
        let finalScore: Double
        if energyScore > 0 && hasVariedUserData {
            finalScore = energyScore
        } else {
            finalScore = fallbackScore
            #if DEBUG
            AppLogger.debug("Using fallback energy pattern for hour \(hour): \(fallbackScore)", category: .energy)
            #endif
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
                self.energyScoringEngine.getUserEnergyScore(for: hour) :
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
            self.energyScoringEngine.getUserEnergyScore(for: hour) :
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
            self.energyScoringEngine.getUserEnergyScore(for: hour) :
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

    private func getActivityBlocks(for hour: Int) -> [FocusBlock] {
        let recentBlocks = getFilteredBlocks()
        return recentBlocks.filter { block in
            let blockHour = Calendar.current.component(.hour, from: block.startTime)
            return blockHour == hour
        }
    }
    
    private func getActivityBlock(for hour: Int) -> FocusBlock? {
        return getActivityBlocks(for: hour).first
    }

    private func getAlignmentIcon(for block: FocusBlock, hour: Int) -> String {
        let isAligned = checkAlignment(for: block, hour: hour)
        return isAligned ? "checkmark.circle.fill" : "xmark.circle.fill"
    }

    private func getAlignmentColor(for block: FocusBlock, hour: Int) -> Color {
        let isAligned = checkAlignment(for: block, hour: hour)
        return isAligned ? Color.emeraldGreen : .red
    }

    private func checkAlignment(for block: FocusBlock, hour: Int) -> Bool {
        let availableEnergy = energyDisplayMode ?
            self.energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))

        let requiredEnergy = SmartRecommendationEngine.getPersonalizedActivityDemand(
            for: ActivityTypeMapper.activityType(for: block.type),
            hour: hour,
            energyProfileManager: energyProfileManager
        )

        // Use the same alignment logic as the overall score calculation for consistency
        let isAligned = abs(availableEnergy - requiredEnergy) <= 1.5
        #if DEBUG
        AppLogger.debug("HourRow: Hour \(hour), Activity: \(block.type.rawValue), Available: \(availableEnergy), Required: \(requiredEnergy), Aligned: \(isAligned)", category: .insights)
        #endif
        return isAligned
    }

    private func getAlignmentText(for block: FocusBlock, hour: Int) -> String {
        let availableEnergy = energyDisplayMode ?
            self.energyScoringEngine.getUserActivityEnergyScore(for: block.type, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
        
        let requiredEnergy = SmartRecommendationEngine.getPersonalizedActivityDemand(
            for: ActivityTypeMapper.activityType(for: block.type),
            hour: hour,
            energyProfileManager: energyProfileManager
        )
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

    private func getFilteredBlocks() -> [FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -timeRangeDays, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
    
    // MARK: - Activity Compatibility Analysis
    
    private func getActivityFrequency(for hour: Int) -> [(activity: FocusBlockType, count: Int)] {
        let blocks = getActivityBlocks(for: hour)
        let frequencyMap = Dictionary(grouping: blocks, by: { $0.type })
            .mapValues { $0.count }
        
        return frequencyMap.map { (activity, count) in
            (activity: activity, count: count)
        }.sorted { $0.count > $1.count } // Sort by frequency
    }
    
    private func getCompatibilityScore(for activity: FocusBlockType, hour: Int) -> Double {
        let availableEnergy = energyDisplayMode ?
            self.energyScoringEngine.getUserActivityEnergyScore(for: activity, hour: hour) :
            SmartRecommendationEngine.convertEnergyLevelToScore(SmartRecommendationEngine.getTCMEnergyLevel(for: hour))
        
        let requiredEnergy = SmartRecommendationEngine.getPersonalizedActivityDemand(
            for: ActivityTypeMapper.activityType(for: activity),
            hour: hour,
            energyProfileManager: energyProfileManager
        )
        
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
