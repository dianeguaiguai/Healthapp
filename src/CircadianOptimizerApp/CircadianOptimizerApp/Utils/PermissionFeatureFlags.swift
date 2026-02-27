import Foundation
import SwiftUI

// MARK: - Permission Feature Flags
/// Comprehensive feature flag system for permission system rollback capability
class PermissionFeatureFlags: ObservableObject {
    static let shared = PermissionFeatureFlags()

    // MARK: - Master Feature Flags
    @AppStorage("useNewPermissionSystem") var useNewPermissionSystem = false
    @AppStorage("enablePermissionGate") var enablePermissionGate = false
    @AppStorage("enableStrictPermissionValidation") var enableStrictValidation = false

    // MARK: - Component-Level Feature Flags
    @AppStorage("enableNewOnboardingFlow") var enableNewOnboardingFlow = false
    @AppStorage("enableNewProfileSettingsFlow") var enableNewProfileSettingsFlow = false
    @AppStorage("enableUnifiedPermissionPrompts") var enableUnifiedPermissionPrompts = false

    // MARK: - Permission Type Feature Flags
    @AppStorage("enableNewHealthKitFlow") var enableNewHealthKitFlow = false
    @AppStorage("enableNewCalendarFlow") var enableNewCalendarFlow = false
    @AppStorage("enableNewLocationFlow") var enableNewLocationFlow = false
    @AppStorage("enableNewNotificationFlow") var enableNewNotificationFlow = false

    // MARK: - File-Level Migration Flags
    @AppStorage("migratedSleepQualityCard") var migratedSleepQualityCard = false
    @AppStorage("migratedPrivacyToggleCard") var migratedPrivacyToggleCard = false
    @AppStorage("migratedSettingsModal") var migratedSettingsModal = false
    @AppStorage("migratedNotificationSettingsSheet") var migratedNotificationSettingsSheet = false
    @AppStorage("migratedMainAppView") var migratedMainAppView = false
    @AppStorage("migratedSleepScheduleStepView") var migratedSleepScheduleStepView = false

    // MARK: - Manager-Level Feature Flags
    @AppStorage("enableNewHealthKitManager") var enableNewHealthKitManager = false
    @AppStorage("enableNewCalendarManager") var enableNewCalendarManager = false
    @AppStorage("enableNewLocationManager") var enableNewLocationManager = false
    @AppStorage("enableNewNotificationManager") var enableNewNotificationManager = false

    // MARK: - Debugging & Monitoring Flags
    @AppStorage("enablePermissionLogging") var enablePermissionLogging = true
    @AppStorage("enablePermissionAnalytics") var enablePermissionAnalytics = false
    @AppStorage("enablePermissionRequestBlocking") var enablePermissionRequestBlocking = false
    @AppStorage("enablePermissionAuditTrail") var enablePermissionAuditTrail = true

    // MARK: - Advanced Feature Flags
    @AppStorage("enablePermissionRequestQueuing") var enablePermissionRequestQueuing = false
    @AppStorage("enableSmartPermissionPrompts") var enableSmartPermissionPrompts = false
    @AppStorage("enablePermissionRetryMechanism") var enablePermissionRetryMechanism = false
    @AppStorage("enablePermissionCoaching") var enablePermissionCoaching = false

    // MARK: - Rollout Percentage (for gradual deployment)
    @AppStorage("permissionSystemRolloutPercentage") var rolloutPercentage: Int = 0 // 0-100

    private init() {
        setupDefaultConfiguration()
        logCurrentConfiguration()
    }

    // MARK: - Feature Flag Control Methods

    /// Enable the new permission system for a specific percentage of users
    func enableForPercentage(_ percentage: Int) {
        guard percentage >= 0 && percentage <= 100 else {
            AppLogger.error("[FEATURE_FLAGS] Invalid rollout percentage: \(percentage). Must be 0-100.", category: .general)
            return
        }

        rolloutPercentage = percentage

        // Enable core flags if rollout percentage > 0
        if percentage > 0 {
            useNewPermissionSystem = true
            enablePermissionGate = true
        } else {
            // Complete rollback
            rollbackAllFlags()
        }

        AppLogger.info("[FEATURE_FLAGS] Permission system rollout set to \(percentage)%", category: .general)
    }

    /// Check if new permission system should be used for current user
    func shouldUseNewPermissionSystem() -> Bool {
        guard useNewPermissionSystem else { return false }

        // For now, simple percentage-based rollout
        // In production, could use user ID hash for consistent experience
        let randomValue = Int.random(in: 0...100)
        return randomValue <= rolloutPercentage
    }

    /// Enable all permission system features (for testing)
    func enableAllFeatures() {
        useNewPermissionSystem = true
        enablePermissionGate = true
        enableStrictValidation = true

        enableNewOnboardingFlow = true
        enableNewProfileSettingsFlow = true
        enableUnifiedPermissionPrompts = true

        enableNewHealthKitFlow = true
        enableNewCalendarFlow = true
        enableNewLocationFlow = true
        enableNewNotificationFlow = true

        rolloutPercentage = 100

        AppLogger.info("[FEATURE_FLAGS] All permission system features enabled", category: .general)
    }

    /// Disable all permission system features (emergency rollback)
    func rollbackAllFlags() {
        useNewPermissionSystem = false
        enablePermissionGate = false
        enableStrictValidation = false

        enableNewOnboardingFlow = false
        enableNewProfileSettingsFlow = false
        enableUnifiedPermissionPrompts = false

        enableNewHealthKitFlow = false
        enableNewCalendarFlow = false
        enableNewLocationFlow = false
        enableNewNotificationFlow = false

        // Keep migration flags as they are (don't un-migrate)
        // Keep debugging flags as they are

        rolloutPercentage = 0

        AppLogger.warning("[FEATURE_FLAGS] All permission system features rolled back", category: .general)
    }

    /// Enable features incrementally (for safe rollout)
    func enableIncremental(phase: Int) {
        switch phase {
        case 1:
            // Phase 1: Core infrastructure only
            useNewPermissionSystem = true
            enablePermissionGate = true
            enablePermissionLogging = true
            enablePermissionAuditTrail = true

        case 2:
            // Phase 2: Add unified prompts
            enableUnifiedPermissionPrompts = true
            enablePermissionRequestQueuing = true

        case 3:
            // Phase 3: Enable file migrations
            enableNewOnboardingFlow = true
            enableNewProfileSettingsFlow = true

        case 4:
            // Phase 4: Manager updates
            enableNewHealthKitManager = true
            enableNewCalendarManager = true
            enableNewLocationManager = true
            enableNewNotificationManager = true

        case 5:
            // Phase 5: Advanced features
            enableSmartPermissionPrompts = true
            enablePermissionRetryMechanism = true
            enablePermissionCoaching = true
            enableStrictValidation = true

        default:
            AppLogger.error("[FEATURE_FLAGS] Invalid phase: \(phase). Must be 1-5.", category: .general)
            return
        }

        AppLogger.info("[FEATURE_FLAGS] Enabled features for phase \(phase)", category: .general)
    }

    // MARK: - Migration Control

    /// Mark a file as migrated to new permission system
    func markFileMigrated(_ fileName: String) {
        switch fileName.lowercased() {
        case "sleepqualitycard":
            migratedSleepQualityCard = true
        case "privacytogglecard":
            migratedPrivacyToggleCard = true
        case "settingsmodal":
            migratedSettingsModal = true
        case "notificationsettingssheet":
            migratedNotificationSettingsSheet = true
        case "mainappview":
            migratedMainAppView = true
        case "sleepschedulestepview":
            migratedSleepScheduleStepView = true
        default:
            AppLogger.warning("[FEATURE_FLAGS] Unknown file for migration tracking: \(fileName)", category: .general)
        }

        AppLogger.success("[FEATURE_FLAGS] Marked \(fileName) as migrated", category: .general)
    }

    /// Check if a specific file has been migrated
    func isFileMigrated(_ fileName: String) -> Bool {
        switch fileName.lowercased() {
        case "sleepqualitycard":
            return migratedSleepQualityCard
        case "privacytogglecard":
            return migratedPrivacyToggleCard
        case "settingsmodal":
            return migratedSettingsModal
        case "notificationsettingssheet":
            return migratedNotificationSettingsSheet
        case "mainappview":
            return migratedMainAppView
        case "sleepschedulestepview":
            return migratedSleepScheduleStepView
        default:
            return false
        }
    }

    // MARK: - Monitoring & Analytics

    /// Get current feature flag status for debugging
    func getCurrentConfiguration() -> [String: Any] {
        return [
            "useNewPermissionSystem": useNewPermissionSystem,
            "enablePermissionGate": enablePermissionGate,
            "enableStrictValidation": enableStrictValidation,
            "rolloutPercentage": rolloutPercentage,
            "migratedFiles": getMigratedFilesCount(),
            "enabledFeatures": getEnabledFeaturesCount()
        ]
    }

    private func getMigratedFilesCount() -> Int {
        let migrations = [
            migratedSleepQualityCard,
            migratedPrivacyToggleCard,
            migratedSettingsModal,
            migratedNotificationSettingsSheet,
            migratedMainAppView,
            migratedSleepScheduleStepView
        ]
        return migrations.filter { $0 }.count
    }

    private func getEnabledFeaturesCount() -> Int {
        let features = [
            useNewPermissionSystem,
            enablePermissionGate,
            enableNewOnboardingFlow,
            enableNewProfileSettingsFlow,
            enableUnifiedPermissionPrompts,
            enableNewHealthKitFlow,
            enableNewCalendarFlow,
            enableNewLocationFlow,
            enableNewNotificationFlow
        ]
        return features.filter { $0 }.count
    }

    // MARK: - Setup & Configuration

    private func setupDefaultConfiguration() {
        // Set safe defaults for new installations
        if !UserDefaults.standard.bool(forKey: "permissionFeatureFlagsInitialized") {
            // First-time setup - everything disabled by default
            rollbackAllFlags()

            // Enable basic logging for debugging
            enablePermissionLogging = true
            enablePermissionAuditTrail = true

            UserDefaults.standard.set(true, forKey: "permissionFeatureFlagsInitialized")
            AppLogger.info("[FEATURE_FLAGS] Initialized with default configuration", category: .general)
        }
    }

    private func logCurrentConfiguration() {
        let config = getCurrentConfiguration()
        AppLogger.info("[FEATURE_FLAGS] Current configuration: \(config)", category: .general)
    }

    // MARK: - Emergency Controls

    /// Emergency stop - immediately disable all new features
    func emergencyStop() {
        rollbackAllFlags()

        // Also disable debugging to reduce overhead
        enablePermissionLogging = false
        enablePermissionAnalytics = false
        enablePermissionAuditTrail = false

        AppLogger.error("[FEATURE_FLAGS] 🚨 EMERGENCY STOP - All new permission features disabled", category: .general)
    }

    /// Check if emergency mode is active
    func isEmergencyMode() -> Bool {
        return !useNewPermissionSystem && rolloutPercentage == 0
    }

    #if DEBUG
    /// Debug method to test all flag combinations
    func testAllCombinations() {
        AppLogger.debug("[FEATURE_FLAGS] Testing all flag combinations...", category: .general)

        // Test incremental phases
        for phase in 1...5 {
            enableIncremental(phase: phase)
            AppLogger.debug("[FEATURE_FLAGS] Phase \(phase) - Features enabled: \(getEnabledFeaturesCount())", category: .general)
        }

        // Test rollback
        rollbackAllFlags()
        AppLogger.debug("[FEATURE_FLAGS] Rollback - Features enabled: \(getEnabledFeaturesCount())", category: .general)
    }
    #endif
}