import SwiftUI
import Foundation
import Combine

/// Shared time update service to replace multiple individual timers
/// Provides efficient, centralized time updates for the entire app
class TimeUpdateService: ObservableObject {
    static let shared = TimeUpdateService()

    // Published properties for different update frequencies
    @Published private(set) var currentTime = Date()
    @Published private(set) var currentMinute = Date()

    // Publishers for different components to subscribe to
    var secondPublisher: AnyPublisher<Date, Never> {
        $currentTime.eraseToAnyPublisher()
    }

    var minutePublisher: AnyPublisher<Date, Never> {
        $currentMinute.eraseToAnyPublisher()
    }

    // Internal timer management
    private var secondTimer: Timer?
    private var minuteTimer: Timer?
    private var secondSubscriberCount = 0
    private var minuteSubscriberCount = 0
    private let queue = DispatchQueue(label: "TimeUpdateService", qos: .utility)
    
    // Day tracking for daily updates
    private var lastDayCheck: Date?

    private init() {
        startMinuteTimer() // Always run minute timer for basic app functionality
        lastDayCheck = Date()
    }

    deinit {
        stopAllTimers()
    }

    // MARK: - Public API

    /// Subscribe to second-precision updates (use sparingly)
    func subscribeToSeconds() {
        queue.sync {
            secondSubscriberCount += 1
            if secondSubscriberCount == 1 {
                startSecondTimer()
            }
        }
    }

    /// Unsubscribe from second-precision updates
    func unsubscribeFromSeconds() {
        queue.sync {
            secondSubscriberCount = max(0, secondSubscriberCount - 1)
            if secondSubscriberCount == 0 {
                stopSecondTimer()
            }
        }
    }

    /// Subscribe to minute-precision updates
    func subscribeToMinutes() {
        queue.sync {
            minuteSubscriberCount += 1
        }
    }

    /// Unsubscribe from minute-precision updates
    func unsubscribeFromMinutes() {
        queue.sync {
            minuteSubscriberCount = max(0, minuteSubscriberCount - 1)
            if minuteSubscriberCount == 0 && secondSubscriberCount == 0 {
                // Keep minute timer running for basic app functionality
                // stopMinuteTimer()
            }
        }
    }

    // MARK: - Timer Management

    private func startSecondTimer() {
        // Don't restart if already running
        guard secondTimer == nil else {
            AppLogger.debug("[PERFORMANCE] Second timer already running (subscribers: \(secondSubscriberCount))", category: .general)
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.secondTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                self?.currentTime = Date()
            }
        }

        AppLogger.info("[PERFORMANCE] Started second timer (subscribers: \(secondSubscriberCount))", category: .general)
    }

    private func stopSecondTimer() {
        guard secondTimer != nil else {
            AppLogger.debug("[PERFORMANCE] Second timer already stopped", category: .general)
            return
        }

        secondTimer?.invalidate()
        secondTimer = nil

        AppLogger.info("[PERFORMANCE] Stopped second timer", category: .general)
    }

    private func startMinuteTimer() {
        stopMinuteTimer()

        DispatchQueue.main.async { [weak self] in
            self?.minuteTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { _ in
                let now = Date()
                self?.currentMinute = now
                self?.currentTime = now // Also update second timer if not running
                
                // Check if day changed for daily updates
                self?.checkDayChange(now)
            }
        }

        AppLogger.debug("[PERFORMANCE] Started minute timer", category: .general)
    }
    
    // MARK: - Daily Update Check
    private func checkDayChange(_ now: Date) {
        guard let lastCheck = lastDayCheck else {
            lastDayCheck = now
            return
        }
        
        let calendar = Calendar.current
        let lastDay = calendar.startOfDay(for: lastCheck)
        let currentDay = calendar.startOfDay(for: now)
        
        if currentDay > lastDay {
            AppLogger.info("📅 [TIME] Day changed, triggering daily updates", category: .general)
            lastDayCheck = now
            
            // Notify TimezoneManager to update travel state
            TimezoneManager.shared.updateTravelState()
        }
    }

    private func stopMinuteTimer() {
        minuteTimer?.invalidate()
        minuteTimer = nil

        AppLogger.debug("[PERFORMANCE] Stopped minute timer", category: .general)
    }

    private func stopAllTimers() {
        stopSecondTimer()
        stopMinuteTimer()
    }
}

// MARK: - SwiftUI Integration

/// ViewModifier to automatically manage timer subscriptions
struct TimeUpdateSubscription: ViewModifier {
    let precision: TimePrecision

    enum TimePrecision {
        case seconds
        case minutes
    }

    func body(content: Content) -> some View {
        content
            .onAppear {
                switch precision {
                case .seconds:
                    TimeUpdateService.shared.subscribeToSeconds()
                case .minutes:
                    TimeUpdateService.shared.subscribeToMinutes()
                }
            }
            .onDisappear {
                switch precision {
                case .seconds:
                    TimeUpdateService.shared.unsubscribeFromSeconds()
                case .minutes:
                    TimeUpdateService.shared.unsubscribeFromMinutes()
                }
            }
    }
}

extension View {
    /// Automatically manage time update subscriptions for this view
    func timeUpdates(_ precision: TimeUpdateSubscription.TimePrecision) -> some View {
        modifier(TimeUpdateSubscription(precision: precision))
    }
}