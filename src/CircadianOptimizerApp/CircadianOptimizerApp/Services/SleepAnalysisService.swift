import Foundation

// MARK: - Sleep Analysis Service

/// Service for analyzing sleep data and patterns
/// Connected to HealthKitManager for real sleep data
class SleepAnalysisService: ObservableObject {
    static let shared = SleepAnalysisService()

    // MARK: - Dependencies
    private let healthKitManager: HealthKitManager

    private init() {
        self.healthKitManager = HealthKitManager.shared
    }

    /// Get sleep data for a specific date
    func getSleepData(for date: Date) async throws -> CircadianSleepData? {
        let calendar = Calendar.current
        let isToday = calendar.isDate(date, inSameDayAs: Date())
        let isYesterday = calendar.isDate(date, inSameDayAs: Date().addingTimeInterval(-24*3600))

        // For today/yesterday, use live HealthKit data
        if isToday || isYesterday {
            return await getLiveHealthKitSleepData(for: date)
        }

        // For other dates, we'd need to query historical HealthKit data
        // For now, return nil for unsupported dates
        AppLogger.debug("[SLEEP_ANALYSIS] Historical sleep data not yet implemented for date: \(date)", category: .health)
        return nil
    }

    /// Get sleep pattern for date range
    func getSleepPattern(from startDate: Date, to endDate: Date) async throws -> [CircadianSleepData] {
        var sleepData: [CircadianSleepData] = []
        let calendar = Calendar.current

        var currentDate = calendar.startOfDay(for: startDate)
        let endDay = calendar.startOfDay(for: endDate)

        while currentDate <= endDay {
            if let sleep = try await getSleepData(for: currentDate) {
                sleepData.append(sleep)
            }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }

        AppLogger.info("[SLEEP_ANALYSIS] Retrieved \(sleepData.count) sleep records from \(startDate) to \(endDate)", category: .health)
        return sleepData
    }

    /// Get current sleep efficiency from HealthKit
    func getCurrentSleepEfficiency() -> Double {
        return healthKitManager.sleepEfficiency
    }

    /// Get last night's sleep duration from HealthKit
    func getLastNightSleepDuration() -> TimeInterval {
        return healthKitManager.lastNightSleep
    }

    /// Get current sleep debt from HealthKit
    func getCurrentSleepDebt() -> TimeInterval {
        return healthKitManager.sleepDebt
    }

    /// Get sleep trend from HealthKit
    func getCurrentSleepTrend() -> String {
        switch healthKitManager.sleepTrend {
        case .better: return "Improving"
        case .neutral: return "Stable"
        case .worse: return "Declining"
        }
    }

    /// Check if HealthKit sleep data is available
    func hasHealthKitSleepAccess() async -> Bool {
        return await healthKitManager.hasActualSleepDataAccess()
    }

    // MARK: - Private Methods

    private func getLiveHealthKitSleepData(for date: Date) async -> CircadianSleepData? {
        // Check if we have HealthKit access
        guard await hasHealthKitSleepAccess() else {
            AppLogger.warning("[SLEEP_ANALYSIS] No HealthKit access for sleep data", category: .health)
            return nil
        }

        // Use current HealthKit data
        let bedtime = healthKitManager.lastNightBedtime
        let wakeTime = healthKitManager.todayWakeTime
        let efficiency = healthKitManager.sleepEfficiency
        let duration = healthKitManager.lastNightSleep

        // Prefer real staged data (Apple Watch); fall back to efficiency-based estimate.
        let deepSleepPercentage: Double?
        let remSleepPercentage: Double?
        if healthKitManager.deepSleepDuration > 0 {
            // Real staged data available
            deepSleepPercentage = healthKitManager.deepSleepPercent
            remSleepPercentage  = healthKitManager.remSleepDuration > 0 ? healthKitManager.remSleepPercent : nil
        } else if efficiency > 0 {
            // No staging — estimate deep from efficiency; REM unknown
            deepSleepPercentage = estimateDeepSleepPercentage(efficiency: efficiency)
            remSleepPercentage  = nil
        } else {
            deepSleepPercentage = nil
            remSleepPercentage  = nil
        }

        // Only return data if we have at least basic sleep timing
        guard bedtime != nil || wakeTime != nil || duration > 0 else {
            AppLogger.debug("[SLEEP_ANALYSIS] Insufficient sleep data from HealthKit for \(date)", category: .health)
            return nil
        }

        AppLogger.info("[SLEEP_ANALYSIS] Retrieved HealthKit sleep data - Duration: \(duration/3600)h, Efficiency: \(String(format: "%.1f", efficiency*100))%, deep=\(deepSleepPercentage.map { String(format: "%.1f", $0 * 100) + "%" } ?? "est"), rem=\(remSleepPercentage.map { String(format: "%.1f", $0 * 100) + "%" } ?? "n/a")", category: .health)

        return CircadianSleepData(
            bedtime: bedtime,
            wakeTime: wakeTime,
            efficiency: efficiency > 0 ? efficiency : nil,
            deepSleepPercentage: deepSleepPercentage,
            remSleepPercentage: remSleepPercentage,
            duration: duration > 0 ? duration : nil
        )
    }

    /// Estimate deep sleep percentage based on sleep efficiency
    /// This is an approximation since HealthKit doesn't provide sleep stages
    private func estimateDeepSleepPercentage(efficiency: Double) -> Double {
        // Research suggests deep sleep is typically 13-23% of total sleep
        // Higher efficiency often correlates with better deep sleep
        let baseDeepSleep = 0.15 // 15% baseline
        let efficiencyBonus = (efficiency - 0.7) * 0.1 // Bonus for high efficiency
        let estimated = max(0.10, min(0.25, baseDeepSleep + efficiencyBonus))

        AppLogger.debug("[SLEEP_ANALYSIS] Estimated deep sleep: \(String(format: "%.1f", estimated*100))% (efficiency: \(String(format: "%.1f", efficiency*100))%)", category: .health)
        return estimated
    }
}