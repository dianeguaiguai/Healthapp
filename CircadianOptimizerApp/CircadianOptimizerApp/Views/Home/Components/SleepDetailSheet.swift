import SwiftUI

// MARK: - Sleep Detail Sheet
/// 3-Layer Hierarchy: Sleep FAB → SleepView (Dashboard) → ManualSleepEntryView
struct SleepDetailSheet: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @Environment(\.dismiss) private var dismiss
    @State private var showingManualEntry = false

    var body: some View {
        NavigationView {
            SleepView(healthKitManager: healthKitManager, onManualEntry: {
                showingManualEntry = true
            })
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // Load fresh sleep data when user opens Sleep FAB
                healthKitManager.loadFreshSleepData()
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showingManualEntry) {
            ManualSleepEntryView(healthKitManager: healthKitManager)
        }
    }
}

// MARK: - Preview
#Preview {
    SleepDetailSheet(healthKitManager: HealthKitManager.shared)
}

