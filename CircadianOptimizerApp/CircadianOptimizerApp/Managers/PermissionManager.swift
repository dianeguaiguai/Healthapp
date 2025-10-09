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
    
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined
    @Published var locationStatus: CLAuthorizationStatus = .notDetermined
    @Published var calendarStatus: EKAuthorizationStatus = .notDetermined
    @Published var healthKitStatus: HKAuthorizationStatus = .notDetermined
    
    // MARK: - Permission Preferences (User's choice to enable/disable)
    
    @Published var notificationsEnabled: Bool {
        didSet { 
            UserDefaults.standard.set(notificationsEnabled, forKey: UserPreferencesManager.Keys.notificationsEnabled)
            if notificationsEnabled && notificationStatus == .notDetermined {
                requestNotificationPermission()
            }
        }
    }
    
    @Published var locationEnabled: Bool {
        didSet { 
            UserDefaults.standard.set(locationEnabled, forKey: UserPreferencesManager.Keys.locationEnabled)
            // Only request permission if user explicitly enables it
            if locationEnabled && locationStatus == .notDetermined {
                requestLocationPermission()
            }
        }
    }
    
    @Published var calendarEnabled: Bool {
        didSet { 
            UserDefaults.standard.set(calendarEnabled, forKey: UserPreferencesManager.Keys.calendarEnabled)
            if calendarEnabled && calendarStatus == .notDetermined {
                requestCalendarPermission()
            }
        }
    }
    
    @Published var healthKitEnabled: Bool {
        didSet { 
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
            self?.calendarStatus = EKEventStore.authorizationStatus(for: .event)
        }
    }
    
    private func checkHealthKitStatus() {
        DispatchQueue.main.async { [weak self] in
            guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
                self?.healthKitStatus = .notDetermined
                return
            }
            self?.healthKitStatus = self?.healthStore.authorizationStatus(for: sleepType) ?? .notDetermined
        }
    }
    
    // MARK: - Permission Requests
    
    func requestNotificationPermission() {
        notificationCenter.requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                if granted {
                    self?.notificationStatus = .authorized
                    // Auto-enable notifications when permission is granted
                    self?.notificationsEnabled = true
                    UserDefaults.standard.synchronize() // Force immediate save
                    
                    // Force UI update
                    self?.objectWillChange.send()
                    
                    // Trigger immediate notification scheduling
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
            // Auto-enable location services when permission is granted
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self?.locationEnabled = true
                // Force UI update
                self?.objectWillChange.send()
            }
        }
    }
    
    func requestCalendarPermission() {
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            DispatchQueue.main.async {
                if granted {
                    self?.calendarStatus = .fullAccess
                    // Auto-enable calendar sync when permission is granted
                    self?.calendarEnabled = true
                    UserDefaults.standard.synchronize() // Force immediate save
                    // Force UI update
                    self?.objectWillChange.send()
                    AppLogger.success("Calendar permission granted", category: .general)
                } else {
                    self?.calendarStatus = .denied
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
        
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            AppLogger.error("Failed to create sleep analysis type", category: .health)
            return
        }
        healthStore.requestAuthorization(toShare: nil, read: [sleepType]) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.healthKitStatus = .sharingAuthorized
                    // Auto-enable HealthKit when permission is granted
                    self?.healthKitEnabled = true
                    // Force UI update
                    self?.objectWillChange.send()
                    AppLogger.success("HealthKit permission granted", category: .health)
                } else {
                    self?.healthKitStatus = .sharingDenied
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
