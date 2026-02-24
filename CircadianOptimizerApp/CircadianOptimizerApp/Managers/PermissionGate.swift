import Foundation
import SwiftUI
import Combine
import HealthKit
import EventKit
import CoreLocation
import UserNotifications

// MARK: - Permission Gate
/// Central middleware to intercept and route all permission requests
/// Ensures all permission requests flow through designated entry points only
class PermissionGate: ObservableObject {
    static let shared = PermissionGate()

    // MARK: - Feature Flags
    @AppStorage("useNewPermissionSystem") private var useNewPermissionSystem = false
    @AppStorage("enablePermissionGateLogging") private var enableLogging = true
    @AppStorage("enablePermissionRequestBlocking") private var enableBlocking = false

    // MARK: - Permission Request Sources
    enum PermissionRequestSource: String, Codable {
        case onboarding = "onboarding"
        case profileSettings = "profile_settings"
        case unauthorized = "unauthorized" // Should be blocked

        var isAuthorized: Bool {
            switch self {
            case .onboarding, .profileSettings:
                return true
            case .unauthorized:
                return false
            }
        }
    }

    // MARK: - Permission Request Context
    struct PermissionRequestContext {
        let permissionType: PermissionType
        let source: PermissionRequestSource
        let sourceFile: String
        let sourceLine: Int
        let timestamp: Date
        let userId: String?

        init(
            permissionType: PermissionType,
            source: PermissionRequestSource,
            sourceFile: String = #file,
            sourceLine: Int = #line,
            userId: String? = nil
        ) {
            self.permissionType = permissionType
            self.source = source
            self.sourceFile = sourceFile
            self.sourceLine = sourceLine
            self.timestamp = Date()
            self.userId = userId
        }
    }

    // MARK: - Permission Types
    enum PermissionType: String, CaseIterable, Codable {
        case healthKit = "healthkit"
        case calendar = "calendar"
        case location = "location"
        case notifications = "notifications"

        var displayName: String {
            switch self {
            case .healthKit:
                return "Apple Health"
            case .calendar:
                return "Calendar Sync"
            case .location:
                return "Location Services"
            case .notifications:
                return "Smart Notifications"
            }
        }

        var icon: String {
            switch self {
            case .healthKit:
                return "heart.fill"
            case .calendar:
                return "calendar"
            case .location:
                return "location.fill"
            case .notifications:
                return "bell.fill"
            }
        }
    }

    // MARK: - Request Queue
    private var pendingRequests: [PermissionRequestContext] = []
    private var requestQueue = DispatchQueue(label: "com.circadianoptimizer.permissiongate", qos: .userInitiated)

    // MARK: - Audit Trail
    private var auditTrail: [PermissionRequestContext] = []
    private let maxAuditEntries = 1000

    // MARK: - Publishers
    @Published var unauthorizedRequestDetected = false
    @Published var lastUnauthorizedRequest: PermissionRequestContext?

    private init() {
        setupAuditLogging()
    }

    // MARK: - Main Permission Request Gateway
    /// Central method for all permission requests - routes through authorized entry points only
    func requestPermission(
        _ type: PermissionType,
        from source: PermissionRequestSource,
        sourceFile: String = #file,
        sourceLine: Int = #line,
        completion: @escaping (Bool) -> Void = { _ in }
    ) {
        let context = PermissionRequestContext(
            permissionType: type,
            source: source,
            sourceFile: sourceFile,
            sourceLine: sourceLine
        )

        logPermissionRequest(context)

        // Feature flag check - use new system only if enabled
        guard useNewPermissionSystem else {
            logMessage("Feature flag disabled - falling back to legacy permission system", level: .info)
            routeToLegacySystem(type, completion: completion)
            return
        }

        // Authorization check
        guard source.isAuthorized else {
            handleUnauthorizedRequest(context)
            completion(false)
            return
        }

        // Queue the request for processing
        queuePermissionRequest(context, completion: completion)
    }

    // MARK: - iOS Settings Integration
    /// In the new iOS-Settings-only approach, permissions are managed exclusively in iOS Settings
    /// All permission changes should redirect to appropriate iOS Settings pages

    // MARK: - Permission Status Checking (Always Allowed)
    /// Status checking is always allowed from any source
    func checkPermissionStatus(_ type: PermissionType) -> Bool {
        switch type {
        case .healthKit:
            return PermissionManager.shared.isHealthKitAuthorized
        case .calendar:
            return PermissionManager.shared.isCalendarAuthorized
        case .location:
            return PermissionManager.shared.isLocationAuthorized
        case .notifications:
            return PermissionManager.shared.isNotificationAuthorized
        }
    }

    // MARK: - Phase 2 Validation Methods

    /// Check if permission can be routed from the given source
    func canRoutePermission(_ type: PermissionType, from source: PermissionRequestSource) -> Bool {
        // Always allow routing if feature flag is disabled (fallback to legacy)
        guard useNewPermissionSystem else { return true }

        // Check if source is authorized
        return source.isAuthorized
    }

    /// Check if the given source is authorized to make permission requests
    func isAuthorizedSource(_ source: PermissionRequestSource) -> Bool {
        return source.isAuthorized
    }

    // MARK: - Request Processing
    private func queuePermissionRequest(
        _ context: PermissionRequestContext,
        completion: @escaping (Bool) -> Void
    ) {
        requestQueue.async { [weak self] in
            self?.processPermissionRequest(context, completion: completion)
        }
    }

    private func processPermissionRequest(
        _ context: PermissionRequestContext,
        completion: @escaping (Bool) -> Void
    ) {
        logMessage("Processing permission request: \(context.permissionType.displayName) from \(context.source)", level: .info)

        DispatchQueue.main.async {
            // Route to appropriate entry point
            switch context.source {
            case .onboarding:
                self.routeToOnboardingFlow(context.permissionType, completion: completion)
            case .profileSettings:
                self.routeToProfileSettingsFlow(context.permissionType, completion: completion)
            case .unauthorized:
                self.handleUnauthorizedRequest(context)
                completion(false)
            }
        }
    }

    // MARK: - Routing Methods
    private func routeToOnboardingFlow(_ type: PermissionType, completion: @escaping (Bool) -> Void) {
        logMessage("Routing \(type.displayName) request to onboarding flow", level: .info)

        // For now, delegate to existing PermissionManager
        // TODO: Replace with unified onboarding flow coordinator in Phase 2
        switch type {
        case .healthKit:
            PermissionManager.shared.requestHealthKitPermission()
        case .calendar:
            PermissionManager.shared.requestCalendarPermission()
        case .location:
            PermissionManager.shared.requestLocationPermission()
        case .notifications:
            PermissionManager.shared.requestNotificationPermission()
        }

        // Check result after delay to allow iOS permission dialog
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let granted = self.checkPermissionStatus(type)
            completion(granted)
        }
    }

    private func routeToProfileSettingsFlow(_ type: PermissionType, completion: @escaping (Bool) -> Void) {
        logMessage("Routing \(type.displayName) request to profile settings flow", level: .info)

        // For now, delegate to existing PermissionManager
        // TODO: Replace with unified profile settings flow coordinator in Phase 2
        switch type {
        case .healthKit:
            PermissionManager.shared.requestHealthKitPermission()
        case .calendar:
            PermissionManager.shared.requestCalendarPermission()
        case .location:
            PermissionManager.shared.requestLocationPermission()
        case .notifications:
            PermissionManager.shared.requestNotificationPermission()
        }

        // Check result after delay to allow iOS permission dialog
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let granted = self.checkPermissionStatus(type)
            completion(granted)
        }
    }

    private func routeToLegacySystem(_ type: PermissionType, completion: @escaping (Bool) -> Void) {
        // Fallback to existing permission system when feature flag is disabled
        switch type {
        case .healthKit:
            PermissionManager.shared.requestHealthKitPermission()
        case .calendar:
            PermissionManager.shared.requestCalendarPermission()
        case .location:
            PermissionManager.shared.requestLocationPermission()
        case .notifications:
            PermissionManager.shared.requestNotificationPermission()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let granted = self.checkPermissionStatus(type)
            completion(granted)
        }
    }


    // MARK: - Unauthorized Request Handling
    private func handleUnauthorizedRequest(_ context: PermissionRequestContext) {
        logMessage("🚨 UNAUTHORIZED permission request detected: \(context.permissionType.displayName) from \(extractFileName(context.sourceFile)):\(context.sourceLine)", level: .error)

        DispatchQueue.main.async {
            self.lastUnauthorizedRequest = context
            self.unauthorizedRequestDetected = true
        }

        // In debug mode, crash to alert developers
        #if DEBUG
        if enableBlocking {
            assertionFailure("Unauthorized permission request detected from \(extractFileName(context.sourceFile)):\(context.sourceLine). All permission requests must go through onboarding or profile settings.")
        }
        #endif
    }

    // MARK: - Audit Logging
    private func setupAuditLogging() {
        // Clear old audit entries on app start
        if auditTrail.count > maxAuditEntries {
            auditTrail.removeFirst(auditTrail.count - maxAuditEntries)
        }
    }

    private func logPermissionRequest(_ context: PermissionRequestContext) {
        // Add to audit trail
        auditTrail.append(context)

        // Trim audit trail if needed
        if auditTrail.count > maxAuditEntries {
            auditTrail.removeFirst()
        }

        // Log the request
        let fileName = extractFileName(context.sourceFile)
        logMessage("Permission request: \(context.permissionType.displayName) from \(context.source) (\(fileName):\(context.sourceLine))", level: .info)
    }


    private func logMessage(_ message: String, level: LogLevel) {
        guard enableLogging else { return }

        switch level {
        case .info:
            AppLogger.info("[PERMISSION_GATE] \(message)", category: .permissions)
        case .warning:
            AppLogger.warning("[PERMISSION_GATE] \(message)", category: .permissions)
        case .error:
            AppLogger.error("[PERMISSION_GATE] \(message)", category: .permissions)
        case .success:
            AppLogger.success("[PERMISSION_GATE] \(message)", category: .permissions)
        }
    }

    private enum LogLevel {
        case info, warning, error, success
    }

    // MARK: - Utility Methods
    private func extractFileName(_ filePath: String) -> String {
        return URL(fileURLWithPath: filePath).lastPathComponent
    }

    // MARK: - Analytics & Monitoring
    func getAuditTrail() -> [PermissionRequestContext] {
        return auditTrail
    }

    func getUnauthorizedRequestCount() -> Int {
        return auditTrail.filter { !$0.source.isAuthorized }.count
    }

    func clearAuditTrail() {
        auditTrail.removeAll()
        logMessage("Audit trail cleared", level: .info)
    }

    // MARK: - Debug Methods
    #if DEBUG
    func enableStrictMode() {
        enableBlocking = true
        logMessage("Strict mode enabled - unauthorized requests will crash in debug", level: .warning)
    }

    func disableStrictMode() {
        enableBlocking = false
        logMessage("Strict mode disabled", level: .info)
    }

    func simulateUnauthorizedRequest() {
        let context = PermissionRequestContext(
            permissionType: .healthKit,
            source: .unauthorized,
            sourceFile: "SimulatedRequest.swift",
            sourceLine: 123
        )
        handleUnauthorizedRequest(context)
    }
    #endif
}