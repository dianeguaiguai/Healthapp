import Foundation
import UserNotifications
import CloudKit
import SwiftUI

// MARK: - Family Notification Service
/// Manages push notifications for family nudges and invites
class FamilyNotificationService: NSObject {
    static let shared = FamilyNotificationService()
    
    private let cloudKitService = CloudKitService.shared
    private let notificationCenter = UNUserNotificationCenter.current()
    
    // MARK: - Remote Notification Dedup / Debounce
    private var recentlyHandledQueryEvents: [String: Date] = [:]
    private var pendingRemoteSyncTask: Task<Void, Never>?
    private let queryEventDedupWindow: TimeInterval = 8
    private let remoteSyncDebounceDelay: TimeInterval = 1.0
    private let remoteSyncMinInterval: TimeInterval = 4.0
    private var lastRemoteSyncAt: Date?
    
    private override init() {
        super.init()
        // Delegate is now managed by NotificationManager (single delegate pattern)
        // NotificationManager routes family notifications to this service via handleForegroundNotification / handleNotificationResponse
    }
    
    // MARK: - Request Permission
    
    /// Request notification permission from user
    func requestNotificationPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(
                options: [.alert, .sound, .badge]
            )
        } catch {
            AppLogger.error("[FamilyNotifications] Failed to request permission: \(error)", category: .general)
            return false
        }
    }
    
    /// Check if notification permission is granted
    func checkNotificationPermission() async -> Bool {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized
    }
    
    // MARK: - Send Nudge
    
    /// Send a nudge to a family member via the public CloudKit database.
    /// The recipient's public DB subscription triggers a push notification on their device.
    func sendNudge(to memberId: String, type: HealthActionType, message: String) async throws {
        let nudge = NudgeData(type: type, message: message)
        let senderId = UserPreferencesManager.shared.userId
        let senderName = UserPreferencesManager.shared.userName.isEmpty ? "Someone" : UserPreferencesManager.shared.userName
        
        try await cloudKitService.savePublicNudge(
            nudge,
            recipientId: memberId,
            senderId: senderId,
            senderName: senderName
        )
    }
    
    // MARK: - Handle Received Notifications
    
    /// Handle received nudge notification
    func handleReceivedNudge(_ notification: UNNotification) {
        let userInfo = notification.request.content.userInfo
        
        // Extract nudge data from notification
        if let nudgeId = userInfo["nudgeId"] as? String {
            // Post notification to update UI
            NotificationCenter.default.post(
                name: .nudgeReceived,
                object: nil,
                userInfo: ["nudgeId": nudgeId]
            )
        }
        
        // Also check CloudKit notification format
        if let ckNotification = CKNotification(fromRemoteNotificationDictionary: userInfo) {
            // Handle CloudKit nudge notification
            if let queryNotification = ckNotification as? CKQueryNotification,
               let recordID = queryNotification.recordID {
                // Fetch nudge details and show in UI
                Task {
                    do {
                        // Trigger sync to get latest nudges
                        try await CloudSyncService.shared.syncFamilyData(trigger: "receivedNudge")
                    } catch {
                        AppLogger.error("[FamilyNotifications] Failed to sync after nudge: \(error)", category: .general)
                    }
                }
            }
        }
    }
    
    /// Handle received invite notification
    func handleReceivedInvite(_ notification: UNNotification) {
        let userInfo = notification.request.content.userInfo
        
        // Extract invite token from notification
        if let token = userInfo["inviteToken"] as? String {
            // Post notification to show invite acceptance view
            NotificationCenter.default.post(
                name: .familyInviteReceived,
                object: nil,
                userInfo: ["token": token]
            )
        }
    }
    
    // MARK: - Local Notifications (Fallback)
    
    /// Send a local notification (fallback if CloudKit push fails)
    func sendLocalNudgeNotification(type: HealthActionType, from senderName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Family Nudge"
        content.body = "\(senderName) wants you to \(type.displayName.lowercased())"
        content.sound = .default
        content.badge = 1
        
        let request = UNNotificationRequest(
            identifier: "nudge-\(UUID().uuidString)",
            content: content,
            trigger: nil // Send immediately
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[FamilyNotifications] Failed to send local notification: \(error)", category: .general)
            }
        }
    }
    
    /// Send a local invite notification
    func sendLocalInviteNotification(from senderName: String) {
        let content = UNMutableNotificationContent()
        content.title = "Family Invite"
        content.body = "\(senderName) invited you to join their family health tracking"
        content.sound = .default
        content.badge = 1
        
        let request = UNNotificationRequest(
            identifier: "invite-\(UUID().uuidString)",
            content: content,
            trigger: nil // Send immediately
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[FamilyNotifications] Failed to send local invite notification: \(error)", category: .general)
            }
        }
    }
    
    // MARK: - Remote Notification Registration
    
    /// Register for remote push notifications
    func registerForRemoteNotifications() {
        // Request notification permission first (non-blocking)
        Task { @MainActor in
            let hasPermission = await requestNotificationPermission()
            if hasPermission {
                // Register for remote notifications (must be on main thread)
                UIApplication.shared.registerForRemoteNotifications()
                AppLogger.success("[FamilyNotifications] Registered for remote notifications", category: .general)
            } else {
                AppLogger.warning("[FamilyNotifications] Notification permission denied, cannot register for remote notifications", category: .general)
            }
        }
    }
    
    /// Handle successful device token registration
    func didRegisterForRemoteNotifications(deviceToken: Data) {
        // Convert device token to string
        let tokenParts = deviceToken.map { data in String(format: "%02.2hhx", data) }
        let token = tokenParts.joined()
        AppLogger.success("[FamilyNotifications] Device token received: \(token)", category: .general)
        
        // Store device token for CloudKit subscriptions
        UserDefaults.standard.set(token, forKey: "devicePushToken")
        
        // CloudKit automatically uses the device token for push notifications
        // No additional setup needed - CloudKit subscriptions will use this token
    }
    
    /// Handle failed device token registration
    @MainActor
    func didFailToRegisterForRemoteNotifications(error: Error) {
        AppLogger.error("[FamilyNotifications] Failed to register for remote notifications: \(error)", category: .general)
    }
    
    // MARK: - Handle Remote Notifications
    
    /// Handle remote notification received while app is in foreground
    func handleRemoteNotification(userInfo: [AnyHashable: Any]) -> Bool {
        // Check if this is a CloudKit notification
        guard let notification = CKNotification(fromRemoteNotificationDictionary: userInfo) else {
            return false
        }
        
        AppLogger.info("[FamilyNotifications] Received CloudKit remote notification: \(notification.notificationType.rawValue)", category: .general)
        
        switch notification.notificationType {
        case .query:
            // Handle query subscription notification (family member updates, challenges)
            if let queryNotification = notification as? CKQueryNotification {
                let shouldHandle = handleQueryNotification(queryNotification)
                if !shouldHandle {
                    return true
                }
            }
        case .database:
            // Handle database subscription notification (nudges, invites)
            if let databaseNotification = notification as? CKDatabaseNotification {
                handleDatabaseNotification(databaseNotification)
            }
        default:
            break
        }
        
        scheduleDebouncedRemoteSync()
        
        return true
    }
    
    @discardableResult
    private func handleQueryNotification(_ notification: CKQueryNotification) -> Bool {
        guard let recordID = notification.recordID else { return false }
        
        // Get record type from subscription ID or fetch the record
        // For now, we'll trigger sync which will update all family data
        // The subscription ID can help identify which record type changed
        let subscriptionID = notification.subscriptionID
        let reason = notification.queryNotificationReason.rawValue
        let eventKey = "\(subscriptionID ?? "unknown")::\(recordID.recordName)::\(reason)"
        let now = Date()
        
        // Prune old entries
        recentlyHandledQueryEvents = recentlyHandledQueryEvents.filter {
            now.timeIntervalSince($0.value) < queryEventDedupWindow
        }
        
        // Collapse duplicate bursts from CloudKit for the same record+reason.
        if let lastSeen = recentlyHandledQueryEvents[eventKey],
           now.timeIntervalSince(lastSeen) < queryEventDedupWindow {
            AppLogger.info("[FamilyNotifications] Deduped repeated query notification for \(recordID.recordName)", category: .general)
            return false
        }
        recentlyHandledQueryEvents[eventKey] = now
        
        AppLogger.info("[FamilyNotifications] Query notification received for record: \(recordID.recordName), subscription: \(String(describing: subscriptionID))", category: .general)
        
        return true
    }
    
    private func handleDatabaseNotification(_ notification: CKDatabaseNotification) {
        // Database notifications are typically for nudges and invites
        AppLogger.info("[FamilyNotifications] Database notification received", category: .general)
        
        // Trigger sync to fetch new nudges/invites
        NotificationCenter.default.post(name: .familyDataSyncNeeded, object: nil)
    }
    
    private func scheduleDebouncedRemoteSync() {
        pendingRemoteSyncTask?.cancel()
        pendingRemoteSyncTask = Task {
            do {
                try await Task.sleep(nanoseconds: UInt64(remoteSyncDebounceDelay * 1_000_000_000))
            } catch {
                return
            }
            
            let now = Date()
            if let lastSyncAt = lastRemoteSyncAt,
               now.timeIntervalSince(lastSyncAt) < remoteSyncMinInterval {
                return
            }
            lastRemoteSyncAt = now
            
            do {
                try await CloudSyncService.shared.syncFamilyData(trigger: "remoteNotificationDebounced")
                await MainActor.run {
                    NotificationCenter.default.post(name: .familyDataSyncCompleted, object: nil)
                }
            } catch {
                AppLogger.error("[FamilyNotifications] Failed to sync after notification: \(error)", category: .general)
            }
        }
    }
}

// MARK: - Notification Routing (called by NotificationManager delegate)

extension FamilyNotificationService {
    /// Handle a family-related notification presented in the foreground.
    /// Called by NotificationManager's willPresent delegate when the notification
    /// is identified as a CloudKit remote, nudge, or invite notification.
    func handleForegroundNotification(_ notification: UNNotification) {
        let userInfo = notification.request.content.userInfo
        
        if CKNotification(fromRemoteNotificationDictionary: userInfo) != nil {
            _ = handleRemoteNotification(userInfo: userInfo)
        } else if userInfo["nudgeId"] != nil {
            handleReceivedNudge(notification)
        } else if userInfo["inviteToken"] != nil {
            handleReceivedInvite(notification)
        }
    }
    
    /// Handle a family-related notification tap/interaction.
    /// Called by NotificationManager's didReceive delegate.
    func handleNotificationResponse(_ response: UNNotificationResponse) {
        let userInfo = response.notification.request.content.userInfo
        
        if CKNotification(fromRemoteNotificationDictionary: userInfo) != nil {
            _ = handleRemoteNotification(userInfo: userInfo)
        } else if userInfo["nudgeId"] != nil {
            handleReceivedNudge(response.notification)
        } else if userInfo["inviteToken"] != nil {
            handleReceivedInvite(response.notification)
        }
    }
}

