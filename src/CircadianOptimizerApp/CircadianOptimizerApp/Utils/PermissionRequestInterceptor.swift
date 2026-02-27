import Foundation
import SwiftUI
import HealthKit
import EventKit
import CoreLocation
import UserNotifications
import Combine

// MARK: - Permission Request Interceptor
/// Intercepts all permission requests to track current permission flows before migration
/// Operates in parallel with existing system - logs but doesn't block requests
class PermissionRequestInterceptor: ObservableObject {
    static let shared = PermissionRequestInterceptor()

    // MARK: - Interception Data
    struct InterceptedRequest {
        let id = UUID()
        let timestamp: Date
        let permissionType: PermissionGate.PermissionType
        let sourceFile: String
        let sourceLine: Int
        let stackTrace: [String]
        let callingFunction: String
        let isAuthorizedSource: Bool
        let requestMethod: String

        init(
            permissionType: PermissionGate.PermissionType,
            sourceFile: String,
            sourceLine: Int,
            callingFunction: String = #function,
            requestMethod: String = "unknown"
        ) {
            self.timestamp = Date()
            self.permissionType = permissionType
            self.sourceFile = sourceFile
            self.sourceLine = sourceLine
            self.stackTrace = Thread.callStackSymbols
            self.callingFunction = callingFunction
            self.requestMethod = requestMethod

            // Determine if this is from an authorized source
            let fileName = URL(fileURLWithPath: sourceFile).lastPathComponent.lowercased()
            self.isAuthorizedSource = fileName.contains("onboarding") ||
                                     fileName.contains("permissions") ||
                                     fileName.contains("profile") ||
                                     fileName.contains("settings")
        }

        var fileName: String {
            return URL(fileURLWithPath: sourceFile).lastPathComponent
        }

        var isUnauthorized: Bool {
            return !isAuthorizedSource
        }
    }

    // MARK: - State Management
    @Published private(set) var interceptedRequests: [InterceptedRequest] = []
    @Published private(set) var unauthorizedRequests: [InterceptedRequest] = []
    @Published private(set) var isIntercepting = false

    private let maxInterceptedRequests = 1000
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Feature Flags
    @AppStorage("enablePermissionInterception") private var enableInterception = true
    @AppStorage("enableStackTraceCapture") private var enableStackTraceCapture = false
    @AppStorage("enableRealTimeAlerts") private var enableRealTimeAlerts = false

    private init() {
        setupInterception()
    }

    // MARK: - Interception Setup

    private func setupInterception() {
        guard enableInterception else { return }

        isIntercepting = true
        AppLogger.info("[INTERCEPTOR] Permission request interception enabled", category: .permissions)

        // Monitor for real-time alerts if enabled
        if enableRealTimeAlerts {
            setupRealTimeMonitoring()
        }
    }

    private func setupRealTimeMonitoring() {
        // Monitor unauthorized requests for immediate alerting
        $unauthorizedRequests
            .dropFirst() // Skip initial empty state
            .debounce(for: .milliseconds(500), scheduler: RunLoop.main)
            .sink { [weak self] requests in
                guard let self = self, !requests.isEmpty else { return }
                self.handleUnauthorizedRequestDetected(requests.last!)
            }
            .store(in: &cancellables)
    }

    // MARK: - Main Interception Methods

    /// Intercept HealthKit permission request
    func interceptHealthKitRequest(
        sourceFile: String = #file,
        sourceLine: Int = #line,
        method: String = "requestHealthKitPermission"
    ) {
        interceptRequest(
            permissionType: .healthKit,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            requestMethod: method
        )
    }

    /// Intercept Calendar permission request
    func interceptCalendarRequest(
        sourceFile: String = #file,
        sourceLine: Int = #line,
        method: String = "requestCalendarPermission"
    ) {
        interceptRequest(
            permissionType: .calendar,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            requestMethod: method
        )
    }

    /// Intercept Location permission request
    func interceptLocationRequest(
        sourceFile: String = #file,
        sourceLine: Int = #line,
        method: String = "requestLocationPermission"
    ) {
        interceptRequest(
            permissionType: .location,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            requestMethod: method
        )
    }

    /// Intercept Notification permission request
    func interceptNotificationRequest(
        sourceFile: String = #file,
        sourceLine: Int = #line,
        method: String = "requestNotificationPermission"
    ) {
        interceptRequest(
            permissionType: .notifications,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            requestMethod: method
        )
    }

    /// Generic permission request interception
    private func interceptRequest(
        permissionType: PermissionGate.PermissionType,
        sourceFile: String,
        sourceLine: Int,
        requestMethod: String
    ) {
        guard enableInterception else { return }

        let request = InterceptedRequest(
            permissionType: permissionType,
            sourceFile: sourceFile,
            sourceLine: sourceLine,
            requestMethod: requestMethod
        )

        DispatchQueue.main.async {
            self.addInterceptedRequest(request)
            self.logInterceptedRequest(request)

            // Log to audit system
            PermissionAuditLogger.shared.logEvent(
                request.isUnauthorized ? .unauthorizedRequest : .permissionRequested,
                permissionType: permissionType,
                source: request.isAuthorizedSource ? .profileSettings : .unauthorized,
                sourceFile: sourceFile,
                sourceLine: sourceLine,
                metadata: [
                    "intercepted": "true",
                    "method": requestMethod,
                    "fileName": request.fileName
                ]
            )
        }
    }

    // MARK: - Request Management

    private func addInterceptedRequest(_ request: InterceptedRequest) {
        // Add to all intercepted requests
        interceptedRequests.append(request)
        if interceptedRequests.count > maxInterceptedRequests {
            interceptedRequests.removeFirst()
        }

        // Add to unauthorized requests if applicable
        if request.isUnauthorized {
            unauthorizedRequests.append(request)
        }
    }

    private func logInterceptedRequest(_ request: InterceptedRequest) {
        let severity: String = request.isUnauthorized ? "🚨 UNAUTHORIZED" : "ℹ️ AUTHORIZED"
        let message = "\(severity) \(request.permissionType.displayName) request from \(request.fileName):\(request.sourceLine) via \(request.requestMethod)"

        if request.isUnauthorized {
            AppLogger.warning("[INTERCEPTOR] \(message)", category: .permissions)
        } else {
            AppLogger.info("[INTERCEPTOR] \(message)", category: .permissions)
        }

        // Log stack trace if enabled and unauthorized
        if enableStackTraceCapture && request.isUnauthorized {
            AppLogger.debug("[INTERCEPTOR] Stack trace for unauthorized request: \(request.stackTrace.prefix(5).joined(separator: "\n"))", category: .permissions)
        }
    }

    private func handleUnauthorizedRequestDetected(_ request: InterceptedRequest) {
        guard enableRealTimeAlerts else { return }

        AppLogger.error("[INTERCEPTOR] 🚨 Real-time unauthorized request detected: \(request.permissionType.displayName) from \(request.fileName)", category: .permissions)

        #if DEBUG
        // In debug mode, could show alert or breakpoint
        print("🚨 UNAUTHORIZED PERMISSION REQUEST DETECTED")
        print("File: \(request.fileName):\(request.sourceLine)")
        print("Permission: \(request.permissionType.displayName)")
        print("Method: \(request.requestMethod)")
        #endif
    }

    // MARK: - Analytics & Reporting

    /// Get all unauthorized request sources
    func getUnauthorizedSources() -> [String] {
        let sources = Set(unauthorizedRequests.map { "\($0.fileName):\($0.sourceLine)" })
        return Array(sources).sorted()
    }

    /// Get unauthorized request count by permission type
    func getUnauthorizedRequestsByType() -> [PermissionGate.PermissionType: Int] {
        var counts: [PermissionGate.PermissionType: Int] = [:]
        for request in unauthorizedRequests {
            counts[request.permissionType, default: 0] += 1
        }
        return counts
    }

    /// Get authorized vs unauthorized request ratio
    func getAuthorizationRatio() -> (authorized: Int, unauthorized: Int, total: Int) {
        let authorized = interceptedRequests.filter { $0.isAuthorizedSource }.count
        let unauthorized = unauthorizedRequests.count
        let total = interceptedRequests.count
        return (authorized: authorized, unauthorized: unauthorized, total: total)
    }

    /// Get most frequent unauthorized sources
    func getMostFrequentUnauthorizedSources(limit: Int = 10) -> [(source: String, count: Int)] {
        let sources = unauthorizedRequests.map { "\($0.fileName):\($0.sourceLine)" }
        let counts = Dictionary(sources.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { $0.value > $1.value }.prefix(limit).map { (source: $0.key, count: $0.value) }
    }

    /// Get interception summary
    func getInterceptionSummary() -> [String: Any] {
        let ratio = getAuthorizationRatio()
        let byType = getUnauthorizedRequestsByType()

        return [
            "totalIntercepted": ratio.total,
            "authorizedRequests": ratio.authorized,
            "unauthorizedRequests": ratio.unauthorized,
            "unauthorizedPercentage": ratio.total > 0 ? Double(ratio.unauthorized) / Double(ratio.total) * 100 : 0,
            "unauthorizedByType": byType.mapValues { $0 },
            "topUnauthorizedSources": getMostFrequentUnauthorizedSources(limit: 5),
            "isIntercepting": isIntercepting
        ]
    }

    // MARK: - Integration with Legacy System

    /// Wrap existing permission manager methods to add interception
    func wrapHealthKitRequest(original: @escaping () -> Void) -> () -> Void {
        return {
            self.interceptHealthKitRequest()
            original()
        }
    }

    func wrapCalendarRequest(original: @escaping () -> Void) -> () -> Void {
        return {
            self.interceptCalendarRequest()
            original()
        }
    }

    func wrapLocationRequest(original: @escaping () -> Void) -> () -> Void {
        return {
            self.interceptLocationRequest()
            original()
        }
    }

    func wrapNotificationRequest(original: @escaping () -> Void) -> () -> Void {
        return {
            self.interceptNotificationRequest()
            original()
        }
    }

    // MARK: - Management Methods

    /// Start interception
    func startInterception() {
        enableInterception = true
        isIntercepting = true
        setupInterception()
        AppLogger.info("[INTERCEPTOR] Permission interception started", category: .permissions)
    }

    /// Stop interception
    func stopInterception() {
        enableInterception = false
        isIntercepting = false
        cancellables.removeAll()
        AppLogger.info("[INTERCEPTOR] Permission interception stopped", category: .permissions)
    }

    /// Clear intercepted requests
    func clearInterceptedRequests() {
        interceptedRequests.removeAll()
        unauthorizedRequests.removeAll()
        AppLogger.info("[INTERCEPTOR] Intercepted requests cleared", category: .permissions)
    }

    /// Generate interception report
    func generateReport() -> String {
        let summary = getInterceptionSummary()
        let ratio = getAuthorizationRatio()

        var report = """
        # Permission Request Interception Report

        ## Summary
        - Total Intercepted: \(ratio.total)
        - Authorized Sources: \(ratio.authorized)
        - Unauthorized Sources: \(ratio.unauthorized)
        - Unauthorized Percentage: \(String(format: "%.1f", summary["unauthorizedPercentage"] as? Double ?? 0))%

        ## Unauthorized Sources (Top 10)
        """

        for (index, source) in getMostFrequentUnauthorizedSources().enumerated() {
            report += "\n\(index + 1). \(source.source) (\(source.count) requests)"
        }

        report += "\n\n## Unauthorized Requests by Permission Type"
        for (type, count) in getUnauthorizedRequestsByType() {
            report += "\n- \(type.displayName): \(count)"
        }

        report += "\n\n## All Unauthorized Sources"
        for source in getUnauthorizedSources() {
            report += "\n- \(source)"
        }

        return report
    }

    #if DEBUG
    /// Generate test interceptions for debugging
    func generateTestInterceptions() {
        // Simulate unauthorized requests
        interceptRequest(
            permissionType: .healthKit,
            sourceFile: "/fake/path/SomeRandomView.swift",
            sourceLine: 42,
            requestMethod: "directHealthKitCall"
        )

        interceptRequest(
            permissionType: .calendar,
            sourceFile: "/fake/path/AnotherView.swift",
            sourceLine: 123,
            requestMethod: "directCalendarCall"
        )

        // Simulate authorized requests
        interceptRequest(
            permissionType: .notifications,
            sourceFile: "/real/path/PermissionsStepView.swift",
            sourceLine: 67,
            requestMethod: "requestNotificationPermission"
        )

        AppLogger.debug("[INTERCEPTOR] Generated test interceptions", category: .permissions)
    }
    #endif
}