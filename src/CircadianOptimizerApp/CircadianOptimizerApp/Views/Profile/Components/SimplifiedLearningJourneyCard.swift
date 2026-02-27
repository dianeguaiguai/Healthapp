import SwiftUI

// MARK: - Simplified Learning Journey Card
/// Compact version for Profile tab showing learning progress at a glance
struct SimplifiedLearningJourneyCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @State private var showingDetailModal = false
    @State private var lastUpdateTime = Date()

    // Cache expensive journey data calculations
    @State private var cachedJourneyData: SimplifiedLearningJourneyData?
    @State private var updateWorkItem: DispatchWorkItem?

    var body: some View {
        let journeyData = cachedJourneyData ?? SimplifiedLearningJourneyData(
            currentStage: .newcomer,
            progressPercentage: 0,
            nextMilestone: (title: "Loading...", description: "Calculating progress..."),
            totalFeedback: 0,
            activeHours: 0
        )

        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.purple)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Learning Journey")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Track your progress")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // View Details button
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showingDetailModal = true
                    }) {
                        Image(systemName: "chevron.right")
                            .foregroundColor(.secondary)
                            .font(.caption)
                    }
                }

                // Current Stage with Progress
                HStack(spacing: 16) {
                    // Circular progress indicator
                    CircularProgressView(
                        progress: Double(journeyData.progressPercentage) / 100.0,
                        text: "\(journeyData.progressPercentage)%",
                        size: 50,
                        color: journeyData.currentStage.color
                    )
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(journeyData.currentStage.name)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(journeyData.currentStage.color)
                        
                        Text(getRemainingBlocksText(journeyData))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }

                // Next Milestone (Compact)
                HStack(spacing: 8) {
                    Image(systemName: "target")
                        .foregroundColor(.orange)
                        .font(.caption)

                    Text(journeyData.nextMilestone.title)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)

                    Spacer()
                }

                // Key Metric
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.emeraldGreen)
                        .font(.caption)

                    Text("\(journeyData.totalFeedback) feedback submissions")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingDetailModal) {
            LearningJourneyDetailModal()
                .environmentObject(focusBlockManager)
        }
        .onAppear {
            // Initialize cache on first appearance
            if cachedJourneyData == nil {
                refreshJourneyData()
            }
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            // Debounced refresh when focus blocks change
            debouncedRefreshJourneyData()
        }
        // Legacy notification removed - using @Published instead to avoid duplicate events
    }

    // MARK: - Helper Functions
    
    private func getRemainingBlocksText(_ journeyData: SimplifiedLearningJourneyData) -> String {
        // Calculate remaining blocks based on current stage
        let currentBlocks = journeyData.totalFeedback
        let nextStageRequirement: Int
        
        switch journeyData.currentStage {
        case .newcomer:
            nextStageRequirement = 3
        case .beginner:
            nextStageRequirement = 10
        case .intermediate:
            nextStageRequirement = 20
        case .advanced:
            nextStageRequirement = 50
        case .expert:
            return "Expert level achieved!"
        }
        
        let remaining = max(0, nextStageRequirement - currentBlocks)
        return remaining > 0 ? "\(remaining) blocks to next stage" : "Next stage unlocked!"
    }

    private func calculateLearningJourney() -> SimplifiedLearningJourneyData {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }

            // Use quality assessment with error handling
            let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        
        // Determine current stage based on quality assessment
        let currentStage = QualityAssessmentEngine.determineLearningStage(assessment: qualityAssessment)

        // Calculate progress within current stage using quality metrics
        let progressPercentage = QualityAssessmentEngine.calculateStageProgress(
            stage: currentStage,
            assessment: qualityAssessment
        )

        // Determine next milestone based on quality requirements
        let nextMilestone = QualityAssessmentEngine.getNextMilestone(
            stage: currentStage,
            assessment: qualityAssessment
        )

        // Log cache statistics for monitoring
        let cacheStats = QualityAssessmentEngine.getCacheStatistics()
        AppLogger.debug("Learning Journey Cache Stats: \(cacheStats.description)", category: .goals)

        return SimplifiedLearningJourneyData(
            currentStage: currentStage,
            progressPercentage: progressPercentage,
            nextMilestone: nextMilestone,
            totalFeedback: qualityAssessment.qualityBlocks, // Use quality blocks instead of total
            activeHours: qualityAssessment.timeDistribution // Use time distribution instead of active hours
        )
    }

    private func refreshJourneyData() {
        cachedJourneyData = calculateLearningJourney()
        lastUpdateTime = Date()
    }

    private func debouncedRefreshJourneyData() {
        updateWorkItem?.cancel()

        let workItem = DispatchWorkItem { [self] in
            refreshJourneyData()
        }

        updateWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
    }
}

// MARK: - Simplified Models

struct SimplifiedLearningJourneyData {
    let currentStage: LearningJourneyStage
    let progressPercentage: Int
    let nextMilestone: (title: String, description: String)
    let totalFeedback: Int
    let activeHours: Int
}

// SimplifiedMilestone removed - now using UnifiedMilestone

// MARK: - Learning Journey Detail Modal
/// Full detailed view accessed from simplified card
struct LearningJourneyDetailModal: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Use the existing detailed LearningJourneyCard logic
                    let journeyData = calculateDetailedJourney()

                    // Current Stage Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Current Stage")
                            .font(.headline)

                        HStack {
                            Text(journeyData.currentStage.name)
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(journeyData.currentStage.color)

                            Spacer()

                            Text("\(journeyData.progressPercentage)%")
                                .font(.title3)
                                .fontWeight(.semibold)
                                .foregroundColor(journeyData.currentStage.color)
                        }

                        Text(journeyData.currentStage.description)
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        ProgressView(value: Double(journeyData.progressPercentage), total: 100)
                            .progressViewStyle(LinearProgressViewStyle(tint: journeyData.currentStage.color))
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Next Milestone Section
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "target")
                                .foregroundColor(.orange)
                            Text("Next Milestone")
                                .font(.headline)
                        }

                        Text(journeyData.nextMilestone.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Text(journeyData.nextMilestone.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Stats Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Progress")
                            .font(.headline)

                        HStack(spacing: 16) {
                            StatBox(
                                icon: "checkmark.circle.fill",
                                value: "\(journeyData.totalFeedback)",
                                label: "Feedback",
                                color: .emeraldGreen
                            )

                            StatBox(
                                icon: "clock.fill",
                                value: "\(journeyData.activeHours)",
                                label: "Hours Tracked",
                                color: .blue
                            )
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)

                    // Impact Section
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.yellow)
                            Text("Impact on Recommendations")
                                .font(.headline)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            ImpactRow(
                                icon: "target",
                                title: "Prediction Accuracy",
                                value: "+\(min(25, journeyData.totalFeedback * 2))%",
                                color: .green
                            )

                            ImpactRow(
                                icon: "brain.head.profile",
                                title: "Confidence Level",
                                value: "+\(min(30, journeyData.activeHours * 3))%",
                                color: .blue
                            )

                            ImpactRow(
                                icon: "person.crop.circle",
                                title: "Personalization",
                                value: journeyData.currentStage.personalizationLevel,
                                color: .purple
                            )
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                .padding()
            }
            .navigationTitle("Learning Journey")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func calculateDetailedJourney() -> DetailedLearningJourneyData {
        let completedBlocks = focusBlockManager.focusBlocks.filter {
            $0.status == .completed && $0.reportedEnergyLevel != nil
        }

        let totalFeedback = completedBlocks.count
        let activeHours = Set(completedBlocks.map {
            Calendar.current.component(.hour, from: $0.startTime)
        }).count

        let currentStage: LearningJourneyStage
        if totalFeedback >= 50 && activeHours >= 12 {
            currentStage = .expert
        } else if totalFeedback >= 20 && activeHours >= 8 {
            currentStage = .advanced
        } else if totalFeedback >= 10 && activeHours >= 5 {
            currentStage = .intermediate
        } else if totalFeedback >= 3 {
            currentStage = .beginner
        } else {
            currentStage = .newcomer
        }

        // Use QualityAssessmentEngine for consistent calculations
        let qualityAssessment = QualityAssessmentEngine.assessQuality(blocks: completedBlocks)
        let progressPercentage = QualityAssessmentEngine.calculateStageProgress(
            stage: currentStage,
            assessment: qualityAssessment
        )

        let nextMilestone = getDetailedMilestone(currentStage: currentStage)

        return DetailedLearningJourneyData(
            currentStage: currentStage,
            progressPercentage: progressPercentage,
            nextMilestone: nextMilestone,
            totalFeedback: totalFeedback,
            activeHours: activeHours
        )
    }

    // Old method removed - now using QualityAssessmentEngine for consistent calculations

    private func getDetailedMilestone(currentStage: LearningJourneyStage) -> DetailedMilestone {
        switch currentStage {
        case .newcomer:
            return DetailedMilestone(
                title: "Complete 3 Focus Blocks",
                description: "Submit feedback for 3 completed focus blocks to unlock personalized recommendations"
            )
        case .beginner:
            return DetailedMilestone(
                title: "Track 5 Different Hours",
                description: "Complete focus blocks across 5 different hours to improve time-based predictions"
            )
        case .intermediate:
            return DetailedMilestone(
                title: "Reach 20 Feedback Submissions",
                description: "Submit 20 feedback entries to unlock advanced performance insights"
            )
        case .advanced:
            return DetailedMilestone(
                title: "Master 12 Hour Periods",
                description: "Complete focus blocks across 12 different hours to become an expert"
            )
        case .expert:
            return DetailedMilestone(
                title: "Maintain Excellence",
                description: "Continue providing feedback to refine recommendations for yourself and other users"
            )
        }
    }
}

// MARK: - Detailed Models

struct DetailedLearningJourneyData {
    let currentStage: LearningJourneyStage
    let progressPercentage: Int
    let nextMilestone: DetailedMilestone
    let totalFeedback: Int
    let activeHours: Int
}

struct DetailedMilestone {
    let title: String
    let description: String
}

// MARK: - Helper Components

struct StatBox: View {
    let icon: String
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.title2)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)

            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(8)
    }
}

struct ImpactRow: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 20)

            Text(title)
                .font(.subheadline)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
    }
}
