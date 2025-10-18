import SwiftUI

// MARK: - Performance Matrix Card
/// Shows optimal times for each activity type
/// Matrix: Activities (rows) × Time blocks (columns)
/// Color coding: Green = high performance, Red = poor
struct PerformanceMatrixCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    let timeRangeDays: Int

    @State private var matrixData: [ActivityPerformance] = []

    // Time blocks (4 blocks: Morning, Midday, Afternoon, Evening)
    private let timeBlocks = ["Morning", "Midday", "Afternoon", "Evening"]

    struct ActivityPerformance: Identifiable {
        let id = UUID()
        let activity: String
        var scores: [TimeBlock: PerformanceScore] = [:]

        struct PerformanceScore {
            var averageEnergy: Double
            var blockCount: Int
            var matchPercentage: Double // 0-100%

            var color: Color {
                if matchPercentage >= 80 {
                    return .emeraldGreen // Excellent
                } else if matchPercentage >= 60 {
                    return .orange // Good
                } else if matchPercentage >= 40 {
                    return .yellow // Fair
                } else {
                    return .red // Poor
                }
            }

            var label: String {
                if matchPercentage >= 80 {
                    return "🟢"
                } else if matchPercentage >= 60 {
                    return "🟡"
                } else if matchPercentage >= 40 {
                    return "🟠"
                } else {
                    return "🔴"
                }
            }
        }

        enum TimeBlock: Int, CaseIterable {
            case morning = 0    // 6-11 AM
            case midday = 1     // 11 AM - 2 PM
            case afternoon = 2  // 2-6 PM
            case evening = 3    // 6-10 PM

            var displayName: String {
                switch self {
                case .morning: return "Morning"
                case .midday: return "Midday"
                case .afternoon: return "Afternoon"
                case .evening: return "Evening"
                }
            }

            var hourRange: ClosedRange<Int> {
                switch self {
                case .morning: return 6...10
                case .midday: return 11...13
                case .afternoon: return 14...17
                case .evening: return 18...21
                }
            }
        }
    }

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Performance Matrix")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Text("Find your optimal times for each activity")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chart.bar.xaxis")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                
                // User Contribution Banner
                UserContributionBanner()

                if matrixData.isEmpty {
                    // Empty state with progress
                    let totalBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count
                    let minimumBlocksNeeded = 3

                    VStack(spacing: 12) {
                        Image(systemName: "chart.bar.doc.horizontal")
                            .font(.largeTitle)
                            .foregroundColor(.secondary.opacity(0.5))

                        if totalBlocks > 0 {
                            Text("Complete \(minimumBlocksNeeded - totalBlocks) more block\(minimumBlocksNeeded - totalBlocks == 1 ? "" : "s") per activity for performance insights")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)

                            Text("You've completed \(totalBlocks) block\(totalBlocks == 1 ? "" : "s") so far - keep going!")
                                .font(.caption)
                                .foregroundColor(.emeraldGreen)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Complete 3+ blocks per activity to unlock insights")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)

                            Text("Start your first focus block to begin tracking")
                                .font(.caption)
                                .foregroundColor(.blue)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    // Matrix grid
                    VStack(spacing: 12) {
                        // Column headers
                        HStack(spacing: 0) {
                            Text("")
                                .frame(width: 100, alignment: .leading)

                            ForEach(timeBlocks, id: \.self) { block in
                                Text(block)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                    .frame(maxWidth: .infinity)
                            }
                        }

                        Divider()

                        // Activity rows
                        ForEach(matrixData) { activity in
                            VStack(spacing: 8) {
                                HStack(spacing: 0) {
                                    // Activity name
                                    Text(activity.activity)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .frame(width: 100, alignment: .leading)
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.8)

                                    // Performance cells
                                    ForEach(ActivityPerformance.TimeBlock.allCases, id: \.rawValue) { timeBlock in
                                        if let score = activity.scores[timeBlock], score.blockCount >= 3 {
                                            VStack(spacing: 2) {
                                                Text(score.label)
                                                    .font(.title3)

                                                Text("\(Int(score.matchPercentage))%")
                                                    .font(.caption2)
                                                    .foregroundColor(.secondary)
                                            }
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(
                                                RoundedRectangle(cornerRadius: 6)
                                                    .fill(score.color.opacity(0.15))
                                            )
                                        } else {
                                            Text("—")
                                                .font(.caption)
                                                .foregroundColor(.secondary.opacity(0.5))
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 8)
                                        }
                                    }
                                }

                                if activity.id != matrixData.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }

                    // Legend
                    Divider()

                    HStack(spacing: 12) {
                        Text("Legend:")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack(spacing: 8) {
                            LegendItem(emoji: "🟢", text: "Excellent (80%+)")
                            LegendItem(emoji: "🟡", text: "Good (60-79%)")
                            LegendItem(emoji: "🟠", text: "Fair (40-59%)")
                            LegendItem(emoji: "🔴", text: "Poor (<40%)")
                        }
                        .font(.caption2)
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            generateMatrixData()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) { _, _ in
            generateMatrixData()
        }
    }

    // MARK: - Helper Methods

    private func generateMatrixData() {
        let calendar = Calendar.current
        let endDate = Date()
        guard let startDate = calendar.date(byAdding: .day, value: -timeRangeDays, to: endDate) else { return }

        // Get completed blocks with energy ratings in time range
        let blocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= startDate &&
            block.startTime <= endDate &&
            block.status == .completed &&
            block.reportedEnergyLevel != nil
        }

        guard !blocks.isEmpty else {
            matrixData = []
            return
        }

        // Group blocks by activity type
        let activityTypes = Array(Set(blocks.map { $0.type }))
        var performances: [ActivityPerformance] = []

        for activityType in activityTypes {
            var performance = ActivityPerformance(activity: activityType.rawValue)

            // Calculate scores for each time block
            for timeBlock in ActivityPerformance.TimeBlock.allCases {
                let blocksInTimeBlock = blocks.filter { block in
                    let hour = calendar.component(.hour, from: block.startTime)
                    return timeBlock.hourRange.contains(hour) && block.type == activityType
                }

                guard blocksInTimeBlock.count >= 3 else { continue } // Need minimum data

                // Calculate average energy
                let totalEnergy = blocksInTimeBlock.reduce(0.0) { sum, block in
                    sum + Double(block.reportedEnergyLevel ?? 0)
                }
                let avgEnergy = totalEnergy / Double(blocksInTimeBlock.count)

                // Calculate match percentage based on activity type vs energy level
                let matchPercentage = calculateMatchPercentage(
                    activityType: activityType,
                    averageEnergy: avgEnergy
                )

                performance.scores[timeBlock] = ActivityPerformance.PerformanceScore(
                    averageEnergy: avgEnergy,
                    blockCount: blocksInTimeBlock.count,
                    matchPercentage: matchPercentage
                )
            }

            // Only include activities with at least one time block with data
            if !performance.scores.isEmpty {
                performances.append(performance)
            }
        }

        matrixData = performances.sorted { $0.activity < $1.activity }
    }

    private func calculateMatchPercentage(activityType: FocusBlockManager.FocusBlockType, averageEnergy: Double) -> Double {
        // Define ideal energy ranges for each activity type
        let idealEnergy: ClosedRange<Double>

        switch activityType {
        case .deepWork, .creative, .learning:
            idealEnergy = 4.0...6.0 // High energy needed
        case .meeting:
            idealEnergy = 3.5...5.5 // Medium-high energy
        case .admin:
            idealEnergy = 2.0...4.0 // Lower energy acceptable
        case .recovery:
            idealEnergy = 1.0...6.0 // Any energy level
        // case .meal: // Meal removed from focus blocks
        case .exercise:
            idealEnergy = 4.0...6.0 // High energy needed
        }

        // Calculate how well average energy matches ideal range
        if idealEnergy.contains(averageEnergy) {
            // Within ideal range - calculate position (closer to middle = better)
            let midpoint = (idealEnergy.lowerBound + idealEnergy.upperBound) / 2
            let distance = abs(averageEnergy - midpoint)
            let maxDistance = (idealEnergy.upperBound - idealEnergy.lowerBound) / 2

            let matchScore = 1.0 - (distance / maxDistance)
            return 80 + (matchScore * 20) // 80-100%
        } else if averageEnergy < idealEnergy.lowerBound {
            // Below ideal - calculate distance
            let distance = idealEnergy.lowerBound - averageEnergy
            let penalty = min(distance * 15, 60) // Max 60% penalty
            return max(80 - penalty, 0)
        } else {
            // Above ideal - less penalty for high energy
            let distance = averageEnergy - idealEnergy.upperBound
            let penalty = min(distance * 10, 40) // Max 40% penalty
            return max(80 - penalty, 40)
        }
    }
}

// MARK: - Legend Item
struct LegendItem: View {
    let emoji: String
    let text: String

    var body: some View {
        HStack(spacing: 2) {
            Text(emoji)
            Text(text)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - User Contribution Banner
struct UserContributionBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        let contributionData = calculateUserContribution()
        
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.badge.checkmark")
                .font(.title3)
                .foregroundColor(.green)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Your Data Impact")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text("\(contributionData.feedbackCount) feedback submissions improved \(contributionData.accuracyBoost)% accuracy")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("+\(contributionData.accuracyBoost)%")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.green)
                
                Text("Accuracy")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.green.opacity(0.1))
        .cornerRadius(12)
    }
    
    private func calculateUserContribution() -> ContributionData {
        let completedBlocks = focusBlockManager.focusBlocks.filter { 
            $0.status == .completed && $0.reportedEnergyLevel != nil 
        }
        
        let feedbackCount = completedBlocks.count
        let accuracyBoost = min(25, feedbackCount * 2) // Max 25% boost
        
        return ContributionData(
            feedbackCount: feedbackCount,
            accuracyBoost: accuracyBoost
        )
    }
}

struct ContributionData {
    let feedbackCount: Int
    let accuracyBoost: Int
}

// MARK: - Preview
struct PerformanceMatrixCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            PerformanceMatrixCard(timeRangeDays: 7)
                .environmentObject(FocusBlockManager())
        }
        .background(Color(.systemGroupedBackground))
    }
}
