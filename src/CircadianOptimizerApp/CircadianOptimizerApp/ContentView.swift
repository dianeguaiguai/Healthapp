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
    @ObservedObject private var locationManager = LocationManager.shared
    @StateObject private var focusBlockManager = FocusBlockManager()
    @ObservedObject private var calendarManager = CalendarManager.shared

    var body: some View {
        Group {
            if isFirstTime && CoachRedesignFlags.coachOnboardingEnabled {
                // New 3-step coach onboarding
                CoachOnboardingView(isFirstTime: $isFirstTime)
            } else if isFirstTime {
                // Legacy onboarding flow with embedded permission steps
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
        .preferredColorScheme(.light)  // Force light mode - app designed for light mode aesthetics
    }
}
