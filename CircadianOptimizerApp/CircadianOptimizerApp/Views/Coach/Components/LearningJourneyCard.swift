import SwiftUI

// MARK: - Learning Journey Card
/// Shows user's learning progress and connects it to Coach recommendations
/// Bridges the gap between Profile learning stage and Coach insights
struct LearningJourneyCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyProfileManager
    
    var body: some View {
        let journeyData = calculateLearningJourney()
        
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
    }
    
    // MARK: - Helper Functions
    
    private func calculateLearningJourney() -> LearningJourneyData {
        let completedBlocks = focusBlockManager.focusBlocks.filter { 
            $0.status == .completed && $0.reportedEnergyLevel != nil 
        }
        
        let totalFeedback = completedBlocks.count
        let activeHours = Set(completedBlocks.map { 
            Calendar.current.component(.hour, from: $0.startTime) 
        }).count
        
        // Determine current stage based on data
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
        
        // Calculate progress within current stage
        let progressPercentage = calculateStageProgress(
            stage: currentStage,
            totalFeedback: totalFeedback,
            activeHours: activeHours
        )
        
        // Determine next milestone
        let nextMilestone = getNextMilestone(currentStage: currentStage, totalFeedback: totalFeedback)
        
        // Calculate recommendation impacts
        let recommendationImpacts = calculateRecommendationImpacts(
            stage: currentStage,
            totalFeedback: totalFeedback,
            activeHours: activeHours
        )
        
        return LearningJourneyData(
            currentStage: currentStage,
            progressPercentage: progressPercentage,
            nextMilestone: nextMilestone,
            recommendationImpacts: recommendationImpacts
        )
    }
    
    private func calculateStageProgress(stage: LearningJourneyStage, totalFeedback: Int, activeHours: Int) -> Int {
        switch stage {
        case .newcomer:
            return min(100, (totalFeedback * 20)) // 5 feedback = 100%
        case .beginner:
            let baseProgress = 20 + ((totalFeedback - 3) * 4) // 3-10 feedback range
            return min(100, baseProgress)
        case .intermediate:
            let baseProgress = 40 + ((totalFeedback - 10) * 2) // 10-20 feedback range
            return min(100, baseProgress)
        case .advanced:
            let baseProgress = 60.0 + (Double(totalFeedback - 20) * 1.5) // 20-50 feedback range
            return min(100, Int(baseProgress))
        case .expert:
            let baseProgress = 80.0 + (Double(totalFeedback - 50) * 0.5) // 50+ feedback
            return min(100, Int(baseProgress))
        }
    }
    
    private func getNextMilestone(currentStage: LearningJourneyStage, totalFeedback: Int) -> Milestone {
        switch currentStage {
        case .newcomer:
            return Milestone(
                title: "Complete 3 Focus Blocks",
                description: "Submit feedback for 3 completed focus blocks to unlock personalized recommendations"
            )
        case .beginner:
            return Milestone(
                title: "Track 5 Different Hours",
                description: "Complete focus blocks across 5 different hours to improve time-based predictions"
            )
        case .intermediate:
            return Milestone(
                title: "Reach 20 Feedback Submissions",
                description: "Submit 20 feedback entries to unlock advanced performance insights"
            )
        case .advanced:
            return Milestone(
                title: "Master 12 Hour Periods",
                description: "Complete focus blocks across 12 different hours to become an expert"
            )
        case .expert:
            return Milestone(
                title: "Maintain Excellence",
                description: "Continue providing feedback to refine recommendations for other users"
            )
        }
    }
    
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
    let nextMilestone: Milestone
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

struct Milestone {
    let title: String
    let description: String
}

struct RecommendationImpact {
    let title: String
    let value: String
    let icon: String
    let color: Color
}
