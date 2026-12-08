//
//  AppDelegate.swift
//  CircadianOptimizerApp
//
//  Created for handling remote push notifications
//

import UIKit
import UserNotifications
import CloudKit

class AppDelegate: NSObject, UIApplicationDelegate {
    
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        return true
    }
    
    // MARK: - Remote Notification Registration
    
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        FamilyNotificationService.shared.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }
    
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        FamilyNotificationService.shared.didFailToRegisterForRemoteNotifications(error: error)
    }
    
    // MARK: - Remote Notification Handling
    
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        let handled = FamilyNotificationService.shared.handleRemoteNotification(userInfo: userInfo)
        completionHandler(handled ? .newData : .noData)
    }
    
    // MARK: - CloudKit Share Acceptance
    
    func application(
        _ application: UIApplication,
        userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata
    ) {
        AppLogger.info("[AppDelegate] User accepted CloudKit share", category: .general)
        
        Task {
            do {
                try await FamilyZoneManager.shared.acceptShare(metadata: cloudKitShareMetadata)
                AppLogger.success("[AppDelegate] CloudKit share accepted successfully", category: .general)
                
                await MainActor.run {
                    NotificationCenter.default.post(name: .familyDataSyncNeeded, object: nil)
                }
            } catch {
                AppLogger.error("[AppDelegate] Failed to accept CloudKit share: \(error)", category: .general)
            }
        }
    }
}

