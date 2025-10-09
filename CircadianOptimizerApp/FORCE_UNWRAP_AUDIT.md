# Force Unwrap Audit Report - Accurate Analysis
Generated: Wed Oct  8 22:40:50 CEST 2025

## Summary

**Total Force Unwraps Found:** 51
**Files Affected:** 14

---

## Critical Path Files (Top 10)

### FocusBlockManager.swift - 13 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/FocusBlockManager.swift`

**Force unwrap locations:**
```swift
90:                if activityEnergyProfiles[focusType]![hour] == nil {
91:                    activityEnergyProfiles[focusType]![hour] = EnergyProfile(hour: hour)
94:                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 5)
99:                if activityEnergyProfiles[focusType]![hour] == nil {
100:                    activityEnergyProfiles[focusType]![hour] = EnergyProfile(hour: hour)
103:                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 2)
1011:            Date().timeIntervalSince(lastMetricsCalculation!) > 300
1184:            let afterGeneralProfile = energyProfiles[hour]!
1190:            let afterActivityProfile = activityEnergyProfiles[block.type]![hour]!
1311:        if activityEnergyProfiles[activityType]![hour] == nil {
1312:            activityEnergyProfiles[activityType]![hour] = EnergyProfile(hour: hour)
1315:        activityEnergyProfiles[activityType]![hour]?.addFeedback(dataPoint)
1580:            weekdayEnergyMap[weekday]!.append(energyLevel)
```

### HealthKitManager.swift - 9 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HealthKitManager.swift`

**Force unwrap locations:**
```swift
91:        let sleepAnalysis = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
92:        let heartRateVariability = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN)!
93:        let restingHeartRate = HKObjectType.quantityType(forIdentifier: .restingHeartRate)!
94:        let activeEnergyBurned = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
137:        let yesterdayStart = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -1, to: now)!)
243:        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!
298:        let twoHoursAfterWake = calendar.date(byAdding: .hour, value: 2, to: effectiveWakeTime)!
341:        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!
364:        let startDate = Calendar.current.date(byAdding: .day, value: -1, to: now)!
```

### EnergyProfileManager.swift - 9 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/EnergyProfileManager.swift`

**Force unwrap locations:**
```swift
78:        if activityEnergyProfiles[activityType]![hour] == nil {
79:            activityEnergyProfiles[activityType]![hour] = FocusBlockManager.EnergyProfile(hour: hour)
82:        activityEnergyProfiles[activityType]![hour]?.addFeedback(dataPoint)
108:                if activityEnergyProfiles[focusType]![hour] == nil {
109:                    activityEnergyProfiles[focusType]![hour] = FocusBlockManager.EnergyProfile(hour: hour)
111:                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 5)
116:                if activityEnergyProfiles[focusType]![hour] == nil {
117:                    activityEnergyProfiles[focusType]![hour] = FocusBlockManager.EnergyProfile(hour: hour)
119:                activityEnergyProfiles[focusType]![hour]?.addFeedback(score: 2)
```

### CalendarManager.swift - 5 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/CalendarManager.swift`

**Force unwrap locations:**
```swift
59:        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
189:            let eventStart = event.startDate!
190:            let eventEnd = event.endDate!
212:            let eventStart = event.startDate!
213:            let eventEnd = event.endDate!
```

### SmartFocusBlockCreator.swift - 4 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Shared/SmartFocusBlockCreator.swift`

**Force unwrap locations:**
```swift
315:            let hour = Calendar.current.component(.hour, from: timeBeforeConflict!)
322:                startTime: timeBeforeConflict!,
332:            let hour = Calendar.current.component(.hour, from: timeAfterConflict!)
339:                startTime: timeAfterConflict!,
```

### EnergyPerformanceChart.swift - 2 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Views/Coach/Components/EnergyPerformanceChart.swift`

**Force unwrap locations:**
```swift
737:            let startHour = highEnergyHours.first!.hour
738:            let endHour = highEnergyHours.last!.hour
```

### PermissionManager.swift - 2 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/PermissionManager.swift`

**Force unwrap locations:**
```swift
168:            self?.healthKitStatus = self?.healthStore.authorizationStatus(for: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!) ?? .notDetermined
243:        let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
```

### ScheduleView.swift - 1 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Views/Schedule/ScheduleView.swift`

**Force unwrap locations:**
```swift
645:                return severityOrder.firstIndex(of: a.severity)! < severityOrder.firstIndex(of: b.severity)!
```

### AchievementStatsCard.swift - 1 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Views/Profile/Components/AchievementStatsCard.swift`

**Force unwrap locations:**
```swift
366:        let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!
```

### TCMClockComponents.swift - 1 force unwraps
**Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Shared/TCMClockComponents.swift`

**Force unwrap locations:**
```swift
152:            if currentGroup.isEmpty || hour == currentGroup.last! + 1 {
```

---

## Severity Classification

### 🔴 CRITICAL - Crash Risk (User-Facing Features)

- **FocusBlockManager.swift**: 13 force unwraps
- **HealthKitManager.swift**: 9 force unwraps
- **GoalManager.swift**: 1 force unwraps

### 🟡 HIGH - Important Features

- **SmartFocusBlockCreator.swift**: 4 force unwraps
- **ScheduleView.swift**: 1 force unwraps
- **EnergyInsightsView.swift**: 1 force unwraps

### 🟢 MEDIUM - UI Components

- **EnergyPerformanceChart.swift**: 2 force unwraps
- **ScheduleView.swift**: 1 force unwraps
- **AchievementStatsCard.swift**: 1 force unwraps
- **EnergyInsightsView.swift**: 1 force unwraps

