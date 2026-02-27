//
//  AppDelegate.swift
//  CircadianOptimizerApp
//
//  Created for handling remote push notifications
//

import UIKit
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate {
    
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        // Register for remote notifications
        // This will be called after notification permission is granted
        return true
    }
    
    // MARK: - Remote Notification Registration
    
    /// Called when device token is successfully registered
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        // AppDelegate callbacks are already on main thread
        FamilyNotificationService.shared.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }
    
    /// Called when remote notification registration fails
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        // AppDelegate callbacks are already on main thread
        FamilyNotificationService.shared.didFailToRegisterForRemoteNotifications(error: error)
    }
    
    // MARK: - Remote Notification Handling
    
    /// Handle remote notification when app is in background or terminated
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        // Handle CloudKit remote notification
        let handled = FamilyNotificationService.shared.handleRemoteNotification(userInfo: userInfo)
        
        if handled {
            completionHandler(.newData)
        } else {
            completionHandler(.noData)
        }
    }
}

