import Foundation
import UIKit

// MARK: - Hourly Energy Storage Service
/// Service that stores energy scores at the top of each hour as a backup
/// Works alongside the existing on-change storage in PerformanceOptimizedUnifiedEnergyService
class HourlyEnergyStorageService {
    static let shared = HourlyEnergyStorageService()
    
    private var hourlyTimer: Timer?
    private let queue = DispatchQueue(label: "com.circadianoptimizer.hourlyEnergyStorage", qos: .utility)
    
    private init() {
        setupHourlyTimer()
        
        // Listen for app lifecycle events to reschedule timer if needed
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
    }
    
    deinit {
        stopTimer()
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Timer Setup
    
    private func setupHourlyTimer() {
        stopTimer() // Stop any existing timer
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        
        // Calculate next hour boundary
        guard let nextHour = calendar.date(bySettingHour: currentHour + 1, minute: 0, second: 0, of: now) else {
            AppLogger.error("Failed to calculate next hour for hourly storage", category: .energy)
            return
        }
        
        let timeUntilNextHour = nextHour.timeIntervalSince(now)
        
        AppLogger.info("⏰ Hourly storage timer scheduled: next trigger in \(String(format: "%.1f", timeUntilNextHour/60)) minutes at \(formatTime(nextHour))", category: .energy)
        
        // Schedule initial timer to fire at next hour
        DispatchQueue.main.async { [weak self] in
            self?.hourlyTimer = Timer.scheduledTimer(withTimeInterval: timeUntilNextHour, repeats: false) { [weak self] _ in
                self?.storeCurrentEnergyScore()
                // After first trigger, set up repeating hourly timer
                self?.setupRepeatingHourlyTimer()
            }
        }
    }
    
    private func setupRepeatingHourlyTimer() {
        stopTimer()
        
        // Schedule repeating timer that fires every hour
        DispatchQueue.main.async { [weak self] in
            self?.hourlyTimer = Timer.scheduledTimer(withTimeInterval: 3600.0, repeats: true) { [weak self] _ in
                self?.storeCurrentEnergyScore()
            }
            
            AppLogger.info("⏰ Hourly storage timer set to repeat every hour", category: .energy)
        }
    }
    
    private func stopTimer() {
        hourlyTimer?.invalidate()
        hourlyTimer = nil
    }
    
    // MARK: - Storage
    
    @objc private func storeCurrentEnergyScore() {
        queue.async { [weak self] in
            guard let self = self else { return }
            
            let now = Date()
            let calendar = Calendar.current
            let currentHour = calendar.component(.hour, from: now)
            let today = calendar.startOfDay(for: now)
            
            // Get current energy score from AppStateStore
            let currentScore = AppStateStore.shared.energyState.currentEnergyScore
            
            // Only store if we have a valid score (> 0)
            guard currentScore > 0 else {
                AppLogger.debug("⏰ Hourly storage skipped: invalid score (\(currentScore))", category: .energy)
                return
            }
            
            // ✅ ALWAYS use Scientific approach for historical data
            // Historical scores should always use Scientific method for consistency
            let method = "Scientific"
            
            let historicalScore = HistoricalEnergyScore(
                date: today,
                hour: currentHour,
                energyScore: currentScore,
                timestamp: now,
                calculationMethod: method
            )
            
            HistoricalEnergyScoreManager.shared.storeScore(historicalScore)
            AppLogger.info("💾 Hourly backup stored: hour \(currentHour), score \(String(format: "%.2f", currentScore))", category: .energy)
        }
    }
    
    // MARK: - App Lifecycle
    
    @objc private func applicationDidBecomeActive() {
        AppLogger.debug("🔄 App became active - rescheduling hourly storage timer", category: .energy)
        setupHourlyTimer()
    }
    
    @objc private func applicationWillResignActive() {
        // Timer will continue running in background, but we can log it
        AppLogger.debug("📱 App will resign active - hourly timer continues", category: .energy)
    }
    
    // MARK: - Helper
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

