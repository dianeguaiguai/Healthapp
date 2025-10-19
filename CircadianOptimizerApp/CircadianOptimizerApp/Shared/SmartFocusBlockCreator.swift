import SwiftUI
import EventKit

// Extracted models - now in FocusBlockCreatorModels.swift
// Extracted SmartSuggestionEngine - now in Services/SmartSuggestionEngine.swift

// MARK: - Contextual Header Component

struct ContextualHeader: View {
    let context: SmartFocusBlockCreatorConfig.CreationContext
    let currentTime: Date
    let energyLevel: String
    let energyColor: Color
    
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
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        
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
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        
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
    
    private var contextualAdditionalInfo: String? {
        switch context {
        case .hasActiveBlock(let activeBlock):
            return "Current session ends at \(activeBlock.actualEndTime.formatted(date: .omitted, time: .shortened))"
        case .hasConflicts(let conflicts):
            if let nextConflict = conflicts.first(where: { $0.startDate > currentTime }),
               let endDate = nextConflict.endDate {
                // Show when suggestions actually start (15 minutes after conflict ends)
                let suggestionStartTime = Calendar.current.date(byAdding: .minute, value: 15, to: endDate) ?? endDate
                return "Next available: \(suggestionStartTime.formatted(date: .omitted, time: .shortened))"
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

    let calendarManager: CalendarManager
    let config: SmartFocusBlockCreatorConfig
    let energyDisplayMode: Bool // false = TCM, true = Smart

    @State private var step: Step = .activity
    @State private var selectedType: FocusBlockManager.FocusBlockType
    @State private var recommendations: [TimeRecommendation] = []
    @State private var selectedRecommendation: TimeRecommendation?
    @State private var customStartDate: Date
    @State private var durationMinutes: Int
    @State private var showManualPicker = false
    @State private var expandedReasonIds: Set<UUID> = []
    
    // New adaptive system state
    @State private var smartSuggestions: [SmartSuggestion] = []
    @State private var showAdaptiveInterface: Bool
    @State private var selectedSuggestion: SmartSuggestion?
    @State private var showTwoOptionInterface: Bool = true

    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))
    private let now: Date

    init(
        calendarManager: CalendarManager,
        config: SmartFocusBlockCreatorConfig = .default,
        energyDisplayMode: Bool = false,
        now: Date = Date()
    ) {
        print("🔍 [SmartCreator] Init called with context: \(config.context)")
        self.calendarManager = calendarManager
        self.config = config
        self.energyDisplayMode = energyDisplayMode
        self.now = now

        let initialType = config.preselectedType ?? .deepWork
        _selectedType = State(initialValue: initialType)

        let defaultStart = config.preferredStartTime ?? SmartFocusBlockCreator.defaultStartDate(now: now)
        _customStartDate = State(initialValue: defaultStart)

        _durationMinutes = State(initialValue: SmartFocusBlockCreator.defaultDuration(for: initialType))
        
        // Set interface based on config flow
        switch config.flow {
        case .adaptiveInterface:
            _showAdaptiveInterface = State(initialValue: true)
            _showTwoOptionInterface = State(initialValue: false)
        case .findTime:
            _showAdaptiveInterface = State(initialValue: false)
            _showTwoOptionInterface = State(initialValue: false)
            _step = State(initialValue: .activity)
        }
        
        print("🔍 [SmartCreator] Init completed with context: \(self.config.context)")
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
                                        energyColor: getCurrentEnergyColor()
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
                                StepIndicator(step: step)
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
                    .navigationTitle(showAdaptiveInterface ? "Smart Suggestions" : "Find Time")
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
            print("🔍 [SmartCreator] Focus blocks changed, refreshing suggestions")
            generateSmartSuggestions()
        }
        .loadingState(for: .smartSuggestions, customMessage: "Finding your best focus times...")
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .activity:
            ActivitySelectionView(selectedType: $selectedType, onSelect: handleActivitySelection)
                .padding()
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
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode,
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
                calendarManager: calendarManager,
                energyDisplayMode: energyDisplayMode
            )
            .padding()
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step != .activity {
                Button("Back") {
                    step = step.previous
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(10)
            }

            Spacer()

            Button(step == .summary ? "Add Focus Block" : "Next") {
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
        case .time:
            return selectedRecommendation != nil || showManualPicker
        case .duration:
            return durationMinutes > 0
        case .summary:
            return !currentConflictEvaluation.isBlocking
        }
    }

    private var currentConflictEvaluation: ConflictEvaluation {
        ConflictEvaluator.evaluate(
            start: customStartDate,
            duration: TimeInterval(durationMinutes * 60),
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )
    }

    private func handleActivitySelection(_ newType: FocusBlockManager.FocusBlockType) {
        selectedType = newType
        durationMinutes = SmartFocusBlockCreator.defaultDuration(for: newType)
        refreshRecommendations()
    }

    private func handlePrimaryAction() {
        switch step {
        case .activity:
            step = .time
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
        let durationSeconds = TimeInterval(durationMinutes * 60)
        let tcmPhase = focusBlockManager.getTCMRecommendation(for: customStartDate)

        let block = FocusBlockManager.FocusBlock(
            title: selectedType.rawValue,
            startTime: customStartDate,
            duration: durationSeconds,
            tcmPhase: tcmPhase,
            type: selectedType,
            eventIdentifier: nil,
            reminderOffsetMinutes: nil
        )

        do {
            try focusBlockManager.addFocusBlock(block)
            HapticManager.shared.notification(type: .success)
            dismiss()
        } catch {
            AppLogger.error("Failed to add focus block: \(error.localizedDescription)", category: .focusBlock)
            HapticManager.shared.notification(type: .error)
            // TODO: Show user-friendly error message
        }
    }

    private func refreshRecommendations() {
        let engine = SmartRecommendationEngine(
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager,
            now: now
        )

        recommendations = engine.getSmartTimeRecommendations(
            for: selectedType,
            expectedDurationMinutes: durationMinutes,
            config: config
        )
        .sorted { $0.startTime < $1.startTime } // Sort by nearest time first

        if let preferredTime = config.preferredStartTime {
            selectedRecommendation = recommendations.first { recommendation in
                abs(recommendation.startTime.timeIntervalSince(preferredTime)) < 60
            }
        } else {
            selectedRecommendation = recommendations.first
        }
    }
    
    private func generateSmartSuggestions() {
        // Start loading state
        LoadingStateManager.shared.startLoading(operation: .smartSuggestions)
        
        // Debug logging
        print("🔍 [SmartCreator] Generating suggestions with context: \(config.context)")
        if case .hasActiveBlock(let activeBlock) = config.context {
            print("🔍 [SmartCreator] Active block detected: \(activeBlock.type.rawValue) from \(activeBlock.startTime) to \(activeBlock.actualEndTime)")
        }
        if case .planningMode = config.context, let preferredTime = config.preferredStartTime {
            print("🔍 [SmartCreator] Planning mode with preferred start time: \(preferredTime)")
        }

        // Simulate async operation with delay for better UX
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.smartSuggestions = SmartSuggestionEngine.generateContextualSuggestions(
                context: self.config.context,
                currentTime: self.now,
                focusBlockManager: self.focusBlockManager,
                calendarManager: self.calendarManager,
                energyDisplayMode: self.energyDisplayMode,
                preferredStartTime: self.config.preferredStartTime
            )

            print("🔍 [SmartCreator] Generated \(self.smartSuggestions.count) suggestions")
            for (index, suggestion) in self.smartSuggestions.enumerated() {
                print("🔍 [SmartCreator] Suggestion \(index): \(suggestion.activity.rawValue) - isActiveBlock: \(suggestion.isActiveBlock) - action: \(suggestion.action) - startTime: \(suggestion.startTime)")
            }
            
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
        step = .summary // Jump to summary with pre-filled values
        
        HapticManager.shared.impact(style: .medium)
    }
    
    private func handleQuickAction(_ suggestion: SmartSuggestion) {
        // Create focus block immediately
        let focusBlock = FocusBlockManager.FocusBlock(
            title: suggestion.activity.rawValue,
            startTime: suggestion.startTime,
            duration: suggestion.duration,
            tcmPhase: getTCMPhase(for: suggestion.startTime),
            type: suggestion.activity
        )
        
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
    
    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: now)
        
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }
    
    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: now)
        
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return EnergyColorSystem.getEnergyColor(score: energyScore)
        } else {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return EnergyColorSystem.getEnergyColor(level: energyLevel)
        }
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

    private static func defaultDuration(for type: FocusBlockManager.FocusBlockType) -> Int {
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
        case .recovery: // Meal removed, using recovery instead
            return 30
        }
    }
}

// MARK: - Step Enum

extension SmartFocusBlockCreator {
    enum Step: CaseIterable {
        case activity
        case time
        case duration
        case summary

        var title: String {
            switch self {
            case .activity: return "Activity"
            case .time: return "Time"
            case .duration: return "Duration"
            case .summary: return "Confirm"
            }
        }

        var previous: Step {
            switch self {
            case .activity: return .activity
            case .time: return .activity
            case .duration: return .time
            case .summary: return .duration
            }
        }
    }
}

// MARK: - Step Indicator

private struct StepIndicator: View {
    let step: SmartFocusBlockCreator.Step

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            ForEach(Array(SmartFocusBlockCreator.Step.allCases.enumerated()), id: \.offset) { index, item in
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
    }

    private var stepIndex: Int {
        SmartFocusBlockCreator.Step.allCases.firstIndex(of: step) ?? 0
    }
}

// MARK: - Activity Selection

private struct ActivitySelectionView: View {
    @Binding var selectedType: FocusBlockManager.FocusBlockType
    let onSelect: (FocusBlockManager.FocusBlockType) -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Choose what you want to focus on")
                    .font(.headline)

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(FocusBlockManager.FocusBlockType.allCases, id: \.self) { type in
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

                                Text(type.energyRequirementDescription)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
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
}

private extension FocusBlockManager.FocusBlockType {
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
        case .recovery: // Meal removed, using recovery instead
            return "Moderate energy needed"
        }
    }
}

// MARK: - Time Selection

private struct TimeSelectionView: View {
    let selectedType: FocusBlockManager.FocusBlockType
    let recommendations: [TimeRecommendation]
    @Binding var selectedRecommendation: TimeRecommendation?
    @Binding var showManualPicker: Bool
    @Binding var customStartDate: Date
    @Binding var expandedReasonIds: Set<UUID>

    let defaultDurationMinutes: Int
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    let onRefresh: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                ForEach(recommendations) { recommendation in
                    RecommendationCard(
                        recommendation: recommendation,
                        isSelected: recommendation == selectedRecommendation,
                        expandedReasonIds: $expandedReasonIds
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
                AppLogger.debug("Custom time button tapped", category: .schedule)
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
                        calendarManager: calendarManager,
                        durationMinutes: defaultDurationMinutes,
                        energyDisplayMode: self.energyDisplayMode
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
                    Label(recommendation.energyLevel, systemImage: "bolt.fill")
                        .font(.caption)
                        .foregroundColor(EnergyColorSystem.getEnergyColor(level: recommendation.energyLevel))

                    Text(recommendation.reason.summary)
                        .font(.caption)
                        .foregroundColor(.secondary)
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
    let selectedType: FocusBlockManager.FocusBlockType
    @Binding var durationMinutes: Int
    let durationOptions: [Int]

    private var recommendedDurations: [Int] {
        DurationSelectionView.durationPresets[selectedType] ?? [durationMinutes]
    }

    static let durationPresets: [FocusBlockManager.FocusBlockType: [Int]] = [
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

private extension FocusBlockManager.FocusBlockType {
    var durationHint: String {
        switch self {
        case .deepWork:
            return "Deep work benefits from 60-120 minute sessions to reach flow."
        case .creative:
            return "Creative work thrives in 60-90 minute explorations."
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
        case .recovery: // Meal removed, using recovery instead
            return "Meal times are typically 15-30 minutes for optimal digestion."
        }
    }
}

// MARK: - Confirmation Summary

private struct ConfirmationSummary: View {
    let selectedType: FocusBlockManager.FocusBlockType
    let startDate: Date
    let durationMinutes: Int
    let recommendation: TimeRecommendation?
    let conflict: ConflictEvaluation
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let energyDisplayMode: Bool // false = TCM, true = Smart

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
                calendarManager: calendarManager,
                durationMinutes: durationMinutes,
                energyDisplayMode: self.energyDisplayMode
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
    let type: FocusBlockManager.FocusBlockType
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let durationMinutes: Int
    let energyDisplayMode: Bool // false = TCM, true = Smart

    private var hour: Int {
        Calendar.current.component(.hour, from: startDate)
    }

    private var activityType: ActivityType {
        ActivityTypeMapper.activityType(for: type)
    }

    private var energyLevel: String {
        if energyDisplayMode {
            // Smart mode: Convert personalized score to level
            let personalizedScore = focusBlockManager.getUserActivityEnergyScore(for: type, hour: hour)
            return EnergyHelpers.convertEnergyScoreToLevel(personalizedScore)
        } else {
            // TCM mode: Use traditional TCM energy level
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private var energyScore: Double {
        if energyDisplayMode {
            // Smart mode: Use personalized energy score
            return focusBlockManager.getUserActivityEnergyScore(for: type, hour: hour)
        } else {
            // TCM mode: Convert TCM level to score
            let tcmLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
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
                Label(energyLevel, systemImage: "bolt.fill")
                    .font(.caption)
                    .foregroundColor(EnergyColorSystem.getEnergyColor(level: energyLevel))

                Spacer()

                PerformanceBadge(score: performancePercent)
            }

            if conflict.isBlocking {
                ConflictLabel(description: conflict.description)
            }

            HStack {
                Text(focusBlockManager.getTCMRecommendation(for: startDate))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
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

// MARK: - Recommendation Engine

struct SmartRecommendationEngine {
    let focusBlockManager: FocusBlockManager
    let calendarManager: CalendarManager
    let now: Date

    func getSmartTimeRecommendations(
        for type: FocusBlockManager.FocusBlockType,
        expectedDurationMinutes: Int,
        config: SmartFocusBlockCreatorConfig
    ) -> [TimeRecommendation] {
        let expectedDuration = TimeInterval(expectedDurationMinutes * 60)
        let activityType = ActivityTypeMapper.activityType(for: type)

        let candidateTimes = generateCandidateTimes(config: config)

        let recommendations: [TimeRecommendation] = candidateTimes.compactMap { candidate in
            let hour = Calendar.current.component(.hour, from: candidate)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
            // Use minute-level personalized energy score for accurate calculations
            let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: type, at: candidate)
            let performancePercent = SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activityType)

            // ══════════════════════════════════════════════════════════════
            // CONFLICT CHECK: Filter out conflicted suggestions for Find Time mode
            // ══════════════════════════════════════════════════════════════
            let conflict = ConflictEvaluator.evaluate(
                start: candidate,
                duration: expectedDuration,
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager
            )
            
            // For "Find Time for My Activity" mode, filter out any conflicted suggestions
            if conflict.isBlocking {
                return nil // Skip conflicted suggestions entirely
            }

            let reasons = buildReasons(
                energyLevel: energyLevel,
                type: type,
                tcm: focusBlockManager.getTCMRecommendation(for: candidate),
                compatibility: performancePercent,
                conflict: conflict
            )

            // ══════════════════════════════════════════════════════════════
            // NEW: Detect and assign context label
            // ══════════════════════════════════════════════════════════════

            var contextLabel: String? = nil

            switch config.context {
            case .hasActiveBlock(let activeBlock):
                let timeDiff = abs(candidate.timeIntervalSince(activeBlock.actualEndTime))

                if timeDiff < 16 * 60 && timeDiff > 14 * 60 {
                    // Between 14-16 minutes after session (15 min target)
                    contextLabel = "After Session Ends"
                }

            case .planningMode:
                let calendar = Calendar.current
                let candidateHour = calendar.component(.hour, from: candidate)

                // Label optimal planning times
                switch candidateHour {
                case 9:
                    contextLabel = "Tomorrow Morning"
                case 11:
                    contextLabel = "Tomorrow Late Morning"
                case 14:
                    contextLabel = "Tomorrow Early Afternoon"
                case 16:
                    contextLabel = "Tomorrow Afternoon"
                default:
                    // Check if it's tomorrow
                    if let preferred = config.preferredStartTime,
                       calendar.isDate(candidate, inSameDayAs: preferred) {
                        contextLabel = "Tomorrow"
                    }
                }

            case .hasConflicts(let conflicts):
                // Check if this time is right after a calendar event
                let calendar = Calendar.current
                for event in conflicts {
                    if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate),
                       abs(candidate.timeIntervalSince(afterConflict)) < 60 {
                        contextLabel = "After \(event.title ?? "Event")"
                        break
                    }
                }

            case .noActiveBlock, .quickCreate:
                // Check if this is the next available slot
                let timeDiff = candidate.timeIntervalSince(now)
                if timeDiff > 0 && timeDiff < 30 * 60 {
                    contextLabel = "Next Available"
                }
            }

            return TimeRecommendation(
                startTime: candidate,
                score: performancePercent,
                energyLevel: energyLevel,
                reason: reasons,
                conflict: conflict,
                alternativeSlots: alternativeSlots(for: candidate, type: type, expectedDuration: expectedDuration),
                contextLabel: contextLabel // ← NEW FIELD
            )
        }

        return recommendations
            .sorted { lhs, rhs in
                // Sort by: context label presence (first), then conflict, then score
                if (lhs.contextLabel != nil) != (rhs.contextLabel != nil) {
                    return lhs.contextLabel != nil
                }
                if lhs.conflict.isBlocking == rhs.conflict.isBlocking {
                    return lhs.score > rhs.score
                }
                return rhs.conflict.isBlocking && !lhs.conflict.isBlocking
            }
            .prefix(6)
            .map { $0 }
    }

    private func generateCandidateTimes(config: SmartFocusBlockCreatorConfig) -> [Date] {
        let calendar = Calendar.current
        var times: [Date] = []

        // ══════════════════════════════════════════════════════════════
        // STEP 1: Add context-aware candidates FIRST (highest priority)
        // ══════════════════════════════════════════════════════════════

        switch config.context {
        case .hasActiveBlock(let activeBlock):
            // Candidate 1: "After Session Ends" - 15 minutes after session
            // Natural break time before next focus block
            if let afterTime = calendar.date(byAdding: .minute, value: 15, to: activeBlock.actualEndTime) {
                times.append(afterTime)
            }

            // Candidate 2: Current time (rounded to next 15-min interval)
            // For immediate scheduling during active session
            let currentMinute = calendar.component(.minute, from: now)
            let roundedMinute = ((currentMinute + 14) / 15) * 15
            if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
                times.append(roundedNow)
            }

        case .planningMode:
            // Add optimal planning times throughout the day
            // These match the times shown in Smart suggestions for consistency
            let optimalHours = [9, 11, 14, 16]

            if let preferred = config.preferredStartTime {
                let baseDate = calendar.startOfDay(for: preferred)
                for hour in optimalHours {
                    if let optimalTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                        times.append(optimalTime)
                    }
                }
            }

        case .hasConflicts(let conflicts):
            // Add times AFTER each calendar conflict
            for event in conflicts {
                if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate) {
                    times.append(afterConflict)
                }
            }

        case .noActiveBlock, .quickCreate:
            // Add next available time slot (rounded to next 15-min interval)
            let currentMinute = calendar.component(.minute, from: now)
            let roundedMinute = ((currentMinute + 14) / 15) * 15
            if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
                times.append(roundedNow)
            }
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 2: Use preferredStartTime's DATE as base (not TODAY)
        // ══════════════════════════════════════════════════════════════

        let baseDate: Date
        if let preferred = config.preferredStartTime {
            // Use the DATE from preferredStartTime
            baseDate = calendar.startOfDay(for: preferred)
        } else {
            // Fallback to today
            baseDate = calendar.startOfDay(for: now)
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 3: Generate 24 hourly slots for the TARGET day
        // ══════════════════════════════════════════════════════════════

        for hour in 0..<24 {
            if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                times.append(candidate)
            }
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 4: Add preferred time if specified (exact time)
        // ══════════════════════════════════════════════════════════════

        if let preferred = config.preferredStartTime {
            times.append(preferred)
        }

        // ══════════════════════════════════════════════════════════════
        // STEP 5: Filter out past times (keep if within 5 min buffer)
        // ══════════════════════════════════════════════════════════════

        let cutoffTime = now.addingTimeInterval(-5 * 60) // 5 min ago
        times = times.filter { $0 >= cutoffTime }

        // ══════════════════════════════════════════════════════════════
        // STEP 6: Remove duplicates and sort chronologically
        // ══════════════════════════════════════════════════════════════

        return Array(Set(times)).sorted()
    }

    private func buildReasons(
        energyLevel: String,
        type: FocusBlockManager.FocusBlockType,
        tcm: String,
        compatibility: Double,
        conflict: ConflictEvaluation
    ) -> TimeRecommendation.RecommendationReason {
        var details: [String] = []
        details.append("Energy level is \(energyLevel), matching \(type.rawValue.lowercased()).")
        details.append(tcm)
        details.append("Performance forecast around \(Int(compatibility))% based on your energy data.")

        if conflict.hasFocusBlockConflict {
            details.append("This slot overlaps an existing focus block.")
        }

        if conflict.hasCalendarConflict {
            details.append("Calendar event overlap detected — consider alternative times.")
        }

        let summary = conflict.isBlocking ? "Needs adjustment due to conflict" : "Aligned with your energy rhythm"

        return TimeRecommendation.RecommendationReason(summary: summary, details: details)
    }

    private func alternativeSlots(
        for date: Date,
        type: FocusBlockManager.FocusBlockType,
        expectedDuration: TimeInterval
    ) -> [TimeRecommendation.AlternativeSlot] {
        let calendar = Calendar.current
        let offsets = [-2, 2, 3]

        return offsets.compactMap { offset -> TimeRecommendation.AlternativeSlot? in
            guard let alternative = calendar.date(byAdding: .hour, value: offset, to: date) else { return nil }
            let score = SmartRecommendationEngine.performanceScore(
                for: alternative,
                focusType: type,
                focusBlockManager: focusBlockManager
            )

            let label = alternativeFormatter.string(from: alternative)
            return TimeRecommendation.AlternativeSlot(label: label, startTime: alternative, score: score)
        }
    }

    private var alternativeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "E HH:mm"
        return formatter
    }

    static func performanceScore(for date: Date, focusType: FocusBlockManager.FocusBlockType, focusBlockManager: FocusBlockManager) -> Double {
        let hour = Calendar.current.component(.hour, from: date)
        return performanceScore(for: hour, focusType: focusType, focusBlockManager: focusBlockManager)
    }

    static func performanceScore(for hour: Int, focusType: FocusBlockManager.FocusBlockType, focusBlockManager: FocusBlockManager) -> Double {
        let activity = ActivityTypeMapper.activityType(for: focusType)
        // Use personalized energy score for accurate performance calculation
        let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: focusType, hour: hour)
        return SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activity)
    }

    // MARK: - TCM Phase Calculation (Wake-Time Relative)

    /// Get TCM phase name for a given hour (wake-time adapted)
    static func getTCMPhaseForHour(_ hour: Int, focusBlockManager: FocusBlockManager? = nil) -> String {
        // Calculate hours since wake for personalized TCM phases
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // TCM phases relative to wake time
        switch hoursAfterWake {
        case 0..<2: return "Large Intestine Time"   // 0-2 hrs: Elimination
        case 2..<4: return "Spleen Time"            // 2-4 hrs: Peak mental clarity
        case 4..<6: return "Heart Time"             // 4-6 hrs: Social energy
        case 6..<8: return "Small Intestine Time"   // 6-8 hrs: Processing
        case 8..<10: return "Bladder Time"          // 8-10 hrs: Deep focus
        case 10..<12: return "Kidney Time"          // 10-12 hrs: Wind down
        case 12..<14: return "Pericardium Time"     // 12-14 hrs: Social time
        case 14..<16: return "Triple Burner Time"   // 14-16 hrs: Sleep prep
        case 16..<18: return "Gallbladder Time"     // 16-18 hrs: Sleep window
        case 18..<20: return "Liver Time"           // 18-20 hrs: Deep sleep
        case 20..<22: return "Lung Time"            // 20-22 hrs: Deep restoration
        case 22..<24: return "Stomach Time"         // 22-24 hrs: Pre-wake prep
        default: return "Transition Phase"
        }
    }

    static func getTCMEnergyLevel(for hour: Int, focusBlockManager: FocusBlockManager? = nil) -> String {
        // Get wake-time-adapted energy score
        let energyScore: Double
        if let manager = focusBlockManager {
            energyScore = manager.getTCMEnergyScore(for: hour)
        } else {
            // Calculate directly using wake time from UserPreferences
            energyScore = calculateTCMEnergyScore(for: hour)
        }
        // Convert score to level string
        return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
    }
    
    /// Date-aware version of getTCMEnergyLevel for tomorrow planning
    static func getTCMEnergyLevel(for hour: Int, focusBlockManager: FocusBlockManager, targetDate: Date) -> String {
        // Calculate energy score for the specific target date
        let energyScore = calculateTCMEnergyScore(for: hour, targetDate: targetDate)
        return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
    }

    // Direct calculation without FocusBlockManager (for components that don't have it)
    private static func calculateTCMEnergyScore(for hour: Int) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }
    
    /// Date-aware version for tomorrow planning - calculates energy based on target date's wake time
    private static func calculateTCMEnergyScore(for hour: Int, targetDate: Date) -> Double {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Calculate hours since waking for the target date
        // For tomorrow planning, we assume the same wake time pattern
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Energy pattern follows circadian rhythm relative to wake time
        switch hoursAfterWake {
        case 0..<1: return 1.5   // Sleep inertia (just woke up)
        case 1..<2: return 2.5   // Cortisol surge begins, warming up
        case 2..<4: return 4.5   // Peak alertness (cortisol peak + rising body temp)
        case 4..<6: return 4.0   // Still high (optimal for analytical work)
        case 6..<8: return 3.0   // Afternoon dip (adenosine accumulation)
        case 8..<10: return 4.0  // Second peak (optimal for creative work)
        case 10..<12: return 3.5 // Evening decline
        case 12..<14: return 2.5 // Pre-sleep wind down
        case 14..<16: return 1.5 // Sleep window (14-15 hours awake)
        default: return 1.5      // Deep sleep period
        }
    }

    static func convertEnergyLevelToScore(_ level: String) -> Double {
        switch level {
        case "Very Low": return 1.0
        case "Low": return 2.0
        case "Medium-Low": return 3.0
        case "Medium": return 4.0
        case "Medium-High": return 5.0
        case "High": return 6.0
        default: return 3.0
        }
    }

    static func getActivityEnergyDemand(for activity: ActivityType) -> Double {
        switch activity {
        case .deepWork: return 6.0
        case .creative: return 5.0
        case .physical: return 5.0
        case .learning: return 5.0
        case .administrative: return 3.0
        case .social: return 4.0
        case .recovery: return 1.0
        }
    }

    static func calculateActivityMatch(energyScore: Double, activityType: ActivityType) -> Double {
        let requirement = getActivityEnergyDemand(for: activityType)
        let difference = abs(energyScore - requirement)
        let maxDifference = 5.0  // Maximum possible difference (6.0 - 1.0)
        let compatibility = max(0.0, 1.0 - (difference / maxDifference))
        return compatibility * 100  // Convert to percentage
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

// MARK: - Date Formatter Helpers (DEPRECATED - Use DateFormatterCache instead)


