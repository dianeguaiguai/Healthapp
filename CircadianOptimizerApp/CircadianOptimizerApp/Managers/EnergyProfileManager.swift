import Foundation
import SwiftUI

// MARK: - Energy Profile Manager

/// Manages energy profiles (general and activity-specific)
///
/// Responsibilities:
/// - Store and retrieve energy profiles by hour
/// - Manage activity-specific energy profiles
/// - Handle profile updates with feedback data
/// - Persist profiles to UserDefaults
/// - Smart mode baseline initialization
class EnergyProfileManager: ObservableObject {

    // MARK: - Published Properties

    @Published var energyProfiles: [Int: FocusBlockManager.EnergyProfile] = [:]
    @Published var activityEnergyProfiles: [FocusBlockManager.FocusBlockType: [Int: FocusBlockManager.EnergyProfile]] = [:]

    // MARK: - Private Properties

    private let energyProfilesKey = "energyProfiles.v1"
    private let activityEnergyProfilesKey = "activityEnergyProfiles.v1"

    // MARK: - Initialization

    init() {
        loadEnergyProfiles()
        loadActivityEnergyProfiles()
    }

    // MARK: - Profile Updates

    /// Update general energy profile with legacy energy level
    func updateEnergyProfile(for hour: Int, with energyLevel: Int) {
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateEnergyProfile(for: hour, with: dataPoint)
    }

    /// Update general energy profile with full feedback metadata
    func updateEnergyProfile(for hour: Int, with dataPoint: FeedbackDataPoint) {
        if energyProfiles[hour] == nil {
            energyProfiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
        }
        energyProfiles[hour]?.addFeedback(dataPoint)
        saveEnergyProfiles()
    }

    /// Update activity-specific energy profile with legacy energy level
    func updateActivityEnergyProfile(for activityType: FocusBlockManager.FocusBlockType, hour: Int, energyLevel: Int) {
        let dataPoint = FeedbackDataPoint(
            timestamp: Date(),
            energyScore: energyLevel,
            duration: nil,
            contextTags: [],
            performanceScore: nil,
            source: .focusBlock
        )

        updateActivityEnergyProfile(for: activityType, hour: hour, dataPoint: dataPoint)
    }

    /// Update activity-specific energy profile with full feedback metadata
    func updateActivityEnergyProfile(for activityType: FocusBlockManager.FocusBlockType, hour: Int, dataPoint: FeedbackDataPoint) {
        if activityEnergyProfiles[activityType] == nil {
            activityEnergyProfiles[activityType] = [:]
        }

        var profiles = activityEnergyProfiles[activityType] ?? [:]
        if profiles[hour] == nil {
            profiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
        }
        profiles[hour]?.addFeedback(dataPoint)
        activityEnergyProfiles[activityType] = profiles
        saveActivityEnergyProfiles()
    }

    // MARK: - Smart Mode Baseline Initialization

    /// Initialize smart mode baseline from user's onboarding preferences
    func initializeSmartModeBaseline() {
        let prefs = UserPreferencesManager.shared

        // Check if already initialized
        guard !UserDefaults.standard.bool(forKey: UserPreferencesManager.Keys.smartModeInitialized) else {
            AppLogger.debug("Smart Mode already initialized", category: .energy)
            return
        }

        AppLogger.info("Initializing Smart Mode baseline from onboarding data", category: .energy)

        // Initialize activity-specific profiles based on onboarding data
        for focusType in FocusBlockManager.FocusBlockType.allCases {
            if activityEnergyProfiles[focusType] == nil {
                activityEnergyProfiles[focusType] = [:]
            }

            // Set high energy scores for peak hours
            for hour in prefs.personalEnergyPeaks {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 5)
            }

            // Set low energy scores for sluggish hours
            for hour in prefs.personalEnergySlugs {
                guard var profiles = activityEnergyProfiles[focusType] else { continue }
                if profiles[hour] == nil {
                    profiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
                    activityEnergyProfiles[focusType] = profiles
                }
                activityEnergyProfiles[focusType]?[hour]?.addFeedback(score: 2)
            }
        }

        // Initialize general energy profiles
        for hour in prefs.personalEnergyPeaks {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 5)
        }

        for hour in prefs.personalEnergySlugs {
            if energyProfiles[hour] == nil {
                energyProfiles[hour] = FocusBlockManager.EnergyProfile(hour: hour)
            }
            energyProfiles[hour]?.addFeedback(score: 2)
        }

        // Save initialized profiles
        saveEnergyProfiles()
        saveActivityEnergyProfiles()

        // Mark as initialized
        UserDefaults.standard.set(true, forKey: UserPreferencesManager.Keys.smartModeInitialized)

        AppLogger.success("Smart Mode baseline initialized with user's energy patterns", category: .energy)
    }

    // MARK: - Persistence

    private func loadEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: energyProfilesKey) else {
            AppLogger.debug("No stored energy profiles found", category: .energy)
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            energyProfiles = try decoder.decode([Int: FocusBlockManager.EnergyProfile].self, from: data)
            AppLogger.info("Loaded \(energyProfiles.count) energy profiles", category: .energy)
        } catch {
            AppLogger.error("Error loading energy profiles: \(error)", category: .energy)
            energyProfiles = [:]
        }
    }

    private func saveEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(energyProfiles)
            UserDefaults.standard.set(data, forKey: energyProfilesKey)
            AppLogger.debug("Saved \(energyProfiles.count) energy profiles", category: .energy)
        } catch {
            AppLogger.error("Error saving energy profiles: \(error)", category: .energy)
        }
    }

    private func loadActivityEnergyProfiles() {
        guard let data = UserDefaults.standard.data(forKey: activityEnergyProfilesKey) else {
            AppLogger.debug("No stored activity energy profiles found", category: .energy)
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            activityEnergyProfiles = try decoder.decode([FocusBlockManager.FocusBlockType: [Int: FocusBlockManager.EnergyProfile]].self, from: data)
            AppLogger.info("Loaded activity profiles for \(activityEnergyProfiles.count) activity types", category: .energy)
        } catch {
            AppLogger.error("Error loading activity energy profiles: \(error)", category: .energy)
            activityEnergyProfiles = [:]
        }
    }

    private func saveActivityEnergyProfiles() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(activityEnergyProfiles)
            UserDefaults.standard.set(data, forKey: activityEnergyProfilesKey)
            AppLogger.debug("Saved activity profiles for \(activityEnergyProfiles.count) activity types", category: .energy)
        } catch {
            AppLogger.error("Error saving activity energy profiles: \(error)", category: .energy)
        }
    }

    // MARK: - Debug / Reset

    /// Reset all energy profiles (for testing or simulator resets)
    /// WARNING: This will clear all user feedback data
    func resetAllProfiles() {
        energyProfiles = [:]
        activityEnergyProfiles = [:]
        UserDefaults.standard.removeObject(forKey: energyProfilesKey)
        UserDefaults.standard.removeObject(forKey: activityEnergyProfilesKey)
        UserDefaults.standard.set(false, forKey: UserPreferencesManager.Keys.smartModeInitialized)
        AppLogger.info("All energy profiles cleared", category: .energy)
    }
}
