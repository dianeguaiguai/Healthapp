import SwiftUI
import Foundation

// MARK: - TCM Energy Clock

struct TCMEnergyClock: View {
    let currentTime: Date
    let locationManager: LocationManager
    let focusBlockManager: FocusBlockManager
    @State private var selectedHour: Int? = nil
    @State private var potentialActivityType: ActivityType = .deepWork
    @State private var showSmartEnergy: Bool = false

    var body: some View {
        VStack(spacing: 32) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(showSmartEnergy ? "Smart Energy Clock" : "TCM Energy Clock")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    // Fixed height container to prevent layout jumping
                    Text(showSmartEnergy ? "Tap hours to see smart energy info" : "Tap hours to see TCM organ info")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(height: 16, alignment: .leading)
                }

                Spacer()

                // Simplified toggle interface with labels on sides
                HStack(spacing: 6) {
                    Text("TCM")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(showSmartEnergy ? .secondary : .primaryRed)

                    Toggle("", isOn: $showSmartEnergy)
                        .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                        .scaleEffect(0.8)
                        .frame(width: 42)

                    Text("Smart")
                        .font(.caption2)
                        .fontWeight(.medium)
                        .foregroundColor(showSmartEnergy ? .primaryRed : .secondary)
                }
            }

            ZStack {
                // Sun-based background circle with day/night coloring
                SunBasedBackgroundCircle(
                    sunrise: locationManager.sunrise,
                    sunset: locationManager.sunset,
                    currentTime: currentTime
                )
                .frame(width: 260, height: 260)
                .padding(.top, 16)

                TCMClockTickMarksView(radius: 120)
                TCMClockMinuteTickMarksView(radius: 100)
                TCMClockMinuteLabelsView(radius: 90)

                // Hour number labels (0-23)
                TCMHourLabelsView(radius: 110)

                // Hour slots with TCM energy levels
                ForEach(0..<24, id: \.self) { hour in
                    TCMHourView(
                        hour: hour,
                        currentTime: currentTime,
                        selectedHour: selectedHour,
                        potentialActivity: potentialActivityType,
                        schedulingMode: false,
                        sunrise: locationManager.sunrise,
                        sunset: locationManager.sunset,
                        showSmartEnergy: showSmartEnergy,
                        focusBlockManager: focusBlockManager
                    )
                    .onTapGesture {
                        selectedHour = selectedHour == hour ? nil : hour
                    }
                }

                // Sunrise and Sunset markers
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    SunriseSunsetMarkers(
                        sunrise: sunrise,
                        sunset: sunset,
                        clockRadius: 120
                    )
                }

                // Current time indicator with enhanced styling
                TCMRealTimeClockPointer(currentTime: currentTime, clockRadius: 120)
            }
            .frame(width: 260, height: 260)

            // TCM Energy Legend
            TCMEnergyLegend()

            // Selected hour details with TCM information
            if let selectedHour = selectedHour {
                TCMHourDetailView(
                    hour: selectedHour,
                    currentTime: currentTime,
                    potentialActivity: potentialActivityType,
                    schedulingMode: false,
                    showSmartEnergy: showSmartEnergy,
                    focusBlockManager: focusBlockManager
                )
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: selectedHour)
            }
        }
    }
}
