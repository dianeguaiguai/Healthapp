//
//  UserTypicalDay.swift
//  CircadianOptimizerApp
//
//  Model for storing user's typical daily activities during onboarding
//

import Foundation
import SwiftUI

// MARK: - Energy Demand Tier

/// Energy demand tier used to match activities to circadian energy levels
enum EnergyDemandTier {
    case high        // >70% of daily peak — Deep Work, Exercise
    case mediumHigh  // 50–70% — Creative, Learning
    case medium      // 30–50% — Admin, Meeting
    case low         // Natural dip — Recovery
}

// MARK: - OnboardingActivityType

/// Activity types available during onboarding schedule setup.
/// Includes both standard work activities (map to FocusBlockType) and
/// fixed activities (onboarding-only, cannot be optimized).
enum OnboardingActivityType: String, CaseIterable, Codable, Equatable {
    // Standard work activities (map to FocusBlockType)
    case deepWork = "Deep Work"
    case creative = "Creative"
    case admin = "Admin"
    case learning = "Learning"
    case meeting = "Meeting"
    case exercise = "Exercise"
    case recovery = "Recovery"
    
    // Fixed activities (onboarding-only, not optimizable)
    case familyTime = "Family Time"
    case childcare = "Childcare"
    case commute = "Commute"
    case lunch = "Lunch Break"
    
    /// Whether this activity is fixed (cannot be moved by optimizer)
    var isFixed: Bool {
        switch self {
        case .familyTime, .childcare, .commute, .lunch:
            return true
        default:
            return false
        }
    }

    /// Energy demand tier for circadian matching
    var energyDemandTier: EnergyDemandTier {
        switch self {
        case .deepWork, .exercise: return .high
        case .creative, .learning: return .mediumHigh
        case .meeting, .admin: return .medium
        case .recovery: return .low
        case .familyTime, .childcare, .commute, .lunch: return .medium
        }
    }

    /// Icon for display
    var icon: String {
        switch self {
        case .deepWork: return "brain.head.profile"
        case .creative: return "paintbrush.fill"
        case .admin: return "doc.text.fill"
        case .learning: return "book.fill"
        case .meeting: return "person.2.fill"
        case .exercise: return "figure.run"
        case .recovery: return "leaf.fill"
        case .familyTime: return "house.fill"
        case .childcare: return "figure.2.and.child.holdinghands"
        case .commute: return "car.fill"
        case .lunch: return "fork.knife"
        }
    }
    
    /// Color for display
    var color: Color {
        switch self {
        case .deepWork: return .blue
        case .creative: return .purple
        case .admin: return .orange
        case .learning: return .green
        case .meeting: return .red
        case .exercise: return .pink
        case .recovery: return .mint
        case .familyTime: return .teal
        case .childcare: return .pink.opacity(0.8)
        case .commute: return .gray
        case .lunch: return .yellow
        }
    }
    
    /// Display name
    var displayName: String {
        return rawValue
    }
    
    /// Convert to FocusBlockType (returns nil for fixed activities)
    func toFocusBlockType() -> FocusBlockType? {
        switch self {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .admin: return .admin
        case .learning: return .learning
        case .meeting: return .meeting
        case .exercise: return .exercise
        case .recovery: return .recovery
        case .familyTime, .childcare, .commute, .lunch:
            return nil  // Fixed activities don't map to FocusBlockType
        }
    }
    
    /// Create from FocusBlockType (for backward compatibility)
    static func from(_ focusBlockType: FocusBlockType) -> OnboardingActivityType {
        switch focusBlockType {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .admin: return .admin
        case .learning: return .learning
        case .meeting: return .meeting
        case .exercise: return .exercise
        case .recovery: return .recovery
        }
    }
    
    /// Flexible activities that can be optimized
    static var flexibleTypes: [OnboardingActivityType] {
        return allCases.filter { !$0.isFixed }
    }
    
    /// Fixed activities that block time slots
    static var fixedTypes: [OnboardingActivityType] {
        return allCases.filter { $0.isFixed }
    }
}

/// Represents a user's typical weekday schedule with hourly granularity
struct UserTypicalDay: Codable, Equatable {
    let hourlyActivities: [Int: OnboardingActivityType]  // Hour (0-23) -> Activity type
    let workStartHour: Int
    let workEndHour: Int
    let wakeHour: Int
    let bedHour: Int
    
    // MARK: - Custom Coding for backward compatibility
    
    enum CodingKeys: String, CodingKey {
        case hourlyActivities
        case workStartHour
        case workEndHour
        case wakeHour
        case bedHour
    }
    
    init(hourlyActivities: [Int: OnboardingActivityType], workStartHour: Int, workEndHour: Int, wakeHour: Int? = nil, bedHour: Int? = nil) {
        self.hourlyActivities = hourlyActivities
        self.workStartHour = workStartHour
        self.workEndHour = workEndHour
        self.wakeHour = wakeHour ?? workStartHour
        self.bedHour = bedHour ?? workEndHour
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        workStartHour = try container.decode(Int.self, forKey: .workStartHour)
        workEndHour = try container.decode(Int.self, forKey: .workEndHour)
        wakeHour = (try? container.decode(Int.self, forKey: .wakeHour)) ?? workStartHour
        bedHour = (try? container.decode(Int.self, forKey: .bedHour)) ?? workEndHour
        
        // Try to decode as OnboardingActivityType first
        if let activities = try? container.decode([Int: OnboardingActivityType].self, forKey: .hourlyActivities) {
            hourlyActivities = activities
        } else {
            // Fall back to decoding as FocusBlockType (backward compatibility)
            let legacyActivities = try container.decode([Int: FocusBlockType].self, forKey: .hourlyActivities)
            hourlyActivities = legacyActivities.mapValues { OnboardingActivityType.from($0) }
        }
    }
    
    /// All waking hours (from wake to bed)
    var wakingHours: [Int] {
        if wakeHour < bedHour {
            return Array(wakeHour..<bedHour)
        } else {
            return Array(wakeHour..<24) + Array(0..<bedHour)
        }
    }
    
    // MARK: - Activity Retrieval
    
    /// Get all activities as time windows (grouped consecutive same activities)
    func getActivities() -> [ActivityWindow] {
        var activities: [ActivityWindow] = []
        var currentActivity: OnboardingActivityType?
        var currentStartHour: Int?
        var currentDuration = 0
        
        // Sort hours to process in order
        let sortedHours = hourlyActivities.keys.sorted()
        
        for hour in sortedHours {
            guard let activity = hourlyActivities[hour] else { continue }
            
            if activity == currentActivity {
                // Continue current activity block
                currentDuration += 1
            } else {
                // Save previous activity block (if exists)
                if let prevActivity = currentActivity, let startHour = currentStartHour {
                    activities.append(ActivityWindow(
                        type: prevActivity,
                        startHour: startHour,
                        durationHours: currentDuration
                    ))
                }
                
                // Start new activity block
                currentActivity = activity
                currentStartHour = hour
                currentDuration = 1
            }
        }
        
        // Add last activity block
        if let activity = currentActivity, let startHour = currentStartHour {
            activities.append(ActivityWindow(
                type: activity,
                startHour: startHour,
                durationHours: currentDuration
            ))
        }
        
        return activities
    }
    
    /// Get activity for a specific hour
    func getActivity(for hour: Int) -> OnboardingActivityType? {
        return hourlyActivities[hour]
    }
    
    // MARK: - Fixed Activity Helpers
    
    /// Get hours that have fixed activities (cannot be optimized)
    func getFixedHours() -> Set<Int> {
        var fixedHours: Set<Int> = []
        for (hour, activity) in hourlyActivities {
            if activity.isFixed {
                fixedHours.insert(hour)
            }
        }
        return fixedHours
    }
    
    /// Get only flexible (non-fixed) activities as time windows
    func getFlexibleActivities() -> [ActivityWindow] {
        return getActivities().filter { !$0.type.isFixed }
    }
    
    /// Get only fixed activities as time windows
    func getFixedActivities() -> [ActivityWindow] {
        return getActivities().filter { $0.type.isFixed }
    }
}

/// Represents a time window for an activity
struct ActivityWindow: Identifiable {
    let id = UUID()
    let type: OnboardingActivityType
    let startHour: Int      // Hour of day (0-23)
    let durationHours: Int  // Duration in hours
    
    var endHour: Int {
        return (startHour + durationHours) % 24
    }
    
    /// Whether this activity is fixed (cannot be optimized)
    var isFixed: Bool {
        return type.isFixed
    }
    
    /// Format the time window for display (e.g., "9 AM - 12 PM")
    func formatTimeWindow() -> String {
        let startFormatted = formatHour(startHour)
        let endFormatted = formatHour(endHour)
        return "\(startFormatted) - \(endFormatted)"
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
}

// MARK: - UserDefaults Storage

extension UserDefaults {
    private static let typicalDayKey = "userTypicalDay"
    
    var userTypicalDay: UserTypicalDay? {
        get {
            guard let data = data(forKey: UserDefaults.typicalDayKey),
                  let day = try? JSONDecoder().decode(UserTypicalDay.self, from: data) else {
                return nil
            }
            return day
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                set(data, forKey: UserDefaults.typicalDayKey)
            }
        }
    }
}
