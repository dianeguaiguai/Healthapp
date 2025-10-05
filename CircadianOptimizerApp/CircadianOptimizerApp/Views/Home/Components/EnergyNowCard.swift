import Foundation
import SwiftUI

struct EnergyNowCard: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var locationManager: LocationManager
    let energyDisplayMode: Bool
    let shouldShowMorningBriefing: Bool
    let onCreateBlock: () -> Void
    @State private var showingFullClock = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var modalSelectedHour: Int? = nil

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

                        // Activity Suggestion
                        Text(getCurrentTCMPhase().description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()
                }

                Divider()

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
                } else if !shouldShowMorningBriefing {
                    // Create Focus Block CTA (only when no active block AND morning briefing hidden)
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        onCreateBlock()
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "calendar.badge.plus")
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("Create Focus Block")
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text("Perfect for \(getOptimalActivityType())")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .foregroundColor(.primary)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(getCurrentEnergyColor().opacity(0.1))
                        .cornerRadius(12)
                    }
                }

                // Full-width Learn More button at bottom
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
    }

    // MARK: - Helper Functions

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
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder", "Decision making and planning")
        case 1..<3: return ("肝", "Liver", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung", "Breathing and oxygen circulation")
        default: return ("转", "Transition", "Energy transition period")
        }
    }

    private func getCurrentTimeRange() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "5-7 AM"
        case 7..<9: return "7-9 AM"
        case 9..<11: return "9-11 AM"
        case 11..<13: return "11 AM-1 PM"
        case 13..<15: return "1-3 PM"
        case 15..<17: return "3-5 PM"
        case 17..<19: return "5-7 PM"
        case 19..<21: return "7-9 PM"
        case 21..<23: return "9-11 PM"
        case 23, 0: return "11 PM-1 AM"
        case 1..<3: return "1-3 AM"
        case 3..<5: return "3-5 AM"
        default: return ""
        }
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
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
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
}
