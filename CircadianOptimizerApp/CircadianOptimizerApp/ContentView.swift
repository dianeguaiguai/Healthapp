import SwiftUI
import Foundation
import CoreLocation
import HealthKit
import EventKit
import UserNotifications
import UIKit
import Darwin
import Combine

// MARK: - Content View (App Entry Point)
struct ContentView: View {
    @State private var isFirstTime = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") == false
    @StateObject private var locationManager = LocationManager()
    @StateObject private var focusBlockManager = FocusBlockManager()
    @ObservedObject private var calendarManager = CalendarManager.shared

    var body: some View {
        Group {
            if isFirstTime {
                OnboardingFlowView(
                    isFirstTime: $isFirstTime,
                    locationManager: locationManager,
                    focusBlockManager: focusBlockManager,
                    calendarManager: calendarManager
                )
            } else {
                MainAppView()
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isFirstTime)
        .onAppear {
            // Set up GoalManager with FocusBlockManager for onboarding
            GoalManager.shared.setFocusBlockManager(focusBlockManager)
        }
    }
}
