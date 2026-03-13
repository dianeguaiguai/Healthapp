//
//  OptimizedScheduleManager.swift
//  CircadianOptimizerApp
//
//  Manages the user's optimized daily schedule template
//

import Foundation
import Combine

/// Manages the optimized schedule template generated during onboarding
class OptimizedScheduleManager: ObservableObject {
    static let shared = OptimizedScheduleManager()
    
    @Published var optimizedSchedule: SavedOptimizedSchedule?
    @Published var isExpanded: Bool = false
    
    private let userDefaultsKey = "optimizedScheduleTemplate"
    private let expandedStateKey = "optimizedScheduleExpanded"
    
    private init() {
        loadSchedule()
        isExpanded = UserDefaults.standard.bool(forKey: expandedStateKey)
    }
    
    // MARK: - Public Methods
    
    /// Save the optimized schedule from onboarding
    func saveOptimizedSchedule(activities: [OptimizedActivity], workStartHour: Int, workEndHour: Int) {
        let schedule = SavedOptimizedSchedule(
            activities: activities.map { SavedOptimizedActivity(from: $0) },
            workStartHour: workStartHour,
            workEndHour: workEndHour,
            createdAt: Date(),
            lastModified: Date()
        )
        
        if let encoded = try? JSONEncoder().encode(schedule) {
            UserDefaults.standard.set(encoded, forKey: userDefaultsKey)
            self.optimizedSchedule = schedule
            
            // Also sync to CloudKit
            UserPreferencesManager.shared.triggerCloudSync()
            
            AppLogger.info("📅 [SCHEDULE] Saved optimized schedule with \(activities.count) activities", category: .energy)
        }
    }
    
    /// Load saved schedule
    func loadSchedule() {
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let schedule = try? JSONDecoder().decode(SavedOptimizedSchedule.self, from: data) {
            self.optimizedSchedule = schedule
            AppLogger.info("📅 [SCHEDULE] Loaded optimized schedule with \(schedule.activities.count) activities", category: .energy)
        }
    }
    
    /// Clear the saved schedule
    func clearSchedule() {
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
        optimizedSchedule = nil
    }
    
    /// Toggle expanded state
    func toggleExpanded() {
        isExpanded.toggle()
        UserDefaults.standard.set(isExpanded, forKey: expandedStateKey)
    }
    
    /// Get activities for a specific time range
    func getActivitiesForTimeRange(from startHour: Int, to endHour: Int) -> [SavedOptimizedActivity] {
        guard let schedule = optimizedSchedule else { return [] }
        return schedule.activities.filter { activity in
            activity.optimizedStartHour >= startHour && activity.optimizedStartHour < endHour
        }
    }
    
    /// Get the current or next activity based on current time
    func getCurrentOrNextActivity() -> SavedOptimizedActivity? {
        guard let schedule = optimizedSchedule else { return nil }
        let currentHour = Calendar.current.component(.hour, from: Date())
        
        // Find activity that covers current hour or starts next
        let sorted = schedule.activities.sorted { $0.optimizedStartHour < $1.optimizedStartHour }
        
        // Check if current hour is within an activity
        for activity in sorted {
            let endHour = activity.optimizedStartHour + activity.durationHours
            if currentHour >= activity.optimizedStartHour && currentHour < endHour {
                return activity
            }
        }
        
        // Find next activity
        return sorted.first { $0.optimizedStartHour > currentHour }
    }
    
    /// Save an edited schedule directly from SavedOptimizedActivity array
    func saveEditedSchedule(activities: [SavedOptimizedActivity], workStartHour: Int, workEndHour: Int) {
        let schedule = SavedOptimizedSchedule(
            activities: activities,
            workStartHour: workStartHour,
            workEndHour: workEndHour,
            createdAt: optimizedSchedule?.createdAt ?? Date(),
            lastModified: Date()
        )
        
        if let encoded = try? JSONEncoder().encode(schedule) {
            UserDefaults.standard.set(encoded, forKey: userDefaultsKey)
            self.optimizedSchedule = schedule
            
            // Also sync to CloudKit
            UserPreferencesManager.shared.triggerCloudSync()
            
            AppLogger.info("📅 [SCHEDULE] Saved edited schedule with \(activities.count) activities", category: .energy)
        }
    }
    
    /// Check if schedule has been set up
    var hasSchedule: Bool {
        return optimizedSchedule != nil && !(optimizedSchedule?.activities.isEmpty ?? true)
    }
}

// MARK: - Saved Models (Codable versions)

struct SavedOptimizedSchedule: Codable {
    let activities: [SavedOptimizedActivity]
    let workStartHour: Int
    let workEndHour: Int
    let createdAt: Date
    var lastModified: Date
    
    /// Get activities sorted by optimized start hour
    var sortedActivities: [SavedOptimizedActivity] {
        activities.sorted { $0.optimizedStartHour < $1.optimizedStartHour }
    }
    
    /// Get flexible (non-fixed) activities
    var flexibleActivities: [SavedOptimizedActivity] {
        activities.filter { !$0.isFixed }
    }
    
    /// Get fixed activities
    var fixedActivities: [SavedOptimizedActivity] {
        activities.filter { $0.isFixed }
    }
}

struct SavedOptimizedActivity: Codable, Identifiable {
    let id: UUID
    let activityType: String  // Store as string for Codable
    let originalStartHour: Int
    let optimizedStartHour: Int
    let durationHours: Int
    let reason: String
    let isFixed: Bool
    
    init(from activity: OptimizedActivity) {
        self.id = UUID()
        self.activityType = activity.type.rawValue
        self.originalStartHour = activity.originalStartHour
        self.optimizedStartHour = activity.optimizedStartHour
        self.durationHours = activity.durationHours
        self.reason = activity.reason
        self.isFixed = activity.isFixed
    }
    
    /// Create directly from user-edited data
    init(type: OnboardingActivityType, startHour: Int, durationHours: Int, isFixed: Bool = false) {
        self.id = UUID()
        self.activityType = type.rawValue
        self.originalStartHour = startHour  // After edit, original = current
        self.optimizedStartHour = startHour
        self.durationHours = durationHours
        self.reason = "User edited"
        self.isFixed = isFixed
    }
    
    /// Convert back to OnboardingActivityType
    var type: OnboardingActivityType? {
        OnboardingActivityType(rawValue: activityType)
    }
    
    /// Get display name
    var displayName: String {
        type?.displayName ?? activityType.capitalized
    }
    
    /// Get icon
    var icon: String {
        type?.icon ?? "questionmark.circle"
    }
    
    /// Get color
    var color: SwiftUI.Color {
        type?.color ?? .gray
    }
    
    /// Format time string (e.g., "9 AM")
    var formattedTime: String {
        let hour = optimizedStartHour
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
    
    /// Format time range (e.g., "9 AM - 11 AM")
    var formattedTimeRange: String {
        let startHour = optimizedStartHour
        let endHour = (startHour + durationHours) % 24
        
        func formatHour(_ h: Int) -> String {
            let period = h >= 12 ? "PM" : "AM"
            let display = h == 0 ? 12 : (h > 12 ? h - 12 : h)
            return "\(display)\(period)"
        }
        
        if durationHours == 1 {
            return formatHour(startHour)
        } else {
            return "\(formatHour(startHour))-\(formatHour(endHour))"
        }
    }
    
    /// Convert to FocusBlockType for creating focus blocks
    var focusBlockType: FocusBlockType? {
        guard let actType = type else { return nil }
        switch actType {
        case .deepWork: return .deepWork
        case .creative: return .creative
        case .learning: return .learning
        case .meeting: return .meeting
        case .admin: return .admin
        case .recovery: return .recovery
        case .exercise: return .exercise
        case .familyTime, .childcare, .commute, .lunch: return nil
        }
    }
}

import SwiftUI
