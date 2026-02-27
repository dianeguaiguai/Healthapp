import Foundation

// MARK: - Energy Service Pre-Warmer
///
/// Pre-warms critical services on app startup to eliminate 5-second delay
/// when first energy calculation is requested.
///
/// This service loads:
/// 1. MealDataService (triggers UserDefaults decode)
/// 2. HealthKit sleep debt data
/// 3. Energy profile data
/// 4. Pre-calculates energy score in background (warms cache)
class EnergyServicePreWarmer {
    static let shared = EnergyServicePreWarmer()
    
    private var hasPreWarmed = false
    private let preWarmLock = NSLock()
    
    private init() {}
    
    /// Pre-warm all critical energy services
    /// Call this on app startup to eliminate first-calculation delay
    /// - Parameters:
    ///   - recoveryTrackingService: Optional recovery tracking service (injected from MainAppView)
    ///   - focusBlockManager: Optional focus block manager (injected from MainAppView)
    func preWarmServices(
        recoveryTrackingService: RecoveryTrackingService? = nil,
        focusBlockManager: FocusBlockManager? = nil
    ) {
        preWarmLock.lock()
        defer { preWarmLock.unlock() }
        
        guard !hasPreWarmed else {
            AppLogger.debug("⚡ [PREWARM] Services already pre-warmed, skipping", category: .performance)
            return
        }
        
        hasPreWarmed = true
        AppLogger.info("⚡ [PREWARM] Starting energy service pre-warming", category: .performance)
        let startTime = Date()
        
        Task.detached(priority: .userInitiated) {
            await self.performPreWarming(
                recoveryTrackingService: recoveryTrackingService,
                focusBlockManager: focusBlockManager
            )
            let duration = Date().timeIntervalSince(startTime) * 1000
            AppLogger.success("⚡ [PREWARM] Pre-warming complete in \(String(format: "%.1f", duration))ms", category: .performance)
        }
    }
    
    private func performPreWarming(
        recoveryTrackingService: RecoveryTrackingService?,
        focusBlockManager: FocusBlockManager?
    ) async {
        // 1. Pre-load MealDataService (triggers UserDefaults decode)
        // This is the most expensive operation on first access
        let mealServiceStart = Date()
        _ = MealDataService.shared
        let mealServiceTime = Date().timeIntervalSince(mealServiceStart) * 1000
        AppLogger.debug("⚡ [PREWARM] MealDataService loaded in \(String(format: "%.1f", mealServiceTime))ms", category: .performance)
        
        // 2. Pre-load HealthKit sleep debt (if available)
        let healthKitStart = Date()
        _ = HealthKitManager.shared.sleepDebt
        let healthKitTime = Date().timeIntervalSince(healthKitStart) * 1000
        AppLogger.debug("⚡ [PREWARM] HealthKit sleep debt loaded in \(String(format: "%.1f", healthKitTime))ms", category: .performance)
        
        // 3. Pre-load energy profiles (if not already loaded)
        let profileStart = Date()
        _ = EnergyDataManager.shared
        let profileTime = Date().timeIntervalSince(profileStart) * 1000
        AppLogger.debug("⚡ [PREWARM] EnergyDataManager loaded in \(String(format: "%.1f", profileTime))ms", category: .performance)
        
        // 3.5. Pre-load light exposure data (critical for cross-talk calculations)
        // This ensures light exposure is ready before first energy calculation
        let lightStart = Date()
        do {
            let today = Calendar.current.startOfDay(for: Date())
            _ = try await LightExposureStorageManager.shared.getOrEstimateRecord(for: today)
            let lightTime = Date().timeIntervalSince(lightStart) * 1000
            AppLogger.debug("⚡ [PREWARM] Light exposure data loaded in \(String(format: "%.1f", lightTime))ms", category: .performance)
        } catch {
            let lightTime = Date().timeIntervalSince(lightStart) * 1000
            AppLogger.debug("⚡ [PREWARM] Light exposure estimation in progress (will retry): \(error.localizedDescription) in \(String(format: "%.1f", lightTime))ms", category: .performance)
        }
        
        // 4. Initialize AppStateStore with fallback estimate (so UI doesn't show 0.00)
        // Use TCM-based estimate or historical data if available
        let fallbackStart = Date()
        await MainActor.run {
            let hour = Calendar.current.component(.hour, from: Date())
            let fallbackScore = self.getFallbackEnergyScore(for: hour)
            AppStateStore.shared.updateEnergyState { state in
                // Only set fallback if we don't have a valid cached value
                if state.currentEnergyScore == 0.0 && state.lastEnergyUpdate == .distantPast {
                    state.currentEnergyScore = fallbackScore
                    state.currentEnergyPercentage = EnergyScoringEngine.convertEnergyScoreToPercentage(fallbackScore)
                    AppLogger.debug("⚡ [PREWARM] Set fallback energy score: \(String(format: "%.2f", fallbackScore))", category: .performance)
                }
            }
        }
        let fallbackTime = Date().timeIntervalSince(fallbackStart) * 1000
        AppLogger.debug("⚡ [PREWARM] Fallback energy score set in \(String(format: "%.1f", fallbackTime))ms", category: .performance)
        
        // 5. Pre-calculate energy score in background (warms cache)
        // This ensures the cache is populated so UI gets instant result
        // Use the shared service to ensure cache consistency
        let calculationStart = Date()
        do {
            // Use the shared performance-optimized service
            // This will populate the cache that the UI reads from
            let score = await PerformanceOptimizedUnifiedEnergyService.shared.getCurrentEnergyScore(
                at: Date(),
                energyDisplayMode: true
            )
            let calculationTime = Date().timeIntervalSince(calculationStart) * 1000
            AppLogger.success("⚡ [PREWARM] Energy calculation cached: \(String(format: "%.2f", score)) in \(String(format: "%.1f", calculationTime))ms", category: .performance)
            
            // ✅ FIX: Post notification so components know to refresh when pre-warmer completes
            // This ensures UI updates even if HomeView.onAppear calculation hasn't run yet
            await MainActor.run {
                NotificationCenter.default.post(name: .energyStateUpdated, object: nil)
                AppLogger.debug("⚡ [PREWARM] Posted .energyStateUpdated notification", category: .performance)
            }
        } catch {
            let calculationTime = Date().timeIntervalSince(calculationStart) * 1000
            AppLogger.debug("⚡ [PREWARM] Energy calculation failed (expected if no data): \(error.localizedDescription) in \(String(format: "%.1f", calculationTime))ms", category: .performance)
        }
    }
    
    /// Get fallback energy score using TCM estimate or historical data
    private func getFallbackEnergyScore(for hour: Int) -> Double {
        // Try to get historical data first
        let historicalManager = HistoricalEnergyScoreManager.shared
        let today = Calendar.current.startOfDay(for: Date())
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) ?? today
        
        // Try yesterday's score at same hour
        if let yesterdayScores = historicalManager.getScores(for: yesterday).first(where: { $0.hour == hour }) {
            AppLogger.debug("⚡ [PREWARM] Using historical energy score from yesterday: \(String(format: "%.2f", yesterdayScores.energyScore))", category: .performance)
            return yesterdayScores.energyScore
        }
        
        // Fall back to TCM-based estimate
        let tcmScore: Double
        switch hour {
        case 6...8:   tcmScore = 4.5  // Stomach time - rising energy
        case 9...11:  tcmScore = 5.5  // Spleen time - peak digestion
        case 12...14: tcmScore = 5.0  // Heart time - peak energy
        case 15...17: tcmScore = 4.0  // Bladder time - afternoon dip
        case 18...20: tcmScore = 3.5  // Kidney time - evening decline
        case 21...23: tcmScore = 2.5  // Pericardium time - wind down
        default:      tcmScore = 3.0  // Default estimate
        }
        
        AppLogger.debug("⚡ [PREWARM] Using TCM fallback estimate: \(String(format: "%.2f", tcmScore))", category: .performance)
        return tcmScore
    }
    
    /// Reset pre-warming flag (for testing)
    func reset() {
        preWarmLock.lock()
        defer { preWarmLock.unlock() }
        hasPreWarmed = false
    }
}

