import Foundation
import SwiftUI
import Combine

// MARK: - Timezone Change Event
struct TimezoneChangeEvent {
    let previousTimezone: TimeZone
    let newTimezone: TimeZone
    let offsetChangeHours: Int
    let detectedAt: Date
    let isSignificantChange: Bool // > 2 hours difference
}

// MARK: - Travel State
enum TravelState {
    case home
    case traveling(daysInNewTimezone: Int, hoursOffset: Int)
    case adapted // Fully adapted to new timezone (after ~1 day per hour of change)
}

// MARK: - Timezone Manager
/// Detects timezone changes, manages travel state, and provides jet lag adjustments
class TimezoneManager: ObservableObject {
    static let shared = TimezoneManager()
    
    // MARK: - Published Properties
    @Published var currentTimezone: TimeZone
    @Published var homeTimezone: TimeZone
    @Published var travelState: TravelState = .home
    @Published var lastTimezoneChange: TimezoneChangeEvent?
    @Published var jetLagAdjustmentFactor: Double = 1.0 // 0.5 = severe jet lag, 1.0 = fully adapted
    
    // MARK: - Private Properties
    private var cancellables = Set<AnyCancellable>()
    private let storageKey = "timezoneManager.state"
    private var timezoneCheckTimer: Timer?
    
    // MARK: - Constants
    private let significantChangeThresholdHours = 2
    private let adaptationDaysPerHour = 1.0 // Takes ~1 day to adapt per hour of timezone change
    
    // MARK: - Initialization
    private init() {
        // Load stored timezone or use current as home
        self.homeTimezone = Self.loadHomeTimezone() ?? TimeZone.current
        self.currentTimezone = TimeZone.current
        
        // Load travel state
        self.loadTravelState()
        
        // Start monitoring timezone changes
        self.startMonitoring()
        
        AppLogger.info("🌍 [TIMEZONE] TimezoneManager initialized - Home: \(homeTimezone.identifier), Current: \(currentTimezone.identifier)", category: .energy)
    }
    
    // MARK: - Monitoring
    private func startMonitoring() {
        // Listen for system timezone change notifications
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleTimezoneChange),
            name: NSNotification.Name.NSSystemTimeZoneDidChange,
            object: nil
        )
        
        // Periodic check (every 5 minutes) to catch changes even if notification doesn't fire
        timezoneCheckTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.checkForTimezoneChange()
        }
        
        // Initial check
        checkForTimezoneChange()
        
        AppLogger.info("🌍 [TIMEZONE] Started monitoring timezone changes", category: .energy)
    }
    
    @objc private func handleTimezoneChange() {
        AppLogger.info("🌍 [TIMEZONE] Received NSSystemTimeZoneDidChange notification", category: .energy)
        checkForTimezoneChange()
    }
    
    private func checkForTimezoneChange() {
        let newTimezone = TimeZone.current
        
        guard newTimezone.identifier != currentTimezone.identifier else {
            return // No change
        }
        
        // Calculate offset change in hours
        let previousOffset = currentTimezone.secondsFromGMT()
        let newOffset = newTimezone.secondsFromGMT()
        let offsetChangeHours = (newOffset - previousOffset) / 3600
        
        let isSignificant = abs(offsetChangeHours) >= significantChangeThresholdHours
        
        let event = TimezoneChangeEvent(
            previousTimezone: currentTimezone,
            newTimezone: newTimezone,
            offsetChangeHours: offsetChangeHours,
            detectedAt: Date(),
            isSignificantChange: isSignificant
        )
        
        AppLogger.info("""
            🌍 [TIMEZONE] Timezone changed:
            • From: \(currentTimezone.identifier) (UTC\(previousOffset/3600))
            • To: \(newTimezone.identifier) (UTC\(newOffset/3600))
            • Change: \(offsetChangeHours) hours
            • Significant: \(isSignificant)
            """, category: .energy)
        
        // Update current timezone
        self.currentTimezone = newTimezone
        self.lastTimezoneChange = event
        
        if isSignificant {
            handleSignificantTimezoneChange(event: event)
        }
        
        // Notify other parts of the app
        NotificationCenter.default.post(
            name: .timezoneDidChange,
            object: event
        )
        
        // Save state
        saveTravelState()
    }
    
    private func handleSignificantTimezoneChange(event: TimezoneChangeEvent) {
        // Check if returning home
        if event.newTimezone.identifier == homeTimezone.identifier {
            AppLogger.info("🏠 [TIMEZONE] Returned to home timezone", category: .energy)
            travelState = .home
            jetLagAdjustmentFactor = 1.0
        } else {
            // Started traveling or moved to new timezone
            AppLogger.warning("✈️ [TIMEZONE] Significant timezone change detected - entering travel mode", category: .energy)
            travelState = .traveling(daysInNewTimezone: 0, hoursOffset: event.offsetChangeHours)
            
            // Calculate initial jet lag severity
            calculateJetLagAdjustment()
            
            // Show in-app notification
            let notification = InAppNotification(
                title: "Timezone Changed",
                message: "Timezone changed by \(abs(event.offsetChangeHours))h. Energy calculations adjusted for jet lag.",
                type: .info,
                icon: "airplane.circle.fill"
            )
            InAppNotificationManager.shared.showNotification(notification, duration: 5.0)
        }
        
        // Invalidate cached energy calculations
        NotificationCenter.default.post(name: .energyCalculationShouldRefresh, object: nil)
    }
    
    // MARK: - Circadian Adaptation Calculation
    private func calculateJetLagAdjustment() {
        guard case .traveling(let days, let hoursOffset) = travelState else {
            jetLagAdjustmentFactor = 1.0
            return
        }
        
        let totalOffsetHours = abs(hoursOffset)
        
        // Adaptation curve: ~1 day per hour of timezone change
        // Progress represents how much we've shifted from body clock to local time
        let totalAdaptationDays = Double(totalOffsetHours) * adaptationDaysPerHour
        let adaptationProgress = min(1.0, Double(days) / totalAdaptationDays)
        
        // Store adaptation progress (0.0 = fully on body clock, 1.0 = fully on local time)
        jetLagAdjustmentFactor = adaptationProgress
        
        AppLogger.info("""
            ✈️ [TIMEZONE] Circadian adaptation:
            • Days in new timezone: \(days)
            • Hours offset: \(hoursOffset)
            • Adaptation progress: \(Int(adaptationProgress * 100))%
            • Blend factor: \(String(format: "%.2f", jetLagAdjustmentFactor)) (0=body clock, 1=local time)
            """, category: .energy)
    }
    
    // MARK: - Daily Update
    /// Call this once per day to update travel state
    func updateTravelState() {
        guard case .traveling(let days, let hoursOffset) = travelState else {
            return
        }
        
        let newDays = days + 1
        let totalOffsetHours = abs(hoursOffset)
        let totalAdaptationDays = Int(Double(totalOffsetHours) * adaptationDaysPerHour)
        
        if newDays >= totalAdaptationDays {
            // Fully adapted
            AppLogger.info("🌍 [TIMEZONE] Fully adapted to new timezone after \(newDays) days", category: .energy)
            travelState = .adapted
            jetLagAdjustmentFactor = 1.0
        } else {
            travelState = .traveling(daysInNewTimezone: newDays, hoursOffset: hoursOffset)
            calculateJetLagAdjustment()
        }
        
        saveTravelState()
        
        // Notify app to refresh energy calculations
        NotificationCenter.default.post(name: .energyCalculationShouldRefresh, object: nil)
    }
    
    // MARK: - Energy Adjustment (Body Clock Approach)
    
    /// Get the adaptation progress (0.0 = fully on body clock, 1.0 = fully adapted to local time)
    func getAdaptationProgress() -> Double {
        return jetLagAdjustmentFactor
    }
    
    /// Get circadian misalignment in hours (how far off from home timezone body clock)
    func getCircadianMisalignmentHours() -> Int {
        guard case .traveling(_, let hoursOffset) = travelState else {
            return 0
        }
        return hoursOffset
    }
    
    /// Get the effective "body clock" hour based on home timezone
    /// Returns the hour your body thinks it is, accounting for timezone change
    /// - Parameter localTime: The current local time in the new timezone
    /// - Returns: The hour in your body's circadian rhythm (0-23)
    func getBodyClockHour(for localTime: Date) -> Int {
        let calendar = Calendar.current
        let localHour = calendar.component(.hour, from: localTime)
        
        guard case .traveling(_, let hoursOffset) = travelState else {
            return localHour // No adjustment needed
        }
        
        // Adjust local hour by timezone offset to get body clock hour
        let bodyClockHour = localHour - hoursOffset
        
        // Normalize to 0-23 range
        if bodyClockHour < 0 {
            return bodyClockHour + 24
        } else if bodyClockHour >= 24 {
            return bodyClockHour - 24
        }
        
        return bodyClockHour
    }
    
    /// Get blended energy score between body clock and local time
    /// - Parameters:
    ///   - bodyClockScore: Energy score for body clock hour
    ///   - localTimeScore: Energy score for local time hour
    /// - Returns: Blended score based on adaptation progress
    func getBlendedEnergyScore(bodyClockScore: Double, localTimeScore: Double) -> Double {
        let adaptationProgress = jetLagAdjustmentFactor
        
        // Blend: Start with 100% body clock, gradually shift to 100% local time
        let blendedScore = (1.0 - adaptationProgress) * bodyClockScore + adaptationProgress * localTimeScore
        
        return blendedScore
    }
    
    // MARK: - Home Timezone Management
    func setHomeTimezone(_ timezone: TimeZone) {
        homeTimezone = timezone
        UserDefaults.standard.set(timezone.identifier, forKey: "homeTimezone")
        AppLogger.info("🏠 [TIMEZONE] Set home timezone to \(timezone.identifier)", category: .energy)
        
        // Recalculate travel state
        if currentTimezone.identifier == homeTimezone.identifier {
            travelState = .home
            jetLagAdjustmentFactor = 1.0
            saveTravelState()
        }
    }
    
    func setCurrentAsHomeTimezone() {
        setHomeTimezone(TimeZone.current)
    }
    
    // MARK: - Persistence
    private static func loadHomeTimezone() -> TimeZone? {
        guard let identifier = UserDefaults.standard.string(forKey: "homeTimezone"),
              let timezone = TimeZone(identifier: identifier) else {
            return nil
        }
        return timezone
    }
    
    private func saveTravelState() {
        let state: [String: Any] = [
            "currentTimezone": currentTimezone.identifier,
            "homeTimezone": homeTimezone.identifier,
            "travelStateRaw": travelStateToString(),
            "jetLagAdjustmentFactor": jetLagAdjustmentFactor,
            "lastUpdateTimestamp": Date().timeIntervalSince1970 // Store as timestamp (Double)
        ]
        
        if let data = try? JSONSerialization.data(withJSONObject: state) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
    
    private func loadTravelState() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        
        if let stateString = state["travelStateRaw"] as? String {
            travelState = travelStateFromString(stateString)
        }
        
        if let factor = state["jetLagAdjustmentFactor"] as? Double {
            jetLagAdjustmentFactor = factor
        }
        
        if let lastUpdateTimestamp = state["lastUpdateTimestamp"] as? Double {
            // Convert timestamp back to Date
            let lastUpdate = Date(timeIntervalSince1970: lastUpdateTimestamp)
            
            // Check if we need to update days count
            let daysSinceLastUpdate = Calendar.current.dateComponents([.day], from: lastUpdate, to: Date()).day ?? 0
            if daysSinceLastUpdate > 0 {
                for _ in 0..<daysSinceLastUpdate {
                    updateTravelState()
                }
            }
        }
    }
    
    private func travelStateToString() -> String {
        switch travelState {
        case .home:
            return "home"
        case .traveling(let days, let offset):
            return "traveling:\(days):\(offset)"
        case .adapted:
            return "adapted"
        }
    }
    
    private func travelStateFromString(_ string: String) -> TravelState {
        if string == "home" {
            return .home
        } else if string == "adapted" {
            return .adapted
        } else if string.hasPrefix("traveling:") {
            let parts = string.split(separator: ":")
            if parts.count == 3,
               let days = Int(parts[1]),
               let offset = Int(parts[2]) {
                return .traveling(daysInNewTimezone: days, hoursOffset: offset)
            }
        }
        return .home
    }
    
    // MARK: - Recommendations
    func getJetLagRecommendations() -> [String] {
        guard case .traveling(let days, let hoursOffset) = travelState else {
            return []
        }
        
        var recommendations: [String] = []
        
        // Adaptation status
        let adaptationPercent = Int(jetLagAdjustmentFactor * 100)
        let totalDays = Int(Double(abs(hoursOffset)) * adaptationDaysPerHour)
        recommendations.append("Your circadian rhythm is \(adaptationPercent)% shifted to local time")
        recommendations.append("Expected full adaptation: ~\(totalDays) days total (Day \(days + 1)/\(totalDays))")
        
        // Light exposure recommendations (critical for circadian shift)
        if hoursOffset > 0 {
            // Traveled east (need to advance circadian clock - wake earlier)
            recommendations.append("💡 Get bright light exposure early: 7-9 AM local time")
            recommendations.append("🌙 Avoid bright screens/lights after 7 PM local time")
            recommendations.append("☀️ Spend time outdoors in morning sunlight to shift faster")
        } else {
            // Traveled west (need to delay circadian clock - stay up later)
            recommendations.append("💡 Get bright light in late afternoon: 5-7 PM local time")
            recommendations.append("🌙 Avoid bright light in early morning (before 8 AM)")
            recommendations.append("☀️ Evening sunlight exposure helps delay your rhythm")
        }
        
        // Exercise timing for rhythm shift
        if hoursOffset > 0 {
            recommendations.append("🏃 Exercise in morning (before 10 AM) to advance your clock")
        } else {
            recommendations.append("🏃 Exercise in afternoon/evening to delay your clock")
        }
        
        // Meal timing (powerful circadian entrainer)
        recommendations.append("🍽️ Eat meals ONLY at local times - skip meals at body clock times")
        
        // Sleep strategies
        if days < 3 {
            if adaptationPercent < 30 {
                recommendations.append("😴 Short strategic naps OK (20 min), but stick to local bedtime")
            } else {
                recommendations.append("😴 Avoid naps now - helps consolidate nighttime sleep")
            }
        }
        
        // Melatonin timing (if applicable)
        if days < 5 {
            if hoursOffset > 0 {
                recommendations.append("💊 Consider melatonin 2 hours before desired bedtime (local)")
            }
        }
        
        return recommendations
    }
    
    deinit {
        timezoneCheckTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }
}

// MARK: - Notification Names
extension Notification.Name {
    static let timezoneDidChange = Notification.Name("timezoneDidChange")
    static let energyCalculationShouldRefresh = Notification.Name("energyCalculationShouldRefresh")
}
