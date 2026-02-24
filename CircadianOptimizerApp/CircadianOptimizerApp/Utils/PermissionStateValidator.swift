import Foundation
import SwiftUI
import HealthKit
import EventKit
import CoreLocation
import UserNotifications
import Combine

// MARK: - Permission State Validator
/// Validates consistency between PermissionManager and individual managers
/// Detects permission state conflicts and provides health checks
class PermissionStateValidator: ObservableObject {
    static let shared = PermissionStateValidator()

    // MARK: - Validation Results
    struct ValidationResult {
        let permissionType: PermissionGate.PermissionType
        let isConsistent: Bool
        let permissionManagerState: String
        let individualManagerState: String
        let conflict: ValidationConflict?
        let timestamp: Date
        let recommendation: String

        init(
            permissionType: PermissionGate.PermissionType,
            isConsistent: Bool,
            permissionManagerState: String,
            individualManagerState: String,
            conflict: ValidationConflict? = nil,
            recommendation: String = ""
        ) {
            self.permissionType = permissionType
            self.isConsistent = isConsistent
            self.permissionManagerState = permissionManagerState
            self.individualManagerState = individualManagerState
            self.conflict = conflict
            self.timestamp = Date()
            self.recommendation = recommendation
        }
    }

    enum ValidationConflict: String, CaseIterable {
        case stateInconsistency = "state_inconsistency"
        case enabledButNotAuthorized = "enabled_but_not_authorized"
        case authorizedButNotEnabled = "authorized_but_not_enabled"
        case iosStatusMismatch = "ios_status_mismatch"
        case dataAccessFailure = "data_access_failure"
        case managerNotResponding = "manager_not_responding"

        var displayName: String {
            switch self {
            case .stateInconsistency:
                return "State Inconsistency"
            case .enabledButNotAuthorized:
                return "Enabled But Not Authorized"
            case .authorizedButNotEnabled:
                return "Authorized But Not Enabled"
            case .iosStatusMismatch:
                return "iOS Status Mismatch"
            case .dataAccessFailure:
                return "Data Access Failure"
            case .managerNotResponding:
                return "Manager Not Responding"
            }
        }

        var severity: ValidationSeverity {
            switch self {
            case .stateInconsistency, .dataAccessFailure:
                return .critical
            case .enabledButNotAuthorized, .iosStatusMismatch:
                return .warning
            case .authorizedButNotEnabled, .managerNotResponding:
                return .info
            }
        }
    }

    enum ValidationSeverity: String, CaseIterable {
        case info = "info"
        case warning = "warning"
        case critical = "critical"

        var color: String {
            switch self {
            case .info:
                return "blue"
            case .warning:
                return "orange"
            case .critical:
                return "red"
            }
        }

        var icon: String {
            switch self {
            case .info:
                return "info.circle.fill"
            case .warning:
                return "exclamationmark.triangle.fill"
            case .critical:
                return "xmark.circle.fill"
            }
        }
    }

    // MARK: - State Management
    @Published private(set) var lastValidationResults: [ValidationResult] = []
    @Published private(set) var hasConflicts = false
    @Published private(set) var lastValidationTime: Date?
    @Published private(set) var isValidating = false

    private var validationTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Feature Flags
    @AppStorage("enablePermissionValidation") private var enableValidation = true
    @AppStorage("enableAutomaticValidation") private var enableAutomaticValidation = false
    @AppStorage("validationIntervalMinutes") private var validationIntervalMinutes = 5

    private init() {
        setupAutomaticValidation()
    }

    // MARK: - Main Validation Methods

    /// Perform comprehensive permission state validation
    func validateAllPermissions() async -> [ValidationResult] {
        guard enableValidation else {
            return []
        }

        isValidating = true
        defer { isValidating = false }

        AppLogger.info("[VALIDATOR] Starting comprehensive permission validation", category: .permissions)

        var results: [ValidationResult] = []

        // Validate each permission type
        for permissionType in PermissionGate.PermissionType.allCases {
            let result = await validatePermissionState(permissionType)
            results.append(result)
        }

        DispatchQueue.main.async {
            self.lastValidationResults = results
            self.hasConflicts = results.contains { !$0.isConsistent }
            self.lastValidationTime = Date()
        }

        // Log results
        logValidationResults(results)

        // Report to audit logger
        PermissionAuditLogger.shared.logEvent(
            .permissionStatusChanged,
            metadata: [
                "validationCompleted": "true",
                "conflictsDetected": String(hasConflicts),
                "resultsCount": String(results.count)
            ]
        )

        return results
    }

    /// Validate a specific permission type
    private func validatePermissionState(_ permissionType: PermissionGate.PermissionType) async -> ValidationResult {
        switch permissionType {
        case .healthKit:
            return await validateHealthKitState()
        case .calendar:
            return await validateCalendarState()
        case .location:
            return await validateLocationState()
        case .notifications:
            return await validateNotificationState()
        }
    }

    // MARK: - Individual Permission Validation

    private func validateHealthKitState() async -> ValidationResult {
        let permissionManager = PermissionManager.shared
        let healthKitManager = HealthKitManager.shared

        // Get states from both managers
        let pmEnabled = permissionManager.healthKitEnabled
        let pmStatus = permissionManager.healthKitStatus
        let pmAuthorized = permissionManager.isHealthKitAuthorized

        // Check HealthKit availability and status
        let hkAvailable = HKHealthStore.isHealthDataAvailable()
        let hkStore = HKHealthStore()

        // iOS-level status check
        let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let hkStatus = hkStore.authorizationStatus(for: sleepType)

        // Check for real data access (iOS 18 fix)
        var hasRecentData = false
        if pmAuthorized {
            hasRecentData = healthKitManager.hasTodaysWakeTime
        }

        // Analyze consistency
        let permissionManagerState = "enabled: \(pmEnabled), status: \(pmStatus.rawValue), authorized: \(pmAuthorized)"
        let individualManagerState = "available: \(hkAvailable), status: \(hkStatus.rawValue), hasData: \(hasRecentData)"

        var conflict: ValidationConflict?
        var isConsistent = true
        var recommendation = "HealthKit permissions are properly configured."

        // Check for conflicts
        if pmEnabled && !pmAuthorized {
            conflict = .enabledButNotAuthorized
            isConsistent = false
            recommendation = "HealthKit is enabled in app settings but not authorized by iOS. Guide user to iOS Settings."
        } else if pmAuthorized && !pmEnabled {
            conflict = .authorizedButNotEnabled
            isConsistent = false
            recommendation = "HealthKit is authorized by iOS but disabled in app. Consider enabling automatically."
        } else if pmAuthorized && hkStatus != .sharingAuthorized {
            conflict = .iosStatusMismatch
            isConsistent = false
            recommendation = "iOS status doesn't match app status. May indicate iOS 18 authorization status issue."
        } else if pmAuthorized && !hasRecentData {
            conflict = .dataAccessFailure
            isConsistent = false
            recommendation = "Authorized but no recent data. Check HealthKit data availability or Apple Watch connection."
        }

        return ValidationResult(
            permissionType: .healthKit,
            isConsistent: isConsistent,
            permissionManagerState: permissionManagerState,
            individualManagerState: individualManagerState,
            conflict: conflict,
            recommendation: recommendation
        )
    }

    private func validateCalendarState() async -> ValidationResult {
        let permissionManager = PermissionManager.shared
        let calendarManager = CalendarManager.shared

        // Get states from both managers
        let pmEnabled = permissionManager.calendarEnabled
        let pmStatus = permissionManager.calendarStatus
        let pmAuthorized = permissionManager.isCalendarAuthorized
        let pmHasFullAccess = permissionManager.hasFullCalendarAccess

        // Check iOS-level status
        let eventStore = EKEventStore()
        let iosStatus = EKEventStore.authorizationStatus(for: .event)

        // Test actual calendar access
        var canCreateEvents = false
        var canReadEvents = false

        if pmAuthorized {
            // Test event creation (should work with both full and write-only access)
            canCreateEvents = true // Assume true if authorized, actual test would be more complex

            // Test event reading (only works with full access)
            if #available(iOS 17.0, *) {
                canReadEvents = (iosStatus == .fullAccess)
            } else {
                canReadEvents = (iosStatus == .authorized)
            }
        }

        let permissionManagerState = "enabled: \(pmEnabled), status: \(pmStatus.rawValue), authorized: \(pmAuthorized), fullAccess: \(pmHasFullAccess)"
        let individualManagerState = "iosStatus: \(iosStatus.rawValue), canCreate: \(canCreateEvents), canRead: \(canReadEvents)"

        var conflict: ValidationConflict?
        var isConsistent = true
        var recommendation = "Calendar permissions are properly configured."

        // Check for conflicts
        if pmEnabled && !pmAuthorized {
            conflict = .enabledButNotAuthorized
            isConsistent = false
            recommendation = "Calendar sync is enabled but not authorized. Guide user to iOS Settings."
        } else if pmAuthorized && !pmEnabled {
            conflict = .authorizedButNotEnabled
            isConsistent = false
            recommendation = "Calendar is authorized but sync is disabled. Consider enabling automatically."
        } else if pmAuthorized && iosStatus == .denied {
            conflict = .iosStatusMismatch
            isConsistent = false
            recommendation = "iOS shows denied but app shows authorized. Force refresh permission status."
        } else if pmHasFullAccess && !canReadEvents {
            conflict = .dataAccessFailure
            isConsistent = false
            recommendation = "Full access claimed but cannot read events. Check calendar permissions."
        }

        return ValidationResult(
            permissionType: .calendar,
            isConsistent: isConsistent,
            permissionManagerState: permissionManagerState,
            individualManagerState: individualManagerState,
            conflict: conflict,
            recommendation: recommendation
        )
    }

    private func validateLocationState() async -> ValidationResult {
        let permissionManager = PermissionManager.shared
        let locationManager = LocationManager.shared

        // Get states
        let pmEnabled = permissionManager.locationEnabled
        let pmStatus = permissionManager.locationStatus
        let pmAuthorized = permissionManager.isLocationAuthorized

        // Check iOS-level status
        let clLocationManager = CLLocationManager()
        let iosStatus = clLocationManager.authorizationStatus
        let locationEnabled = CLLocationManager.locationServicesEnabled()

        // Check if location data is available
        let hasLocation = locationManager.location != nil

        let permissionManagerState = "enabled: \(pmEnabled), status: \(pmStatus.rawValue), authorized: \(pmAuthorized)"
        let individualManagerState = "servicesEnabled: \(locationEnabled), status: \(iosStatus.rawValue), hasLocation: \(hasLocation)"

        var conflict: ValidationConflict?
        var isConsistent = true
        var recommendation = "Location services are properly configured."

        // Check for conflicts
        if pmEnabled && !pmAuthorized {
            conflict = .enabledButNotAuthorized
            isConsistent = false
            recommendation = "Location is enabled but not authorized. Guide user to iOS Settings."
        } else if pmAuthorized && !pmEnabled {
            conflict = .authorizedButNotEnabled
            isConsistent = false
            recommendation = "Location is authorized but disabled. Consider enabling automatically."
        } else if pmAuthorized && !locationEnabled {
            conflict = .iosStatusMismatch
            isConsistent = false
            recommendation = "Location services are disabled system-wide. Guide user to enable in iOS Settings."
        } else if pmAuthorized && !hasLocation {
            conflict = .dataAccessFailure
            isConsistent = false
            recommendation = "Authorized but no location data. May be temporary or due to poor signal."
        }

        return ValidationResult(
            permissionType: .location,
            isConsistent: isConsistent,
            permissionManagerState: permissionManagerState,
            individualManagerState: individualManagerState,
            conflict: conflict,
            recommendation: recommendation
        )
    }

    private func validateNotificationState() async -> ValidationResult {
        let permissionManager = PermissionManager.shared
        let notificationManager = NotificationManager.shared

        // Get states
        let pmStatus = permissionManager.notificationStatus
        let pmAuthorized = permissionManager.isNotificationAuthorized

        // Check iOS-level status
        let center = UNUserNotificationCenter.current()
        var iosSettings: UNNotificationSettings?

        // Get current notification settings
        let settingsResult = await withCheckedContinuation { continuation in
            center.getNotificationSettings { settings in
                continuation.resume(returning: settings)
            }
        }
        iosSettings = settingsResult

        let iosStatus = iosSettings?.authorizationStatus ?? .notDetermined
        let alertsEnabled = iosSettings?.alertSetting == .enabled
        let soundEnabled = iosSettings?.soundSetting == .enabled

        let permissionManagerState = "status: \(pmStatus.rawValue), authorized: \(pmAuthorized)"
        let individualManagerState = "iosStatus: \(iosStatus.rawValue), alerts: \(alertsEnabled), sound: \(soundEnabled)"

        var conflict: ValidationConflict?
        var isConsistent = true
        var recommendation = "Notification permissions are properly configured."

        // Check for conflicts
        if pmAuthorized && iosStatus != .authorized {
            conflict = .iosStatusMismatch
            isConsistent = false
            recommendation = "App thinks notifications are authorized but iOS disagrees. Refresh permission status."
        } else if !pmAuthorized && iosStatus == .authorized {
            conflict = .stateInconsistency
            isConsistent = false
            recommendation = "iOS shows authorized but app shows not authorized. Update app permission status."
        } else if pmAuthorized && !alertsEnabled {
            conflict = .dataAccessFailure
            isConsistent = false
            recommendation = "Authorized but alerts are disabled. User may have disabled in iOS Settings."
        }

        return ValidationResult(
            permissionType: .notifications,
            isConsistent: isConsistent,
            permissionManagerState: permissionManagerState,
            individualManagerState: individualManagerState,
            conflict: conflict,
            recommendation: recommendation
        )
    }

    // MARK: - Automatic Validation

    private func setupAutomaticValidation() {
        guard enableAutomaticValidation else { return }

        // Setup periodic validation
        validationTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(validationIntervalMinutes * 60), repeats: true) { [weak self] _ in
            ConcurrencyTask {
                await self?.validateAllPermissions()
            }
        }

        AppLogger.info("[VALIDATOR] Automatic validation enabled (every \(validationIntervalMinutes) minutes)", category: .permissions)
    }

    func enableAutomaticValidation(intervalMinutes: Int = 5) {
        validationIntervalMinutes = intervalMinutes
        enableAutomaticValidation = true

        validationTimer?.invalidate()
        setupAutomaticValidation()
    }

    func disableAutomaticValidation() {
        enableAutomaticValidation = false
        validationTimer?.invalidate()
        validationTimer = nil

        AppLogger.info("[VALIDATOR] Automatic validation disabled", category: .permissions)
    }

    // MARK: - Results Analysis

    func getConflicts() -> [ValidationResult] {
        return lastValidationResults.filter { !$0.isConsistent }
    }

    func getConflictsByType() -> [PermissionGate.PermissionType: [ValidationConflict]] {
        var conflicts: [PermissionGate.PermissionType: [ValidationConflict]] = [:]

        for result in lastValidationResults {
            if let conflict = result.conflict {
                conflicts[result.permissionType, default: []].append(conflict)
            }
        }

        return conflicts
    }

    func getCriticalConflicts() -> [ValidationResult] {
        return getConflicts().filter { $0.conflict?.severity == .critical }
    }

    func getValidationSummary() -> [String: Any] {
        let conflicts = getConflicts()
        let critical = getCriticalConflicts()

        return [
            "lastValidation": lastValidationTime?.timeIntervalSince1970 ?? 0,
            "totalPermissions": lastValidationResults.count,
            "conflictsDetected": conflicts.count,
            "criticalConflicts": critical.count,
            "overallHealth": conflicts.isEmpty ? "healthy" : (critical.isEmpty ? "warning" : "critical"),
            "hasValidationData": !lastValidationResults.isEmpty
        ]
    }

    // MARK: - Logging & Reporting

    private func logValidationResults(_ results: [ValidationResult]) {
        let conflicts = results.filter { !$0.isConsistent }

        if conflicts.isEmpty {
            AppLogger.success("[VALIDATOR] All permission states are consistent ✓", category: .permissions)
        } else {
            AppLogger.warning("[VALIDATOR] Found \(conflicts.count) permission state conflicts", category: .permissions)

            for conflict in conflicts {
                AppLogger.warning("[VALIDATOR] \(conflict.permissionType.displayName): \(conflict.conflict?.displayName ?? "Unknown") - \(conflict.recommendation)", category: .permissions)
            }
        }
    }

    func generateValidationReport() -> String {
        guard !lastValidationResults.isEmpty else {
            return "No validation data available. Run validateAllPermissions() first."
        }

        var report = """
        # Permission State Validation Report

        **Generated:** \(DateFormatterCache.fullDateTime.string(from: Date()))
        **Last Validation:** \(lastValidationTime.map { DateFormatterCache.fullDateTime.string(from: $0) } ?? "Never")

        ## Summary
        - Total Permissions: \(lastValidationResults.count)
        - Conflicts Detected: \(getConflicts().count)
        - Critical Issues: \(getCriticalConflicts().count)
        - Overall Health: \(getConflicts().isEmpty ? "✅ Healthy" : "⚠️ Issues Detected")

        ## Detailed Results

        """

        for result in lastValidationResults {
            let status = result.isConsistent ? "✅ Consistent" : "❌ Conflict"
            let severity = result.conflict?.severity.rawValue.uppercased() ?? ""

            report += """

            ### \(result.permissionType.displayName) \(status)

            **Permission Manager State:** \(result.permissionManagerState)
            **Individual Manager State:** \(result.individualManagerState)

            """

            if let conflict = result.conflict {
                report += """
                **Conflict:** \(conflict.displayName) (\(severity))
                **Recommendation:** \(result.recommendation)

                """
            }
        }

        if !getConflicts().isEmpty {
            report += """

            ## Action Items

            """

            for (index, conflict) in getConflicts().enumerated() {
                report += "\(index + 1). \(conflict.permissionType.displayName): \(conflict.recommendation)\n"
            }
        }

        return report
    }

    // MARK: - Management Methods

    func clearValidationResults() {
        lastValidationResults.removeAll()
        hasConflicts = false
        lastValidationTime = nil

        AppLogger.info("[VALIDATOR] Validation results cleared", category: .permissions)
    }

    #if DEBUG
    func generateTestConflicts() {
        // Generate test conflicts for debugging
        let testResults = [
            ValidationResult(
                permissionType: .healthKit,
                isConsistent: false,
                permissionManagerState: "enabled: true, authorized: false",
                individualManagerState: "available: true, status: denied",
                conflict: .enabledButNotAuthorized,
                recommendation: "Guide user to iOS Settings to enable HealthKit"
            ),
            ValidationResult(
                permissionType: .calendar,
                isConsistent: true,
                permissionManagerState: "enabled: true, authorized: true",
                individualManagerState: "status: authorized, canRead: true",
                recommendation: "Calendar permissions working correctly"
            )
        ]

        lastValidationResults = testResults
        hasConflicts = testResults.contains { !$0.isConsistent }
        lastValidationTime = Date()

        AppLogger.debug("[VALIDATOR] Generated test conflicts for debugging", category: .permissions)
    }
    #endif
}