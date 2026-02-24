import SwiftUI

// MARK: - Learning Journey Card
/// Shows user's learning progress and connects it to Coach recommendations
/// Bridges the gap between Profile learning stage and Coach insights
struct LearningJourneyCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @State private var lastUpdateTime = Date()
    @EnvironmentObject var energyProfileManager: EnergyDataManager

    // Cache expensive calculations to prevent spam
    @State private var cachedJourneyData: LearningJourneyData?
    @State private var lastFocusBlockCount = 0

    var body: some View {
        let journeyData = getCachedLearningJourney()
        
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.purple)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your Learning Journey")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text("How your progress shapes recommendations")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                
                // Current Stage
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Current Stage")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                        
                        Text(journeyData.currentStage.name)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(journeyData.currentStage.color)
                    }
                    
                    // Stage Progress
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(journeyData.currentStage.description)
                                .font(.caption)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Text("\(journeyData.progressPercentage)%")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(journeyData.currentStage.color)
                        }
                        
                        ProgressView(value: Double(journeyData.progressPercentage), total: 100)
                            .progressViewStyle(LinearProgressViewStyle(tint: journeyData.currentStage.color))
                            .scaleEffect(x: 1, y: 0.8, anchor: .center)
                    }
                }
                
                Divider()
                
                // Next Milestone
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "target")
                            .foregroundColor(.orange)
                            .font(.subheadline)
                        
                        Text("Next Milestone")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(journeyData.nextMilestone.title)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        Text(journeyData.nextMilestone.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }
                
                Divider()
                
                // Impact on Recommendations
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.yellow)
                            .font(.subheadline)
                        
                        Text("Impact on Recommendations")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                        
                        Spacer()
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(journeyData.recommendationImpacts, id: \.title) { impact in
                            HStack(spacing: 8) {
                                Image(systemName: impact.icon)
                                    .foregroundColor(impact.color)
                                    .font(.caption)
                                    .frame(width: 16)
                                
                                Text(impact.title)
                                    .font(.caption)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                Text(impact.value)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(impact.color)
                            }
                        }
                    }
                }
                
                // Connection to Performance Matrix
                HStack {
                    Image(systemName: "link")
                        .foregroundColor(.blue)
                        .font(.subheadline)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connected to Performance Matrix")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Text("Your learning stage influences activity recommendations below")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
            }
            .padding(20)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("FocusBlocksChanged"))) { _ in
            // Force refresh when focus blocks change
            lastUpdateTime = Date()
        }
    }
    
    // MARK: - Helper Functions
    
    private func calculateLearningJourney() -> LearningJourneyData {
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
        
        // Calculate recommendation impacts using quality metrics
        let recommendationImpacts = calculateRecommendationImpacts(
            stage: currentStage,
            totalFeedback: qualityAssessment.qualityBlocks,
            activeHours: qualityAssessment.timeDistribution
        )
        
        // Log cache statistics for monitoring
        let cacheStats = QualityAssessmentEngine.getCacheStatistics()
        AppLogger.debug("Learning Journey Cache Stats: \(cacheStats.description)", category: .goals)
        
        return LearningJourneyData(
            currentStage: currentStage,
            progressPercentage: progressPercentage,
            nextMilestone: nextMilestone,
            recommendationImpacts: recommendationImpacts
        )
    }

    /// Get cached learning journey data, only recalculating when focus blocks change
    private func getCachedLearningJourney() -> LearningJourneyData {
        let currentBlockCount = focusBlockManager.focusBlocks.count

        // Only recalculate if focus blocks changed or no cache exists
        if cachedJourneyData == nil || currentBlockCount != lastFocusBlockCount {
            cachedJourneyData = calculateLearningJourney()
            lastFocusBlockCount = currentBlockCount
            AppLogger.debug("🔄 [PERFORMANCE] Learning journey recalculated (blocks: \(currentBlockCount))", category: .goals)
        } else {
            AppLogger.debug("⚡ [PERFORMANCE] Using cached learning journey data", category: .goals)
        }

        return cachedJourneyData!
    }

    // Old method removed - now using QualityAssessmentEngine for consistent calculations

    // Old getNextMilestone method removed - now using QualityAssessmentEngine.getNextMilestone

    // Old method removed - now using QualityAssessmentEngine.getDetailedMilestone for consistent calculations

    private func calculateRecommendationImpacts(stage: LearningJourneyStage, totalFeedback: Int, activeHours: Int) -> [RecommendationImpact] {
        var impacts: [RecommendationImpact] = []
        
        // Accuracy impact
        let accuracyBoost = min(25, totalFeedback * 2)
        impacts.append(RecommendationImpact(
            title: "Prediction Accuracy",
            value: "+\(accuracyBoost)%",
            icon: "target",
            color: .green
        ))
        
        // Confidence impact
        let confidenceBoost = min(30, activeHours * 3)
        impacts.append(RecommendationImpact(
            title: "Recommendation Confidence",
            value: "+\(confidenceBoost)%",
            icon: "brain.head.profile",
            color: .blue
        ))
        
        // Personalization impact
        let personalizationLevel = stage.personalizationLevel
        impacts.append(RecommendationImpact(
            title: "Personalization Level",
            value: personalizationLevel,
            icon: "person.crop.circle",
            color: .purple
        ))
        
        return impacts
    }
}

// MARK: - Models

struct LearningJourneyData {
    let currentStage: LearningJourneyStage
    let progressPercentage: Int
    let nextMilestone: (title: String, description: String)
    let recommendationImpacts: [RecommendationImpact]
}

enum LearningJourneyStage: String, CaseIterable, Equatable {
    case newcomer = "Newcomer"
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case advanced = "Advanced"
    case expert = "Expert"
    
    var name: String { rawValue }
    
    var description: String {
        switch self {
        case .newcomer: return "Just getting started with focus tracking"
        case .beginner: return "Building your energy profile"
        case .intermediate: return "Developing personalized insights"
        case .advanced: return "Mastering your energy patterns"
        case .expert: return "Optimizing peak performance"
        }
    }
    
    var color: Color {
        switch self {
        case .newcomer: return .gray
        case .beginner: return .blue
        case .intermediate: return .orange
        case .advanced: return .purple
        case .expert: return .green
        }
    }
    
    var personalizationLevel: String {
        switch self {
        case .newcomer: return "Basic"
        case .beginner: return "Emerging"
        case .intermediate: return "Good"
        case .advanced: return "Strong"
        case .expert: return "Excellent"
        }
    }
}

// Milestone struct removed - now using UnifiedMilestone from Models/UnifiedMilestone.swift

struct RecommendationImpact {
    let title: String
    let value: String
    let icon: String
    let color: Color
}
