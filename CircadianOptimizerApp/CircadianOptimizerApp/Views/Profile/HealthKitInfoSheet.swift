import Foundation
import SwiftUI

struct HealthKitInfoSheet: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.primaryRed)

                        Text("How HealthKit Works")
                            .font(.title).bold()

                        Text("Automatic sleep tracking for better energy predictions")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    // Current Status
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Current Status")
                            .font(.headline)

                        HStack {
                            Image(systemName: healthKitManager.hasTodaysWakeTime ?
                                "checkmark.circle.fill" : "clock.fill")
                                .foregroundColor(healthKitManager.hasTodaysWakeTime ?
                                    .green : .orange)

                            VStack(alignment: .leading, spacing: 4) {
                                if healthKitManager.hasTodaysWakeTime {
                                    Text("Active - Using HealthKit Data")
                                        .font(.subheadline).bold()
                                    Text("Wake time: \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                } else {
                                    Text("Using Manual Settings")
                                        .font(.subheadline).bold()
                                    Text("No HealthKit data available today")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }

                    // How it Works
                    VStack(alignment: .leading, spacing: 12) {
                        Text("How It Works")
                            .font(.headline)

                        InfoPoint(
                            icon: "moon.zzz.fill",
                            title: "Auto Sleep Tracking",
                            description: "Tracks sleep duration automatically via Apple Watch"
                        )

                        InfoPoint(
                            icon: "sunrise.fill",
                            title: "Wake Time Detection",
                            description: "Detects actual wake time and overrides manual setting"
                        )

                        InfoPoint(
                            icon: "bolt.fill",
                            title: "Energy Adjustment",
                            description: "Adjusts energy predictions based on sleep debt (12.5% penalty per hour deficit)"
                        )

                        InfoPoint(
                            icon: "arrow.triangle.2.circlepath",
                            title: "Smart Fallback",
                            description: "Uses manual settings when HealthKit data unavailable (e.g., watch not charged)"
                        )
                    }

                    // Privacy
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Privacy")
                            .font(.headline)

                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "lock.shield.fill")
                                .foregroundColor(.green)
                            Text("All sleep data stays on your device. We only read data - never write or modify HealthKit data.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
                .padding(24)
            }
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
}

struct InfoPoint: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.primaryRed)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline).bold()
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}
