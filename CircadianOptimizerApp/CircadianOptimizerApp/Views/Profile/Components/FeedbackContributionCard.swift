import SwiftUI

/// Feedback contribution statistics card
///
/// Shows user's contribution through energy feedback submissions,
/// including total submissions, accuracy improvements, and most accurate hours.
struct FeedbackContributionCard: View {
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyProfileManager
    @State private var showingResetAlert = false

    var body: some View {
        let statistics = calculateFeedbackStatistics()

        if statistics.totalSubmissions > 0 {
            CardView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    HStack {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .foregroundColor(Color.emeraldGreen)
                            .font(.title2)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Your Contribution")
                                .font(.headline)
                                .fontWeight(.semibold)

                            Text("Impact of your feedback on predictions")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()
                    }

                    Divider()

                    // Statistics grid
                    VStack(spacing: 12) {
                        // Row 1: Total submissions and active hours
                        HStack(spacing: 16) {
                            StatisticBox(
                                icon: "checkmark.circle.fill",
                                iconColor: .emeraldGreen,
                                value: "\(statistics.totalSubmissions)",
                                label: "Feedback Submissions"
                            )

                            StatisticBox(
                                icon: "clock.fill",
                                iconColor: .blue,
                                value: "\(statistics.activeHours)",
                                label: "Hours Tracked"
                            )
                        }

                        // Row 2: Accuracy and confidence
                        HStack(spacing: 16) {
                            StatisticBox(
                                icon: "target",
                                iconColor: .primaryRed,
                                value: "\(statistics.accuracyImprovement)%",
                                label: "Prediction Accuracy"
                            )

                            StatisticBox(
                                icon: "brain.head.profile",
                                iconColor: .purple,
                                value: "\(statistics.confidenceLevel)%",
                                label: "Model Confidence"
                            )
                        }
                    }

                    Divider()

                    // Most accurate hours
                    if !statistics.mostAccurateHours.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "star.fill")
                                    .foregroundColor(.yellow)
                                    .font(.caption)

                                Text("Most Accurate Hours")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                            }

                            HStack(spacing: 8) {
                                ForEach(statistics.mostAccurateHours.prefix(5), id: \.self) { hour in
                                    HourBadge(hour: hour)
                                }
                            }
                        }
                    }

                    // Insights
                    if let insight = statistics.insight {
                        HStack(spacing: 8) {
                            Image(systemName: insight.icon)
                                .foregroundColor(insight.color)
                                .font(.caption)

                            Text(insight.message)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(8)
                        .background(insight.color.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
                .padding(16)
            }
            .onLongPressGesture(minimumDuration: 2.0) {
                HapticManager.shared.impact(style: .heavy)
                showingResetAlert = true
            }
            .alert("Reset Energy Profiles", isPresented: $showingResetAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Reset All Data", role: .destructive) {
                    // Clear data from both managers
                    energyProfileManager.resetAllProfiles()
                    focusBlockManager.resetEnergyData()
                    HapticManager.shared.notification(type: .success)
                }
            } message: {
                Text("This will permanently delete all your energy feedback data and reset predictions to defaults. This action cannot be undone.\n\n⚠️ For testing/simulator use only.")
            }
        }
    }

    private func calculateFeedbackStatistics() -> FeedbackStatistics {
        // Count ALL feedback (focus blocks + quick check-ins) from feedbackHistory
        var totalSubmissions = 0
        for (_, profile) in focusBlockManager.energyProfiles {
            totalSubmissions += profile.feedbackHistory.count
        }

        // Calculate active hours (hours with at least one sample)
        let activeHours = focusBlockManager.energyProfiles.filter { $0.value.samples > 0 }.count

        // Calculate average accuracy improvement
        // Accuracy = how close predictions are to user feedback
        var totalAccuracy = 0.0
        var profileCount = 0

        for (hour, profile) in focusBlockManager.energyProfiles where profile.samples > 0 {
            let tcmScore = focusBlockManager.getTCMEnergyScore(for: hour)
            let userScore = profile.avgReportedScore

            // Calculate how well the model matches user feedback (inverted error)
            let error = abs(tcmScore - userScore) / 5.0 // Normalize to 0-1
            let accuracy = (1.0 - error) * 100.0
            totalAccuracy += accuracy
            profileCount += 1
        }

        let averageAccuracy = profileCount > 0 ? Int(totalAccuracy / Double(profileCount)) : 0

        // Calculate confidence level (based on sample size)
        let totalSamples = focusBlockManager.energyProfiles.values.reduce(0) { $0 + $1.samples }
        let avgSamplesPerHour = activeHours > 0 ? Double(totalSamples) / Double(activeHours) : 0
        let confidenceLevel = min(100, Int((avgSamplesPerHour / 10.0) * 100)) // 10 samples = 100% confidence

        // Find most accurate hours (hours with highest sample count and good alignment)
        let mostAccurateHours = focusBlockManager.energyProfiles
            .filter { $0.value.samples >= 2 } // At least 2 samples
            .sorted { $0.value.samples > $1.value.samples }
            .prefix(5)
            .map { $0.key }
            .sorted()

        // Generate insight
        let insight = generateInsight(
            totalSubmissions: totalSubmissions,
            activeHours: activeHours,
            accuracy: averageAccuracy,
            confidence: confidenceLevel
        )

        return FeedbackStatistics(
            totalSubmissions: totalSubmissions,
            activeHours: activeHours,
            accuracyImprovement: averageAccuracy,
            confidenceLevel: confidenceLevel,
            mostAccurateHours: Array(mostAccurateHours),
            insight: insight
        )
    }

    private func generateInsight(totalSubmissions: Int, activeHours: Int, accuracy: Int, confidence: Int) -> FeedbackInsight? {
        if totalSubmissions < 5 {
            return FeedbackInsight(
                icon: "lightbulb.fill",
                color: .blue,
                message: "Submit \(5 - totalSubmissions) more feedback to see personalized insights"
            )
        } else if accuracy >= 80 {
            return FeedbackInsight(
                icon: "checkmark.seal.fill",
                color: .emeraldGreen,
                message: "Excellent! Your feedback is highly consistent with predictions"
            )
        } else if accuracy >= 60 {
            return FeedbackInsight(
                icon: "chart.line.uptrend.xyaxis",
                color: .blue,
                message: "Good progress! Keep providing feedback to improve accuracy"
            )
        } else if confidence < 30 {
            return FeedbackInsight(
                icon: "arrow.up.circle.fill",
                color: .orange,
                message: "More feedback needed for reliable predictions"
            )
        } else {
            return FeedbackInsight(
                icon: "brain.head.profile",
                color: .purple,
                message: "Your energy patterns are unique - predictions are adapting"
            )
        }
    }
}

// MARK: - Supporting Views

struct StatisticBox: View {
    let icon: String
    let iconColor: Color
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.title3)
                    .fontWeight(.bold)

                Text(label)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(10)
    }
}

struct HourBadge: View {
    let hour: Int

    var body: some View {
        Text("\(hour):00")
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.primaryRed)
            .cornerRadius(6)
    }
}

// MARK: - Models

struct FeedbackStatistics {
    let totalSubmissions: Int
    let activeHours: Int
    let accuracyImprovement: Int
    let confidenceLevel: Int
    let mostAccurateHours: [Int]
    let insight: FeedbackInsight?
}

struct FeedbackInsight {
    let icon: String
    let color: Color
    let message: String
}
