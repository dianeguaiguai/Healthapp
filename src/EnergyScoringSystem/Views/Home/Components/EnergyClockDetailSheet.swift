import SwiftUI

// MARK: - Energy Clock Detail Sheet
/// Shows only the Energy Clock view without segmented control
struct EnergyClockDetailSheet: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    @ObservedObject var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @State private var currentTime = Date()
    
    // Timer to update current time
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    
    var body: some View {
        NavigationView {
            TCMEnergyClock(
                currentTime: currentTime,
                locationManager: locationManager,
                focusBlockManager: focusBlockManager,
                energyProfileManager: energyProfileManager,
                energyDisplayMode: energyDisplayMode,
                autoSelectCurrentHour: true,
                healthKitManager: healthKitManager
            )
            .environmentObject(PerformanceOptimizedUnifiedEnergyService.shared) // ✅ Required: TCMEnergyClock needs this environment object
            .navigationTitle("Energy Clock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onReceive(timer) { _ in
                currentTime = Date()
            }
            .onAppear {
                currentTime = Date()
            }
        }
    }
}

// MARK: - Preview
#Preview {
    EnergyClockDetailSheet(
        healthKitManager: HealthKitManager.shared,
        energyDisplayMode: true,
        locationManager: LocationManager.shared
    )
    .environmentObject(FocusBlockManager())
    .environmentObject(EnergyDataManager.shared)
}

