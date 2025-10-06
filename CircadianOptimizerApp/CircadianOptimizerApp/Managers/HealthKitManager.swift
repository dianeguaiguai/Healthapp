import Foundation
import HealthKit
import SwiftUI

// MARK: - HealthKit Manager
// Handles HealthKit integration, permissions, and health data access

class HealthKitManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var isHealthKitAvailable = false
    @Published var authorizationStatus: HKAuthorizationStatus = .notDetermined

    // Last night's sleep data
    @Published var lastNightSleep: TimeInterval = 0
    @Published var lastNightActualSleep: TimeInterval = 0 // Actual sleep (excluding awake time)
    @Published var sleepQuality: String = "Unknown"
    @Published var lastNightBedtime: Date?
    @Published var todayWakeTime: Date? // Today's actual wake time from HealthKit
    @Published var sleepDebt: TimeInterval = 0

    // 7-day averages for comparison
    @Published var weekAverageSleep: TimeInterval = 0
    @Published var sleepTrend: SleepTrend = .neutral

    // HRV and recovery
    @Published var heartRateVariability: Double = 0
    @Published var morningHRV: Double = 0 // HRV from first hour after wake
    @Published var hrvBaseline: Double = 0 // 7-day average HRV
    @Published var recoveryScore: RecoveryScore = .unknown
    @Published var restingHeartRate: Double = 0

    enum SleepTrend {
        case better, neutral, worse
    }

    enum RecoveryScore {
        case excellent, good, fair, poor, unknown

        var color: Color {
            switch self {
            case .excellent: return .green
            case .good: return Color.emeraldGreen
            case .fair: return .orange
            case .poor: return .red
            case .unknown: return .gray
            }
        }

        var description: String {
            switch self {
            case .excellent: return "Excellent Recovery"
            case .good: return "Good Recovery"
            case .fair: return "Fair Recovery"
            case .poor: return "Poor Recovery - Consider Rest"
            case .unknown: return "No Recovery Data"
            }
        }
    }

    init() {
        isHealthKitAvailable = HKHealthStore.isHealthDataAvailable()
    }

    // Check if we have today's actual wake time
    var hasTodaysWakeTime: Bool {
        guard let wakeTime = todayWakeTime else { return false }
        return Calendar.current.isDateInToday(wakeTime)
    }

    // Get effective wake time (HealthKit override or manual preference)
    func getEffectiveWakeTime() -> Date {
        if hasTodaysWakeTime, let actualWakeTime = todayWakeTime {
            return actualWakeTime
        }
        return UserPreferencesManager.shared.wakeTime
    }

    // Calculate sleep debt in hours (for UI display)
    var sleepDebtHours: Double {
        return sleepDebt / AppConstants.Duration.oneHour
    }
    
    // MARK: - Testing/Development Methods
    
    /// Simulate sleep debt for testing purposes (only works in debug builds)
    func simulateSleepDebt(hours: Double) {
        #if DEBUG
        let targetSleep = AppConstants.Sleep.targetHours
        let simulatedActualSleep = targetSleep - (hours * AppConstants.Duration.oneHour)
        
        lastNightSleep = simulatedActualSleep
        lastNightActualSleep = simulatedActualSleep
        sleepDebt = max(0, targetSleep - simulatedActualSleep)
        
        // Update sleep quality based on simulated sleep
        if simulatedActualSleep >= 8.0 {
            sleepQuality = "Excellent"
        } else if simulatedActualSleep >= 7.0 {
            sleepQuality = "Good"
        } else if simulatedActualSleep >= 6.0 {
            sleepQuality = "Fair"
        } else if simulatedActualSleep >= 4.0 {
            sleepQuality = "Poor"
        } else {
            sleepQuality = "Very Poor"
        }
        
        AppLogger.info("Simulated sleep debt: \(hours) hours (actual sleep: \(simulatedActualSleep/AppConstants.Duration.oneHour) hours)", category: .health)
        #endif
    }
    
    /// Reset sleep debt simulation (only works in debug builds)
    func resetSleepSimulation() {
        #if DEBUG
        sleepDebt = 0
        lastNightSleep = AppConstants.Sleep.targetHours
        lastNightActualSleep = AppConstants.Sleep.targetHours
        sleepQuality = "Excellent"
        AppLogger.info("Reset sleep simulation to optimal sleep", category: .health)
        #endif
    }

    func requestHealthKitPermissions() {
        guard isHealthKitAvailable else {
            AppLogger.warning("HealthKit is not available on this device", category: .health)
            return
        }

        let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
        let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate)!
        let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!

        let typesToRead: Set<HKObjectType> = [
            sleepAnalysis,
            heartRateVariability,
            restingHeartRate,
            activeEnergyBurned
        ]

        healthStore.requestAuthorization(toShare: [], read: typesToRead) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.authorizationStatus = .sharingAuthorized
                    self?.loadHealthData()
                } else {
                    self?.authorizationStatus = .sharingDenied
                    AppLogger.error("HealthKit authorization failed: \(error?.localizedDescription ?? "Unknown error")", category: .health)
                }
            }
        }
    }

    func loadDataIfAuthorized() {
        if authorizationStatus == .sharingAuthorized {
            loadHealthData()
        }
    }

    private func loadHealthData() {
        loadSleepData()
        loadWeekAverageSleep()
        loadMorningHRV()
        loadHRVBaseline()
        loadRestingHeartRate()
    }

    private func loadSleepData() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let calendar = Calendar.current
        let now = Date()

        // Get last night's sleep: from yesterday's start to now
        let yesterdayStart = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: now)!)
        let predicate = HKQuery.predicateForSamples(withStart: yesterdayStart, end: now, options: .strictEndDate)

        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample], error == nil else {
                AppLogger.error("Error loading sleep data: \(error?.localizedDescription ?? "Unknown error")", category: .health)
                DispatchQueue.main.async {
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
                return
            }

            DispatchQueue.main.async {
                guard let self = self else { return }

                // Separate actual sleep from time in bed
                var actualSleepSamples: [HKCategorySample] = []
                var inBedSamples: [HKCategorySample] = []

                for sample in samples {
                    if #available(iOS 16.0, *) {
                        if sample.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue ||
                           sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue {
                            actualSleepSamples.append(sample)
                        } else if sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                            inBedSamples.append(sample)
                        }
                    } else {
                        if sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue {
                            actualSleepSamples.append(sample)
                        } else if sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                            inBedSamples.append(sample)
                        }
                    }
                }

                let allSleepSamples = actualSleepSamples + inBedSamples

                if !allSleepSamples.isEmpty {
                    AppLogger.info("Found \(allSleepSamples.count) sleep samples (actual: \(actualSleepSamples.count), in bed: \(inBedSamples.count))", category: .health)

                    // Calculate actual sleep time
                    let actualSleepTime = actualSleepSamples.reduce(0.0) { total, sample in
                        total + sample.endDate.timeIntervalSince(sample.startDate)
                    }

                    // Calculate total time in bed
                    let totalTimeInBed = allSleepSamples.reduce(0.0) { total, sample in
                        total + sample.endDate.timeIntervalSince(sample.startDate)
                    }

                    self.lastNightActualSleep = actualSleepTime
                    self.lastNightSleep = actualSleepTime > 0 ? actualSleepTime : totalTimeInBed

                    // Find bedtime and wake time from all samples
                    let sortedSamples = allSleepSamples.sorted { $0.startDate < $1.startDate }
                    self.lastNightBedtime = sortedSamples.first?.startDate

                    // Today's wake time is the last sleep sample's end date if it's today
                    if let lastSample = sortedSamples.last {
                        if calendar.isDateInToday(lastSample.endDate) {
                            self.todayWakeTime = lastSample.endDate
                            AppLogger.success("Today's wake time from HealthKit: \(DateFormatterCache.shortTime.string(from: lastSample.endDate))", category: .health)
                        }
                    }

                    // Calculate sleep debt
                    let targetSleep = AppConstants.Sleep.targetHours
                    self.sleepDebt = max(0, targetSleep - self.lastNightSleep)

                    // Determine sleep quality
                    let hoursSlept = self.lastNightSleep / AppConstants.Duration.oneHour
                    if hoursSlept >= 8.0 {
                        self.sleepQuality = "Excellent"
                    } else if hoursSlept >= 7.0 {
                        self.sleepQuality = "Good"
                    } else if hoursSlept >= 6.0 {
                        self.sleepQuality = "Fair"
                    } else if hoursSlept >= 4.0 {
                        self.sleepQuality = "Poor"
                    } else {
                        self.sleepQuality = "Very Poor"
                    }

                    AppLogger.success("Sleep data loaded: \(self.formatDuration(self.lastNightSleep)), Quality: \(self.sleepQuality)", category: .health)
                } else {
                    AppLogger.info("No sleep samples found for last night", category: .health)
                    self.sleepQuality = "No data"
                    self.sleepDebt = 0
                }
            }
        }

        healthStore.execute(query)
    }

    private func loadWeekAverageSleep() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let calendar = Calendar.current
        let now = Date()
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!

        let predicate = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample], error == nil else { return }

            DispatchQueue.main.async {
                guard let self = self else { return }

                // Filter for actual sleep samples
                let sleepSamples = samples.filter { sample in
                    if #available(iOS 16.0, *) {
                        return sample.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    } else {
                        return sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue
                    }
                }

                if !sleepSamples.isEmpty {
                    let totalSleep = sleepSamples.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                    self.weekAverageSleep = totalSleep / 7.0

                    // Determine sleep trend
                    if self.lastNightSleep > self.weekAverageSleep * 1.1 {
                        self.sleepTrend = .better
                    } else if self.lastNightSleep < self.weekAverageSleep * 0.9 {
                        self.sleepTrend = .worse
                    } else {
                        self.sleepTrend = .neutral
                    }

                    AppLogger.info("7-day average sleep: \(self.formatDuration(self.weekAverageSleep)), Trend: \(self.sleepTrend)", category: .health)
                }
            }
        }

        healthStore.execute(query)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(seconds)
    }

    private func loadMorningHRV() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let calendar = Calendar.current
        let now = Date()

        // Get HRV from first 2 hours after wake
        let effectiveWakeTime = getEffectiveWakeTime()
        let twoHoursAfterWake = calendar.date(byAdding: .hour, value: 2, to: effectiveWakeTime)!

        let predicate = HKQuery.predicateForSamples(withStart: effectiveWakeTime, end: min(twoHoursAfterWake, now), options: .strictEndDate)
        let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        let query = HKSampleQuery(sampleType: hrvType, predicate: predicate, limit: 1, sortDescriptors: [sortDescriptor]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                AppLogger.info("No morning HRV data available", category: .health)
                return
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.morningHRV = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
                self.heartRateVariability = self.morningHRV

                // Calculate recovery score based on HRV baseline
                if self.hrvBaseline > 0 {
                    let hrvRatio = self.morningHRV / self.hrvBaseline

                    if hrvRatio >= 1.1 {
                        self.recoveryScore = .excellent
                    } else if hrvRatio >= 0.95 {
                        self.recoveryScore = .good
                    } else if hrvRatio >= 0.85 {
                        self.recoveryScore = .fair
                    } else {
                        self.recoveryScore = .poor
                    }

                    AppLogger.success("Morning HRV: \(String(format: "%.1f", self.morningHRV))ms, Baseline: \(String(format: "%.1f", self.hrvBaseline))ms, Recovery: \(self.recoveryScore.description)", category: .health)
                }
            }
        }

        healthStore.execute(query)
    }

    private func loadHRVBaseline() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let calendar = Calendar.current
        let now = Date()
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!

        let predicate = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictEndDate)

        let query = HKStatisticsQuery(quantityType: hrvType, quantitySamplePredicate: predicate, options: .discreteAverage) { [weak self] _, statistics, error in
            guard let average = statistics?.averageQuantity(), error == nil else {
                AppLogger.info("No HRV baseline data available", category: .health)
                return
            }

            DispatchQueue.main.async {
                self?.hrvBaseline = average.doubleValue(for: HKUnit.secondUnit(with: .milli))
                AppLogger.info("7-day HRV baseline: \(String(format: "%.1f", self?.hrvBaseline ?? 0))ms", category: .health)
            }
        }

        healthStore.execute(query)
    }

    private func loadRestingHeartRate() {
        guard let rhrType = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: rhrType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                AppLogger.warning("Error loading resting heart rate: \(error?.localizedDescription ?? "No data available")", category: .health)
                return
            }

            DispatchQueue.main.async {
                self?.restingHeartRate = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
            }
        }

        healthStore.execute(query)
    }
}
