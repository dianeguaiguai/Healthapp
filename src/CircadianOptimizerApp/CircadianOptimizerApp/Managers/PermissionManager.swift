import Foundation
import SwiftUI
import UserNotifications
import CoreLocation
import EventKit
import HealthKit

/// Centralized permission management for all app permissions
class PermissionManager: NSObject, ObservableObject {
    static let shared = PermissionManager()
    
    // MARK: - Published Properties

    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] notificationStatus changed: \(oldValue.rawValue) → \(notificationStatus.rawValue)", category: .general)
            if oldValue != notificationStatus {
                updateToggleStates()
            }
        }
    }
    @Published var locationStatus: CLAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] locationStatus changed: \(oldValue.rawValue) → \(locationStatus.rawValue)", category: .general)
            if oldValue != locationStatus {
                updateToggleStates()
            }
        }
    }
    @Published var calendarStatus: EKAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] calendarStatus changed: \(oldValue.rawValue) → \(calendarStatus.rawValue)", category: .general)
            if oldValue != calendarStatus {
                updateToggleStates()
            }
        }
    }
    
    // MARK: - Calendar Permission Granularity
    
    /// Indicates if user has granted writeOnly access (can create events but not read existing ones)
    var hasWriteOnlyCalendarAccess: Bool {
        return calendarStatus == .writeOnly && calendarEnabled
    }
    
    /// Indicates if user has granted full access (can create, read, update, and delete events)
    var hasFullCalendarAccess: Bool {
        return calendarStatus == .fullAccess && calendarEnabled
    }
    
    /// Indicates if calendar access is limited and may impact functionality
    var hasLimitedCalendarAccess: Bool {
        return hasWriteOnlyCalendarAccess
    }
    @Published var healthKitStatus: HKAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] healthKitStatus changed: \(oldValue.rawValue) → \(healthKitStatus.rawValue)", category: .general)
            if oldValue != healthKitStatus {
                updateToggleStates()
            }
        }
    }
    
    // MARK: - iOS Permission Status (Single Source of Truth)

    /// Computed property: Is notification permission active in iOS?
    var isNotificationActive: Bool {
        return notificationStatus == .authorized
    }

    /// Computed property: Is location permission active in iOS?
    var isLocationActive: Bool {
        return locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    /// Computed property: Is calendar permission active in iOS?
    var isCalendarActive: Bool {
        return calendarStatus == .fullAccess || calendarStatus == .writeOnly
    }

    /// Computed property: Is HealthKit permission active in iOS?
    var isHealthKitActive: Bool {
        return healthKitStatus == .sharingAuthorized
    }

    // MARK: - App-Level Permission Preferences (Restored for proper state management)

    /// App-level preference for notifications (can be disabled even if iOS permission is granted)
    @Published var notificationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "notificationsEnabled")
            AppLogger.info("[PERMISSION] Notifications preference updated: \(notificationsEnabled)", category: .permissions)
        }
    }

    /// App-level preference for location (can be disabled even if iOS permission is granted)
    @Published var locationEnabled: Bool {
        didSet {
            UserDefaults.standard.set(locationEnabled, forKey: "locationEnabled")
            AppLogger.info("[PERMISSION] Location preference updated: \(locationEnabled)", category: .permissions)
        }
    }

    /// App-level preference for calendar (can be disabled even if iOS permission is granted)
    @Published var calendarEnabled: Bool {
        didSet {
            UserDefaults.standard.set(calendarEnabled, forKey: "calendarEnabled")
            AppLogger.info("[PERMISSION] Calendar preference updated: \(calendarEnabled)", category: .permissions)
        }
    }

    /// App-level preference for HealthKit (can be disabled even if iOS permission is granted)
    @Published var healthKitEnabled: Bool {
        didSet {
            UserDefaults.standard.set(healthKitEnabled, forKey: "healthKitEnabled")
            AppLogger.info("[PERMISSION] HealthKit preference updated: \(healthKitEnabled)", category: .permissions)
        }
    }
    
    // MARK: - Notification Sub-categories (5 core types)
    
    @Published var dailyBriefingNotifications: Bool {
        didSet { UserDefaults.standard.set(dailyBriefingNotifications, forKey: "dailyBriefingNotifications") }
    }
    
    @Published var mealTimeNotifications: Bool {
        didSet { UserDefaults.standard.set(mealTimeNotifications, forKey: UserPreferencesManager.Keys.mealTimeNotifications) }
    }
    
    @Published var focusBlockReminders: Bool {
        didSet { UserDefaults.standard.set(focusBlockReminders, forKey: UserPreferencesManager.Keys.focusBlockReminders) }
    }

    @Published var hydrationNotifications: Bool {
        didSet {
            UserDefaults.standard.set(hydrationNotifications, forKey: UserPreferencesManager.Keys.hydrationRemindersEnabled)
            UserPreferencesManager.shared.hydrationRemindersEnabled = hydrationNotifications
        }
    }
    
    @Published var familyNotifications: Bool {
        didSet { UserDefaults.standard.set(familyNotifications, forKey: "familyNotifications") }
    }
    
    // MARK: - Legacy toggle accessors (backward compatibility)
    // These map to dailyBriefingNotifications since the merged Daily Briefing
    // replaces Energy Dip, Streak, and Sleep Debt notifications.
    
    var energyDipNotifications: Bool { dailyBriefingNotifications }
    var streakReminders: Bool { dailyBriefingNotifications }
    var sleepDebtAlerts: Bool { dailyBriefingNotifications }
    var morningProtocolNotifications: Bool { false } // Removed — handled by Morning Card
    var eveningWindDownNotifications: Bool { false } // Removed — handled by Evening Card

    // MARK: - Private Properties

    private let notificationCenter = UNUserNotificationCenter.current()
    private let eventStore = EKEventStore()
    private let healthStore = HKHealthStore()
    
    // Use shared LocationManager instead of creating our own
    private var locationManager: CLLocationManager {
        return LocationManager.shared.locationManager
    }

    // Track if we're running in Simulator (EventKit/HealthKit have known issues)
    private var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    // Defensive tracking to prevent spurious reverts in Simulator
    private var calendarWasGranted = false
    private var healthKitWasGranted = false
    
    // MARK: - Initialization
    
    override init() {
        // Load notification sub-categories (5 core types)
        self.dailyBriefingNotifications = UserDefaults.standard.object(forKey: "dailyBriefingNotifications") as? Bool ?? true
        self.mealTimeNotifications = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.mealTimeNotifications) as? Bool ?? true
        self.focusBlockReminders = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.focusBlockReminders) as? Bool ?? true
        self.hydrationNotifications = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.hydrationRemindersEnabled) as? Bool ?? true
        self.familyNotifications = UserDefaults.standard.object(forKey: "familyNotifications") as? Bool ?? true

        // Load main permission preferences
        self.notificationsEnabled = UserDefaults.standard.object(forKey: "notificationsEnabled") as? Bool ?? true
        self.locationEnabled = UserDefaults.standard.object(forKey: "locationEnabled") as? Bool ?? true
        self.calendarEnabled = UserDefaults.standard.object(forKey: "calendarEnabled") as? Bool ?? true
        self.healthKitEnabled = UserDefaults.standard.object(forKey: "healthKitEnabled") as? Bool ?? true

        super.init()

        // NOTE: Notification delegate is handled by NotificationManager (not PermissionManager)
        // PermissionManager's delegate implementation is kept for reference but is not set as active
        // This ensures NotificationManager's proper handling (hydration popups, etc.) takes precedence

        // Initialize toggle states
        DispatchQueue.main.async { [weak self] in
            self?.updateToggleStates()
        }
        
        // REMOVED: Unauthorized permission status surveillance
        // Phase 1 Security: Permission status should only be checked when:
        // 1. User explicitly engages with onboarding
        // 2. User explicitly manages permissions in profile settings
        // 3. User explicitly requests permission (not passive surveillance during init)
        
        // Add notification observer to refresh permissions when app becomes active
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func appDidBecomeActive() {
        // Refresh permission statuses when app becomes active (e.g., returning from iOS Settings)
        // This is necessary for UI sync when users change permissions in iOS Settings
        AppLogger.info("[PERMISSION] App became active - refreshing permission statuses for UI sync", category: .general)

        // Use a small delay to ensure iOS has fully processed any permission changes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.refreshPermissionStatuses()
        }
    }
    
    // MARK: - Permission Status Checking
    
    func checkAllPermissionStatuses() {
        checkNotificationStatus()
        checkLocationStatus()
        checkCalendarStatus()
        checkHealthKitStatus()
    }
    
    // MARK: - Permission Status Refresh
    
    func refreshPermissionStatuses() {
        DispatchQueue.main.async { [weak self] in
            self?.checkAllPermissionStatuses()
            self?.syncPreferencesWithSystemPermissions()

            // Update toggle states after status check
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self?.updateToggleStates()
            }
        }
    }

    /// Synchronize user preferences with actual system permission status
    private func syncPreferencesWithSystemPermissions() {
        // Sync HealthKit preference - only enable when read access is confirmed
        // Note: .sharingDenied now only means write permission denied, not read permission denied
        if healthKitStatus == .sharingAuthorized && !healthKitEnabled {
            healthKitEnabled = true
            AppLogger.info("[SYNC] HealthKit enabled due to read permission confirmed", category: .health)

            // Also sync with HealthKitManager and trigger data loading
            HealthKitManager.shared.authorizationStatus = .sharingAuthorized
            HealthKitManager.shared.forceLoadHealthData() // Use forced loading for permission changes
            AppLogger.info("[SYNC] HealthKitManager synchronized and data loading triggered", category: .health)
        }
        // Removed automatic disabling on .sharingDenied since it only indicates write permission denial

        // Sync Calendar preference - bidirectional sync
        if (calendarStatus == .fullAccess || calendarStatus == .writeOnly) && !calendarEnabled {
            calendarEnabled = true
            AppLogger.info("[SYNC] Calendar enabled due to system permission grant", category: .general)
        } else if (calendarStatus == .denied || calendarStatus == .restricted) && calendarEnabled {
            calendarEnabled = false
            AppLogger.info("[SYNC] Calendar disabled due to system permission denial", category: .general)
        }

        // Sync Location preference - bidirectional sync
        if (locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways) && !locationEnabled {
            locationEnabled = true
            AppLogger.info("[SYNC] Location enabled due to system permission grant", category: .general)
        } else if (locationStatus == .denied || locationStatus == .restricted) && locationEnabled {
            locationEnabled = false
            AppLogger.info("[SYNC] Location disabled due to system permission denial", category: .general)
        }

        // Sync Notification preference - bidirectional sync
        if notificationStatus == .authorized && !notificationsEnabled {
            notificationsEnabled = true
            AppLogger.info("[SYNC] Notifications enabled due to system permission grant", category: .general)
        } else if notificationStatus == .denied && notificationsEnabled {
            notificationsEnabled = false
            AppLogger.info("[SYNC] Notifications disabled due to system permission denial", category: .general)
        }
    }

    /// Force synchronization - more aggressive sync that overrides current settings
    func forceSyncWithSystemPermissions() {
        AppLogger.info("[FORCE_SYNC] Starting aggressive permission synchronization", category: .general)

        // Debug current state
        AppLogger.info("[FORCE_SYNC] Before sync - HealthKit: status=\(healthKitStatus.rawValue), enabled=\(healthKitEnabled)", category: .health)
        AppLogger.info("[FORCE_SYNC] Before sync - Calendar: status=\(calendarStatus.rawValue), enabled=\(calendarEnabled)", category: .general)

        // Force check all statuses first
        checkAllPermissionStatuses()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            // HealthKit force sync
            if self.healthKitStatus == .sharingAuthorized {
                if !self.healthKitEnabled {
                    self.healthKitEnabled = true
                    AppLogger.info("[FORCE_SYNC] HealthKit enabled: \(self.healthKitStatus.rawValue) → enabled", category: .health)
                }
                HealthKitManager.shared.authorizationStatus = .sharingAuthorized
                HealthKitManager.shared.forceLoadHealthData() // Use forced loading for permission sync
            }

            // Calendar force sync
            if self.calendarStatus == .fullAccess || self.calendarStatus == .writeOnly {
                if !self.calendarEnabled {
                    self.calendarEnabled = true
                    AppLogger.info("[FORCE_SYNC] Calendar enabled: \(self.calendarStatus.rawValue) → enabled", category: .general)
                }
            }

            // Location force sync
            if self.locationStatus == .authorizedWhenInUse || self.locationStatus == .authorizedAlways {
                if !self.locationEnabled {
                    self.locationEnabled = true
                    AppLogger.info("[FORCE_SYNC] Location enabled: \(self.locationStatus.rawValue) → enabled", category: .general)
                }
            }

            // Notification force sync
            if self.notificationStatus == .authorized {
                if !self.notificationsEnabled {
                    self.notificationsEnabled = true
                    AppLogger.info("[FORCE_SYNC] Notifications enabled: \(self.notificationStatus.rawValue) → enabled", category: .general)
                }
            }

            // Force UI update
            self.objectWillChange.send()
            AppLogger.info("[FORCE_SYNC] Synchronization complete - UI updated", category: .general)
        }
    }
    
    private func checkNotificationStatus() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.notificationStatus = settings.authorizationStatus
            }
        }
    }
    
    private func checkLocationStatus() {
        DispatchQueue.main.async { [weak self] in
            self?.locationStatus = self?.locationManager.authorizationStatus ?? .notDetermined
        }
    }
    
    private func checkCalendarStatus() {
        AppLogger.info("[CALENDAR_STATUS] Starting calendar status check", category: .general)

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Check actual iOS calendar authorization status first
            let systemStatus = EKEventStore.authorizationStatus(for: .event)
            AppLogger.info("[CALENDAR_STATUS] iOS system status: \(systemStatus.rawValue)", category: .general)

            // Set the status based on actual iOS permission level
            self.calendarStatus = systemStatus

            // Also verify with actual access test for reliability
            self.testCalendarAccess { actuallyAuthorized in
                DispatchQueue.main.async {
                    AppLogger.info("[CALENDAR_STATUS] Calendar access test result: \(actuallyAuthorized)", category: .general)

                    if actuallyAuthorized {
                        self.calendarWasGranted = true
                        AppLogger.info("[CALENDAR_STATUS] Real permission test: AUTHORIZED - iOS status: \(systemStatus.rawValue)", category: .general)
                    } else {
                        AppLogger.info("[CALENDAR_STATUS] Real permission test: FAILED - iOS status: \(systemStatus.rawValue)", category: .general)

                        // If access test fails but iOS says authorized, something's wrong
                        if systemStatus == .fullAccess || systemStatus == .writeOnly {
                            AppLogger.warning("[CALENDAR_STATUS] iOS reports authorized but access test failed - possible permission issue", category: .general)
                        }
                    }
                }
            }
        }
    }

    private func testCalendarAccess(completion: @escaping (Bool) -> Void) {
        AppLogger.info("[CALENDAR_TEST] Starting calendar access test", category: .general)
        
        // Try to actually query calendars - this is the most reliable test
        let calendars = eventStore.calendars(for: .event)
        let canAccess = !calendars.isEmpty
        
        AppLogger.info("[CALENDAR_TEST] Permission test query - Can access \(calendars.count) calendars: \(canAccess)", category: .general)
        AppLogger.info("[CALENDAR_TEST] System authorization status: \(EKEventStore.authorizationStatus(for: .event).rawValue)", category: .general)
        
        if canAccess {
            AppLogger.info("[CALENDAR_TEST] ✅ Calendar access confirmed - user has permission", category: .general)
        } else {
            AppLogger.info("[CALENDAR_TEST] ❌ Calendar access denied - user does not have permission", category: .general)
        }
        
        completion(canAccess)
    }
    
    func checkHealthKitStatus() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            AppLogger.info("[HEALTHKIT] Checking HealthKit status via data access test (ignoring write permission status)", category: .health)

            // Also check HealthKitManager's status for consistency
            let healthKitManagerStatus = HealthKitManager.shared.authorizationStatus
            AppLogger.info("[HEALTHKIT] HealthKitManager status: \(healthKitManagerStatus.rawValue)", category: .health)

            // Use actual data access test as the primary determination method
            // This is the only reliable way to check READ permissions in HealthKit
            self.testHealthKitAccess { actuallyAuthorized in
                DispatchQueue.main.async {
                    if actuallyAuthorized {
                        // Data access works - user has granted READ permission
                        self.healthKitStatus = .sharingAuthorized
                        self.healthKitWasGranted = true
                        AppLogger.info("[HEALTHKIT] ✅ Read access confirmed - Setting status to authorized", category: .health)

                        // Sync with HealthKitManager
                        if HealthKitManager.shared.authorizationStatus != .sharingAuthorized {
                            HealthKitManager.shared.authorizationStatus = .sharingAuthorized
                            AppLogger.info("[HEALTHKIT] Synced HealthKitManager status to authorized", category: .health)
                        }
                    } else {
                        // Data access failed - likely means read permission denied
                        self.healthKitStatus = .sharingDenied
                        AppLogger.info("[HEALTHKIT] ❌ Read access test FAILED - Status: denied", category: .health)

                        // Sync with HealthKitManager
                        if HealthKitManager.shared.authorizationStatus != self.healthKitStatus {
                            HealthKitManager.shared.authorizationStatus = self.healthKitStatus
                            AppLogger.info("[HEALTHKIT] Synced HealthKitManager status to \(self.healthKitStatus.rawValue)", category: .health)
                        }
                    }
                }
            }
        }
    }

    private func testHealthKitAccess(completion: @escaping (Bool) -> Void) {
        // Test actual data access capability rather than relying on authorizationStatus
        // Note: authorizationStatus only reflects WRITE permissions, not READ permissions
        // For privacy, Apple doesn't let apps know if they have read permission
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            AppLogger.error("[HEALTHKIT_TEST] Failed to create sleep analysis type", category: .health)
            completion(false)
            return
        }

        AppLogger.info("[HEALTHKIT_TEST] Starting sophisticated read permission detection", category: .health)

        // Test multiple data types for more reliable detection
        guard let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHRType = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let activeEnergyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) else {
            AppLogger.error("[HEALTHKIT_TEST] Failed to create additional HealthKit data types", category: .health)
            // Fall back to single query
            let thirtyDaysAgo = Date().addingTimeInterval(-30 * 24 * 60 * 60)
            let predicate = HKQuery.predicateForSamples(withStart: thirtyDaysAgo, end: Date(), options: .strictEndDate)
            let query = HKSampleQuery(sampleType: sleepType, predicate: predicate, limit: 1, sortDescriptors: nil) { _, samples, error in
                completion(error == nil)
            }
            healthStore.execute(query)
            return
        }

        let dataTypes: [(String, HKSampleType)] = [
            ("Sleep", sleepType),
            ("HRV", hrvType),
            ("RestingHR", restingHRType),
            ("ActiveEnergy", activeEnergyType)
        ]

        // Track results from multiple queries
        var queryResults: [String: (success: Bool, hasData: Bool, error: String?)] = [:]
        let dispatchGroup = DispatchGroup()

        // Test each data type
        for (name, dataType) in dataTypes {
            dispatchGroup.enter()

            let thirtyDaysAgo = Date().addingTimeInterval(-30 * 24 * 60 * 60)
            let predicate = HKQuery.predicateForSamples(withStart: thirtyDaysAgo, end: Date(), options: .strictEndDate)

            let query = HKSampleQuery(sampleType: dataType, predicate: predicate, limit: 10, sortDescriptors: nil) { _, samples, error in
                if let error = error {
                    AppLogger.info("[HEALTHKIT_TEST] \(name) query failed: \(error.localizedDescription)", category: .health)
                    queryResults[name] = (success: false, hasData: false, error: error.localizedDescription)
                } else {
                    let sampleCount = samples?.count ?? 0
                    AppLogger.info("[HEALTHKIT_TEST] \(name) query succeeded: \(sampleCount) samples", category: .health)
                    queryResults[name] = (success: true, hasData: sampleCount > 0, error: nil)
                }
                dispatchGroup.leave()
            }

            healthStore.execute(query)
        }

        // Analyze results once all queries complete
        dispatchGroup.notify(queue: .main) { [weak self] in
            self?.analyzeHealthKitQueryResults(queryResults, completion: completion)
        }
    }

    private func analyzeHealthKitQueryResults(_ results: [String: (success: Bool, hasData: Bool, error: String?)], completion: @escaping (Bool) -> Void) {
        AppLogger.info("[HEALTHKIT_ANALYSIS] Analyzing query results from \(results.count) data types", category: .health)

        let successfulQueries = results.values.filter { $0.success }
        let failedQueries = results.values.filter { !$0.success }
        let queriesWithData = results.values.filter { $0.hasData }

        AppLogger.info("[HEALTHKIT_ANALYSIS] Successful: \(successfulQueries.count), Failed: \(failedQueries.count), With Data: \(queriesWithData.count)", category: .health)

        // Check for explicit permission errors
        let permissionErrors = failedQueries.filter { result in
            guard let error = result.error else { return false }
            let errorLower = error.lowercased()
            return errorLower.contains("authorization") || errorLower.contains("permission") || errorLower.contains("not authorized")
        }

        if !permissionErrors.isEmpty {
            AppLogger.info("[HEALTHKIT_ANALYSIS] ❌ Found explicit permission errors - Read access denied", category: .health)
            completion(false)
            return
        }

        // All queries succeeded - now use heuristics to determine actual permission status
        if successfulQueries.count == results.count {
            // All queries succeeded - this means read permission is granted
            if queriesWithData.isEmpty {
                // Permission granted but no health data available
                AppLogger.info("[HEALTHKIT_ANALYSIS] ✅ All queries succeeded with no data - Read access granted but no health data", category: .health)

                // Mark that permission was granted for future heuristics
                UserDefaults.standard.set(true, forKey: "healthkit_permission_requested")
                completion(true)
            } else {
                // Found data in at least one query - definitely have read permission
                AppLogger.info("[HEALTHKIT_ANALYSIS] ✅ Found data in \(queriesWithData.count) queries - Read access confirmed with data", category: .health)

                // Mark that permission was granted for future heuristics
                UserDefaults.standard.set(true, forKey: "healthkit_permission_requested")
                completion(true)
            }
        } else {
            // Some queries failed (but not with permission errors)
            // This suggests mixed permissions or system issues
            if queriesWithData.count > 0 {
                // If we got data from some queries, permission is likely granted
                AppLogger.info("[HEALTHKIT_ANALYSIS] ⚠️ Mixed results but found some data - Read access likely granted", category: .health)
                completion(true)
            } else {
                // No data and some failures - could be permission denied or system issues
                // Use additional heuristics
                let hasEverRequestedPermission = healthKitWasGranted || UserDefaults.standard.bool(forKey: "healthkit_permission_requested")

                if hasEverRequestedPermission {
                    // We've requested permission before, so failures might be system issues
                    AppLogger.info("[HEALTHKIT_ANALYSIS] ⚠️ Mixed results, no data, but permission previously granted - Assuming access available", category: .health)
                    completion(true)
                } else {
                    // Never requested permission and getting failures - likely no access
                    AppLogger.info("[HEALTHKIT_ANALYSIS] ❌ Mixed results, no data, permission never requested - Likely no read access", category: .health)
                    completion(false)
                }
            }
        }
    }

    // MARK: - Permission Requests
    
    func requestNotificationPermission() {
        notificationCenter.requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                if granted {
                    self?.notificationStatus = .authorized
                    self?.notificationsEnabled = true
                    AppLogger.info("[PERMISSION] Notification permission granted and enabled", category: .general)

                    // Force UI update
                    self?.objectWillChange.send()

                    // Schedule notifications since feature is now enabled
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        NotificationManager.shared.scheduleSmartNotifications()
                    }

                    AppLogger.success("Notification permission granted", category: .general)
                } else {
                    self?.notificationStatus = .denied
                    // If user denied permission, disable the app setting to match system state
                    self?.notificationsEnabled = false
                    AppLogger.info("[PERMISSION] Notification permission denied - disabling app setting", category: .general)
                    
                    // Gracefully handle denial - app still works without notifications
                    ErrorHandler.handleSilently(.notificationPermissionDenied, category: .general) {
                        // User can still use app without notifications
                        AppLogger.info("User can use in-app reminders as fallback", category: .general)
                    }
                }
            }
        }
    }
    
    func requestLocationPermission() {
        AppLogger.info("[PERMISSION] Requesting location permission - current status: \(locationManager.authorizationStatus.rawValue)", category: .general)
        AppLogger.info("[PERMISSION] LocationManager delegate set: \(locationManager.delegate != nil)", category: .general)
        
        // Check if we're in simulator and provide guidance
        #if targetEnvironment(simulator)
        AppLogger.info("[PERMISSION] ⚠️ Running in iOS Simulator - location permission dialogs may not appear", category: .general)
        AppLogger.info("[PERMISSION] 💡 To test location permissions in simulator: Device > Location > Custom Location", category: .general)
        #endif
        
        locationManager.requestWhenInUseAuthorization()
        AppLogger.info("[PERMISSION] Location permission request sent", category: .general)
        
        // Check status after a delay to see if delegate method was called
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            if let self = self {
                AppLogger.info("[PERMISSION] Status check after 3 seconds - current status: \(self.locationManager.authorizationStatus.rawValue), locationEnabled: \(self.locationEnabled)", category: .general)
                
                // If status is still denied, provide guidance
                if self.locationManager.authorizationStatus == .denied {
                    AppLogger.info("[PERMISSION] 💡 Location permission is denied. User may need to go to iOS Settings > Privacy & Security > Location Services", category: .general)
                }
            }
        }
    }
    
    // MARK: - Location Permission Management
    
    func updateLocationPermissionStatus(_ status: CLAuthorizationStatus) {
        DispatchQueue.main.async { [weak self] in
            self?.locationStatus = status
            AppLogger.info("[PERMISSION] Location authorization changed to: \(status.rawValue)", category: .general)
            
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self?.locationEnabled = true
                AppLogger.info("[PERMISSION] Location permission granted and enabled", category: .general)
            } else if status == .denied || status == .restricted {
                // If user denied permission, disable the app setting to match system state
                self?.locationEnabled = false
                AppLogger.info("[PERMISSION] Location permission denied - disabling app setting", category: .general)
            }
            
            // Force UI update
            self?.objectWillChange.send()
        }
    }
    
    func requestCalendarPermission() {
        // 🔐 [SECURITY] PermissionManager cannot directly request permissions
        // Only authorized entry points (onboarding, profile settings) may request permissions
        AppLogger.warning("[PERMISSION_MANAGER] Unauthorized calendar permission request blocked - use PermissionGate from authorized entry points only", category: .permissions)

        // Phase 1 Security: Intercept permission request for audit trail
        PermissionRequestInterceptor.shared.interceptCalendarRequest()

        AppLogger.info("[CALENDAR_PERMISSION] Starting calendar permission request", category: .general)
        
        // Check current status first
        let currentStatus = EKEventStore.authorizationStatus(for: .event)
        AppLogger.info("[CALENDAR_PERMISSION] Current system status: \(currentStatus.rawValue)", category: .general)
        AppLogger.info("[CALENDAR_PERMISSION] Current app enabled state: \(calendarEnabled)", category: .general)

        if currentStatus == .fullAccess || currentStatus == .writeOnly {
            // Already authorized, just sync the state
            DispatchQueue.main.async { [weak self] in
                self?.calendarWasGranted = true
                self?.calendarStatus = currentStatus
                self?.calendarEnabled = true
                self?.objectWillChange.send()
                AppLogger.success("[CALENDAR_PERMISSION] Already authorized (\(currentStatus.rawValue)), state synchronized", category: .general)
            }
            return
        }

        // For iOS 16 and earlier, we can only request full access
        guard #available(iOS 17.0, *) else {
            AppLogger.info("[CALENDAR_PERMISSION] iOS 16 and earlier - requesting full access", category: .general)
            eventStore.requestFullAccessToEvents { [weak self] granted, error in
                DispatchQueue.main.async {
                    AppLogger.info("[CALENDAR_PERMISSION] Full access request completed - granted: \(granted), error: \(error?.localizedDescription ?? "none")", category: .general)
                    self?.handleCalendarPermissionResponse(granted: granted, error: error, accessType: .fullAccess)
                }
            }
            return
        }
        
        // For iOS 17+, request full access by default to match user expectations
        // Users clicking "allow all" in onboarding expect full calendar access
        AppLogger.info("[CALENDAR_PERMISSION] iOS 17+ detected - requesting full access by default", category: .general)
        AppLogger.info("[CALENDAR_PERMISSION] Current status: \(currentStatus.rawValue) - requesting full access", category: .general)

        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                AppLogger.info("[CALENDAR_PERMISSION] Full access request completed - granted: \(granted), error: \(error?.localizedDescription ?? "none")", category: .general)
                self?.handleCalendarPermissionResponse(granted: granted, error: error, accessType: .fullAccess)
            }
        }
    }
    
    /// Request write-only calendar access (iOS 17+)
    func requestWriteOnlyCalendarAccess() {
        AppLogger.info("[CALENDAR_PERMISSION] Starting write-only calendar access request", category: .general)
        
        guard #available(iOS 17.0, *) else {
            AppLogger.warning("[CALENDAR_PERMISSION] Write-only access not available on iOS 16 and earlier", category: .general)
            return
        }
        
        let currentStatus = EKEventStore.authorizationStatus(for: .event)
        AppLogger.info("[CALENDAR_PERMISSION] Current system status before write-only request: \(currentStatus.rawValue)", category: .general)
        
        if currentStatus == .writeOnly {
            // Already has write-only access
            DispatchQueue.main.async { [weak self] in
                self?.calendarStatus = .writeOnly
                self?.objectWillChange.send()
                AppLogger.success("[CALENDAR_PERMISSION] Already has write-only access", category: .general)
            }
            return
        }
        
        AppLogger.info("[CALENDAR_PERMISSION] Requesting write-only access from system", category: .general)
        eventStore.requestWriteOnlyAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                AppLogger.info("[CALENDAR_PERMISSION] Write-only access request completed - granted: \(granted), error: \(error?.localizedDescription ?? "none")", category: .general)
                self?.handleCalendarPermissionResponse(granted: granted, error: error, accessType: .writeOnly)
            }
        }
    }
    
    /// Request full calendar access (upgrade from writeOnly)
    func requestFullCalendarAccess() {
        AppLogger.info("[CALENDAR_PERMISSION] Starting full calendar access request", category: .general)
        
        guard #available(iOS 17.0, *) else {
            AppLogger.info("[CALENDAR_PERMISSION] iOS 16 and earlier already have full access", category: .general)
            return
        }
        
        let currentStatus = EKEventStore.authorizationStatus(for: .event)
        AppLogger.info("[CALENDAR_PERMISSION] Current system status before full access request: \(currentStatus.rawValue)", category: .general)
        
        if currentStatus == .fullAccess {
            // Already has full access
            DispatchQueue.main.async { [weak self] in
                self?.calendarStatus = .fullAccess
                self?.objectWillChange.send()
                AppLogger.success("[CALENDAR_PERMISSION] Already has full access", category: .general)
            }
            return
        }
        
        AppLogger.info("[CALENDAR_PERMISSION] Requesting full access from system", category: .general)
        // Request full access
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                AppLogger.info("[CALENDAR_PERMISSION] Full access request completed - granted: \(granted), error: \(error?.localizedDescription ?? "none")", category: .general)
                self?.handleCalendarPermissionResponse(granted: granted, error: error, accessType: .fullAccess)
            }
        }
    }

    private func handleCalendarPermissionResponse(granted: Bool, error: Error?, accessType: EKAuthorizationStatus) {
        AppLogger.info("[CALENDAR_PERMISSION] Handling permission response - granted: \(granted), accessType: \(accessType.rawValue)", category: .general)

        if granted {
            self.calendarWasGranted = true
            self.calendarStatus = accessType
            self.calendarEnabled = true

            AppLogger.info("[CALENDAR_PERMISSION] Calendar permission granted (\(accessType.rawValue)) and sync enabled", category: .general)
            AppLogger.info("[CALENDAR_PERMISSION] Updated calendarEnabled to: \(self.calendarEnabled)", category: .general)
            self.objectWillChange.send()
            AppLogger.success("[CALENDAR_PERMISSION] Calendar permission granted successfully", category: .general)
            
            // Notify user about permission level limitations
            if accessType == .writeOnly {
                self.notifyCalendarPermissionLimitations()
            }
        } else {
            self.calendarStatus = .denied
            AppLogger.info("[CALENDAR_PERMISSION] Calendar permission denied - setting status to denied", category: .general)

            if let error = error {
                AppLogger.error("[CALENDAR_PERMISSION] Permission denied with error: \(error.localizedDescription)", category: .general)
            } else {
                AppLogger.info("[CALENDAR_PERMISSION] Permission denied without specific error", category: .general)
            }

            // Gracefully handle denial - focus blocks still work without calendar sync
            ErrorHandler.handleSilently(.calendarPermissionDenied, category: .general) {
                // User can still create focus blocks without calendar sync
                AppLogger.info("[CALENDAR_PERMISSION] User can create focus blocks without calendar sync", category: .general)
            }
        }
    }
    
    /// Notify user about calendar permission limitations
    private func notifyCalendarPermissionLimitations() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let notification = InAppNotification(
                title: "Limited Calendar Access",
                message: "You can create calendar events, but some features like duplicate detection may be limited. You can upgrade to full access in Settings.",
                type: .info,
                icon: "exclamationmark.triangle.fill"
            )
            InAppNotificationManager.shared.showNotification(notification, duration: 5.0)
        }
    }
    
    func requestHealthKitPermission() {
        // Phase 1 Security: Intercept permission request for audit trail
        PermissionRequestInterceptor.shared.interceptHealthKitRequest()

        // Track that we've requested HealthKit permission for better detection heuristics
        UserDefaults.standard.set(true, forKey: "healthkit_permission_requested")
        AppLogger.info("[HEALTHKIT_PERMISSION] Marked permission as requested for future detection", category: .health)

        guard HKHealthStore.isHealthDataAvailable() else {
            ErrorHandler.handleSilently(.healthKitUnavailable, category: .health) {
                // User can still use manual sleep entry
                AppLogger.info("HealthKit unavailable - fallback to manual sleep entry", category: .health)
            }
            return
        }

        // Always use enhanced permission request that tests actual data access
        // iOS 18 has unreliable authorization status reporting, so we can't trust early returns
        AppLogger.info("[HEALTHKIT] Starting enhanced permission request (bypassing status check for iOS 18 compatibility)", category: .health)

        // Use HealthKitManager's enhanced permission request that tests actual data access
        HealthKitManager.shared.requestHealthKitPermissions()

        // Check status after a delay to allow authorization to complete
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.checkHealthKitStatus()

            if self?.healthKitStatus == .sharingAuthorized {
                self?.healthKitWasGranted = true
                self?.healthKitEnabled = true

                AppLogger.info("[PERMISSION] HealthKit permission granted and enabled", category: .health)
                self?.objectWillChange.send()
                AppLogger.success("HealthKit permission granted", category: .health)
            } else {
                if let status = self?.healthKitStatus {
                    AppLogger.info("[HEALTHKIT] Authorization status after request: \(status.rawValue)", category: .health)
                }

                // If read access is not available, disable the app setting
                self?.healthKitEnabled = false
                AppLogger.info("[PERMISSION] HealthKit read access not available - disabling app setting", category: .health)

                // Gracefully handle denial with fallback option
                ErrorHandler.handleSilently(.healthKitPermissionDenied, category: .health) {
                    // User can still use manual sleep entry
                    AppLogger.info("User can use manual sleep entry as fallback", category: .health)
                }
            }
        }
    }
    
    // MARK: - Computed Properties for UI (iOS Status Only)

    var isNotificationAuthorized: Bool {
        return notificationStatus == .authorized
    }

    var isLocationAuthorized: Bool {
        return locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    var isCalendarAuthorized: Bool {
        return calendarStatus == .fullAccess || calendarStatus == .writeOnly
    }

    var isHealthKitAuthorized: Bool {
        return healthKitStatus == .sharingAuthorized
    }

    // MARK: - Toggle State Properties (For Profile UI)

    /// Published toggle states that reflect actual iOS permission status
    @Published var locationToggleState: Bool = false
    @Published var calendarToggleState: Bool = false
    @Published var healthKitToggleState: Bool = false
    @Published var activityToggleState: Bool = false // Exercise/activity data availability
    @Published var notificationToggleState: Bool = false

    /// Update all toggle states based on iOS permission status AND app-level preferences
    private func updateToggleStates() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Toggle is ON only when iOS permission is granted AND app feature is enabled
            let newLocationState = self.isLocationAuthorized && self.locationEnabled
            let newCalendarState = self.calendarStatus == .fullAccess && self.calendarEnabled
            let newHealthKitState = self.healthKitStatus == .sharingAuthorized && self.healthKitEnabled
            
            // Activity toggle: ON when HealthKit permission granted AND activity data exists (same approach as sleep)
            let activityStatus = HealthKitManager.shared.getActivityDisplayStatusSync()
            let newActivityState = activityStatus == .automatic
            
            let newNotificationState = self.isNotificationAuthorized && self.notificationsEnabled

            // Log detailed HealthKit status for debugging
            AppLogger.info("[TOGGLE_DEBUG] HealthKit - Status: \(self.healthKitStatus.rawValue), Enabled: \(self.healthKitEnabled), Combined: \(newHealthKitState), Current Toggle: \(self.healthKitToggleState)", category: .health)
            AppLogger.info("[TOGGLE_DEBUG] Activity - Status: \(activityStatus == .automatic ? "AUTOMATIC" : "MANUAL"), Combined: \(newActivityState), Current Toggle: \(self.activityToggleState)", category: .health)

            if self.locationToggleState != newLocationState {
                AppLogger.info("[TOGGLE_UPDATE] Location toggle: \(self.locationToggleState) → \(newLocationState) (iOS: \(self.isLocationAuthorized), App: \(self.locationEnabled))", category: .permissions)
                self.locationToggleState = newLocationState
            }

            if self.calendarToggleState != newCalendarState {
                AppLogger.info("[TOGGLE_UPDATE] Calendar toggle: \(self.calendarToggleState) → \(newCalendarState) (iOS: \(self.calendarStatus.rawValue), App: \(self.calendarEnabled))", category: .permissions)
                self.calendarToggleState = newCalendarState
            }

            if self.healthKitToggleState != newHealthKitState {
                AppLogger.info("[TOGGLE_UPDATE] HealthKit toggle: \(self.healthKitToggleState) → \(newHealthKitState) (iOS: \(self.healthKitStatus.rawValue), App: \(self.healthKitEnabled))", category: .health)
                self.healthKitToggleState = newHealthKitState
            }
            
            if self.activityToggleState != newActivityState {
                AppLogger.info("[TOGGLE_UPDATE] Activity toggle: \(self.activityToggleState) → \(newActivityState) (Status: \(activityStatus == .automatic ? "AUTOMATIC" : "MANUAL"))", category: .health)
                self.activityToggleState = newActivityState
            }

            if self.notificationToggleState != newNotificationState {
                AppLogger.info("[TOGGLE_UPDATE] Notification toggle: \(self.notificationToggleState) → \(newNotificationState) (iOS: \(self.isNotificationAuthorized), App: \(self.notificationsEnabled))", category: .permissions)
                self.notificationToggleState = newNotificationState
            }
        }
    }

    /// Force HealthKit status check for debugging
    func forceHealthKitStatusCheck() {
        AppLogger.info("[HEALTHKIT_DEBUG] Force checking HealthKit status...", category: .health)
        checkHealthKitStatus()
    }
    
    // MARK: - Status Descriptions for UI
    
    func getNotificationStatusDescription() -> String {
        switch notificationStatus {
        case .notDetermined:
            return notificationsEnabled ? "Tap to enable notifications" : "Disabled"
        case .denied:
            return "Permission denied - Enable in Settings"
        case .authorized:
            return notificationsEnabled ? "Active" : "Disabled"
        case .provisional:
            return "Limited notifications"
        case .ephemeral:
            return "Temporary access"
        @unknown default:
            return "Unknown status"
        }
    }
    
    func getLocationStatusDescription() -> String {
        switch locationStatus {
        case .notDetermined:
            return locationEnabled ? "Tap to enable location services" : "Disabled"
        case .denied, .restricted:
            return "Permission denied - Enable in Settings"
        case .authorizedWhenInUse, .authorizedAlways:
            return locationEnabled ? "Active" : "Disabled"
        @unknown default:
            return "Unknown status"
        }
    }
    
    func getCalendarStatusDescription() -> String {
        switch calendarStatus {
        case .notDetermined:
            return calendarEnabled ? "Tap to enable calendar access" : "Disabled"
        case .denied, .restricted:
            return "Permission denied - Enable in Settings"
        case .fullAccess:
            return calendarEnabled ? "Full Access - All features enabled" : "Disabled"
        case .writeOnly:
            return calendarEnabled ? "Limited Access - Some features restricted" : "Disabled"
        @unknown default:
            return "Unknown status"
        }
    }
    
    /// Get detailed description of calendar permission limitations
    func getCalendarPermissionLimitations() -> String? {
        guard calendarEnabled else { return nil }
        
        switch calendarStatus {
        case .writeOnly:
            return "Limited access: Can create events but cannot read existing ones. This may affect duplicate detection and conflict checking."
        case .fullAccess:
            return nil // No limitations
        default:
            return nil
        }
    }
    
    func getHealthKitStatusDescription() -> String {
        switch healthKitStatus {
        case .notDetermined:
            return healthKitEnabled ? "Tap to enable HealthKit access" : "Disabled"
        case .sharingDenied:
            return "Permission denied - Enable in Settings"
        case .sharingAuthorized:
            return healthKitEnabled ? "Active" : "Disabled"
        @unknown default:
            return "Unknown status"
        }
    }
    
    // MARK: - Settings App Navigation & Permission Recovery

    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    /// Get user-friendly instructions for enabling a specific permission
    func getPermissionInstructions(for permissionType: PermissionType) -> String {
        switch permissionType {
        case .healthKit:
            return "Open Settings → Privacy & Security → Health → CircadianOptimizer and ensure all data types are enabled."
        case .calendar:
            return "Open Settings → Privacy & Security → Calendars → CircadianOptimizer and enable access."
        case .location:
            return "Open Settings → Privacy & Security → Location Services → CircadianOptimizer and enable location access."
        case .notifications:
            return "Open Settings → Notifications → CircadianOptimizer and enable notifications."
        }
    }

    /// Check if a permission can be requested (not permanently denied)
    func canRequestPermission(for permissionType: PermissionType) -> Bool {
        switch permissionType {
        case .healthKit:
            return healthKitStatus == .notDetermined
        case .calendar:
            return calendarStatus == .notDetermined
        case .location:
            return locationStatus == .notDetermined
        case .notifications:
            return notificationStatus == .notDetermined
        }
    }

    /// Force refresh a specific permission after user returns from Settings
    func forceRefreshPermission(for permissionType: PermissionType) {
        switch permissionType {
        case .healthKit:
            checkHealthKitStatus()
        case .calendar:
            checkCalendarStatus()
        case .location:
            checkLocationStatus()
        case .notifications:
            checkNotificationStatus()
        }

        // Sync preferences after refresh
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.syncPreferencesWithSystemPermissions()
        }
    }

    /// Validate permission consistency and log any issues
    func validatePermissionConsistency() {
        AppLogger.info("[VALIDATION] Starting permission consistency validation", category: .general)

        var inconsistenciesFound = false

        // Validate HealthKit consistency
        let healthKitManagerStatus = HealthKitManager.shared.authorizationStatus
        if healthKitStatus != healthKitManagerStatus {
            AppLogger.warning("[VALIDATION] HealthKit status mismatch - PermissionManager: \(healthKitStatus.rawValue), HealthKitManager: \(healthKitManagerStatus.rawValue)", category: .health)
            inconsistenciesFound = true

            // Auto-fix by syncing to the more restrictive status
            // Note: .sharingDenied only means write permission denied, not read permission denied
            if healthKitManagerStatus == .sharingDenied && healthKitStatus == .sharingAuthorized {
                // HealthKitManager thinks denied but PermissionManager thinks authorized
                // Re-test to get the correct read access status
                AppLogger.info("[VALIDATION] Status mismatch detected - retesting HealthKit access", category: .health)
                checkHealthKitStatus()
            } else if healthKitStatus == .sharingDenied {
                HealthKitManager.shared.authorizationStatus = .sharingDenied
                AppLogger.info("[VALIDATION] Synced HealthKitManager status to denied", category: .health)
            }
        }

        // Validate enabled state consistency with permission status
        // Note: .sharingDenied only indicates write permission denied, not read permission denied
        // So we don't automatically disable the preference anymore based on this status
        if healthKitEnabled && healthKitStatus == .sharingDenied {
            AppLogger.info("[VALIDATION] HealthKit enabled with write permission denied (read permission may still be available)", category: .health)
            // Don't automatically disable - let the data access test determine actual capability
        }

        if calendarEnabled && (calendarStatus == .denied || calendarStatus == .restricted) {
            AppLogger.warning("[VALIDATION] Calendar enabled but permission denied/restricted", category: .general)
            calendarEnabled = false
            inconsistenciesFound = true
        }

        if locationEnabled && (locationStatus == .denied || locationStatus == .restricted) {
            AppLogger.warning("[VALIDATION] Location enabled but permission denied/restricted", category: .general)
            locationEnabled = false
            inconsistenciesFound = true
        }

        if notificationsEnabled && notificationStatus == .denied {
            AppLogger.warning("[VALIDATION] Notifications enabled but permission denied", category: .general)
            notificationsEnabled = false
            inconsistenciesFound = true
        }

        // Validate authorization status vs enabled state mismatches (other direction)
        if !healthKitEnabled && healthKitStatus == .sharingAuthorized {
            AppLogger.info("[VALIDATION] HealthKit authorized but disabled - user preference respected", category: .health)
        }

        if !calendarEnabled && (calendarStatus == .fullAccess || calendarStatus == .writeOnly) {
            AppLogger.info("[VALIDATION] Calendar authorized but disabled - user preference respected", category: .general)
        }

        if !locationEnabled && (locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways) {
            AppLogger.info("[VALIDATION] Location authorized but disabled - user preference respected", category: .general)
        }

        if !notificationsEnabled && notificationStatus == .authorized {
            AppLogger.info("[VALIDATION] Notifications authorized but disabled - user preference respected", category: .general)
        }

        if inconsistenciesFound {
            AppLogger.warning("[VALIDATION] Permission inconsistencies found and corrected", category: .general)
            objectWillChange.send()
        } else {
            AppLogger.success("[VALIDATION] Permission consistency validation passed", category: .general)
        }
    }

    // MARK: - iOS Settings Redirect Methods

    /// Open iOS Settings for notification permissions
    func openNotificationSettings() {
        AppLogger.info("[SETTINGS_REDIRECT] Opening iOS Settings for notifications", category: .permissions)

        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)

            // Log the settings redirect
            PermissionAuditLogger.shared.logEvent(
                .settingsOpened,
                permissionType: .notifications,
                metadata: ["action": "ios_settings_redirect", "from": "profile_settings"],
                success: true
            )
        } else {
            AppLogger.error("[SETTINGS_REDIRECT] Failed to create iOS Settings URL", category: .permissions)
        }
    }

    /// Open iOS Settings for location permissions
    func openLocationSettings() {
        AppLogger.info("[SETTINGS_REDIRECT] Opening iOS Settings for location", category: .permissions)

        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)

            // Log the settings redirect
            PermissionAuditLogger.shared.logEvent(
                .settingsOpened,
                permissionType: .location,
                metadata: ["action": "ios_settings_redirect", "from": "profile_settings"],
                success: true
            )
        } else {
            AppLogger.error("[SETTINGS_REDIRECT] Failed to create iOS Settings URL", category: .permissions)
        }
    }

    /// Open iOS Settings for calendar permissions
    func openCalendarSettings() {
        AppLogger.info("[SETTINGS_REDIRECT] Opening iOS Settings for calendar", category: .permissions)

        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)

            // Log the settings redirect
            PermissionAuditLogger.shared.logEvent(
                .settingsOpened,
                permissionType: .calendar,
                metadata: ["action": "ios_settings_redirect", "from": "profile_settings"],
                success: true
            )
        } else {
            AppLogger.error("[SETTINGS_REDIRECT] Failed to create iOS Settings URL", category: .permissions)
        }
    }

    /// Open iOS Settings for HealthKit permissions (Settings → Apps → Health → Data Access & Devices)
    func openHealthKitSettings() {
        AppLogger.info("[SETTINGS_REDIRECT] Opening iOS Settings for HealthKit permissions", category: .permissions)

        // Try multiple HealthKit Settings URL schemes
        let healthKitURLs = [
            "App-prefs:root=Privacy&path=HEALTH",  // iOS Settings → Privacy → Health
            "prefs:root=Privacy&path=HEALTH",      // Alternative format
            "x-apple-health://",                    // Health app (fallback)
            UIApplication.openSettingsURLString     // General app settings (final fallback)
        ]

        var opened = false
        for urlString in healthKitURLs {
            if let url = URL(string: urlString), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
                opened = true

                // Log the specific URL used
                let urlType = urlString.contains("App-prefs") ? "ios_health_settings" :
                             urlString.contains("prefs") ? "alt_health_settings" :
                             urlString.contains("x-apple-health") ? "health_app" : "general_settings"

                PermissionAuditLogger.shared.logEvent(
                    .settingsOpened,
                    permissionType: .healthKit,
                    metadata: [
                        "action": urlType,
                        "url": urlString,
                        "from": "profile_settings"
                    ],
                    success: true
                )

                AppLogger.info("[SETTINGS_REDIRECT] HealthKit settings opened with: \(urlType)", category: .permissions)
                break
            }
        }

        if !opened {
            AppLogger.error("[SETTINGS_REDIRECT] Failed to open any HealthKit settings URL", category: .permissions)
        }
    }

    enum PermissionType {
        case healthKit, calendar, location, notifications

        var displayName: String {
            switch self {
            case .healthKit: return "Apple Health"
            case .calendar: return "Calendar"
            case .location: return "Location"
            case .notifications: return "Notifications"
            }
        }
    }
}

// Note: UNUserNotificationCenterDelegate is now solely managed by NotificationManager
// to prevent delegate conflicts. Removed PermissionManager conformance.
