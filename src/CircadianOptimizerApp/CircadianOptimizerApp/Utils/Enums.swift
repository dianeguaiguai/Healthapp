import Foundation
import SwiftUI

// MARK: - Notification Names Extension
extension NSNotification.Name {
    static let healthKitDataQualityImproved = NSNotification.Name("healthKitDataQualityImproved")
}

// MARK: - Onboarding Step Enum
enum OnboardingStep: Int, CaseIterable {
    case videoDemo = 0
    case authentication = 1        // ✅ NEW: First step - registration
    case healthHabitsIntro = 2       // Shifted from 1
    case homePreview = 3              // Shifted from 2
    case name = 4                     // Shifted from 3
    case age = 5                      // Shifted from 4
    case hydration = 6                // Shifted from 5
    case coffee = 7                   // Shifted from 6
    case meals = 8                    // Shifted from 7
    case healthKitPermission = 9      // Shifted from 8
    case locationPermission = 10      // Shifted from 9
    case manualSleepSchedule = 11    // Shifted from 10
    case workHours = 12               // Shifted from 11
    case energyPatterns = 13          // Shifted from 12
    case energyPatternsLow = 14       // Shifted from 13
    case activityRequirements = 15    // Shifted from 14
    case activityEnergyBaselines = 16 // Shifted from 15
    case dopamineBaselines = 17       // Shifted from 16
    case calendarPermission = 18      // Shifted from 17
    case notificationPermission = 19   // Shifted from 18
    case typicalDay = 20              // ✅ NEW: User fills their typical weekday
    case completion = 21              // Shifted from 20
    case dataProcessing = 22          // Shifted from 21
    case healthReport = 23            // Shifted from 22
    case mapYourDay = 24              // Bridge screen before DailyRhythmView
    case stayOnTrack = 25             // Combined calendar + notification permissions
    case personalIntro = 26           // NEW: Guide screen before QuickSetup
    case goalsIntro = 27              // NEW: Guide screen before EnergyAndActivitySetupView
    case scheduleIntro = 28           // NEW: Guide screen before StayOnTrack

    var title: String {
        switch self {
        case .videoDemo: return "Demo"
        case .authentication: return "Sign In"
        case .healthHabitsIntro: return "Welcome"
        case .homePreview: return "App Preview"
        case .name: return "Your Name"
        case .age: return "Your Age"
        case .hydration: return "Hydration"
        case .coffee: return "Coffee"
        case .meals: return "Meals"
        case .healthKitPermission: return "Apple Health"
        case .locationPermission: return "Location Access"
        case .manualSleepSchedule: return "Sleep Schedule"
        case .workHours: return "Work Hours"
        case .energyPatterns: return "Energy Patterns"
        case .energyPatternsLow: return "Low Energy Times"
        case .activityRequirements: return "Activity Needs"
        case .activityEnergyBaselines: return "Energy Baselines"
        case .dopamineBaselines: return "Focus Patterns"
        case .calendarPermission: return "Calendar Access"
        case .notificationPermission: return "Notifications"
        case .typicalDay: return "Your Typical Day"
        case .completion: return "Completion"
        case .dataProcessing: return "Processing"
        case .healthReport: return "Health Insights"
        case .mapYourDay: return "Map Your Day"
        case .stayOnTrack: return "Stay on Track"
        case .personalIntro: return "Let's Make This Yours"
        case .goalsIntro: return "You're Doing Great"
        case .scheduleIntro: return "Build Your Schedule"
        }
    }
}

// MARK: - Tab Enum
enum Tab: String, CaseIterable {
    case home = "Home"
    case logbook = "Logbook"
    case schedule = "Schedule"
    case family = "Family"
    case profile = "Profile"

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .logbook: return "book.closed.fill"
        case .schedule: return "calendar"
        case .family: return "person.2.fill"
        case .profile: return "person.fill"
        }
    }

    /// Tabs shown in the bottom bar.
    static var visibleTabs: [Tab] {
        if CoachRedesignFlags.simplifiedNavigation {
            return [.home, .logbook]
        }
        return allCases.filter { $0 != .family || CoachRedesignFlags.familyModeEnabled }
    }

    /// Label shown in the bottom bar.
    var title: String {
        guard CoachRedesignFlags.simplifiedNavigation else { return rawValue }
        switch self {
        case .home: return String(localized: "Today")
        case .logbook: return String(localized: "Patterns")
        default: return rawValue
        }
    }
}

// MARK: - Calendar Sync Option Enum
enum CalendarSyncOption: String, CaseIterable {
    case appleOnly = "apple_only"
    case gmailSync = "gmail_sync"
    case both = "both"

    var title: String {
        switch self {
        case .appleOnly: return "Apple Calendar Only"
        case .gmailSync: return "Gmail/Google Calendar"
        case .both: return "Both Apple & Gmail"
        }
    }

    var description: String {
        switch self {
        case .appleOnly: return "Use your iPhone's built-in calendar"
        case .gmailSync: return "Sync with your Gmail account"
        case .both: return "Sync with both calendars"
        }
    }

    var icon: String {
        switch self {
        case .appleOnly: return "calendar"
        case .gmailSync: return "envelope.circle"
        case .both: return "calendar.badge.plus"
        }
    }
}

// MARK: - Onboarding Energy Problem Enum
enum OnboardingEnergyProblem: String, CaseIterable, Codable {
    case afternoonDip = "afternoon_dip"
    case morningSluggish = "morning_sluggish"
    case inconsistentEnergy = "inconsistent_energy"
    case lowOverallEnergy = "low_overall_energy"
    case eveningCrash = "evening_crash"
    case postMealSlump = "post_meal_slump"
    case noMajorProblem = "no_major_problem"
    
    var title: String {
        switch self {
        case .afternoonDip: return "Afternoon Energy Dip"
        case .morningSluggish: return "Slow Morning Start"
        case .inconsistentEnergy: return "Inconsistent Energy"
        case .lowOverallEnergy: return "Low Energy Overall"
        case .eveningCrash: return "Evening Energy Crash"
        case .postMealSlump: return "Post-Meal Slump"
        case .noMajorProblem: return "Just Optimize"
        }
    }
    
    var description: String {
        switch self {
        case .afternoonDip: return "I feel OK in the morning but become sluggish in the afternoon"
        case .morningSluggish: return "I struggle to feel energized when I wake up"
        case .inconsistentEnergy: return "My energy levels fluctuate unpredictably"
        case .lowOverallEnergy: return "I generally feel low energy most of the time"
        case .eveningCrash: return "I crash hard in the evening, can't stay focused"
        case .postMealSlump: return "I feel tired and sluggish after meals"
        case .noMajorProblem: return "I want to optimize my energy for peak performance"
        }
    }
    
    var icon: String {
        switch self {
        case .afternoonDip: return "sun.horizon.fill"
        case .morningSluggish: return "sunrise.fill"
        case .inconsistentEnergy: return "waveform.path.ecg"
        case .lowOverallEnergy: return "battery.25"
        case .eveningCrash: return "moon.fill"
        case .postMealSlump: return "fork.knife"
        case .noMajorProblem: return "sparkles"
        }
    }
    
    var color: Color {
        switch self {
        case .afternoonDip: return .orange
        case .morningSluggish: return .yellow
        case .inconsistentEnergy: return .purple
        case .lowOverallEnergy: return .red
        case .eveningCrash: return .indigo
        case .postMealSlump: return .green
        case .noMajorProblem: return .blue
        }
    }
}
