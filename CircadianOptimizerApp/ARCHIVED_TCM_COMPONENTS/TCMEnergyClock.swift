import SwiftUI
import Foundation

// MARK: - TCM Energy Clock

struct TCMEnergyClock: View {
    let currentTime: Date
    let locationManager: LocationManager
    let focusBlockManager: FocusBlockManager
    let energyProfileManager: EnergyDataManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    let autoSelectCurrentHour: Bool // Auto-select current hour on appear
    let healthKitManager: HealthKitManager? // Optional for sleep data
    @State private var selectedHour: Int? = nil
    @State private var potentialActivityType: ActivityType = .deepWork
    
    @EnvironmentObject var unifiedEnergyService: PerformanceOptimizedUnifiedEnergyService

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your Energy Flow")
                            .font(.headline)
                            .foregroundColor(.primaryRed)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        // Fixed height container to prevent layout jumping
                        Text("Tap hours to see personalized energy info")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(height: 16, alignment: .leading)
                    }

                    Spacer()
                }
                .padding(.top, 20)

                ZStack {
                TCMClockTickMarksView(radius: 120)
                TCMClockMinuteTickMarksView(radius: 100)
                TCMClockMinuteLabelsView(radius: 90)

                // Hour number labels (0-23)
                TCMHourLabelsView(
                    radius: 110,
                    showSmartEnergy: energyDisplayMode,
                    unifiedEnergyService: unifiedEnergyService
                )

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
                        showSmartEnergy: energyDisplayMode,
                        focusBlockManager: focusBlockManager,
                        unifiedEnergyService: unifiedEnergyService
                    )
                    .onTapGesture {
                        selectedHour = selectedHour == hour ? nil : hour
                    }
                }

                // Current time indicator with enhanced styling
                TCMRealTimeClockPointer(
                    currentTime: currentTime,
                    clockRadius: 120,
                    showSmartEnergy: energyDisplayMode,
                    focusBlockManager: focusBlockManager,
                    potentialActivity: potentialActivityType,
                    unifiedEnergyService: unifiedEnergyService
                )
            }
            .frame(width: 260, height: 260)

            // TCM Energy Legend
            TCMEnergyLegend()
            
            // Footnote instruction
            Text("Click the hour circle to see more")
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            // Selected hour details with TCM information
            if let selectedHour = selectedHour {
                TCMHourDetailView(
                    hour: selectedHour,
                    currentTime: currentTime,
                    potentialActivity: potentialActivityType,
                    schedulingMode: false,
                    showSmartEnergy: energyDisplayMode,
                    focusBlockManager: focusBlockManager,
                    unifiedEnergyService: unifiedEnergyService
                )
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: selectedHour)
            }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .onAppear {
            if autoSelectCurrentHour {
                let currentHour = Calendar.current.component(.hour, from: currentTime)
                selectedHour = currentHour
            }
        }
    }
}
