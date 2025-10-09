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
        }
    }
    @Published var locationStatus: CLAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] locationStatus changed: \(oldValue.rawValue) → \(locationStatus.rawValue)", category: .general)
        }
    }
    @Published var calendarStatus: EKAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] calendarStatus changed: \(oldValue.rawValue) → \(calendarStatus.rawValue)", category: .general)
        }
    }
    @Published var healthKitStatus: HKAuthorizationStatus = .notDetermined {
        didSet {
            AppLogger.debug("[PERMISSION_STATUS] healthKitStatus changed: \(oldValue.rawValue) → \(healthKitStatus.rawValue)", category: .general)
        }
    }
    
    // MARK: - Permission Preferences (User's choice to enable/disable)
    
    @Published var notificationsEnabled: Bool {
        didSet {
            AppLogger.debug("[PERMISSION_STATE] notificationsEnabled changed: \(oldValue) → \(notificationsEnabled) [Thread: \(Thread.isMainThread ? "main" : "background")]", category: .general)
            UserDefaults.standard.set(notificationsEnabled, forKey: UserPreferencesManager.Keys.notificationsEnabled)
            if notificationsEnabled && notificationStatus == .notDetermined {
                requestNotificationPermission()
            }
        }
    }
    
    @Published var locationEnabled: Bool {
        didSet {
            AppLogger.debug("[PERMISSION_STATE] locationEnabled changed: \(oldValue) → \(locationEnabled) [Thread: \(Thread.isMainThread ? "main" : "background")]", category: .general)
            UserDefaults.standard.set(locationEnabled, forKey: UserPreferencesManager.Keys.locationEnabled)
            // Only request permission if user explicitly enables it
            if locationEnabled && locationStatus == .notDetermined {
                requestLocationPermission()
            }
        }
    }
    
    @Published var calendarEnabled: Bool {
        didSet {
            AppLogger.debug("[PERMISSION_STATE] calendarEnabled changed: \(oldValue) → \(calendarEnabled) [Thread: \(Thread.isMainThread ? "main" : "background")]", category: .general)
            UserDefaults.standard.set(calendarEnabled, forKey: UserPreferencesManager.Keys.calendarEnabled)
            if calendarEnabled && calendarStatus == .notDetermined {
                requestCalendarPermission()
            }
        }
    }
    
    @Published var healthKitEnabled: Bool {
        didSet {
            AppLogger.debug("[PERMISSION_STATE] healthKitEnabled changed: \(oldValue) → \(healthKitEnabled) [Thread: \(Thread.isMainThread ? "main" : "background")]", category: .general)
            UserDefaults.standard.set(healthKitEnabled, forKey: UserPreferencesManager.Keys.healthKitEnabled)
            if healthKitEnabled && healthKitStatus == .notDetermined {
                requestHealthKitPermission()
            }
        }
    }
    
    // MARK: - Notification Sub-categories
    
    @Published var energyDipNotifications: Bool {
        didSet { UserDefaults.standard.set(energyDipNotifications, forKey: UserPreferencesManager.Keys.energyDipNotifications) }
    }
    
    @Published var mealTimeNotifications: Bool {
        didSet { UserDefaults.standard.set(mealTimeNotifications, forKey: UserPreferencesManager.Keys.mealTimeNotifications) }
    }
    
    @Published var focusBlockReminders: Bool {
        didSet { UserDefaults.standard.set(focusBlockReminders, forKey: UserPreferencesManager.Keys.focusBlockReminders) }
    }
    
    @Published var streakReminders: Bool {
        didSet { UserDefaults.standard.set(streakReminders, forKey: UserPreferencesManager.Keys.streakReminders) }
    }
    
    @Published var sleepDebtAlerts: Bool {
        didSet { UserDefaults.standard.set(sleepDebtAlerts, forKey: UserPreferencesManager.Keys.sleepDebtAlerts) }
    }
    
    // MARK: - Private Properties

    private let notificationCenter = UNUserNotificationCenter.current()
    private let locationManager = CLLocationManager()
    private let eventStore = EKEventStore()
    private let healthStore = HKHealthStore()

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
        // Load user preferences - default to true for notifications to enable by default
        self.notificationsEnabled = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.notificationsEnabled) as? Bool ?? true
        self.locationEnabled = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.locationEnabled) as? Bool ?? false
        self.calendarEnabled = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.calendarEnabled) as? Bool ?? false
        self.healthKitEnabled = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.healthKitEnabled) as? Bool ?? false
        
        // Load notification sub-categories
        self.energyDipNotifications = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.energyDipNotifications) as? Bool ?? true
        self.mealTimeNotifications = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.mealTimeNotifications) as? Bool ?? true
        self.focusBlockReminders = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.focusBlockReminders) as? Bool ?? true
        self.streakReminders = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.streakReminders) as? Bool ?? true
        self.sleepDebtAlerts = UserDefaults.standard.object(forKey: UserPreferencesManager.Keys.sleepDebtAlerts) as? Bool ?? true
        
        super.init()
        
        // Set up delegates
        locationManager.delegate = self
        notificationCenter.delegate = self
        
        // Check current permission statuses
        checkAllPermissionStatuses()
        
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
        refreshPermissionStatuses()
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
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let currentStatus = EKEventStore.authorizationStatus(for: .event)

            // DEFENSIVE: In Simulator, EventKit has a bug where status reverts to .notDetermined
            // even after being granted. Once we've seen .authorized or .fullAccess, don't revert.
            if self.isSimulator && self.calendarWasGranted {
                if currentStatus == .notDetermined || currentStatus == .denied {
                    AppLogger.warning("[SIMULATOR_BUG] Calendar status attempted to revert from granted to \(currentStatus.rawValue) - BLOCKED", category: .general)
                    return // Don't update status - keep the granted one
                }
            }

            // Track if calendar was ever granted
            if currentStatus == .fullAccess || currentStatus == .authorized || currentStatus == .writeOnly {
                self.calendarWasGranted = true
            }

            self.calendarStatus = currentStatus
        }
    }
    
    private func checkHealthKitStatus() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
                self.healthKitStatus = .notDetermined
                return
            }

            let currentStatus = self.healthStore.authorizationStatus(for: sleepType)

            // DEFENSIVE: In Simulator, HealthKit has a bug where it returns .sharingDenied
            // even when permissions are granted in Settings. Once we've seen .sharingAuthorized,
            // don't revert to denied.
            if self.isSimulator && self.healthKitWasGranted {
                if currentStatus == .sharingDenied || currentStatus == .notDetermined {
                    AppLogger.warning("[SIMULATOR_BUG] HealthKit status attempted to revert from granted to \(currentStatus.rawValue) - BLOCKED", category: .general)
                    return // Don't update status - keep the granted one
                }
            }

            // Track if HealthKit was ever granted
            if currentStatus == .sharingAuthorized {
                self.healthKitWasGranted = true
            }

            self.healthKitStatus = currentStatus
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
        locationManager.requestWhenInUseAuthorization()
    }
    
    // MARK: - Location Permission Delegate

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async { [weak self] in
            self?.locationStatus = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self?.locationEnabled = true
                AppLogger.info("[PERMISSION] Location permission granted and enabled", category: .general)
                // Force UI update
                self?.objectWillChange.send()
            }
        }
    }
    
    func requestCalendarPermission() {
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if granted {
                    self.calendarWasGranted = true  // Track that permission was granted
                    self.calendarStatus = .fullAccess
                    self.calendarEnabled = true

                    if self.isSimulator {
                        AppLogger.warning("[SIMULATOR] Calendar permission granted - Note: Simulator has EventKit bugs that may cause permission to appear revoked. Test on real device for accurate behavior.", category: .general)
                    }

                    AppLogger.info("[PERMISSION] Calendar permission granted and sync enabled", category: .general)
                    // Force UI update
                    self.objectWillChange.send()
                    AppLogger.success("Calendar permission granted", category: .general)
                } else {
                    self.calendarStatus = .denied
                    // Gracefully handle denial - focus blocks still work without calendar sync
                    ErrorHandler.handleSilently(.calendarPermissionDenied, category: .general) {
                        // User can still create focus blocks without calendar sync
                        AppLogger.info("User can create focus blocks without calendar sync", category: .general)
                    }
                }
            }
        }
    }
    
    func requestHealthKitPermission() {
        guard HKHealthStore.isHealthDataAvailable() else {
            ErrorHandler.handleSilently(.healthKitUnavailable, category: .health) {
                // User can still use manual sleep entry
                AppLogger.info("HealthKit unavailable - fallback to manual sleep entry", category: .health)
            }
            return
        }

        // Request all health data types that the app uses
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let hrvType = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHRType = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let activeEnergyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) else {
            AppLogger.error("Failed to create HealthKit object types", category: .health)
            return
        }

        let typesToRead: Set<HKObjectType> = [sleepType, hrvType, restingHRType, activeEnergyType]

        healthStore.requestAuthorization(toShare: nil, read: typesToRead) { [weak self] success, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if success {
                    self.healthKitWasGranted = true  // Track that permission was granted
                    self.healthKitStatus = .sharingAuthorized
                    self.healthKitEnabled = true

                    // Sync with HealthKitManager singleton and trigger data load
                    HealthKitManager.shared.authorizationStatus = .sharingAuthorized
                    HealthKitManager.shared.loadHealthData()

                    if self.isSimulator {
                        AppLogger.warning("[SIMULATOR] HealthKit permission granted - Note: Simulator has HealthKit bugs. Authorization status may show as 'denied' even when granted. Test on real device for accurate behavior.", category: .health)
                    }

                    AppLogger.info("[PERMISSION] HealthKit permission granted and enabled", category: .health)
                    // Force UI update
                    self.objectWillChange.send()
                    AppLogger.success("HealthKit permission granted", category: .health)
                } else {
                    self.healthKitStatus = .sharingDenied

                    // Sync with HealthKitManager singleton
                    HealthKitManager.shared.authorizationStatus = .sharingDenied

                    // Gracefully handle denial with fallback option
                    ErrorHandler.handleSilently(.healthKitPermissionDenied, category: .health) {
                        // User can still use manual sleep entry
                        AppLogger.info("User can use manual sleep entry as fallback", category: .health)
                    }
                }
            }
        }
    }
    
    // MARK: - Computed Properties for UI

    var isNotificationAuthorized: Bool {
        return notificationStatus == .authorized && notificationsEnabled
    }

    var isLocationAuthorized: Bool {
        return (locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways) && locationEnabled
    }

    var isCalendarAuthorized: Bool {
        return (calendarStatus == .fullAccess || calendarStatus == .writeOnly) && calendarEnabled
    }

    var isHealthKitAuthorized: Bool {
        return healthKitStatus == .sharingAuthorized && healthKitEnabled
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
        case .fullAccess, .writeOnly:
            return calendarEnabled ? "Active" : "Disabled"
        @unknown default:
            return "Unknown status"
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
    
    // MARK: - Settings App Navigation
    
    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension PermissionManager: CLLocationManagerDelegate {
    // locationManager(_:didChangeAuthorization:) is implemented in the main class
}

// MARK: - UNUserNotificationCenterDelegate

extension PermissionManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        // Handle notification actions
        completionHandler()
    }
}
