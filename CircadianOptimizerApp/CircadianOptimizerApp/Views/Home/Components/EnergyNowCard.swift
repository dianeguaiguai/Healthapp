import Foundation
import SwiftUI

struct EnergyNowCard: View {
    let currentTime: Date
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    let shouldShowMorningBriefing: Bool
    @State private var showingFullClock = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var modalSelectedHour: Int? = nil
    @State private var showSleepDetails = false
    @State private var showingSleepDetailsSheet = false

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                // Top: Energy Status Display (No button here anymore)
                HStack(spacing: 12) {
                    // Smaller Chinese Character Circle
                    ZStack {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 70, height: 70)

                        Text(getCurrentTCMPhase().character)
                            .font(.system(size: 30))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        // Energy Level with NOW badge
                        HStack(spacing: 8) {
                            Text("\(getCurrentEnergyLevel()) Energy")
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(getCurrentEnergyColor())
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)

                            // NOW badge
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(getCurrentEnergyColor())
                                    .frame(width: 6, height: 6)

                                Text("NOW")
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(getCurrentEnergyColor())
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(getCurrentEnergyColor().opacity(0.15))
                            .cornerRadius(8)
                        }

                        // TCM Phase Name with Time Range
                        Text("\(getCurrentTCMPhase().name) (\(getCurrentTimeRange()))")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)

                        // Activity Suggestion - adaptive based on mode
                        Text(getCurrentEnergyDescription())
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()
                }

                Divider()

                // Learn More About Energy Clock button
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    showingFullClock = true
                }) {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .font(.subheadline)
                        Text("Learn More About Energy Clock")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                    }
                    .foregroundColor(getCurrentEnergyColor())
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(getCurrentEnergyColor().opacity(0.1))
                    .cornerRadius(12)
                }

                // Sleep Quality Section (only show if HealthKit has data)
                if healthKitManager.sleepQuality != "No data" {
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showSleepDetails.toggle()
                            HapticManager.shared.impact(style: .light)
                        }
                    }) {
                        HStack {
                            Image(systemName: "moon.zzz.fill")
                                .foregroundColor(.blue)
                            Text("Learn More About Your Sleep Quality")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            Spacer()
                            Image(systemName: showSleepDetails ? "chevron.up" : "chevron.down")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    // Expanded sleep details
                    if showSleepDetails {
                        VStack(spacing: 16) {
                            // Sleep metrics row
                            HStack(spacing: 20) {
                                // Last night's sleep
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Last Night")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                        .font(.title3)
                                        .bold()
                                        .foregroundColor(.primary)
                                }
                                
                                Spacer()
                                
                                // Sleep debt indicator (only if exists)
                                if healthKitManager.sleepDebt > 0 {
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("Deficit")
                                            .font(.caption)
                                            .foregroundColor(.orange)
                                        
                                        Text("-\(formatSleepDuration(healthKitManager.sleepDebt))")
                                            .font(.title3)
                                            .bold()
                                            .foregroundColor(.orange)
                                    }
                                } else {
                                    // On track indicator
                                    VStack(alignment: .trailing, spacing: 4) {
                                        Text("Status")
                                            .font(.caption)
                                            .foregroundColor(.green)
                                        HStack(spacing: 4) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption)
                                            Text("On Track")
                                                .font(.subheadline)
                                                .bold()
                                        }
                                        .foregroundColor(.green)
                                    }
                                }
                            }
                            
                            // Full details button
                            Button(action: {
                                showingSleepDetailsSheet = true
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                HStack {
                                    Image(systemName: "info.circle")
                                        .font(.caption)
                                    Text("View Full Sleep Analysis")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                }
                                .foregroundColor(.blue)
                                .padding(.vertical, 8)
                                .padding(.horizontal, 12)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(8)
                            }
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // Bottom: Active Focus Block or Schedule CTA
                if let activeBlock = activeBlock {
                    // Active Focus Block Section
                    VStack(spacing: 12) {
                        HStack {
                            Image(systemName: activeBlock.type.icon)
                                .font(.title3)
                                .foregroundColor(.primaryRed)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(activeBlock.title)
                                    .font(.headline)
                                    .foregroundColor(.primary)

                                Text("Ends at \(activeBlock.actualEndTime, style: .time)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            // Timer
                            Text(formatTimeRemaining(timeRemaining))
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.primaryRed)
                                .monospacedDigit()
                        }

                        // Progress Bar
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.gray.opacity(0.2))
                                    .frame(height: 6)

                                Capsule()
                                    .fill(LinearGradient(
                                        colors: [getCurrentEnergyColor(), getCurrentEnergyColor().opacity(0.7)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ))
                                    .frame(width: geometry.size.width * progressPercentage, height: 6)
                            }
                        }
                        .frame(height: 6)

                        // Action Buttons
                        HStack(spacing: 12) {
                            Button(action: {
                                HapticManager.shared.impact(style: .medium)
                                focusBlockManager.extendFocusBlock(activeBlock.id, byMinutes: 15)
                            }) {
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                    Text("Extend 15m")
                                }
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primaryRed)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(Color.primaryRed.opacity(0.1))
                                .cornerRadius(12)
                            }

                            Button(action: {
                                HapticManager.shared.notification(type: .success)
                                focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                            }) {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("Complete")
                                }
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                                .background(LinearGradient(
                                    colors: [.primaryRed, .primaryRed.opacity(0.8)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                                .cornerRadius(12)
                            }
                        }
                    }
                }

            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .onAppear {
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .sheet(isPresented: $showingFullClock) {
            NavigationView {
                ScrollView {
                    VStack(spacing: 32) {
                        // Larger, better-centered clock
                        ZStack {
                            // Sun-based background circle
                            SunBasedBackgroundCircle(
                                sunrise: locationManager.sunrise,
                                sunset: locationManager.sunset,
                                currentTime: currentTime
                            )
                            .frame(width: 320, height: 320)

                            TCMClockTickMarksView(radius: 150)
                            TCMClockMinuteTickMarksView(radius: 125)
                            TCMClockMinuteLabelsView(radius: 112)
                            TCMHourLabelsView(radius: 137)

                            // Hour slots with TCM energy levels
                            ForEach(0..<24, id: \.self) { hour in
                                TCMHourView(
                                    hour: hour,
                                    currentTime: currentTime,
                                    selectedHour: modalSelectedHour,
                                    potentialActivity: .deepWork,
                                    schedulingMode: false,
                                    sunrise: locationManager.sunrise,
                                    sunset: locationManager.sunset,
                                    showSmartEnergy: energyDisplayMode,
                                    focusBlockManager: focusBlockManager
                                )
                                .onTapGesture {
                                    HapticManager.shared.impact(style: .light)
                                    modalSelectedHour = modalSelectedHour == hour ? nil : hour
                                }
                            }

                            // Sunrise and Sunset markers
                            if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                                SunriseSunsetMarkers(
                                    sunrise: sunrise,
                                    sunset: sunset,
                                    clockRadius: 150
                                )
                            }

                            // Current time indicator
                            TCMRealTimeClockPointer(
                                currentTime: currentTime,
                                clockRadius: 150,
                                showSmartEnergy: energyDisplayMode,
                                focusBlockManager: focusBlockManager
                            )
                        }
                        .frame(width: 320, height: 320)
                        .padding(.horizontal, 24)

                        // TCM Energy Legend
                        TCMEnergyLegend()
                            .padding(.horizontal, 24)
                        
                        // Footnote instruction
                        Text("Click the hour circle to see more")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)

                        // Selected hour details with TCM information
                        if let selectedHour = modalSelectedHour {
                            TCMHourDetailView(
                                hour: selectedHour,
                                currentTime: currentTime,
                                potentialActivity: .deepWork,
                                schedulingMode: false,
                                showSmartEnergy: energyDisplayMode,
                                focusBlockManager: focusBlockManager
                            )
                            .padding(.horizontal, 24)
                            .transition(.opacity)
                            .animation(.easeInOut(duration: 0.3), value: modalSelectedHour)
                        }
                    }
                    .padding(.top, 32)
                    .padding(.bottom, 50)
                }
                .navigationTitle("24-Hour Energy Clock")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") {
                            showingFullClock = false
                        }
                        .fontWeight(.semibold)
                        .foregroundColor(.primaryRed)
                    }
                }
                .onAppear {
                    // Auto-select current hour when modal opens
                    let currentHour = Calendar.current.component(.hour, from: currentTime)
                    modalSelectedHour = currentHour
                }
            }
        }
        .sheet(isPresented: $showingSleepDetailsSheet) {
            SleepDetailsSheet(healthKitManager: healthKitManager)
        }
    }

    // MARK: - Helper Functions
    
    private func formatSleepDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(seconds)
    }

    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }

    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(max(elapsed / totalDuration, 0), 1)
    }

    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / Int(AppConstants.Duration.oneHour)
        let minutes = Int(timeInterval) % Int(AppConstants.Duration.oneHour) / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let phase = EnergyHelpers.getTCMPhase(for: hour)
        return (phase.character, phase.name, phase.description)
    }

    private func getCurrentTimeRange() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let phase = EnergyHelpers.getTCMPhase(for: hour)
        return phase.timeRange
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        return EnergyHelpers.convertEnergyScoreToLevel(score)
    }

    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)

        if energyDisplayMode {
            // Smart mode - use centralized thermal color scale
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return EnergyColorSystem.getEnergyColor(score: energyScore)
        } else {
            // TCM mode - use centralized TCM energy colors
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            return EnergyColorSystem.getEnergyColor(level: energyLevel)
        }
    }

    private func getOptimalActivityType() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 2..<4: return "deep work"
        case 4..<6: return "meetings"
        case 8..<10: return "focused learning"
        case 0..<2: return "planning tasks"
        case 10..<12: return "creative work"
        default: return "recovery"
        }
    }

    private func getCurrentEnergyDescription() -> String {
        if energyDisplayMode {
            // Smart mode - description based on actual energy score
            let hour = Calendar.current.component(.hour, from: currentTime)
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            let energyLevel = convertEnergyScoreToLevel(energyScore)

            switch energyLevel {
            case "High":
                return "Excellent time for challenging and demanding tasks"
            case "Medium-High":
                return "Good for focus work, meetings, and complex tasks"
            case "Medium":
                return "Suitable for moderate activities and planning"
            case "Medium-Low":
                return "Best for lighter tasks and routine work"
            case "Low":
                return "Consider breaks, easy tasks, or delegation"
            case "Very Low":
                return "Time to rest and recharge your energy"
            default:
                return "Monitor your energy and plan accordingly"
            }
        } else {
            // TCM mode - use traditional TCM phase description
            return getCurrentTCMPhase().description
        }
    }
}
