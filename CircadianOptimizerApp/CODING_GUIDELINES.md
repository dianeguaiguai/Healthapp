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
- [ ] No `print()` statements left in production code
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
- See `ROADMAP.md` for planned features and architecture improvements

---

## 🔄 Keeping This Updated

This document should be updated when:
- New centralized utilities are added
- Architecture patterns change
- Common anti-patterns are discovered
- Performance optimizations are implemented

**Last Updated:** October 2025
**Version:** 1.0
