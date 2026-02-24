import SwiftUI

// MARK: - IF FAB
/// Floating action button showing meal timing status
/// Always visible: Shows IF status when active, optimal meal times when not
/// Shows plate icon when eating window is open, plate with red X when closed
/// Updates in real-time to stay synced with meal card
/// Shows animated walking icon when post-meal movement is being checked
struct IFFAB: View {
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared
    @ObservedObject private var mealTimingManager = MealTimingManager.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @ObservedObject private var mealTrackingManager = MealTrackingManager.shared
    let onTap: () -> Void
    
    // Using TimeUpdateService instead of individual timer
    @State private var currentTime = Date()
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var isWalkingAnimating = false
    @State private var cloudKitMeals: Int = 0 // ✅ FIX: Cache CloudKit meal count
    
    // ✅ FIX: Merge CloudKit + manager for meal count (for display purposes)
    private var totalMealCount: Int {
        return mealTrackingManager.todaysMeals.count + cloudKitMeals
    }
    
    // Use currentTime to check eating window status
    private var isEatingWindowOpen: Bool {
        if fastingManager.isActive {
            // IF Active: Use IF eating window
            return fastingManager.isInEatingWindow(at: currentTime)
        } else {
            // Not in IF: Show "Open" from breakfast start to dinner end (entire eating period)
            let mealTimes = mealTimingManager.calculateMealTimes(
                wakeTime: userPreferences.wakeTime,
                sleepTime: userPreferences.sleepTime
            )
            
            // Open = between breakfast start and dinner end (the entire eating period of the day)
            return currentTime >= mealTimes.breakfastStart && currentTime <= mealTimes.dinnerEnd
        }
    }
    
    // Check if any meals are currently being monitored for movement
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
    
    // Check if user has walked after a recent meal (within last 2 hours)
    private var hasWalkedRecentMeal: Bool {
        return mealTrackingManager.todaysMeals.contains { meal in
            let minutesSince = currentTime.timeIntervalSince(meal.timestamp) / 60.0
            return minutesSince >= 0 && minutesSince < 120 && meal.postMealMovement
        }
    }
    
    @State private var isAutoLogged = false
    
    var body: some View {
        // Always show the FAB
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(getBackgroundColor())
                        .frame(width: 32, height: 32)
                    
                    // Countdown progress ring (only when monitoring)
                    if isMonitoringMovement {
                        Circle()
                            .stroke(Color.green.opacity(0.2), lineWidth: 2.5)
                            .frame(width: 28, height: 28)
                        
                        Circle()
                            .trim(from: 0, to: monitoringProgress)
                            .stroke(Color.green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 28, height: 28)
                    }
                    
                    // Icon content
                    iconContent
                    
                    // Auto-logged indicator badge (only show when not monitoring movement)
                    if isAutoLogged && !isMonitoringMovement {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                            .overlay(
                                Image(systemName: "sparkles")
                                    .font(.system(size: 5))
                                    .foregroundColor(.white)
                            )
                            .offset(x: 10, y: -10)
                    }
                }
                
                // Small label showing status
                statusLabel
            }
        }
        .buttonStyle(.plain)
        .onReceive(timeUpdateService.minutePublisher) { time in
            // Update current time every minute to keep status in sync
            currentTime = time
            // Check monitoring status periodically
            if isMonitoringMovement && !isWalkingAnimating {
                startWalkingAnimationIfNeeded()
            }
        }
        .onAppear {
            // Initialize with current time
            currentTime = Date()
            // Start walking animation if monitoring
            startWalkingAnimationIfNeeded()
            loadCloudKitMeals() // ✅ FIX: Load CloudKit data on appear
            checkAutoLoggedStatus()
        }
        .onChange(of: isMonitoringMovement) { oldValue, newValue in
            // Start/stop animation when monitoring status changes
            if newValue {
                startWalkingAnimationIfNeeded()
            } else {
                isWalkingAnimating = false
            }
        }
        .onChange(of: mealTrackingManager.todaysMeals.count) { _, _ in
            checkAutoLoggedStatus()
        }
    }
    
    private func checkAutoLoggedStatus() {
        isAutoLogged = OnboardingAutoLoggingService.shared.wasAutoLoggedToday(.meal) && !mealTrackingManager.todaysMeals.isEmpty
    }
    
    // ✅ FIX: Add function to load CloudKit meal data
    private func loadCloudKitMeals() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let mealActions = cloudKitActions.filter { $0.type == .meals }
        
        cloudKitMeals = mealActions.count
        
        if cloudKitMeals > 0 {
            AppLogger.debug("[IFFAB] Merged meals: \(cloudKitMeals) CloudKit + \(mealTrackingManager.todaysMeals.count) manager = \(totalMealCount) total", category: .energy)
        }
    }
    
    private func getBackgroundColor() -> Color {
        if hasWalkedRecentMeal {
            return Color.green.opacity(0.2)
        } else if isMonitoringMovement {
            return Color.green.opacity(0.1) // Subtler green while waiting
        } else {
            return isEatingWindowOpen ? Color.orange.opacity(0.2) : Color.red.opacity(0.2)
        }
    }
    
    @ViewBuilder
    private var iconContent: some View {
        if hasWalkedRecentMeal {
            // Success state: Walking figure with checkmark
            ZStack {
                Image(systemName: "figure.walk")
                    .font(.system(size: 12))
                    .foregroundColor(.green)
                
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 8))
                    .foregroundColor(.green)
                    .offset(x: 8, y: -8)
                    .background(Circle().fill(Color.white).frame(width: 8, height: 8).offset(x: 8, y: -8))
            }
        } else if isMonitoringMovement {
            // Monitoring state: Animated walking figure
            Image(systemName: "figure.walk")
                .font(.system(size: 10))
                .foregroundColor(.green)
                .offset(x: isWalkingAnimating ? 1.5 : -1.5)
        } else {
            // Default state: Plate icon
            if isEatingWindowOpen {
                Image(systemName: "fork.knife")
                    .font(.system(size: 12))
                    .foregroundColor(.orange)
            } else {
                ZStack {
                    Image(systemName: "fork.knife")
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 7))
                        .foregroundColor(.red)
                        .offset(x: 7, y: -7) // Position X in top-right of plate
                }
            }
        }
    }
    
    @ViewBuilder
    private var statusLabel: some View {
        if hasWalkedRecentMeal {
            Text("Walked!")
                .font(.system(size: 8))
                .foregroundColor(.green)
                .fontWeight(.medium)
                .lineLimit(1)
        } else if isMonitoringMovement {
            Text("Walk now")
                .font(.system(size: 8))
                .foregroundColor(.green)
                .lineLimit(1)
        } else {
            Text(isEatingWindowOpen ? "Open" : "Closed")
                .font(.system(size: 8))
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }
    
    private func startWalkingAnimationIfNeeded() {
        guard isMonitoringMovement else { return }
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
}

// MARK: - Preview
#Preview {
    VStack(spacing: 20) {
        IFFAB(onTap: {})
            .padding()
            .background(Color.gray.opacity(0.1))
    }
}
