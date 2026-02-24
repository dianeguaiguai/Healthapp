import Foundation
import SwiftUI
import HealthKit

// MARK: - SleepScheduleStepView
struct SleepScheduleStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    @State private var refreshID = UUID()
    @ObservedObject private var healthKitManager = HealthKitManager.shared
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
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
                            } else {
                                Text("(Recommended)")
                                    .font(.caption)
                                    .foregroundColor(.primaryRed)
                            }
                        }
                        
                        // Show data quality assessment when manual is recommended
                        if trackingMethod == .manual && permissionManager.isHealthKitAvailable {
                            let dataQuality = healthKitManager.assessDataQuality()
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .foregroundColor(.orange)
                                    .font(.caption)
                                Text("HealthKit data quality: \(dataQuality.description)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.orange.opacity(0.1))
                            .cornerRadius(8)
                        }
                        
                        // Helpful tip for manual setup
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.blue)
                                .font(.caption)
                            Text("Tip: Set your typical sleep schedule. The app will use this as a baseline and can switch to automatic tracking when HealthKit data becomes available.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)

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
                                .onChange(of: onboardingManager.wakeTime) {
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
        .alert("HealthKit Setup", isPresented: $showHealthKitError) {
            Button("Use Manual Entry", role: .cancel) {
                trackingMethod = .manual
            }
            Button("Open Health Settings") {
                // Use centralized HealthKit settings management
                PermissionManagerV2.shared.openHealthKitSettings()
            }
        } message: {
            Text(getHealthKitErrorMessage())
        }
        .onAppear {
            // Initialize permission status when view appears
            permissionManager.checkAllPermissionStates()

            // Debug logging for onboarding HealthKit state
            let isAvailable = HKHealthStore.isHealthDataAvailable()
            AppLogger.info("[ONBOARDING] View appeared - HealthKit available: \(isAvailable), Status: \(permissionManager.healthKitState)", category: .health)

            // Smart fallback: Check if HealthKit data is meaningful enough for automatic tracking
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if permissionManager.isHealthKitAvailable {
                    // Use smart assessment to determine if data quality is sufficient
                    let shouldUseAutomatic = healthKitManager.shouldUseAutomaticTracking()
                    
                    if shouldUseAutomatic {
                        trackingMethod = .automatic
                        AppLogger.info("[ONBOARDING] HealthKit data quality sufficient - using automatic tracking", category: .health)
                    } else {
                        trackingMethod = .manual
                        AppLogger.info("[ONBOARDING] HealthKit data quality insufficient - using manual tracking", category: .health)
                    }
                } else {
                    AppLogger.info("[ONBOARDING] HealthKit not available - using manual tracking", category: .health)
                }
            }
        }
    }

    private func requestHealthKitTracking() {
        AppLogger.info("[ONBOARDING] User selected automatic tracking - checking HealthKit status", category: .health)

        // Check if HealthKit is available using the same logic as PermissionManager
        guard HKHealthStore.isHealthDataAvailable() else {
            AppLogger.warning("[ONBOARDING] HealthKit not available on this device", category: .health)
            showHealthKitError = true
            return
        }

        // iOS 18 fix: Use dedicated onboarding permission request to ensure iOS dialog appears
        AppLogger.info("[ONBOARDING] Requesting HealthKit permission via dedicated onboarding method", category: .health)
        HealthKitManager.shared.requestHealthKitPermissionsForOnboarding()

        // Wait longer for permission flow to complete and check multiple times
        // iOS 18 needs more time for the enhanced permission checking to complete
        func checkPermissionStatus(attempt: Int = 1) {
            if permissionManager.isHealthKitAvailable {
                trackingMethod = .automatic
                HapticManager.shared.notification(type: .success)
                AppLogger.success("[ONBOARDING] HealthKit permission granted - automatic tracking enabled (attempt \(attempt))", category: .health)
            } else if attempt < 3 {
                // Try again after a delay (up to 3 attempts over 6 seconds total)
                AppLogger.info("[ONBOARDING] Permission not ready yet - checking again in 2 seconds (attempt \(attempt))", category: .health)
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    checkPermissionStatus(attempt: attempt + 1)
                }
            } else {
                // After 3 attempts (6+ seconds), fall back to manual but don't assume it's denied
                trackingMethod = .manual
                AppLogger.info("[ONBOARDING] Permission checking timed out - using manual tracking but not showing error", category: .health)
                // Don't show error dialog - user may have granted permission but it needs more time
            }
        }

        // Start checking after initial delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            checkPermissionStatus()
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

    private func getHealthKitErrorMessage() -> String {
        let isAvailable = HKHealthStore.isHealthDataAvailable()
        let permissionStatus = permissionManager.healthKitState

        AppLogger.info("[ONBOARDING] HealthKit Debug - Available: \(isAvailable), Permission Status: \(permissionStatus)", category: .health)

        if !isAvailable {
            return "HealthKit is not available on this device. This usually occurs on iPad or older devices. You can still use manual sleep tracking."
        } else {
            // iOS 18 fix: Don't rely on unreliable permission status, provide helpful guidance
            return "HealthKit setup is in progress. Tap 'Open Health App' to verify permissions: go to your profile → Apps → CircadianOptimizer → enable Sleep Analysis. Or continue with manual sleep tracking."
        }
    }
}
