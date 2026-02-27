import SwiftUI

// MARK: - AI Enhanced Suggestion Card
/// Enhanced version of SmartSuggestionCard with AI explanations
/// Maintains all existing functionality while adding conversational AI features

struct AIEnhancedSuggestionCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @StateObject private var suggestionService = SuggestionService()
    @StateObject private var aiService = EnergyAIService()
    @StateObject private var dataAdapter = EnergyDataAdapter()
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var isProcessingAction = false

    // AI-specific state
    @State private var showAIExplanation = false
    @State private var aiExplanation: String?
    @State private var isLoadingAI = false
    @State private var aiError: String?

    @Binding var selectedTab: Tab
    let onShowBlockCreator: (SmartFocusBlockCreatorConfig.CreationFlow?) -> Void
    let onShowRecoverySession: () -> Void
    let actionHandler: CoachActionHandler
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService

    // Performance optimization: Use periodic timer for updates
    let updateTimer = Timer.publish(every: 300, on: .main, in: .common).autoconnect() // 5 minute intervals

    var body: some View {
        if let suggestion = suggestionService.currentSuggestion {
            GlassContainer(depth: .deep, cornerRadius: 18, isInteractive: false, waterTheme: true) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header with AI indicator
                    HStack {
                        Image(systemName: suggestion.icon)
                            .foregroundColor(suggestion.color)
                            .font(.title2)

                        Text("Smart Suggestion")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Spacer()

                        // AI availability indicator
                        if userPrefs.hasAIEnhancedSubscription || userPrefs.hasAIProSubscription {
                            AIIndicator()
                        }
                    }

                    // Suggestion content
                    VStack(alignment: .leading, spacing: 8) {
                        Text(suggestion.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)

                        Text(suggestion.message)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // AI explanation section (expandable)
                    if showAIExplanation {
                        aiExplanationSection
                    } else if userPrefs.hasAIEnhancedSubscription || userPrefs.hasAIProSubscription {
                        askAIButton
                    }

                    // Action button - separate from the card content
                    Button(action: {
                        // Prevent multiple rapid taps
                        guard !isProcessingAction else {
                            #if DEBUG
                            print("🏠 AIEnhancedSuggestionCard: Button tap ignored - already processing")
                            #endif
                            return
                        }

                        #if DEBUG
                        print("🏠 AIEnhancedSuggestionCard: Button action triggered!")
                        #endif
                        isProcessingAction = true

                        // Immediate haptic feedback to confirm tap
                        HapticManager.shared.impact(style: .light)

                        // Handle the action
                        handleSuggestionAction(suggestion)

                        // Reset processing state after a short delay
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            isProcessingAction = false
                        }
                    }) {
                        HStack(spacing: 6) {
                            Text(suggestion.actionLabel)
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            Image(systemName: "arrow.right")
                                .font(.caption)
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    isProcessingAction ? suggestion.color.opacity(0.6) : suggestion.color,
                                    isProcessingAction ? suggestion.color.opacity(0.4) : suggestion.color.opacity(0.8)
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(12)
                        .opacity(isProcessingAction ? 0.8 : 1.0)
                        .animation(.easeInOut(duration: 0.2), value: isProcessingAction)
                    }
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .onReceive(updateTimer) { _ in
                // Performance optimization: Periodic updates only
                if !isProcessingAction {
                    suggestionService.updateSuggestion()
                }
            }
            .onAppear {
                // Reset processing state when view appears
                isProcessingAction = false

                // Set up dependencies for services
                suggestionService.setDependencies(
                    focusBlockManager: focusBlockManager,
                    energyProfileManager: energyProfileManager,
                    recoveryTrackingService: recoveryTrackingService
                )

                dataAdapter.setDependencies(
                    focusBlockManager: focusBlockManager,
                    energyProfileManager: energyProfileManager
                )

                // Initial suggestion load
                suggestionService.updateSuggestion()

                // Register suggestion if available
                if let suggestion = suggestionService.currentSuggestion {
                    SuggestionCoordinator.shared.registerSuggestion(id: suggestion.id)
                }
            }
            .onDisappear {
                if let suggestion = suggestionService.currentSuggestion {
                    SuggestionCoordinator.shared.unregisterSuggestion(id: suggestion.id)
                }
            }
        }
    }

    // MARK: - AI Components

    private var askAIButton: some View {
        Button(action: { loadAIExplanation() }) {
            HStack(spacing: 6) {
                if isLoadingAI {
                    ProgressView()
                        .scaleEffect(0.7)
                        .foregroundColor(.blue)
                } else {
                    Image(systemName: "brain.head.profile")
                        .font(.caption)
                }
                Text(isLoadingAI ? "Thinking..." : "Why this suggestion?")
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .foregroundColor(.blue)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.accentColor.opacity(0.1))
            .cornerRadius(12)
        }
        .disabled(isLoadingAI)
    }

    private var aiExplanationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(.blue)
                    .font(.caption)
                Text("AI Explanation")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
                Spacer()
                Button("Hide") {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        showAIExplanation = false
                        aiExplanation = nil
                        aiError = nil
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }

            if isLoadingAI {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Analyzing your energy patterns...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 8)
            } else if let error = aiError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(8)
            } else if let explanation = aiExplanation {
                Text(explanation)
                    .font(.caption)
                    .foregroundColor(.primary)
                    .padding(.leading, 4)
            }
        }
        .padding(.top, 8)
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .background(Color.accentColor.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - AI Logic

    private func loadAIExplanation() {
        guard let suggestion = suggestionService.currentSuggestion else { return }

        isLoadingAI = true
        aiError = nil

        // Convert Suggestion to SmartSuggestion for AI service
        let smartSuggestion = convertToSmartSuggestion(suggestion)

        Task {
            let explanation = await aiService.explainRecommendation(smartSuggestion)

            await MainActor.run {
                aiExplanation = explanation
                showAIExplanation = true
                isLoadingAI = false

                // Track AI usage for analytics
                AppLogger.info("[AI] Generated explanation for suggestion: \(suggestion.id)", category: .ai)
            }
        }
    }

    private func convertToSmartSuggestion(_ suggestion: Suggestion) -> SmartSuggestion {
        // Convert your existing Suggestion to SmartSuggestion format for AI service
        // This bridges the gap between your existing card and the AI service

        // Determine activity type from suggestion
        let activityType: FocusBlockType
        if let action = suggestion.action,
           case .createBlock(_, let suggestedActivity) = action,
           let activity = suggestedActivity {
            activityType = activity
        } else {
            // Infer from suggestion title/message
            activityType = inferActivityFromSuggestion(suggestion)
        }

        // Calculate energy scores using existing logic
        let startTime = Date() // Use current time since Suggestion doesn't have suggestedTime
        let actualEnergyScore = energyScoringEngine.getUserActivityEnergyScore(for: activityType, at: startTime)
        let generalEnergyScore = energyScoringEngine.getUserEnergyScore(at: startTime)

        return SmartSuggestion(
            activity: activityType,
            energyScore: 80.0, // Default energy score since Suggestion doesn't have priority
            actualEnergyScore: actualEnergyScore,
            generalEnergyScore: generalEnergyScore,
            timeScore: 80.0, // Default time score
            confidence: 85.0,
            startTime: startTime,
            duration: 3600, // Default 1 hour
            reason: suggestion.message,
            detailedReasons: [suggestion.message],
            action: .startNow,
            isQuickAction: true,
            isActiveBlock: false
        )
    }

    private func inferActivityFromSuggestion(_ suggestion: Suggestion) -> FocusBlockType {
        let message = suggestion.message.lowercased()
        let title = suggestion.title.lowercased()

        if message.contains("deep work") || title.contains("deep work") {
            return .deepWork
        } else if message.contains("creative") || title.contains("creative") {
            return .creative
        } else if message.contains("learning") || title.contains("learning") {
            return .learning
        } else if message.contains("meeting") || title.contains("meeting") {
            return .meeting
        } else if message.contains("admin") || title.contains("admin") {
            return .admin
        } else if message.contains("exercise") || title.contains("exercise") {
            return .exercise
        } else if message.contains("recovery") || title.contains("recovery") {
            return .recovery
        } else {
            return .admin // Default fallback
        }
    }

    // MARK: - Performance Monitoring

    private var performanceInfo: some View {
        #if DEBUG
        VStack(alignment: .leading, spacing: 2) {
            Text("Performance Monitor")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)

            HStack {
                Text("Computations: \(suggestionService.computationCount)")
                Spacer()
                Text("Avg: \(Int(suggestionService.averageComputationTime * 1000))ms")
            }
            .font(.caption2)
            .foregroundColor(.secondary)

            if suggestionService.isCircuitBreakerOpen {
                Text("⚠️ Circuit breaker active")
                    .font(.caption2)
                    .foregroundColor(.orange)
            }
        }
        .padding(.top, 4)
        #else
        EmptyView()
        #endif
    }

    // MARK: - Helper Methods


    private func handleSuggestionAction(_ suggestion: Suggestion) {
        #if DEBUG
        print("🔄 AIEnhancedSuggestionCard: Button tapped for suggestion: \(suggestion.id)")
        #endif

        if let recoveryTrigger = suggestion.recoveryTrigger {
            #if DEBUG
            print("🧘 AIEnhancedSuggestionCard: Recording recovery suggestion for trigger: \(recoveryTrigger.type.rawValue)")
            #endif
            recoveryTrackingService.recordRecoverySuggestion(recoveryTrigger)
        }

        guard let action = suggestion.action else {
            #if DEBUG
            print("❌ AIEnhancedSuggestionCard: No action found for suggestion: \(suggestion.id)")
            #endif
            HapticManager.shared.impact(style: .medium)
            return
        }

        #if DEBUG
        print("✅ AIEnhancedSuggestionCard: Executing action: \(action)")
        #endif

        if case .createBlock(let suggestedTime, let suggestedActivity) = action {
            #if DEBUG
            print("🏠 AIEnhancedSuggestionCard: Creating block with time: \(suggestedTime ?? Date()) and activity: \(suggestedActivity?.rawValue ?? "nil")")
            #endif
        }

        actionHandler.execute(action, selectedTab: $selectedTab, onShowBlockCreator: onShowBlockCreator, onShowRecoverySession: onShowRecoverySession)
    }
}

// MARK: - AI Indicator Component
struct AIIndicator: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "brain.head.profile")
                .foregroundColor(.blue)
                .font(.caption2)
            Text("AI")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(.blue)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.accentColor.opacity(0.1))
        .cornerRadius(8)
    }
}

// NOTE: Suggestion model is now defined in SuggestionService.swift to avoid duplication

// MARK: - Preview
struct AIEnhancedSuggestionCard_Previews: PreviewProvider {
    static var previews: some View {
        AIEnhancedSuggestionCard(
            selectedTab: .constant(.home),
            onShowBlockCreator: { _ in },
            onShowRecoverySession: { },
            actionHandler: CoachActionHandler(),
            recoveryTrackingService: RecoveryTrackingService()
        )
        .environmentObject(FocusBlockManager())
        .environmentObject(EnergyDataManager.shared)
        .background(Color(.systemGroupedBackground))
    }
}