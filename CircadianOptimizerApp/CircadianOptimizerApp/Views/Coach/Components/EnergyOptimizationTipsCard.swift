import SwiftUI

// MARK: - Energy Optimization Tips Card (Data-Driven)
struct EnergyOptimizationTipsCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var userPrefs = UserPreferencesManager.shared

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(Color.skyBlue)
                        .font(.title2)
                    Text("Optimization Opportunities")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()
                }

                let opportunities = generateOptimizations()

                if opportunities.isEmpty {
                    // Empty state
                    let totalBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count
                    let minimumForOptimization = 5

                    VStack(spacing: 12) {
                        Image(systemName: totalBlocks >= minimumForOptimization ? "checkmark.circle.fill" : "lightbulb")
                            .font(.largeTitle)
                            .foregroundColor(totalBlocks >= minimumForOptimization ? .emeraldGreen.opacity(0.5) : .secondary.opacity(0.5))

                        if totalBlocks >= minimumForOptimization {
                            Text("Your schedule is well optimized!")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)

                            Text("Keep scheduling focus blocks to maintain insights")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Complete \(minimumForOptimization - totalBlocks) more block\(minimumForOptimization - totalBlocks == 1 ? "" : "s") to unlock optimization tips")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)

                            Text("We'll analyze your schedule and suggest improvements")
                                .font(.caption)
                                .foregroundColor(.blue)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(opportunities) { opportunity in
                            OptimizationOpportunity(
                                icon: opportunity.icon,
                                title: opportunity.title,
                                description: opportunity.description,
                                action: opportunity.actionText
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Optimization Generation

    private func generateOptimizations() -> [Optimization] {
        var opportunities: [Optimization] = []
        let recentBlocks = getRecentBlocks(days: 7)

        // 1. Find underutilized peak hours
        if let peakOpportunity = findUnusedPeakHours(blocks: recentBlocks) {
            opportunities.append(peakOpportunity)
        }

        // 2. Find missing recovery blocks
        if let recoveryOpportunity = findMissingRecovery(blocks: recentBlocks) {
            opportunities.append(recoveryOpportunity)
        }

        // 3. Find schedule density issues
        if let densityOpportunity = findScheduleDensity(blocks: recentBlocks) {
            opportunities.append(densityOpportunity)
        }

        return Array(opportunities.prefix(3))
    }

    private func getRecentBlocks(days: Int) -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter {
            $0.startTime >= cutoffDate && $0.status == .completed
        }
    }

    private func findUnusedPeakHours(blocks: [FocusBlockManager.FocusBlock]) -> Optimization? {
        let peakHours = userPrefs.peakEnergyHours

        guard !peakHours.isEmpty else { return nil }

        // Get hours that have been used for focus blocks
        let usedHours = Set(blocks.map {
            Calendar.current.component(.hour, from: $0.startTime)
        })

        let unusedPeakHours = peakHours.filter { !usedHours.contains($0) }.sorted()

        if unusedPeakHours.count >= 2 {
            let hourList = unusedPeakHours.prefix(3).map { String(format: "%d:00", $0) }.joined(separator: ", ")
            return Optimization(
                icon: "clock.badge.exclamationmark",
                title: "Unused Peak Energy Hours",
                description: "You have \(unusedPeakHours.count) peak hours with no scheduled work. Consider adding focus blocks at \(hourList) for maximum productivity.",
                actionText: "Plan blocks"
            )
        }

        return nil
    }

    private func findMissingRecovery(blocks: [FocusBlockManager.FocusBlock]) -> Optimization? {
        let highIntensityTypes: [FocusBlockManager.FocusBlockType] = [.deepWork, .creative, .learning]
        let highIntensityCount = blocks.filter { highIntensityTypes.contains($0.type) }.count
        let recoveryCount = blocks.filter { $0.type == .recovery }.count

        // Recommend recovery if doing lots of high-intensity work without recovery
        if highIntensityCount >= 5 && recoveryCount == 0 {
            return Optimization(
                icon: "figure.mind.and.body",
                title: "Add Recovery Blocks",
                description: "You completed \(highIntensityCount) intense blocks with no recovery. Schedule 20-minute recovery blocks to prevent burnout and maintain performance.",
                actionText: "Add recovery"
            )
        } else if highIntensityCount >= 10 && recoveryCount < 2 {
            return Optimization(
                icon: "figure.mind.and.body",
                title: "Increase Recovery Time",
                description: "High workload detected (\(highIntensityCount) intense blocks). Add \(2 - recoveryCount) more recovery session\(recoveryCount == 1 ? "" : "s") to balance your schedule.",
                actionText: "Add recovery"
            )
        }

        return nil
    }

    private func findScheduleDensity(blocks: [FocusBlockManager.FocusBlock]) -> Optimization? {
        let calendar = Calendar.current
        var dayBlocks: [Date: [FocusBlockManager.FocusBlock]] = [:]

        // Group blocks by day
        for block in blocks {
            let day = calendar.startOfDay(for: block.startTime)
            dayBlocks[day, default: []].append(block)
        }

        // Find days with 4+ blocks (potential overload)
        let overloadedDays = dayBlocks.filter { $0.value.count >= 4 }

        if !overloadedDays.isEmpty {
            let maxBlocksInDay = dayBlocks.values.map { $0.count }.max() ?? 0
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "MMM d"

            let exampleDay = overloadedDays.keys.sorted().first.map { dateFormatter.string(from: $0) } ?? "recent days"

            return Optimization(
                icon: "exclamationmark.triangle",
                title: "High Schedule Density",
                description: "\(overloadedDays.count) day\(overloadedDays.count == 1 ? "" : "s") with 4+ blocks detected (e.g., \(exampleDay) with \(maxBlocksInDay) blocks). Consider spreading work across more days to reduce fatigue.",
                actionText: "Review schedule"
            )
        }

        return nil
    }
}

// MARK: - Optimization Model
struct Optimization: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let description: String
    let actionText: String
}

// MARK: - Optimization Opportunity View
struct OptimizationOpportunity: View {
    let icon: String
    let title: String
    let description: String
    let action: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(Color.skyBlue)
                .font(.title3)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(description)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button(action: {
                    // Action implementation - provides satisfying haptic feedback
                    // Future: Navigate to schedule or create block
                    HapticManager.shared.notification(type: .success)
                }) {
                    Text(action)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(Color.skyBlue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.skyBlue.opacity(0.1))
                        .cornerRadius(12)
                }
            }

            Spacer()
        }
        .padding(.vertical, 8)
    }
}

// MARK: - Activity Performance Chart
