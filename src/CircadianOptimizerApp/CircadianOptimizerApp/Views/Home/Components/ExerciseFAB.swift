import SwiftUI
import HealthKit

// MARK: - Exercise FAB
/// Floating action button for exercise log
/// Always shows total exercise duration per day (resets daily like water and coffee)
struct ExerciseFAB: View {
    @EnvironmentObject private var focusBlockManager: FocusBlockManager
    @ObservedObject private var healthKitManager: HealthKitManager
    let onTap: () -> Void
    
    // Using TimeUpdateService to check for day changes
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var lastCheckedDate: Date?
    
    init(healthKitManager: HealthKitManager, onTap: @escaping () -> Void) {
        self.healthKitManager = healthKitManager
        self.onTap = onTap
    }

    // Format duration text (e.g., "45m" or "1h 30m")
    private var durationText: String {
        let hkMinutes = Int(healthKitManager.todayExerciseDuration / 60)
        // Cross-check with ExerciseTrackingManager sessions (same dual-source as Logbook)
        let etmMinutes = ExerciseTrackingManager.shared.exerciseSessions
            .filter { Calendar.current.isDateInToday($0.startDate) }
            .reduce(0) { $0 + Int($1.duration / 60) }
        let totalMinutes = max(hkMinutes, etmMinutes)
        if totalMinutes == 0 {
            return "0m"
        } else if totalMinutes < 60 {
            return "\(totalMinutes)m"
        } else {
            let hours = totalMinutes / 60
            let minutes = totalMinutes % 60
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(Color.purple.opacity(0.15))
                        .frame(width: 32, height: 32)

                    // Exercise icon
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 12))
                        .foregroundColor(.purple)
                }

                // Always show "exercise log" with duration
                Text(durationText)
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            // Check if day changed and reload workout data if needed
            checkAndReloadIfNeeded()
        }
        .onReceive(timeUpdateService.minutePublisher) { _ in
            // Check for day change every minute
            checkAndReloadIfNeeded()
        }
    }
    
    // Check if day changed and reload workout data if needed
    private func checkAndReloadIfNeeded() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        if let lastChecked = lastCheckedDate {
            let lastCheckedDay = calendar.startOfDay(for: lastChecked)
            if !calendar.isDate(lastCheckedDay, inSameDayAs: today) {
                // Day changed - reload workout data to reset today's duration
                AppLogger.info("[EXERCISE_FAB] 🔄 Day changed - reloading workout data", category: .health)
                healthKitManager.loadHealthData()
            }
        } else {
            // First time - set to today
            lastCheckedDate = today
        }
        
        // Update last checked date
        lastCheckedDate = today
    }
}

// MARK: - Exercise Detail Sheet
/// Detailed view for managing exercise focus blocks and viewing workout history
struct ExerciseDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var focusBlockManager: FocusBlockManager
    @ObservedObject private var healthKitManager: HealthKitManager
    @EnvironmentObject private var workoutSyncService: WorkoutSyncService
    
    init(healthKitManager: HealthKitManager) {
        self.healthKitManager = healthKitManager
    }

    @State private var selectedActivityType: ExerciseActivityType = .general
    @State private var selectedDuration: TimeInterval = 30 * 60 // 30 minutes default
    @State private var workoutName: String = ""
    @State private var showingWorkoutHistory = false
    @ObservedObject private var exerciseTrackingManager = ExerciseTrackingManager.shared
    @State private var dailyExerciseData: [DailyExerciseRecord] = []

    // Predefined duration options
    private let durationOptions: [TimeInterval] = [
        15 * 60,  // 15 min
        30 * 60,  // 30 min
        45 * 60,  // 45 min
        60 * 60,  // 1 hour
        90 * 60   // 1.5 hours
    ]

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "figure.strengthtraining.traditional")
                            .font(.system(size: 50))
                            .foregroundColor(.purple)

                        Text("Exercise Focus")
                            .font(.title2.bold())
                            .foregroundColor(.primary)

                        Text("Start a focused workout session")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 20)

                    Divider()

                    // Current Status
                    currentStatusSection

                    Divider()

                    // Weekly Exercise Analysis Chart
                    weeklyExerciseAnalysisSection

                    Divider()

                    // Recent Workouts from HealthKit
                    recentWorkoutsSection
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .navigationTitle("Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("History") {
                        showingWorkoutHistory = true
                    }
                }
            }
        }
        .sheet(isPresented: $showingWorkoutHistory) {
            WorkoutHistorySheet(healthKitManager: healthKitManager)
        }
        .onAppear {
            // Load fresh exercise data for last 7 days
            healthKitManager.loadFreshExerciseData()
            // Then load daily exercise data for chart
            loadDailyExerciseData()
        }
    }

    // MARK: - Current Status Section
    @ViewBuilder
    private var currentStatusSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Current Status")
                .font(.headline.bold())
                .foregroundColor(.primary)

            if let activeBlock = focusBlockManager.getActiveBlock(), activeBlock.type == .exercise {
                // Active exercise block
                HStack(spacing: 16) {
                    Image(systemName: "figure.run.circle.fill")
                        .font(.title2)
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Workout in Progress")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        Text(activeBlock.title)
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("Started \(activeBlock.startTime, style: .time)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // Stop workout button
                    Button("Complete") {
                        focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                        HapticManager.shared.impact(style: .medium)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(.green)
                }
                .padding(16)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(12)

            } else if healthKitManager.hasRecentWorkout {
                // Recently completed workout from HealthKit
                HStack(spacing: 16) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.green)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Recent Workout Detected")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        if let lastWorkoutDate = healthKitManager.lastWorkoutDate {
                            Text("Completed \(lastWorkoutDate, style: .relative) ago")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Text("Synced from HealthKit")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
                .padding(16)
                .background(Color.green.opacity(0.1))
                .cornerRadius(12)

            } else {
                // No active or recent exercise
                HStack(spacing: 16) {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.title2)
                        .foregroundColor(.purple)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Ready for Workout")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        Text("Start a focused exercise session")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
                .padding(16)
                .background(Color.purple.opacity(0.1))
                .cornerRadius(12)
            }
        }
    }

    // MARK: - Weekly Exercise Analysis Section
    @ViewBuilder
    private var weeklyExerciseAnalysisSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Weekly Analysis")
                .font(.headline.bold())
                .foregroundColor(.primary)

            let vigorousPoints = buildDailyPoints(for: dailyExerciseData, intensity: .vigorous)
            let moderatePoints = buildDailyPoints(for: dailyExerciseData, intensity: .moderate)

            CardView {
                VStack(spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("This Week (Mon-Sun)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.primary)
                        Spacer()
                        Text(weekRangeLabel)
                            .font(.caption.weight(.medium))
                            .foregroundColor(.secondary)
                    }

                    DailyIntensityBarChartCard(
                        title: "Vigorous",
                        subtitle: "Minutes per day",
                        targetMinutes: 75,
                        color: .red,
                        points: vigorousPoints
                    )

                    DailyIntensityBarChartCard(
                        title: "Moderate",
                        subtitle: "Minutes per day",
                        targetMinutes: 150,
                        color: .green,
                        points: moderatePoints
                    )
                }
                .padding(20)
            }
        }
    }
    
    // MARK: - Data Loading
    private func loadDailyExerciseData() {
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // Monday
        calendar.minimumDaysInFirstWeek = 4
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        guard let weekStart = calendar.date(from: components).map({ calendar.startOfDay(for: $0) }) else {
            dailyExerciseData = []
            return
        }
        var records: [DailyExerciseRecord] = []

        // Get sessions for current calendar week (Monday through Sunday)
        for dayOffset in 0..<7 {
            guard let dayDate = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else { continue }
            let dayStart = calendar.startOfDay(for: dayDate)
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            
            // Get all sessions for this day
            let daySessions = exerciseTrackingManager.getAllSessions().filter { session in
                session.startDate >= dayStart && session.startDate < dayEnd
            }
            
            // Calculate totals
            var totalMinutes = 0
            var vigorousMinutes = 0
            var moderateMinutes = 0
            
            for session in daySessions {
                totalMinutes += session.durationMinutes
                vigorousMinutes += session.vigorousDurationMinutes
                moderateMinutes += session.moderateDurationMinutes
            }
            
            records.append(DailyExerciseRecord(
                date: dayDate,
                totalMinutes: totalMinutes,
                vigorousMinutes: vigorousMinutes,
                moderateMinutes: moderateMinutes
            ))
        }

        // Ensure records are sorted Monday -> Sunday
        dailyExerciseData = records.sorted { $0.date < $1.date }
    }
    
    // MARK: - Quick Start Section (Removed - kept for reference)
    @ViewBuilder
    private var quickStartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Quick Start Workout")
                .font(.headline.bold())
                .foregroundColor(.primary)

            // Activity Type Selection
            VStack(alignment: .leading, spacing: 12) {
                Text("Activity Type")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(ExerciseActivityType.allCases, id: \.self) { type in
                        Button(action: {
                            selectedActivityType = type
                            HapticManager.shared.impact(style: .light)
                        }) {
                            VStack(spacing: 8) {
                                Image(systemName: type.icon)
                                    .font(.title3)
                                    .foregroundColor(selectedActivityType == type ? .white : type.color)

                                Text(type.displayName)
                                    .font(.caption2.bold())
                                    .foregroundColor(selectedActivityType == type ? .white : .primary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedActivityType == type ? type.color : Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Duration Selection
            VStack(alignment: .leading, spacing: 12) {
                Text("Duration")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                HStack(spacing: 8) {
                    ForEach(durationOptions, id: \.self) { duration in
                        Button(action: {
                            selectedDuration = duration
                            HapticManager.shared.impact(style: .light)
                        }) {
                            Text(formatDuration(duration))
                                .font(.caption.bold())
                                .foregroundColor(selectedDuration == duration ? .white : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selectedDuration == duration ? selectedActivityType.color : Color.gray.opacity(0.1))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Workout Name (Optional)
            VStack(alignment: .leading, spacing: 8) {
                Text("Workout Name (Optional)")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                TextField("e.g., Morning Run, Leg Day", text: $workoutName)
                    .textFieldStyle(.roundedBorder)

                Text("Help us track workout variety for better energy predictions")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Start Button
            Button(action: startWorkout) {
                HStack {
                    Image(systemName: "play.fill")
                        .font(.headline)

                    Text("Start \(selectedActivityType.displayName)")
                        .font(.headline.bold())
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(selectedActivityType.color)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Recent Workouts Section
    @ViewBuilder
    private var recentWorkoutsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Workouts")
                    .font(.headline.bold())
                    .foregroundColor(.primary)

                Spacer()

                Button("Sync Now") {
                    Task {
                        AppLogger.info("[EXERCISE_FAB] 🔄 Syncing HealthKit workouts (no new workout will be started)", category: .health)
                        await workoutSyncService.syncRecentWorkouts()
                        // Refresh HealthKit data to update recent workout status
                        healthKitManager.loadHealthData()
                        // Refresh daily exercise data to show newly synced workouts
                        loadDailyExerciseData()
                    }
                }
                .font(.caption.bold())
                .foregroundColor(.blue)
            }

            if workoutSyncService.syncedWorkoutsCount > 0 {
                Text("✅ \(workoutSyncService.syncedWorkoutsCount) workouts synced today")
                    .font(.caption)
                    .foregroundColor(.green)
            }

            if !workoutSyncService.pendingWorkouts.isEmpty {
                VStack(spacing: 8) {
                    ForEach(workoutSyncService.pendingWorkouts.prefix(3), id: \.id) { workout in
                        HStack(spacing: 12) {
                            Image(systemName: "clock.fill")
                                .font(.caption)
                                .foregroundColor(.orange)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(workout.activityTypeName)
                                    .font(.caption.bold())
                                    .foregroundColor(.primary)

                                Text("\(Int(workout.duration/60))min • \(workout.startDate, style: .time)")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Text("Pending")
                                .font(.caption2.bold())
                                .foregroundColor(.orange)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
            } else {
                Text("All HealthKit workouts are synced")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
            }
        }
    }

    // MARK: - Weekly Progress Section
    @ViewBuilder
    private var weeklyProgressSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Weekly Progress")
                    .font(.headline.bold())
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("This Week (Mon-Sun)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            let progress = exerciseTrackingManager.getCurrentWeekProgress()
            
            // Moderate Intensity Progress
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Moderate Intensity")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Text("\(progress.moderateMinutes)/150 min")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(progress.hasMetModerateTarget ? .green : .primary)
                }
                
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 12)
                        
                        // Progress
                        RoundedRectangle(cornerRadius: 8)
                            .fill(progress.hasMetModerateTarget ? Color.green : Color.orange)
                            .frame(width: geometry.size.width * progress.moderateProgress, height: 12)
                    }
                }
                .frame(height: 12)
                
                if progress.hasMetModerateTarget {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Moderate weekly target met (150 min)")
                            .font(.caption)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    }
                }
            }
            
            // Vigorous Intensity Progress
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Vigorous Intensity")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Text("\(progress.vigorousMinutes)/75 min")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(progress.hasMetVigorousTarget ? .green : .primary)
                }
                
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 12)
                        
                        // Progress
                        RoundedRectangle(cornerRadius: 8)
                            .fill(progress.hasMetVigorousTarget ? Color.green : Color.red)
                            .frame(width: geometry.size.width * progress.vigorousProgress, height: 12)
                    }
                }
                .frame(height: 12)
                
                if progress.hasMetVigorousTarget {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Vigorous weekly target met (75 min)")
                            .font(.caption)
                            .foregroundColor(.green)
                            .fontWeight(.medium)
                    }
                }
            }
            
            // Summary
            if progress.hasMetAnyTarget {
                HStack {
                    Image(systemName: "trophy.fill")
                        .foregroundColor(.yellow)
                    Text("Great job! You've met your weekly activity goal.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            } else {
                let totalNeeded = progress.moderateMinutes < 150 ? (150 - progress.moderateMinutes) : (75 - progress.vigorousMinutes)
                HStack {
                    Image(systemName: "target")
                        .foregroundColor(.blue)
                    Text("\(totalNeeded) more minutes needed this week")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 4)
            }
        }
    }
    
    // MARK: - Helper Methods

    private enum ChartIntensity {
        case moderate
        case vigorous
    }

    private var weekRangeLabel: String {
        guard let start = dailyExerciseData.first?.date, let end = dailyExerciseData.last?.date else {
            return "Current calendar week"
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    private func buildDailyPoints(for records: [DailyExerciseRecord], intensity: ChartIntensity) -> [DailyIntensityPoint] {
        let weekLabels = ["M", "T", "W", "T", "F", "S", "S"]
        return records.enumerated().map { index, record in
            let minutes: Int
            switch intensity {
            case .moderate:
                minutes = record.moderateMinutes
            case .vigorous:
                minutes = record.vigorousMinutes
            }
            let dayLabel = index < weekLabels.count ? weekLabels[index] : "?"
            return DailyIntensityPoint(dayLabel: dayLabel, minutes: minutes)
        }
    }

    private var hasActiveExerciseBlock: Bool {
        if let activeBlock = focusBlockManager.getActiveBlock() {
            return activeBlock.type == .exercise
        }
        return false
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration / 60)
        if minutes >= 60 {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            return remainingMinutes > 0 ? "\(hours)h \(remainingMinutes)m" : "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }

    private func startWorkout() {
        AppLogger.info("[EXERCISE_FAB] 🏃 Starting workout: \(selectedActivityType.displayName) for \(formatDuration(selectedDuration))", category: .focusBlock)
        
        // Check if there's already an active exercise block
        if let activeBlock = focusBlockManager.getActiveBlock(), activeBlock.type == .exercise {
            AppLogger.warning("[EXERCISE_FAB] ⚠️ Cannot start workout - already have active exercise block: \(activeBlock.title)", category: .focusBlock)
            HapticManager.shared.notification(type: .warning)
            return
        }
        
        let now = Date()
        let tcmPhase = EnergyHelpers.getTCMPhase(for: Calendar.current.component(.hour, from: now))

        // Create workout title: Use custom name if provided, otherwise use activity type
        let workoutTitle = workoutName.isEmpty ?
            "\(selectedActivityType.displayName) (\(formatDuration(selectedDuration)))" :
            "\(workoutName) (\(formatDuration(selectedDuration)))"

        let workoutBlock = FocusBlock(
            title: workoutTitle,
            startTime: now,
            duration: selectedDuration,
            tcmPhase: tcmPhase.character,
            type: .exercise,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil,
            taskName: workoutName.isEmpty ? nil : workoutName,
            projectName: "Fitness & Health",
            userNoveltyRating: 0.4 // Exercise is moderately routine
        )

        do {
            try focusBlockManager.addFocusBlock(workoutBlock)
            AppLogger.success("[EXERCISE_FAB] ✅ Workout started successfully: \(workoutBlock.title) (ID: \(workoutBlock.id))", category: .focusBlock)
            HapticManager.shared.notification(type: .success)
            
            // Force UI update
            DispatchQueue.main.async {
                focusBlockManager.objectWillChange.send()
            }
            
            // Small delay to ensure UI updates before dismissing
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                dismiss()
            }
        } catch {
            AppLogger.error("[EXERCISE_FAB] ❌ Failed to start workout: \(error.localizedDescription)", category: .focusBlock)
            HapticManager.shared.notification(type: .error)
            // Show error to user
            // TODO: Add error alert
        }
    }
}

// MARK: - Exercise Activity Types
enum ExerciseActivityType: String, CaseIterable {
    case general = "general"
    case strength = "strength"
    case cardio = "cardio"
    case yoga = "yoga"
    case running = "running"
    case cycling = "cycling"

    var displayName: String {
        switch self {
        case .general: return "Workout"
        case .strength: return "Strength"
        case .cardio: return "Cardio"
        case .yoga: return "Yoga"
        case .running: return "Running"
        case .cycling: return "Cycling"
        }
    }

    var icon: String {
        switch self {
        case .general: return "figure.strengthtraining.traditional"
        case .strength: return "dumbbell.fill"
        case .cardio: return "heart.fill"
        case .yoga: return "figure.yoga"
        case .running: return "figure.run"
        case .cycling: return "bicycle"
        }
    }

    var color: Color {
        switch self {
        case .general: return .purple
        case .strength: return .orange
        case .cardio: return .red
        case .yoga: return .mint
        case .running: return .blue
        case .cycling: return .green
        }
    }
}

// MARK: - Workout History Sheet
struct WorkoutHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var healthKitManager: HealthKitManager
    @State private var workouts: [DetectedWorkout] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    init(healthKitManager: HealthKitManager) {
        self.healthKitManager = healthKitManager
    }

    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Loading workout history...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                } else if let error = errorMessage {
                    VStack(spacing: 16) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundColor(.orange)

                        Text("Unable to load workouts")
                            .font(.headline)

                        Text(error)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)

                        Button("Retry") {
                            loadWorkoutHistory()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                } else if workouts.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "figure.run")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)

                        Text("No Workouts Found")
                            .font(.headline)

                        Text("Start working out and your activity will appear here from HealthKit")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else {
                    List {
                        Section {
                            ForEach(groupedWorkouts, id: \.key) { dateGroup in
                                Section(header: Text(dateGroup.key).font(.caption.bold())) {
                                    ForEach(dateGroup.value, id: \.id) { workout in
                                        WorkoutHistoryRow(workout: workout)
                                    }
                                }
                            }
                        } header: {
                            Text("Last 30 Days • \(workouts.count) workouts")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Workout History")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Refresh") {
                        loadWorkoutHistory()
                    }
                    .disabled(isLoading)
                }
            }
        }
        .onAppear {
            loadWorkoutHistory()
        }
    }

    private var groupedWorkouts: [(key: String, value: [DetectedWorkout])] {
        let grouped = Dictionary(grouping: workouts) { workout in
            DateFormatter.localizedString(from: workout.startDate, dateStyle: .medium, timeStyle: .none)
        }

        return grouped.sorted { first, second in
            guard let firstDate = workouts.first(where: { DateFormatter.localizedString(from: $0.startDate, dateStyle: .medium, timeStyle: .none) == first.key })?.startDate,
                  let secondDate = workouts.first(where: { DateFormatter.localizedString(from: $0.startDate, dateStyle: .medium, timeStyle: .none) == second.key })?.startDate else {
                return false
            }
            return firstDate > secondDate
        }
    }

    private func loadWorkoutHistory() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                let fetchedWorkouts = await fetchRecentWorkouts()

                await MainActor.run {
                    self.workouts = fetchedWorkouts
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }

    private func fetchRecentWorkouts() async -> [DetectedWorkout] {
        return await withCheckedContinuation { continuation in
            guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
                continuation.resume(returning: [])
                return
            }

            let now = Date()
            let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: now) ?? now
            let predicate = HKQuery.predicateForSamples(withStart: thirtyDaysAgo, end: now, options: .strictStartDate)
            let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)

            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in

                if let error = error {
                    AppLogger.error("[WORKOUT_HISTORY] ❌ Error fetching workouts: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: [])
                    return
                }

                guard let workouts = samples as? [HKWorkout] else {
                    AppLogger.info("[WORKOUT_HISTORY] ℹ️ No workouts found", category: .health)
                    continuation.resume(returning: [])
                    return
                }

                let detectedWorkouts = workouts.map { workout in
                    DetectedWorkout(
                        id: workout.uuid.uuidString,
                        activityType: workout.workoutActivityType,
                        startDate: workout.startDate,
                        endDate: workout.endDate,
                        duration: workout.duration,
                        totalEnergyBurned: workout.totalEnergyBurned?.doubleValue(for: .kilocalorie()),
                        sourceApp: workout.sourceRevision.source.name
                    )
                }

                AppLogger.info("[WORKOUT_HISTORY] ✅ Found \(detectedWorkouts.count) workouts", category: .health)
                continuation.resume(returning: detectedWorkouts)
            }

            healthKitManager.executeQuery(query)
        }
    }
}

// MARK: - Workout History Row
struct WorkoutHistoryRow: View {
    let workout: DetectedWorkout
    @StateObject private var exerciseTrackingManager = ExerciseTrackingManager.shared

    var body: some View {
        // Look up intensity from ExerciseTrackingManager
        let session = exerciseTrackingManager.getAllSessions().first { $0.healthKitWorkoutId == workout.id }
        
        HStack(spacing: 12) {
            // Activity icon
            Image(systemName: activityIcon)
                .font(.title2)
                .foregroundColor(activityColor)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 6) {
                // Row 1: Activity type and time
                HStack {
                    Text(workout.activityTypeName)
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)

                    Spacer()

                    Text(DateFormatter.localizedString(from: workout.startDate, dateStyle: .none, timeStyle: .short))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Row 2: Duration
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(Int(workout.duration/60))m")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Row 3: Moderate intensity (if available)
                if let session = session, session.moderateDurationMinutes > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.caption)
                            .foregroundColor(.orange)
                        Text("\(session.moderateDurationMinutes)m Moderate")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Row 4: Vigorous intensity (if available)
                if let session = session, session.vigorousDurationMinutes > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                        Text("\(session.vigorousDurationMinutes)m Vigorous")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Row 5: Calories (if available)
                    if let calories = workout.totalEnergyBurned {
                    HStack(spacing: 6) {
                        Image(systemName: "flame")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("\(Int(calories)) cal")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    }

                // Row 6: Source (if available and not "Health")
                    if let source = workout.sourceApp, source != "Health" {
                    HStack(spacing: 6) {
                        Image(systemName: "applewatch")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(source)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var activityIcon: String {
        switch workout.activityType {
        case .running: return "figure.run"
        case .walking: return "figure.walk"
        case .cycling: return "bicycle"
        case .swimming: return "figure.pool.swim"
        case .yoga: return "figure.yoga"
        case .functionalStrengthTraining: return "dumbbell.fill"
        case .coreTraining: return "figure.strengthtraining.traditional"
        case .flexibility: return "figure.flexibility"
        case .dance: return "figure.dance"
        default: return "figure.strengthtraining.traditional"
        }
    }

    private var activityColor: Color {
        switch workout.activityType {
        case .running: return .blue
        case .walking: return .green
        case .cycling: return .mint
        case .swimming: return .cyan
        case .yoga: return .purple
        case .functionalStrengthTraining: return .orange
        case .coreTraining: return .red
        case .flexibility: return .pink
        case .dance: return .yellow
        default: return .gray
        }
    }
}

// MARK: - Daily Exercise Record
struct DailyExerciseRecord {
    let date: Date
    let totalMinutes: Int
    let vigorousMinutes: Int
    let moderateMinutes: Int
    
    var lightMinutes: Int {
        return max(0, totalMinutes - vigorousMinutes - moderateMinutes)
    }
}

// MARK: - Daily Intensity Point
struct DailyIntensityPoint {
    let dayLabel: String
    let minutes: Int
}

// MARK: - Daily Intensity Bar Chart Card
struct DailyIntensityBarChartCard: View {
    let title: String
    let subtitle: String
    let targetMinutes: Int
    let color: Color
    let points: [DailyIntensityPoint]

    private var currentTotal: Int {
        points.reduce(0) { $0 + $1.minutes }
    }

    private var maxDailyMinutes: Int {
        points.map(\.minutes).max() ?? 0
    }

    private var yAxisMax: Int {
        let base = max(maxDailyMinutes, targetMinutes / 2, 1)
        let step = max(10, Int(ceil(Double(base) / 4.0 / 5.0) * 5.0))
        return step * 4
    }

    private var progressRatio: CGFloat {
        CGFloat(min(Double(currentTotal) / Double(targetMinutes), 1.0))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(currentTotal)/\(targetMinutes) min")
                        .font(.headline.weight(.semibold))
                        .foregroundColor(currentTotal >= targetMinutes ? .green : .primary)
                    Text("Target \(targetMinutes) min")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            HStack(spacing: 8) {
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach((0...4).reversed(), id: \.self) { tick in
                        Text("\(tick * yAxisMax / 4)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(height: 24, alignment: .center)
                    }
                }
                .frame(width: 28)

                VStack(spacing: 4) {
                    GeometryReader { geometry in
                        let chartHeight = geometry.size.height

                        ZStack(alignment: .bottomLeading) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(color.opacity(0.05))
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.gray.opacity(0.18), lineWidth: 0.8)

                            VStack(spacing: 0) {
                                ForEach(0..<5) { _ in
                                    Rectangle()
                                        .fill(Color.gray.opacity(0.14))
                                        .frame(height: 0.5)
                                    Spacer()
                                }
                            }
                            .padding(.vertical, 6)

                            HStack(alignment: .bottom, spacing: 8) {
                                ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                                    VStack(spacing: 2) {
                                        if point.minutes > 0 {
                                            Text("\(point.minutes)")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        } else {
                                            Text(" ")
                                                .font(.caption2)
                                        }

                                        ZStack(alignment: .bottom) {
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(Color.gray.opacity(0.14))
                                                .frame(width: 18, height: chartHeight)
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(color)
                                                .frame(width: 18, height: max(2, CGFloat(point.minutes) / CGFloat(max(yAxisMax, 1)) * chartHeight))
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 8)
                        }
                    }
                    .frame(height: 96)

                    HStack(spacing: 0) {
                        ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                            Text(point.dayLabel)
                                .font(.caption2.weight(.medium))
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 8)
                        RoundedRectangle(cornerRadius: 8)
                            .fill(currentTotal >= targetMinutes ? Color.green : color)
                            .frame(width: geometry.size.width * progressRatio, height: 8)
                    }
                }
                .frame(height: 8)

                Text(currentTotal >= targetMinutes ? "Weekly target met" : "\(max(targetMinutes - currentTotal, 0)) min left by Sunday")
                    .font(.caption2)
                    .foregroundColor(currentTotal >= targetMinutes ? .green : .secondary)
            }
        }
    }
}

// MARK: - Exercise Day Bar
struct ExerciseDayBar: View {
    let dayRecord: DailyExerciseRecord
    let dayIndex: Int
    
    init(dayRecord: DailyExerciseRecord, dayIndex: Int) {
        self.dayRecord = dayRecord
        self.dayIndex = dayIndex
    }
    
    private var dayLabel: String {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "E"
        return String(formatter.string(from: dayRecord.date).prefix(1)) // First letter only
    }
    
    private var maxBarHeight: CGFloat = 120
    private var maxMinutes: CGFloat = 120 // Max minutes for scaling
    
    private var totalBarHeight: CGFloat {
        guard dayRecord.totalMinutes > 0 else { return 0 }
        let normalizedHeight = min(CGFloat(dayRecord.totalMinutes) / maxMinutes, 1.0)
        return normalizedHeight * maxBarHeight
    }
    
    private var vigorousBarHeight: CGFloat {
        guard dayRecord.totalMinutes > 0 else { return 0 }
        let ratio = CGFloat(dayRecord.vigorousMinutes) / CGFloat(dayRecord.totalMinutes)
        return totalBarHeight * ratio
    }
    
    private var moderateBarHeight: CGFloat {
        guard dayRecord.totalMinutes > 0 else { return 0 }
        let ratio = CGFloat(dayRecord.moderateMinutes) / CGFloat(dayRecord.totalMinutes)
        return totalBarHeight * ratio
    }
    
    private var lightBarHeight: CGFloat {
        guard dayRecord.totalMinutes > 0 else { return 0 }
        let ratio = CGFloat(dayRecord.lightMinutes) / CGFloat(dayRecord.totalMinutes)
        return totalBarHeight * ratio
    }
    
    var body: some View {
        VStack(spacing: 4) {
            // Total minutes label above bar (to clarify it's total exercise, not just vigorous)
            if dayRecord.totalMinutes > 0 {
                Text("\(dayRecord.totalMinutes)")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .padding(.bottom, 2)
            }
            
            // Bar (without label inside)
            ZStack(alignment: .bottom) {
                // Background bar
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: maxBarHeight)
                
                if dayRecord.totalMinutes > 0 {
                    // Stacked bars: vigorous (red) on top, then moderate (green), then light (grey)
                    VStack(spacing: 0) {
                        // Vigorous (red) - top
                        if vigorousBarHeight > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.red)
                                .frame(width: 28, height: vigorousBarHeight)
                        }
                        
                        // Moderate (green)
                        if moderateBarHeight > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.green)
                                .frame(width: 28, height: moderateBarHeight)
                        }
                        
                        // Light/Other (grey) - bottom
                        if lightBarHeight > 0 {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.gray.opacity(0.5))
                                .frame(width: 28, height: lightBarHeight)
                        }
                    }
                } else {
                    // No data indicator
                    Text("—")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .offset(y: -maxBarHeight / 2)
                }
            }
            .frame(height: maxBarHeight)
            
            // Day label
            Text(dayLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Empty Exercise Day Bar
struct EmptyExerciseDayBar: View {
    let dayIndex: Int
    
    private var dayLabel: String {
        let daysOfWeek = ["S", "M", "T", "W", "T", "F", "S"]
        return daysOfWeek[dayIndex]
    }
    
    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.1))
                    .frame(width: 28, height: 120)
                
                Text("—")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .offset(y: -60)
            }
            
            Text(dayLabel)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Exercise Legend Item
struct ExerciseLegendItem: View {
    let color: Color
    let label: String
    
    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2)
                .fill(color)
                .frame(width: 12, height: 12)
            
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}