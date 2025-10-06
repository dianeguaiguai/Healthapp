import Foundation
import HealthKit
import SwiftUI

// MARK: - HealthKit Manager
// Handles HealthKit integration, permissions, and health data access

class HealthKitManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var isHealthKitAvailable = false
    @Published var authorizationStatus: HKAuthorizationStatus = .notDetermined
    @Published var lastNightSleep: TimeInterval = 0
    @Published var sleepQuality: String = "Unknown"
    @Published var bedtime: Date?
    @Published var wakeTime: Date?
    @Published var heartRateVariability: Double = 0
    @Published var restingHeartRate: Double = 0
    @Published var sleepDebt: TimeInterval = 0

    init() {
        isHealthKitAvailable = HKHealthStore.isHealthDataAvailable()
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
        loadHeartRateVariability()
        loadRestingHeartRate()
    }

    private func loadSleepData() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -7, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { [weak self] _, samples, error in
            guard let samples = samples as? [HKCategorySample], error == nil else {
                AppLogger.error("Error loading sleep data: \(error?.localizedDescription ?? "Unknown error")", category: .health)
                DispatchQueue.main.async {
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
                return
            }

            DispatchQueue.main.async {
                let sleepSamples = samples.filter { sample in
                    if #available(iOS 16.0, *) {
                        return sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    } else {
                        return sample.value == HKCategoryValueSleepAnalysis.inBed.rawValue ||
                               sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue
                    }
                }

                if !sleepSamples.isEmpty {
                    AppLogger.info("Found \(sleepSamples.count) sleep samples", category: .health)
                    let totalSleep = sleepSamples.reduce(0) { total, sample in
                        total + sample.endDate.timeIntervalSince(sample.startDate)
                    }
                    self?.lastNightSleep = totalSleep
                    self?.bedtime = sleepSamples.first?.startDate
                    self?.wakeTime = sleepSamples.last?.endDate

                    // Calculate sleep debt (assuming 8 hours target)
                    self?.sleepDebt = max(0, AppConstants.Sleep.targetHours - totalSleep)

                    // Determine sleep quality
                    if totalSleep >= AppConstants.Sleep.optimalHours {
                        self?.sleepQuality = "Good"
                    } else if totalSleep >= AppConstants.Sleep.minimumHours {
                        self?.sleepQuality = "Fair"
                    } else {
                        self?.sleepQuality = "Poor"
                    }

                    AppLogger.success("Sleep data loaded: \(self?.formatDuration(totalSleep) ?? "0h 0m"), Quality: \(self?.sleepQuality ?? "Unknown")", category: .health)
                } else {
                    AppLogger.info("No sleep samples found in last 7 days", category: .health)
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
            }
        }

        healthStore.execute(query)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        return FormattingHelpers.formatDuration(seconds)
    }

    private func loadHeartRateVariability() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: hrvType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                AppLogger.warning("Error loading HRV data: \(error?.localizedDescription ?? "No data available")", category: .health)
                return
            }

            DispatchQueue.main.async {
                self?.heartRateVariability = sample.quantity.doubleValue(for: HKUnit.secondUnit(with: .milli))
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
