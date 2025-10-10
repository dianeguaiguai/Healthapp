# 📘 Coding Guidelines - CircadianOptimizer App

## Purpose

This document outlines coding standards and best practices for the CircadianOptimizer app to ensure consistency, maintainability, and prevent code duplication.

---

## ✅ Required Practices

### 1. **Date & Time Formatting**

**ALWAYS use `DateFormatterCache` for date/time formatting**

```swift
// ✅ CORRECT - Use cached formatters
let timeString = DateFormatterCache.shortTime.string(from: date)
let dateString = DateFormatterCache.longDate.string(from: date)
let dateKey = DateFormatterCache.dateKey.string(from: date)

// ❌ WRONG - Never create new DateFormatter instances
let formatter = DateFormatter()  // NO! This is ~1000x slower
formatter.timeStyle = .short
let timeString = formatter.string(from: date)
```

**Available formatters in DateFormatterCache:**
- `shortTime` - "2:30 PM"
- `hourMinute` - "2:30 PM" (h:mm a format)
- `time24Hour` - "14:30"
- `shortDate` - "5 Oct"
- `longDate` - "Monday, October 5"
- `dateKey` - "2025-10-05" (for dictionary keys)
- `dayOfWeekShort` - "Mon"
- `dayOfWeekLetter` - "M"
- `shortDateTime` - "Mon 14:30"
- `iso8601` - ISO 8601 format

**Why:** Creating `DateFormatter()` repeatedly is ~1000x slower than reusing cached instances. This significantly impacts UI performance.

---

### 2. **Duration Formatting**

**ALWAYS use `FormattingHelpers.formatDuration()` for duration formatting**

```swift
// ✅ CORRECT - Use centralized helper
let durationText = FormattingHelpers.formatDuration(timeInterval)
// Returns: "2h 30m" or "45m"

// ❌ WRONG - Don't implement your own duration formatting
private func formatDuration(_ duration: TimeInterval) -> String {
    let hours = Int(duration) / 3600  // NO! Duplicate code
    // ...
}
```

**Available helpers:**
- `formatDuration(_ duration: TimeInterval)` - "2h 30m" or "45m"
- `formatDurationLong(_ duration: TimeInterval)` - "2 hours 30 minutes"
- `formatTimeRange(start: Int, end: Int)` - "9:00 AM - 11:00 AM"
- `formatRelativeTime(_ date: Date)` - "Today at 2:30 PM"
- `formatSleepDuration(_ duration: TimeInterval)` - Alias for formatDuration

**Why:** Single source of truth prevents inconsistent formatting and maintenance nightmares.

---

### 3. **Energy Color System**

**ALWAYS use `EnergyColorSystem` for energy-related colors**

```swift
// ✅ CORRECT - Use centralized color system
let color = EnergyColorSystem.getEnergyColor(score: energyScore)
let color = EnergyColorSystem.getEnergyColor(level: "Medium-Low")
let matchColor = EnergyColorSystem.getPerformanceColor(score: matchPercentage)

// ❌ WRONG - Don't implement duplicate color functions
private func getEnergyColor(for score: Double) -> Color {
    switch score {  // NO! This duplicates EnergyColorSystem logic
        // ...
    }
}
```

**Color systems:**
- **Thermal Scale (Energy Levels):** Red (hot/high) → Orange → Yellow → Cyan → Blue (cold/low)
- **Traffic Light (Performance Match):** Green (excellent) → Orange (good) → Red (poor)

**Why:** We had 15+ duplicate color functions causing inconsistency bugs (green vs cyan for Medium-Low).

---

### 4. **TCM Phase Calculations**

**ALWAYS use `SmartRecommendationEngine.getTCMPhaseForHour()` for TCM phase names**

```swift
// ✅ CORRECT - Use canonical implementation
let phaseName = SmartRecommendationEngine.getTCMPhaseForHour(hour)
let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

// ❌ WRONG - Don't duplicate TCM phase logic
private func getTCMPhase(for hour: Int) -> String {
    let hoursAfterWake = hour - wakeHour  // NO! Duplicate logic
    switch hoursAfterWake { ... }
}
```

**Why:** Single source of truth for wake-time-adapted TCM phases.

---

### 5. **Schedule Suggestions**

**ALWAYS use `ScheduleManager` for focus block suggestions**

```swift
// ✅ CORRECT - Use centralized ScheduleManager
let suggestions = ScheduleManager.getSuggestedFocusBlocks(
    currentTime: currentTime,
    focusBlockManager: focusBlockManager,
    calendarEvents: calendarEvents
)

// ❌ WRONG - Don't implement custom suggestion logic
private func getNextOptimalTimes() -> [Date] {
    // NO! This duplicates ScheduleManager logic and may miss sleep filtering
}
```

**Why:** Ensures consistent suggestions across Home and Schedule pages, includes sleep time filtering.

---

### 6. **Logging**

**ALWAYS use `AppLogger` instead of `print()` statements**

```swift
// ✅ CORRECT - Use AppLogger with appropriate level and category
AppLogger.info("Added focus block: \(block.title)", category: .focusBlock)
AppLogger.error("Failed to load data: \(error)", category: .health)
AppLogger.debug("Energy score: \(score)", category: .energy)
AppLogger.warning("Calendar access denied", category: .calendar)
AppLogger.success("Sync completed successfully", category: .general)

// ❌ WRONG - Don't use print statements
print("Added focus block")  // NO! No categorization, always shows in production
print("🔍 Energy score: \(score)")  // NO! No log levels or filtering
```

**Log levels:**
- `debug` 🔍 - Detailed debugging information
- `info` ℹ️ - General information
- `warning` ⚠️ - Warning messages
- `error` ❌ - Error messages
- `success` ✅ - Success messages

**Log categories:**
- `.feedback` - User feedback submission
- `.schedule` - Schedule and conflicts
- `.energy` - Energy calculations
- `.focusBlock` - Focus block operations
- `.calendar` - Calendar integration
- `.health` - HealthKit data
- `.location` - Location services
- `.tcm` - TCM calculations
- `.performance` - Performance tracking
- `.preferences` - User preferences
- `.insights` - Energy insights
- `.general` - General logs

**Why:** Debug-only logging (#if DEBUG), consistent formatting with timestamps and categories, easy to filter by category.

---

### 7. **Time-Based Conditionals**

**ALWAYS use `TimeHelpers` for time-based conditionals**

```swift
// ✅ CORRECT - Use TimeHelpers for wake-time adapted logic
if TimeHelpers.shouldShowMorningBriefing() {
    // Shows 0-4 hours after user's wake time
}

if TimeHelpers.shouldShowEveningReflection() {
    // Shows 4-1 hours before user's sleep time
}

let hoursAfterWake = TimeHelpers.hoursAfterWake(at: currentTime)
let hoursBeforeSleep = TimeHelpers.hoursBeforeSleepTime(at: currentTime)

// ❌ WRONG - Don't hardcode absolute times
if hour >= 6 && hour < 10 {  // NO! Breaks for night owls/early birds
    // Morning briefing
}

if hour >= 19 {  // NO! Assumes 7 PM is evening for everyone
    // Evening reflection
}
```

**Available helpers:**
- `shouldShowMorningBriefing(at:)` - Check if morning briefing should show
- `shouldShowEveningReflection(at:)` - Check if evening reflection should show
- `shouldShowStreakRiskWarning(at:todayHasActivity:)` - Check for streak risk
- `hoursAfterWake(at:wakeTime:)` - Calculate hours after wake time
- `hoursBeforeSleepTime(at:sleepTime:)` - Calculate hours before sleep time
- `isInMealWindow(_:at:)` - Check if in meal window (breakfast/lunch/dinner)
- `isInActiveMealWindow(_:at:)` - Check if in prime meal window
- `isInSleepWindow(at:)` - Check if in sleep window (16-22 hours after wake)
- `getGreeting(at:)` - Get time-appropriate greeting
- `getGreetingIcon(at:)` - Get time-appropriate icon

**Why:** Ensures all time-based logic adapts to user's sleep schedule, not hardcoded to specific hours.

---

### 8. **Duration Constants**

**ALWAYS use `AppConstants.Duration` for duration values**

```swift
// ✅ CORRECT - Use named constants
let oneHour = AppConstants.Duration.oneHour  // 3600 seconds
let twoHours = AppConstants.Duration.twoHours  // 7200 seconds
let duration = AppConstants.Duration.hours(1.5)  // 1.5 hours

// Sleep-specific constants
let targetSleep = AppConstants.Duration.hours(8)
// Or use sleep-specific constants
let targetSleep = AppConstants.Sleep.targetHours  // 8 hours
let optimalSleep = AppConstants.Sleep.optimalHours  // 7.5 hours
let minimumSleep = AppConstants.Sleep.minimumHours  // 6 hours

// ❌ WRONG - Don't use magic numbers
let oneHour = 3600  // NO! What does 3600 mean?
let duration = 1.5 * 3600  // NO! Hard to read
let targetSleep = 8 * 3600  // NO! Use AppConstants.Sleep.targetHours
```

**Available constants:**
- `AppConstants.Duration.oneHour` - 1 hour (3600 seconds)
- `AppConstants.Duration.twoHours` - 2 hours (7200 seconds)
- `AppConstants.Duration.oneDay` - 1 day (86400 seconds)
- `AppConstants.Duration.hours(_:)` - Helper for any hour value
- `AppConstants.Duration.minutes(_:)` - Helper for any minute value
- `AppConstants.Sleep.targetHours` - 8 hours (sleep target)
- `AppConstants.Sleep.optimalHours` - 7.5 hours (optimal sleep)
- `AppConstants.Sleep.minimumHours` - 6 hours (minimum sleep)

**Relative time windows:**
- `AppConstants.RelativeTime.morningBriefingStart/End` - Morning briefing window
- `AppConstants.RelativeTime.eveningReflectionBeforeSleep/Latest` - Evening reflection window
- `AppConstants.RelativeTime.lateHourThreshold` - When to suggest "tomorrow" (11 hours after wake)
- `AppConstants.RelativeTime.streakRiskHoursAfterWake` - Streak warning time (16 hours)
- `AppConstants.RelativeTime.breakfastStart/End`, `lunchStart/End`, `dinnerStart/End` - Meal windows

**Why:** Single source of truth for all time constants, self-documenting code, easier to adjust globally.

---

## 🏗️ Architecture Patterns

### File Organization

```
/CircadianOptimizerApp
├── /Models           # Data structures
├── /ViewModels       # Business logic (if needed)
├── /Views            # SwiftUI views
│   ├── /Home
│   ├── /Schedule
│   ├── /Coach
│   ├── /Profile
│   └── /Onboarding
├── /Managers         # Singleton managers
│   ├── FocusBlockManager.swift
│   ├── ScheduleManager.swift
│   ├── HealthKitManager.swift
│   └── ...
├── /Utils            # Utilities & helpers
│   ├── DateFormatterCache.swift  ⭐
│   ├── FormattingHelpers.swift   ⭐
│   ├── EnergyColorSystem.swift   ⭐
│   ├── AppLogger.swift           ⭐
│   ├── AppConstants.swift        ⭐
│   ├── TimeHelpers.swift         ⭐
│   └── TCMEnergyCalculator.swift
├── /Extensions       # Swift extensions
└── /Shared           # Reusable components
```

### Single Responsibility Principle

- Each file should have one clear purpose
- Managers handle business logic
- Views handle presentation
- Utils provide reusable functionality

---

## 🚫 Anti-Patterns to Avoid

### 1. **Code Duplication**

```swift
// ❌ BAD - Duplicate functions across files
// File A:
private func formatDuration(_ d: TimeInterval) -> String { ... }

// File B:
private func formatDuration(_ d: TimeInterval) -> String { ... }

// ✅ GOOD - Single source of truth
FormattingHelpers.formatDuration(duration)
```

### 2. **Inline Date Formatters**

```swift
// ❌ BAD - Creates new formatter (slow!)
let formatter = DateFormatter()
formatter.dateFormat = "h:mm a"
return formatter.string(from: date)

// ✅ GOOD - Reuses cached formatter (fast!)
return DateFormatterCache.hourMinute.string(from: date)
```

### 3. **Magic Numbers**

```swift
// ❌ BAD - What does 3600 mean?
let hours = Int(duration) / 3600

// ✅ GOOD - Use helper or named constant
let durationText = FormattingHelpers.formatDuration(duration)
```

### 4. **Hardcoded Times**

```swift
// ❌ BAD - Assumes 7:00 AM wake time
if hour == 9 { /* peak energy */ }

// ✅ GOOD - Wake-time relative
let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
let hoursAfterWake = hour - wakeHour
if hoursAfterWake == 2 { /* peak energy */ }
```

---

## 📝 Code Review Checklist

Before committing code, verify:

- [ ] No `DateFormatter()` instances created (use `DateFormatterCache`)
- [ ] No duplicate `formatDuration()` functions (use `FormattingHelpers`)
- [ ] No duplicate energy color logic (use `EnergyColorSystem`)
- [ ] No duplicate TCM phase logic (use `SmartRecommendationEngine`)
- [ ] No duplicate suggestion logic (use `ScheduleManager`)
- [ ] All times are wake-time relative (not hardcoded to 7:00 AM)
- [ ] No `print()` statements left in code (use `AppLogger`)
- [ ] No hardcoded durations like `3600` (use `AppConstants.Duration`)
- [ ] Time-based conditionals use `TimeHelpers` (not absolute hours)
- [ ] Files are in appropriate directories

---

## 🎯 Performance Guidelines

### DateFormatter Performance

- **Creating DateFormatter:** ~1000 operations per second
- **Using cached DateFormatter:** ~1,000,000 operations per second

**Always prefer:** `DateFormatterCache` over creating new instances.

### Large File Guidelines

- Keep individual files under 500 lines when possible
- Extract reusable components to `/Shared`
- Break large views into smaller components
- Use MARK comments for organization

---

## 📚 Further Reading

- See `/Utils/DateFormatterCache.swift` for available formatters
- See `/Utils/FormattingHelpers.swift` for formatting utilities
- See `/Utils/EnergyColorSystem.swift` for color guidelines
- See `/Utils/AppLogger.swift` for logging system and categories
- See `/Utils/AppConstants.swift` for duration and time constants
- See `/Utils/TimeHelpers.swift` for time-based helpers
- See `ROADMAP.md` for planned features and architecture improvements

---

## 🔄 Keeping This Updated

This document should be updated when:
- New centralized utilities are added
- Architecture patterns change
- Common anti-patterns are discovered
- Performance optimizations are implemented

**Last Updated:** October 2025
**Version:** 2.0
