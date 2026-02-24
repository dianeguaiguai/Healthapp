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
            // ✅ PHASE 2: TCM Energy Clock archived - show Scientific energy system message
            VStack(spacing: 20) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 50))
                    .foregroundColor(.blue)

                Text("🔬 Scientific Energy System Active")
                    .font(.title)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)

                Text("The TCM energy clock has been archived as part of the migration to the Scientific energy system.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Text("View your real-time energy data, evolution charts, and pillar breakdowns in the Home tab.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Spacer()
            }
            .padding()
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

