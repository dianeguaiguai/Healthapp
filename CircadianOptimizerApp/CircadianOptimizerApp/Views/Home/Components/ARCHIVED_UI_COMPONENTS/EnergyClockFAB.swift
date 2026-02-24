import SwiftUI

// MARK: - Energy Clock FAB
/// Game-style status indicator showing current hour's energy level with bar indicator
/// ✅ MIGRATED: Now uses AppStateStore for centralized state (ensures consistency with HealthBarCard)
struct EnergyClockFAB: View {
    // ✅ MIGRATED: Removed old energy service - now using performance optimized service
    @ObservedObject var healthKitManager: HealthKitManager
    @State private var currentTime = Date()
    let energyDisplayMode: Bool

    let onTap: () -> Void

    // Using TimeUpdateService instead of individual timer
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    // ✅ MIGRATED: Use centralized state instead of local cache
    @StateObject private var appState = AppStateStore.shared
    @StateObject private var performanceService = PerformanceOptimizedUnifiedEnergyService.shared
    
    // ✅ FIX: Add cache invalidation listener for immediate updates
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @State private var lastCacheInvalidationTime: Date = .distantPast
    
    private var currentHour: Int {
        Calendar.current.component(.hour, from: currentTime)
    }
    
    // ✅ MIGRATED: Read from centralized state (same source as HealthBarCard)
    private var energyScore: Double {
        appState.energyState.currentEnergyScore
    }
    
    // Calculate meaningful energy progress using centralized conversion
    private var energyProgress: Double {
        return EnergyScoringEngine.convertEnergyScoreToProgress(energyScore)
    }

    private var energyPercentage: Int {
        appState.energyState.currentEnergyPercentage
    }
    
    private var energyColor: Color {
        let score = energyScore
        if score >= 5.0 { return .green }
        if score >= 4.0 { return .blue }
        if score >= 3.0 { return .orange }
        return .red
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(energyColor.opacity(0.15))
                        .frame(width: 32, height: 32)
                    
                    // Circular progress ring (background track)
                    Circle()
                        .stroke(energyColor.opacity(0.2), lineWidth: 2.5)
                        .frame(width: 28, height: 28)
                    
                    // Circular progress ring (fill)
                    Circle()
                        .trim(from: 0, to: energyProgress)
                        .stroke(energyColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 28, height: 28)
                    
                    // Energy bolt icon overlay
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 12))
                        .foregroundColor(energyColor)
                }
                
                // Small label showing energy percentage
                Text("\(energyPercentage)%")
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
        }
        .task(id: Calendar.current.component(.minute, from: currentTime)) {
            await refreshEnergyData()
        }
        .onReceive(energyScoringEngine.$cacheInvalidationTrigger) { _ in
            // ✅ FIX: Debounce cache invalidation to prevent cascade (same as HealthBarCard)
            let now = Date()
            guard now.timeIntervalSince(lastCacheInvalidationTime) > 2.0 else {
                AppLogger.debug("🚦 [ENERGY_CACHE] [EnergyClockFAB] Cache invalidation debounced (too soon)", category: .energy)
                return
            }
            lastCacheInvalidationTime = now

            AppLogger.info("🟢 [ENERGY_CACHE] [EnergyClockFAB] Received cache invalidation trigger → Refreshing energy score", category: .energy)

            // Force refresh when cache is invalidated (immediate update after data logging/feedback)
            Task {
                await refreshEnergyData()
            }
        }
        .onAppear {
            currentTime = Date()
            // Trigger initial refresh
            Task {
                await refreshEnergyData()
            }
        }
    }
    
    // ✅ MIGRATED: Use PerformanceOptimizedUnifiedEnergyService to update centralized state
    // This ensures both EnergyClockFAB and HealthBarCard read from the same source
    private func refreshEnergyData() async {
        // Use the same service as HealthBarCard to ensure consistency
        let _ = await performanceService.getCurrentEnergyScore(
            at: currentTime,
            energyDisplayMode: energyDisplayMode
        )
        // Energy score and percentage are now automatically available through appState
        // No need to cache locally - centralized state handles this!
        
        await MainActor.run {
            AppLogger.info("✅ [ENERGY_CACHE] [EnergyClockFAB] Energy score refreshed → Score: \(String(format: "%.2f", self.energyScore)) (\(self.energyPercentage)%)", category: .energy)
        }
    }
}

// MARK: - Preview
#Preview {
    EnergyClockFAB(
        healthKitManager: HealthKitManager.shared,
        energyDisplayMode: true,
        onTap: {}
    )
    .environmentObject(PerformanceOptimizedUnifiedEnergyService.shared)
    .padding()
    .background(Color.gray.opacity(0.1))
}

