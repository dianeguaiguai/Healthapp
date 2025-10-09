import Foundation
import SwiftUI

// MARK: - SleepScheduleStepView
struct SleepScheduleStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var refreshID = UUID()
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @State private var trackingMethod: TrackingMethod = .manual
    @State private var showHealthKitError = false

    enum TrackingMethod {
        case automatic  // HealthKit enabled
        case manual     // Manual entry only
    }

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of 6")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            Spacer()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("When do you sleep?")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.primary)

                    Text("Choose your tracking method")
                        .font(.title3)
                        .foregroundColor(.secondary)

                    // OPTION 1: Automatic Tracking (HealthKit)
                    Button(action: {
                        requestHealthKitTracking()
                    }) {
                        HStack(spacing: 16) {
                            Image(systemName: "applewatch")
                                .font(.title2)
                                .foregroundColor(.primaryRed)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("Automatic Tracking")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    if trackingMethod == .automatic {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(.green)
                                    }
                                }
                                Text("Using Apple Health & Apple Watch")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(
                            trackingMethod == .automatic ?
                                Color.green.opacity(0.1) :
                                Color(.systemGray6)
                        )
                        .cornerRadius(12)
                    }
                    .buttonStyle(PlainButtonStyle())

                    // OR Divider
                    HStack {
                        Rectangle().frame(height: 1).foregroundColor(.gray.opacity(0.3))
                        Text("OR").font(.caption).foregroundColor(.secondary)
                        Rectangle().frame(height: 1).foregroundColor(.gray.opacity(0.3))
                    }

                    // OPTION 2: Manual Entry (Fallback)
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Manual Entry")
                                .font(.headline)
                            Spacer()
                            if trackingMethod == .automatic {
                                Text("(Fallback)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                    // Compact Time Pickers
                    HStack(spacing: 16) {
                        // Wake Time - Compact
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "sun.max.fill")
                                    .foregroundColor(.orange)
                                    .font(.caption)
                                Text("Wake Up Time")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }

                            DatePicker("", selection: $onboardingManager.wakeTime, displayedComponents: .hourAndMinute)
                                .datePickerStyle(CompactDatePickerStyle())
                                .labelsHidden()
                                .scaleEffect(0.9)
                                .opacity(trackingMethod == .automatic ? 0.5 : 1.0)
                                .onChange(of: onboardingManager.wakeTime) { _ in
                                    refreshID = UUID()
                                }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)

                        // Sleep Time - Compact
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "moon.fill")
                                    .foregroundColor(.blue)
                                    .font(.caption)
                                Text("Bed Time")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                            }

                            DatePicker("", selection: Binding(
                                get: { UserPreferencesManager.shared.sleepTime },
                                set: {
                                    UserPreferencesManager.shared.sleepTime = $0
                                    refreshID = UUID()
                                }
                            ), displayedComponents: .hourAndMinute)
                                .datePickerStyle(CompactDatePickerStyle())
                                .labelsHidden()
                                .scaleEffect(0.9)
                                .opacity(trackingMethod == .automatic ? 0.5 : 1.0)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }

                    // Fallback explanation
                    if trackingMethod == .automatic {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .font(.caption)
                                .foregroundColor(.blue)
                            Text("Manual times used when HealthKit data unavailable (e.g., watch not charged)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    }
                    }
                    .padding()
                    .background(Color(.systemGray6).opacity(0.5))
                    .cornerRadius(12)

                    // Sleep Insights Cards
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Sleep Insights")
                            .font(.headline)
                            .foregroundColor(.secondary)

                        VStack(spacing: 12) {
                            // Sleep Duration Card
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "bed.double.fill")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                    Text("Sleep Duration")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                }

                                Text(calculateSleepDuration())
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.white)

                                Text(sleepQualityText())
                                    .font(.caption)
                                    .fontWeight(.semibold)
                                    .foregroundColor(sleepQualityColor())
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.blue.opacity(0.8), Color.purple.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .cornerRadius(16)

                            // Peak Energy Card
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 6) {
                                    Image(systemName: "bolt.fill")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                    Text("Peak Energy")
                                        .font(.caption)
                                        .foregroundColor(.white.opacity(0.9))
                                }

                                Text(formatPeakEnergyTime())
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white)

                                Text("Best for focused work")
                                    .font(.caption)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.emeraldGreen.opacity(0.8), Color.primaryRed.opacity(0.8)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .cornerRadius(16)
                        }
                        .id(refreshID)
                    }
                }
                .padding(.horizontal, 32)
            }

            Spacer()

            // Back and Continue Buttons - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                HStack(spacing: 16) {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.headline)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }

                    Button(action: {
                        onboardingManager.saveEssentialData()
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        Text("Continue")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(Color.primaryRed)
                            )
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(Color(UIColor.systemBackground))
            }
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .alert("HealthKit Unavailable", isPresented: $showHealthKitError) {
            Button("Use Manual Entry", role: .cancel) {
                trackingMethod = .manual
            }
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        } message: {
            Text("HealthKit is not available or permission was denied. You can still use manual sleep times.")
        }
    }

    private func requestHealthKitTracking() {
        // Check if HealthKit is available on this device
        guard healthKitManager.isHealthKitAvailable else {
            showHealthKitError = true
            return
        }

        // Request permissions
        healthKitManager.requestHealthKitPermissions()

        // Wait for permission result with a longer delay to ensure proper response
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if healthKitManager.authorizationStatus == .sharingAuthorized {
                trackingMethod = .automatic
                HapticManager.shared.notification(type: .success)
            } else {
                // Only show error if HealthKit was available but permission was denied
                // Don't show error if HealthKit was never available (already handled above)
                if healthKitManager.isHealthKitAvailable {
                    trackingMethod = .manual
                    showHealthKitError = true
                } else {
                    trackingMethod = .manual
                }
            }
        }
    }

    private func calculateSleepDuration() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        return String(format: "%.1f hrs", totalHours)
    }

    private func sleepQualityText() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        switch totalHours {
        case 7.5...9.0:
            return "✓ Optimal"
        case 7.0..<7.5, 9.0..<9.5:
            return "Good"
        case 6.0..<7.0:
            return "Could improve"
        default:
            return "Review needed"
        }
    }

    private func sleepQualityColor() -> Color {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let wakeMinute = calendar.component(.minute, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: UserPreferencesManager.shared.sleepTime)
        let sleepMinute = calendar.component(.minute, from: UserPreferencesManager.shared.sleepTime)

        var hours = Double(wakeHour) - Double(sleepHour)
        if hours < 0 { hours += 24 }

        let minutes = Double(wakeMinute - sleepMinute) / 60.0
        let totalHours = hours + minutes

        switch totalHours {
        case 7.5...9.0:
            return .emeraldGreen
        case 7.0..<7.5, 9.0..<9.5:
            return .yellow
        case 6.0..<7.0:
            return .orange
        default:
            return .red
        }
    }

    private func formatPeakEnergyTime() -> String {
        // Calculate peak energy based on wake time (2-3 hours after waking)
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)

        // Peak alertness occurs 2-3 hours after awakening
        let peakStartHour = (wakeHour + 2) % 24
        let peakEndHour = (wakeHour + 3) % 24

        let startDate = calendar.date(bySettingHour: peakStartHour, minute: 0, second: 0, of: Date()) ?? Date()
        let endDate = calendar.date(bySettingHour: peakEndHour, minute: 0, second: 0, of: Date()) ?? Date()

        let startTime = DateFormatterCache.hourMinute.string(from: startDate)
        let endTime = DateFormatterCache.hourMinute.string(from: endDate)

        return "\(startTime)-\(endTime)"
    }
}
