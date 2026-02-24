import SwiftUI
import EventKit
import Combine

// Extracted models - now in FocusBlockCreatorModels.swift
// Extracted SmartSuggestionEngine - now in Services/SmartSuggestionEngine.swift
// Extracted SmartRecommendationEngine - now in Services/SmartRecommendationEngine.swift

// MARK: - Contextual Header Component

struct ContextualHeader: View {
    let context: SmartFocusBlockCreatorConfig.CreationContext
    let currentTime: Date
    let energyLevel: String
    let energyColor: Color
    let recommendations: [TimeRecommendation]
    let energyDisplayMode: Bool
    let energyProfileManager: EnergyDataManager
    let energyScoringEngine: EnergyScoringEngine
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(contextualTitle)
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Text(contextualSubtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Energy Score Indicator
                VStack(alignment: .trailing, spacing: 4) {
                    Text(energyLevel)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(energyColor)
                    
                    Text("Energy")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Context-specific additional info
            if let additionalInfo = contextualAdditionalInfo {
                Text(additionalInfo)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(energyColor.opacity(0.1))
                    .cornerRadius(8)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private var contextualTitle: String {
        switch context {
        case .noActiveBlock:
            return getDynamicFocusMessage()
        case .hasActiveBlock(_):
            return "Continue or start something new?"
        case .hasConflicts(_):
            return "Schedule around your commitments"
        case .planningMode:
            return "Plan your focus sessions"
        case .quickCreate:
            return "Quick focus session"
        }
    }
    
    private func getDynamicFocusMessage() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            // Use personalized energy scoring system (consistent with energy badge)
            let energyScore = getPersonalizedEnergyScore(for: hour)
            let energyLevel = EnergyHelpers.convertEnergyScoreToLevel(energyScore)

            switch energyLevel {
            case "High":
                return "Perfect time for your most challenging work"
            case "Medium-High":
                return "Great time for demanding tasks"
            case "Medium":
                return "Good time for focused work"
            case "Medium-Low":
                return "Better suited for lighter activities"
            case "Low":
                return "Consider rest or very light tasks"
            case "Very Low":
                return "Consider rest or very light tasks"
            case "Sleep":
                return "Time to rest and sleep"
            default:
                return "Time to focus"
            }
        } else {
            // 🎯 FIXED: Use TCM energy system (same as UnifiedEnergyService)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)

            switch energyLevel {
            case "High":
                return "Perfect time for focus work"
            case "Medium-High":
                return "Great time for productive work"
            case "Medium":
                return "Good time for focused tasks"
            case "Medium-Low":
                return "Decent time for lighter work"
            case "Low":
                return "Consider a break or light activity"
            default:
                return "Time to focus"
            }
        }
    }

    private func getPersonalizedEnergyScore(for hour: Int) -> Double {
        // Get user's personalized energy level for this hour
        // This should match the logic used for energy badges and activity suggestions

        // Use precise time-based calculation for current hour, hour-based for other hours
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        if hour == currentHour {
            return energyScoringEngine.getUserEnergyScore(at: currentTime)
        } else {
            return energyScoringEngine.getUserEnergyScore(for: hour)
        }
    }
    
    private var contextualSubtitle: String {
        switch context {
        case .noActiveBlock:
            return getDynamicEnergyDescription()
        case .hasActiveBlock(let activeBlock):
            return "You have an active \(activeBlock.type.rawValue.lowercased()) session"
        case .hasConflicts(let conflicts):
            return "Found \(conflicts.count) calendar event\(conflicts.count > 1 ? "s" : "") to work around"
        case .planningMode:
            return "Schedule focus blocks for the next few hours"
        case .quickCreate:
            return "Start a focused session right now"
        }
    }
    
    private func getDynamicEnergyDescription() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            // Use personalized energy scoring system (consistent with energy badge and title)
            let energyScore = getPersonalizedEnergyScore(for: hour)
            let energyLevel = EnergyHelpers.convertEnergyScoreToLevel(energyScore)

            switch energyLevel {
            case "High":
                return "Your energy is optimal for productive work"
            case "Medium-High":
                return "Your energy is great for focused tasks"
            case "Medium":
                return "Your energy is good for moderate work"
            case "Medium-Low":
                return "Your energy is suitable for lighter activities"
            case "Low":
                return "Your energy is low - consider resting"
            case "Very Low":
                return "Your energy is low - consider resting"
            case "Sleep":
                return "Your energy is low - time to sleep"
            default:
                return "Your energy is ready for work"
            }
        } else {
            // 🎯 FIXED: Use TCM energy system (same as UnifiedEnergyService)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)

            switch energyLevel {
            case "High":
                return "Your energy is optimal for productive work"
            case "Medium-High":
                return "Your energy is great for focused tasks"
            case "Medium":
                return "Your energy is good for moderate work"
            case "Medium-Low":
                return "Your energy is suitable for lighter activities"
            case "Low":
                return "Your energy is low - consider resting"
            default:
                return "Your energy is ready for work"
            }
        }
    }
    
    private var contextualAdditionalInfo: String? {
        switch context {
        case .hasActiveBlock(let activeBlock):
            return "Current session ends at \(activeBlock.actualEndTime.formatted(date: Date.FormatStyle.DateStyle.omitted, time: Date.FormatStyle.TimeStyle.shortened))"
        case .hasConflicts(let conflicts):
            // Show the time of the first actual suggestion instead of calculating independently
            // This ensures consistency between "Next available" and the suggestion cards
            if let firstSuggestion = recommendations.first {
                return "Next available: \(firstSuggestion.startTime.formatted(date: Date.FormatStyle.DateStyle.omitted, time: Date.FormatStyle.TimeStyle.shortened))"
            }
            // Fallback to original logic if no suggestions are available
            if let nextConflict = conflicts.first(where: { $0.startDate > currentTime }),
               let endDate = nextConflict.endDate {
                let suggestionStartTime = Calendar.current.date(byAdding: .minute, value: 15, to: endDate) ?? endDate
                return "Next available: \(suggestionStartTime.formatted(date: Date.FormatStyle.DateStyle.omitted, time: Date.FormatStyle.TimeStyle.shortened))"
            }
            return nil
        default:
            return nil
        }
    }
}


// MARK: - Smart Focus Block Creator

struct SmartFocusBlockCreator: View {
    @Environment(\.dismiss) private var dismiss
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine

    // ✅ NEW: Access AppStateStore for mitochondrial energy
    @StateObject private var appState = AppStateStore.shared

    let calendarManager: CalendarManager
    let config: SmartFocusBlockCreatorConfig
    let energyDisplayMode: Bool // false = TCM, true = Smart

    @State private var step: Step = .activity
    @State private var cameFromSmartSuggestions: Bool = false // Track navigation source
    @State private var selectedType: FocusBlockType
    @State private var recommendations: [TimeRecommendation] = []
    @State private var selectedRecommendation: TimeRecommendation?
    @State private var customStartDate: Date
    @State private var durationMinutes: Int
    @State private var showManualPicker = false
    @State private var expandedReasonIds: Set<UUID> = []

    // Enhanced novelty detection fields
    @State private var taskName: String = ""
    @State private var projectName: String = ""
    @State private var userNoveltyRating: Double? = nil
    
    // New adaptive system state
    @State private var smartSuggestions: [SmartSuggestion] = []
    @State private var showAdaptiveInterface: Bool
    @State private var selectedSuggestion: SmartSuggestion?
    @State private var showTwoOptionInterface: Bool

    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))
    private let now: Date

    init(
        calendarManager: CalendarManager,
        config: SmartFocusBlockCreatorConfig = .default,
        energyDisplayMode: Bool = false,
        now: Date = Date()
    ) {
        self.calendarManager = calendarManager
        self.config = config
        self.energyDisplayMode = energyDisplayMode
        self.now = now

        print("🔍 [SmartFocusBlockCreator] INIT CALLED")
        print("   - Config flow: \(config.flow)")
        print("   - Config context: \(config.context)")

        let initialType = config.preselectedType ?? .deepWork
        _selectedType = State(initialValue: initialType)

        let defaultStart = config.preferredStartTime ?? SmartFocusBlockCreator.defaultStartDate(now: now)
        _customStartDate = State(initialValue: defaultStart)

        _durationMinutes = State(initialValue: SmartFocusBlockCreator.defaultDuration(for: initialType))
        
        // Set interface based on config flow
        switch config.flow {
        case .adaptiveInterface:
            print("   - Setting up adaptiveInterface flow")
            // Show two-option interface for adaptive flow
            _showAdaptiveInterface = State(initialValue: false)
            _showTwoOptionInterface = State(initialValue: true)
            _step = State(initialValue: .activity)
        case .findTime:
            print("   - Setting up findTime flow")
            // Go directly to Find Time flow
            _showAdaptiveInterface = State(initialValue: false)
            _showTwoOptionInterface = State(initialValue: false)
            _step = State(initialValue: .activity)
        case .startNow:
            print("   - Setting up startNow flow")
            // Go directly to Start Now flow
            _showAdaptiveInterface = State(initialValue: false)
            _showTwoOptionInterface = State(initialValue: false)
            _step = State(initialValue: .activity)
            // Use preferredStartTime if provided (from smart suggestions), otherwise use now for immediate start
            _customStartDate = State(initialValue: config.preferredStartTime ?? now)
        }
        print("   - Initialization complete")
    }

    var body: some View {
        VStack(spacing: 0) {
            if showTwoOptionInterface {
                // Simplified Two-Option Interface (Default) - Extension Modal Style
                VStack(spacing: 0) {
                    // Header
                    VStack(spacing: 8) {
                        Text("Create Focus Block")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text("Choose how you'd like to create your focus block")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                    
                    // Two Option List (Extension Modal Style)
                    VStack(spacing: 0) {
                        // Option 1: Suggest My Next Focus
                        Button(action: {
                            // Route to Smart Creator (existing flow)
                            showTwoOptionInterface = false
                            showAdaptiveInterface = true
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack {
                                Text("Suggest My Next Focus")
                                    .font(.body)
                                    .foregroundColor(.blue)
                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color.clear)
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        Divider()
                            .padding(.leading, 20)
                        
                        // Option 2: Find Time for My Activity
                        Button(action: {
                            // Route to Find Time flow (existing flow)
                            showTwoOptionInterface = false
                            showAdaptiveInterface = false
                            step = .activity // Start the Find Time flow
                            HapticManager.shared.impact(style: .medium)
                        }) {
                            HStack {
                                Text("Find Time for My Activity")
                                    .font(.body)
                                    .foregroundColor(.blue)
                                Spacer()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
                            .background(Color.clear)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .padding(.horizontal, 20)
                    
                    Spacer()
                    
                    // Cancel Button (Extension Modal Style)
                    Button(action: {
                        dismiss()
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Text("Cancel")
                                .font(.body)
                                .foregroundColor(.blue)
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .background(Color.clear)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
            } else {
                // Show the existing flows when user makes a choice
                NavigationView {
                    VStack(spacing: 0) {
                        if showAdaptiveInterface {
                            // Smart Creator Flow (existing)
                            ScrollView {
                                VStack(spacing: 20) {
                                    // Contextual Header
                                    ContextualHeader(
                                        context: config.context,
                                        currentTime: now,
                                        energyLevel: getCurrentEnergyLevel(),
                                        energyColor: getCurrentEnergyColor(),
                                        recommendations: recommendations,
                                        energyDisplayMode: energyDisplayMode,
                                        energyProfileManager: energyProfileManager,
                                        energyScoringEngine: energyScoringEngine
                                    )
                                    .padding(.horizontal, 20)
                                    .padding(.top, 20)
                                    
                                    // Smart Suggestions
                                    VStack(spacing: 16) {
                                        HStack {
                                            Text("Smart Suggestions")
                                                .font(.headline)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.primary)

                                            Spacer()
                                            
                                            Button("Find time for my activity") {
                                                showAdaptiveInterface = false
                                                step = .activity // Start the Find Time flow
                                                HapticManager.shared.impact(style: .light)
                                            }
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 8)
                                            .background(Color.primaryRed)
                                            .cornerRadius(8)
                                        }
                                    }
                                    .padding(.horizontal, 20)
                                    
                                    ForEach(smartSuggestions, id: \.id) { suggestion in
                                        SmartSuggestionRowNew(
                                            suggestion: suggestion,
                                            onTap: {
                                                selectedSuggestion = suggestion
                                                handleSuggestionTap(suggestion)
                                            },
                                            onQuickAction: {
                                                handleQuickAction(suggestion)
                                            }
                                        )
                                        .padding(.horizontal, 20)
                                    }
                                }
                                
                                Spacer(minLength: 100)
                            }
                        } else {
                            // Traditional Interface
                            VStack(spacing: 0) {
                                StepIndicator(step: step, flow: config.flow)
                                    .padding(.top, 12)

                                Divider().padding(.top, 8)

                                content
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                                Divider()

                                bottomBar
                                    .padding(.horizontal)
                                    .padding(.vertical, 12)
                            }
                        }
                    }
                    .navigationTitle(config.flow == .startNow ? "Start Focus Block" : "Find Time")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Close") { 
                                // If opened from action sheet (not showing two-option interface), dismiss the sheet
                                if !showTwoOptionInterface {
                                    dismiss()
                                } else {
                                    showTwoOptionInterface = true
                                }
                                HapticManager.shared.impact(style: .light)
                            }
                        }
                    }
                }
            }
        }
        .onAppear { 
            refreshRecommendations()
            generateSmartSuggestions()
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            // Refresh suggestions when focus blocks change (e.g., when active block is completed)
            generateSmartSuggestions()
            // Also refresh recommendations to catch newly available time slots after early completion
            refreshRecommendations()
        }
        .loadingState(for: .smartSuggestions, customMessage: "Finding your best focus times...")
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .activity:
            ActivitySelectionView(
                selectedType: $selectedType,
                onSelect: handleActivitySelection,
                showMatchScores: config.flow == .startNow,
                getMatchScore: config.flow == .startNow ? getActivityMatchScore : nil,
                flow: config.flow
            )
                .padding()
        case .taskDetails:
            TaskDetailsView(
                taskName: $taskName,
                projectName: $projectName,
                userNoveltyRating: $userNoveltyRating,
                activityType: selectedType
            )
                .padding()
        case .context:
            // Context step removed - should never reach here, but handle gracefully
            EmptyView()
        case .time:
            TimeSelectionView(
                selectedType: selectedType,
                recommendations: recommendations,
                selectedRecommendation: $selectedRecommendation,
                showManualPicker: $showManualPicker,
                customStartDate: $customStartDate,
                expandedReasonIds: $expandedReasonIds,
                defaultDurationMinutes: SmartFocusBlockCreator.defaultDuration(for: selectedType),
                focusBlockManager: focusBlockManager,
                energyProfileManager: energyProfileManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode,
                energyScoringEngine: energyScoringEngine,
                onRefresh: refreshRecommendations
            )
            .padding(.horizontal)
        case .duration:
            DurationSelectionView(
                selectedType: selectedType,
                durationMinutes: $durationMinutes,
                durationOptions: durationOptions
            )
            .padding()
        case .summary:
            ConfirmationSummary(
                selectedType: selectedType,
                startDate: customStartDate,
                durationMinutes: durationMinutes,
                recommendation: selectedRecommendation,
                conflict: currentConflictEvaluation,
                focusBlockManager: focusBlockManager,
                energyProfileManager: energyProfileManager,
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode,
                energyScoringEngine: energyScoringEngine
            )
            .padding()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step != .activity {
                Button("Back") {
                    handleBackButton()
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(10)
            }

            Spacer()

            Button(step == .summary ? "Add Focus Block" : "Next") {
                print("🔵 SmartFocusBlockCreator: Button tapped - Step: \(step), CanProceed: \(canProceed)")
                if step == .summary {
                    print("🔵 SmartFocusBlockCreator: About to save focus block...")
                }
                handlePrimaryAction()
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(canProceed ? Color.primaryRed : Color.gray.opacity(0.4))
            .foregroundColor(.white)
            .cornerRadius(12)
            .disabled(!canProceed)
        }
    }

    private var canProceed: Bool {
        switch step {
        case .activity:
            return true
        case .taskDetails:
            return true // Optional fields - user can skip
        case .context:
            // Context step removed - should never reach here
            return true
        case .time:
            return selectedRecommendation != nil || showManualPicker
        case .duration:
            return durationMinutes > 0
        case .summary:
            let conflicts = currentConflictEvaluation
            let canProceed = !conflicts.isBlocking

            // Debug logging for conflict issues
            if !canProceed {
                print("🚫 SmartFocusBlockCreator: Button disabled due to conflicts:")
                print("   - Has focus block conflict: \(conflicts.hasFocusBlockConflict)")
                print("   - Has calendar conflict: \(conflicts.hasCalendarConflict)")
                print("   - Start time: \(customStartDate)")
                print("   - Duration: \(durationMinutes) minutes")
            } else {
                print("✅ SmartFocusBlockCreator: No conflicts, button should be enabled")
            }

            return canProceed
        }
    }

    private var currentConflictEvaluation: ConflictEvaluation {
        return ConflictEvaluator.evaluate(
            start: customStartDate,
            duration: TimeInterval(durationMinutes * 60),
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )
    }

    private func handleActivitySelection(_ newType: FocusBlockType) {
        selectedType = newType
        durationMinutes = SmartFocusBlockCreator.defaultDuration(for: newType)
        refreshRecommendations()
    }

    private func handlePrimaryAction() {
        switch step {
        case .activity:
            // Go to task details step first
            step = .taskDetails
        case .taskDetails:
            // After task details, go to duration for startNow, or time for findTime
            if config.flow == .startNow {
                step = .duration
            } else {
                step = .time
            }
        case .context:
            // Context step removed - should never reach here, but handle gracefully
            step = .duration
        case .time:
            if let selection = selectedRecommendation {
                customStartDate = selection.startTime
            }
            step = .duration
        case .duration:
            step = .summary
        case .summary:
            saveFocusBlock()
        }
    }

    private func saveFocusBlock() {
        print("💾 SmartFocusBlockCreator: Starting saveFocusBlock()")
        print("   - Selected type: \(selectedType)")
        print("   - Start time: \(customStartDate)")
        print("   - Duration: \(durationMinutes) minutes")

        let durationSeconds = TimeInterval(durationMinutes * 60)
        let tcmPhase = focusBlockManager.getTCMRecommendation(for: customStartDate)

        // Debug: Check variables right before FocusBlock creation
        print("🐛 SmartFocusBlockCreator: About to create FocusBlock")
        print("   - projectName string: '\(projectName)'")
        print("   - taskName string: '\(taskName)'")
        print("   - projectName isEmpty: \(projectName.isEmpty)")
        print("   - taskName isEmpty: \(taskName.isEmpty)")
        print("   - projectName param: \(projectName.isEmpty ? "nil" : "'\(projectName)'")")
        print("   - taskName param: \(taskName.isEmpty ? "nil" : "'\(taskName)'")")

        var block = FocusBlock(
            title: selectedType.rawValue,
            startTime: customStartDate,
            duration: durationSeconds,
            tcmPhase: tcmPhase,
            type: selectedType,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil,
            taskName: taskName.isEmpty ? nil : taskName,
            projectName: projectName.isEmpty ? nil : projectName,
            userNoveltyRating: userNoveltyRating
        )

        // Auto-detect context tags
        block.contextTags = autoDetectContextTags(for: block)

        // Save project and task data to storage for future suggestions
        if !projectName.isEmpty {
            ProjectTaskStorage.shared.saveProject(projectName)
        }
        if !taskName.isEmpty {
            ProjectTaskStorage.shared.saveTask(taskName)
        }

        do {
            try focusBlockManager.addFocusBlock(block)
            HapticManager.shared.notification(type: .success)
            dismiss()
        } catch {
            print("❌ SmartFocusBlockCreator: Failed to add focus block: \(error)")
            AppLogger.error("Failed to add focus block: \(error.localizedDescription)", category: .focusBlock)
            HapticManager.shared.notification(type: .error)
            // TODO: Show user-friendly error message
        }
    }

    /// Auto-detect context tags based on current state
    private func autoDetectContextTags(for block: FocusBlock) -> [ContextTag] {
        var tags: [ContextTag] = []
        let blockStartTime = block.startTime
        
        // 1. Sleep Quality (Priority: Manual entry > HealthKit efficiency > HealthKit duration)
        let healthKit = HealthKitManager.shared
        let sleepManager = ManualSleepManager.shared
        
        // Priority 1: Check for manual sleep entry (most recent data)
        if let manualEntry = sleepManager.getLastNightSleep() {
            let sleepHours = manualEntry.sleepDurationHours
            if sleepHours >= 7.0 {
                tags.append(.goodSleep)
            } else if sleepHours < 6.0 {
                tags.append(.poorSleep)
            }
        }
        // Priority 2: Check HealthKit sleep efficiency
        else if healthKit.sleepEfficiency > 0 {
            if healthKit.sleepEfficiency >= 0.85 {
                tags.append(.goodSleep)
            } else if healthKit.sleepEfficiency < 0.75 {
                tags.append(.poorSleep)
            }
        }
        // Priority 3: Fallback to HealthKit sleep duration
        else if healthKit.lastNightSleep > 0 {
            let sleepHours = healthKit.lastNightSleep / 3600.0
            if sleepHours >= 7.0 {
                tags.append(.goodSleep)
            } else if sleepHours < 6.0 {
                tags.append(.poorSleep)
            }
        }
        
        // 2. Hydration (HydrationManager)
        let hydrationManager = HydrationManager.shared
        // Use dailyTotal directly to avoid triggering state updates
        let goal = hydrationManager.getHydrationGoal()
        let hydrationProgress = goal > 0 ? Double(hydrationManager.dailyTotal) / Double(goal) : 0.0
        if hydrationProgress >= 0.5 {
            tags.append(.wellHydrated)
        } else if hydrationProgress > 0 {
            tags.append(.underHydrated)
        }
        
        // 3. Post-Meal (Meal logs)
        let fastingManager = IntermittentFastingManager.shared
        let meals = fastingManager.getMealsForToday()
        let twoHoursAgo = blockStartTime.addingTimeInterval(-2 * 3600)
        if meals.contains(where: { $0.timestamp >= twoHoursAgo }) {
            tags.append(.postMeal)
        }
        
        // 4. Coffee (Coffee logs)
        let coffeeManager = CoffeeManager.shared
        let coffeeLogs = coffeeManager.getCoffeeLogs(for: Date())
        let threeHoursAgo = blockStartTime.addingTimeInterval(-3 * 3600)
        if coffeeLogs.contains(where: { $0.timestamp >= threeHoursAgo }) {
            tags.append(.hadCoffee)
        }
        
        // 5. Exercise (HealthKit workouts)
        if healthKit.hasWorkoutInLast24Hours() {
            tags.append(.exercisedToday)
        }
        
        return tags
    }
    
    private func refreshRecommendations() {
        // ══════════════════════════════════════════════════════════════
        // FIX: Create fresh config with current context to handle early completion
        // The original config may have a stale activeBlock with old actualEndTime
        // ══════════════════════════════════════════════════════════════
        let freshConfig = createFreshConfig()
        
        let engine = SmartRecommendationEngine(
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager,
            calendarManager: calendarManager,
            now: now,
            healthKitManager: HealthKitManager.shared,
            energyScoringEngine: energyScoringEngine
        )

        recommendations = engine.getSmartTimeRecommendations(
            for: selectedType,
            expectedDurationMinutes: durationMinutes,
            config: freshConfig
        )
        .sorted { $0.startTime < $1.startTime } // Sort by nearest time first

        if let preferredTime = freshConfig.preferredStartTime ?? config.preferredStartTime {
            selectedRecommendation = recommendations.first { recommendation in
                abs(recommendation.startTime.timeIntervalSince(preferredTime)) < 60
            }
        } else {
            selectedRecommendation = recommendations.first
        }
    }
    
    /// Create a fresh config with current context to handle dynamically changing state
    /// (e.g., when blocks complete early, we need the latest actualEndTime)
    private func createFreshConfig() -> SmartFocusBlockCreatorConfig {
        // Re-evaluate context to get the latest activeBlock with updated actualEndTime
        let currentActiveBlock = focusBlockManager.getActiveBlock()
        let todayEvents = calendarManager.todayEvents.filter { !$0.isAllDay }
        
        let freshContext: SmartFocusBlockCreatorConfig.CreationContext
        if let active = currentActiveBlock {
            freshContext = .hasActiveBlock(active)
        } else if !todayEvents.isEmpty {
            freshContext = .hasConflicts(todayEvents)
        } else {
            freshContext = .noActiveBlock
        }
        
        // Preserve other config properties, but update context
        return SmartFocusBlockCreatorConfig(
            preselectedType: config.preselectedType,
            preferredStartTime: config.preferredStartTime,
            source: config.source,
            context: freshContext,
            flow: config.flow
        )
    }
    
    private func generateSmartSuggestions() {
        // Start loading state
        LoadingStateManager.shared.startLoading(operation: .smartSuggestions)
        
        // Simulate async operation with delay for better UX
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.smartSuggestions = SmartSuggestionEngine.generateContextualSuggestions(
                context: self.config.context,
                currentTime: self.now,
                focusBlockManager: self.focusBlockManager,
                energyProfileManager: self.energyProfileManager,
                calendarManager: self.calendarManager,
                energyDisplayMode: self.energyDisplayMode,
                preferredStartTime: self.config.preferredStartTime,
                source: self.config.source,
                healthKitManager: HealthKitManager.shared
            )

            
            // Complete loading state
            LoadingStateManager.shared.completeLoading(operation: .smartSuggestions)
        }
    }
    
    private func testMealWindowCalculation() {
        print("🔍 [TEST_MEAL_WINDOWS] ========================================")
        
        let mealManager = MealTimingManager.shared
        let mealTimes = mealManager.calculateMealTimes(
            wakeTime: UserPreferencesManager.shared.wakeTime,
            sleepTime: UserPreferencesManager.shared.sleepTime
        )
        
        print("🔍 [TEST_MEAL_WINDOWS] Wake: \(UserPreferencesManager.shared.wakeTime)")
        print("🔍 [TEST_MEAL_WINDOWS] Sleep: \(UserPreferencesManager.shared.sleepTime)")
        print("🔍 [TEST_MEAL_WINDOWS] Breakfast: \(mealTimes.breakfastStart) - \(mealTimes.breakfastEnd)")
        print("🔍 [TEST_MEAL_WINDOWS] Lunch: \(mealTimes.lunchStart) - \(mealTimes.lunchEnd)")
        print("🔍 [TEST_MEAL_WINDOWS] Dinner: \(mealTimes.dinnerStart) - \(mealTimes.dinnerEnd)")
        
        // Test 00:22 specifically
        let calendar = Calendar.current
        let testTime = calendar.date(bySettingHour: 0, minute: 22, second: 0, of: Date()) ?? Date()
        
        let tolerance: TimeInterval = 15 * 60
        let isInBreakfastWindow = testTime >= mealTimes.breakfastStart.addingTimeInterval(-tolerance) &&
                                 testTime <= mealTimes.breakfastEnd.addingTimeInterval(tolerance)
        let isInLunchWindow = testTime >= mealTimes.lunchStart.addingTimeInterval(-tolerance) &&
                             testTime <= mealTimes.lunchEnd.addingTimeInterval(tolerance)
        let isInDinnerWindow = testTime >= mealTimes.dinnerStart.addingTimeInterval(-tolerance) &&
                              testTime <= mealTimes.dinnerEnd.addingTimeInterval(tolerance)
        
        print("🔍 [TEST_MEAL_WINDOWS] Test time 00:22: \(testTime)")
        print("🔍 [TEST_MEAL_WINDOWS] In breakfast window: \(isInBreakfastWindow)")
        print("🔍 [TEST_MEAL_WINDOWS] In lunch window: \(isInLunchWindow)")
        print("🔍 [TEST_MEAL_WINDOWS] In dinner window: \(isInDinnerWindow)")
        print("🔍 [TEST_MEAL_WINDOWS] Should be filtered: \(!(isInBreakfastWindow || isInLunchWindow || isInDinnerWindow))")
        print("🔍 [TEST_MEAL_WINDOWS] ========================================")
    }
    
    private func handleSuggestionTap(_ suggestion: SmartSuggestion) {
        // Switch to traditional interface with pre-filled values
        selectedType = suggestion.activity
        customStartDate = suggestion.startTime
        durationMinutes = Int(suggestion.duration / 60)
        showAdaptiveInterface = false
        cameFromSmartSuggestions = true // Mark that user came from Smart Suggestions
        step = .taskDetails // Go to task details first to collect enhanced novelty data
        refreshRecommendations() // Refresh recommendations for the selected activity

        HapticManager.shared.impact(style: .medium)
    }
    
    private func handleQuickAction(_ suggestion: SmartSuggestion) {
        // Create focus block immediately with project/task data
        let focusBlock = FocusBlock(
            title: suggestion.activity.rawValue,
            startTime: suggestion.startTime,
            duration: suggestion.duration,
            tcmPhase: getTCMPhase(for: suggestion.startTime),
            type: suggestion.activity,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil,
            taskName: taskName.isEmpty ? nil : taskName,
            projectName: projectName.isEmpty ? nil : projectName,
            userNoveltyRating: userNoveltyRating
        )

        // Debug: Quick action focus block creation
        print("🐛 SmartFocusBlockCreator: Quick action block created")
        print("   - Title: \(focusBlock.title)")
        print("   - Project: \(focusBlock.projectName ?? "nil")")
        print("   - Task: \(focusBlock.taskName ?? "nil")")

        do {
            try focusBlockManager.addFocusBlock(focusBlock)
            HapticManager.shared.notification(type: .success)
            dismiss()
        } catch {
            AppLogger.error("Failed to add focus block: \(error.localizedDescription)", category: .focusBlock)
            HapticManager.shared.notification(type: .error)
            // TODO: Show user-friendly error message
        }
    }

    private func handleBackButton() {
        // If user came from Smart Suggestions and is on Task Details, Time, or Duration page, go back to Smart Suggestions
        if cameFromSmartSuggestions && (step == .taskDetails || step == .time || step == .duration) {
            showAdaptiveInterface = true
            cameFromSmartSuggestions = false // Reset the flag
        } else {
            // Normal back behavior - use flow-aware previous step
            step = step.previous(for: config.flow)
        }
    }
    
    // 🎯 FIXED: Now uses same logic as UnifiedEnergyService for consistency
    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: now)
        let minute = Calendar.current.component(.minute, from: now)

        let result: String
        let calculationMethod: String

        if energyDisplayMode {
            // Enhanced mode: Use minute-precision interpolated energy score (same as UnifiedEnergyService)
            let energyScore = energyScoringEngine.getUserEnergyScore(at: now)
            result = EnergyHelpers.convertEnergyScoreToLevel(energyScore)
            calculationMethod = "Enhanced(at:\(hour):\(String(format: "%02d", minute)), score:\(String(format: "%.2f", energyScore)))"
        } else {
            // Basic mode: Use hour-based Scientific calculation (same as UnifiedEnergyService)
            result = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
            calculationMethod = "Scientific(hour:\(hour))"
        }

        // Debug logging to track energy calculation paths

        return result
    }
    
    // 🎯 FIXED: Now uses same logic as UnifiedEnergyService for consistency
    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: now)
        let minute = Calendar.current.component(.minute, from: now)

        let result: Color
        let calculationMethod: String

        if energyDisplayMode {
            // Enhanced mode: Use minute-precision interpolated energy score (same as UnifiedEnergyService)
            let energyScore = energyScoringEngine.getUserEnergyScore(at: now)
            result = EnergyColorSystem.getEnergyColor(score: energyScore)
            calculationMethod = "Enhanced(at:\(hour):\(String(format: "%02d", minute)), score:\(String(format: "%.2f", energyScore)))"
        } else {
            // Basic mode: Use hour-based Scientific calculation (same as UnifiedEnergyService)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
            result = EnergyColorSystem.getEnergyColor(level: energyLevel)
            calculationMethod = "Scientific(hour:\(hour), level:\(energyLevel))"
        }

        // Debug logging to track energy calculation paths

        return result
    }
    
    private func getTCMPhase(for date: Date) -> String {
        let hour = Calendar.current.component(.hour, from: date)
        let phase = EnergyHelpers.getTCMPhase(for: hour)
        return phase.name
    }

    private static func defaultStartDate(now: Date) -> Date {
        let calendar = Calendar.current
        let rounded = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: 0, second: 0, of: now) ?? now
        return calendar.date(byAdding: .hour, value: 1, to: rounded) ?? now
    }

    private static func defaultDuration(for type: FocusBlockType) -> Int {
        switch type {
        case .deepWork, .creative:
            return 90
        case .admin, .learning:
            return 60
        case .meeting:
            return 45
        case .exercise:
            return 45
        case .recovery:
            return 30
        }
    }
    
    // MARK: - Match Score Calculation for Start Now Flow
    
    private func getActivityMatchScore(for type: FocusBlockType) -> (score: Int, description: String) {
        let currentTime = Date()
        // ✅ FIX: Use mitochondrial energy for current time (same as home view)
        let energyScore = appState.energyState.currentEnergyScore
        let activityType = ActivityTypeMapper.activityType(for: type)
        let matchPercent = SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType)
        
        let description = getMatchDescription(score: Int(matchPercent), activity: type)
        return (Int(matchPercent), description)
    }
    
    private func getMatchDescription(score: Int, activity: FocusBlockType) -> String {
        switch score {
        case 80...100: return "Excellent time for \(activity.rawValue.lowercased())"
        case 60...79: return "Good time for \(activity.rawValue.lowercased())"
        case 40...59: return "Moderate energy for \(activity.rawValue.lowercased())"
        case 20...39: return "Low energy for \(activity.rawValue.lowercased())"
        default: return "Very low energy for \(activity.rawValue.lowercased())"
        }
    }
    
    private func getMatchScoreColor(score: Int) -> Color {
        switch score {
        case 80...100: return .green
        case 60...79: return .green.opacity(0.8)
        case 40...59: return .orange
        case 20...39: return .red.opacity(0.8)
        default: return .red
        }
    }
}

// MARK: - Step Enum

extension SmartFocusBlockCreator {
    enum Step: CaseIterable {
        case activity
        case taskDetails
        case context
        case time
        case duration
        case summary

        var title: String {
            switch self {
            case .activity: return "Activity"
            case .taskDetails: return "Details"
            case .context: return "Context"
            case .time: return "Time"
            case .duration: return "Duration"
            case .summary: return "Confirm"
            }
        }

        func previous(for flow: SmartFocusBlockCreatorConfig.CreationFlow) -> Step {
            switch self {
            case .activity: return .activity
            case .taskDetails: return .activity
            case .time:
                return .taskDetails
            case .duration:
                // For startNow flow, go back to task details (skip time)
                return flow == .startNow ? .taskDetails : .time
            case .summary: return .duration
            case .context: return .activity // Fallback (shouldn't be used)
            }
        }
    }
}

// MARK: - Step Indicator

private struct StepIndicator: View {
    let step: SmartFocusBlockCreator.Step
    let flow: SmartFocusBlockCreatorConfig.CreationFlow

    var body: some View {
        let steps = visibleSteps
        return HStack(alignment: .center, spacing: 16) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, item in
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .fill(index <= stepIndex ? Color.primaryRed.opacity(0.15) : Color.gray.opacity(0.1))
                            .frame(width: 32, height: 32)

                        Text("\(index + 1)")
                            .font(.footnote)
                            .fontWeight(step == item ? .bold : .regular)
                            .foregroundColor(index <= stepIndex ? .primaryRed : .secondary)
                    }

                    Text(item.title)
                        .font(.caption2)
                        .foregroundColor(index <= stepIndex ? .primaryRed : .secondary)
                }
            }
        }
        .onAppear {
            print("🔍 [StepIndicator] Rendering - Flow: \(flow), Steps: \(steps.count)")
        }
    }

    private var visibleSteps: [SmartFocusBlockCreator.Step] {
        // Always filter out context step for all flows
        if flow == .startNow {
            let steps = SmartFocusBlockCreator.Step.allCases.filter { $0 != .time && $0 != .context }
            print("   - [visibleSteps] startNow: \(steps.count) steps")
            return steps
        } else {
            let steps = SmartFocusBlockCreator.Step.allCases.filter { $0 != .context }
            print("   - [visibleSteps] other: \(steps.count) steps")
            return steps
        }
    }
    
    private var stepIndex: Int {
        visibleSteps.firstIndex(of: step) ?? 0
    }
}

// MARK: - Task Details View

private struct TaskDetailsView: View {
    @Binding var taskName: String
    @Binding var projectName: String
    @Binding var userNoveltyRating: Double?
    let activityType: FocusBlockType

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Project Name with Auto-Complete
                VStack(alignment: .leading, spacing: 8) {
                    ProjectAutoCompleteField(
                        text: $projectName,
                        onCommit: {
                            // Save project when user selects or finishes typing
                            if !projectName.isEmpty {
                                ProjectTaskStorage.shared.saveProject(projectName)
                            }
                        }
                    )

                    Text("Optional: Project or broader context")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Task Name with Auto-Complete
                VStack(alignment: .leading, spacing: 8) {
                    TaskAutoCompleteField(
                        text: $taskName,
                        onCommit: {
                            // Save task when user selects or finishes typing
                            if !taskName.isEmpty {
                                ProjectTaskStorage.shared.saveTask(taskName)
                            }
                        }
                    )

                    Text("Optional: Specific task you're working on")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Novelty Rating
                VStack(alignment: .leading, spacing: 12) {
                    Text("How novel does this feel?")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text("Rate from routine work to completely new territory")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    // Novelty Options
                    VStack(spacing: 8) {
                        ForEach(noveltyOptions, id: \.value) { option in
                            Button(action: {
                                userNoveltyRating = option.value
                                HapticManager.shared.impact(style: .light)
                            }) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(option.emoji)
                                                .font(.title3)
                                            Text(option.label)
                                                .font(.subheadline)
                                                .fontWeight(.medium)
                                        }
                                        Text(option.description)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    if userNoveltyRating == option.value {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.blue)
                                    }
                                }
                                .padding(.vertical, 12)
                                .padding(.horizontal, 16)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(userNoveltyRating == option.value ? Color.blue.opacity(0.1) : Color(.systemGray6))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(
                                            userNoveltyRating == option.value ? Color.blue : Color.clear,
                                            lineWidth: 2
                                        )
                                )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }

                    // Skip Option
                    Button(action: {
                        userNoveltyRating = nil
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack {
                            Text("Skip - let us detect automatically")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                            Spacer()
                            if userNoveltyRating == nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.blue)
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(userNoveltyRating == nil ? Color.blue.opacity(0.1) : Color(.systemGray6))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(
                                    userNoveltyRating == nil ? Color.blue : Color.clear,
                                    lineWidth: 2
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }

                // Info Box
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Enhanced predictions")
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Text("These details help us predict your energy more accurately by understanding task similarity and personal novelty patterns.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.orange.opacity(0.1))
                .cornerRadius(12)
            }
        }
        .onAppear {
            // Debug: Track when TaskDetailsView appears and data changes
            print("🐛 TaskDetailsView: appeared")
            print("   - Initial projectName: '\(projectName)'")
            print("   - Initial taskName: '\(taskName)'")
        }
        .onChange(of: projectName) { _, newValue in
            print("🐛 TaskDetailsView: projectName changed to '\(newValue)'")
        }
        .onChange(of: taskName) { _, newValue in
            print("🐛 TaskDetailsView: taskName changed to '\(newValue)'")
        }
    }

    private var noveltyOptions: [(value: Double, label: String, emoji: String, description: String)] {
        [
            (0.0, "Very routine", "📋", "Done this many times before"),
            (0.3, "Somewhat familiar", "🔄", "Similar to previous work"),
            (0.6, "Moderately new", "🎯", "Some new aspects or approaches"),
            (0.9, "Quite novel", "🚀", "Significantly different from usual work"),
            (1.0, "Completely new", "✨", "Never done anything like this before")
        ]
    }
}

// MARK: - Activity Selection

private struct ActivitySelectionView: View {
    @Binding var selectedType: FocusBlockType
    let onSelect: (FocusBlockType) -> Void
    let showMatchScores: Bool
    let getMatchScore: ((FocusBlockType) -> (score: Int, description: String))?
    let flow: SmartFocusBlockCreatorConfig.CreationFlow

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    // Filter activities based on flow - exclude recovery and exercise from smart interfaces
    private var availableActivities: [FocusBlockType] {
        switch flow {
        case .findTime:
            // "Pick & Schedule" - exclude recovery and exercise (use specialized FABs instead)
            return FocusBlockType.allCases.filter { $0 != .recovery && $0 != .exercise }
        case .adaptiveInterface, .startNow:
            // Smart interfaces - exclude recovery and exercise (use specialized FABs instead)
            return FocusBlockType.allCases.filter { $0 != .recovery && $0 != .exercise }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose what you want to focus on")
                    .font(.headline)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(availableActivities, id: \.self) { type in
                        Button {
                            selectedType = type
                            onSelect(type)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Image(systemName: type.icon)
                                        .font(.title3)
                                        .foregroundColor(type.color)

                                    Spacer()

                                    if selectedType == type {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green)
                                    }
                                }

                                Text(type.rawValue)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)

                                // Show match score for startNow flow
                                if showMatchScores, let getMatchScore = getMatchScore {
                                    let matchData = getMatchScore(type)
                                    HStack {
                                        Text("\(matchData.score)% Match")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(getMatchScoreColor(matchData.score))
                                            .cornerRadius(8)
                                        Spacer()
                                    }
                                } else {
                                    Text(type.energyRequirementDescription)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(selectedType == type ? Color.primaryRed.opacity(0.08) : Color.gray.opacity(0.08))
                            .cornerRadius(12)
                        }
                    }
                }
            }
        }
    }
    
    private func getMatchScoreColor(_ score: Int) -> Color {
        switch score {
        case 80...100: return .green
        case 60...79: return .green.opacity(0.8)
        case 40...59: return .orange
        case 20...39: return .red.opacity(0.8)
        default: return .red
        }
    }
}

private extension FocusBlockType {
    var energyRequirementDescription: String {
        switch self {
        case .deepWork, .creative:
            return "Needs high energy focus"
        case .admin:
            return "Best with steady energy"
        case .learning:
            return "Needs sustained attention"
        case .meeting:
            return "Requires social energy"
        case .exercise:
            return "Needs physical peak"
        case .recovery:
            return "Low energy restorative"
        }
    }
}

// MARK: - Time Selection

private struct TimeSelectionView: View {
    let selectedType: FocusBlockType
    let recommendations: [TimeRecommendation]
    @Binding var selectedRecommendation: TimeRecommendation?
    @Binding var showManualPicker: Bool
    @Binding var customStartDate: Date
    @Binding var expandedReasonIds: Set<UUID>

    let defaultDurationMinutes: Int
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let calendarManager: CalendarManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    let energyScoringEngine: EnergyScoringEngine
    let onRefresh: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                ForEach(recommendations) { recommendation in
                    RecommendationCard(
                        recommendation: recommendation,
                        isSelected: recommendation == selectedRecommendation,
                        expandedReasonIds: $expandedReasonIds,
                        energyScoringEngine: energyScoringEngine,
                        energyDisplayMode: energyDisplayMode
                    ) {
                        selectedRecommendation = recommendation
                        customStartDate = recommendation.startTime
                        showManualPicker = false
                    }
                }

                manualOverride
            }
            .padding(.vertical, 16)
            .padding(.bottom, 100) // Extra padding to ensure button is accessible
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Smart recommendations")
                    .font(.headline)
                Spacer()
                Button("Refresh") { onRefresh() }
                    .font(.caption)
            }

            Text("Best times based on your energy, schedule, and TCM rhythms")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    private var manualOverride: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                #if DEBUG
                AppLogger.debug("Custom time button tapped", category: .schedule)
                #endif
                showManualPicker.toggle()
                if showManualPicker {
                    selectedRecommendation = nil
                }
            } label: {
                HStack {
                    Image(systemName: "clock.badge.checkmark")
                        .foregroundColor(.blue)
                    Text("Pick a custom time")
                        .foregroundColor(.blue)
                    Spacer()
                    if showManualPicker {
                        Image(systemName: "chevron.up")
                            .foregroundColor(.blue)
                    } else {
                        Image(systemName: "chevron.down")
                            .foregroundColor(.blue)
                    }
                }
                .font(.subheadline)
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            if showManualPicker {
                VStack(alignment: .leading, spacing: 12) {
                    DatePicker(
                        "Start",
                        selection: $customStartDate,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .labelsHidden()

                    let preview = PerformancePreview(
                        startDate: customStartDate,
                        type: selectedType,
                        focusBlockManager: focusBlockManager,
                        energyProfileManager: self.energyProfileManager,
                        calendarManager: calendarManager,
                        durationMinutes: defaultDurationMinutes,
                        energyDisplayMode: self.energyDisplayMode,
                        energyScoringEngine: self.energyScoringEngine
                    )

                    preview
                }
                .padding(16)
                .background(Color.gray.opacity(0.08))
                .cornerRadius(12)
                .animation(.easeInOut(duration: 0.2), value: showManualPicker)
            }
        }
    }
}

private struct RecommendationCard: View {
    let recommendation: TimeRecommendation
    let isSelected: Bool
    @Binding var expandedReasonIds: Set<UUID>
    let energyScoringEngine: EnergyScoringEngine
    let energyDisplayMode: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                // ══════════════════════════════════════════════════════════════
                // NEW: Show context label if present
                // ══════════════════════════════════════════════════════════════
                if let contextLabel = recommendation.contextLabel {
                    HStack(spacing: 6) {
                        Image(systemName: contextIconName(for: contextLabel))
                            .font(.caption)
                            .foregroundColor(.blue)
                        Text(contextLabel)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recommendation.startTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)

                        Text(recommendation.startTime, formatter: DateFormatterCache.shortDate)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    PerformanceBadge(score: recommendation.score)
                }

                HStack(spacing: 6) {
                    // Calculate energy score directly from recommendation's startTime
                    // This ensures each recommendation shows its own unique energy level
                    let energyScore: Double = {
                        if energyDisplayMode {
                            return energyScoringEngine.getUserEnergyScore(at: recommendation.startTime)
                        } else {
                            let hour = Calendar.current.component(.hour, from: recommendation.startTime)
                            let tcmLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: EnergyDataManager.shared)
                            return SmartRecommendationEngine.convertEnergyLevelToScore(tcmLevel)
                        }
                    }()
                    
                    // ✅ FIX: Use the same percentage calculation as Energy Ring for consistency
                    // Energy Ring formula: (score / 6.0) * 100, converted to 0-1 range for progress
                    let energyProgress: Double = {
                        let score = max(0.0, energyScore) // Clamp to positive values
                        return min(1.0, score / 6.0) // Linear 0-6 → 0-1 range
                    }()
                    
                    EnergyScoreRing(
                        energyScore: energyScore,
                        size: 20
                    )
                    
                    // Energy % value next to the circle
                    Text("\(Int(energyProgress * 100))%")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }

                if recommendation.conflict.isBlocking {
                    ConflictLabel(description: recommendation.conflict.description)
                }

                if expandedReasonIds.contains(recommendation.id) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(recommendation.reason.details, id: \.self) { detail in
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "info.circle")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(detail)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        if !recommendation.alternativeSlots.isEmpty {
                            Divider()
                            Text("Alternatives")
                                .font(.caption)
                                .fontWeight(.semibold)
                            ForEach(recommendation.alternativeSlots) { alternative in
                                HStack {
                                    Text(alternative.label)
                                        .font(.caption)
                                    Spacer()
                                    PerformanceBadge(score: alternative.score)
                                }
                            }
                        }
                    }
                }

                Button {
                    if expandedReasonIds.contains(recommendation.id) {
                        expandedReasonIds.remove(recommendation.id)
                    } else {
                        expandedReasonIds.insert(recommendation.id)
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(expandedReasonIds.contains(recommendation.id) ? "Hide details" : "Why this time?")
                        Image(systemName: expandedReasonIds.contains(recommendation.id) ? "chevron.up" : "chevron.down")
                    }
                    .font(.caption)
                }
                .buttonStyle(.plain)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Color.primaryRed.opacity(0.12) : Color.gray.opacity(0.08))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
            )
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }

    // ══════════════════════════════════════════════════════════════
    // NEW: Helper to get icon for context label
    // ══════════════════════════════════════════════════════════════
    private func contextIconName(for label: String) -> String {
        switch label {
        case "After Session Ends":
            return "clock.arrow.circlepath"
        case let str where str.contains("Tomorrow"):
            return "sun.horizon.fill"
        case let str where str.contains("After"):
            return "calendar.badge.clock"
        case "Next Available":
            return "clock.fill"
        default:
            return "star.fill"
        }
    }
}

// MARK: - Duration Selection

struct DurationSelectionView: View {
    let selectedType: FocusBlockType
    @Binding var durationMinutes: Int
    let durationOptions: [Int]

    // Always show 30, 60, 90, 120 as button options
    private var recommendedDurations: [Int] {
        [30, 60, 90, 120]
    }

    static let durationPresets: [FocusBlockType: [Int]] = [
        .deepWork: [60, 90, 120],
        .creative: [60, 90],
        .admin: [30, 45, 60],
        .learning: [45, 60, 75],
        .meeting: [30, 45, 60],
        .exercise: [30, 45, 60]
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("How long do you plan to focus?")
                .font(.headline)

            HStack {
                ForEach(recommendedDurations, id: \.self) { option in
                    Button("\(option) min") {
                        durationMinutes = option
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(option == durationMinutes ? Color.primaryRed.opacity(0.2) : Color.gray.opacity(0.12))
                    .foregroundColor(option == durationMinutes ? .primaryRed : .primary)
                    .cornerRadius(10)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Slider(
                    value: Binding(
                        get: { Double(durationMinutes) },
                        set: { durationMinutes = Int($0) }
                    ),
                    in: Double(durationOptions.first ?? 15)...Double(durationOptions.last ?? 180),
                    step: 15
                )

                Text("Selected: \(durationMinutes) minutes")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text(selectedType.durationHint)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

private extension FocusBlockType {
    var durationHint: String {
        switch self {
        case .deepWork:
            return "Deep work benefits from 60-120 minute sessions to reach flow."
        case .creative:
            return "Creative work thrives in 60-120 minute explorations."
        case .admin:
            return "Administrative tasks stay sharp in 30-60 minute bursts."
        case .learning:
            return "Learning sticks best with 45-75 minute focused sessions."
        case .meeting:
            return "Keep collaborative meetings within 45 minutes where possible."
        case .exercise:
            return "Exercise blocks are optimized at 30-60 minutes."
        case .recovery:
            return "Recovery sessions work best in 15-30 minute intervals."
        }
    }
}

// MARK: - Confirmation Summary

private struct ConfirmationSummary: View {
    let selectedType: FocusBlockType
    let startDate: Date
    let durationMinutes: Int
    let recommendation: TimeRecommendation?
    let conflict: ConflictEvaluation
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let calendarManager: CalendarManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    let energyScoringEngine: EnergyScoringEngine

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard

                if conflict.isBlocking {
                    ConflictLabel(description: conflict.description)
                }

                insights
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: selectedType.icon)
                    .foregroundColor(selectedType.color)
                Text(selectedType.rawValue)
                    .font(.headline)
                Spacer()
            }

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Start")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(startDate, style: .time)
                        .font(.title3)
                        .fontWeight(.semibold)
                    Text(startDate, formatter: DateFormatterCache.shortDate)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 4) {
                    Text("Duration")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(durationMinutes) min")
                        .font(.title3)
                        .fontWeight(.semibold)
                }
            }

            PerformancePreview(
                startDate: startDate,
                type: selectedType,
                focusBlockManager: focusBlockManager,
                energyProfileManager: self.energyProfileManager,
                calendarManager: calendarManager,
                durationMinutes: durationMinutes,
                energyDisplayMode: self.energyDisplayMode,
                energyScoringEngine: self.energyScoringEngine
            )
        }
        .padding()
        .background(Color.gray.opacity(0.08))
        .cornerRadius(12)
    }

    private var insights: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Why this works")
                .font(.subheadline)
                .fontWeight(.semibold)

            if let recommendation {
                ForEach(recommendation.reason.details, id: \.self) { detail in
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "checkmark.circle")
                            .font(.caption)
                            .foregroundColor(.green)
                        Text(detail)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            } else {
                Text("Custom time chosen manually. We'll still track energy alignment after the session.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Shared Components

private struct PerformancePreview: View {
    let startDate: Date
    let type: FocusBlockType
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let calendarManager: CalendarManager
    let durationMinutes: Int
    let energyDisplayMode: Bool // false = TCM, true = Smart
    let energyScoringEngine: EnergyScoringEngine
    
    // ✅ NEW: Access AppStateStore for mitochondrial energy (same as home view)
    @StateObject private var appState = AppStateStore.shared

    private var hour: Int {
        Calendar.current.component(.hour, from: startDate)
    }

    private var activityType: ActivityType {
        ActivityTypeMapper.activityType(for: type)
    }
    
    // ✅ NEW: Check if startDate is more than 1 hour in the future
    private var isFarFuture: Bool {
        let timeDifference = startDate.timeIntervalSince(Date())
        return timeDifference > 3600 // More than 1 hour in the future
    }

    private var energyLevel: String {
        if energyDisplayMode {
            // ✅ FIX: Use mitochondrial energy from AppStateStore for current/near-future times
            // Use new future hour calculation for far future times (>1 hour)
            let generalEnergyScore: Double
            if isFarFuture {
                // Far future: Use new future hour calculation (current mitochondrial score + time adjustments)
                let currentMitochondrialScore = appState.energyState.currentEnergyScore
                let pillarBreakdown = appState.energyState.cachedMitochondrialResult?.pillarBreakdown
                let targetHour = Calendar.current.component(.hour, from: startDate)
                generalEnergyScore = energyScoringEngine.getUserEnergyScoreForFuture(
                    hour: targetHour,
                    currentMitochondrialScore: currentMitochondrialScore,
                    currentPillarBreakdown: pillarBreakdown
                )
            } else {
                // Current/near-future: Use mitochondrial energy (same as home view)
                generalEnergyScore = appState.energyState.currentEnergyScore
            }
            return EnergyHelpers.convertEnergyScoreToLevel(generalEnergyScore)
        } else {
            // 🎯 FIXED: TCM mode - Use traditional TCM energy level (same as UnifiedEnergyService)
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
        }
    }

    private var energyScore: Double {
        if energyDisplayMode {
            // ✅ FIX: Use mitochondrial energy from AppStateStore for current/near-future times
            // Use new future hour calculation for far future times (>1 hour)
            if isFarFuture {
                // Far future: Use new future hour calculation (current mitochondrial score + time adjustments)
                let currentMitochondrialScore = appState.energyState.currentEnergyScore
                let pillarBreakdown = appState.energyState.cachedMitochondrialResult?.pillarBreakdown
                let targetHour = Calendar.current.component(.hour, from: startDate)
                let futureScore = energyScoringEngine.getUserEnergyScoreForFuture(
                    hour: targetHour,
                    currentMitochondrialScore: currentMitochondrialScore,
                    currentPillarBreakdown: pillarBreakdown
                )
                // For activity match, we still use the general future score
                // (activity-specific adjustments would be applied in match calculation if needed)
                return futureScore
            } else {
                // Current/near-future: Use mitochondrial energy (same as home view)
                return appState.energyState.currentEnergyScore
            }
        } else {
            // 🎯 FIXED: TCM mode - Convert TCM level to score (same as UnifiedEnergyService)
            let tcmLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: energyProfileManager)
            return convertTCMEnergyToScore(tcmLevel)
        }
    }

    private var performancePercent: Double {
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: energyScore, activityType: activityType)
    }

    // Helper function to convert TCM energy level to numeric score
    private func convertTCMEnergyToScore(_ tcmLevel: String) -> Double {
        return SmartRecommendationEngine.convertEnergyLevelToScore(tcmLevel)
    }

    private var conflict: ConflictEvaluation {
        ConflictEvaluator.evaluate(
            start: startDate,
            duration: TimeInterval(durationMinutes * 60),
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // ✅ FIX: Use the same energyScore computed property for consistency with HomeView
                // This ensures the energy ring in step 4 matches the energy ring in HomeView
                let generalEnergyScore = energyScore
                
                // ✅ FIX: Use the same percentage calculation as Energy Ring for consistency
                // Energy Ring formula: (score / 6.0) * 100, converted to 0-1 range for progress
                let energyProgress: Double = {
                    let score = max(0.0, generalEnergyScore) // Clamp to positive values
                    return min(1.0, score / 6.0) // Linear 0-6 → 0-1 range
                }()
                
                EnergyScoreRing(
                    energyScore: generalEnergyScore,
                    size: 24
                )
                
                // Energy % value next to the circle
                Text("\(Int(energyProgress * 100))%")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Spacer()

                PerformanceBadge(score: performancePercent)
            }

            if conflict.isBlocking {
                ConflictLabel(description: conflict.description)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.6))
        .cornerRadius(10)
    }
}

struct PerformanceBadge: View {
    let score: Double

    var body: some View {
        HStack(spacing: 4) {
            Text(matchEmoji)
                .font(.caption)
            Text("\(Int(round(score)))% Match")
                .font(.caption)
                .fontWeight(.semibold)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.15))
        .foregroundColor(color)
        .cornerRadius(6)
    }

    private var matchEmoji: String {
        switch score {
        case 80...100: return "🟢"  // Excellent match
        case 60..<80: return "🟡"   // Good match
        case 40..<60: return "🟠"   // Fair match
        default: return "🔴"        // Poor match
        }
    }

    private var color: Color {
        switch score {
        case 80...100: return .emeraldGreen    // Excellent match
        case 60..<80: return .orange           // Good match
        case 40..<60: return .orange           // Fair match
        default: return .red                   // Poor match
        }
    }
}

struct ConflictLabel: View {
    let description: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(description)
        }
        .font(.caption)
        .foregroundColor(.orange)
        .padding(8)
        .background(Color.orange.opacity(0.15))
        .cornerRadius(8)
    }
}

// MARK: - Conflict Evaluator
// Phase 3.3.1: Migrated to ConflictDetectionService

enum ConflictEvaluator {
    static func evaluate(
        start: Date,
        duration: TimeInterval,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        excludingId: UUID? = nil
    ) -> ConflictEvaluation {
        // Use ConflictDetectionService for unified conflict detection
        let service = ConflictDetectionService(
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )

        let result = service.detectConflicts(
            startTime: start,
            duration: duration,
            excludingBlockId: excludingId,
            excludingEventIds: Set()
        )

        // Map service result to existing ConflictEvaluation model
        // Note: This now properly checks tomorrow's calendar events (bug fix!)
        return ConflictEvaluation(
            hasFocusBlockConflict: result.hasFocusBlockConflict,
            hasCalendarConflict: result.hasCalendarConflict
        )
    }
}

// MARK: - Activity Mapper
// NOTE: ActivityTypeMapper has been extracted to /Mappers/ActivityTypeMapper.swift

// MARK: - Basic Context Selector

struct BasicContextSelector: View {
    @Binding var selectedTags: Set<ContextTag>
    let currentTime: Date

    private var allContextOptions: [ContextTag] {
        // Return all context tags, organized by category for better UX
        // Note: Most tags are now auto-detected, only manual tags shown here
        let boosters: [ContextTag] = [.goodSleep, .wellHydrated, .motivated, .hadCoffee, .exercisedToday]
        let drainers: [ContextTag] = [.poorSleep, .underHydrated, .stressed, .distracted]
        let mixed: [ContextTag] = [.postMeal]

        // Combine all categories
        return boosters + mixed + drainers
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "tag.fill")
                    .foregroundColor(.blue)
                    .font(.caption)

                Text("Your current context")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)

                Spacer()
            }

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                ForEach(allContextOptions, id: \.self) { tag in
                    BasicContextTagButton(
                        tag: tag,
                        isSelected: selectedTags.contains(tag)
                    ) {
                        if selectedTags.contains(tag) {
                            selectedTags.remove(tag)
                        } else {
                            selectedTags.insert(tag)
                        }
                        HapticManager.shared.impact(style: .light)
                    }
                }
            }

            Text("Tap any that apply, or skip to continue")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(Color.blue.opacity(0.05))
        .cornerRadius(8)
    }
}

struct BasicContextTagButton: View {
    let tag: ContextTag
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: tag.icon)
                    .font(.caption2)

                Text(tag.rawValue)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.blue.opacity(0.2) : Color.blue.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 1)
            )
            .foregroundColor(isSelected ? .blue : .secondary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Date Formatter Helpers (DEPRECATED - Use DateFormatterCache instead)


