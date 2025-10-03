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
            print("HealthKit is not available on this device")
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
                    print("HealthKit authorization failed: \(error?.localizedDescription ?? "Unknown error")")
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
                print("❤️ Error loading sleep data: \(error?.localizedDescription ?? "Unknown error")")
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
                    print("❤️ Found \(sleepSamples.count) sleep samples")
                    let totalSleep = sleepSamples.reduce(0) { total, sample in
                        total + sample.endDate.timeIntervalSince(sample.startDate)
                    }
                    self?.lastNightSleep = totalSleep
                    self?.bedtime = sleepSamples.first?.startDate
                    self?.wakeTime = sleepSamples.last?.endDate

                    // Calculate sleep debt (assuming 8 hours target)
                    let targetSleep: TimeInterval = 8 * 3600
                    self?.sleepDebt = max(0, targetSleep - totalSleep)

                    // Determine sleep quality
                    if totalSleep >= 7.5 * 3600 {
                        self?.sleepQuality = "Good"
                    } else if totalSleep >= 6 * 3600 {
                        self?.sleepQuality = "Fair"
                    } else {
                        self?.sleepQuality = "Poor"
                    }

                    print("❤️ Sleep data loaded: \(self?.formatDuration(totalSleep) ?? "0h 0m"), Quality: \(self?.sleepQuality ?? "Unknown")")
                } else {
                    print("❤️ No sleep samples found in last 7 days")
                    self?.sleepQuality = "No data"
                    self?.sleepDebt = 0
                }
            }
        }

        healthStore.execute(query)
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = Int(seconds) % 3600 / 60
        return "\(hours)h \(minutes)m"
    }

    private func loadHeartRateVariability() {
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }

        let now = Date()
        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
        let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)

        let query = HKSampleQuery(sampleType: hrvType, predicate: predicate, limit: 1, sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { [weak self] _, samples, error in
            guard let sample = samples?.first as? HKQuantitySample, error == nil else {
                print("Error loading HRV data: \(error?.localizedDescription ?? "No data available")")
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
                print("Error loading resting heart rate: \(error?.localizedDescription ?? "No data available")")
                return
            }

            DispatchQueue.main.async {
                self?.restingHeartRate = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: HKUnit.minute()))
            }
        }

        healthStore.execute(query)
    }
}
