import SwiftUI

// MARK: - Performance Insights Card
/// Shows how user's feedback data directly impacts Performance Matrix recommendations
/// Bridges the gap between Profile statistics and Coach analytics
struct PerformanceInsightsCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyProfileManager
    
    var body: some View {
        let insights = calculatePerformanceInsights()
        
        if insights.hasData {
            CardView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundColor(.purple)
                            .font(.title2)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Performance Insights")
                                .font(.headline)
                                .fontWeight(.semibold)
                            
                            Text("How your feedback shapes recommendations")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                    
                    Divider()
                    
                    // Key Insights
                    VStack(spacing: 12) {
                        // Top Performance Activity
                        if let topActivity = insights.topPerformingActivity {
                            PerformanceInsightRow(
                                icon: "star.fill",
                                iconColor: .yellow,
                                title: "Your Best Activity",
                                value: topActivity.activity,
                                subtitle: "\(topActivity.matchPercentage)% match at \(topActivity.timeWindow)",
                                detail: "Based on \(topActivity.sampleCount) feedback submissions"
                            )
                        }
                        
                        // Improvement Opportunity
                        if let improvement = insights.improvementOpportunity {
                            PerformanceInsightRow(
                                icon: "arrow.up.circle.fill",
                                iconColor: .orange,
                                title: "Improvement Opportunity",
                                value: improvement.activity,
                                subtitle: "Currently \(improvement.currentMatch)% match",
                                detail: "Try scheduling during \(improvement.suggestedTime) for better results"
                            )
                        }
                        
                        // Data Quality
                        PerformanceInsightRow(
                            icon: "chart.bar.fill",
                            iconColor: .blue,
                            title: "Data Quality",
                            value: "\(insights.dataQualityScore)%",
                            subtitle: "Prediction confidence",
                            detail: "Based on \(insights.totalSamples) feedback samples across \(insights.activeHours) hours"
                        )
                    }
                    
                    Divider()
                    
                    // Connection to Performance Matrix
                    HStack {
                        Image(systemName: "link")
                            .foregroundColor(.primaryRed)
                            .font(.subheadline)
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Connected to Performance Matrix")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Text("Your feedback directly improves activity recommendations in the Coach tab")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(Color.primaryRed.opacity(0.1))
                    .cornerRadius(8)
                }
                .padding(20)
            }
        }
    }
    
    // MARK: - Helper Functions
    
    private func calculatePerformanceInsights() -> PerformanceInsights {
        let completedBlocks = focusBlockManager.focusBlocks.filter { 
            $0.status == .completed && $0.reportedEnergyLevel != nil 
        }
        
        guard !completedBlocks.isEmpty else {
            return PerformanceInsights(
                hasData: false,
                topPerformingActivity: nil,
                improvementOpportunity: nil,
                dataQualityScore: 0,
                totalSamples: 0,
                activeHours: 0
            )
        }
        
        // Calculate activity performance scores
        var activityScores: [String: ProfileActivityPerformanceData] = [:]
        
        for block in completedBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let timeBlock = getTimeBlock(for: hour)
            let activityName = block.type.rawValue
            
            if activityScores[activityName] == nil {
                activityScores[activityName] = ProfileActivityPerformanceData(
                    activity: activityName,
                    totalSamples: 0,
                    totalMatchScore: 0,
                    timeBlocks: [:]
                )
            }
            
            // Calculate match score (how well energy matched activity demand)
            let energyScore = Double(block.reportedEnergyLevel ?? 3)
            let activityDemand = getActivityDemand(for: block.type)
            let matchScore = max(0, 100 - (abs(energyScore - activityDemand) * 20)) // Convert to percentage
            
            activityScores[activityName]?.totalSamples += 1
            activityScores[activityName]?.totalMatchScore += matchScore
            
            if activityScores[activityName]?.timeBlocks[timeBlock] == nil {
                activityScores[activityName]?.timeBlocks[timeBlock] = ProfileTimeBlockData(samples: 0, totalScore: 0)
            }
            activityScores[activityName]?.timeBlocks[timeBlock]?.samples += 1
            activityScores[activityName]?.timeBlocks[timeBlock]?.totalScore += matchScore
        }
        
        // Find top performing activity
        let topActivity = activityScores.max { a, b in
            (a.value.totalMatchScore / Double(a.value.totalSamples)) < 
            (b.value.totalMatchScore / Double(b.value.totalSamples))
        }
        
        // Find improvement opportunity
        let improvementActivity = activityScores.min { a, b in
            (a.value.totalMatchScore / Double(a.value.totalSamples)) < 
            (b.value.totalMatchScore / Double(b.value.totalSamples))
        }
        
        // Calculate data quality
        let totalSamples = completedBlocks.count
        let activeHours = Set(completedBlocks.map { 
            Calendar.current.component(.hour, from: $0.startTime) 
        }).count
        let dataQualityScore = min(100, Int((Double(totalSamples) / 20.0) * 100)) // 20 samples = 100%
        
        return PerformanceInsights(
            hasData: true,
            topPerformingActivity: topActivity.map { activity in
                let avgScore = activity.value.totalMatchScore / Double(activity.value.totalSamples)
                let bestTimeBlock = activity.value.timeBlocks.max { a, b in
                    (a.value.totalScore / Double(a.value.samples)) < 
                    (b.value.totalScore / Double(b.value.samples))
                }
                
                return TopActivity(
                    activity: activity.key,
                    matchPercentage: Int(avgScore),
                    timeWindow: bestTimeBlock?.key.displayName ?? "Various",
                    sampleCount: activity.value.totalSamples
                )
            },
            improvementOpportunity: improvementActivity.map { activity in
                let avgScore = activity.value.totalMatchScore / Double(activity.value.totalSamples)
                let worstTimeBlock = activity.value.timeBlocks.min { a, b in
                    (a.value.totalScore / Double(a.value.samples)) < 
                    (b.value.totalScore / Double(b.value.samples))
                }
                
                return ImprovementOpportunity(
                    activity: activity.key,
                    currentMatch: Int(avgScore),
                    suggestedTime: getSuggestedTime(for: activity.key)
                )
            },
            dataQualityScore: dataQualityScore,
            totalSamples: totalSamples,
            activeHours: activeHours
        )
    }
    
    private func getTimeBlock(for hour: Int) -> ProfileTimeBlock {
        switch hour {
        case 6...10: return .morning
        case 11...13: return .midday
        case 14...17: return .afternoon
        case 18...21: return .evening
        default: return .morning
        }
    }
    
    private func getActivityDemand(for type: FocusBlockManager.FocusBlockType) -> Double {
        switch type {
        case .deepWork, .creative, .learning: return 4.5
        case .meeting: return 3.5
        case .admin: return 2.5
        case .recovery: return 2.0
        // case .meal: return 3.0 // Meal removed from focus blocks
        case .exercise: return 4.0
        }
    }
    
    private func getSuggestedTime(for activity: String) -> String {
        // Simple suggestion based on activity type
        switch activity {
        case "Deep Work", "Creative", "Learning": return "Morning (6-10 AM)"
        case "Meeting": return "Midday (11 AM-1 PM)"
        case "Admin": return "Afternoon (2-5 PM)"
        case "Recovery": return "Evening (6-9 PM)"
        case "Exercise": return "Morning (7-9 AM)"
        default: return "Morning"
        }
    }
}

// MARK: - Supporting Views

struct PerformanceInsightRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let value: String
    let subtitle: String
    let detail: String
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .font(.title3)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text(value)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                }
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.primary)
                
                Text(detail)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(8)
    }
}

// MARK: - Models

struct PerformanceInsights {
    let hasData: Bool
    let topPerformingActivity: TopActivity?
    let improvementOpportunity: ImprovementOpportunity?
    let dataQualityScore: Int
    let totalSamples: Int
    let activeHours: Int
}

struct TopActivity {
    let activity: String
    let matchPercentage: Int
    let timeWindow: String
    let sampleCount: Int
}

struct ImprovementOpportunity {
    let activity: String
    let currentMatch: Int
    let suggestedTime: String
}

struct ProfileActivityPerformanceData {
    let activity: String
    var totalSamples: Int
    var totalMatchScore: Double
    var timeBlocks: [ProfileTimeBlock: ProfileTimeBlockData]
}

struct ProfileTimeBlockData {
    var samples: Int
    var totalScore: Double
}

enum ProfileTimeBlock: String, CaseIterable {
    case morning = "Morning"
    case midday = "Midday"
    case afternoon = "Afternoon"
    case evening = "Evening"
    
    var displayName: String {
        return self.rawValue
    }
}
