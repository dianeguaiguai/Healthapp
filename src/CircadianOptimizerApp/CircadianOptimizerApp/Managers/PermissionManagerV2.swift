import Foundation
import SwiftUI
import UserNotifications
import CoreLocation
import EventKit
import HealthKit

/// Clean, simple permission management system inspired by Rise Sleep's UX patterns
/// This replaces the complex legacy permission system with a straightforward approach
class PermissionManagerV2: NSObject, ObservableObject {
    static let shared = PermissionManagerV2()

    // MARK: - Permission States

    /// Simple permission states for each feature
    enum PermissionState {
        case notRequested    // Never asked user
        case granted         // User granted permission
        case denied          // User denied permission
        case restricted      // System restriction (parental controls, etc.)
    }

    // MARK: - Published Permission States

    @Published var locationState: PermissionState = .notRequested
    @Published var notificationState: PermissionState = .notRequested
    @Published var calendarState: PermissionState = .notRequested
    @Published var healthKitState: PermissionState = .notRequested

    // MARK: - App-Level Feature Toggles

    /// Whether user wants to use location-based features (can be disabled even if permission granted)
    @Published var locationEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(locationEnabled, forKey: "v2_locationEnabled")
        }
    }

    /// Whether user wants to receive notifications (can be disabled even if permission granted)
    @Published var notificationsEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "v2_notificationsEnabled")
        }
    }

    /// Whether user wants to sync with calendar (can be disabled even if permission granted)
    @Published var calendarEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(calendarEnabled, forKey: "v2_calendarEnabled")
        }
    }

    // Track explicit user denials during onboarding (persisted across app launches)
    @AppStorage("calendarExplicitlyDenied") private var calendarExplicitlyDenied = false

    // Track what calendar permission level the user actually chose (separate from iOS status)
    @AppStorage("userCalendarPermissionChoice") private var userCalendarPermissionChoice: String = "none"

    /// Set the calendar explicit denial flag (for onboarding flow)
    func setCalendarExplicitlyDenied(_ denied: Bool) {
        calendarExplicitlyDenied = denied
        AppLogger.info("📅 Calendar explicit denial flag set to: \(denied)", category: .permissions)
    }

    /// Set the user's calendar permission choice (for accurate status display)
    private func setUserCalendarPermissionChoice(_ choice: String) {
        DispatchQueue.main.async {
            self.userCalendarPermissionChoice = choice
            AppLogger.info("📅 User calendar permission choice set to: \(choice)", category: .permissions)
        }
    }

    /// Mark that user explicitly denied calendar permission
    func setCalendarUserDenied() {
        setUserCalendarPermissionChoice("denied")
    }

    /// Whether user wants to sync with HealthKit (can be disabled even if permission granted)
    @Published var healthKitEnabled: Bool = false {
        didSet {
            UserDefaults.standard.set(healthKitEnabled, forKey: "v2_healthKitEnabled")
        }
    }

    // MARK: - System Dependencies

    private let notificationCenter = UNUserNotificationCenter.current()
    private let eventStore = EKEventStore()
    private let healthStore = HKHealthStore()
    private let locationManager = CLLocationManager()

    // Store continuation for location permission requests to prevent deallocation
    private var locationPermissionContinuation: CheckedContinuation<Bool, Never>?

    // MARK: - Initialization

    override init() {
        // Load user preferences
        self.locationEnabled = UserDefaults.standard.object(forKey: "v2_locationEnabled") as? Bool ?? false
        self.notificationsEnabled = UserDefaults.standard.object(forKey: "v2_notificationsEnabled") as? Bool ?? false
        self.calendarEnabled = UserDefaults.standard.object(forKey: "v2_calendarEnabled") as? Bool ?? false
        self.healthKitEnabled = UserDefaults.standard.object(forKey: "v2_healthKitEnabled") as? Bool ?? false

        super.init()

        // Set up location manager delegate
        locationManager.delegate = self

        // Add app lifecycle listener to detect when returning from Settings
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        // Check current permission states
        checkAllPermissionStates()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleAppDidBecomeActive() {
        AppLogger.info("🔄 App became active - checking if permission states need refresh", category: .permissions)
        // Refresh permission states when app becomes active (likely returning from Settings)
        // Add a longer delay since the user might have just changed permissions in iOS Settings
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            AppLogger.info("🔄 Auto-refreshing permission states after app became active", category: .permissions)

            // Store previous states to detect changes
            let previousCalendarState = self.calendarState
            let previousLocationState = self.locationState
            let previousNotificationState = self.notificationState
            let previousHealthKitState = self.healthKitState

            AppLogger.info("🏥 Previous HealthKit state before refresh: \(previousHealthKitState)", category: .permissions)

            self.checkLocationState()
            self.checkNotificationState()
            self.checkCalendarState()
            self.checkHealthKitState()

            AppLogger.info("🏥 New HealthKit state after refresh: \(self.healthKitState)", category: .permissions)

            // Force UI update if any state changed
            if previousCalendarState != self.calendarState ||
               previousLocationState != self.locationState ||
               previousNotificationState != self.notificationState ||
               previousHealthKitState != self.healthKitState {
                AppLogger.info("🔄 Permission states changed after app became active - forcing UI update", category: .permissions)
                DispatchQueue.main.async {
                    self.objectWillChange.send()
                }
            } else {
                AppLogger.info("🔄 No permission state changes detected after app became active", category: .permissions)
            }
        }
    }

    // MARK: - Permission State Checking

    /// Check all permission states and update published properties
    func checkAllPermissionStates() {
        // Only check permission states if we're not in onboarding mode
        // This prevents automatic permission checks from interfering with onboarding flow
        guard !isInOnboardingMode() else {
            AppLogger.info("🔄 Skipping automatic permission checks during onboarding", category: .permissions)
            return
        }
        
        checkLocationState()
        checkNotificationState()
        checkCalendarState()
        checkHealthKitState()
    }
    
    /// Check if the app is currently in onboarding mode
    private func isInOnboardingMode() -> Bool {
        return UserPreferencesManager.shared.isFirstTime && !UserPreferencesManager.shared.hasCompletedOnboarding
    }
    
    /// Force refresh all permission states (useful when returning from iOS Settings)
    func refreshAllPermissionStates() {
        AppLogger.info("🔄 Refreshing all permission states", category: .permissions)
        // Always refresh when explicitly called (e.g., from settings)
        // Increased delay to ensure iOS has updated all authorization statuses
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            AppLogger.info("🔄 Executing permission state refresh after 1.0s delay", category: .permissions)
            self.checkLocationState()
            self.checkNotificationState()
            self.checkCalendarState()
            self.checkHealthKitState()
        }
    }
    
    /// Force refresh calendar state specifically (useful for debugging calendar permission issues)
    func refreshCalendarState() {
        AppLogger.info("📅 Force refreshing calendar state", category: .permissions)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            AppLogger.info("📅 Executing calendar state refresh", category: .permissions)
            self.checkCalendarState()
        }
    }

    /// Force refresh HealthKit state specifically (useful for debugging HealthKit permission issues)
    func refreshHealthKitState() {
        AppLogger.info("🏥 Force refreshing HealthKit state", category: .permissions)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            AppLogger.info("🏥 Executing HealthKit state refresh", category: .permissions)
            self.checkHealthKitState()
        }
    }

    private func checkLocationState() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            switch self.locationManager.authorizationStatus {
            case .notDetermined:
                self.locationState = .notRequested
            case .denied:
                self.locationState = .denied
            case .restricted:
                self.locationState = .restricted
            case .authorizedWhenInUse, .authorizedAlways:
                self.locationState = .granted
            @unknown default:
                self.locationState = .notRequested
            }
        }
    }

    private func checkNotificationState() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self = self else { return }

                switch settings.authorizationStatus {
                case .notDetermined:
                    self.notificationState = .notRequested
                case .denied:
                    self.notificationState = .denied
                case .authorized, .provisional, .ephemeral:
                    self.notificationState = .granted
                @unknown default:
                    self.notificationState = .notRequested
                }
            }
        }
    }

    private func checkCalendarState() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            let previousState = self.calendarState

            let status = EKEventStore.authorizationStatus(for: .event)
            AppLogger.info("📅 Calendar authorization status: \(status.rawValue) (enum: \(status))", category: .permissions)

            // Enhanced debugging for calendar state mapping
            let statusDescription: String
            let newState: PermissionState

            // Check if user explicitly denied calendar during onboarding
            if self.calendarExplicitlyDenied && status == .notDetermined {
                // User explicitly chose "Do Not Allow" but iOS never recorded it
                statusDescription = "explicitlyDenied"
                newState = .denied
                AppLogger.info("📅 Calendar permission was explicitly denied by user during onboarding - maintaining denied state", category: .permissions)
            } else {
                switch status {
                case .notDetermined:
                    // Special case: If calendar is enabled and we're currently in granted state,
                    // iOS status might not have updated yet after permission grant
                    // Don't downgrade from granted to notRequested in this case
                    if self.calendarEnabled && self.calendarState == .granted {
                        statusDescription = "notDetermined (but granted - iOS status pending update)"
                        newState = .granted
                        AppLogger.info("📅 Calendar status is notDetermined but feature is enabled - maintaining granted state (iOS status may be pending update)", category: .permissions)
                    } else {
                        statusDescription = "notDetermined"
                        newState = .notRequested
                    }
                case .denied:
                    statusDescription = "denied"
                    newState = .denied
                case .restricted:
                    statusDescription = "restricted"
                    newState = .restricted
                case .fullAccess:
                    statusDescription = "fullAccess"
                    newState = .granted
                    // Clear the explicit denial flag if user has granted permission through iOS Settings
                    self.calendarExplicitlyDenied = false
                case .writeOnly:
                    statusDescription = "writeOnly"
                    newState = .granted
                    // Clear the explicit denial flag if user has granted permission through iOS Settings
                    self.calendarExplicitlyDenied = false
                @unknown default:
                    statusDescription = "unknown(\(status.rawValue))"
                    newState = .notRequested
                }
            }

            // Log state change if it's different
            if self.calendarState != newState {
                AppLogger.info("📅 Calendar state CHANGED: \(self.calendarState) → \(newState)", category: .permissions)
                
                // Force UI update when state changes
                DispatchQueue.main.async {
                    self.objectWillChange.send()
                }
            }

            self.calendarState = newState
            AppLogger.info("📅 Calendar state mapping: iOS=\(statusDescription) → App=\(self.calendarState) → UI='\(self.getCalendarStatusDescription())'", category: .permissions)
            
            // Always trigger UI update for calendar state changes
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }

            if status == .fullAccess || status == .writeOnly {
                AppLogger.info("📅 Calendar access granted (fullAccess: \(status == .fullAccess), writeOnly: \(status == .writeOnly))", category: .permissions)
                
                // Automatically enable calendar feature when permission is granted
                if !self.calendarEnabled {
                    AppLogger.info("📅 Auto-enabling calendar feature since permission was granted", category: .permissions)
                    self.calendarEnabled = true
                }
                
                // Trigger immediate sync when calendar permission becomes granted.
                if previousState != .granted {
                    self.triggerImmediateCalendarSync()
                }
            } else if status == .denied || (self.calendarExplicitlyDenied && status == .notDetermined) {
                AppLogger.info("📅 Calendar access DENIED - this should show 'Permission denied' in UI", category: .permissions)
            }
        }
    }
    
    private func triggerImmediateCalendarSync() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            CalendarManager.shared.forceLoadTodayEvents()
        }
    }

    private func checkHealthKitState() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            guard HKHealthStore.isHealthDataAvailable() else {
                AppLogger.info("🏥 HealthKit not available on device", category: .permissions)
                self.healthKitState = .restricted
                return
            }

            // Handle iOS Simulator - HealthKit queries always fail in simulator
            #if targetEnvironment(simulator)
            AppLogger.info("🏥 Running in iOS Simulator - HealthKit queries will fail, using conservative approach", category: .permissions)
            
            // In simulator, assume permission is not requested unless we have evidence otherwise
            // This prevents false "denied" states when queries fail due to simulator limitations
            let sleepAuthStatus = self.healthStore.authorizationStatus(for: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!)
            AppLogger.info("🏥 Simulator iOS authorization status: \(sleepAuthStatus.rawValue)", category: .permissions)
            
            if sleepAuthStatus == .sharingDenied {
                // Only trust explicit denial in simulator
                AppLogger.info("🏥 Simulator: iOS explicitly reports permission denied", category: .permissions)
                if self.healthKitState != .denied {
                    AppLogger.info("🏥 HealthKit state CHANGED: \(self.healthKitState) → denied", category: .permissions)
                }
                self.healthKitState = .denied
                AppLogger.info("🏥 HealthKit final state: iOS=denied → App=denied → UI='\(self.getHealthKitStatusDescription())'", category: .permissions)
            } else {
                // For all other cases in simulator, assume not requested
                AppLogger.info("🏥 Simulator: Assuming permission not requested (simulator limitations)", category: .permissions)
                if self.healthKitState != .notRequested {
                    AppLogger.info("🏥 HealthKit state CHANGED: \(self.healthKitState) → notRequested", category: .permissions)
                }
                self.healthKitState = .notRequested
                AppLogger.info("🏥 HealthKit final state: iOS=\(sleepAuthStatus.rawValue) → App=notRequested → UI='\(self.getHealthKitStatusDescription())'", category: .permissions)
            }
            return
            #endif

            // Check iOS authorization status first (but don't trust it completely)
            let deviceSleepAuthStatus = self.healthStore.authorizationStatus(for: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!)
            AppLogger.info("🏥 iOS authorization status: \(deviceSleepAuthStatus.rawValue) (\(deviceSleepAuthStatus == .sharingAuthorized ? "authorized" : deviceSleepAuthStatus == .sharingDenied ? "denied" : "notDetermined"))", category: .permissions)

            // If iOS says explicitly denied, trust it
            if deviceSleepAuthStatus == .sharingDenied {
                AppLogger.info("🏥 iOS explicitly reports permission denied - trusting iOS status", category: .permissions)
                if self.healthKitState != .denied {
                    AppLogger.info("🏥 HealthKit state CHANGED: \(self.healthKitState) → denied", category: .permissions)
                }
                self.healthKitState = .denied
                AppLogger.info("🏥 HealthKit final state: iOS=denied → App=denied → UI='\(self.getHealthKitStatusDescription())'", category: .permissions)
                return
            }

            // For all other cases (including .sharingAuthorized), test with actual queries
            // This is necessary because iOS 18 has unreliable authorization status reporting
            AppLogger.info("🏥 Testing actual data access with queries (iOS status unreliable)", category: .permissions)

            // Use query-based approach to test actual data access
            let dataTypes: [HKObjectType] = [
                HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
                HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!,
                HKObjectType.quantityType(forIdentifier: .restingHeartRate)!,
                HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
            ]

            let group = DispatchGroup()
            var queryResults: [String: (success: Bool, hasData: Bool, error: String?)] = [:]

            for dataType in dataTypes {
                group.enter()
                let predicate = HKQuery.predicateForSamples(withStart: Calendar.current.date(byAdding: .day, value: -7, to: Date()), end: Date(), options: .strictStartDate)
                let query = HKSampleQuery(sampleType: dataType as! HKSampleType, predicate: predicate, limit: 1, sortDescriptors: nil) { _, samples, error in
                    let typeName = dataType.identifier
                    if let error = error {
                        AppLogger.info("🏥 Query for \(typeName) failed: \(error.localizedDescription)", category: .permissions)
                        queryResults[typeName] = (success: false, hasData: false, error: error.localizedDescription)
                    } else {
                        let sampleCount = samples?.count ?? 0
                        AppLogger.info("🏥 Query for \(typeName) succeeded: \(sampleCount) samples", category: .permissions)
                        queryResults[typeName] = (success: true, hasData: sampleCount > 0, error: nil)
                    }
                    group.leave()
                }
                self.healthStore.execute(query)
            }

            group.notify(queue: .main) {
                AppLogger.info("🏥 Query analysis: \(queryResults.count) queries completed", category: .permissions)

                let successfulQueries = queryResults.values.filter { $0.success }
                let failedQueries = queryResults.values.filter { !$0.success }
                let queriesWithData = queryResults.values.filter { $0.success && $0.hasData }

                AppLogger.info("🏥 Results - Successful: \(successfulQueries.count), Failed: \(failedQueries.count), With Data: \(queriesWithData.count)", category: .permissions)

                // Use the same sophisticated logic as PermissionManager for consistency
                let finalState: PermissionState

                // Check for explicit permission errors first
                let permissionErrors = failedQueries.filter { result in
                    guard let error = result.error else { return false }
                    let errorLower = error.lowercased()
                    return errorLower.contains("authorization") || errorLower.contains("permission") || errorLower.contains("not authorized")
                }

                if !permissionErrors.isEmpty {
                    AppLogger.info("🏥 HealthKit DENIED - Found explicit permission errors: \(permissionErrors.count)", category: .permissions)
                    finalState = .denied
                } else if successfulQueries.count == queryResults.count {
                    // All queries succeeded - this means read permission is granted
                    if queriesWithData.isEmpty {
                        // Permission granted but no health data available
                        AppLogger.info("🏥 HealthKit GRANTED - All queries succeeded with no data (permission granted but no health data)", category: .permissions)
                        finalState = .granted
                    } else {
                        // Found data in at least one query - definitely have read permission
                        AppLogger.info("🏥 HealthKit GRANTED - Found data in \(queriesWithData.count) queries (read access confirmed with data)", category: .permissions)
                        finalState = .granted
                    }
                } else if failedQueries.count == queryResults.count {
                    // All queries failed - likely permission denied
                    AppLogger.info("🏥 HealthKit DENIED - All \(failedQueries.count) queries failed", category: .permissions)
                    finalState = .denied
                } else {
                    // Mixed results - use conservative approach
                    if queriesWithData.count > 0 {
                        // If we got data from some queries, permission is likely granted
                        AppLogger.info("🏥 HealthKit GRANTED - Mixed results but found some data (read access likely granted)", category: .permissions)
                        finalState = .granted
                    } else {
                        // No data and some failures - could be permission denied or system issues
                        // Use conservative approach - assume not requested unless we have evidence of permission
                        AppLogger.info("🏥 HealthKit NOT REQUESTED - Mixed results with no data (conservative approach)", category: .permissions)
                        finalState = .notRequested
                    }
                }

                // Log state change if it's different
                if self.healthKitState != finalState {
                    AppLogger.info("🏥 HealthKit state CHANGED: \(self.healthKitState) → \(finalState)", category: .permissions)

                    // Force UI update when HealthKit state changes
                    DispatchQueue.main.async {
                        self.objectWillChange.send()
                    }
                }

                self.healthKitState = finalState
                AppLogger.info("🏥 HealthKit final state: Queries=(success:\(successfulQueries.count), failed:\(failedQueries.count), data:\(queriesWithData.count)) → App=\(finalState) → UI='\(self.getHealthKitStatusDescription())'", category: .permissions)

                // Also sync with PermissionManager for consistency
                if finalState == .granted {
                    PermissionManager.shared.healthKitStatus = .sharingAuthorized
                    AppLogger.info("🏥 Synced PermissionManager status to authorized", category: .permissions)
                } else if finalState == .denied {
                    PermissionManager.shared.healthKitStatus = .sharingDenied
                    AppLogger.info("🏥 Synced PermissionManager status to denied", category: .permissions)
                }
            }
        }
    }


    // MARK: - Permission Requests

    /// Request location permission
    func requestLocationPermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            // Store the continuation so the delegate can access it
            locationPermissionContinuation = continuation

            AppLogger.info("📍 Requesting location permission from user", category: .permissions)
            locationManager.requestWhenInUseAuthorization()
        }
    }

    /// Request notification permission
    func requestNotificationPermission() async -> Bool {
        do {
            let granted = try await notificationCenter.requestAuthorization(options: [.alert, .badge, .sound])
            DispatchQueue.main.async {
                // Add a longer delay to ensure iOS has updated the authorization status
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    self.checkNotificationState()
                }
            }
            return granted
        } catch {
            return false
        }
    }

    /// Request calendar permission (write-only for iOS 17+, full access for iOS 16 and earlier)
    func requestCalendarPermission() async -> Bool {
        // Store user's choice before making the request (default to add events only for this method)
        setUserCalendarPermissionChoice("addEventsOnly")

        return await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                // Request write-only access for iOS 17+ to give users "Add Events Only" option
                eventStore.requestWriteOnlyAccessToEvents { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                        }
                        // Add a longer delay to ensure iOS has updated the authorization status
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            } else {
                // iOS 16 and earlier
                eventStore.requestAccess(to: .event) { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                        }
                        // Add a longer delay to ensure iOS has updated the authorization status
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            }
        }
    }
    
    /// Request calendar add events only permission (iOS 17+)
    func requestCalendarAddEventsOnlyPermission() async -> Bool {
        // Store user's choice before making the request
        setUserCalendarPermissionChoice("addEventsOnly")

        return await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                eventStore.requestWriteOnlyAccessToEvents { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                            // Immediately update state since we know permission was granted
                            // iOS status might not update immediately, so we set it optimistically
                            let currentStatus = EKEventStore.authorizationStatus(for: .event)
                            if currentStatus == .writeOnly || currentStatus == .fullAccess {
                                // iOS has already updated - use the actual status
                                self.checkCalendarState()
                            } else {
                                // iOS hasn't updated yet - set state optimistically based on callback
                                AppLogger.info("📅 Write-only permission granted but iOS status not yet updated (status: \(currentStatus.rawValue)) - setting state optimistically", category: .permissions)
                                self.calendarState = .granted
                                self.calendarEnabled = true
                                // Force UI update
                                self.objectWillChange.send()
                                
                                // Verify status after delay
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    self.checkCalendarState()
                                }
                            }
                        } else {
                            // Permission denied - check state normally
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            } else {
                // iOS 16 and earlier - fallback to full access
                eventStore.requestAccess(to: .event) { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                            // Immediately update state since we know permission was granted
                            let currentStatus = EKEventStore.authorizationStatus(for: .event)
                            if currentStatus == .fullAccess {
                                self.checkCalendarState()
                            } else {
                                // iOS hasn't updated yet - set state optimistically
                                AppLogger.info("📅 Calendar permission granted but iOS status not yet updated (status: \(currentStatus.rawValue)) - setting state optimistically", category: .permissions)
                                self.calendarState = .granted
                                self.calendarEnabled = true
                                self.objectWillChange.send()
                                
                                // Verify status after delay
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    self.checkCalendarState()
                                }
                            }
                        } else {
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            }
        }
    }
    
    /// Request calendar full access permission
    func requestCalendarFullAccessPermission() async -> Bool {
        // Store user's choice before making the request
        setUserCalendarPermissionChoice("fullAccess")

        return await withCheckedContinuation { continuation in
            if #available(iOS 17.0, *) {
                eventStore.requestFullAccessToEvents { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                            // Immediately update state since we know permission was granted
                            let currentStatus = EKEventStore.authorizationStatus(for: .event)
                            if currentStatus == .fullAccess || currentStatus == .writeOnly {
                                // iOS has already updated - use the actual status
                                self.checkCalendarState()
                            } else {
                                // iOS hasn't updated yet - set state optimistically
                                AppLogger.info("📅 Full access permission granted but iOS status not yet updated (status: \(currentStatus.rawValue)) - setting state optimistically", category: .permissions)
                                self.calendarState = .granted
                                self.calendarEnabled = true
                                self.objectWillChange.send()
                                
                                // Verify status after delay
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    self.checkCalendarState()
                                }
                            }
                        } else {
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            } else {
                // iOS 16 and earlier
                eventStore.requestAccess(to: .event) { granted, error in
                    DispatchQueue.main.async {
                        if granted {
                            self.triggerImmediateCalendarSync()
                            // Immediately update state since we know permission was granted
                            let currentStatus = EKEventStore.authorizationStatus(for: .event)
                            if currentStatus == .fullAccess {
                                self.checkCalendarState()
                            } else {
                                // iOS hasn't updated yet - set state optimistically
                                AppLogger.info("📅 Calendar permission granted but iOS status not yet updated (status: \(currentStatus.rawValue)) - setting state optimistically", category: .permissions)
                                self.calendarState = .granted
                                self.calendarEnabled = true
                                self.objectWillChange.send()
                                
                                // Verify status after delay
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    self.checkCalendarState()
                                }
                            }
                        } else {
                            self.checkCalendarState()
                        }
                        continuation.resume(returning: granted)
                    }
                }
            }
        }
    }

    /// Request all HealthKit permissions at once (used outside onboarding)
    func requestHealthKitPermission() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }

        guard let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate),
              let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
              let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
              let stepCount = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            AppLogger.error("[PERMISSION] ❌ Failed to create HealthKit object types", category: .permissions)
            return false
        }

        var readTypes: Set<HKObjectType> = [
            sleepAnalysis,
            heartRateVariability,
            restingHeartRate,
            heartRate,
            activeEnergyBurned,
            HKObjectType.workoutType(),
            stepCount
        ]
        
        if #available(iOS 17.0, *), let timeInDaylight = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) {
            readTypes.insert(timeInDaylight)
        }

        return await requestHealthKitTypes(readTypes)
    }
    
    /// Request only sleep-related HealthKit types (Sleep, HR, HRV, Resting HR)
    func requestHealthKitSleepPermission() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        
        guard let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
              let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
              let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN),
              let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate) else {
            return false
        }
        
        let readTypes: Set<HKObjectType> = [sleepAnalysis, heartRate, heartRateVariability, restingHeartRate]
        AppLogger.info("[PERMISSION] Requesting sleep-related HealthKit types", category: .permissions)
        return await requestHealthKitTypes(readTypes)
    }
    
    /// Request only exercise-related HealthKit types (Workouts, Active Energy, Steps)
    func requestHealthKitExercisePermission() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        
        guard let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned),
              let stepCount = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            return false
        }
        
        let readTypes: Set<HKObjectType> = [HKObjectType.workoutType(), activeEnergyBurned, stepCount]
        AppLogger.info("[PERMISSION] Requesting exercise-related HealthKit types", category: .permissions)
        return await requestHealthKitTypes(readTypes)
    }
    
    /// Request only light exposure HealthKit types (Time in Daylight — iOS 17+)
    func requestHealthKitLightPermission() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        
        if #available(iOS 17.0, *), let timeInDaylight = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) {
            let readTypes: Set<HKObjectType> = [timeInDaylight]
            AppLogger.info("[PERMISSION] Requesting light exposure HealthKit types", category: .permissions)
            return await requestHealthKitTypes(readTypes)
        }
        
        AppLogger.info("[PERMISSION] Time in Daylight not available on this device/OS", category: .permissions)
        return false
    }
    
    /// Shared helper to request a specific set of HealthKit types
    private func requestHealthKitTypes(_ readTypes: Set<HKObjectType>) async -> Bool {
        return await withCheckedContinuation { continuation in
            healthStore.requestAuthorization(toShare: nil, read: readTypes) { granted, error in
                DispatchQueue.main.async {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self.checkHealthKitState()
                    }
                    continuation.resume(returning: granted)
                }
            }
        }
    }

    // MARK: - Computed Properties for UI

    /// Whether location features are available (permission granted AND enabled)
    var isLocationAvailable: Bool {
        return locationState == .granted && locationEnabled
    }

    /// Whether notification features are available (permission granted AND enabled)
    var isNotificationAvailable: Bool {
        return notificationState == .granted && notificationsEnabled
    }

    /// Whether calendar features are available (permission granted AND enabled)
    var isCalendarAvailable: Bool {
        return calendarState == .granted && calendarEnabled
    }

    /// Whether HealthKit features are available (permission granted AND enabled)
    var isHealthKitAvailable: Bool {
        return healthKitState == .granted && healthKitEnabled
    }

    // MARK: - User-Friendly Status Descriptions

    func getLocationStatusDescription() -> String {
        switch locationState {
        case .notRequested:
            return "Not configured"
        case .granted:
            return locationEnabled ? "Active" : "Disabled"
        case .denied:
            return "Permission denied"
        case .restricted:
            return "Restricted"
        }
    }

    func getNotificationStatusDescription() -> String {
        switch notificationState {
        case .notRequested:
            return "Not configured"
        case .granted:
            return notificationsEnabled ? "Active" : "Disabled"
        case .denied:
            return "Permission denied"
        case .restricted:
            return "Restricted"
        }
    }

    func getCalendarStatusDescription() -> String {
        let iosStatus = EKEventStore.authorizationStatus(for: .event)
        AppLogger.debug("📅 [DEBUG] getCalendarStatusDescription called - iOS: \(iosStatus.rawValue), App State: \(calendarState), Enabled: \(calendarEnabled), User Choice: \(userCalendarPermissionChoice)", category: .permissions)

        switch calendarState {
        case .notRequested:
            AppLogger.debug("📅 [DEBUG] Showing 'Not configured' - this might be the sync issue", category: .permissions)
            return "Not configured"
        case .granted:
            let status = EKEventStore.authorizationStatus(for: .event)
            if status == .writeOnly {
                return calendarEnabled ? "Active (Add Events Only)" : "Add Events Only - Tap to enable"
            } else if status == .fullAccess {
                return calendarEnabled ? "Active (Full Access)" : "Full Access - Tap to enable"
            } else if status == .notDetermined && calendarEnabled {
                // iOS status hasn't updated yet, but we know permission was granted
                // Use the stored user choice to show accurate status
                AppLogger.info("📅 iOS status not updated yet - using stored user choice: \(userCalendarPermissionChoice)", category: .permissions)

                switch userCalendarPermissionChoice {
                case "fullAccess":
                    return calendarEnabled ? "Active (Full Access)" : "Full Access - Tap to enable"
                case "addEventsOnly":
                    return calendarEnabled ? "Active (Add Events Only)" : "Add Events Only - Tap to enable"
                default:
                    // Fallback to add events only for unknown choices
                    return calendarEnabled ? "Active (Add Events Only)" : "Add Events Only - Tap to enable"
                }
            } else {
                // Handle other iOS permission states that shouldn't normally occur when app state is .granted
                AppLogger.warning("📅 [WARNING] Unexpected iOS calendar status \(status.rawValue) when app state is .granted", category: .permissions)
                return calendarEnabled ? "Active (Unknown Access)" : "Unknown Access - Tap to enable"
            }
        case .denied:
            return "Permission denied"
        case .restricted:
            return "Restricted"
        }
    }

    func getHealthKitStatusDescription() -> String {
        switch healthKitState {
        case .notRequested:
            return "Not configured"
        case .granted:
            // Check specifically for sleep data access
            let sleepAuthStatus = healthStore.authorizationStatus(for: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!)
            AppLogger.info("🏥 Sleep data authorization status: \(sleepAuthStatus.rawValue)", category: .permissions)
            if sleepAuthStatus == .sharingAuthorized {
                return healthKitEnabled ? "Sleep data enabled" : "Sleep data available - Tap to enable"
            } else {
                return healthKitEnabled ? "Active" : "Permission granted - Tap to enable"
            }
        case .denied:
            return "Permission denied - Enable in Health app"
        case .restricted:
            return "Not available"
        }
    }

    // MARK: - Settings Navigation

    /// Open iOS Settings app
    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
    
    /// Open iOS Settings for HealthKit permissions (Settings → Privacy → Health)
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

                AppLogger.info("[SETTINGS_REDIRECT] HealthKit settings opened with: \(urlType)", category: .permissions)
                break
            }
        }

        if !opened {
            AppLogger.error("[SETTINGS_REDIRECT] Failed to open any HealthKit settings URL", category: .permissions)
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension PermissionManagerV2: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        AppLogger.info("📍 Location authorization changed to: \(manager.authorizationStatus.rawValue)", category: .permissions)

        // Handle any pending permission request continuation
        if let continuation = locationPermissionContinuation {
            locationPermissionContinuation = nil // Clear it first to prevent multiple calls

            let granted = manager.authorizationStatus == .authorizedWhenInUse ||
                         manager.authorizationStatus == .authorizedAlways

            AppLogger.info("📍 Resuming location permission continuation with result: \(granted)", category: .permissions)
            continuation.resume(returning: granted)
        }

        // Always update the state for UI binding
        checkLocationState()
    }
}