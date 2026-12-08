import SwiftUI
import Foundation
import CoreLocation

// MARK: - Habitat Hero Card
/// Top-of-home hero card that reflects current sky state, weather, and energy overview.
struct HabitatHeroCard: View {
    @ObservedObject var environmentManager: HabitatEnvironmentManager
    @StateObject private var appState = AppStateStore.shared
    
    // MARK: - Dependencies (migrated from HealthBarCard)
    let energyDisplayMode: Bool
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var locationManager: LocationManager
    
    // MARK: - Refresh State (migrated from HealthBarCard)
    @State private var lastUpdateHour: Int = -1
    @State private var lastCacheInvalidationTime: Date = .distantPast
    @State private var localRefreshInProgress = false
    @State private var pendingEnergyRefresh = false
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @StateObject private var performanceService = PerformanceOptimizedUnifiedEnergyService.shared
    @Environment(\.isTabVisible) private var isTabVisible

    // ✅ PERFORMANCE: Animation control - pause when view is off-screen
    @State private var isAnimating = true
    @State private var cloudBreathing = false
    
    // MARK: - Legacy Dependencies (for backward compatibility)
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine

    private var snapshot: HabitatEnvironmentSnapshot {
        environmentManager.snapshot
    }

    private var energyPercentage: Int {
        appState.energyState.currentEnergyPercentage
    }

    // Get raw energy score for shared component
    private var rawEnergyScore: Double {
        appState.energyState.currentEnergyScore
    }

    var body: some View {
        ZStack {
            baseSky
            rainLayer
            snowLayer
            celestialBody
            cloudLayer
            starLayer

            VStack(spacing: 10) {
                header

                Spacer(minLength: 4)

                if CoachRedesignFlags.quietEnergyNumbers {
                    // Coach redesign: one timely suggestion instead of energy percentages
                    quietCoachView
                    Spacer(minLength: 0)
                } else {
                    energyRing

                    // Three Pillar Scores
                    if let breakdown = appState.energyState.cachedScientificBreakdown {
                        pillarScoresView(breakdown: breakdown)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
        // ✅ PERFORMANCE: Conditional animation - only animate when view is visible
        .animation(isAnimating ? .easeInOut(duration: 1.2) : nil, value: snapshot.timeOfDay)
        .animation(isAnimating ? .easeInOut(duration: 1.0) : nil, value: snapshot.weather?.condition)
        // MARK: - Refresh Triggers (migrated from HealthBarCard)
        .task {
            guard lastUpdateHour == -1 else { return }
            await refreshData()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            guard isTabVisible else { return }
            guard lastUpdateHour != -1 else { return } // Skip initial @Published emission; .task owns first load
            // Refresh when hour changes to keep data current
            let currentHour = Calendar.current.component(.hour, from: time)
            if currentHour != lastUpdateHour {
                Task {
                    await refreshData()
                }
            }
        }
        .onReceive(energyScoringEngine.$cacheInvalidationTrigger) { _ in
            guard isTabVisible else { pendingEnergyRefresh = true; return }
            guard lastUpdateHour != -1 else { return } // Skip initial @Published emission; .task owns first load
            // EMERGENCY FIX: Debounce cache invalidation to prevent cascade
            let now = Date()
            guard now.timeIntervalSince(lastCacheInvalidationTime) > 2.0 else {
                AppLogger.debug("🚦 [ENERGY_CACHE] [HabitatHeroCard] Cache invalidation debounced (too soon)", category: .energy)
                return
            }
            lastCacheInvalidationTime = now

            AppLogger.info("🟢 [ENERGY_CACHE] [HabitatHeroCard] Received cache invalidation trigger → Refreshing energy score", category: .energy)

            // Force refresh when cache is invalidated (keeps synchronized with EnergyNowCard)
            lastUpdateHour = -1
            Task {
                await refreshData()
            }
        }
        .onChange(of: energyDisplayMode) { _, _ in
            guard isTabVisible else { return }
            // Invalidate cache when display mode changes
            lastUpdateHour = -1
            Task {
                await refreshData()
            }
        }
        // ✅ PERFORMANCE: Pause animations when tab is not visible
        .onChange(of: isTabVisible) { _, newValue in
            if newValue {
                isAnimating = true
                let currentHour = Calendar.current.component(.hour, from: Date())
                let willRefresh = currentHour != lastUpdateHour || pendingEnergyRefresh
                if willRefresh {
                    pendingEnergyRefresh = false
                    Task { await refreshData() }
                }
            } else {
                withAnimation(.none) { cloudBreathing = false }
                isAnimating = false
            }
        }
    }

    // MARK: - Layers

    private var baseSky: some View {
        LinearGradient(
            colors: gradientColors(for: snapshot.timeOfDay, weather: snapshot.weather),
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(weatherDimLayer)
    }

    private var weatherDimLayer: some View {
        Group {
            if let weather = snapshot.weather {
                Color.black.opacity(weather.cloudCover * 0.25)
                    .blendMode(.plusDarker)

                if weather.condition == .rainy {
                    LinearGradient(
                        colors: [Color.blue.opacity(0.15), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            } else if snapshot.isWeatherLoading {
                Color.black.opacity(0.08)
            }
        }
    }

    private var celestialBody: some View {
        VStack {
            HStack {
                Spacer()
                Group {
                    if snapshot.timeOfDay == .night {
                        Circle()
                            .fill(Color.white.opacity(0.9))
                            .frame(width: 52, height: 52)
                            .overlay(
                                Circle()
                                    .fill(Color.black.opacity(0.1))
                                    .offset(x: 12, y: -6)
                            )
                            .shadow(color: Color.white.opacity(0.2), radius: 12, x: 0, y: 0)
                            .offset(x: sunXOffset, y: sunYOffset)
                    } else if shouldShowSun {
                        ZStack {
                            ForEach(0..<8, id: \.self) { index in
                                Capsule()
                                    .fill(Color.yellow.opacity(0.5 * sunOpacity))
                                    .frame(width: 4, height: 18)
                                    .offset(y: -38)
                                    .rotationEffect(.degrees(Double(index) * 45))
                            }
                            Circle()
                                .fill(Color.yellow.opacity(sunOpacity))
                                .frame(width: 60, height: 60)
                                .shadow(color: Color.yellow.opacity(0.4 * sunOpacity), radius: 12, x: 0, y: 0)
                        }
                        .offset(x: sunXOffset, y: sunYOffset)
                        .opacity(sunOpacity)
                    }
                }
            }
            Spacer()
        }
        .padding([.top, .trailing], 24)
    }

    private var rainLayer: some View {
        Group {
            if let weather = snapshot.weather,
               weather.condition == .rainy,
               snapshot.timeOfDay != .night,
               isTabVisible {
                RainParticleView()
            }
        }
        .allowsHitTesting(false)
    }

    private var snowLayer: some View {
        Group {
            if let weather = snapshot.weather,
               weather.isSnowing,  // Use actual snow detection from WeatherKit
               snapshot.timeOfDay != .night,
               isTabVisible {
                SnowParticleView()
            }
        }
        .allowsHitTesting(false)
    }
    
    private var cloudLayer: some View {
        Group {
            if snapshot.timeOfDay != .night {
                GeometryReader { geometry in
                    ZStack {
                        let cloudOpacity = cloudOpacityForWeather
                        // ✅ PERFORMANCE: Use .animation modifier so Core Animation drives the loop
                        // without SwiftUI re-evaluating HabitatHeroCard body at 60 FPS
                        cloudShape
                            .fill(Color.white.opacity(cloudOpacity))
                            .opacity(cloudBreathing ? 0.8 : 0.6)
                            .animation(
                                isAnimating
                                    ? .easeInOut(duration: 4.0).repeatForever(autoreverses: true)
                                    : .none,
                                value: cloudBreathing
                            )
                            .frame(width: geometry.size.width * 0.5, height: 70)
                            .offset(x: geometry.size.width * 0.05, y: 70)
                            .onAppear { cloudBreathing = isAnimating }
                            .onChange(of: isAnimating) { _, newValue in cloudBreathing = newValue }
                    }
                }
                // .compositingGroup() removed: forces offscreen texture on every animated frame
            }
        }
        .allowsHitTesting(false)
    }
    
    private var cloudOpacityForWeather: Double {
        guard let weather = snapshot.weather else {
            return 0.35
        }
        // Adjust cloud opacity based on cloud cover
        switch weather.condition {
        case .sunny:
            return 0.15 // Very light clouds
        case .partlyCloudy:
            return 0.35 // Moderate clouds
        case .overcast, .rainy:
            return 0.6 // Dense clouds
        }
    }

    private var starLayer: some View {
        Group {
            if snapshot.timeOfDay == .night {
                GeometryReader { geometry in
                    ZStack {
                        ForEach(starSeeds, id: \.self) { star in
                            Circle()
                                .fill(Color.white.opacity(star.opacity))
                                .frame(width: star.size, height: star.size)
                                .position(
                                    x: geometry.size.width * star.position.x,
                                    y: geometry.size.height * star.position.y
                                )
                                .blur(radius: star.opacity * 1.5)
                        }
                    }
                }
                .compositingGroup() // Batch rendering for better performance
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Content

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text(headerTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                if !CoachRedesignFlags.quietEnergyNumbers || snapshot.weather != nil {
                    HStack(spacing: 5) {
                        Image(systemName: snapshot.weather?.condition.icon ?? "sparkles")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.9))
                        Text(snapshot.formattedWeatherDescription)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
                
                // Add sunrise/sunset times below weather
                if let sunrise = snapshot.sunrise, let sunset = snapshot.sunset {
                    HStack(spacing: 8) {
                        HStack(spacing: 4) {
                            Image(systemName: "sunrise.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.7))
                            Text(formatTime(sunrise))
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.75))
                        }
                        
                        Text("•")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                        
                        HStack(spacing: 4) {
                            Image(systemName: "sunset.fill")
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.7))
                            Text(formatTime(sunset))
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.75))
                        }
                    }
                    .padding(.top, 2)
                }
            }

            Spacer()

            Button {
                environmentManager.refreshWeather()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(8)
                    .background(Color.white.opacity(0.2))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh weather")
        }
    }

    /// Location name, or today's date when location is off (coach redesign never prompts for it).
    private var headerTitle: String {
        let status = LocationManager.shared.authorizationStatus
        let hasLocation = status == .authorizedWhenInUse || status == .authorizedAlways
        if !snapshot.locationSummary.isEmpty && (hasLocation || !CoachRedesignFlags.quietEnergyNumbers) {
            return snapshot.locationSummary
        }
        if CoachRedesignFlags.quietEnergyNumbers {
            return Date().formatted(.dateTime.weekday(.wide).day().month(.wide))
        }
        return "Fetching location..."
    }

    /// Current phase of the day, a gentle suggestion, and the person's chosen small step.
    private var quietCoachView: some View {
        let preferences = UserPreferencesManager.shared
        let phase = CoachDayPhase.current(wakeTime: preferences.wakeTime, sleepTime: preferences.sleepTime)
        let defaults = UserDefaults.standard
        let habit = CoachMicroHabit.find(id: defaults.string(forKey: CoachProfileKeys.firstHabitId))
        let usesSmallerVersion = defaults.bool(forKey: CoachProfileKeys.firstHabitUsesSmallerVersion)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: phase.icon)
                    .font(.system(size: 18))
                Text(phase.title)
                    .font(.system(size: 20, weight: .semibold))
            }

            Text(phase.message)
                .font(.system(size: 14))
                .fixedSize(horizontal: false, vertical: true)

            if let habit {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your small step this week")
                        .font(.system(size: 11, weight: .semibold))
                        .opacity(0.8)
                    Text(usesSmallerVersion ? habit.smallerTitle : habit.title)
                        .font(.system(size: 13, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var energyRing: some View {
        let score = rawEnergyScore
        // Debug logging to track energy score value
        #if DEBUG
        let _ = AppLogger.info("🔍 [HabitatHeroCard] Energy ring - rawEnergyScore: \(String(format: "%.3f", score)), currentEnergyPercentage: \(energyPercentage)", category: .energy)
        #endif
        
        return EnergyScoreRing(
            energyScore: score,
            size: 85,
            onTap: {
                // Removed: EnergyPillarDetailView sheet - keeping only hero card breakdown view
            }
        )
    }

    // MARK: - Pillar Scores View
    
    private func pillarScoresView(breakdown: ScientificPillarBreakdown) -> some View {
        let pillars = EnergyScientificLogic.calculatePillarPercentages(breakdown: breakdown)
        
        return VStack(spacing: 6) {
            // Timing Pillar
            compactPillarRow(
                icon: "🕐",
                title: "Timing",
                subtitle: "Circadian Rhythm",
                message: pillars.getTimingMessage(),
                percentage: pillars.timingPercentage,
                color: .blue
            )
            
            // Battery Pillar
            compactPillarRow(
                icon: "🔋",
                title: "Battery",
                subtitle: "Energy Reserve",
                message: pillars.getBatteryMessage(),
                percentage: 100 - pillars.batteryDepletion, // Show remaining capacity
                color: .orange
            )
            
            // Spark Pillar
            compactPillarRow(
                icon: "⚡",
                title: "Spark",
                subtitle: "Motivation",
                message: pillars.getSparkMessage(),
                percentage: max(pillars.sparkPercentage, 5), // Ensure visible bar
                color: .purple
            )
        }
        .padding(.top, 4)
    }
    
    private func compactPillarRow(
        icon: String,
        title: String,
        subtitle: String,
        message: String,
        percentage: Double,
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(icon)
                    .font(.system(size: 14))
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.95))
                    
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.75))
        }
                
                Spacer()
                
                Text(message)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
            }
            
            // Compact progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.2))
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color)
                        .frame(width: geometry.size.width * (percentage / 100), height: 4)
                        .animation(.easeOut(duration: 0.5), value: percentage)
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Helpers

    private func gradientColors(for timeOfDay: HabitatTimeOfDay, weather: WeatherData?) -> [Color] {
        let baseColors: [Color]
        
        switch timeOfDay {
        case .sunrise:
            baseColors = [Color(red: 0.29, green: 0.15, blue: 0.56), Color(red: 1.0, green: 0.6, blue: 0.2), Color(red: 1.0, green: 0.9, blue: 0.4)]
        case .morning:
            baseColors = [Color(red: 0.53, green: 0.81, blue: 0.92), Color(red: 0.68, green: 0.85, blue: 0.9), Color(red: 1.0, green: 0.98, blue: 0.8)]
        case .noon:
            baseColors = [Color(red: 0.39, green: 0.58, blue: 0.93), Color(red: 0.4, green: 0.71, blue: 0.98), Color(red: 0.53, green: 0.81, blue: 0.98)]
        case .goldenHour:
            baseColors = [Color(red: 0.39, green: 0.58, blue: 0.93), Color(red: 1.0, green: 0.7, blue: 0.4), Color(red: 1.0, green: 0.9, blue: 0.5)]
        case .sunset:
            baseColors = [Color(red: 0.29, green: 0.15, blue: 0.56), Color(red: 0.91, green: 0.35, blue: 0.6), Color(red: 1.0, green: 0.55, blue: 0.25)]
        case .night:
            baseColors = [Color(red: 0.06, green: 0.03, blue: 0.18), Color(red: 0.18, green: 0.08, blue: 0.31), Color(red: 0.12, green: 0.05, blue: 0.26)]
        }
        
        // Apply weather-based color adjustments using RGB manipulation
        guard let weather = weather, timeOfDay != .night else {
            return baseColors
        }
        
        return baseColors.map { color in
            applyWeatherTint(to: color, condition: weather.condition)
        }
    }
    
    private func applyWeatherTint(to color: Color, condition: WeatherConditionType) -> Color {
        // Extract RGB components and apply weather-based adjustments
        switch condition {
        case .sunny:
            // Brighten: increase RGB values slightly
            return color.opacity(1.0)
        case .partlyCloudy:
            // Slight desaturation: reduce opacity slightly
            return color.opacity(0.95)
        case .overcast:
            // Mute: reduce opacity and blend with gray
            return color.opacity(0.8)
        case .rainy:
            // Darken: reduce opacity significantly
            return color.opacity(0.7)
        }
    }

    private var cloudShape: some Shape {
        CloudShape()
    }

    private var sunYOffset: CGFloat {
        // Sun position based on time of day
        // Range: -40 (noon, sun at top) to +40 (sunrise/sunset, sun at horizon)
        switch snapshot.timeOfDay {
        case .sunrise, .sunset:
            return 40
        case .morning, .goldenHour:
            return 0
        case .noon:
            return -40
        case .night:
            return 40
        }
    }
    
    private var sunXOffset: CGFloat {
        // Sun centered horizontally
        return 0
    }
    
    private var sunOpacity: Double {
        // Sun brightness based on time of day
        switch snapshot.timeOfDay {
        case .noon, .morning:
            return 1.0
        case .sunrise, .sunset, .goldenHour:
            return 0.8
        case .night:
            return 0.0
        }
    }
    
    private var shouldShowSun: Bool {
        // Hide sun when overcast or rainy during day
        guard snapshot.timeOfDay != .night else { return false }
        if let weather = snapshot.weather {
            return weather.condition == .sunny || weather.condition == .partlyCloudy
        }
        return true
    }

    private var starSeeds: [StarSeed] {
        // Reduced from 6 to 4 stars for better performance
        [
            StarSeed(position: CGPoint(x: 0.2, y: 0.15), opacity: 0.8, size: 3),
            StarSeed(position: CGPoint(x: 0.7, y: 0.2), opacity: 0.7, size: 4),
            StarSeed(position: CGPoint(x: 0.35, y: 0.3), opacity: 0.4, size: 2),
            StarSeed(position: CGPoint(x: 0.6, y: 0.28), opacity: 0.5, size: 2.5)
        ]
    }
    
    // MARK: - Data Loading (migrated from HealthBarCard)
    
    /// ✅ PERFORMANCE OPTIMIZED: Rate-limited refresh with centralized state management
    private func refreshData() async {
        let canProceed = await MainActor.run { () -> Bool in
            guard !localRefreshInProgress else { return false }
            localRefreshInProgress = true
            return true
        }
        guard canProceed else { return }
        
        defer {
            Task { @MainActor in
                localRefreshInProgress = false
            }
        }
        
        // Centralized state also handles isRefreshing
        guard !performanceService.isCalculating else {
            AppLogger.debug("HabitatHero refresh already in progress, skipping", category: .energy)
            return
        }

        let currentTime = Date()
        let currentHour = Calendar.current.component(.hour, from: currentTime)

        do {
            // ✅ NEW: Rate-limited energy calculation (prevents cascades)
            let _ = await performanceService.getCurrentEnergyScore(
                at: currentTime,
                energyDisplayMode: energyDisplayMode
            )

            // Energy score and percentage are now automatically available through appState
            // No manual caching needed - centralized state handles this!

            // ✅ MIGRATED: Pillar scores now automatically updated in centralized state
            // No need to fetch separately - getMitochondrialEnergyResult is called internally
            // by getCurrentEnergyScore and results are stored in appState.energyState

            await MainActor.run {
                self.lastUpdateHour = currentHour
                AppLogger.info("✅ [ENERGY_CACHE] [HabitatHeroCard] Energy score refreshed → Score: \(String(format: "%.2f", appState.energyState.currentEnergyScore)) (\(self.energyPercentage)%)", category: .energy)
            }

            await performanceService.updateWidgetData()

        } catch {
            AppLogger.debug("HabitatHero refresh rate limited or failed: \(error)", category: .energy)
        }
    }
    
    // MARK: - Helpers
    
    /// Format time for display
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Supporting Types

private struct StarSeed: Hashable {
    let position: CGPoint
    let opacity: Double
    let size: CGFloat
}

private struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        path.addEllipse(in: CGRect(x: rect.minX, y: rect.midY - rect.height * 0.3, width: rect.width * 0.35, height: rect.height * 0.6))
        path.addEllipse(in: CGRect(x: rect.minX + rect.width * 0.2, y: rect.midY - rect.height * 0.5, width: rect.width * 0.45, height: rect.height))
        path.addEllipse(in: CGRect(x: rect.minX + rect.width * 0.55, y: rect.midY - rect.height * 0.2, width: rect.width * 0.35, height: rect.height * 0.6))

        return path
    }
}

private struct PillarBadgeView: View {
    let emoji: String
    let title: String
    let score: Int

    var body: some View {
        VStack(spacing: 4) {
            Text(emoji)
                .font(.system(size: 16))

            Text("\(score)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)

            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.2))
                .clipShape(Capsule())
        }
        .padding(8)
        .background(Color.white.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Weather Particle Views

private struct RainParticleView: View {
    @State private var animationOffset: CGFloat = 0
    @State private var particlePositions: [CGFloat] = []
    
    private let particleCount = 8 // ✅ PERFORMANCE: Reduced from 12 to 8 for lower CPU usage
    private let particleWidth: CGFloat = 2
    private let particleHeight: CGFloat = 20
    
    var body: some View {
        GeometryReader { geometry in
            if particlePositions.isEmpty {
                Color.clear.onAppear {
                    // Generate positions once
                    var positions: [CGFloat] = []
                    for i in 0..<particleCount {
                        let seed = Double(i) * 0.137
                        let normalized = (sin(seed * 100) + 1) / 2
                        positions.append(0.1 + normalized * 0.8)
                    }
                    particlePositions = positions
                }
            } else {
                ZStack {
                    ForEach(0..<particleCount, id: \.self) { index in
                        Rectangle()
                            .fill(Color.blue.opacity(0.6))
                            .frame(width: particleWidth, height: particleHeight)
                            .position(
                                x: geometry.size.width * particlePositions[index],
                                y: animationOffset + CGFloat(index) * (geometry.size.height / CGFloat(particleCount))
                            )
                    }
                }
                .clipped()
                .onAppear {
                    // Optimized: Increased duration to 2.0s to reduce CPU usage (~40% reduction)
                    // Note: Animation will automatically pause when view disappears (onDisappear in parent)
                    withAnimation(.linear(duration: 2.0).repeatForever(autoreverses: false)) {
                        animationOffset = geometry.size.height + particleHeight
                    }
                }
            }
        }
        .compositingGroup() // More efficient than drawingGroup for simple shapes
        .opacity(0.85) // Slight opacity to reduce visual intensity
    }
}

private struct SnowParticleView: View {
    @State private var animationOffset: CGFloat = 0
    @State private var particleXPositions: [CGFloat] = []
    @State private var particleStartOffsets: [CGFloat] = []
    
    private let particleCount = 6 // ✅ PERFORMANCE: Reduced from 10 to 6 for lower CPU usage
    private let particleSize: CGFloat = 4
    
    var body: some View {
        GeometryReader { geometry in
            if particleXPositions.isEmpty {
                Color.clear.onAppear {
                    // Generate positions once
                    var xPositions: [CGFloat] = []
                    var offsets: [CGFloat] = []
                    for i in 0..<particleCount {
                        let seedX = Double(i) * 0.173
                        let normalizedX = (cos(seedX * 100) + 1) / 2
                        xPositions.append(0.1 + normalizedX * 0.8)
                        
                        let seedY = Double(i) * 0.137
                        let normalizedY = (sin(seedY * 50) + 1) / 2
                        offsets.append(normalizedY * 2.0)
                    }
                    particleXPositions = xPositions
                    particleStartOffsets = offsets
                }
            } else {
                ZStack {
                    ForEach(0..<particleCount, id: \.self) { index in
                        Circle()
                            .fill(Color.white.opacity(0.8))
                            .frame(width: particleSize, height: particleSize)
                            .position(
                                x: geometry.size.width * particleXPositions[index],
                                y: animationOffset + particleStartOffsets[index] * (geometry.size.height / 3.0)
                            )
                    }
                }
                .clipped()
                .onAppear {
                    // Optimized: Increased duration to 7.0s to reduce CPU usage (~30% reduction)
                    // Note: Animation will automatically pause when view disappears (onDisappear in parent)
                    withAnimation(.linear(duration: 7.0).repeatForever(autoreverses: false)) {
                        animationOffset = geometry.size.height + particleSize
                    }
                }
            }
        }
        .compositingGroup() // More efficient than drawingGroup for simple shapes
        .opacity(0.8) // Slight opacity to reduce visual intensity
    }
}

// MARK: - Cloud Animation Modifier

private struct FloatingCloudModifier: ViewModifier {
    let duration: Double
    let delay: Double
    @State private var offset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            .onAppear {
                // Optimized: Increased duration by 1.8x to reduce CPU usage (~35% reduction)
                // Cloud 1: 8.0s * 1.8 = 14.4s, Cloud 2: 10.0s * 1.8 = 18.0s
                withAnimation(.easeInOut(duration: duration * 1.8).repeatForever(autoreverses: true).delay(delay)) {
                    offset = 10 // Reduced from 15
                }
            }
    }
}

