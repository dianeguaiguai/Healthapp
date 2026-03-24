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
    @State private var actions: [HistoricalHealthAction] = [] // Precise-timestamp actions for icon placement
    @State private var lastReloadedAt: Date = .distantPast
    @State private var lastReloadedHour: Int = -1
    private let freshnessWindow: TimeInterval = 30 // seconds to skip redundant reloads
    @State private var pendingReloadToken: UUID?
    @State private var loadTaskInProgress = false
    @Environment(\.isTabVisible) private var isTabVisible
    @State private var pendingReload = false

    // Y-axis range: 0% - 120% (7.2 anchor: 100% = Realistic Perfect Day, 100-120% = elite zone)
    private let minPercentage: Int = 0
    private let maxPercentage: Int = 120
    private var percentageRange: Int { maxPercentage - minPercentage }

    // Convert raw score using 7.2 anchor + power curve (matches Logbook DailyEnergyMetrics)
    private func scoreToPercentage(_ score: Double) -> Int {
        return EnergyScoringEngine.convertEnergyScoreToChartPercentage(score)
    }
    
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    // Optional recovery tracking service and focus block manager (for exercise data)
    var recoveryTrackingService: RecoveryTrackingService? = nil
    var focusBlockManager: FocusBlockManager? = nil
    
    // Binding to show playback overlay
    @Binding var showPlayback: Bool
    
    // Time markers matching FAB timeline (12a, 6a, 12p, 6p)
    private let labelHours = [0, 6, 12, 18]
    
    var body: some View {
        timelineSection
            .padding(12)
            .background(cardBackground)
        .onAppear {
            AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart.onAppear — hourlyScores.count=\(hourlyScores.count) lastReloadedHour=\(lastReloadedHour) pendingReload=\(pendingReload)", category: .performance)
            reloadIfNeeded(force: hourlyScores.isEmpty) // force only on first load
        }
        .onReceive(NotificationCenter.default.publisher(for: .energyStateUpdated)) { _ in
            scheduleReload() // data changed → debounced force refresh
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("SleepDataUpdated"))) { _ in
            // Refresh when sleep data is updated (manual entry or HealthKit)
            scheduleReload()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            // ✅ TIMEZONE FIX: Explicitly use current timezone for hour extraction
            let calendar = Calendar.current
            let newHour = calendar.component(.hour, from: time)
            let oldHour = calendar.component(.hour, from: currentTime)
            currentTime = time
            guard lastReloadedHour != -1 else { return } // Skip initial @Published emission; onAppear owns first load

            #if DEBUG
            if newHour != oldHour {
                let timezone = TimeZone.current
                AppLogger.debug("🌍 [TIMEZONE] Hour changed from \(oldHour) to \(newHour) in timezone \(timezone.identifier)", category: .energy)
            }
            #endif

            guard isTabVisible else {
                if newHour != oldHour { pendingReload = true }
                return
            }
            // Reload when hour actually changes; otherwise let freshness window handle it
            reloadIfNeeded(force: newHour != oldHour)
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RecoverySessionStarted"))) { _ in
            scheduleReload()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RecoverySessionCompleted"))) { _ in
            scheduleReload()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("FocusBlocksChanged"))) { _ in
            scheduleReload()
        }
        .onReceive(NotificationCenter.default.publisher(for: .timezoneDidChange)) { notification in
            // ✅ Refresh energy calculations when timezone changes
            if let event = notification.object as? TimezoneChangeEvent {
                AppLogger.info("🌍 [TIMEZONE] EnergyEvolutionChart: Timezone changed, reloading data", category: .energy)
                reloadIfNeeded(force: true)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .energyCalculationShouldRefresh)) { _ in
            // ✅ Refresh when jet lag adaptation progresses
            AppLogger.debug("✈️ [JET_LAG] EnergyEvolutionChart: Energy calculation refresh requested", category: .energy)
            scheduleReload()
        }
        .onReceive(NotificationCenter.default.publisher(for: .healthActionsUpdated)) { _ in
            loadActions()
        }
        .onChange(of: isTabVisible) { _, newValue in
            AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart.isTabVisible → \(newValue) | pendingReload=\(pendingReload) hourlyScores.count=\(hourlyScores.count)", category: .performance)
            if newValue && pendingReload {
                pendingReload = false
                reloadIfNeeded(force: true)
            }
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
            
            // Calculate y positions using percentage (0-100%)
            let percentage1 = scoreToPercentage(score)
            let percentage2 = scoreToPercentage(nextScore)
            let normalizedPercentage1 = CGFloat(percentage1) / 100.0
            let normalizedPercentage2 = CGFloat(percentage2) / 100.0
            let y1 = height - (height * normalizedPercentage1)
            let y2 = height - (height * normalizedPercentage2)
            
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
                        let percentage = scoreToPercentage(score)
                        let normalizedPercentage = CGFloat(percentage) / 120.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }
                    if allPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: allPoints, segments: 8)
                    }
                    return
                }

                // Draw solid line up to first predicted hour
                if firstPredictedIndex > 0 {
                    let solidPoints = hourlyScores[0..<firstPredictedIndex].enumerated().map { offset, score in
                        let x = width * CGFloat(offset) / 24.0
                        let percentage = scoreToPercentage(score)
                        let normalizedPercentage = CGFloat(percentage) / 120.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }
                    if solidPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: Array(solidPoints), segments: 8)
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
                        let percentage = scoreToPercentage(score)
                        let normalizedPercentage = CGFloat(percentage) / 120.0
                        let y = height - (height * normalizedPercentage)
                        return CGPoint(x: x, y: y)
                    }

                    if predictedPoints.count >= 2 {
                        drawCatmullRomSpline(path: &path, points: Array(predictedPoints), segments: 8)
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
            // For sleep: show icon for every hour through the duration
            ForEach(0..<24, id: \.self) { hour in
                // Check if this hour has sleep data
                if healthData.sleep[hour] > 0 {
                    let fractionOfDay = Double(hour) / 24.0
                    let xPosition = geometry.size.width * CGFloat(fractionOfDay)
                    
                    // Use hour component to find closest energy score for vertical placement
                    let energyScore = hour < hourlyScores.count ? hourlyScores[hour] : 0.0
                    let percentage = scoreToPercentage(energyScore)
                    let normalizedPercentage = CGFloat(percentage) / 120.0
                    let yPosition = height - (height * normalizedPercentage)
                    
                    Text(ActionType.sleep.emoji)
                        .font(.system(size: 16))
                        .position(x: xPosition, y: yPosition)
                }
            }
            
            // For other types: show icons for logged actions (existing behavior)
            // ✅ TIMEZONE FIX: Explicitly use current timezone for hour extraction
            let calendar = Calendar.current
            ForEach(actions.filter { $0.type != .sleep }, id: \.timestamp) { action in
                let comps = calendar.dateComponents([.hour, .minute], from: action.timestamp)
                let hour = comps.hour ?? 0
                let minute = comps.minute ?? 0
                let fractionOfDay = (Double(hour) + Double(minute) / 60.0) / 24.0
                let xPosition = geometry.size.width * CGFloat(fractionOfDay)

                // Use hour component to find closest energy score for vertical placement
                let energyScore = hour < hourlyScores.count ? hourlyScores[hour] : 0.0
                let percentage = scoreToPercentage(energyScore)
                let normalizedPercentage = CGFloat(percentage) / 120.0
                let yPosition = height - (height * normalizedPercentage)

                Text(action.icon)
                    .font(.system(size: 16))
                    .position(x: xPosition, y: yPosition)
            }

            // Scheduled (future) focus blocks — dashed outline, no fill
            if let fbm = focusBlockManager {
                let today = calendar.startOfDay(for: Date())
                let scheduledBlocks = fbm.focusBlocks.filter { block in
                    calendar.isDate(block.startTime, inSameDayAs: today) &&
                    block.status == .scheduled &&
                    block.type != .exercise &&
                    block.type != .recovery
                }
                ForEach(scheduledBlocks, id: \.id) { block in
                    let comps = calendar.dateComponents([.hour, .minute], from: block.startTime)
                    let hour = comps.hour ?? 0
                    let minute = comps.minute ?? 0
                    let fractionOfDay = (Double(hour) + Double(minute) / 60.0) / 24.0
                    let xPosition = geometry.size.width * CGFloat(fractionOfDay)
                    let energyScore = hour < hourlyScores.count ? hourlyScores[hour] : 0.0
                    let percentage = scoreToPercentage(energyScore)
                    let normalizedPercentage = CGFloat(percentage) / 120.0
                    let yPosition = height - (height * normalizedPercentage)

                    ZStack {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(
                                Color.red.opacity(0.8),
                                style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])
                            )
                            .frame(width: 22, height: 22)
                        Text(ActionType.focus.emoji)
                            .font(.system(size: 10))
                    }
                    .position(x: xPosition, y: yPosition)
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
        // ✅ TIMEZONE FIX: Explicitly use current timezone for hour extraction
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let minute = calendar.component(.minute, from: currentTime)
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
    
    // MARK: - Load Actions (precise timestamps, deduplicated)
    private func loadActions() {
        // ✅ TIMEZONE FIX: Explicitly use current timezone
        let calendar = Calendar.current
        let timezone = TimeZone.current
        let today = calendar.startOfDay(for: Date())
        let allActions = HistoricalHealthDataManager.shared.getActions(for: today)
        
        #if DEBUG
        AppLogger.debug("🌍 [TIMEZONE] loadActions - Timezone: \(timezone.identifier), Today: \(today), Found \(allActions.count) actions", category: .energy)
        #endif
        
        // Deduplicate by timestamp (1s tolerance)
        var deduped: [HistoricalHealthAction] = []
        var seen: Set<String> = []
        
        for action in allActions {
            let key = String(format: "%.0f", action.timestamp.timeIntervalSince1970)
            if !seen.contains(key) {
                deduped.append(action)
                seen.insert(key)
            }
        }
        
        actions = deduped
    }
    
    // MARK: - Data Loading with Historical Storage and Prediction
    private func loadHourlyScores() {
        Task {
            // ── ASYNC QUICK PRE-FILL (historical only, no engine calls, off-main) ──────
            let calendar = Calendar.current
            let now = Date()
            let today = calendar.startOfDay(for: now)

            let quickHistorical: [HistoricalEnergyScore] = await withCheckedContinuation { cont in
                DispatchQueue.global(qos: .userInteractive).async {
                    cont.resume(returning: HistoricalEnergyScoreManager.shared.getScores(for: today))
                }
            }

            // Paint chart immediately with stored history (< 2ms, no main-thread block)
            await MainActor.run {
                guard self.hourlyScores.isEmpty else { return }
                var partial = Array(repeating: 0.0, count: 24)
                var sources = Array(repeating: EnergyDataSource.predicted, count: 24)
                for s in quickHistorical where s.hour < 24 {
                    partial[s.hour] = s.energyScore
                    sources[s.hour] = .historical
                }
                self.hourlyScores = partial
                self.hourlyDataSources = sources
                self.isLoading = false
                AppLogger.debug("[TAB_TRANSITION] ⚡ async pre-fill done: \(quickHistorical.count) historical hours", category: .performance)
            }
            // ─────────────────────────────────────────────────────────────────────────

            isLoading = true
            var scores: [Double] = []
            var dataSources: [EnergyDataSource] = []

            // ✅ TIMEZONE FIX: Explicitly use device's current timezone
            let timezone = TimeZone.current
            let currentHour = calendar.component(.hour, from: now)

            #if DEBUG
            AppLogger.debug("🌍 [TIMEZONE] Loading hourly scores - Timezone: \(timezone.identifier), UTC offset: \(timezone.secondsFromGMT() / 3600)h, Current time: \(now), Current hour: \(currentHour)", category: .energy)
            #endif

            // Reuse historical scores already fetched off-main above
            let todayHistoricalScores = quickHistorical
            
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
                // ✅ TIMEZONE FIX: Ensure today is normalized to start of day in current timezone
                // If we cannot build a date for this hour, fall back to existing logic
                guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                    #if DEBUG
                    AppLogger.warning("⚠️ [TIMEZONE] Failed to create date for hour \(hour) of today", category: .energy)
                    #endif
                    if hour < currentHour {
                        // ✅ TIMEZONE FIX: Use stored score if calculated today, otherwise recalculate
                        if let historical = todayHistoricalScores.first(where: { score in
                            score.hour == hour && 
                            Calendar.current.isDate(score.date, inSameDayAs: today) &&
                            Calendar.current.isDate(score.timestamp, inSameDayAs: today)
                        }) {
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
                
                // ✅ TIMEZONE FIX: Verify hourDate is in correct timezone
                #if DEBUG
                let hourDateHour = calendar.component(.hour, from: hourDate)
                if hourDateHour != hour {
                    AppLogger.warning("⚠️ [TIMEZONE] Hour mismatch: requested \(hour), got \(hourDateHour) from date \(hourDate)", category: .energy)
                }
                #endif
                
                if hour < currentHour {
                    // ✅ PAST HOUR: Check if we have a stored score calculated today in current timezone
                    // ✅ TIMEZONE FIX: Only reuse scores if they were calculated today (ensures same timezone context)
                    // This avoids excessive recalculation while ensuring timezone correctness
                    if let historical = todayHistoricalScores.first(where: { score in
                        score.hour == hour && 
                        Calendar.current.isDate(score.date, inSameDayAs: today) &&
                        Calendar.current.isDate(score.timestamp, inSameDayAs: today) // Calculated today
                    }) {
                        // Use stored score if it was calculated today (same timezone context)
                        energyScore = historical.energyScore
                        dataSource = .historical
                        #if DEBUG
                        AppLogger.debug("📊 [HISTORICAL] Using stored score for hour \(hour) (calculated today): \(String(format: "%.2f", energyScore))", category: .energy)
                        #endif
                    } else {
                        // Recalculate if no score calculated today (timezone may have changed or first calculation)
                        energyScore = energyScoringEngine.getUserEnergyScore(for: hour)
                        dataSource = .historical
                        #if DEBUG
                        AppLogger.debug("📊 [HISTORICAL] Recalculated score for hour \(hour): \(String(format: "%.2f", energyScore)) (no score calculated today)", category: .energy)
                        #endif
                    }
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
                loadTaskInProgress = false
            }
        }
    }

    // MARK: - Debounced reload (coalesces rapid-fire notifications into one reload)
    private func scheduleReload() {
        guard isTabVisible else {
            pendingReload = true
            return
        }
        // Rate-limit to prevent energyStateUpdated → reload → energyStateUpdated loops.
        // But don't silently drop: defer the reload to when the freshness window expires
        // so the chart always catches up after new data arrives.
        let age = Date().timeIntervalSince(lastReloadedAt)
        let delay: TimeInterval = age < freshnessWindow
            ? (freshnessWindow - age + 0.1)   // deferred: fire just after window expires
            : 0.3                             // immediate: normal debounce
        AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart.scheduleReload() → delay=\(String(format: "%.1f", delay))s (age=\(Int(age))s)", category: .performance)
        let token = UUID()
        pendingReloadToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard pendingReloadToken == token else { return }
            reloadIfNeeded(force: true)
        }
    }

    // MARK: - Reload gating
    private func reloadIfNeeded(force: Bool = false) {
        // ✅ TIMEZONE FIX: Explicitly use current timezone for hour extraction
        let calendar = Calendar.current
        let timezone = TimeZone.current
        let now = Date()
        let hour = calendar.component(.hour, from: now)

        #if DEBUG
        if force {
            AppLogger.debug("🌍 [TIMEZONE] reloadIfNeeded (force) - Timezone: \(timezone.identifier), Current hour: \(hour)", category: .energy)
        }
        #endif

        if !force {
            let isSameHour = hour == lastReloadedHour
            if isSameHour {
                AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart → SKIP (same hour, \(Int(now.timeIntervalSince(lastReloadedAt)))s old)", category: .performance)
                return
            }
            AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart → RELOAD (hour changed, \(Int(now.timeIntervalSince(lastReloadedAt)))s old)", category: .performance)
        } else {
            AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart → RELOAD forced (force=true, lastHour=\(lastReloadedHour)→\(hour))", category: .performance)
        }

        // ✅ PERFORMANCE FIX: Only update what's necessary
        // Update health data and actions less frequently to reduce background work
        let syncStart = Date()
        updateHealthData()
        loadActions()
        AppLogger.debug("[TAB_TRANSITION] updateHealthData+loadActions = \(String(format: "%.1f", Date().timeIntervalSince(syncStart)*1000))ms on main thread", category: .performance)

        // Only reload hourly scores if hour changed or forced
        if force || hour != lastReloadedHour {
            guard !loadTaskInProgress else {
                AppLogger.debug("[TAB_TRANSITION] EnergyEvolutionChart → SKIP (task in progress)", category: .performance)
                return
            }
            AppLogger.debug("[TAB_TRANSITION] → spawning loadHourlyScores() Task (force=\(force) hourChanged=\(hour != lastReloadedHour))", category: .performance)
            loadTaskInProgress = true
            loadHourlyScores()
        }

        lastReloadedAt = now
        lastReloadedHour = hour
    }
}
