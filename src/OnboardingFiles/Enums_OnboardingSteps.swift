import Foundation

// MARK: - Notification Names Extension
extension NSNotification.Name {
    static let healthKitDataQualityImproved = NSNotification.Name("healthKitDataQualityImproved")
}

// MARK: - Onboarding Step Enum
enum OnboardingStep: Int, CaseIterable {
    case videoDemo = 0
    case healthHabitsIntro = 1         // ✅ NEW: Replaces welcome
    case name = 2
    case age = 3
    case hydration = 4                 // ✅ NEW: Separate hydration step
    case coffee = 5                     // ✅ NEW: Separate coffee step
    case meals = 6                      // ✅ NEW: Separate meals step
    case healthKitPermission = 7       // ✅ MOVED: Before focus questions
    case locationPermission = 8         // ✅ MOVED: Combined with HealthKit
    case manualSleepSchedule = 9
    case energyPatterns = 10            // ✅ MOVED: After permissions
    case energyPatternsLow = 11         // ✅ Auto-skip (consolidated)
    case activityRequirements = 12
    case activityEnergyBaselines = 13
    case dopamineBaselines = 14
    case calendarPermission = 15        // ✅ MOVED: After focus questions
    case notificationPermission = 16
    case privacy = 17
    case dataProcessing = 18
    case healthReport = 19

    var title: String {
        switch self {
        case .videoDemo: return "Demo"
        case .healthHabitsIntro: return "Welcome"
        case .name: return "Your Name"
        case .age: return "Your Age"
        case .hydration: return "Hydration"
        case .coffee: return "Coffee"
        case .meals: return "Meals"
        case .healthKitPermission: return "Apple Health"
        case .locationPermission: return "Location Access"
        case .manualSleepSchedule: return "Sleep Schedule"
        case .energyPatterns: return "Energy Patterns"
        case .energyPatternsLow: return "Low Energy Times"
        case .activityRequirements: return "Activity Needs"
        case .activityEnergyBaselines: return "Energy Baselines"
        case .dopamineBaselines: return "Focus Patterns"
        case .calendarPermission: return "Calendar Access"
        case .notificationPermission: return "Notifications"
        case .privacy: return "Privacy"
        case .dataProcessing: return "Processing"
        case .healthReport: return "Health Insights"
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
