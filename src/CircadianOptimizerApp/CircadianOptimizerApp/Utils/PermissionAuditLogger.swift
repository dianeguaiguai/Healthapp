import Foundation
import SwiftUI
import HealthKit
import EventKit
import CoreLocation
import UserNotifications

// MARK: - Permission Audit Logger
/// Comprehensive logging system for tracking all permission-related events
class PermissionAuditLogger: ObservableObject {
    static let shared: PermissionAuditLogger = {
        let instance = PermissionAuditLogger()
        return instance
    }()

    // MARK: - Audit Event Types
    enum AuditEventType: String, CaseIterable, Codable {
        case permissionRequested = "permission_requested"
        case permissionGranted = "permission_granted"
        case permissionDenied = "permission_denied"
        case permissionStatusChanged = "permission_status_changed"
        case unauthorizedRequest = "unauthorized_request"
        case settingsOpened = "settings_opened"
        case onboardingStarted = "onboarding_started"
        case onboardingCompleted = "onboarding_completed"
        case profileSettingsOpened = "profile_settings_opened"
        case legacySystemUsed = "legacy_system_used"
        case newSystemUsed = "new_system_used"
        case featureFlagChanged = "feature_flag_changed"
        case migrationCompleted = "migration_completed"
        case errorOccurred = "error_occurred"

        var displayName: String {
            switch self {
            case .permissionRequested:
                return "Permission Requested"
            case .permissionGranted:
                return "Permission Granted"
            case .permissionDenied:
                return "Permission Denied"
            case .permissionStatusChanged:
                return "Status Changed"
            case .unauthorizedRequest:
                return "Unauthorized Request"
            case .settingsOpened:
                return "Settings Opened"
            case .onboardingStarted:
                return "Onboarding Started"
            case .onboardingCompleted:
                return "Onboarding Completed"
            case .profileSettingsOpened:
                return "Profile Settings Opened"
            case .legacySystemUsed:
                return "Legacy System Used"
            case .newSystemUsed:
                return "New System Used"
            case .featureFlagChanged:
                return "Feature Flag Changed"
            case .migrationCompleted:
                return "Migration Completed"
            case .errorOccurred:
                return "Error Occurred"
            }
        }

        var severity: AuditSeverity {
            switch self {
            case .permissionGranted, .onboardingCompleted, .migrationCompleted, .newSystemUsed:
                return .success
            case .permissionRequested, .onboardingStarted, .profileSettingsOpened, .settingsOpened, .permissionStatusChanged:
                return .info
            case .permissionDenied, .legacySystemUsed, .featureFlagChanged:
                return .warning
            case .unauthorizedRequest, .errorOccurred:
                return .error
            }
        }
    }

    enum AuditSeverity: String, CaseIterable, Codable {
        case info = "info"
        case warning = "warning"
        case error = "error"
        case success = "success"

        var icon: String {
            switch self {
            case .info:
                return "info.circle.fill"
            case .warning:
                return "exclamationmark.triangle.fill"
            case .error:
                return "xmark.circle.fill"
            case .success:
                return "checkmark.circle.fill"
            }
        }

        var color: String {
            switch self {
            case .info:
                return "blue"
            case .warning:
                return "orange"
            case .error:
                return "red"
            case .success:
                return "green"
            }
        }
    }

    // MARK: - Audit Event Structure
    struct AuditEvent: Codable, Identifiable {
        let id = UUID()
        let timestamp: Date
        let eventType: AuditEventType
        let permissionType: PermissionGate.PermissionType?
        let source: PermissionGate.PermissionRequestSource?
        let sourceFile: String
        let sourceLine: Int
        let userId: String?
        let sessionId: String
        let appVersion: String
        let iosVersion: String
        let deviceModel: String
        let metadata: [String: String]
        let success: Bool?
        let errorMessage: String?

        init(
            eventType: AuditEventType,
            permissionType: PermissionGate.PermissionType? = nil,
            source: PermissionGate.PermissionRequestSource? = nil,
            sourceFile: String = #file,
            sourceLine: Int = #line,
            userId: String? = nil,
            metadata: [String: String] = [:],
            success: Bool? = nil,
            errorMessage: String? = nil
        ) {
            self.timestamp = Date()
            self.eventType = eventType
            self.permissionType = permissionType
            self.source = source
            self.sourceFile = sourceFile
            self.sourceLine = sourceLine
            self.userId = userId
            self.sessionId = PermissionAuditLogger.shared.currentSessionId
            self.appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
            self.iosVersion = UIDevice.current.systemVersion
            self.deviceModel = UIDevice.current.model
            self.metadata = metadata
            self.success = success
            self.errorMessage = errorMessage
        }

        var severity: AuditSeverity {
            return eventType.severity
        }

        var displayDescription: String {
            var description = eventType.displayName

            if let permissionType = permissionType {
                description += " - \(permissionType.displayName)"
            }

            if let source = source {
                description += " from \(source)"
            }

            if let success = success {
                description += success ? " ✓" : " ✗"
            }

            return description
        }
    }

    // MARK: - Storage & State
    private let maxEvents = 10000
    private let maxSessionEvents = 1000
    @Published private(set) var auditEvents: [AuditEvent] = []
    @Published private(set) var sessionEvents: [AuditEvent] = []

    private let currentSessionId = UUID().uuidString
    private let fileManager = FileManager.default
    private let auditLogURL: URL
    private let auditQueue = DispatchQueue(label: "com.circadianoptimizer.audit", qos: .utility)

    // MARK: - Feature Flags
    @AppStorage("enablePermissionAuditTrail") private var enableAuditTrail = true
    @AppStorage("enableDetailedLogging") private var enableDetailedLogging = false
    @AppStorage("enableAuditPersistence") private var enablePersistence = true

    private init() {
        // Setup audit log file safely
        if let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first {
            auditLogURL = documentsPath.appendingPathComponent("permission_audit.json")
        } else {
            // Fallback to temp directory if documents directory is not available
            auditLogURL = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("permission_audit.json")
        }

        // Initialize safely on background queue to prevent blocking
        auditQueue.async { [weak self] in
            self?.loadPersistedEvents()
            self?.logSessionStart()
        }
    }

    // MARK: - Main Logging Methods

    /// Log a permission-related event
    func logEvent(
        _ eventType: AuditEventType,
        permissionType: PermissionGate.PermissionType? = nil,
        source: PermissionGate.PermissionRequestSource? = nil,
        sourceFile: String = #file,
        sourceLine: Int = #line,
        userId: String? = nil,
        metadata: [String: String] = [:],
        success: Bool? = nil,
        errorMessage: String? = nil
    ) {
        guard enableAuditTrail else { return }

        let event = AuditEvent(
            eventType: eventType,
            permissionType: permissionType,
            source: source,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            userId: userId,
            metadata: metadata,
            success: success,
            errorMessage: errorMessage
        )

        addEvent(event)
        logToAppLogger(event)
    }

    /// Log permission request
    func logPermissionRequest(
        _ permissionType: PermissionGate.PermissionType,
        from source: PermissionGate.PermissionRequestSource,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .permissionRequested,
            permissionType: permissionType,
            source: source,
            sourceFile: sourceFile,
            sourceLine: sourceLine
        )
    }

    /// Log permission grant/denial
    func logPermissionResult(
        _ permissionType: PermissionGate.PermissionType,
        granted: Bool,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            granted ? .permissionGranted : .permissionDenied,
            permissionType: permissionType,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            success: granted
        )
    }

    /// Log permission status change
    func logPermissionStatusChange(
        _ permissionType: PermissionGate.PermissionType,
        oldStatus: String,
        newStatus: String,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .permissionStatusChanged,
            permissionType: permissionType,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            metadata: [
                "oldStatus": oldStatus,
                "newStatus": newStatus
            ]
        )
    }

    /// Log unauthorized permission request
    func logUnauthorizedRequest(
        _ permissionType: PermissionGate.PermissionType,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .unauthorizedRequest,
            permissionType: permissionType,
            source: .unauthorized,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            success: false,
            errorMessage: "Permission request made outside of authorized entry points"
        )
    }

    /// Log feature flag change
    func logFeatureFlagChange(
        flagName: String,
        oldValue: Any,
        newValue: Any,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .featureFlagChanged,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            metadata: [
                "flagName": flagName,
                "oldValue": String(describing: oldValue),
                "newValue": String(describing: newValue)
            ]
        )
    }

    /// Log file migration completion
    func logMigrationCompleted(
        fileName: String,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .migrationCompleted,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            metadata: [
                "migratedFile": fileName
            ],
            success: true
        )
    }

    /// Log error
    func logError(
        message: String,
        permissionType: PermissionGate.PermissionType? = nil,
        sourceFile: String = #file,
        sourceLine: Int = #line
    ) {
        logEvent(
            .errorOccurred,
            permissionType: permissionType,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            success: false,
            errorMessage: message
        )
    }

    // MARK: - Event Management

    private func addEvent(_ event: AuditEvent) {
        DispatchQueue.main.async {
            // Add to session events
            self.sessionEvents.append(event)
            if self.sessionEvents.count > self.maxSessionEvents {
                self.sessionEvents.removeFirst()
            }

            // Add to all events
            self.auditEvents.append(event)
            if self.auditEvents.count > self.maxEvents {
                self.auditEvents.removeFirst()
            }

            // Persist if enabled
            if self.enablePersistence {
                self.persistEvents()
            }
        }
    }

    private func logToAppLogger(_ event: AuditEvent) {
        let fileName = extractFileName(event.sourceFile)
        let message = "[\(event.eventType.rawValue.uppercased())] \(event.displayDescription) (\(fileName):\(event.sourceLine))"

        switch event.severity {
        case .info:
            AppLogger.info("[AUDIT] \(message)", category: .permissions)
        case .warning:
            AppLogger.warning("[AUDIT] \(message)", category: .permissions)
        case .error:
            AppLogger.error("[AUDIT] \(message)", category: .permissions)
        case .success:
            AppLogger.success("[AUDIT] \(message)", category: .permissions)
        }
    }

    // MARK: - Analytics & Reporting

    /// Get permission grant success rate
    func getPermissionSuccessRate(for permissionType: PermissionGate.PermissionType? = nil) -> Double {
        let relevantEvents = auditEvents.filter { event in
            guard [.permissionGranted, .permissionDenied].contains(event.eventType) else { return false }
            if let permissionType = permissionType {
                return event.permissionType == permissionType
            }
            return true
        }

        guard !relevantEvents.isEmpty else { return 0.0 }

        let grantedCount = relevantEvents.filter { $0.eventType == .permissionGranted }.count
        return Double(grantedCount) / Double(relevantEvents.count)
    }

    /// Get unauthorized request count
    func getUnauthorizedRequestCount() -> Int {
        return auditEvents.filter { $0.eventType == .unauthorizedRequest }.count
    }

    /// Get events by type
    func getEvents(ofType eventType: AuditEventType) -> [AuditEvent] {
        return auditEvents.filter { $0.eventType == eventType }
    }

    /// Get events for current session
    func getSessionEvents() -> [AuditEvent] {
        return sessionEvents
    }

    /// Get events summary
    func getEventsSummary() -> [String: Int] {
        var summary: [String: Int] = [:]
        for eventType in AuditEventType.allCases {
            summary[eventType.rawValue] = auditEvents.filter { $0.eventType == eventType }.count
        }
        return summary
    }

    /// Get events by permission type
    func getEventsByPermissionType() -> [String: Int] {
        var summary: [String: Int] = [:]
        for permissionType in PermissionGate.PermissionType.allCases {
            summary[permissionType.rawValue] = auditEvents.filter { $0.permissionType == permissionType }.count
        }
        return summary
    }

    // MARK: - Persistence

    private func persistEvents() {
        guard enablePersistence else { return }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        do {
            let data = try encoder.encode(auditEvents)
            try data.write(to: auditLogURL)
        } catch {
            AppLogger.error("[AUDIT] Failed to persist audit events: \(error)", category: .permissions)
        }
    }

    private func loadPersistedEvents() {
        guard enablePersistence, fileManager.fileExists(atPath: auditLogURL.path) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        do {
            let data = try Data(contentsOf: auditLogURL)
            auditEvents = try decoder.decode([AuditEvent].self, from: data)

            // Trim to max events
            if auditEvents.count > maxEvents {
                auditEvents = Array(auditEvents.suffix(maxEvents))
            }

            AppLogger.info("[AUDIT] Loaded \(auditEvents.count) persisted audit events", category: .permissions)
        } catch {
            AppLogger.error("[AUDIT] Failed to load persisted audit events: \(error)", category: .permissions)
            auditEvents = []
        }
    }

    // MARK: - Utility Methods

    private func extractFileName(_ filePath: String) -> String {
        return URL(fileURLWithPath: filePath).lastPathComponent
    }

    private func logSessionStart() {
        logEvent(
            .newSystemUsed,
            metadata: [
                "sessionId": currentSessionId,
                "appLaunch": "true"
            ]
        )
    }

    // MARK: - Management Methods

    /// Clear all audit events
    func clearAllEvents() {
        auditEvents.removeAll()
        sessionEvents.removeAll()

        if enablePersistence {
            try? fileManager.removeItem(at: auditLogURL)
        }

        logEvent(.featureFlagChanged, metadata: ["action": "cleared_audit_events"])
        AppLogger.info("[AUDIT] All audit events cleared", category: .permissions)
    }

    /// Export audit events
    func exportEvents() -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .prettyPrinted

        do {
            return try encoder.encode(auditEvents)
        } catch {
            AppLogger.error("[AUDIT] Failed to export audit events: \(error)", category: .permissions)
            return nil
        }
    }

    #if DEBUG
    /// Generate test events for debugging
    func generateTestEvents() {
        for permissionType in PermissionGate.PermissionType.allCases {
            logPermissionRequest(permissionType, from: .onboarding)
            logPermissionResult(permissionType, granted: Bool.random())
        }

        for _ in 0..<5 {
            logUnauthorizedRequest(.healthKit)
        }

        AppLogger.debug("[AUDIT] Generated test events for debugging", category: .permissions)
    }
    #endif
}