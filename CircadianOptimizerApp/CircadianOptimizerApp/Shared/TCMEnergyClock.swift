import SwiftUI
import Foundation

// MARK: - TCM Energy Clock

struct TCMEnergyClock: View {
    let currentTime: Date
    let locationManager: LocationManager
    @State private var selectedHour: Int? = nil
    @State private var potentialActivityType: ActivityType = .deepWork

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("TCM Energy Clock")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Text("Tap hours to see TCM organ information")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            ZStack {
                // Sun-based background circle with day/night coloring
                SunBasedBackgroundCircle(
                    sunrise: locationManager.sunrise,
                    sunset: locationManager.sunset,
                    currentTime: currentTime
                )
                .frame(width: 320, height: 320)

                TCMClockTickMarksView(radius: 150)
                TCMClockMinuteTickMarksView(radius: 130)
                TCMClockMinuteLabelsView(radius: 120)

                // Hour number labels (0-23)
                TCMHourLabelsView(radius: 140)

                // Hour slots with TCM energy levels
                ForEach(0..<24, id: \.self) { hour in
                    TCMHourView(
                        hour: hour,
                        currentTime: currentTime,
                        selectedHour: selectedHour,
                        potentialActivity: potentialActivityType,
                        schedulingMode: false,
                        sunrise: locationManager.sunrise,
                        sunset: locationManager.sunset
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
                        clockRadius: 150
                    )
                }

                // Current time indicator with enhanced styling
                TCMRealTimeClockPointer(currentTime: currentTime, clockRadius: 150)
            }
            .frame(width: 320, height: 320)

            // TCM Energy Legend
            TCMEnergyLegend()

            // Selected hour details with TCM information
            if let selectedHour = selectedHour {
                TCMHourDetailView(
                    hour: selectedHour,
                    currentTime: currentTime,
                    potentialActivity: potentialActivityType,
                    schedulingMode: false
                )
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: selectedHour)
            }
        }
    }
}
