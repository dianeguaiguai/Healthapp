import SwiftUI

// MARK: - FAB Timeline Card
/// Individual FAB card with icon button, label, count badge, and timeline bar
struct FABTimelineCard: View {
    let type: ActionType
    let healthData: HealthData
    let currentTime: Date
    let onAction: (ActionType) -> Void
    var onMealLogTapped: (() -> Void)? = nil
    var onFocusLogTapped: (() -> Void)? = nil
    var onRecoveryLogTapped: (() -> Void)? = nil
    var onExerciseViewTapped: (() -> Void)? = nil
    var onSleepViewTapped: (() -> Void)? = nil
    var onLightViewTapped: (() -> Void)? = nil
    var focusBlockManager: FocusBlockManager? = nil
    
    @State private var isPressed = false
    
    // Managers for animations and status
    @ObservedObject private var hydrationManager = HydrationManager.shared
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared
    @ObservedObject private var mealTimingManager = MealTimingManager.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @ObservedObject private var mealTrackingManager = MealTrackingManager.shared
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    // Animation states
    @State private var isWalkingAnimating = false
    @State private var cachedWaterProgress: Double = 0.0
    @State private var lastMonitoringState: Bool = false
    @State private var mealTrackingKey: String = "" // Track meals for onChange
    
    var body: some View {
        HStack(spacing: 12) {
            // Left: Icon (smaller and non-interactive for water/coffee/meals/focus/recovery/exercise/sleep/light, interactive for others)
            if type == .water || type == .coffee || type == .meals || type == .focus || type == .recovery || type == .exercise || type == .sleep || type == .light {
                decorativeIcon
            } else {
                fabButtonWithLabel
            }
            // Center: Timeline section
            timelineSection
            // Right: Action button (for water, coffee, meals, focus, recovery, exercise, sleep, and light types)
            if type == .water {
                WaterLogButton { amount in
                    HydrationManager.shared.logHydration(amount: amount)
                }
            } else if type == .coffee {
                CoffeeLogButton { cups in
                    // Log coffee for each cup (1 cup = 1 log entry)
                    for _ in 0..<cups {
                        CoffeeManager.shared.logCoffee()
                    }
                }
            } else if type == .meals {
                MealLogButton {
                    // Directly trigger meal input sheet
                    if let onMealLogTapped = onMealLogTapped {
                        onMealLogTapped()
                    } else {
                        onAction(type)
                    }
                }
            } else if type == .focus {
                FocusLogButton {
                    // Directly trigger focus block creation
                    if let onFocusLogTapped = onFocusLogTapped {
                        onFocusLogTapped()
                    } else {
                        onAction(type)
                    }
                }
            } else if type == .recovery {
                RecoveryLogButton {
                    // Directly trigger recovery session scheduling
                    if let onRecoveryLogTapped = onRecoveryLogTapped {
                        onRecoveryLogTapped()
                    } else {
                        onAction(type)
                    }
                }
            } else if type == .exercise {
                ExerciseViewButton {
                    // Open exercise detail sheet
                    if let onExerciseViewTapped = onExerciseViewTapped {
                        onExerciseViewTapped()
                    } else {
                        onAction(type)
                    }
                }
            } else if type == .sleep {
                SleepViewButton {
                    // Open sleep detail sheet
                    if let onSleepViewTapped = onSleepViewTapped {
                        onSleepViewTapped()
                    } else {
                        onAction(type)
                    }
                }
            } else if type == .light {
                LightViewButton {
                    // Open light insights view
                    if let onLightViewTapped = onLightViewTapped {
                        onLightViewTapped()
                    } else {
                        onAction(type)
                    }
                }
            }
        }
        .padding(12)
        .background(cardBackground)
        .overlay(
            // Allow meal size selector to extend beyond card bounds
            EmptyView()
                .allowsHitTesting(false)
        )
    }
    
    // MARK: - View Components
    
    // MARK: - Decorative Icon (Non-interactive, smaller for water/coffee/meals/focus/recovery/exercise/sleep/light)
    @ViewBuilder
    private var decorativeIcon: some View {
        VStack(spacing: 2) {
            // Smaller icon (40x40 instead of 56x56) with optimal time green circle
            ZStack {
                // For meals: Show post-meal movement monitoring (green highlight and progress ring)
                if type == .meals && isMonitoringMovement {
                    // Green circle highlight when monitoring post-meal movement
                    Circle()
                        .fill(Color.green.opacity(0.1))
                        .frame(width: 44, height: 44)
                    
                    // Countdown progress ring (smaller to fit in 44x44)
                    Circle()
                        .stroke(Color.green.opacity(0.2), lineWidth: 2)
                        .frame(width: 38, height: 38)
                    
                    Circle()
                        .trim(from: 0, to: monitoringProgress)
                        .stroke(Color.green, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 38, height: 38)
                }
                
                // Green circle when in optimal time (preserved from original design)
                // Show for meals only if not monitoring movement (to avoid overlap)
                if shouldShowOptimalBadge() && !(type == .meals && isMonitoringMovement) {
                    Circle()
                        .stroke(Color.green, lineWidth: 2.5)
                        .frame(width: 44, height: 44)
                }
                
                // ✅ NEW: Use colored circles for meals (orange), exercise (purple), and sleep (indigo)
                Circle()
                    .fill(getIconBackgroundColor())
                    .frame(width: 40, height: 40)
                    .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                
                // For meals: Show walking icon when monitoring, otherwise show emoji
                if type == .meals && isMonitoringMovement {
                    Image(systemName: "figure.walk")
                        .font(.title3)
                        .foregroundColor(.green)
                        .offset(x: isWalkingAnimating ? 1.5 : -1.5)
                } else if type == .sleep {
                    // ✅ Sleep icon with purple color and transparency
                    Text(type.emoji)
                        .font(.title3)
                        .foregroundColor(.purple.opacity(0.7)) // Purple with transparency
                } else if type == .recovery {
                    // ✅ FIX: Show active recovery icon if there's an active recovery FocusBlock
                    if let activeRecoveryIcon = getActiveRecoveryIcon() {
                        Image(systemName: activeRecoveryIcon.icon)
                            .font(.title3)
                            .foregroundColor(activeRecoveryIcon.color)
                    } else {
                        // ✅ Recovery icon with green color and transparency
                        Text(type.emoji)
                            .font(.title3)
                            .foregroundColor(.green.opacity(0.7)) // Green with transparency
                    }
                } else if type == .exercise {
                    // ✅ Exercise icon with pink color and transparency
                    Text(type.emoji)
                        .font(.title3)
                        .foregroundColor(.pink.opacity(0.7)) // Pink with transparency
                } else {
                    Text(type.emoji)
                        .font(.title3) // Smaller font
                }
            }
            
            // Status label (if needed)
            if type == .meals {
                Text(mealStatusText)
                    .font(.system(size: 8))
                    .foregroundColor(isMonitoringMovement ? .green : .secondary)
                    .lineLimit(1)
            } else if type == .sleep {
                Text(sleepQualityText)
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .onAppear {
            setupOnAppear()
        }
        .onReceive(timeUpdateService.minutePublisher) { _ in
            handleMinuteUpdate()
        }
        .onChange(of: mealTrackingKey) { _, _ in
            handleMealChange()
        }
    }
    
    // ✅ NEW: Helper to get icon background color
    private func getIconBackgroundColor() -> Color {
        switch type {
        case .water:
            return .blue    // ✅ Blue for water
        case .meals:
            return .orange  // Orange for meals
        case .coffee:
            return .brown   // Brown for coffee
        case .exercise:
            return .purple  // Purple for exercise
        case .sleep:
            return .indigo  // Indigo for sleep
        case .recovery:
            return .green   // Green for recovery
        case .light:
            return .yellow  // ✅ Yellow for light exposure
        case .focus:
            return .red     // Red for focus blocks
        default:
            return .white  // White for other types (movement)
        }
    }
    
    @ViewBuilder
    private var fabButtonWithLabel: some View {
        // Only show for non-water types (water uses decorativeIcon instead)
        VStack(spacing: 2) {
            fabButton
            statusLabel
        }
        .onAppear {
            setupOnAppear()
        }
        .onReceive(timeUpdateService.minutePublisher) { _ in
            handleMinuteUpdate()
        }
        .onChange(of: hydrationManager.dailyTotal) { _, _ in
            handleHydrationChange()
        }
        .onChange(of: mealTrackingKey) { _, _ in
            handleMealChange()
        }
        .onChange(of: healthKitManager.todayExerciseDuration) { _, _ in
            // Force view update when exercise duration changes
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("FocusBlocksChanged"))) { _ in
            // ✅ Refresh focus block FAB when blocks change
            if type == .focus {
                // Trigger view update
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .energyStateUpdated)) { _ in
            // ✅ Refresh focus block FAB when energy updates
            if type == .focus {
                // Trigger view update
            }
        }
    }
    
    private func setupOnAppear() {
        updateMealTrackingKey()
        updateAnimations()
        if type == .meals {
            lastMonitoringState = isMonitoringMovement
            if isMonitoringMovement {
                startWalkingAnimationIfNeeded()
            }
        }
    }
    
    private func handleMinuteUpdate() {
        updateMealTrackingKey()
        updateAnimations()
        if type == .meals {
            let currentMonitoring = isMonitoringMovement
            if currentMonitoring != lastMonitoringState {
                lastMonitoringState = currentMonitoring
                if currentMonitoring {
                    startWalkingAnimationIfNeeded()
                } else {
                    isWalkingAnimating = false
                }
            }
        }
    }
    
    private func updateMealTrackingKey() {
        // Create a key from meals that changes when monitoring-relevant data changes
        let key = mealTrackingManager.todaysMeals.map { meal in
            "\(meal.id.uuidString)-\(meal.postMealMovement)-\(Int(meal.timestamp.timeIntervalSince1970 / 60))"
        }.joined(separator: "|")
        mealTrackingKey = key
    }
    
    private func handleHydrationChange() {
        if type == .water {
            updateWaterProgress()
        }
    }
    
    private func handleMealChange() {
        updateMealTrackingKey()
        if type == .meals {
            let currentMonitoring = isMonitoringMovement
            if currentMonitoring != lastMonitoringState {
                lastMonitoringState = currentMonitoring
                if currentMonitoring {
                    startWalkingAnimationIfNeeded()
                } else {
                    isWalkingAnimating = false
                }
            }
        }
    }
    
    @ViewBuilder
    private var fabButton: some View {
        // Water, coffee, meals, focus, recovery, exercise, sleep, and light types no longer use this - they use decorativeIcon and log/view buttons instead
        if type != .water && type != .coffee && type != .meals && type != .focus && type != .recovery && type != .exercise && type != .sleep && type != .light {
            Button(action: handleButtonTap) {
                fabIconView
            }
            .scaleEffect(isPressed ? 0.9 : 1.0)
        }
    }
    
    @ViewBuilder
    private var statusLabel: some View {
        if type == .meals {
            Text(mealStatusText)
                .font(.system(size: 8))
                .foregroundColor(isMonitoringMovement ? .green : .secondary)
                .lineLimit(1)
        } else if type == .sleep {
            Text(sleepQualityText)
                .font(.system(size: 8))
                .foregroundColor(.secondary)
                .lineLimit(1)
        } else if type == .focus {
            // ✅ NEW: Show "Ongoing" text below focus icon when active
            if activeFocusBlock != nil, shouldShowActiveForFocusBlock() {
                Text("Ongoing")
                    .font(.system(size: 8))
                    .foregroundColor(.blue)
                    .lineLimit(1)
            }
        }
    }
    
    // For focus blocks: no longer tracking hourly activities (using gradient bars instead)
    
    @ViewBuilder
    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            labelAndValueRow
            FABTimelineBar(
                type: type,
                healthData: healthData,
                currentTime: currentTime,
                scheduledFocusBlocks: getScheduledFocusBlocks()
            )
        }
        .frame(maxWidth: .infinity)
    }
    
    // MARK: - Get Scheduled Focus Blocks
    private func getScheduledFocusBlocks() -> [FocusBlock] {
        guard let manager = focusBlockManager else { return [] }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Get today's focus blocks
        return manager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today)
        }
    }
    
    @ViewBuilder
    private var labelAndValueRow: some View {
        HStack {
            Text(type.label)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            // Show optimal badge for all types including focus
            if shouldShowOptimalBadge() {
                optimalTimeBadge
            }
            
            Spacer()
            
            valueBadge
        }
    }
    
    @ViewBuilder
    private var optimalTimeBadge: some View {
        let badgeText = type == .movement ? "Post-meal window" :
                       (type == .meals && isMonitoringMovement ? "Post-meal" : "Optimal time")
        Text(badgeText)
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundColor(.green)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(Color.green.opacity(0.2))
            )
    }
    
    @ViewBuilder
    private var valueBadge: some View {
        if type == .focus {
            focusBlockValueBadge
        } else if type == .meals {
            // For meals, show count and movement minutes
            HStack(spacing: 4) {
                Text(formatValue(for: type))
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(type.color)
                
                // Show movement minutes if any
                if totalMovementMinutes > 0 {
                    Text("•")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text("\(totalMovementMinutes)m")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(type.color.opacity(0.2))
            )
        } else {
            Text(formatValue(for: type))
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(type.color)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(type.color.opacity(0.2))
                )
        }
    }
    
    // MARK: - Focus Block Value Badge
    @ViewBuilder
    private var focusBlockValueBadge: some View {
        let cumulativeMinutes = formatValue(for: type)
        
        if let activeBlock = activeFocusBlock, shouldShowActiveForFocusBlock() {
            // ✅ FIX: Active block: Show only duration (Ongoing text moved below icon)
            if let activeDuration = getActiveBlockDuration(activeBlock) {
                Text(activeDuration)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(type.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(type.color.opacity(0.2))
                    )
            }
        } else if hasSuggestedActivity {
            // Suggested activity: Show "Optimal time" + cumulative minutes in green badge
            HStack(spacing: 6) {
                Text("Optimal time")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
                Text("•")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Text(cumulativeMinutes)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(type.color)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.green.opacity(0.2))
            )
        } else {
            // Neither: Show only cumulative focus minutes
            Text(cumulativeMinutes)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(type.color)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(type.color.opacity(0.2))
                )
        }
    }
    
    // Calculate total movement minutes from today's meals
    private var totalMovementMinutes: Int {
        mealTrackingManager.todaysMeals
            .filter { $0.postMealMovement }
            .reduce(0) { $0 + $1.movementMinutes }
    }
    
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color(.systemBackground).opacity(0.7))
            .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
    }
    
    private var mealStatusText: String {
        if isMonitoringMovement {
            return remainingTimeText
        } else {
            return checkEatingWindowOpen() ? "Open" : "Closed"
        }
    }
    
    private func handleButtonTap() {
        // Water, coffee, meals, focus, recovery, exercise, sleep, and light types no longer use this - they use log/view buttons instead
        guard type != .water && type != .coffee && type != .meals && type != .focus && type != .recovery && type != .exercise && type != .sleep && type != .light else { return }
        
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            isPressed = true
        }
        onAction(type)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            isPressed = false
        }
    }
    
    private func shouldShowOptimalBadge() -> Bool {
        // Special case for focus: check if current time is in optimal window
        if type == .focus {
            return isInFocusOptimalWindow()
        }
        
        // Special case for movement: show optimal badge during post-meal windows
        if type == .movement {
            return isMonitoringMovement
        }
        
        // Special case for meals: show optimal badge during meal windows OR when monitoring post-meal movement
        if type == .meals {
            if isMonitoringMovement {
                return true // Show during post-meal movement monitoring
            }
            // Also show during actual meal optimal windows (with precise time checking)
            let calendar = Calendar.current
            let hour = calendar.component(.hour, from: currentTime)
            let minute = calendar.component(.minute, from: currentTime)
            let currentDecimal = Double(hour) + Double(minute) / 60.0

            let windows = getOptimalWindows(for: type)
            return windows.contains { window in
                if window.start > window.end {
                    // Window spans midnight
                    return currentDecimal >= window.start || currentDecimal < window.end
                } else {
                    return currentDecimal >= window.start && currentDecimal < window.end
                }
            }
        }

        // Precise time checking for all other activity types
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let minute = calendar.component(.minute, from: currentTime)
        let currentDecimal = Double(hour) + Double(minute) / 60.0

        let windows = getOptimalWindows(for: type)

        return windows.contains { window in
            if window.start > window.end {
                // Window spans midnight
                return currentDecimal >= window.start || currentDecimal < window.end
            } else {
                return currentDecimal >= window.start && currentDecimal < window.end
            }
        }
    }
    
    /// Check if current time is in focus optimal window
    /// Uses the same logic as FABTimelineBar to determine optimal windows
    private func isInFocusOptimalWindow() -> Bool {
        guard type == .focus else { return false }
        
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        
        // Get highest energy activity from onboarding settings
        let highEnergyActivityIds = UserPreferencesManager.shared.highEnergyActivities
        guard !highEnergyActivityIds.isEmpty else { return false }
        
        // Find the activity with highest energy demand
        var highestEnergyActivity: FocusBlockType?
        var highestDemand: Double = 0.0
        
        for activityId in highEnergyActivityIds {
            if let focusType = FocusBlockType(rawValue: activityId) {
                let activityType = ActivityTypeMapper.activityType(for: focusType)
                let demand = SmartRecommendationEngine.getPersonalizedActivityDemand(
                    for: activityType,
                    hour: hour,
                    energyProfileManager: EnergyDataManager.shared
                )
                if demand > highestDemand {
                    highestDemand = demand
                    highestEnergyActivity = focusType
                }
            }
        }
        
        guard let targetActivity = highestEnergyActivity else { return false }
        
        // Check ultradian rhythm - skip if within 90 minutes after a focus block
        let today = calendar.startOfDay(for: currentTime)
        for block in getScheduledFocusBlocks() {
            if calendar.isDate(block.endTime, inSameDayAs: today) {
                let hoursSinceBlockEnd = currentTime.timeIntervalSince(block.endTime) / 3600.0
                if hoursSinceBlockEnd >= 0 && hoursSinceBlockEnd < 1.5 {
                    return false // Within recovery gap
                }
            }
        }
        
        // Get energy score for current hour (synchronously)
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        let currentHour = calendar.component(.hour, from: Date())
        let energyScore: Double
        if hour == currentHour {
            // Use current cached score from AppStateStore
            energyScore = AppStateStore.shared.energyState.currentEnergyScore
        } else {
            // Use future hour calculation
            let currentMitochondrialScore = AppStateStore.shared.energyState.currentEnergyScore
            let pillarBreakdown = AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown
            energyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                hour: hour,
                currentMitochondrialScore: currentMitochondrialScore,
                currentPillarBreakdown: pillarBreakdown
            )
        }
        
                // Get Neural Spark percentage for current hour
                let scientificBreakdown = AppStateStore.shared.energyState.cachedScientificBreakdown
                let sparkPercentage: Double
                if let breakdown = scientificBreakdown {
                    sparkPercentage = EnergyScientificLogic.calculatePillarPercentages(breakdown: breakdown).sparkPercentage
                } else {
                    sparkPercentage = 50.0 // Fallback
                }
                let sparkIsLow = sparkPercentage < 35.0
                
                // Calculate match score for highest energy activity
                let targetActivityType = ActivityTypeMapper.activityType(for: targetActivity)
                let matchScore = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: energyScore,
                    activityType: targetActivityType
                )
                
                // ✅ NEURAL SPARK: Focus activities can boost low spark (dopamine/motivation)
                if matchScore > 50.0 {
                    return true
                } else if sparkIsLow && energyScore > 3.0 {
                    // If spark is low but energy is sufficient (> 3.0), show window - focus can boost spark
                    return true
                } else if energyScore < 3.0 {
                    // Energy is low - check lighter activities (admin, meetings) that can help boost energy
                    let lighterActivities: [ActivityType] = [.administrative, .social]
                    for lighterActivity in lighterActivities {
                        let lighterMatch = SmartRecommendationEngine.calculateActivityMatch(
                            energyScore: energyScore,
                            activityType: lighterActivity
                        )
                        if lighterMatch > 50.0 {
                            return true
                        }
                    }
                }
                
                return false
    }
    
    private func getOptimalWindows(for type: ActionType) -> [(start: Double, end: Double)] {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let wakeHour = Double(calendar.component(.hour, from: wakeTime))
        let wakeMinute = Double(calendar.component(.minute, from: wakeTime)) / 60.0
        let sleepHour = Double(calendar.component(.hour, from: sleepTime))
        let sleepMinute = Double(calendar.component(.minute, from: sleepTime)) / 60.0
        let wakeDecimal = wakeHour + wakeMinute
        let sleepDecimal = sleepHour + sleepMinute

        switch type {
        case .water:
            // Hydration: 30 minutes after wake to 2 hours before sleep
            let startTime = (wakeDecimal + 0.5).truncatingRemainder(dividingBy: 24)
            let endTime = (sleepDecimal - 2.0 + 24).truncatingRemainder(dividingBy: 24)
            return [(startTime, endTime)]

        case .meals:
            // Enhanced meal timing with intermittent fasting consideration
            return getIntermittentFastingMealWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)

        case .coffee:
            // Use EnergyScoringEngine's sophisticated caffeine window
            let caffeineWindow = EnergyScoringEngine.getCaffeineWindow()
            let startDecimal = timeToDecimal(caffeineWindow.start)
            let endDecimal = timeToDecimal(caffeineWindow.end)
            return [(startDecimal, endDecimal)]

        case .exercise:
            // Dual peak system: morning AND afternoon optimal windows
            let morningStart = (wakeDecimal + 2.0).truncatingRemainder(dividingBy: 24) // Cortisol peak
            let morningEnd = (wakeDecimal + 4.0).truncatingRemainder(dividingBy: 24)
            let afternoonStart = (wakeDecimal + 8.0).truncatingRemainder(dividingBy: 24) // Body temp peak
            let afternoonEnd = (wakeDecimal + 10.0).truncatingRemainder(dividingBy: 24)
            return [(morningStart, morningEnd), (afternoonStart, afternoonEnd)]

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
            // Light exposure: Critical morning window (wake to wake+2h) - bright light for circadian reset
            let morningStart = wakeDecimal
            let morningEnd = (wakeDecimal + 2.0).truncatingRemainder(dividingBy: 24)

            return [(morningStart, morningEnd)]

        case .recovery:
            // Use RecoveryIntelligenceService for sophisticated recovery timing
            return getSophisticatedRecoveryWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)

        case .movement:
            // Post-meal movement windows: 30-minute windows after each meal
            return getPostMealMovementWindows(wakeDecimal: wakeDecimal, sleepDecimal: sleepDecimal)
            
        case .focus:
            // Focus blocks use energy-based optimal windows (loaded asynchronously in FABTimelineBar)
            // Return empty here, actual windows loaded in FABTimelineBar.loadFocusOptimalWindows()
            return []
        }
    }
    
    // MARK: - Value Formatting
    
    private func formatValue(for type: ActionType) -> String {
        switch type {
        case .water:
            // Water in ml, convert to L if > 1000
            let count = healthData.totalCount(for: type)
            if count >= 1000 {
                let liters = Double(count) / 1000.0
                return String(format: "%.1fL", liters)
            } else {
                return "\(count)ml"
            }
        case .meals:
            return "\(healthData.totalCount(for: type))"
        case .coffee:
            return "\(healthData.totalCount(for: type))"
        case .exercise:
            // Exercise: Combine HealthKit workouts and scheduled FocusBlocks
            let healthKitMinutes = Int(healthKitManager.todayExerciseDuration / 60)
            var totalMinutes = healthKitMinutes
            
            // Add exercise from scheduled FocusBlocks (using actualDuration when available)
            if let focusBlockManager = focusBlockManager {
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: currentTime)
                
                let todayExerciseBlocks = focusBlockManager.focusBlocks.filter { block in
                    calendar.isDate(block.startTime, inSameDayAs: today) &&
                    block.type == .exercise
                }
                
                for block in todayExerciseBlocks {
                    // Use actualDuration if available (completed early/late), otherwise use planned duration
                    let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
                    totalMinutes += blockMinutes
                }
            }
            
            return formatMinutesToHours(totalMinutes)
        case .sleep:
            // ✅ FIX: Use lastNightSleep directly from HealthKitManager instead of healthData.totalCount
            // healthData.sleep array is for timeline visualization and may be empty if bedtime/wakeTime are nil
            // But lastNightSleep is always set when sleep data exists
            let sleepMinutes = Int(healthKitManager.lastNightSleep / 60)
            return formatMinutesToHours(sleepMinutes)
        case .light:
            // Light exposure in minutes
            let count = healthData.totalCount(for: type)
            return "\(count)min"
        case .recovery:
            // ✅ FIX: Always merge CloudKit + manager for recovery
            // Start with CloudKit data (base data from reinstall)
            var totalMinutes = 0
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: currentTime)
            
            // Load CloudKit recovery actions (use getActions to access metadata)
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: today)
            let allRecoveryActions = cloudKitActions.filter { $0.type == .recovery }
            
            // ✅ FIX: Deduplicate by minute and prefer actualDuration from matching recovery blocks, then longest duration
            let recoveryActions: [HistoricalHealthAction] = {
                var buckets: [String: [HistoricalHealthAction]] = [:]
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd HH:mm"
                for action in allRecoveryActions {
                    let key = df.string(from: action.timestamp)
                    buckets[key, default: []].append(action)
                }
                func dur(_ a: HistoricalHealthAction) -> Int {
                    if let md = a.metadata?["duration"], let d = Int(md) { return d }
                    return 25
                }
                return buckets.values.compactMap { bucket in
                    guard let anyAction = bucket.first else { return nil }
                    let minuteStart = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: anyAction.timestamp)) ?? anyAction.timestamp
                    
                    // If there is a matching recovery block at this minute, use its actual/planned duration
                    if let fbm = focusBlockManager,
                       let block = fbm.focusBlocks.first(where: {
                           abs($0.startTime.timeIntervalSince(minuteStart)) < 60 &&
                           $0.type == .recovery
                       }) {
                        let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
                        return HistoricalHealthAction(
                            date: anyAction.date,
                            hour: anyAction.hour,
                            minute: anyAction.minute,
                            type: .recovery,
                            icon: anyAction.icon,
                            timestamp: anyAction.timestamp,
                            metadata: ["duration": "\(blockMinutes)"]
                        )
                    }
                    
                    // Otherwise keep the longest duration in this minute (prefer metadata)
                    if let withMeta = bucket.filter({ $0.metadata?["duration"] != nil })
                        .max(by: { dur($0) < dur($1) }) {
                        return withMeta
                    }
                    return bucket.max(by: { dur($0) < dur($1) })
                }
            }()
            if allRecoveryActions.count != recoveryActions.count {
                AppLogger.warning("[FABTimelineCard] ⚠️ Deduplicated \(allRecoveryActions.count) recovery actions to \(recoveryActions.count) unique actions", category: .energy)
            }
            
            // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
            var cloudKitMinutes = 0
            AppLogger.debug("[FABTimelineCard] 🔍 Found \(recoveryActions.count) unique recovery actions in CloudKit for today", category: .energy)
            for (index, action) in recoveryActions.enumerated() {
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "HH:mm"
                let timeStr = dateFormatter.string(from: action.timestamp)
                
                // Check if duration is stored in metadata
                if let metadata = action.metadata,
                   let durationString = metadata["duration"],
                   let duration = Int(durationString) {
                    // Use actual duration from CloudKit metadata
                    cloudKitMinutes += duration
                    AppLogger.debug("[FABTimelineCard] 🔍 Recovery action #\(index + 1): \(timeStr) - \(duration)min (from metadata)", category: .energy)
                } else {
                    // Fallback: estimate 25 min per session (for old data without duration)
                    cloudKitMinutes += 25
                    AppLogger.debug("[FABTimelineCard] 🔍 Recovery action #\(index + 1): \(timeStr) - 25min (estimated, no metadata)", category: .energy)
                }
            }
            totalMinutes += cloudKitMinutes
            AppLogger.debug("[FABTimelineCard] 🔍 Total CloudKit recovery: \(cloudKitMinutes)min from \(recoveryActions.count) actions", category: .energy)
            
            // ✅ FIX: Then ADD manager data on top (new actions from FAB)
            // Add recovery from FocusBlocks (using actualDuration when available)
            if let focusBlockManager = focusBlockManager {
                let todayRecoveryBlocks = focusBlockManager.focusBlocks.filter { block in
                    calendar.isDate(block.startTime, inSameDayAs: today) &&
                    block.type == .recovery
                }
                AppLogger.debug("[FABTimelineCard] 🔍 Found \(todayRecoveryBlocks.count) recovery blocks in FocusBlockManager for today", category: .energy)
                
                for (index, block) in todayRecoveryBlocks.enumerated() {
                    let dateFormatter = DateFormatter()
                    dateFormatter.dateFormat = "HH:mm"
                    let blockTimeStr = dateFormatter.string(from: block.startTime)
                    let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
                    
                    // ✅ FIX: Check if this block already exists in CloudKit (within 1 minute tolerance)
                    // Find ALL matching CloudKit actions to handle duplicates
                    let matchingCloudKitActions = recoveryActions.filter { cloudKitAction in
                        abs(cloudKitAction.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
                    }
                    
                    if !matchingCloudKitActions.isEmpty {
                        // Block exists in CloudKit - calculate total duration from ALL matching actions
                        let totalCloudKitDuration = matchingCloudKitActions.reduce(0) { total, action in
                            let duration = action.metadata?["duration"].flatMap { Int($0) } ?? 25
                            return total + duration
                        }
                        
                        let cloudKitTimeStr = dateFormatter.string(from: matchingCloudKitActions[0].timestamp)
                        let timeDiff = abs(matchingCloudKitActions[0].timestamp.timeIntervalSince(block.startTime))
                        
                        // Block exists in CloudKit - use actualDuration if available (more accurate than CloudKit)
                        if let actualDuration = block.actualDuration {
                            // Block was stopped early/late - replace ALL matching CloudKit durations with actual duration
                            let actualMinutes = Int(actualDuration / 60)
                            // Replace: subtract ALL matching CloudKit durations, add actual duration once
                            totalMinutes = totalMinutes - totalCloudKitDuration + actualMinutes
                            AppLogger.debug("[FABTimelineCard] 🔍 Recovery block #\(index + 1): \(blockTimeStr) - MATCHED \(matchingCloudKitActions.count) CloudKit action(s) at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Replacing \(totalCloudKitDuration)min with actual \(actualMinutes)min", category: .energy)
                        } else {
                            // No actualDuration - CloudKit duration is already counted, but we need to handle duplicates
                            if matchingCloudKitActions.count > 1 {
                                // Multiple duplicates - subtract extras
                                let extraDuration = totalCloudKitDuration - (matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 25)
                                totalMinutes = totalMinutes - extraDuration
                                AppLogger.debug("[FABTimelineCard] 🔍 Recovery block #\(index + 1): \(blockTimeStr) - MATCHED \(matchingCloudKitActions.count) CloudKit action(s) at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Removing \(extraDuration)min from duplicates, using \(matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 25)min", category: .energy)
                            } else {
                                // Single match - CloudKit duration is already counted
                                let cloudKitDuration = matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 25
                                AppLogger.debug("[FABTimelineCard] 🔍 Recovery block #\(index + 1): \(blockTimeStr) - MATCHED CloudKit action at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Using CloudKit \(cloudKitDuration)min (block has \(blockMinutes)min but no actualDuration)", category: .energy)
                            }
                        }
                    } else {
                        // This is a new block not yet in CloudKit - add it
                        // Use actualDuration if available (completed early/late), otherwise use planned duration
                        AppLogger.debug("[FABTimelineCard] 🔍 Recovery block #\(index + 1): \(blockTimeStr) - NEW (not in CloudKit) - Adding \(blockMinutes)min", category: .energy)
                        totalMinutes += blockMinutes
                    }
                }
            }
            
            // Also add recovery from RecoveryTrackingService
            let recoveryTrackingService = RecoveryTrackingService()
            let todaySessions = recoveryTrackingService.recoveryHistory.filter { session in
                // suggestedAt is always present (non-Optional), so we check actualStartTime first
                let startTime = session.actualStartTime ?? session.suggestedAt
                return calendar.isDate(startTime, inSameDayAs: today) &&
                       (session.userResponse == .started || session.userResponse == .completed)
            }
            AppLogger.debug("[FABTimelineCard] 🔍 Found \(todaySessions.count) recovery sessions in RecoveryTrackingService for today", category: .energy)
            
            for (index, session) in todaySessions.enumerated() {
                let startTime = session.actualStartTime ?? session.suggestedAt
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "HH:mm"
                let timeStr = dateFormatter.string(from: startTime)
                
                if let actualDuration = session.actualDuration {
                    let sessionMinutes = Int(actualDuration / 60.0)
                    totalMinutes += sessionMinutes
                    AppLogger.debug("[FABTimelineCard] 🔍 Recovery session #\(index + 1): \(timeStr) - \(sessionMinutes)min (from actualDuration)", category: .energy)
                } else if let completedAt = session.completedAt {
                    // suggestedAt is always present (non-Optional), so we check actualStartTime first
                    let duration = completedAt.timeIntervalSince(startTime)
                    let sessionMinutes = Int(duration / 60.0)
                    totalMinutes += sessionMinutes
                    AppLogger.debug("[FABTimelineCard] 🔍 Recovery session #\(index + 1): \(timeStr) - \(sessionMinutes)min (calculated from completedAt)", category: .energy)
                } else {
                    totalMinutes += 20 // Default 20 min
                    AppLogger.debug("[FABTimelineCard] 🔍 Recovery session #\(index + 1): \(timeStr) - 20min (default estimate)", category: .energy)
                }
            }
            
            // Log merge result
            let managerMinutes = totalMinutes - cloudKitMinutes
            if cloudKitMinutes > 0 || managerMinutes > 0 {
                AppLogger.debug("[FABTimelineCard] Merged recovery: \(cloudKitMinutes)min CloudKit + \(managerMinutes)min manager = \(totalMinutes)min total", category: .energy)
            }
            
            return formatMinutesToHours(totalMinutes)

        case .movement:
            // Post-meal movement quality score
            let totalScore = healthData.totalCount(for: type)
            if totalScore == 0 {
                return "None"
            } else {
                return "Score \(totalScore)"
            }
        case .focus:
            // ✅ FIX: Always merge CloudKit + manager for focus
            // Start with CloudKit data (base data from reinstall)
            var totalMinutes = 0
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: currentTime)
            
            // Load CloudKit focus actions (use getActions to access metadata)
            let historicalManager = HistoricalHealthDataManager.shared
            let cloudKitActions = historicalManager.getActions(for: today)
            let allFocusActions = cloudKitActions.filter { $0.type == .focus }
            
            // ✅ FIX: Deduplicate by minute and prefer actualDuration from matching blocks, then longest duration
            let focusActions: [HistoricalHealthAction] = {
                var buckets: [String: [HistoricalHealthAction]] = [:]
                let df = DateFormatter()
                df.dateFormat = "yyyy-MM-dd HH:mm"
                for action in allFocusActions {
                    let key = df.string(from: action.timestamp)
                    buckets[key, default: []].append(action)
                }
                func dur(_ a: HistoricalHealthAction) -> Int {
                    if let md = a.metadata?["duration"], let d = Int(md) { return d }
                    return 35
                }
                return buckets.values.compactMap { bucket in
                    guard let anyAction = bucket.first else { return nil }
                    let minuteStart = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: anyAction.timestamp)) ?? anyAction.timestamp
                    
                    // If there is a matching focus block at this minute, use its actual/planned duration
                    if let fbm = focusBlockManager,
                       let block = fbm.focusBlocks.first(where: {
                           abs($0.startTime.timeIntervalSince(minuteStart)) < 60 &&
                           $0.type != .recovery && $0.type != .exercise
                       }) {
                        let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
                        return HistoricalHealthAction(
                            date: anyAction.date,
                            hour: anyAction.hour,
                            minute: anyAction.minute,
                            type: .focus,
                            icon: anyAction.icon,
                            timestamp: anyAction.timestamp,
                            metadata: ["duration": "\(blockMinutes)"]
                        )
                    }
                    
                    // Otherwise keep the longest duration in this minute (prefer metadata)
                    if let withMeta = bucket.filter({ $0.metadata?["duration"] != nil })
                        .max(by: { dur($0) < dur($1) }) {
                        return withMeta
                    }
                    return bucket.max(by: { dur($0) < dur($1) })
                }
            }()
            if allFocusActions.count != focusActions.count {
                AppLogger.warning("[FABTimelineCard] ⚠️ Deduplicated \(allFocusActions.count) focus actions to \(focusActions.count) unique actions", category: .energy)
            }
            
            // ✅ FIX: Use duration from CloudKit metadata if available, otherwise estimate
            var cloudKitMinutes = 0
            AppLogger.debug("[FABTimelineCard] 🔍 Found \(focusActions.count) unique focus actions in CloudKit for today", category: .energy)
            for (index, action) in focusActions.enumerated() {
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "HH:mm"
                let timeStr = dateFormatter.string(from: action.timestamp)
                
                // Check if duration is stored in metadata
                if let metadata = action.metadata,
                   let durationString = metadata["duration"],
                   let duration = Int(durationString) {
                    // Use actual duration from CloudKit metadata
                    cloudKitMinutes += duration
                    AppLogger.debug("[FABTimelineCard] 🔍 Focus action #\(index + 1): \(timeStr) - \(duration)min (from metadata)", category: .energy)
                } else {
                    // Fallback: estimate 35 min per session (for old data without duration)
                    cloudKitMinutes += 35
                    AppLogger.debug("[FABTimelineCard] 🔍 Focus action #\(index + 1): \(timeStr) - 35min (estimated, no metadata)", category: .energy)
                }
            }
            totalMinutes += cloudKitMinutes
            AppLogger.debug("[FABTimelineCard] 🔍 Total CloudKit focus: \(cloudKitMinutes)min from \(focusActions.count) actions", category: .energy)
            
            // ✅ FIX: Then ADD manager data on top (new actions from FAB)
            if let focusBlockManager = focusBlockManager {
                // Get today's focus blocks (excluding exercise and recovery, which are tracked separately)
                let todayFocusBlocks = focusBlockManager.focusBlocks.filter { block in
                    calendar.isDate(block.startTime, inSameDayAs: today) &&
                    block.type != .exercise &&
                    block.type != .recovery
                }
                AppLogger.debug("[FABTimelineCard] 🔍 Found \(todayFocusBlocks.count) focus blocks in FocusBlockManager for today", category: .energy)
                
                for (index, block) in todayFocusBlocks.enumerated() {
                    let dateFormatter = DateFormatter()
                    dateFormatter.dateFormat = "HH:mm"
                    let blockTimeStr = dateFormatter.string(from: block.startTime)
                    let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
                    
                    // ✅ FIX: Check if this block already exists in CloudKit (within 1 minute tolerance)
                    // Find ALL matching CloudKit actions to handle duplicates
                    let matchingCloudKitActions = focusActions.filter { cloudKitAction in
                        abs(cloudKitAction.timestamp.timeIntervalSince(block.startTime)) < 60.0 // 1 minute tolerance
                    }
                    
                    if !matchingCloudKitActions.isEmpty {
                        // Block exists in CloudKit - calculate total duration from ALL matching actions
                        let totalCloudKitDuration = matchingCloudKitActions.reduce(0) { total, action in
                            let duration = action.metadata?["duration"].flatMap { Int($0) } ?? 35
                            return total + duration
                        }
                        
                        let cloudKitTimeStr = dateFormatter.string(from: matchingCloudKitActions[0].timestamp)
                        let timeDiff = abs(matchingCloudKitActions[0].timestamp.timeIntervalSince(block.startTime))
                        
                        // Block exists in CloudKit - use actualDuration if available (more accurate than CloudKit)
                        if let actualDuration = block.actualDuration {
                            // Block was stopped early/late - replace ALL matching CloudKit durations with actual duration
                            let actualMinutes = Int(actualDuration / 60)
                            // Replace: subtract ALL matching CloudKit durations, add actual duration once
                            totalMinutes = totalMinutes - totalCloudKitDuration + actualMinutes
                            AppLogger.debug("[FABTimelineCard] 🔍 Focus block #\(index + 1): \(blockTimeStr) - MATCHED \(matchingCloudKitActions.count) CloudKit action(s) at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Replacing \(totalCloudKitDuration)min with actual \(actualMinutes)min", category: .energy)
                        } else {
                            // No actualDuration - CloudKit duration is already counted, but we need to handle duplicates
                            if matchingCloudKitActions.count > 1 {
                                // Multiple duplicates - subtract extras
                                let extraDuration = totalCloudKitDuration - (matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 35)
                                totalMinutes = totalMinutes - extraDuration
                                AppLogger.debug("[FABTimelineCard] 🔍 Focus block #\(index + 1): \(blockTimeStr) - MATCHED \(matchingCloudKitActions.count) CloudKit action(s) at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Removing \(extraDuration)min from duplicates, using \(matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 35)min", category: .energy)
                            } else {
                                // Single match - CloudKit duration is already counted
                                let cloudKitDuration = matchingCloudKitActions[0].metadata?["duration"].flatMap { Int($0) } ?? 35
                                AppLogger.debug("[FABTimelineCard] 🔍 Focus block #\(index + 1): \(blockTimeStr) - MATCHED CloudKit action at \(cloudKitTimeStr) (diff: \(Int(timeDiff))s) - Using CloudKit \(cloudKitDuration)min (block has \(blockMinutes)min but no actualDuration)", category: .energy)
                            }
                        }
                    } else {
                        // This is a new block not yet in CloudKit - add it
                        // Use actualDuration if available (completed early/late), otherwise use planned duration
                        AppLogger.debug("[FABTimelineCard] 🔍 Focus block #\(index + 1): \(blockTimeStr) - NEW (not in CloudKit) - Adding \(blockMinutes)min", category: .energy)
                        totalMinutes += blockMinutes
                    }
                }
            }
            
            // Log merge result
            let managerMinutes = totalMinutes - cloudKitMinutes
            if cloudKitMinutes > 0 || managerMinutes > 0 {
                AppLogger.debug("[FABTimelineCard] Merged focus: \(cloudKitMinutes)min CloudKit + \(managerMinutes)min manager = \(totalMinutes)min total", category: .energy)
            }
            
            return formatMinutesToHours(totalMinutes)
        }
    }
    
    private func formatMinutesToHours(_ minutes: Int) -> String {
        if minutes == 0 {
            return "0m"
        }
        let hours = minutes / 60
        let mins = minutes % 60
        
        if hours > 0 && mins > 0 {
            return "\(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h"
        } else {
            return "\(mins)m"
        }
    }
    
    // MARK: - Icon Views with Animations
    
    @ViewBuilder
    private var fabIconView: some View {
        ZStack {
            // Green circle when in optimal time OR has active focus block (excluding recovery/exercise)
            if shouldShowOptimalBadge() || (type == .focus && activeFocusBlock != nil && shouldShowActiveForFocusBlock()) {
                Circle()
                    .stroke(Color.green, lineWidth: 3)
                    .frame(width: 62, height: 62)
            }
            
            // Icon based on type
            iconContentView
        }
    }
    
    @ViewBuilder
    private var iconContentView: some View {
        switch type {
        case .water:
            waterProgressCircle
        case .meals:
            mealStatusIcon
        case .sleep:
            sleepStatusIcon
        case .movement:
            movementStatusIcon
        case .focus:
            focusBlockIcon
        default:
            defaultIcon
        }
    }
    
    @ViewBuilder
    private var waterProgressCircle: some View {
        // White circle with emoji
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            Text(type.emoji)
                .font(.title2)
        }
    }
    
    @ViewBuilder
    private var mealStatusIcon: some View {
        let monitoringMovement = isMonitoringMovement
        
        ZStack {
            // Green circle highlight when monitoring post-meal movement
            if monitoringMovement {
                Circle()
                    .fill(Color.green.opacity(0.1))
                    .frame(width: 56, height: 56)
                
                // Countdown progress ring (smaller to avoid overlap with optimal time circle)
                Circle()
                    .stroke(Color.green.opacity(0.2), lineWidth: 2.5)
                    .frame(width: 50, height: 50)
                
                Circle()
                    .trim(from: 0, to: monitoringProgress)
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 50, height: 50)
            }
            
            Circle()
                .fill(Color.white)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            if monitoringMovement {
                // Animated walking figure - keep functional behavior
                Image(systemName: "figure.walk")
                    .font(.title3)
                    .foregroundColor(.green)
                    .offset(x: isWalkingAnimating ? 1.5 : -1.5)
            } else {
                // Standard meal icon (fork and knife)
                Image(systemName: "fork.knife")
                    .font(.title2)
                    .foregroundColor(.primary)
            }
        }
    }
    
    @ViewBuilder
    private var sleepStatusIcon: some View {
        // Indigo circle with purple emoji (with transparency)
        ZStack {
            Circle()
                .fill(Color.indigo)  // Indigo background
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            Text(type.emoji)
                .font(.title2)
                .foregroundColor(.purple.opacity(0.7))  // ✅ Purple icon with transparency
        }
    }

    @ViewBuilder
    private var movementStatusIcon: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)

            if isMonitoringMovement {
                // Animated walking figure during post-meal window
                Image(systemName: "figure.walk")
                    .font(.title2)
                    .foregroundColor(.green)
                    .offset(x: isWalkingAnimating ? 2 : -2)
                    .onAppear {
                        startWalkingAnimationIfNeeded()
                    }
            } else {
                // Static walking figure when not monitoring
                Text(type.emoji)
                    .font(.title2)
            }
        }
    }

    @ViewBuilder
    private var focusBlockIcon: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            // Always show the focus emoji (no activity-specific icons)
            if activeFocusBlock != nil {
                // Show focus emoji when active
                Text(type.emoji)
                    .font(.title2)
            } else {
                // Gray icon when not active
                Text(type.emoji)
                    .font(.title2)
                    .foregroundColor(.gray)
            }
        }
    }
    
    /// Get formatted duration for active focus block
    private func getActiveBlockDuration(_ block: FocusBlock) -> String? {
        let now = currentTime
        let elapsed = now.timeIntervalSince(block.startTime)
        let elapsedMinutes = Int(elapsed / 60)
        
        guard elapsedMinutes > 0 else { return nil }
        
        if elapsedMinutes >= 60 {
            let hours = elapsedMinutes / 60
            let minutes = elapsedMinutes % 60
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        } else {
            return "\(elapsedMinutes)m"
        }
    }

    @ViewBuilder
    private var defaultIcon: some View {
        // Colored circle with emoji for different types
        ZStack {
            Circle()
                .fill(getIconBackgroundColor())  // ✅ Use colored background
                .frame(width: 56, height: 56)
                .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
            
            // ✅ Apply color and transparency to emoji based on type
            if type == .recovery {
                Text(type.emoji)
                    .font(.title2)
                    .foregroundColor(.green.opacity(0.7)) // Green with transparency
            } else if type == .exercise {
                Text(type.emoji)
                    .font(.title2)
                    .foregroundColor(.pink.opacity(0.7)) // Pink with transparency
            } else {
                Text(type.emoji)
                    .font(.title2)
            }
        }
    }
    
    // MARK: - Helper Functions
    
    // MARK: - Focus Block Helpers
    
    /// Get active focus block
    private var activeFocusBlock: FocusBlock? {
        guard let manager = focusBlockManager else { return nil }
        return manager.getActiveBlock()
    }
    
    /// Check if active focus block should be shown in focus FAB
    /// Only show for the 5 smart schedule types: Deep Work, Creative, Learning, Meeting, Admin
    /// Recovery and Exercise blocks should NOT show as active in focus FAB
    private func shouldShowActiveForFocusBlock() -> Bool {
        guard let activeBlock = activeFocusBlock else { return false }
        // Only show active for the 5 types shown in smart schedule UI
        switch activeBlock.type {
        case .deepWork, .creative, .learning, .meeting, .admin:
            return true
        case .recovery, .exercise:
            return false // Don't show active for recovery/exercise in focus FAB
        }
    }
    
    /// Check if there's a suggested activity for current hour
    /// Note: No longer used since we show gradient bars instead of icons
    private var hasSuggestedActivity: Bool {
        return false // Gradient bars are shown instead of activity icons
    }
    
    /// Get suggested activity emoji for current hour
    /// Note: No longer used since we show gradient bars instead of icons
    private var suggestedActivityEmoji: String? {
        return nil // Gradient bars are shown instead of activity icons
    }
    
    /// Get emoji for focus block type (only allowed types)
    private func getEmojiForFocusBlockType(_ type: FocusBlockType) -> String? {
        switch type {
        case .deepWork: return "🧠"
        case .creative: return "🎨"
        case .learning: return "📚"
        case .meeting: return "💬"
        case .admin, .exercise, .recovery: return nil // Excluded
        }
    }
    
    /// Get active exercise FocusBlock's activity type and icon
    private func getActiveExerciseIcon() -> (icon: String, color: Color)? {
        guard let focusBlockManager = focusBlockManager,
              let activeBlock = focusBlockManager.getActiveBlock(),
              activeBlock.type == .exercise else {
            return nil
        }
        
        // Extract activity type from title (e.g., "Strength (30m)" -> "Strength")
        let activityType = extractActivityType(from: activeBlock.title)
        return activityType
    }
    
    /// Extract ExerciseActivityType from FocusBlock title
    private func extractActivityType(from title: String) -> (icon: String, color: Color) {
        let lowercaseTitle = title.lowercased()
        
        // Check for specific activity types in the title
        if lowercaseTitle.contains("strength") || lowercaseTitle.contains("dumbbell") {
            return ("dumbbell.fill", .orange)
        } else if lowercaseTitle.contains("cardio") {
            return ("heart.fill", .red)
        } else if lowercaseTitle.contains("yoga") {
            return ("figure.yoga", .mint)
        } else if lowercaseTitle.contains("running") || lowercaseTitle.contains("run") {
            return ("figure.run", .blue)
        } else if lowercaseTitle.contains("cycling") || lowercaseTitle.contains("bike") {
            return ("bicycle", .green)
        } else {
            // Default to general workout icon
            return ("figure.strengthtraining.traditional", .purple)
        }
    }
    
    /// Get active recovery FocusBlock's activity type and icon
    private func getActiveRecoveryIcon() -> (icon: String, color: Color)? {
        guard let focusBlockManager = focusBlockManager,
              let activeBlock = focusBlockManager.getActiveBlock(),
              activeBlock.type == .recovery else {
            return nil
        }
        
        // Extract recovery activity type from title (e.g., "Meditation Recovery (15m)" -> "Meditation")
        let activityType = extractRecoveryActivityType(from: activeBlock.title)
        return activityType
    }
    
    /// Extract RecoveryActivity type from FocusBlock title
    private func extractRecoveryActivityType(from title: String) -> (icon: String, color: Color) {
        let lowercaseTitle = title.lowercased()
        
        // Check for specific recovery activity types in the title
        if lowercaseTitle.contains("meditation") || lowercaseTitle.contains("meditate") {
            return ("brain.head.profile", .purple)
        } else if lowercaseTitle.contains("walk") {
            return ("figure.walk", .blue)
        } else if lowercaseTitle.contains("reading") || lowercaseTitle.contains("read") {
            return ("book.fill", .brown)
        } else if lowercaseTitle.contains("music") || lowercaseTitle.contains("listen") {
            return ("music.note", .pink)
        } else if lowercaseTitle.contains("breathing") || lowercaseTitle.contains("breath") {
            return ("wind", .cyan)
        } else if lowercaseTitle.contains("stretching") || lowercaseTitle.contains("stretch") {
            return ("figure.flexibility", .orange)
        } else if lowercaseTitle.contains("nap") || lowercaseTitle.contains("sleep") {
            return ("bed.double.fill", .indigo)
        } else if lowercaseTitle.contains("hydration") || lowercaseTitle.contains("water") {
            return ("drop.fill", .cyan)
        } else if lowercaseTitle.contains("snack") || lowercaseTitle.contains("food") {
            return ("fork.knife", .orange)
        } else if lowercaseTitle.contains("break") || lowercaseTitle.contains("rest") {
            return ("pause.circle.fill", .green)
        } else {
            // Default to general recovery icon
            return ("leaf.fill", .green)
        }
    }
    
    private func checkEatingWindowOpen() -> Bool {
        if fastingManager.isActive {
            return fastingManager.isInEatingWindow(at: currentTime)
        } else {
            let mealTimes = mealTimingManager.calculateMealTimes(
                wakeTime: userPreferences.wakeTime,
                sleepTime: userPreferences.sleepTime
            )
            return currentTime >= mealTimes.breakfastStart && currentTime <= mealTimes.dinnerEnd
        }
    }
    
    private var isMonitoringMovement: Bool {
        return mealTrackingManager.todaysMeals.contains { meal in
            let minutesSince = currentTime.timeIntervalSince(meal.timestamp) / 60.0
            return minutesSince >= 0 && minutesSince < 30 && !meal.postMealMovement
        }
    }
    
    // Calculate progress for the countdown (0.0 to 1.0)
    // 0 minutes since meal = 0.0, 30 minutes since meal = 1.0
    private var monitoringProgress: Double {
        guard let meal = mealTrackingManager.todaysMeals.first(where: {
            let minutesSince = currentTime.timeIntervalSince($0.timestamp) / 60.0
            return minutesSince >= 0 && minutesSince < 30 && !$0.postMealMovement
        }) else {
            return 0.0
        }
        
        let minutesSince = currentTime.timeIntervalSince(meal.timestamp) / 60.0
        return min(minutesSince / 30.0, 1.0)
    }
    
    // Get remaining time text for countdown
    private var remainingTimeText: String {
        guard let meal = mealTrackingManager.todaysMeals.first(where: {
            let minutesSince = currentTime.timeIntervalSince($0.timestamp) / 60.0
            return minutesSince >= 0 && minutesSince < 30 && !$0.postMealMovement
        }) else {
            return "post-meal"
        }
        
        let minutesSince = currentTime.timeIntervalSince(meal.timestamp) / 60.0
        let remainingMinutes = max(0, Int(30 - minutesSince))
        return "\(remainingMinutes)m"
    }
    
    private func getSleepColor() -> Color {
        var quality = healthKitManager.sleepQuality
        quality = quality.replacingOccurrences(of: " (estimated)", with: "")
        quality = quality.replacingOccurrences(of: " (manual)", with: "")
        
        switch quality {
        case "Excellent": return .green
        case "Good": return Color(red: 0.2, green: 0.8, blue: 0.2)
        case "Fair": return .yellow
        case "Poor": return .orange
        case "Very Poor": return .red
        default: return .gray
        }
    }
    
    private var sleepQualityText: String {
        var quality = healthKitManager.sleepQuality
        if quality == "Unknown" || quality == "Loading..." || quality.isEmpty {
            return "No data"
        }
        quality = quality.replacingOccurrences(of: " (estimated)", with: "")
        quality = quality.replacingOccurrences(of: " (manual)", with: "")
        return quality
    }
    
    private func updateAnimations() {
        if type == .water {
            updateWaterProgress()
        }
    }
    
    private func updateWaterProgress() {
        let goal = Double(hydrationManager.getHydrationGoal())
        cachedWaterProgress = goal > 0 ? Double(hydrationManager.dailyTotal) / goal : 0.0
    }
    
    private func startWalkingAnimationIfNeeded() {
        guard isMonitoringMovement else {
            isWalkingAnimating = false
            return
        }
        guard !isWalkingAnimating else { return } // Already animating
        
        isWalkingAnimating = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(
                Animation.easeInOut(duration: 0.8)
                    .repeatForever(autoreverses: true)
            ) {
                isWalkingAnimating = true
            }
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

    /// Get sophisticated recovery windows using RecoveryIntelligenceService approach
    private func getSophisticatedRecoveryWindows(wakeDecimal: Double, sleepDecimal: Double) -> [(start: Double, end: Double)] {
        var windows: [(start: Double, end: Double)] = []

        // Natural afternoon energy dip (6-7 hours after wake)
        let afternoonDipStart = (wakeDecimal + 6.0).truncatingRemainder(dividingBy: 24)
        let afternoonDipEnd = (wakeDecimal + 7.0).truncatingRemainder(dividingBy: 24)
        windows.append((afternoonDipStart, afternoonDipEnd))

        // Pre-sleep wind-down window (3-1 hours before sleep)
        let windDownStart = (sleepDecimal - 3.0 + 24).truncatingRemainder(dividingBy: 24)
        let windDownEnd = (sleepDecimal - 1.0 + 24).truncatingRemainder(dividingBy: 24)
        windows.append((windDownStart, windDownEnd))

        // Post-intensive work recovery (would be dynamic in real implementation)
        // For timeline visualization, show potential recovery window after typical work periods
        let postWorkStart = (wakeDecimal + 10.0).truncatingRemainder(dividingBy: 24)
        let postWorkEnd = (wakeDecimal + 11.0).truncatingRemainder(dividingBy: 24)
        windows.append((postWorkStart, postWorkEnd))

        return windows
    }

    /// Get post-meal movement windows - 30-minute windows after each meal time
    private func getPostMealMovementWindows(wakeDecimal: Double, sleepDecimal: Double) -> [(start: Double, end: Double)] {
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

        // Lunch movement window
        let lunchEnd = timeToDecimal(mealTimes.lunchEnd)
        let lunchMovementEnd = (lunchEnd + 0.5).truncatingRemainder(dividingBy: 24) // +30 minutes
        movementWindows.append((lunchEnd, lunchMovementEnd))

        // Dinner movement window
        let dinnerEnd = timeToDecimal(mealTimes.dinnerEnd)
        let dinnerMovementEnd = (dinnerEnd + 0.5).truncatingRemainder(dividingBy: 24) // +30 minutes
        movementWindows.append((dinnerEnd, dinnerMovementEnd))

        return movementWindows
    }

    /// Helper to convert Date to decimal hour format
    private func timeToDecimal(_ date: Date) -> Double {
        let calendar = Calendar.current
        let hour = Double(calendar.component(.hour, from: date))
        let minute = Double(calendar.component(.minute, from: date)) / 60.0
        return hour + minute
    }
}

