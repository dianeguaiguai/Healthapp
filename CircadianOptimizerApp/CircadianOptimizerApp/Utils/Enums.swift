import Foundation

// MARK: - Onboarding Step Enum
enum OnboardingStep: Int, CaseIterable {
    case videoDemo = 0
    case welcome = 1
    case name = 2
    case sleepSchedule = 3
    case goals = 4
    case energyPatterns = 5
    case activityRequirements = 6
    case permissions = 7
    case privacy = 8

    var title: String {
        switch self {
        case .videoDemo: return "Demo"
        case .welcome: return "Welcome"
        case .name: return "Your Name"
        case .sleepSchedule: return "Sleep Schedule"
        case .goals: return "Your Goals"
        case .energyPatterns: return "Energy Patterns"
        case .activityRequirements: return "Activity Needs"
        case .permissions: return "Permissions"
        case .privacy: return "Privacy"
        }
    }
}

// MARK: - Tab Enum
enum Tab: String, CaseIterable {
    case home = "Home"
    case schedule = "Schedule"
    case create = "Create"
    case insights = "Insights"
    case profile = "Profile"

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .schedule: return "calendar"
        case .create: return "plus.circle.fill"
        case .insights: return "chart.line.uptrend.xyaxis"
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
