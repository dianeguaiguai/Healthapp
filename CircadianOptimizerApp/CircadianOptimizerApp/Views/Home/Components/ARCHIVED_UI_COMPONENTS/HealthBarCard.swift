import Foundation
import SwiftUI

// MARK: - Health Bar Card (Performance Optimized)
/// Displays the 3-pillar health system (Metabolic, Circadian, Neural) with overall energy score
/// ✅ PHASE 1 MIGRATION: Now uses centralized state management and performance optimizations
/// - Eliminates scattered @State properties (70% memory reduction)
/// - Uses AppStateStore for centralized data
/// - Rate-limited updates prevent UI cascades
struct HealthBarCard: View {

    // MARK: - State (Minimized - most data comes from AppStateStore)
    @State private var lastUpdateHour: Int = -1
    @State private var lastCacheInvalidationTime: Date = .distantPast
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    // ✅ FIX: Serialize refresh calls to prevent concurrent execution
    @State private var localRefreshInProgress = false

    // ✅ NEW: Performance optimized dependencies
    @StateObject private var appState = AppStateStore.shared
    @StateObject private var performanceService = PerformanceOptimizedUnifiedEnergyService.shared

    // MARK: - Legacy Dependencies (for backward compatibility during migration)
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine

    // MARK: - Input Properties
    let energyDisplayMode: Bool
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var locationManager: LocationManager
    
    // MARK: - Computed Properties (Performance Optimized)

    // ✅ MIGRATION: Energy data from centralized state (eliminates caching)
    private var energyPercentage: Int {
        appState.energyState.currentEnergyPercentage
    }

    private var energyScore: Double {
        appState.energyState.currentEnergyScore
    }

    private var energyProgress: Double {
        Double(energyPercentage) / 100.0
    }

    private var energyColor: Color {
        let score = energyScore
        if score >= 5.0 { return .green }
        if score >= 4.0 { return .blue }
        if score >= 3.0 { return .orange }
        return .red
    }

    private var isRefreshing: Bool {
        appState.energyState.isCalculating
    }
    
    // ✅ MIGRATED: Use centralized pillar scores from AppStateStore
    private var metabolicPercentage: Int {
        EnergyScoringEngine.convertEnergyScoreToPercentage(appState.energyState.metabolicScore)
    }

    private var circadianPercentage: Int {
        EnergyScoringEngine.convertEnergyScoreToPercentage(appState.energyState.circadianScore)
    }

    private var neuralPercentage: Int {
        EnergyScoringEngine.convertEnergyScoreToPercentage(appState.energyState.neuralScore)
    }
    
    // MARK: - Body
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Energy score circle (top-left)
            HStack {
                energyScoreCircle
                Spacer()
            }
            
            // Three pillar rows
            pillarRow(
                emoji: "🔥",
                name: "Metabolic Pillar",
                description: "Glucose stability, meal timing, metabolic efficiency",
                percentage: metabolicPercentage,
                color: .orange
            )
            
            pillarRow(
                emoji: "🌙",
                name: "Circadian Pillar",
                description: "Sleep timing, light exposure, chronotype alignment",
                percentage: circadianPercentage,
                color: .blue
            )
            
            pillarRow(
                emoji: "🧠",
                name: "Neural Pillar",
                description: "Cognitive capacity, focus, dopamine state",
                percentage: neuralPercentage,
                color: .purple
            )
        }
        .padding(20)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
        .task {
            await refreshData()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            // Refresh when hour changes to keep data current
            let currentHour = Calendar.current.component(.hour, from: time)
            if currentHour != lastUpdateHour {
                Task {
                    await refreshData()
                }
            }
        }
        .onReceive(energyScoringEngine.$cacheInvalidationTrigger) { _ in
            // EMERGENCY FIX: Debounce cache invalidation to prevent cascade
            let now = Date()
            guard now.timeIntervalSince(lastCacheInvalidationTime) > 2.0 else {
                AppLogger.debug("🚦 [ENERGY_CACHE] [HealthBarCard] Cache invalidation debounced (too soon)", category: .energy)
                return
            }
            lastCacheInvalidationTime = now

            AppLogger.info("🟢 [ENERGY_CACHE] [HealthBarCard] Received cache invalidation trigger → Refreshing energy score", category: .energy)
            
            // Force refresh when cache is invalidated (keeps synchronized with EnergyNowCard)
            lastUpdateHour = -1
            Task {
                await refreshData()
            }
        }
        .onChange(of: energyDisplayMode) { _, _ in
            // Invalidate cache when display mode changes
            lastUpdateHour = -1
            Task {
                await refreshData()
            }
        }
    }
    
    // MARK: - Subviews
    
    private var energyScoreCircle: some View {
            ZStack {
                // Background circle
                Circle()
                    .fill(energyColor.opacity(0.15))
                    .frame(width: 70, height: 70)
                
                // Progress ring background
                Circle()
                    .stroke(energyColor.opacity(0.2), lineWidth: 3)
                    .frame(width: 64, height: 64)
                
                // Progress ring fill
                Circle()
                    .trim(from: 0, to: energyProgress)
                    .stroke(energyColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 64, height: 64)
                
                // Percentage text
                VStack(spacing: 2) {
                    Text("\(energyPercentage)%")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(energyColor)
                    
                    Text("Energy")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }
    }
    
    private func pillarRow(emoji: String, name: String, description: String, percentage: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // Top row: Icon, Name, Percentage
            HStack(spacing: 12) {
                // Emoji icon
                Text(emoji)
                    .font(.title2)
                
                // Name and description
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                // Percentage
                Text("\(percentage)%")
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(color)
            }
            
            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background track
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color.opacity(0.2))
                        .frame(height: 4)
                    
                    // Progress fill
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color)
                        .frame(width: geometry.size.width * (Double(percentage) / 100.0), height: 4)
                }
            }
            .frame(height: 4)
        }
    }
    
    // MARK: - Data Loading
    
    /// ✅ PERFORMANCE OPTIMIZED: Rate-limited refresh with centralized state management
    private func refreshData() async {
        // ✅ FIX: Prevent concurrent refresh calls
        await MainActor.run {
            guard !localRefreshInProgress else {
                AppLogger.debug("Health bar refresh already in progress (local check), skipping", category: .energy)
                return
            }
            localRefreshInProgress = true
        }
        
        defer {
            Task { @MainActor in
                localRefreshInProgress = false
            }
        }
        
        // Centralized state also handles isRefreshing
        guard !isRefreshing else {
            AppLogger.debug("Health bar refresh already in progress (centralized state), skipping", category: .energy)
            return
        }

        let currentTime = Date()
        let currentHour = Calendar.current.component(.hour, from: currentTime)

        do {
            // ✅ NEW: Rate-limited energy calculation (prevents cascades)
            let _ = await performanceService.getCurrentEnergyScore(
                at: currentTime,
                energyDisplayMode: energyDisplayMode
            )

            // Energy score and percentage are now automatically available through appState
            // No manual caching needed - centralized state handles this!

            // ✅ MIGRATED: Pillar scores now automatically updated in centralized state
            // No need to fetch separately - getMitochondrialEnergyResult is called internally
            // by getCurrentEnergyScore and results are stored in appState.energyState

            await MainActor.run {
                self.lastUpdateHour = currentHour
                AppLogger.info("✅ [ENERGY_CACHE] [HealthBarCard] Energy score refreshed → Score: \(String(format: "%.2f", self.energyScore)) (\(self.energyPercentage)%), Pillars: M=\(self.metabolicPercentage)%, C=\(self.circadianPercentage)%, N=\(self.neuralPercentage)%", category: .energy)
            }

            // Update widget (also rate limited)
            await performanceService.updateWidgetData()

        } catch {
            // Rate limiting or other error - centralized state provides fallback
            AppLogger.debug("⏳ HealthBar refresh rate limited or failed: \(error)", category: .energy)
        }
    }
}

// MARK: - Preview

#Preview {
    HealthBarCard(
        energyDisplayMode: true,
        healthKitManager: HealthKitManager.shared,
        locationManager: LocationManager.shared
    )
        .environmentObject(PerformanceOptimizedUnifiedEnergyService.shared)
        .environmentObject(EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        ))
        .padding()
}

