import SwiftUI

// MARK: - Energy Playback Overlay
/// Floating overlay showing animated energy evolution throughout the day
struct EnergyPlaybackOverlay: View {
    @ObservedObject private var appState = AppStateStore.shared
    @StateObject private var energyService = PerformanceOptimizedUnifiedEnergyService.shared
    let energyDisplayMode: Bool
    
    @State private var hourlyScores: [Double] = []
    @State private var hourlyDataSources: [EnergyDataSource] = [] // Track historical vs predicted
    @State private var healthData: HealthData = .empty
    @State private var isPlaying = false
    @State private var animationProgress: Double = 0.0 // 0.0 to 1.0
    @State private var currentAnimatedHour: Double = 0.0 // 0.0 to 24.0
    @State private var animationTimer: Timer?
    @State private var currentTime = Date()
    
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    // Enhanced y-axis range for better contrast (2-6 instead of 1-6)
    private let minScore: Double = 2.0
    private let maxScore: Double = 6.0
    private var scoreRange: Double { maxScore - minScore }
    
    // Optional services
    var recoveryTrackingService: RecoveryTrackingService? = nil
    var focusBlockManager: FocusBlockManager? = nil
    
    // Time markers
    private let labelHours = [0, 6, 12, 18]
    
    // Animation settings
    private let animationDuration: TimeInterval = 15.0 // 15 seconds to play through full day (faster)
    private let framesPerSecond: Double = 60.0
    
    var body: some View {
        ZStack {
            // Semi-transparent background
            Color.black.opacity(0.3)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }
            
            // Floating window
            VStack(spacing: 0) {
                // Header with close button
                HStack {
                    Text("Energy Evolution Animation")
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Button(action: dismiss) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color(.systemBackground))
                
                // Chart area
                VStack(spacing: 16) {
                    // Time display
                    HStack {
                        Text("Time: \(formattedAnimatedTime)")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        // Play/Pause button
                        Button(action: togglePlayPause) {
                            Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.title)
                                .foregroundColor(.blue)
                        }
                        
                        // Reset button
                        Button(action: resetAnimation) {
                            Image(systemName: "arrow.counterclockwise.circle.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal)
                    
                    // Chart
                    chartView
                        .frame(height: 300)
                        .padding(.horizontal)
                    
                    // Time markers (properly aligned)
                    timeMarkers
                        .padding(.horizontal)
                        .padding(.bottom)
                }
                .background(Color(.systemBackground))
            }
            .frame(maxWidth: 600)
            .cornerRadius(20)
            .shadow(radius: 20)
            .padding()
        }
        .onAppear {
            // Reset animation state when overlay appears
            currentTime = Date()
            resetAnimation()
            loadData()
        }
        .onDisappear {
            stopAnimation()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("SleepDataUpdated"))) { _ in
            // Refresh when sleep data is updated (manual entry or HealthKit)
            updateHealthData()
            loadHourlyScores()
        }
        .onReceive(NotificationCenter.default.publisher(for: .showEnergyPlayback)) { _ in
            // This will be handled by parent view
        }
    }
    
    // MARK: - Chart View
    private var chartView: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.15))
                    .frame(height: 300)
                
                // Background fill areas (historical vs predicted)
                if !hourlyScores.isEmpty && !hourlyDataSources.isEmpty {
                    backgroundFillAreas(width: geometry.size.width, height: 300)
                }
                
                // Energy line (drawn progressively)
                if !hourlyScores.isEmpty {
                    progressiveEnergyLine(width: geometry.size.width, height: 300)
                }
                
                // Activity icons (appearing as playhead passes)
                progressiveActivityIcons(width: geometry.size.width, height: 300)
                
                // Current time ticker (actual current time, not animated)
                currentTimeTicker(width: geometry.size.width)
                
                // Animated playhead
                animatedPlayhead(width: geometry.size.width)
            }
        }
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
            
            // Draw filled area under the line (only show up to animated hour)
            if Double(hour) <= currentAnimatedHour {
                Path { path in
                    path.move(to: CGPoint(x: x1, y: height))
                    path.addLine(to: CGPoint(x: x1, y: y1))
                    path.addLine(to: CGPoint(x: x2, y: y2))
                    path.addLine(to: CGPoint(x: x2, y: height))
                    path.closeSubpath()
                }
                .fill(fillColor)
                .opacity(currentAnimatedHour >= Double(hour) ? 1.0 : 0.0)
            } else {
                EmptyView()
            }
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
    
    // MARK: - Progressive Energy Line
    private func progressiveEnergyLine(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Draw historical/current line (solid blue) - up to animated hour
            Path { path in
                guard hourlyScores.count >= 2 && !hourlyDataSources.isEmpty else { return }
                
                // Find where predicted data starts
                guard let firstPredictedIndex = hourlyDataSources.firstIndex(where: { $0 == .predicted }) else {
                    // No predicted data - draw full line as solid up to animated hour
                    let endIndex = min(Int(currentAnimatedHour) + 1, hourlyScores.count)
                    if endIndex >= 2 {
                        let allPoints = hourlyScores[0..<endIndex].enumerated().map { index, score in
                            let x = width * CGFloat(index) / 24.0
                            let clampedScore = max(minScore, min(maxScore, score))
                            let normalizedScore = (clampedScore - minScore) / scoreRange
                            let y = height - (height * CGFloat(normalizedScore))
                            return CGPoint(x: x, y: y)
                        }
                        if allPoints.count >= 2 {
                            drawCatmullRomSpline(path: &path, points: Array(allPoints), segments: 20)
                        }
                    }
                    return
                }
                
                // Draw solid line up to first predicted hour (or animated hour, whichever comes first)
                let solidEndIndex = min(firstPredictedIndex, Int(currentAnimatedHour) + 1)
                if solidEndIndex > 0 {
                    let solidPoints = hourlyScores[0..<solidEndIndex].enumerated().map { offset, score in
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
            .stroke(Color.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            
            // Draw predicted line (dotted gray) - only if animated hour has reached predicted section
            if hourlyDataSources.contains(.predicted) {
                Path { path in
                    guard hourlyScores.count >= 2 else { return }
                    
                    // Find first predicted hour
                    guard let firstPredictedIndex = hourlyDataSources.firstIndex(where: { $0 == .predicted }) else { return }
                    
                    // Only draw if animated hour has reached predicted section
                    guard currentAnimatedHour >= Double(firstPredictedIndex) else { return }
                    
                    // Draw from first predicted hour to animated hour
                    let endIndex = min(Int(currentAnimatedHour) + 1, hourlyScores.count)
                    let predictedPoints = hourlyScores[firstPredictedIndex..<endIndex].enumerated().map { offset, score in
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
                    lineWidth: 3,
                    lineCap: .round,
                    lineJoin: .round,
                    dash: [5, 5]  // Dotted line pattern
                ))
            }
        }
    }
    
    // MARK: - Progressive Activity Icons
    private func progressiveActivityIcons(width: CGFloat, height: CGFloat) -> some View {
        GeometryReader { geometry in
            ForEach(0..<24, id: \.self) { hour in
                // Only show icons for hours that have passed
                if Double(hour) <= currentAnimatedHour {
                    let actionTypes: [ActionType] = [.water, .meals, .coffee, .exercise, .sleep, .light, .recovery, .focus]
                    
                    ForEach(actionTypes, id: \.self) { actionType in
                        if hasActivity(for: actionType, hour: hour) {
                            let energyScore = hour < hourlyScores.count ? hourlyScores[hour] : 0.0
                            // Use same enhanced y-axis range as energy line for consistency
                            let clampedScore = max(minScore, min(maxScore, energyScore))
                            let normalizedScore = (clampedScore - minScore) / scoreRange
                            let yPosition = height - (height * CGFloat(normalizedScore))
                            
                            let emoji = getEmojiForAction(actionType, hour: hour)
                            
                            Text(emoji)
                                .font(.system(size: 18))
                                .position(
                                    x: geometry.size.width * (CGFloat(hour) + 0.5) / 24,
                                    y: yPosition
                                )
                                .opacity(currentAnimatedHour >= Double(hour) ? 1.0 : 0.0)
                                .animation(.easeIn(duration: 0.3), value: currentAnimatedHour)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Current Time Ticker (Actual Current Time)
    @ViewBuilder
    private func currentTimeTicker(width: CGFloat) -> some View {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let minute = calendar.component(.minute, from: currentTime)
        let hourFraction = Double(hour) + Double(minute) / 60.0
        
        VStack(spacing: 0) {
            // Orange/red circle at top to distinguish from animated playhead
            Circle()
                .fill(Color.orange)
                .frame(width: 10, height: 10)
                .shadow(color: .black.opacity(0.3), radius: 3)
                .overlay(
                    Circle()
                        .stroke(Color.white, lineWidth: 2)
                )
                .offset(y: -3)
            
            // Orange vertical line
            Rectangle()
                .fill(Color.orange.opacity(0.7))
                .frame(width: 2, height: 290)
                .shadow(color: .black.opacity(0.2), radius: 2)
        }
        .offset(x: width * CGFloat(hourFraction) / 24.0 - 1, y: 0)
    }
    
    // MARK: - Animated Playhead
    private func animatedPlayhead(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            // White circle at top
            Circle()
                .fill(Color.white)
                .frame(width: 10, height: 10)
                .shadow(color: .black.opacity(0.3), radius: 3)
                .offset(y: -3)
            
            // White playhead line
            Rectangle()
                .fill(Color.white)
                .frame(width: 3, height: 290)
                .shadow(color: .black.opacity(0.3), radius: 3)
        }
        .offset(x: width * CGFloat(currentAnimatedHour) / 24.0 - 1.5, y: 0)
    }
    
    // MARK: - Time Markers (Aligned with FAB Timeline)
    private var timeMarkers: some View {
        GeometryReader { geometry in
            // Show key hour labels: 12a, 6a, 12p, 6p - positioned below the chart
            // Use same alignment as FAB timeline: offset(x: width * hour / 24 - 8)
            ForEach(labelHours, id: \.self) { hour in
                Text(formatHourLabel(hour))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .offset(x: geometry.size.width * CGFloat(hour) / 24 - 8, y: 0)
            }
        }
        .frame(height: 20)
    }
    
    // MARK: - Formatted Animated Time
    private var formattedAnimatedTime: String {
        let hour = Int(currentAnimatedHour) % 24
        let minute = Int((currentAnimatedHour.truncatingRemainder(dividingBy: 1.0)) * 60)
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return String(format: "%d:%02d %@", displayHour, minute, period)
    }
    
    // MARK: - Helper Functions
    private func formatHourLabel(_ hour: Int) -> String {
        let period = hour >= 12 ? "p" : "a"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
    
    private func hasActivity(for type: ActionType, hour: Int) -> Bool {
        guard hour >= 0 && hour < 24 else { return false }
        
        switch type {
        case .water: return healthData.water[hour] > 0
        case .meals: return healthData.meals[hour] > 0
        case .coffee: return healthData.coffee[hour] > 0
        case .exercise: return healthData.exercise[hour] > 0
        case .sleep: return healthData.sleep[hour] > 0
        case .light: return healthData.light[hour] > 0
        case .recovery: return healthData.recovery[hour] > 0
        case .movement: return healthData.movement[hour] > 0
        case .focus: return healthData.focus[hour] > 0
        }
    }
    
    private func getEmojiForAction(_ type: ActionType, hour: Int) -> String {
        if type == .meals {
            let mealTrackingManager = MealTrackingManager.shared
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            
            let hourMeals = mealTrackingManager.todaysMeals.filter { meal in
                calendar.isDate(meal.timestamp, inSameDayAs: today) &&
                calendar.component(.hour, from: meal.timestamp) == hour
            }
            
            if let latestMeal = hourMeals.sorted(by: { $0.timestamp > $1.timestamp }).first {
                let mealQuality = MealQualityLevel(rawValue: latestMeal.mealQuality)
                return mealQuality?.emoji ?? type.emoji
            }
        }
        
        return type.emoji
    }
    
    // MARK: - Animation Control
    private func togglePlayPause() {
        if isPlaying {
            pauseAnimation()
        } else {
            startAnimation()
        }
    }
    
    private func startAnimation() {
        isPlaying = true
        
        let interval = 1.0 / framesPerSecond
        let hourIncrement = 24.0 / (animationDuration * framesPerSecond)
        
        animationTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            withAnimation(.linear(duration: interval)) {
                currentAnimatedHour += hourIncrement
                
                if currentAnimatedHour >= 24.0 {
                    currentAnimatedHour = 24.0
                    pauseAnimation()
                }
            }
        }
    }
    
    private func pauseAnimation() {
        isPlaying = false
        animationTimer?.invalidate()
        animationTimer = nil
    }
    
    private func resetAnimation() {
        pauseAnimation()
        // Reset without animation for immediate response
        currentAnimatedHour = 0.0
        isPlaying = false
    }
    
    private func stopAnimation() {
        pauseAnimation()
    }
    
    private func dismiss() {
        stopAnimation()
        NotificationCenter.default.post(name: .dismissEnergyPlayback, object: nil)
    }
    
    // MARK: - Catmull-Rom Spline
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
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
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
    
    // MARK: - Data Loading
    private func loadData() {
        updateHealthData()
        loadHourlyScores()
    }
    
    private func updateHealthData() {
        healthData = HealthDataAdapter.shared.generateTodayHealthData(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager,
            filterSleepForChart: true  // Use filtered version (only today's hours)
        )
    }
    
    private func loadHourlyScores() {
        Task {
            var scores: [Double] = []
            var dataSources: [EnergyDataSource] = []
            
            let calendar = Calendar.current
            let now = Date()
            let currentHour = calendar.component(.hour, from: now)
            let today = calendar.startOfDay(for: now)
            
            let historicalManager = HistoricalEnergyScoreManager.shared
            let todayHistoricalScores = historicalManager.getScores(for: today)
            
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            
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
                    energyScore = await energyService.getEnergyScore(
                        for: hour,
                        energyDisplayMode: energyDisplayMode
                    )
                    dataSource = .current
                } else {
                    // ✅ FUTURE HOUR: Use new future hour calculation (current mitochondrial score + time adjustments)
                    // Get current mitochondrial score and pillar breakdown
                    let currentMitochondrialScore = await MainActor.run {
                        AppStateStore.shared.energyState.currentEnergyScore
                    }
                    
                    // Get pillar breakdown from cached result if available
                    let pillarBreakdown = await MainActor.run {
                        AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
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
            }
        }
    }
}

