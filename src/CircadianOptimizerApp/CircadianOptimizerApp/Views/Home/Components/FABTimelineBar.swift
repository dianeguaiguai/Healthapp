import SwiftUI

// MARK: - FAB Timeline Bar
/// Timeline visualization showing 24-hour activity with optimal windows, markers, and current time
struct FABTimelineBar: View {
    let type: ActionType
    let healthData: HealthData
    let currentTime: Date
    var scheduledFocusBlocks: [FocusBlock] = [] // NEW: For context-aware windows
    
    // For focus blocks: optimal windows based on highest energy activity match
    
    init(type: ActionType, healthData: HealthData, currentTime: Date, scheduledFocusBlocks: [FocusBlock] = []) {
        self.type = type
        self.healthData = healthData
        self.currentTime = currentTime
        self.scheduledFocusBlocks = scheduledFocusBlocks
    }

    // For other FABs: async-loaded energy-based optimal windows
    @State private var energyBasedOptimalWindows: [(start: Double, end: Double)] = []
    @State private var isLoadingEnergyWindows = false
    
    // For focus FAB: optimal windows based on highest energy activity match
    @State private var focusOptimalWindows: [(start: Double, end: Double)] = []
    @State private var isLoadingFocusWindows = false

    // Precise actions for icon placement (deduped)
    @State private var actions: [HistoricalHealthAction] = []
    
    // Performance optimization: Cache optimal windows to prevent recalculation
    private var cachedOptimalWindows: [(start: Double, end: Double)] {
        if type == .focus {
            return focusOptimalWindows // Focus blocks use red gradient bars
        } else if !energyBasedOptimalWindows.isEmpty {
            // Use energy-based windows if available
            return energyBasedOptimalWindows
        } else {
            // Fallback to static time-based windows
            return getOptimalWindows(for: type)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header with info button (for focus only) - removed since we now use gradient bars
            
            // Timeline bar - standard height
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.15))
                    .frame(height: 32)
                
                    // For focus blocks: show red gradient bars when highest energy activity match > 50%
                    if type == .focus {
                        // Red gradient bars for optimal focus windows
                        focusOptimalWindowsView(width: geometry.size.width)
                    } else {
                        // Optimal time windows - simple colored bars with glow (for other FABs)
                optimalWindows(width: geometry.size.width)
                    }
                
                    // Activity markers with emoji icons
                activityMarkers(width: geometry.size.width)
                
                    // Current time indicator (playhead) - white with circle
                currentTimeIndicator(width: geometry.size.width)
                }
            }
            .frame(height: 32)
            
            // Hour labels positioned OUTSIDE the bar, below it
            hourLabels
        }
        .onAppear {
            if type == .focus {
                loadFocusOptimalWindows()
            } else {
                // Load energy-based optimal windows for other FABs
                loadEnergyBasedOptimalWindows()
            }
            loadActions()
        }
        .onChange(of: scheduledFocusBlocks.count) { _, _ in
            if type == .focus {
                loadFocusOptimalWindows()
            } else {
                // Reload energy-based windows when focus blocks change (affects context)
                loadEnergyBasedOptimalWindows()
            }
            loadActions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .energyStateUpdated)) { _ in
            // ✅ Refresh when energy state updates
            if type == .focus {
                loadFocusOptimalWindows()
            }
            loadActions()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("FocusBlocksChanged"))) { _ in
            // ✅ Refresh when focus blocks change
            if type == .focus {
                loadFocusOptimalWindows()
            }
            loadActions()
        }
    }
    
    @ViewBuilder
    private func optimalWindows(width: CGFloat) -> some View {
        let windows = cachedOptimalWindows // Use cached version for better performance
        ForEach(windows.indices, id: \.self) { index in
            let window = windows[index]
            let isInWindow = isCurrentTimeInWindow(window)
            
            // For focus blocks, use red gradient; for others, use type color
            let gradientColor = type == .focus ? Color.red : type.color
            let tooltipReason = getDefaultTooltipReason(for: window)
            
            // High contrast optimal window - saturated active, clear inactive
            // For focus blocks (red), use higher opacity for better visibility
            let activeOpacity = type == .focus ? 0.9 : 0.7
            let inactiveOpacity = type == .focus ? 0.7 : 0.6
            
            RoundedRectangle(cornerRadius: 6)
                .fill(
                    isInWindow ?
                    // Active window: vibrant gradient with full saturation
                    LinearGradient(
                        colors: [
                            gradientColor.opacity(activeOpacity), // High saturation top
                            gradientColor.opacity(activeOpacity * 0.8)  // Slightly less saturation bottom
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ) :
                    // Inactive window: clear but distinguishable
                    LinearGradient(
                        colors: [gradientColor.opacity(inactiveOpacity)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(
                    width: max(0, width * CGFloat(calculateWindowDuration(window)) / 24),
                    height: 28
                )
                .offset(x: width * CGFloat(window.start) / 24)
                // Dramatic saturated glow for active windows
                .shadow(
                    color: isInWindow ?
                        gradientColor.opacity(1.0) : // Full saturation for active
                        Color.gray.opacity(0.2), // Subtle gray for inactive
                    radius: isInWindow ? 24 : 2
                )
                .if(isInWindow) { view in
                    view
                        .shadow(
                            color: gradientColor.opacity(0.8), // Strong inner glow
                            radius: 12
                        )
                        .shadow(
                            color: gradientColor.opacity(0.6), // Medium glow
                            radius: 8
                        )
                        .shadow(
                            color: Color.white.opacity(0.4), // Bright white highlight
                            radius: 3
                        )
                }
                .modifier(PulseGlowModifier(intensity: isInWindow ? 1.0 : 0.5, isActive: isInWindow))
                .modifier(OptimalWindowTooltip(reason: tooltipReason))
        }
    }
    
    
    // MARK: - Load Focus Optimal Windows (async)
    /// Load optimal windows for focus blocks based on highest energy activity match > 50%
    private func loadFocusOptimalWindows() {
        guard type == .focus, !isLoadingFocusWindows else { return }
        isLoadingFocusWindows = true
        
        Task {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let currentHour = calendar.component(.hour, from: Date())
            
            // Get energy scoring engine
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            
            let energyService = PerformanceOptimizedUnifiedEnergyService.shared
            
            // Get current mitochondrial score and pillar breakdown
            let currentMitochondrialScore = await MainActor.run {
                AppStateStore.shared.energyState.currentEnergyScore
            }
            
            let pillarBreakdown = await MainActor.run {
                AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
            }
            
            // Get scientific breakdown for Neural Spark percentage
            let scientificBreakdown = await MainActor.run {
                AppStateStore.shared.energyState.cachedScientificBreakdown
            }
            
            // Get highest energy activity from onboarding settings
            let highEnergyActivityIds = UserPreferencesManager.shared.highEnergyActivities
            guard !highEnergyActivityIds.isEmpty else {
                // No high energy activities set - return empty windows
                await MainActor.run {
                    self.focusOptimalWindows = []
                    self.isLoadingFocusWindows = false
                }
                return
            }
            
            // Find the activity with highest energy demand from highEnergyActivities
            var highestEnergyActivity: FocusBlockType?
            var highestDemand: Double = 0.0
            
            for activityId in highEnergyActivityIds {
                if let focusType = FocusBlockType(rawValue: activityId) {
                    let activityType = ActivityTypeMapper.activityType(for: focusType)
                    let demand = SmartRecommendationEngine.getPersonalizedActivityDemand(
                        for: activityType,
                        hour: currentHour,
                        energyProfileManager: EnergyDataManager.shared
                    )
                    if demand > highestDemand {
                        highestDemand = demand
                        highestEnergyActivity = focusType
                    }
                }
            }
            
            guard let targetActivity = highestEnergyActivity else {
                await MainActor.run {
                    self.focusOptimalWindows = []
                    self.isLoadingFocusWindows = false
                }
                return
            }
            
            let targetActivityType = ActivityTypeMapper.activityType(for: targetActivity)
            var optimalWindows: [(start: Double, end: Double)] = []
            var currentWindowStart: Double? = nil
            
            // Process each hour
            for hour in 0..<24 {
                // ✅ ULTRADIAN RHYTHM: Respect 90-minute cycles - enforce gap after focus blocks
                let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? Date()
                var isWithinRecoveryGap = false
                
                for block in scheduledFocusBlocks {
                    if calendar.isDate(block.endTime, inSameDayAs: today) {
                        let hoursSinceBlockEnd = hourDate.timeIntervalSince(block.endTime) / 3600.0
                        // If focus block ended within last 1.5 hours (90 minutes), enforce recovery gap
                        if hoursSinceBlockEnd >= 0 && hoursSinceBlockEnd < 1.5 {
                            isWithinRecoveryGap = true
                            break
                        }
                    }
                }
                
                // Skip this hour if within recovery gap
                if isWithinRecoveryGap {
                    // Close current window if open
                    if let start = currentWindowStart {
                        optimalWindows.append((start, Double(hour)))
                        currentWindowStart = nil
                    }
                    continue
                }
                
                // Get energy score for this hour
                let energyScore: Double
                if hour == currentHour {
                    // Current hour: Use latest mitochondrial energy
                    energyScore = await energyService.getEnergyScore(for: hour, energyDisplayMode: true)
                } else {
                    // Future/Past hours: Use new future hour calculation
                    energyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                        hour: hour,
                        currentMitochondrialScore: currentMitochondrialScore,
                        currentPillarBreakdown: pillarBreakdown
                    )
                }
                
                // Get Neural Spark percentage for this hour
                let sparkPercentage = getSparkPercentage(
                    for: hour,
                    currentHour: currentHour,
                    currentScientificBreakdown: scientificBreakdown
                )
                let sparkIsLow = isSparkLow(sparkPercentage: sparkPercentage)
                
                // Fetch next-hour score for slope check (energy stability)
                let nextHourScore = energyScoringEngine.getUserEnergyScoreForFuture(
                    hour: min(hour + 1, 23),
                    currentMitochondrialScore: currentMitochondrialScore,
                    currentPillarBreakdown: pillarBreakdown
                )
                let isStable = nextHourScore >= energyScore - 0.2

                // ✅ SPARK EFFECT: Show windows when energy is high+stable OR spark is low
                var shouldShowWindow = false

                if energyScore > 4.5 && isStable {
                    // High energy AND not crashing — prime focus window
                    shouldShowWindow = true
                } else if sparkIsLow && energyScore > 3.0 {
                    // ✅ NEURAL SPARK: Focus activities can boost low spark (dopamine/motivation)
                    // If spark is low but energy is sufficient (> 3.0), show window - focus can boost spark
                    shouldShowWindow = true
                } else if energyScore < 3.0 {
                    // Energy is low - check lighter activities that can help boost energy (Spark effect)
                    let lighterActivities: [ActivityType] = [.administrative, .social] // Admin and meetings are lighter
                    for lighterActivity in lighterActivities {
                        let lighterMatch = SmartRecommendationEngine.calculateActivityMatch(
                            energyScore: energyScore,
                            activityType: lighterActivity
                        )
                        if lighterMatch > 50.0 {
                            shouldShowWindow = true
                            break
                        }
                    }
                }
                
                if shouldShowWindow {
                    // Start or extend window
                    if currentWindowStart == nil {
                        currentWindowStart = Double(hour)
                    }
                } else {
                    // Close current window if open
                    if let start = currentWindowStart {
                        optimalWindows.append((start, Double(hour)))
                        currentWindowStart = nil
                    }
                }
            }
            
            // Close any open window at the end
            if let start = currentWindowStart {
                optimalWindows.append((start, 24.0))
            }
            
            await MainActor.run {
                self.focusOptimalWindows = optimalWindows
                self.isLoadingFocusWindows = false
                
                AppLogger.info("🎯 [FOCUS_FAB] Updated optimal windows: \(optimalWindows.count) windows (highest energy activity: \(targetActivity.rawValue), match > 50%)", category: .energy)
            }
        }
    }
    
    // MARK: - Focus Optimal Windows View
    @ViewBuilder
    private func focusOptimalWindowsView(width: CGFloat) -> some View {
        let windows = focusOptimalWindows
        ForEach(windows.indices, id: \.self) { index in
            let window = windows[index]
            let isInWindow = isCurrentTimeInWindow(window)
            
            // Use red color for focus blocks
            let gradientColor = Color.red
            let tooltipReason = "Optimal focus window (highest energy activity match > 50%)"
            
            // Same style and transparency as other FABs
            let activeOpacity = 0.7
            let inactiveOpacity = 0.6
            
            RoundedRectangle(cornerRadius: 6)
                .fill(
                    isInWindow ?
                    // Active window: vibrant gradient with full saturation
                    LinearGradient(
                        colors: [
                            gradientColor.opacity(activeOpacity),
                            gradientColor.opacity(activeOpacity * 0.8)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ) :
                    // Inactive window: clear but distinguishable
                    LinearGradient(
                        colors: [gradientColor.opacity(inactiveOpacity)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(
                    width: max(0, width * CGFloat(calculateWindowDuration(window)) / 24),
                    height: 28
                )
                .offset(x: width * CGFloat(window.start) / 24)
                // Same glow effect as other FABs
                .shadow(
                    color: isInWindow ?
                        gradientColor.opacity(1.0) :
                        Color.gray.opacity(0.2),
                    radius: isInWindow ? 24 : 2
                )
                .if(isInWindow) { view in
                    view
                        .shadow(
                            color: gradientColor.opacity(0.8),
                            radius: 12
                        )
                        .shadow(
                            color: gradientColor.opacity(0.6),
                            radius: 8
                        )
                        .shadow(
                            color: Color.white.opacity(0.4),
                            radius: 3
                        )
                }
                .modifier(PulseGlowModifier(intensity: isInWindow ? 1.0 : 0.5, isActive: isInWindow))
                .modifier(OptimalWindowTooltip(reason: tooltipReason))
        }
    }
    
    // MARK: - Helper Functions
    
    // MARK: - Load Energy-Based Optimal Windows for Other FABs (async)
    private func loadEnergyBasedOptimalWindows() {
        guard type != .focus, !isLoadingEnergyWindows else { return }
        isLoadingEnergyWindows = true
        
        Task {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let currentHour = calendar.component(.hour, from: Date())
            
            // Get energy scoring engine
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            
            let energyService = PerformanceOptimizedUnifiedEnergyService.shared
            
            // Get current mitochondrial score and pillar breakdown
            let currentMitochondrialScore = await MainActor.run {
                AppStateStore.shared.energyState.currentEnergyScore
            }
            
            let pillarBreakdown = await MainActor.run {
                AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
            }
            
            // Get scientific breakdown for Neural Spark percentage
            let scientificBreakdown = await MainActor.run {
                AppStateStore.shared.energyState.cachedScientificBreakdown
            }
            
            // ✅ STEP 1: Start with time-based windows (already respects wake/sleep boundaries)
            var baseWindows = getBaseOptimalWindows(for: type)
            
            // ✅ STEP 2: Refine with energy scores (only for FABs that benefit from energy filtering)
            var refinedWindows: [(start: Double, end: Double)] = []
            
            if shouldUseEnergyRefinement(for: type) {
                // Refine time-based windows using energy scores
                for window in baseWindows {
                    var refinedWindowStart: Double? = nil
                    
                    // Process each hour within the time-based window
                    let startHour = Int(window.start)
                    let endHour = window.end > window.start ? Int(window.end) : 24
                    
                    // Handle windows that span midnight
                    let hoursToCheck: [Int]
                    if endHour > startHour {
                        hoursToCheck = Array(startHour..<endHour)
                    } else {
                        // Window spans midnight
                        hoursToCheck = Array(startHour..<24) + Array(0..<endHour)
                    }
                    
                    for hour in hoursToCheck {
                        // Get energy score for this hour
                        let score: Double
                        if hour == currentHour {
                            // Current hour: Use latest mitochondrial energy
                            score = await energyService.getEnergyScore(for: hour, energyDisplayMode: true)
                        } else {
                            // Future/Past hours: Use new future hour calculation
                            score = energyScoringEngine.getUserEnergyScoreForFuture(
                                hour: hour,
                                currentMitochondrialScore: currentMitochondrialScore,
                                currentPillarBreakdown: pillarBreakdown
                            )
                        }
                        
                        // Get Neural Spark percentage for this hour
                        let sparkPercentage = getSparkPercentage(
                            for: hour,
                            currentHour: currentHour,
                            currentScientificBreakdown: scientificBreakdown
                        )
                        
                        // Special handling for coffee: Check energy threshold AND sleep pressure AND spark
                        var isOptimal = false
                        if type == .coffee {
                            isOptimal = isCoffeeOptimal(
                                energyScore: score,
                                hour: hour,
                                scheduledFocusBlocks: scheduledFocusBlocks,
                                sparkPercentage: sparkPercentage
                            )
                        } else {
                            isOptimal = isEnergyOptimalForType(
                                score: score,
                                type: type,
                                sparkPercentage: sparkPercentage
                            )
                        }
                        
                        if isOptimal {
                            // Energy is optimal - extend or start window
                            if refinedWindowStart == nil {
                                refinedWindowStart = Double(hour)
                            }
                        } else {
                            // Energy doesn't meet criteria - close current window if open
                            if let start = refinedWindowStart {
                                refinedWindows.append((start, Double(hour)))
                                refinedWindowStart = nil
                            }
                        }
                    }
                    
                    // Close any open window at the end
                    if let start = refinedWindowStart {
                        refinedWindows.append((start, window.end))
                    }
                }
            } else {
                // Don't refine - use time-based windows as-is
                refinedWindows = baseWindows
            }
            
            // ✅ STEP 3: Apply focus block context adjustments
            if !scheduledFocusBlocks.isEmpty {
                refinedWindows = FocusBlockContextAwareOptimizer.adjustWindows(
                    refinedWindows,
                    for: type,
                    considering: scheduledFocusBlocks
                )
            }
            
            await MainActor.run {
                self.energyBasedOptimalWindows = refinedWindows
                self.isLoadingEnergyWindows = false
                
                AppLogger.info("⚡ [ENERGY_FAB] Updated \(type.rawValue) optimal windows: \(refinedWindows.count) windows (time-based + energy-filtered + focus context)", category: .energy)
            }
        }
    }
    
    // MARK: - Energy Refinement Decision
    /// Determine if a FAB type should use energy-based refinement
    private func shouldUseEnergyRefinement(for type: ActionType) -> Bool {
        switch type {
        case .coffee:
            return true // Refine: Show coffee when energy is low within morning window
        case .meals:
            return true // Refine: Show meals when energy is moderate within meal times
        case .exercise:
            return true // Refine: Exercise creates energy (Spark effect) - show when energy > 3.0 to help boost low energy
        case .recovery:
            return true // Refine: Show recovery when energy is low within recovery windows
        case .water:
            return false // Don't refine: Hydration should be consistent throughout day
        case .light:
            return false // Don't refine: Light exposure is about circadian timing, not energy
        case .movement:
            return false // Don't refine: Movement is about post-meal timing, not energy
        case .sleep:
            return false // Don't refine: Sleep is about bedtime, not energy level
        case .focus:
            return false // Already pure energy-based (handled separately)
        }
    }
    
    // MARK: - Neural Spark Helpers
    
    /// Get Neural Spark percentage for a given hour
    /// Returns 0-100% where 0% = baseline dopamine, 100% = maximum boost
    private func getSparkPercentage(for hour: Int, currentHour: Int, currentScientificBreakdown: ScientificPillarBreakdown?) -> Double {
        // For current hour, use cached breakdown if available
        if hour == currentHour, let breakdown = currentScientificBreakdown {
            return EnergyScientificLogic.calculatePillarPercentages(breakdown: breakdown).sparkPercentage
        }
        
        // For future/past hours, we estimate based on current breakdown
        // This is a simplified approach - in a full implementation, we'd calculate future spark
        // For now, we use the current spark as a proxy
        if let breakdown = currentScientificBreakdown {
            return EnergyScientificLogic.calculatePillarPercentages(breakdown: breakdown).sparkPercentage
        }
        
        // Fallback: assume moderate spark (50%)
        return 50.0
    }
    
    /// Check if Neural Spark is low (needs boosting)
    /// Threshold: < 35% indicates low spark that can be boosted by coffee, exercise, or focus
    private func isSparkLow(sparkPercentage: Double) -> Bool {
        return sparkPercentage < 35.0
    }
    
    // MARK: - Energy Threshold Helpers
    private func getEnergyThreshold(for type: ActionType) -> Double {
        switch type {
        case .water:
            return 3.0 // Hydration helps maintain energy - optimal when energy is decent
        case .meals:
            return 2.5 // Meals needed when energy is moderate (not during peak focus)
        case .coffee:
            return 3.0 // Coffee optimal when energy is dropping (needs boost) - lowered for higher ROI
        case .exercise:
            return 3.0 // Exercise optimal when energy > 3.0 (looser filter - exercise creates energy/Spark effect)
        case .recovery:
            return 2.0 // Recovery optimal when energy is low
        case .light:
            return 2.5 // Light exposure optimal in morning (circadian reset)
        case .sleep:
            return 1.5 // Sleep optimal when energy is very low
        case .movement:
            return 3.0 // Movement optimal when energy is moderate
        case .focus:
            return 4.5 // Focus blocks need high energy
        }
    }
    
    /// Enhanced coffee optimal check with sleep pressure, adenosine gap logic, and Neural Spark
    private func isCoffeeOptimal(energyScore: Double, hour: Int, scheduledFocusBlocks: [FocusBlock], sparkPercentage: Double) -> Bool {
        let threshold = getEnergyThreshold(for: .coffee) // 3.0
        
        // 1. Standard energy threshold check
        let meetsEnergyThreshold = energyScore < threshold
        
        // 2. Sleep pressure check (> 0.4 indicates high adenosine pressure)
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let hoursAwake = Double(hour) - Double(calendar.component(.hour, from: wakeTime))
        let sleepDebt = HealthKitManager.shared.sleepDebtHours
        let sleepPressure = HomeostaticPressureCalculator.calculatePressure(
            hoursAwake: max(0, hoursAwake),
            sleepDebt: sleepDebt
        )
        let meetsSleepPressure = sleepPressure > 0.4
        
        // 3. Adenosine "Gap" logic: Suggest coffee 90m before scheduled focus blocks
        // This "shields" the user from upcoming fatigue during work
        var hasAdenosineGap = false
        if !scheduledFocusBlocks.isEmpty {
            let today = calendar.startOfDay(for: Date())
            let targetHourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? Date()
            
            for block in scheduledFocusBlocks {
                if calendar.isDate(block.startTime, inSameDayAs: today) {
                    let hoursUntilBlock = block.startTime.timeIntervalSince(targetHourDate) / 3600.0
                    // If focus block is 1.5-2.5 hours away (90-150 minutes), suggest coffee now
                    if hoursUntilBlock >= 1.5 && hoursUntilBlock <= 2.5 {
                        hasAdenosineGap = true
                        break
                    }
                }
            }
        }
        
        // 4. ✅ NEURAL SPARK: Coffee can boost low spark (dopamine/motivation)
        let sparkIsLow = isSparkLow(sparkPercentage: sparkPercentage)
        
        // Coffee is optimal if: (energy < 3.0) OR (sleep pressure > 0.4) OR (adenosine gap exists) OR (spark < 35%)
        return meetsEnergyThreshold || meetsSleepPressure || hasAdenosineGap || sparkIsLow
    }
    
    private func isEnergyOptimalForType(score: Double, type: ActionType, sparkPercentage: Double) -> Bool {
        let threshold = getEnergyThreshold(for: type)
        let sparkIsLow = isSparkLow(sparkPercentage: sparkPercentage)
        
        switch type {
        case .coffee:
            // Coffee handled separately in isCoffeeOptimal()
            return false // Should not be called for coffee
        case .recovery, .sleep:
            // Recovery and sleep are optimal when energy is low
            return score < threshold
        case .water, .meals, .movement, .light:
            // These are optimal when energy is around threshold (not too high, not too low)
            return score >= threshold && score <= threshold + 1.0
        case .exercise:
            // ✅ NEURAL SPARK: Exercise can boost low spark (dopamine/BDNF)
            // Exercise creates energy (Spark effect) - show when energy > 3.0 OR spark is low
            return score > threshold || sparkIsLow
        case .focus:
            // Focus handled separately in loadFocusOptimalWindows()
            return false // Should not be called for focus
        }
    }
    
    // MARK: - Default Tooltip Reason
    private func getDefaultTooltipReason(for window: (start: Double, end: Double)) -> String {
        if type == .focus {
            return "Optimal energy window"
        } else {
            return FocusBlockContextAwareOptimizer.getTooltipReason(
                for: window,
                type: type,
                scheduledFocusBlocks: scheduledFocusBlocks
            )
        }
    }
    
    @ViewBuilder
    private func activityMarkers(width: CGFloat) -> some View {
        let calendar = Calendar.current
        GeometryReader { geometry in
            // For sleep: show icon for every hour through the duration
            if type == .sleep {
                // Check healthData.sleep array and show icon for each hour with sleep > 0
                ForEach(0..<24, id: \.self) { hour in
                    if healthData.sleep[hour] > 0 {
                        let fractionOfDay = Double(hour) / 24.0
                        let xPosition = geometry.size.width * CGFloat(fractionOfDay)
                        
                        Text(getEmojiForType(.sleep))
                            .font(.system(size: 18))
                            .position(x: xPosition, y: 16) // center of 32pt bar
                    }
                }
            } else {
                // For other types: show icons for logged actions (existing behavior)
                let filtered = actions.filter { action in
                    switch action.type {
                    case .water: return type == .water
                    case .meals: return type == .meals
                    case .coffee: return type == .coffee
                    case .exercise: return type == .exercise
                    case .sleep: return type == .sleep
                    case .light: return type == .light
                    case .recovery: return type == .recovery
                    case .focus: return type == .focus
                    default: return false
                    }
                }
                
                ForEach(filtered, id: \.timestamp) { action in
                    let comps = calendar.dateComponents([.hour, .minute], from: action.timestamp)
                    let hour = comps.hour ?? 0
                    let minute = comps.minute ?? 0
                    let fractionOfDay = (Double(hour) + Double(minute) / 60.0) / 24.0
                    let xPosition = geometry.size.width * CGFloat(fractionOfDay)
                    
                    Text(action.icon)
                        .font(.system(size: 18))
                        .position(x: xPosition, y: 16) // center of 32pt bar
                }
            }
        }
    }
    
    // MARK: - Load Actions (precise timestamps, deduped)
    private func loadActions() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let all = HistoricalHealthDataManager.shared.getActions(for: today)
        var deduped: [HistoricalHealthAction] = []
        var seen: Set<String> = []
        for action in all {
            let key = String(format: "%.0f", action.timestamp.timeIntervalSince1970)
            if !seen.contains(key) {
                deduped.append(action)
                seen.insert(key)
            }
        }
        actions = deduped
    }
    
    private func getEmojiForHour(hour: Int, type: ActionType) -> String {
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
                return mealQuality?.emoji ?? getEmojiForType(type)
            }
        }
        
        // For other types, use the default emoji
        return getEmojiForType(type)
    }
    
    private func getEmojiForType(_ type: ActionType) -> String {
        switch type {
        case .water: return "💧"
        case .meals: return "🍽️"
        case .coffee: return "☕"
        case .exercise: return "💪"
        case .sleep: return "😴"
        case .light: return "☀️"
        case .recovery: return "☘️"
        case .movement: return "🚶‍♂️"
        case .focus: return "🎯"
        }
    }
    
    @ViewBuilder
    private func currentTimeIndicator(width: CGFloat) -> some View {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        let hourFraction = Double(hour) + Double(minute) / 60.0
        
        VStack(spacing: 0) {
            // White circle at top of playhead (no time label)
            Circle()
                .fill(Color.white)
                .frame(width: 8, height: 8)
                .shadow(color: .black.opacity(0.2), radius: 2)
                .offset(y: -2)
            
            // White playhead line
            Rectangle()
                .fill(Color.white)
                .frame(width: 2, height: 28)
                .shadow(color: .black.opacity(0.3), radius: 2)
        }
        .offset(x: width * CGFloat(hourFraction) / 24 - 1, y: 0)
    }
    
    @ViewBuilder
    private var hourLabels: some View {
        GeometryReader { geometry in
            // Show key hour labels: 12a, 6a, 12p, 6p - positioned below the bar
        let labelHours = [0, 6, 12, 18]
        ForEach(labelHours, id: \.self) { hour in
            Text(formatHourLabel(hour, 0))
                    .font(.system(size: 8))
                .foregroundColor(.secondary)
                    .offset(x: geometry.size.width * CGFloat(hour) / 24 - 8, y: 0)
            }
        }
        .frame(height: 16)
    }
    
    private func formatHourLabel(_ hour: Int, _ minute: Int) -> String {
        let period = hour >= 12 ? "p" : "a"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
    
    private func getData(for type: ActionType) -> [Int] {
        switch type {
        case .water: return healthData.water
        case .meals: return healthData.meals
        case .coffee: return healthData.coffee
        case .exercise: return healthData.exercise
        case .light: return healthData.light
        case .recovery: return healthData.recovery
        case .sleep: return healthData.sleep
        case .movement: return healthData.movement
        case .focus: return healthData.focus
        }
    }
    
    private func getOptimalWindows(for type: ActionType) -> [(start: Double, end: Double)] {
        // Get base windows
        var baseWindows = getBaseOptimalWindows(for: type)
        
        // Apply focus block context adjustments (if not focus type itself)
        if type != .focus && !scheduledFocusBlocks.isEmpty {
            baseWindows = FocusBlockContextAwareOptimizer.adjustWindows(
                baseWindows,
                for: type,
                considering: scheduledFocusBlocks
            )
        }
        
        return baseWindows
    }
    
    private func getBaseOptimalWindows(for type: ActionType) -> [(start: Double, end: Double)] {
        // Use a fallback approach to handle any threading or access issues
        let calendar = Calendar.current

        // Safe access to user preferences with fallbacks
        let userPrefs = UserPreferencesManager.shared
        let wakeTime: Date
        let sleepTime: Date

        // Ensure we're accessing these safely
        if Thread.isMainThread {
            wakeTime = userPrefs.wakeTime
            sleepTime = userPrefs.sleepTime
        } else {
            // Fallback to reasonable defaults if not on main thread
            let defaultWake = calendar.date(from: DateComponents(hour: 7, minute: 0)) ?? Date()
            let defaultSleep = calendar.date(from: DateComponents(hour: 23, minute: 0)) ?? Date()
            wakeTime = defaultWake
            sleepTime = defaultSleep
        }

        let wakeHour = Double(calendar.component(.hour, from: wakeTime))
        let wakeMinute = Double(calendar.component(.minute, from: wakeTime)) / 60.0
        let sleepHour = Double(calendar.component(.hour, from: sleepTime))
        let sleepMinute = Double(calendar.component(.minute, from: sleepTime)) / 60.0
        let wakeDecimal = wakeHour + wakeMinute
        let sleepDecimal = sleepHour + sleepMinute

        switch type {
        case .water:
            // Hydration windows:
            // 1. Morning bolus: Wake to Wake + 30m (critical for metabolic efficiency after sleep dehydration)
            // 2. All day: Wake + 30m to Sleep - 2h (continuous hydration)
            // 3. Post-caffeine: Dynamic windows 15-30m after each coffee (prevents diuretic efficiency drop)
            var windows: [(start: Double, end: Double)] = []
            
            // Morning hydration window (Wake to Wake + 30m)
            let morningStart = wakeDecimal
            let morningEnd = (wakeDecimal + 0.5).truncatingRemainder(dividingBy: 24)
            windows.append((morningStart, morningEnd))
            
            // All-day window (Wake + 30m to Sleep - 2h)
            let dayStart = (wakeDecimal + 0.5).truncatingRemainder(dividingBy: 24)
            let dayEnd = (sleepDecimal - 2.0 + 24).truncatingRemainder(dividingBy: 24)
            windows.append((dayStart, dayEnd))
            
            // Post-caffeine windows (15-30m after each coffee log)
            let coffeeManager = CoffeeManager.shared
            let today = calendar.startOfDay(for: Date())
            let todayCoffeeLogs = coffeeManager.getCoffeeLogs(for: today)
            
            for coffeeLog in todayCoffeeLogs {
                let coffeeHour = Double(calendar.component(.hour, from: coffeeLog.timestamp))
                let coffeeMinute = Double(calendar.component(.minute, from: coffeeLog.timestamp)) / 60.0
                let coffeeDecimal = coffeeHour + coffeeMinute
                
                // Post-caffeine window: 15-30 minutes after coffee
                let postCoffeeStart = (coffeeDecimal + 0.25).truncatingRemainder(dividingBy: 24) // +15 min
                let postCoffeeEnd = (coffeeDecimal + 0.5).truncatingRemainder(dividingBy: 24) // +30 min
                windows.append((postCoffeeStart, postCoffeeEnd))
            }
            
            return windows

        case .meals:
            let rawWindows = getIntermittentFastingMealWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)
            // Filter: suppress meal windows during extreme energy lows (E ≤ 2.5)
            return rawWindows.filter { window in
                let midHour = Int((window.start + window.end) / 2.0) % 24
                return EnergyDataManager.shared.getTCMEnergyScore(for: midHour) > 2.5
            }

        case .coffee:
            let caffeineWindow = EnergyScoringEngine.getCaffeineWindow()
            let caffeineStartDecimal = timeToDecimal(caffeineWindow.start)
            let caffeineEndDecimal = timeToDecimal(caffeineWindow.end)

            var windows: [(start: Double, end: Double)] = []
            var winStart: Double? = nil

            for hour in 0..<24 {
                let h = Double(hour)
                let inRange: Bool
                if caffeineStartDecimal <= caffeineEndDecimal {
                    inRange = h >= caffeineStartDecimal && h < caffeineEndDecimal
                } else {
                    inRange = h >= caffeineStartDecimal || h < caffeineEndDecimal
                }
                guard inRange else {
                    if let s = winStart { windows.append((s, h)); winStart = nil }
                    continue
                }
                let hoursAfterWake = (h - wakeDecimal + 24).truncatingRemainder(dividingBy: 24)
                let sleepPressure = EnergyDataManager.shared.getSleepPressure(hoursAfterWake: hoursAfterWake)
                let energyScore = EnergyDataManager.shared.getTCMEnergyScore(for: hour)
                if energyScore < 3.5 || sleepPressure > 0.5 {
                    if winStart == nil { winStart = h }
                } else {
                    if let s = winStart { windows.append((s, h)); winStart = nil }
                }
            }
            if let s = winStart { windows.append((s, 24.0)) }
            // Fallback: if no defensive hours found, show full allowed window
            return windows.isEmpty ? [(caffeineStartDecimal, caffeineEndDecimal)] : windows

        case .exercise:
            // Window from φ₁-1.5h to φ₁+2.0h (asymmetric — ramp up earlier, taper later)
            let phi1 = EnergyDataManager.shared.getCircadianPeakHour()
            let exerciseStart = (phi1 - 1.5 + 24).truncatingRemainder(dividingBy: 24)
            let exerciseEnd = (phi1 + 2.0).truncatingRemainder(dividingBy: 24)
            return [(exerciseStart, exerciseEnd)]

        case .sleep:
            // Sleep window: 1 hour before target bedtime to 30 minutes after target wake
            let sleepStart = (sleepDecimal - 1.0 + 24).truncatingRemainder(dividingBy: 24)
            let sleepEnd = (wakeDecimal + 0.5).truncatingRemainder(dividingBy: 24)

            if sleepStart > sleepEnd {
                // Sleep window spans midnight
                return [(sleepStart, 24.0), (0.0, sleepEnd)]
            } else {
                return [(sleepStart, sleepEnd)]
            }

        case .light:
            // Morning light window — duration is chronotype-aware:
            // owls need a longer window (3h) to help shift their phase forward;
            // larks/intermediate: photoreceptors peak at wake (1.5h sufficient).
            let chronotype = EnergyDataManager.shared.currentChronotype
            let windowDuration: Double
            switch chronotype {
            case .moderateEvening, .extremeEvening:
                windowDuration = 3.0  // owls: extended window to shift phase earlier
            default:
                windowDuration = 1.5  // larks/intermediate
            }
            let morningEnd = (wakeDecimal + windowDuration).truncatingRemainder(dividingBy: 24)
            return [(wakeDecimal, morningEnd)]

        case .recovery:
            // Use RecoveryIntelligenceService for sophisticated recovery timing
            return getSophisticatedRecoveryWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)

        case .movement:
            // Post-meal movement windows: 30-minute windows after each meal
            return getPostMealMovementWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)
            
        case .focus:
            // Focus blocks use energy-based optimal windows (loaded asynchronously)
            // Return empty here, actual windows loaded in loadFocusOptimalWindows()
            return []
        }
    }

    // MARK: - Sophisticated Algorithm Integration

    /// Get intermittent fasting meal windows - synced with IntermittentFastingManager
    private func getIntermittentFastingMealWindows(wakeDecimal: Double, sleepDecimal: Double) -> [(start: Double, end: Double)] {
        let fastingManager = IntermittentFastingManager.shared
        
        // If IF is active, use the actual eating window from the manager
        if fastingManager.isActive,
           let eatingWindowStart = fastingManager.eatingWindowStart,
           let eatingWindowEnd = fastingManager.eatingWindowEnd {

            // Convert Date to decimal hours for timeline
            let startDecimal = timeToDecimal(eatingWindowStart)
            let endDecimal = timeToDecimal(eatingWindowEnd)

            // Create specific meal windows within IF eating period for more precision
            let eatingWindowDuration = endDecimal <= startDecimal ?
                (24.0 - startDecimal) + endDecimal :
                endDecimal - startDecimal

            if eatingWindowDuration <= 4.0 {
                // Short eating window (4 hours or less) - treat as single meal window
                if startDecimal <= endDecimal {
                    return [(startDecimal, endDecimal)]
                } else {
                    return [(startDecimal, 24.0), (0.0, endDecimal)]
                }
            } else {
                // Longer eating window - create specific meal periods within it
                let firstMealStart = startDecimal
                let firstMealEnd = (startDecimal + 1.5).truncatingRemainder(dividingBy: 24) // 1.5 hour window

                let secondMealStart = (startDecimal + (eatingWindowDuration * 0.6)).truncatingRemainder(dividingBy: 24)
                let secondMealEnd = (secondMealStart + 1.5).truncatingRemainder(dividingBy: 24)

                if startDecimal <= endDecimal {
                    // Normal case: eating window within same day
                    return [(firstMealStart, firstMealEnd), (secondMealStart, secondMealEnd)]
                } else {
                    // Eating window spans midnight - adjust accordingly
                    if firstMealEnd > 24.0 {
                        return [(firstMealStart, 24.0), (0.0, firstMealEnd.truncatingRemainder(dividingBy: 24)), (secondMealStart, secondMealEnd)]
                    } else {
                        return [(firstMealStart, firstMealEnd), (secondMealStart, secondMealEnd)]
                    }
                }
            }
        } else {
            // IF not active: Use standard meal timing from MealTimingManager
            let mealTimingManager = MealTimingManager.shared
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            let mealTimes = mealTimingManager.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)
            
            // Convert meal times to decimal hours
            let breakfastStart = timeToDecimal(mealTimes.breakfastStart)
            let breakfastEnd = timeToDecimal(mealTimes.breakfastEnd)
            let lunchStart = timeToDecimal(mealTimes.lunchStart)
            let lunchEnd = timeToDecimal(mealTimes.lunchEnd)
            let dinnerStart = timeToDecimal(mealTimes.dinnerStart)
            let dinnerEnd = timeToDecimal(mealTimes.dinnerEnd)
            
            return [
                (breakfastStart, breakfastEnd),
                (lunchStart, lunchEnd),
                (dinnerStart, dinnerEnd)
            ]
        }
    }

    /// Get sophisticated recovery windows using slope-based energy decline + pre-focus buffer
    private func getSophisticatedRecoveryWindows(wakeDecimal: Double, sleepDecimal: Double) -> [(start: Double, end: Double)] {
        var windows: [(start: Double, end: Double)] = []

        // A) Slope-based: show recovery when energy is declining (dE/dt < 0)
        var slopeWinStart: Double? = nil
        for hour in 0..<23 {
            let h = Double(hour)
            let isAwake: Bool
            if wakeDecimal <= sleepDecimal {
                isAwake = h >= wakeDecimal && h < sleepDecimal
            } else {
                isAwake = h >= wakeDecimal || h < sleepDecimal
            }
            guard isAwake else {
                if let s = slopeWinStart { windows.append((s, h)); slopeWinStart = nil }
                continue
            }
            let e0 = EnergyDataManager.shared.getTCMEnergyScore(for: hour)
            let e1 = EnergyDataManager.shared.getTCMEnergyScore(for: hour + 1)
            if e1 < e0 {
                if slopeWinStart == nil { slopeWinStart = h }
            } else {
                if let s = slopeWinStart { windows.append((s, h)); slopeWinStart = nil }
            }
        }
        if let s = slopeWinStart { windows.append((s, 24.0)) }

        // B) Pre-emptive buffer: 30 min before each scheduled focus block (NSDR)
        let calendar = Calendar.current
        for block in scheduledFocusBlocks where !block.isCompleted {
            guard calendar.isDateInToday(block.startTime) else { continue }
            let blockDecimal = timeToDecimal(block.startTime)
            let bufferStart = (blockDecimal - 0.5 + 24).truncatingRemainder(dividingBy: 24)
            let bufferWindow = (bufferStart, blockDecimal)
            // Add only if not already overlapping an existing window
            let alreadyCovered = windows.contains { w in
                let w1End = w.end > w.start ? w.end : w.end + 24
                let w2End = bufferWindow.1 > bufferWindow.0 ? bufferWindow.1 : bufferWindow.1 + 24
                return !(w1End <= bufferWindow.0 || w.start >= w2End)
            }
            if !alreadyCovered { windows.append(bufferWindow) }
        }

        return windows
    }

    /// Get post-meal movement windows - 30-minute windows after each meal time
    private func getPostMealMovementWindows(wakeDecimal: Double, sleepDecimal: Double) -> [(start: Double, end: Double)] {
        print("🚶‍♂️ [MOVEMENT_DEBUG] Calculating post-meal movement windows")

        // Get meal times from MealTimingManager
        let mealTimingManager = MealTimingManager.shared
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let mealTimes = mealTimingManager.calculateMealTimes(wakeTime: wakeTime, sleepTime: sleepTime)

        // Convert meal times to decimal and add 30-minute movement windows after each
        var movementWindows: [(start: Double, end: Double)] = []

        // Breakfast movement window (starts right after breakfast)
        let breakfastEnd = timeToDecimal(mealTimes.breakfastEnd)
        let breakfastMovementEnd = (breakfastEnd + 0.5).truncatingRemainder(dividingBy: 24) // +30 minutes
        movementWindows.append((breakfastEnd, breakfastMovementEnd))
        print("🚶‍♂️ [MOVEMENT_DEBUG] Breakfast movement window: \(breakfastEnd) - \(breakfastMovementEnd)")

        // Lunch movement window
        let lunchEnd = timeToDecimal(mealTimes.lunchEnd)
        let lunchMovementEnd = (lunchEnd + 0.5).truncatingRemainder(dividingBy: 24) // +30 minutes
        movementWindows.append((lunchEnd, lunchMovementEnd))
        print("🚶‍♂️ [MOVEMENT_DEBUG] Lunch movement window: \(lunchEnd) - \(lunchMovementEnd)")

        // Dinner movement window
        let dinnerEnd = timeToDecimal(mealTimes.dinnerEnd)
        let dinnerMovementEnd = (dinnerEnd + 0.5).truncatingRemainder(dividingBy: 24) // +30 minutes
        movementWindows.append((dinnerEnd, dinnerMovementEnd))
        print("🚶‍♂️ [MOVEMENT_DEBUG] Dinner movement window: \(dinnerEnd) - \(dinnerMovementEnd)")

        print("🚶‍♂️ [MOVEMENT_DEBUG] Total movement windows: \(movementWindows.count)")
        return movementWindows
    }

    /// Helper to convert Date to decimal hour format
    private func timeToDecimal(_ date: Date) -> Double {
        let calendar = Calendar.current
        let hour = Double(calendar.component(.hour, from: date))
        let minute = Double(calendar.component(.minute, from: date)) / 60.0
        return hour + minute
    }
    
    /// Calculate window duration, handling midnight-spanning windows and invalid values
    private func calculateWindowDuration(_ window: (start: Double, end: Double)) -> Double {
        // Ensure values are finite
        guard window.start.isFinite && window.end.isFinite else {
            return 0
        }
        
        if window.end >= window.start {
            // Normal window (doesn't span midnight)
            return window.end - window.start
        } else {
            // Window spans midnight
            return (24.0 - window.start) + window.end
        }
    }
    
    private func isCurrentTimeInWindow(_ window: (start: Double, end: Double)) -> Bool {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let minute = Calendar.current.component(.minute, from: currentTime)
        let currentDecimal = Double(hour) + Double(minute) / 60.0
        
        if window.start > window.end {
            // Window spans midnight
            return currentDecimal >= window.start || currentDecimal < window.end
        } else {
            return currentDecimal >= window.start && currentDecimal < window.end
        }
    }
    
}

// MARK: - Animation Modifiers

struct PulseGlowModifier: ViewModifier {
    var intensity: Double = 1.0
    var isActive: Bool = true // Only animate when user is in optimal window
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .opacity(isActive ? (isPulsing ? 1.0 * intensity : 0.4 * intensity) : 0.8 * intensity) // Dramatic contrast - full brightness to dim
            .scaleEffect(isActive ? (isPulsing ? 1.03 : 1.0) : 1.0) // More noticeable scale effect
            .animation(
                isActive ?
                .easeInOut(duration: 1.8) // Medium pace for visible pulsing
                .repeatForever(autoreverses: true) :
                .easeInOut(duration: 0.3), // Simple fade for inactive windows
                value: isPulsing
            )
            .onAppear {
                isPulsing = isActive
            }
            .onChange(of: isActive) { _, newValue in
                isPulsing = newValue
            }
    }
}

struct SparkleModifier: ViewModifier {
    @State private var sparkleOffset: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .overlay(
                // Sparkle particles
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.white.opacity(0.8))
                        .frame(width: 3, height: 3)
                        .offset(
                            x: sparkleOffset + CGFloat(index * 10),
                            y: CGFloat.random(in: -5...5)
                        )
                        .opacity(sparkleOffset > 0 ? 1.0 : 0.0)
                }
            )
            .onAppear {
                withAnimation(
                    Animation.linear(duration: 2.0)
                        .repeatForever(autoreverses: false)
                ) {
                    sparkleOffset = 50
                }
            }
    }
}

// MARK: - View Extensions

extension View {
    /// Conditionally apply a view modifier
    @ViewBuilder func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

// MARK: - Optimal Window Tooltip Modifier
struct OptimalWindowTooltip: ViewModifier {
    let reason: String
    @State private var isHovered = false
    
    func body(content: Content) -> some View {
        content
            .onTapGesture {
                isHovered.toggle()
            }
            .overlay(
                Group {
                    if isHovered {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(reason)
                                .font(.caption)
                                .padding(8)
                                .background(Color.black.opacity(0.8))
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .offset(y: -40)
                        .transition(.opacity)
                    }
                }
            )
    }
}

