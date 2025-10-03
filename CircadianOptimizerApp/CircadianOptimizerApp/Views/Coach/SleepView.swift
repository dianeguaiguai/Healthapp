import Foundation
import SwiftUI

struct SleepView: View {
    @ObservedObject var healthKitManager: HealthKitManager

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sleep Analysis")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Track your recovery and optimize your rest")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Last Night's Sleep
                VStack(alignment: .leading, spacing: 16) {
                    Text("Last Night")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Total Sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    if healthKitManager.lastNightSleep > 0 {
                                        Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                            .font(.title2)
                                            .fontWeight(.bold)
                                    } else {
                                        Text("No data")
                                            .font(.title2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.secondary)
                                    }
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text("Quality")
                                        .font(.caption)
                                        .foregroundColor(.secondary)

                                    Text(healthKitManager.sleepQuality)
                                        .font(.headline)
                                        .foregroundColor(sleepQualityColor)
                                }
                            }

                            if let bedtime = healthKitManager.bedtime,
                               let wakeTime = healthKitManager.wakeTime {
                                Divider()

                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Label("Bedtime", systemImage: "moon.fill")
                                            .font(.caption)
                                            .foregroundColor(.indigo)
                                        Text(bedtime, style: .time)
                                            .font(.title3)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 4) {
                                        Label("Wake Time", systemImage: "sunrise.fill")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                        Text(wakeTime, style: .time)
                                            .font(.title3)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Sleep Metrics
                VStack(alignment: .leading, spacing: 16) {
                    Text("Health Metrics")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    HStack(spacing: 12) {
                        SleepMetricCard(
                            title: "HRV",
                            value: healthKitManager.heartRateVariability > 0
                                ? String(format: "%.0f ms", healthKitManager.heartRateVariability)
                                : "No data",
                            subtitle: "Heart Rate Variability",
                            icon: "waveform.path.ecg",
                            color: .green
                        )

                        SleepMetricCard(
                            title: "RHR",
                            value: healthKitManager.restingHeartRate > 0
                                ? String(format: "%.0f bpm", healthKitManager.restingHeartRate)
                                : "No data",
                            subtitle: "Resting Heart Rate",
                            icon: "heart.fill",
                            color: .pink
                        )
                    }
                    .padding(.horizontal, 24)

                    if healthKitManager.sleepDebt > 0 {
                        CardView {
                            HStack(spacing: 12) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                    .font(.title2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sleep Debt")
                                        .font(.headline)
                                        .foregroundColor(.orange)

                                    Text("You need \(formatSleepDuration(healthKitManager.sleepDebt)) more sleep")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                }

                // Sleep Recommendations
                VStack(alignment: .leading, spacing: 16) {
                    Text("Recommendations")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    LazyVStack(spacing: 8) {
                        ForEach(getSleepRecommendations(), id: \.title) { recommendation in
                            SleepRecommendationCard(recommendation: recommendation)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Optimal Sleep Schedule
                VStack(alignment: .leading, spacing: 16) {
                    Text("Optimal Schedule")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            HStack {
                                Text("Based on your circadian rhythm")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Spacer()
                            }

                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Label("Recommended Bedtime", systemImage: "moon.stars.fill")
                                        .font(.caption)
                                        .foregroundColor(.indigo)
                                    Text("22:30")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Label("Wake Time", systemImage: "sun.max.fill")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text("06:30")
                                        .font(.title2)
                                        .fontWeight(.semibold)
                                }
                            }

                            Text("8 hours of sleep")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .onAppear {
            healthKitManager.loadDataIfAuthorized()
        }
    }

    private var sleepQualityColor: Color {
        switch healthKitManager.sleepQuality {
        case "Good": return .green
        case "Fair": return .orange
        case "Poor": return .red
        default: return .secondary
        }
    }

    private func formatSleepDuration(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = (Int(seconds) % 3600) / 60
        return "\(hours)h \(minutes)m"
    }

    private func getSleepRecommendations() -> [SleepRecommendation] {
        var recommendations: [SleepRecommendation] = []

        let currentHour = Calendar.current.component(.hour, from: Date())

        if currentHour >= 21 {
            recommendations.append(SleepRecommendation(
                title: "Dim the Lights",
                description: "Reduce blue light exposure to prepare for sleep",
                icon: "lightbulb.slash",
                color: .indigo
            ))
        }

        if currentHour >= 18 {
            recommendations.append(SleepRecommendation(
                title: "Avoid Caffeine",
                description: "Stop caffeine intake 6 hours before bedtime",
                icon: "cup.and.saucer.fill",
                color: .brown
            ))
        }

        recommendations.append(SleepRecommendation(
            title: "Cool Environment",
            description: "Keep bedroom temperature between 65-68°F",
            icon: "thermometer.low",
            color: .blue
        ))

        recommendations.append(SleepRecommendation(
            title: "Morning Light",
            description: "Get 10-15 minutes of sunlight within first hour",
            icon: "sun.max.fill",
            color: .orange
        ))

        return recommendations
    }
}
