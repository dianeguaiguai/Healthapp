import SwiftUI

// MARK: - Energy Evolution Chart
/// Energy evolution visualization matching FAB timeline bar style
/// Shows energy score line with health action icons overlaid
struct EnergyEvolutionChart: View {
    @ObservedObject private var appState = AppStateStore.shared
    @StateObject private var energyService = PerformanceOptimizedUnifiedEnergyService.shared
    let energyDisplayMode: Bool
    
    @State private var hourlyScores: [Double] = []
    @State private var hourlyDataSources: [EnergyDataSource] = [] // Track historical vs predicted
    @State private var healthData: HealthData = .empty
    @State private var isLoading = true
    @State private var currentTime = Date()
    
    // Enhanced y-axis range for better contrast (2-6 instead of 1-6)
    private let minScore: Double = 2.0
    private let maxScore: Double = 6.0
    private var scoreRange: Double { maxScore - minScore }
    
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    // Optional recovery tracking service and focus block manager (for exercise data)
    var recoveryTrackingService: RecoveryTrackingService? = nil
    var focusBlockManager: FocusBlockManager? = nil
    
    // Binding to show playback overlay
    @Binding var showPlayback: Bool
    
    // Time markers matching FAB timeline (12a, 6a, 12p, 6p)
    private let labelHours = [0, 6, 12, 18]
    
    var body: some View {
        HStack(spacing: 12) {
            // Energy icon on left (matching FAB style)
            energyIcon
            
            // Timeline section on right
            timelineSection
        }
        .padding(12)
        .background(cardBackground)
        .onAppear {
            currentTime = Date()
            updateHealthData()
            loadHourlyScores()
        }
        .onReceive(NotificationCenter.default.publisher(for: .energyStateUpdated)) { _ in
            loadHourlyScores()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("SleepDataUpdated"))) { _ in
            // Refresh when sleep data is updated (manual entry or HealthKit)
            updateHealthData()
            loadHourlyScores()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            let newHour = Calendar.current.component(.hour, from: time)
            let oldHour = Calendar.current.component(.hour, from: currentTime)
            currentTime = time
            updateHealthData()
            // Reload scores when hour changes
            if newHour != oldHour {
                loadHourlyScores()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RecoverySessionStarted"))) { _ in
            // ✅ FIX: Refresh health data when recovery session starts
            updateHealthData()
        }
    }
    
    // MARK: - Energy Icon (Matching FAB Style)
    private var energyIcon: some View {
        ZStack {
            // White circle with shadow (matching FAB icon style)
            Circle()
                .fill(Color.white)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            // Energy icon (lightning bolt)
            Image(systemName: "bolt.fill")
                .font(.title2)
                .foregroundColor(.blue)
        }
    }
    
    // MARK: - Timeline Section
    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Label and Play Button
            HStack {
                Text("Energy Evolution")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Spacer()
                
                // Play button
                Button(action: {
                    // Show playback overlay
                    showPlayback = true
                }) {
                    Image(systemName: "play.circle.fill")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
            }
            
            // Timeline bar with energy line and activity icons
            VStack(spacing: 0) {
                // Timeline bar - doubled height for less crowded display
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background (matching FAB timeline)
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.15))
                            .frame(height: 64)
                        
                        // Background fill areas (historical vs predicted)
                        if !hourlyScores.isEmpty && !hourlyDataSources.isEmpty {
                            backgroundFillAreas(width: geometry.size.width, height: 64)
                        }
                        
                        // Energy score line
                        if !hourlyScores.isEmpty {
                            energyLine(width: geometry.size.width, height: 64)
                        }
                        
                        // Activity icons overlaid on energy line
                        activityIcons(width: geometry.size.width, height: 64)
                        
                        // Current time indicator (playhead) - matching FAB style
                        currentTimeIndicator(width: geometry.size.width)
                    }
                }
                .frame(height: 64) // Doubled from 32 to 64 for less crowded display
                
                // Hour labels positioned OUTSIDE the bar, below it (matching FAB timeline)
                hourLabels
            }
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Card Background (Matching FAB Style)
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color.white.opacity(0.1))
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(.ultraThinMaterial)
            )
    }
    
    // MARK: - Background Fill Areas
    private func backgroundFillAreas(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Draw separate fills for each hour segment with different colors
            ForEach(0..<24, id: \.self) { (hour: Int) in
                backgroundFillForHour(hour: hour, width: width, height: height)
            }
        }
    }
    
    @ViewBuilder
    private func backgroundFillForHour(hour: Int, width: CGFloat, height: CGFloat) -> some View {
        if hour < hourlyScores.count && hour < hourlyDataSources.count {
            let score = hourlyScores[hour]
            let dataSource = hourlyDataSources[hour]
            let nextHour = hour + 1
            let nextScore = nextHour < hourlyScores.count ? hourlyScores[nextHour] : score
            
            // Calculate x positions
            let x1 = width * CGFloat(hour) / 24.0
            let x2 = width * CGFloat(nextHour) / 24.0
            
            // Calculate y positions using enhanced range
            let clampedScore = max(minScore, min(maxScore, score))
            let clampedNextScore = max(minScore, min(maxScore, nextScore))
            let normalizedScore = (clampedScore - minScore) / scoreRange
            let normalizedNextScore = (clampedNextScore - minScore) / scoreRange
            let y1 = height - (height * CGFloat(normalizedScore))
            let y2 = height - (height * CGFloat(normalizedNextScore))
            
            // Choose color based on data source
            let fillColor = getFillColor(for: dataSource)
            
            // Draw filled area under the line
            Path { path in
                path.move(to: CGPoint(x: x1, y: height))
                path.addLine(to: CGPoint(x: x1, y: y1))
                path.addLine(to: CGPoint(x: x2, y: y2))
                path.addLine(to: CGPoint(x: x2, y: height))
                path.closeSubpath()
            }
            .fill(fillColor)
        } else {
            EmptyView()
        }
    }
    
    private func getFillColor(for dataSource: EnergyDataSource) -> Color {
        switch dataSource {
        case .historical:
            return Color.blue.opacity(0.2) // Solid blue for historical
        case .current:
            return Color.blue.opacity(0.15) // Medium opacity for current
        case .predicted:
            return Color.gray.opacity(0.1) // Light gray for predictions
        }
    }
    
    // MARK: - Energy Line
    private func energyLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Draw historical/current line (solid blue)
            Path { path in
                guard hourlyScores.count >= 2 && !hourlyDataSources.isEmpty else { return }
                
                // Find where predicted data starts
                guard let firstPredictedIndex = hourlyDataSources.firstIndex(where: { $0 == .predicted }) else {
                    // No predicted data - draw full line as solid
                    let allPoints = hourlyScores.enumerated().map { index, score in
                        let x = width * CGFloat(index) / 24.0
                        let clampedScore = max(minScore, min(maxScore, score))
                        let normalizedScore = (clampedScore - minScore) / scoreRange
                        let y = height - (height * CGFloat(normalizedScore))
                        return CGPoint(x: x, y: y)
                    }
                    if allPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: allPoints, segments: 20)
                    }
                    return
                }
                
                // Draw solid line up to first predicted hour
                if firstPredictedIndex > 0 {
                    let solidPoints = hourlyScores[0..<firstPredictedIndex].enumerated().map { offset, score in
                        let x = width * CGFloat(offset) / 24.0
                        let clampedScore = max(minScore, min(maxScore, score))
                        let normalizedScore = (clampedScore - minScore) / scoreRange
                        let y = height - (height * CGFloat(normalizedScore))
                        return CGPoint(x: x, y: y)
                    }
                    if solidPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: Array(solidPoints), segments: 20)
                    }
                }
            }
            .stroke(Color.blue, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            
            // Draw predicted line (dotted gray)
            if hourlyDataSources.contains(.predicted) {
                Path { path in
                    guard hourlyScores.count >= 2 else { return }
                    
                    // Find first predicted hour
                    guard let firstPredictedIndex = hourlyDataSources.firstIndex(where: { $0 == .predicted }) else { return }
                    
                    // Draw from first predicted hour to end
                    let predictedPoints = hourlyScores[firstPredictedIndex...].enumerated().map { offset, score in
                        let hour = firstPredictedIndex + offset
                        let x = width * CGFloat(hour) / 24.0
                        let clampedScore = max(minScore, min(maxScore, score))
                        let normalizedScore = (clampedScore - minScore) / scoreRange
                        let y = height - (height * CGFloat(normalizedScore))
                        return CGPoint(x: x, y: y)
                    }
                    
                    if predictedPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: Array(predictedPoints), segments: 20)
                    }
                }
                .stroke(Color.gray, style: StrokeStyle(
                    lineWidth: 2.5,
                    lineCap: .round,
                    lineJoin: .round,
                    dash: [5, 5]  // Dotted line pattern
                ))
            }
        }
    }
    
    // MARK: - Activity Icons Overlaid on Energy Line
    private func activityIcons(width: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geometry in
            ForEach(0..<24, id: \.self) { hour in
                // Check all action types for this hour (including focus blocks)
                let actionTypes: [ActionType] = [.water, .meals, .coffee, .exercise, .sleep, .light, .recovery, .focus]
                
                    ForEach(actionTypes, id: \.self) { actionType in
                        if hasActivity(for: actionType, hour: hour) {
                            // Get energy score for this hour to position icon on the line
                            let energyScore = hour < hourlyScores.count ? hourlyScores[hour] : 0.0
                            // Use same enhanced y-axis range as energy line for consistency
                            let clampedScore = max(minScore, min(maxScore, energyScore))
                            let normalizedScore = (clampedScore - minScore) / scoreRange
                            let yPosition = height - (height * CGFloat(normalizedScore))
                        
                        // Get emoji for this action type
                        let emoji = getEmojiForAction(actionType, hour: hour)
                        
                        Text(emoji)
                            .font(.system(size: 16))
                            .position(
                                x: geometry.size.width * (CGFloat(hour) + 0.5) / 24,
                                y: yPosition
                            )
                    }
                }
            }
        }
    }
    
    // MARK: - Check if activity exists for hour
    private func hasActivity(for type: ActionType, hour: Int) -> Bool {
        guard hour >= 0 && hour < 24 else { return false }
        
        switch type {
        case .water:
            return healthData.water[hour] > 0
        case .meals:
            return healthData.meals[hour] > 0
        case .coffee:
            return healthData.coffee[hour] > 0
        case .exercise:
            // ✅ FIX: Only show exercise icon at the START hour of the workout
            // This prevents multiple icons when exercise spans multiple hours
            let healthKitManager = HealthKitManager.shared
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            
            // Check if this is the start hour of today's workout
            if let workoutStart = healthKitManager.todayWorkoutStartTime,
               calendar.isDate(workoutStart, inSameDayAs: today) {
                let startHour = calendar.component(.hour, from: workoutStart)
                // Only show icon at the start hour, not for every hour with exercise minutes
                return hour == startHour && healthData.exercise[hour] > 0
            }
            
            // Fallback: If no workout start time, check if this is the first hour with exercise
            // This handles edge cases where workout start time might not be available
            if healthData.exercise[hour] > 0 {
                // Check if this is the first hour with exercise (to avoid multiple icons)
                for checkHour in 0..<hour {
                    if healthData.exercise[checkHour] > 0 {
                        return false // Not the first hour with exercise
                    }
                }
                return true // This is the first hour with exercise
            }
            
            return false
        case .sleep:
            return healthData.sleep[hour] > 0
        case .light:
            // ✅ FIX: Only show light icon at the START hour of the light exposure session
            // This prevents multiple icons when light exposure spans multiple hours
            let insightsManager = LightExposureInsightsManager.shared
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            
            // Check if this is the start hour of today's light exposure
            if let todaysRecord = insightsManager.todaysRecord,
               let lightStart = todaysRecord.exposure.morningLightTimestamp,
               calendar.isDate(lightStart, inSameDayAs: today) {
                let startHour = calendar.component(.hour, from: lightStart)
                // Only show icon at the start hour, not for every hour with light minutes
                return hour == startHour && healthData.light[hour] > 0
            }
            
            // Fallback: If no light start time, check if this is the first hour with light
            // This handles edge cases where light start time might not be available
            if healthData.light[hour] > 0 {
                // Check if this is the first hour with light (to avoid multiple icons)
                for checkHour in 0..<hour {
                    if healthData.light[checkHour] > 0 {
                        return false // Not the first hour with light
                    }
                }
                return true // This is the first hour with light
            }
            
            return false
        case .recovery:
            // ✅ FIX: Only show recovery icon at the first hour with recovery data
            // This prevents multiple icons when recovery spans multiple hours
            if healthData.recovery[hour] > 0 {
                // Check if this is the first hour with recovery (to avoid multiple icons)
                for checkHour in 0..<hour {
                    if healthData.recovery[checkHour] > 0 {
                        return false // Not the first hour with recovery
                    }
                }
                return true // This is the first hour with recovery
            }
            return false
        case .movement:
            return healthData.movement[hour] > 0
        case .focus:
            return healthData.focus[hour] > 0
        }
    }
    
    // MARK: - Get Emoji for Action Type
    private func getEmojiForAction(_ type: ActionType, hour: Int) -> String {
        // For meals, get the actual meal quality emoji from meal entries
        if type == .meals {
            let mealTrackingManager = MealTrackingManager.shared
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            
            // Get meals for this hour
            let hourMeals = mealTrackingManager.todaysMeals.filter { meal in
                calendar.isDate(meal.timestamp, inSameDayAs: today) &&
                calendar.component(.hour, from: meal.timestamp) == hour
            }
            
            // Get the most recent meal's quality emoji
            if let latestMeal = hourMeals.sorted(by: { $0.timestamp > $1.timestamp }).first {
                let mealQuality = MealQualityLevel(rawValue: latestMeal.mealQuality)
                return mealQuality?.emoji ?? type.emoji
            }
        }
        
        // For other types, use the default emoji
        return type.emoji
    }
    
    // MARK: - Current Time Indicator (Enhanced Ticker)
    @ViewBuilder
    private func currentTimeIndicator(width: CGFloat) -> some View {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        let hourFraction = Double(hour) + Double(minute) / 60.0
        
        VStack(spacing: 0) {
            // Enhanced white circle at top of ticker
            Circle()
                .fill(Color.white)
                .frame(width: 10, height: 10)
                .shadow(color: .black.opacity(0.3), radius: 3, x: 0, y: 2)
                .overlay(
                    Circle()
                        .stroke(Color.blue, lineWidth: 2)
                )
                .offset(y: -3)
            
            // Enhanced vertical ticker line extending full height
            Rectangle()
                .fill(Color.white)
                .frame(width: 3, height: 64) // Full height of chart
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 0)
        }
        .offset(x: width * CGFloat(hourFraction) / 24 - 1.5, y: 0)
    }
    
    // MARK: - Hour Labels (Matching FAB Timeline)
    private var hourLabels: some View {
        GeometryReader { geometry in
            // Show key hour labels: 12a, 6a, 12p, 6p - positioned below the bar
            ForEach(labelHours, id: \.self) { hour in
                Text(formatHourLabel(hour))
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .offset(x: geometry.size.width * CGFloat(hour) / 24 - 8, y: 0)
            }
        }
        .frame(height: 16)
    }
    
    /// Format hour label to match FAB timeline format (12a, 6a, 12p, 6p)
    private func formatHourLabel(_ hour: Int) -> String {
        let period = hour >= 12 ? "p" : "a"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
    
    // MARK: - Catmull-Rom Spline Interpolation
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int) {
        guard points.count >= 2 else { return }
        
        // Start at first point
        path.move(to: points[0])
        
        // For each segment between points, create smooth curve
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            // Create smooth curve between p1 and p2
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                let point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    /// Catmull-Rom spline interpolation formula
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        // Catmull-Rom basis matrix coefficients
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        // Interpolated point
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
    
    // MARK: - Update Health Data
    private func updateHealthData() {
        healthData = HealthDataAdapter.shared.generateTodayHealthData(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager,
            filterSleepForChart: true  // Use filtered version (only today's hours)
        )
    }
    
    // MARK: - Data Loading with Historical Storage and Prediction
    private func loadHourlyScores() {
        Task {
            isLoading = true
            var scores: [Double] = []
            var dataSources: [EnergyDataSource] = []
            
            let calendar = Calendar.current
            let now = Date()
            let currentHour = calendar.component(.hour, from: now)
            let today = calendar.startOfDay(for: now)
            
            // Get historical scores for today
            let historicalManager = HistoricalEnergyScoreManager.shared
            let todayHistoricalScores = historicalManager.getScores(for: today)
            
            // Get energy scoring engine for predictions
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            
            // Get scores for each hour of the day (0-23)
            for hour in 0..<24 {
                let energyScore: Double
                let dataSource: EnergyDataSource
                
                // Create a Date for this hour for context-aware scoring
                guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                    // Fallback if date creation fails
                    if hour < currentHour {
                        if let historical = todayHistoricalScores.first(where: { $0.hour == hour }) {
                            energyScore = historical.energyScore
                        } else {
                            energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                        }
                        dataSource = .historical
                    } else if hour == currentHour {
                        energyScore = await energyService.getEnergyScore(for: hour, energyDisplayMode: energyDisplayMode)
                        dataSource = .current
                    } else {
                        energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                        dataSource = .predicted
                    }
                    scores.append(energyScore)
                    dataSources.append(dataSource)
                    continue
                }
                
                if hour < currentHour {
                    // ✅ PAST HOUR: Always use historical (even if no stored data, it's still past)
                    if let historical = todayHistoricalScores.first(where: { $0.hour == hour }) {
                        energyScore = historical.energyScore
                    } else {
                        // No stored data - use getUserEnergyScore which now detects past hours and uses historical mode
                        energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                    }
                    dataSource = .historical  // Always historical for past hours
                } else if hour == currentHour {
                    // ✅ CURRENT HOUR: Use live calculation
                    energyScore = await energyService.getEnergyScore(
                        for: hour,
                        energyDisplayMode: energyDisplayMode
                    )
                    dataSource = .current
                } else {
                    // ✅ FUTURE HOUR: Use new future hour calculation (current mitochondrial score + time adjustments)
                    // Get current mitochondrial score and pillar breakdown
                    let currentMitochondrialScore = await MainActor.run {
                        appState.energyState.currentEnergyScore
                    }
                    
                    // Get pillar breakdown from cached result if available
                    let pillarBreakdown = await MainActor.run {
                        appState.energyState.cachedMitochondrialResult?.pillarBreakdown
                    }
                    
                    // Use new future hour calculation
                    energyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                        hour: hour,
                        currentMitochondrialScore: currentMitochondrialScore,
                        currentPillarBreakdown: pillarBreakdown
                    )
                    dataSource = .predicted
                }
                
                scores.append(energyScore)
                dataSources.append(dataSource)
            }
            
            await MainActor.run {
                hourlyScores = scores
                hourlyDataSources = dataSources
                isLoading = false
            }
        }
    }
}
