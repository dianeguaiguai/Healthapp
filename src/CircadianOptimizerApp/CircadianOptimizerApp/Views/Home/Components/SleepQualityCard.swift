import Foundation
import SwiftUI

struct SleepQualityCard: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @State private var showingSleepDetails = false

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "bed.double.fill")
                        .font(.title3)
                        .foregroundColor(.primaryRed)

                    Text("Sleep Quality")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Spacer()

                    // Quality badge
                    if healthKitManager.sleepQuality != "No data" {
                        Text(healthKitManager.sleepQuality)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(qualityColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(qualityColor.opacity(0.15))
                            .cornerRadius(8)
                    }
                }

                if healthKitManager.sleepQuality == "No data" {
                    // No data state
                    VStack(spacing: 12) {
                        Image(systemName: "moon.zzz")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)

                        Text("No Sleep Data")
                            .font(.subheadline)
                            .foregroundColor(.secondary)

                        Text("Enable HealthKit to track sleep automatically")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)

                        // Action button
                        if healthKitManager.authorizationStatus == .notDetermined {
                            Button(action: {
                                ConcurrencyTask {
                                    await PermissionManagerV2.shared.requestHealthKitPermission()
                                }
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                Text("Enable HealthKit")
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.primaryRed)
                                    .cornerRadius(8)
                            }
                        } else if healthKitManager.authorizationStatus == .sharingAuthorized {
                            HStack(spacing: 4) {
                                Image(systemName: "applewatch")
                                    .font(.caption)
                                Text("Wear Apple Watch while sleeping")
                                    .font(.caption)
                            }
                            .foregroundColor(.secondary)
                        } else if healthKitManager.authorizationStatus == .sharingDenied {
                            VStack(spacing: 6) {
                                HStack(spacing: 4) {
                                    Image(systemName: "exclamationmark.triangle")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text("Enable in Settings")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Button(action: {
                                    PermissionManagerV2.shared.openSettings()
                                    HapticManager.shared.impact(style: .light)
                                }) {
                                    Text("Open Settings")
                                        .font(.caption2)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primaryRed)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 4)
                                        .background(Color.primaryRed.opacity(0.1))
                                        .cornerRadius(6)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    // Sleep metrics
                    HStack(spacing: 20) {
                        // Hours slept
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "moon.stars.fill")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text("Last Night")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Text(formatSleepHours(todaySleepDuration))
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text("of \(formatSleepHours(AppConstants.Sleep.targetHours)) target")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        // Sleep debt indicator
                        if todaySleepDebt > 0 {
                            VStack(alignment: .trailing, spacing: 6) {
                                HStack(spacing: 4) {
                                    Text("Deficit")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                }

                                Text(formatSleepDebt(todaySleepDebt))
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.orange)

                                Text("below target")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        } else {
                            VStack(alignment: .trailing, spacing: 6) {
                                HStack(spacing: 4) {
                                    Text("Status")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                }

                                Text("On Track")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                    .foregroundColor(.green)

                                Text("met target")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    // Sleep trend vs 7-day average
                    if healthKitManager.weekAverageSleep > 0 {
                        Divider()

                        HStack {
                            Image(systemName: trendIcon)
                                .font(.caption)
                                .foregroundColor(trendColor)

                            Text(trendText)
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Text("7-day avg: \(formatSleepHours(healthKitManager.weekAverageSleep))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    // Wake time override indicator
                    if healthKitManager.hasTodaysWakeTime {
                        Divider()

                        HStack {
                            Image(systemName: "sun.max.fill")
                                .font(.caption)
                                .foregroundColor(.orange)

                            Text("Woke up at \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!))")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Spacer()

                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption)
                                .foregroundColor(.green)

                            Text("Auto-detected")
                                .font(.caption2)
                                .foregroundColor(.green)
                        }
                    }

                    // View details button
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showingSleepDetails = true
                    }) {
                        HStack {
                            Image(systemName: "info.circle")
                                .font(.caption)
                            Text("View Sleep Details")
                                .font(.caption)
                                .fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                        }
                        .foregroundColor(.primaryRed)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                        .background(Color.primaryRed.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingSleepDetails) {
            SleepDetailsSheet(healthKitManager: healthKitManager)
        }
    }

    // MARK: - Helper Functions

    /// Today's sleep duration — reads dailySleepData (same direct source as Logbook)
    /// with lastNightSleep as fallback so we never regress.
    private var todaySleepDuration: TimeInterval {
        if let record = healthKitManager.dailySleepData.first(where: { Calendar.current.isDateInToday($0.date) }) {
            return record.duration
        }
        return healthKitManager.lastNightSleep
    }

    /// Sleep debt derived from todaySleepDuration so it stays consistent with duration display.
    private var todaySleepDebt: TimeInterval {
        let duration = todaySleepDuration
        guard duration > 0 else { return healthKitManager.sleepDebt }
        return max(0, AppConstants.Sleep.targetHours - duration)
    }

    private var qualityColor: Color {
        switch healthKitManager.sleepQuality {
        case "Excellent": return .green
        case "Good": return Color.emeraldGreen
        case "Fair": return .orange
        case "Poor", "Very Poor": return .red
        default: return .gray
        }
    }

    private var trendIcon: String {
        switch healthKitManager.sleepTrend {
        case .better: return "arrow.up.circle.fill"
        case .worse: return "arrow.down.circle.fill"
        case .neutral: return "minus.circle.fill"
        }
    }

    private var trendColor: Color {
        switch healthKitManager.sleepTrend {
        case .better: return .green
        case .worse: return .red
        case .neutral: return .gray
        }
    }

    private var trendText: String {
        switch healthKitManager.sleepTrend {
        case .better: return "Better than average"
        case .worse: return "Worse than average"
        case .neutral: return "About average"
        }
    }

    private func formatSleepHours(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds / AppConstants.Duration.oneHour)
        let minutes = Int((seconds.truncatingRemainder(dividingBy: AppConstants.Duration.oneHour)) / 60)
        return "\(hours)h \(minutes)m"
    }

    private func formatSleepDebt(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds / AppConstants.Duration.oneHour)
        let minutes = Int((seconds.truncatingRemainder(dividingBy: AppConstants.Duration.oneHour)) / 60)

        if hours > 0 {
            return "-\(hours)h \(minutes)m"
        } else {
            return "-\(minutes)m"
        }
    }
}

// MARK: - Sleep Details Sheet

struct SleepDetailsSheet: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Sleep summary
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Last Night's Sleep")
                            .font(.headline)

                        HStack(spacing: 20) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Bedtime")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                if let bedtime = healthKitManager.lastNightBedtime {
                                    Text(DateFormatterCache.shortTime.string(from: bedtime))
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 8) {
                                Text("Wake Time")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                if let wakeTime = healthKitManager.todayWakeTime {
                                    Text(DateFormatterCache.shortTime.string(from: wakeTime))
                                        .font(.title3)
                                        .fontWeight(.semibold)
                                }
                            }
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(12)
                    }

                    // Sleep metrics breakdown
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Sleep Metrics")
                            .font(.headline)

                        MetricRow(
                            icon: "moon.fill",
                            label: "Total Sleep",
                            value: formatDuration(healthKitManager.lastNightSleep),
                            color: .blue
                        )

                        if healthKitManager.lastNightActualSleep > 0 {
                            MetricRow(
                                icon: "zzz",
                                label: "Actual Sleep",
                                value: formatDuration(healthKitManager.lastNightActualSleep),
                                color: .purple
                            )
                        }

                        MetricRow(
                            icon: "target",
                            label: "Target Sleep",
                            value: formatDuration(AppConstants.Sleep.targetHours),
                            color: .green
                        )

                        if healthKitManager.sleepDebt > 0 {
                            MetricRow(
                                icon: "exclamationmark.triangle.fill",
                                label: "Sleep Debt",
                                value: formatDuration(healthKitManager.sleepDebt),
                                color: .orange
                            )
                        }
                    }

                    // Energy impact
                    if healthKitManager.sleepDebt > 0 {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Energy Impact")
                                .font(.headline)

                            HStack(spacing: 12) {
                                Image(systemName: "bolt.fill")
                                    .foregroundColor(.orange)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Sleep debt is reducing your energy predictions")
                                        .font(.subheadline)
                                        .foregroundColor(.primary)

                                    Text("Energy penalty: ~\(Int(healthKitManager.sleepDebtHours * 12.5))% across all hours today")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding()
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(12)
                        }
                    }

                    // Recommendations
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recommendations")
                            .font(.headline)

                        if healthKitManager.sleepDebt > 1800 { // >30 min debt
                            RecommendationRow(
                                icon: "bed.double.fill",
                                text: "Aim for an earlier bedtime tonight to recover from sleep debt",
                                color: .blue
                            )
                        }

                        if healthKitManager.sleepTrend == .worse {
                            RecommendationRow(
                                icon: "alarm.fill",
                                text: "Your sleep is trending down - maintain consistent sleep schedule",
                                color: .orange
                            )
                        }

                        RecommendationRow(
                            icon: "moon.stars.fill",
                            text: "Target \(Int(AppConstants.Sleep.targetHours / AppConstants.Duration.oneHour)) hours of sleep for optimal energy levels",
                            color: .purple
                        )
                    }
                }
                .padding()
            }
            .navigationTitle("Sleep Analysis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(seconds)
    }
}

// MARK: - Helper Views

struct MetricRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 24)

            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(8)
    }
}

struct RecommendationRow: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 20)

            Text(text)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}
