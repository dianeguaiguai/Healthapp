import Foundation
import UIKit
import Combine

// MARK: - Daily Energy Backfill Service
/// Service that runs at the end of each day to backfill all 24 hours of energy scores
/// Ensures complete historical data for accurate reconstruction
class DailyEnergyBackfillService {
    static let shared = DailyEnergyBackfillService()
    
    private var dayChangeSubscription: AnyCancellable?
    private let queue = DispatchQueue(label: "com.circadianoptimizer.dailyEnergyBackfill", qos: .utility)
    private let lastBackfillKey = "lastDailyEnergyBackfillDate"
    
    private init() {
        setupDayChangeListener()
    }
    
    deinit {
        dayChangeSubscription?.cancel()
    }
    
    // MARK: - Setup
    
    private func setupDayChangeListener() {
        // Subscribe to minute updates to detect day changes
        dayChangeSubscription = TimeUpdateService.shared.minutePublisher
            .sink { [weak self] _ in
                self?.checkAndBackfillIfNeeded()
            }
        
        // Also check when app becomes active
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        
        AppLogger.info("📅 Daily energy backfill service initialized", category: .energy)
    }
    
    @objc private func applicationDidBecomeActive() {
        checkAndBackfillIfNeeded()
    }
    
    // MARK: - Backfill Logic
    
    private func checkAndBackfillIfNeeded() {
        queue.async { [weak self] in
            guard let self = self else { return }
            
            let calendar = Calendar.current
            let now = Date()
            let today = calendar.startOfDay(for: now)
            
            // Check if we've already backfilled today
            let lastBackfillDate: Date
            if let savedDate = UserDefaults.standard.object(forKey: self.lastBackfillKey) as? Date {
                lastBackfillDate = calendar.startOfDay(for: savedDate)
            } else {
                lastBackfillDate = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            }
            
            // Check if we need to backfill yesterday (if day changed)
            if !calendar.isDate(lastBackfillDate, inSameDayAs: today) {
                // Day changed - backfill yesterday's data
                if let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
                    Task {
                        await self.backfillDay(yesterday)
                        await MainActor.run {
                            UserDefaults.standard.set(today, forKey: self.lastBackfillKey)
                        }
                    }
                }
            }
        }
    }
    
    /// Backfill all 24 hours for a specific day
    private func backfillDay(_ date: Date) async {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let historicalScores = HistoricalEnergyScoreManager.shared.getScores(for: dayStart)
        
        // Check which hours are missing
        var missingHours: [Int] = []
        for hour in 0..<24 {
            if historicalScores.first(where: { $0.hour == hour }) == nil {
                missingHours.append(hour)
            }
        }
        
        guard !missingHours.isEmpty else {
            AppLogger.debug("📅 [BACKFILL] All 24 hours already stored for \(dayStart)", category: .energy)
            return
        }
        
        AppLogger.info("📅 [BACKFILL] Backfilling \(missingHours.count) missing hours for \(dayStart)", category: .energy)
        
        // Get energy scoring engine
        let energyScoringEngine = await MainActor.run {
            EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
        }
        
        var backfilledCount = 0
        
        // Recalculate and store missing hours
        for hour in missingHours {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: dayStart) else {
                continue
            }
            
            // Use historical calculation context
            let context = EnergyCalculationContext.historical(at: hourDate)
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            
            // Store the calculated score
            let historicalScore = HistoricalEnergyScore(
                date: dayStart,
                hour: hour,
                energyScore: result.score,
                timestamp: hourDate,
                calculationMethod: "Scientific"
            )
            
            HistoricalEnergyScoreManager.shared.storeScore(historicalScore)
            backfilledCount += 1
        }
        
        AppLogger.info("✅ [BACKFILL] Backfilled \(backfilledCount) hours for \(dayStart)", category: .energy)
    }
    
    /// Manually trigger backfill for a specific date (for testing or recovery)
    func manualBackfill(for date: Date) async {
        await backfillDay(date)
    }
}






