import SwiftUI

// MARK: - Recovery Session View
/// Main view for active recovery sessions with timer, activity selection, and completion tracking
struct RecoverySessionView: View {
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) private var dismiss

    let recoveryTrigger: RecoveryTrigger
    
    // ✅ DEBUG: Track view instance
    private let viewInstanceId = UUID()

    // Session state
    @State private var selectedActivity: RecoveryActivity?
    @State private var selectedDuration: Int = 30 // Duration in minutes, 1-30
    @State private var sessionState: RecoverySessionState = .selecting
    @State private var startTime: Date?
    @State private var timeRemaining: TimeInterval = 0
    @State private var sessionId: UUID?
    @State private var recoveryFocusBlockId: UUID? // Store the created focus block ID
    @State private var hasSetupSession = false // Prevent duplicate session setup
    
    // Recovery selection mode
    enum RecoverySelectionMode: String, CaseIterable {
        case spinWheel = "Roulette"
        case browseAll = "Browse All"
    }
    @State private var selectionMode: RecoverySelectionMode = .spinWheel
    
    init(recoveryTrackingService: RecoveryTrackingService, focusBlockManager: FocusBlockManager, recoveryTrigger: RecoveryTrigger) {
        self.recoveryTrackingService = recoveryTrackingService
        self.focusBlockManager = focusBlockManager
        self.recoveryTrigger = recoveryTrigger
        let instanceId = UUID()
        AppLogger.info("🔍 [RECOVERY_DEBUG] RecoverySessionView INIT - Instance ID: \(instanceId)", category: .recovery)
    }

    // Timer
    @State private var timer: Timer?

    // UI state
    @State private var showingActivitySelection = true
    @State private var pulseScale: CGFloat = 1.0

    enum RecoverySessionState {
        case selecting
        case active
        case paused
        case completed
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    recoveryHeader
                    
                    Divider()
                    
                    // Current Status
                    currentStatusSection
                    
                    Divider()
                    
                    // Main content based on session state
                    Group {
                        switch sessionState {
                        case .selecting:
                            quickStartSection
                        case .active, .paused:
                            activeSessionContent
                        case .completed:
                            completionContent
                        }
                    }
                    .animation(.easeInOut(duration: 0.3), value: sessionState)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .navigationTitle("Recovery")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] onAppear called", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - View Instance ID: \(viewInstanceId)", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - hasSetupSession: \(hasSetupSession)", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - sessionState: \(sessionState)", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - recoveryFocusBlockId: \(recoveryFocusBlockId?.uuidString ?? "nil")", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - selectedActivity: \(selectedActivity?.name ?? "nil")", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] - recoveryTrigger type: \(recoveryTrigger.type)", category: .recovery)
            AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)
            setupSession()
        }
        .onDisappear {
            AppLogger.info("🔍 [RECOVERY_DEBUG] onDisappear called", category: .recovery)
            stopTimer()
        }
    }

    // MARK: - Header
    private var recoveryHeader: some View {
        VStack(spacing: 12) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 50))
                .foregroundColor(.green)

            Text("Recovery Focus")
                .font(.title2.bold())
                .foregroundColor(.primary)

            Text("Start a focused recovery session")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.top, 20)
    }
    
    // MARK: - Current Status Section
    @ViewBuilder
    private var currentStatusSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Current Status")
                .font(.headline.bold())
                .foregroundColor(.primary)

            if let activeBlock = focusBlockManager.getActiveBlock(), activeBlock.type == .recovery {
                // Active recovery block
                HStack(spacing: 16) {
                    Image(systemName: "leaf.fill")
                        .font(.title2)
                        .foregroundColor(.green)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Recovery in Progress")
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

                    // Stop recovery button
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
                .background(Color.green.opacity(0.1))
                .cornerRadius(12)
            } else {
                // Ready for recovery
                HStack(spacing: 16) {
                    Image(systemName: "leaf.fill")
                        .font(.title2)
                        .foregroundColor(.green)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Ready for Recovery")
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)

                        Text("Start a focused recovery session")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
                .padding(16)
                .background(Color.green.opacity(0.1))
                .cornerRadius(12)
            }
        }
    }

    // MARK: - Quick Start Section
    @ViewBuilder
    private var quickStartSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Mode selector
            HStack(spacing: 0) {
                ForEach(RecoverySelectionMode.allCases, id: \.rawValue) { mode in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            selectionMode = mode
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: modeIcon(mode))
                                .font(.system(size: 11))
                            Text(mode.rawValue)
                                .font(.caption.bold())
                        }
                        .foregroundColor(selectionMode == mode ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selectionMode == mode ? Color.green : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemGray6))
            )
            
            // Content based on selected mode
            switch selectionMode {
            case .spinWheel:
                RecoverySpinWheelView { catalogActivity in
                    // Convert CatalogActivity to RecoveryActivity for the session
                    let recoveryActivity = RecoveryActivity(
                        name: catalogActivity.name,
                        icon: catalogActivity.icon,
                        description: catalogActivity.description,
                        estimatedDuration: catalogActivity.energyRestoration * 5 * 60, // Approximate
                        energyRestoration: catalogActivity.energyRestoration
                    )
                    selectedActivity = recoveryActivity
                    HapticManager.shared.impact(style: .medium)
                }
                
                // Show duration + start if activity selected from wheel
                durationAndStartSection
                
            case .browseAll:
                RecoveryActivityListView(
                    onActivitySelected: { catalogActivity in
                        // Convert CatalogActivity to RecoveryActivity for the session
                        let recoveryActivity = RecoveryActivity(
                            name: catalogActivity.name,
                            icon: catalogActivity.icon,
                            description: catalogActivity.description,
                            estimatedDuration: catalogActivity.energyRestoration * 5 * 60,
                            energyRestoration: catalogActivity.energyRestoration
                        )
                        selectedActivity = recoveryActivity
                        HapticManager.shared.impact(style: .medium)
                    },
                    selectedActivityName: selectedActivity?.name
                )
                
                // Show duration + start if activity selected from list
                durationAndStartSection
            }
        }
    }
    
    private func modeIcon(_ mode: RecoverySelectionMode) -> String {
        switch mode {
        case .spinWheel: return "arrow.trianglehead.2.clockwise.rotate.90"
        case .browseAll: return "list.bullet"
        }
    }
    
    // MARK: - Existing Quick Start Content (extracted)
    @ViewBuilder
    private var existingQuickStartContent: some View {
        // ✅ Physiological Recovery (Reduces Sleep Pressure)
        if !physiologicalRecoveryActivities.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "battery.100")
                        .foregroundColor(.blue)
                    Text("Physiological Recovery")
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)
                    Text("Reduces Sleep Pressure")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(physiologicalRecoveryActivities, id: \.id) { activity in
                        RecoveryActivityCardEnhanced(
                            activity: activity,
                            isSelected: selectedActivity?.id == activity.id,
                            recoveryType: .physiological,
                            onTap: {
                                selectedActivity = activity
                                HapticManager.shared.impact(style: .light)
                            }
                        )
                    }
                }
            }
        }
        
        // ✅ Psychological Recovery (Boosts Dopamine)
        if !psychologicalRecoveryActivities.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "sparkles")
                        .foregroundColor(.purple)
                    Text("Psychological Recovery")
                        .font(.subheadline.bold())
                        .foregroundColor(.primary)
                    Text("Boosts Motivation")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(psychologicalRecoveryActivities, id: \.id) { activity in
                        RecoveryActivityCardEnhanced(
                            activity: activity,
                            isSelected: selectedActivity?.id == activity.id,
                            recoveryType: .psychological,
                            onTap: {
                                selectedActivity = activity
                                HapticManager.shared.impact(style: .light)
                            }
                        )
                    }
                }
            }
        }
        
        // Other activities (if any)
        let otherActivities = recoveryTrigger.recoveryActivities.filter { activity in
            !isPhysiologicalRecovery(activity) && !isPsychologicalRecovery(activity)
        }
        
        if !otherActivities.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Other Activities")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)
                
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(otherActivities, id: \.id) { activity in
                        Button(action: {
                            selectedActivity = activity
                            HapticManager.shared.impact(style: .light)
                        }) {
                            VStack(spacing: 8) {
                                Image(systemName: activity.icon)
                                    .font(.title3)
                                    .foregroundColor(selectedActivity?.id == activity.id ? .white : .green)
                                
                                Text(activity.name)
                                    .font(.caption2.bold())
                                    .foregroundColor(selectedActivity?.id == activity.id ? .white : .primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(selectedActivity?.id == activity.id ? Color.green : Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        
        // Duration + Start for quick start mode
        durationAndStartSection
    }
    
    // MARK: - Duration & Start Button (shared)
    @ViewBuilder
    private var durationAndStartSection: some View {
        // Duration Selection
        if selectedActivity != nil {
            VStack(alignment: .leading, spacing: 12) {
                Text("Duration")
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)

                HStack(spacing: 8) {
                    ForEach([15, 30, 45, 60, 90], id: \.self) { minutes in
                        Button(action: {
                            selectedDuration = minutes
                            HapticManager.shared.impact(style: .light)
                        }) {
                            Text(formatDurationShort(TimeInterval(minutes * 60)))
                                .font(.caption.bold())
                                .foregroundColor(selectedDuration == minutes ? .white : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(selectedDuration == minutes ? Color.green : Color.gray.opacity(0.1))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }

        // Start Button
        if selectedActivity != nil {
            Button(action: startSession) {
                HStack {
                    Image(systemName: "play.fill")
                        .font(.headline)

                    Text("Start \(selectedActivity?.name ?? "Recovery")")
                        .font(.headline.bold())
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(sessionState == .selecting ? Color.green : Color.gray)
                )
            }
            .buttonStyle(.plain)
            .disabled(sessionState != .selecting)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
    
    private func formatDurationShort(_ duration: TimeInterval) -> String {
        let minutes = Int(duration / 60)
        if minutes >= 60 {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            return remainingMinutes > 0 ? "\(hours)h \(remainingMinutes)m" : "\(hours)h"
        } else {
            return "\(minutes)m"
        }
    }
    
    // ✅ NEW: Computed properties for grouped activities
    private var physiologicalRecoveryActivities: [RecoveryActivity] {
        recoveryTrigger.recoveryActivities.filter { activity in
            isPhysiologicalRecovery(activity)
        }
    }
    
    private var psychologicalRecoveryActivities: [RecoveryActivity] {
        recoveryTrigger.recoveryActivities.filter { activity in
            isPsychologicalRecovery(activity)
        }
    }
    
    // ✅ NEW: Helper methods to determine recovery type
    private func isPhysiologicalRecovery(_ activity: RecoveryActivity) -> Bool {
        let nameLower = activity.name.lowercased()
        return nameLower.contains("meditation") ||
               nameLower.contains("meditate") ||
               nameLower.contains("mindful breathing") ||
               nameLower.contains("breathing") ||
               nameLower.contains("breath")
    }
    
    private func isPsychologicalRecovery(_ activity: RecoveryActivity) -> Bool {
        let nameLower = activity.name.lowercased()
        return nameLower.contains("music") ||
               nameLower.contains("reading") ||
               nameLower.contains("read")
    }
    
    // ✅ NEW: Recovery type color helper
    private var recoveryTypeColor: Color {
        guard let activity = selectedActivity else { return .green }
        if isPhysiologicalRecovery(activity) {
            return .blue
        } else if isPsychologicalRecovery(activity) {
            return .purple
        }
        return .green
    }

    // MARK: - Active Session Content
    private var activeSessionContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            if let activity = selectedActivity {
                // ✅ ENHANCED: Selected activity info with pillar indicator
                VStack(spacing: 16) {
                    // Icon and name
                    VStack(spacing: 12) {
                        Image(systemName: activity.icon)
                            .font(.system(size: 48))
                            .foregroundColor(recoveryTypeColor)

                        Text(activity.name)
                            .font(.title2)
                            .fontWeight(.semibold)

                        Text(activity.description)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    
                    // ✅ NEW: Scientific impact indicator
                    HStack(spacing: 16) {
                        if isPhysiologicalRecovery(activity) {
                            HStack(spacing: 6) {
                                Image(systemName: "battery.100")
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Reduces Sleep Pressure")
                                        .font(.caption.bold())
                                    Text("~15% relief for 20 min")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(12)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                        }
                        
                        if isPsychologicalRecovery(activity) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkles")
                                    .foregroundColor(.purple)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Boosts Motivation")
                                        .font(.caption.bold())
                                    Text("+5% dopamine lift")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(12)
                            .background(Color.purple.opacity(0.1))
                            .cornerRadius(8)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .background(recoveryTypeColor.opacity(0.1))
                .cornerRadius(12)
            }
            
            // Info message
            VStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.title3)
                    .foregroundColor(.green)
                
                Text("Recovery in Progress")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Your recovery session is active. You can manage it from the home view.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.gray.opacity(0.05))
            .cornerRadius(12)
        }
    }


    // MARK: - Completion Content
    private var completionContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Success animation
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.green)
                    .scaleEffect(pulseScale)
                    .animation(
                        .spring(response: 0.6, dampingFraction: 0.8, blendDuration: 0),
                        value: pulseScale
                    )

                Text("Recovery Complete!")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Great job taking care of yourself.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)

            // Session summary
            if let activity = selectedActivity,
               let start = startTime {
                VStack(spacing: 12) {
                    HStack {
                        Text("Activity:")
                        Spacer()
                        Text(activity.name)
                            .fontWeight(.medium)
                    }

                    HStack {
                        Text("Duration:")
                        Spacer()
                        Text(formatDuration(Date().timeIntervalSince(start)))
                            .fontWeight(.medium)
                    }
                }
                .padding(16)
                .background(Color.green.opacity(0.1))
                .cornerRadius(12)
            }

            // Effectiveness rating
            RecoveryRatingView { rating in
                completeWithRating(rating)
            }
            
            // Done button
            Button("Done") {
                dismiss()
            }
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.green)
            )
            .buttonStyle(.plain)
        }
    }


    // MARK: - Computed Properties
    private var progress: Double {
        guard timeRemaining > 0 else { return 1.0 }
        let totalDuration = TimeInterval(selectedDuration * 60) // Convert minutes to seconds
        let elapsed = totalDuration - timeRemaining
        return elapsed / totalDuration
    }

    // MARK: - Session Management
    private func setupSession() {
        AppLogger.info("🔍 [RECOVERY_DEBUG] setupSession() called", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - hasSetupSession: \(hasSetupSession)", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - sessionId: \(sessionId?.uuidString ?? "nil")", category: .recovery)
        
        // Prevent duplicate session setup if onAppear is called multiple times
        guard !hasSetupSession else {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Session already set up, skipping duplicate setup", category: .recovery)
            return
        }
        
        hasSetupSession = true
        
        // Use the selected duration instead of trigger duration
        timeRemaining = TimeInterval(selectedDuration * 60) // Convert minutes to seconds

        // Record that the suggestion was shown/started
        let newSessionId = UUID()
        sessionId = newSessionId
        recoveryTrackingService.recordRecoverySuggestion(recoveryTrigger)
        
        AppLogger.info("🔍 [RECOVERY_DEBUG] ✅ Session set up with ID: \(newSessionId)", category: .recovery)
    }

    private func startSession() {
        AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] startSession() called", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - selectedActivity: \(selectedActivity?.name ?? "nil")", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - sessionState: \(sessionState)", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - recoveryFocusBlockId: \(recoveryFocusBlockId?.uuidString ?? "nil")", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - selectedDuration: \(selectedDuration) minutes", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - sessionId: \(sessionId?.uuidString ?? "nil")", category: .recovery)
        
        guard let activity = selectedActivity else {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ No activity selected, returning", category: .recovery)
            return
        }
        
        // ✅ FIX: Prevent starting if already active or if focus block already exists
        guard sessionState == .selecting else {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Session already active, cannot start again (state: \(sessionState))", category: .recovery)
            return
        }
        
        guard recoveryFocusBlockId == nil else {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Recovery focus block already exists (ID: \(recoveryFocusBlockId!)), cannot start again", category: .recovery)
            return
        }

        AppLogger.info("🔍 [RECOVERY_DEBUG] ✅ All checks passed, starting session...", category: .recovery)
        sessionState = .active
        startTime = Date()

        // Update timeRemaining based on selected duration when session starts
        timeRemaining = TimeInterval(selectedDuration * 60) // Convert minutes to seconds

        // Record session start
        if let sessionId = sessionId {
            AppLogger.info("🔍 [RECOVERY_DEBUG] Recording user response: .started for sessionId: \(sessionId)", category: .recovery)
            recoveryTrackingService.recordUserResponse(for: sessionId, response: .started)
        }

        // Create focus block for recovery session
        AppLogger.info("🔍 [RECOVERY_DEBUG] Calling createRecoveryFocusBlock...", category: .recovery)
        createRecoveryFocusBlock(activity: activity, duration: TimeInterval(selectedDuration * 60))
        AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)

        // Start timer
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if sessionState == .active && timeRemaining > 0 {
                timeRemaining -= 1

                // Auto-complete when timer reaches zero
                if timeRemaining <= 0 {
                    sessionState = .completed
                    stopTimer()
                    pulseScale = 1.2
                    HapticManager.shared.notification(type: .success)
                    // Stop focus block when timer completes
                    stopRecoveryFocusBlock()
                }
            }
        }

        HapticManager.shared.impact(style: .medium)
    }

    private func togglePause() {
        if sessionState == .active {
            sessionState = .paused
            HapticManager.shared.impact(style: .light)
        } else if sessionState == .paused {
            sessionState = .active
            HapticManager.shared.impact(style: .light)
        }
    }

    private func completeSession() {
        sessionState = .completed
        stopTimer()
        pulseScale = 1.2
        HapticManager.shared.notification(type: .success)
        stopRecoveryFocusBlock()
    }

    private func endSessionEarly() {
        sessionState = .completed
        stopTimer()
        HapticManager.shared.impact(style: .medium)
        stopRecoveryFocusBlock()
    }

    private func completeWithRating(_ rating: Int) {
        guard let sessionId = sessionId,
              let activity = selectedActivity,
              let start = startTime else { return }

        let actualDuration = Date().timeIntervalSince(start)

        // Record completion with rating
        recoveryTrackingService.recordRecoveryCompletion(
            for: sessionId,
            actualDuration: actualDuration,
            selectedActivity: activity,
            effectivenessRating: rating
        )

        // Dismiss after brief delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            dismiss()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Focus Block Management
    
    private func createRecoveryFocusBlock(activity: RecoveryActivity, duration: TimeInterval) {
        AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] createRecoveryFocusBlock() called", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - activity: \(activity.name)", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - duration: \(Int(duration/60)) minutes", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - recoveryFocusBlockId: \(recoveryFocusBlockId?.uuidString ?? "nil")", category: .recovery)
        
        // ✅ FIX: Check if we already created a focus block for this session
        if let existingBlockId = recoveryFocusBlockId {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Recovery focus block already created with ID: \(existingBlockId)", category: .recovery)
            return
        }
        
        let now = Date()
        let calendar = Calendar.current
        let title = "\(activity.name) Recovery (\(formatDuration(duration)))"
        
        AppLogger.info("🔍 [RECOVERY_DEBUG] - title: \(title)", category: .recovery)
        AppLogger.info("🔍 [RECOVERY_DEBUG] - startTime: \(now)", category: .recovery)
        
        // Log all existing recovery blocks
        let allRecoveryBlocks = focusBlockManager.focusBlocks.filter { $0.type == .recovery }
        AppLogger.info("🔍 [RECOVERY_DEBUG] - Total recovery blocks in manager: \(allRecoveryBlocks.count)", category: .recovery)
        for (index, block) in allRecoveryBlocks.enumerated() {
            AppLogger.info("🔍 [RECOVERY_DEBUG]   [\(index)] ID: \(block.id), Title: \(block.title), Start: \(block.startTime), Status: \(block.status)", category: .recovery)
        }
        
        // ✅ FIX: Check for duplicate recovery blocks with same title and start time (within 5 seconds)
        let existingDuplicate = focusBlockManager.focusBlocks.first { block in
            block.type == .recovery &&
            block.title == title &&
            abs(block.startTime.timeIntervalSince(now)) < 5.0 // Within 5 seconds
        }
        
        if let duplicate = existingDuplicate {
            AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Duplicate recovery block found: \(duplicate.title) (ID: \(duplicate.id)), reusing existing block", category: .recovery)
            AppLogger.warning("🔍 [RECOVERY_DEBUG] - Duplicate startTime: \(duplicate.startTime), Time diff: \(abs(duplicate.startTime.timeIntervalSince(now)))s", category: .recovery)
            recoveryFocusBlockId = duplicate.id
            HapticManager.shared.notification(type: .warning)
            return
        }
        
        // Check if there's already an active recovery block
        if let activeBlock = focusBlockManager.getActiveBlock() {
            AppLogger.info("🔍 [RECOVERY_DEBUG] - Active block found: \(activeBlock.title), Type: \(activeBlock.type)", category: .recovery)
            if activeBlock.type == .recovery {
                AppLogger.warning("🔍 [RECOVERY_DEBUG] ⚠️ Cannot create recovery block - already have active recovery block: \(activeBlock.title) (ID: \(activeBlock.id))", category: .recovery)
                // Reuse the existing active block
                recoveryFocusBlockId = activeBlock.id
                HapticManager.shared.notification(type: .warning)
                return
            }
        } else {
            AppLogger.info("🔍 [RECOVERY_DEBUG] - No active block found", category: .recovery)
        }
        
        let tcmPhase = EnergyHelpers.getTCMPhase(for: calendar.component(.hour, from: now))
        
        let recoveryBlock = FocusBlock(
            title: title,
            startTime: now,
            duration: duration,
            tcmPhase: tcmPhase.character,
            type: .recovery,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil,
            taskName: "Recovery Session",
            projectName: "Health & Wellness",
            userNoveltyRating: 0.3 // Recovery is somewhat routine
        )
        
        AppLogger.info("🔍 [RECOVERY_DEBUG] Creating new recovery block with ID: \(recoveryBlock.id)", category: .recovery)
        
        do {
            try focusBlockManager.addFocusBlock(recoveryBlock)
            recoveryFocusBlockId = recoveryBlock.id
            AppLogger.success("🔍 [RECOVERY_DEBUG] ✅ Recovery focus block created successfully: \(recoveryBlock.title) (ID: \(recoveryBlock.id))", category: .recovery)
            
            // Log all recovery blocks after creation
            let updatedRecoveryBlocks = focusBlockManager.focusBlocks.filter { $0.type == .recovery }
            AppLogger.info("🔍 [RECOVERY_DEBUG] - Total recovery blocks after creation: \(updatedRecoveryBlocks.count)", category: .recovery)
            for (index, block) in updatedRecoveryBlocks.enumerated() {
                AppLogger.info("🔍 [RECOVERY_DEBUG]   [\(index)] ID: \(block.id), Title: \(block.title), Start: \(block.startTime), Status: \(block.status)", category: .recovery)
            }
            
            HapticManager.shared.notification(type: .success)
            
            // Force UI update
            DispatchQueue.main.async {
                focusBlockManager.objectWillChange.send()
            }
        } catch {
            AppLogger.error("🔍 [RECOVERY_DEBUG] ❌ Failed to create recovery focus block: \(error.localizedDescription)", category: .recovery)
            HapticManager.shared.notification(type: .error)
        }
        
        AppLogger.info("🔍 [RECOVERY_DEBUG] ═══════════════════════════════════════", category: .recovery)
    }
    
    private func stopRecoveryFocusBlock() {
        guard let blockId = recoveryFocusBlockId else { return }
        
        AppLogger.info("[RECOVERY_SESSION] 🛑 Stopping recovery focus block: \(blockId)", category: .focusBlock)
        focusBlockManager.stopFocusBlock(withId: blockId)
        recoveryFocusBlockId = nil
        
        // Force UI update
        DispatchQueue.main.async {
            focusBlockManager.objectWillChange.send()
        }
    }

    // MARK: - Helper Functions
    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        if minutes < 60 {
            return "\(minutes) min"
        } else {
            let hours = minutes / 60
            let remainingMinutes = minutes % 60
            return remainingMinutes > 0 ? "\(hours)h \(remainingMinutes)m" : "\(hours)h"
        }
    }

    private func formatTimeRemaining(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - Recovery Activity Card
struct RecoveryActivityCard: View {
    let activity: RecoveryActivity
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: activity.icon)
                .font(.system(size: 32))
                .foregroundColor(isSelected ? .white : .blue)

            Text(activity.name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(isSelected ? .white : .primary)
        }
        .frame(height: 120)
        .frame(maxWidth: .infinity)
        .padding()
        .background(isSelected ? Color.accentColor : Color(.systemBackground))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
        )
        .shadow(radius: isSelected ? 4 : 2)
        .scaleEffect(isSelected ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isSelected)
        .onTapGesture {
            onTap()
        }
    }
}

// ✅ NEW: Enhanced Recovery Activity Card with Pillar Indicators
struct RecoveryActivityCardEnhanced: View {
    let activity: RecoveryActivity
    let isSelected: Bool
    let recoveryType: RecoveryType
    let onTap: () -> Void
    
    enum RecoveryType {
        case physiological  // Reduces Sleep Pressure (Pillar 2)
        case psychological  // Boosts Dopamine (Pillar 3)
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                // Icon
                Image(systemName: activity.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : iconColor)
                
                // Activity name
                Text(activity.name)
                    .font(.caption2.bold())
                    .foregroundColor(isSelected ? .white : .primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                
                // ✅ NEW: Pillar indicator badge
                HStack(spacing: 4) {
                    Image(systemName: pillarIcon)
                        .font(.system(size: 8))
                    Text(pillarLabel)
                        .font(.system(size: 7))
                }
                .foregroundColor(isSelected ? .white.opacity(0.9) : badgeColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.white.opacity(0.2) : badgeColor.opacity(0.15))
                )
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? cardColor : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? cardColor : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
    
    // Color coding based on recovery type
    private var iconColor: Color {
        switch recoveryType {
        case .physiological: return .blue
        case .psychological: return .purple
        }
    }
    
    private var cardColor: Color {
        switch recoveryType {
        case .physiological: return .blue
        case .psychological: return .purple
        }
    }
    
    private var badgeColor: Color {
        switch recoveryType {
        case .physiological: return .blue
        case .psychological: return .purple
        }
    }
    
    private var pillarIcon: String {
        switch recoveryType {
        case .physiological: return "battery.100"  // Pillar 2: Battery
        case .psychological: return "sparkles"     // Pillar 3: Spark
        }
    }
    
    private var pillarLabel: String {
        switch recoveryType {
        case .physiological: return "Pressure ↓"
        case .psychological: return "Dopamine ↑"
        }
    }
}

// MARK: - Recovery Rating View
struct RecoveryRatingView: View {
    let onRating: (Int) -> Void
    @State private var selectedRating: Int = 0
    @State private var showingRating = false

    var body: some View {
        VStack(spacing: 16) {
            Text("How effective was this recovery session?")
                .font(.headline)
                .multilineTextAlignment(.center)

            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { rating in
                    Button(action: {
                        selectedRating = rating
                        showingRating = true
                        HapticManager.shared.impact(style: .light)

                        // Auto-submit after brief delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            onRating(rating)
                        }
                    }) {
                        Image(systemName: rating <= selectedRating ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundColor(rating <= selectedRating ? .yellow : .gray)
                            .scaleEffect(rating <= selectedRating ? 1.2 : 1.0)
                            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedRating)
                    }
                }
            }

            if showingRating {
                Text(getRatingText(selectedRating))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .transition(.opacity)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(radius: 4)
    }

    private func getRatingText(_ rating: Int) -> String {
        switch rating {
        case 1: return "Not very helpful"
        case 2: return "Somewhat helpful"
        case 3: return "Moderately helpful"
        case 4: return "Very helpful"
        case 5: return "Extremely helpful"
        default: return ""
        }
    }
}

// MARK: - Duration Picker View
struct DurationPickerView: View {
    @Binding var selectedDuration: Int

    var body: some View {
        VStack(spacing: 16) {
            Text("Duration")
                .font(.headline)
                .foregroundColor(.primary)

            ZStack {
                // Background circle
                Circle()
                    .stroke(Color.gray.opacity(0.3), lineWidth: 4)
                    .frame(width: 120, height: 120)

                // Progress circle indicating selected duration
                Circle()
                    .trim(from: 0, to: CGFloat(selectedDuration) / 30.0)
                    .stroke(
                        Color.accentColor,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedDuration)

                // Duration display in center
                VStack(spacing: 2) {
                    Text("\(selectedDuration)")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundColor(.blue)

                    Text("min")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            // Duration picker wheel
            Picker("Duration", selection: $selectedDuration) {
                ForEach(1...30, id: \.self) { minute in
                    Text("\(minute) min").tag(minute)
                }
            }
            .pickerStyle(.wheel)
            .frame(height: 120)
            .clipped()
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(radius: 4)
    }
}

#Preview {
    RecoverySessionView(
        recoveryTrackingService: RecoveryTrackingService(),
        focusBlockManager: FocusBlockManager(),
        recoveryTrigger: RecoveryTrigger(
            type: .consecutiveIntensiveWork,
            priority: 80,
            title: "Time to Recharge",
            message: "You've completed 120 minutes of intensive work. Take a break to restore your cognitive energy.",
            suggestedDuration: 15 * 60,
            contextLabel: "High Focus Session",
            reason: "Consecutive intensive work detected",
            detailedDescription: "Extended focus sessions benefit from regular breaks",
            recoveryActivities: [
                RecoveryActivity(
                    name: "Deep Breathing",
                    icon: "lungs.fill",
                    description: "Focused breathing for relaxation",
                    estimatedDuration: 5 * 60,
                    energyRestoration: 3.5
                ),
                RecoveryActivity(
                    name: "Light Stretching",
                    icon: "figure.flexibility",
                    description: "Gentle movements to release tension",
                    estimatedDuration: 10 * 60,
                    energyRestoration: 4.0
                )
            ],
            metadata: RecoveryMetadata(
                triggeredAt: Date(),
                sessionLength: 120 * 60,
                sessionsCount: 2,
                energyLevel: 2.5,
                lastRecoveryTime: nil,
                urgency: .high
            )
        )
    )
}