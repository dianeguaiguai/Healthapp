# iCloud Health Data Storage - Complete Guide

## Purpose

This document provides a comprehensive guide to how health actions are stored in iCloud (CloudKit) and how data can be reconstructed when the app is reinstalled. This is critical for maintaining energy curve calculations and health metrics across app reinstalls.

---

## Executive Summary

### What IS Stored in iCloud (CloudKit)

✅ **All manually logged health actions**:
- Water, Coffee, Meals, Exercise, Light, Recovery, Focus
- Manual sleep entries (as bedtime/wake time actions)

### What is NOT Stored in iCloud

❌ **HealthKit data**:
- HealthKit sleep samples (stored locally only)
- HealthKit workout data (processed but intensity durations not in CloudKit)
- Other HealthKit metrics (HRV, heart rate, steps, etc.)

❌ **Missing data in CloudKit**:
- Exercise moderate/vigorous durations (only total duration stored)
- Recovery duration (only start time stored)
- Exercise end times (can be calculated from start + duration)

---

## Part 1: Health Actions Stored in iCloud

### Complete Action Type List

| Action Type | Source Manager | When Stored | Data Stored in CloudKit |
|------------|---------------|-------------|------------------------|
| **Water** 💧 | `HydrationManager` | When user logs water intake | Date, hour, minute, timestamp, amount (metadata) |
| **Coffee** ☕ | `CoffeeManager` | When user logs coffee | Date, hour, minute, timestamp |
| **Meals** 🍽️ | `MealTrackingManager` | When user logs a meal | Date, hour, minute, timestamp, quality (metadata), emoji |
| **Exercise** 💪 | `ExerciseTrackingManager` | When exercise session is logged | Date, hour, minute, timestamp, **total duration only** (metadata) |
| **Sleep** 😴 | `ManualSleepManager` | When user creates **manual** sleep entry | **2 actions**: bedtime (`isStart: true`) + wake time (`isStart: false`) |
| **Light** ☀️ | `LightExposureStorageManager` | When light exposure is recorded | Date, hour, minute, timestamp, duration (metadata) |
| **Recovery** ☘️ | `RecoveryTrackingService` | When user starts recovery session | Date, hour, minute, timestamp (**NO duration**) |
| **Focus** 🎯 | `FocusBlockManager` | When user creates focus block | Date, hour, minute, timestamp, duration (metadata) |

### What is NOT Stored as Health Actions

1. **HealthKit Sleep Data**
   - HealthKit sleep samples are **NOT** stored as health actions
   - Only stored locally in `UserDefaults` as `persistedHealthKitSleepData`
   - Can be re-queried from HealthKit on reinstall

2. **HealthKit Exercise Data**
   - HealthKit workout data is processed and stored locally in `ExerciseSession`
   - Only **total duration** is stored in CloudKit as health action
   - **Moderate and vigorous durations are NOT stored in CloudKit** (see Part 3)

3. **Other HealthKit Data**
   - Heart rate, HRV, steps, etc. are **NOT** stored as health actions
   - These are queried directly from HealthKit when needed

---

## Part 2: Data Structure for Each Action Type

### Health Action Structure

All health actions use this base structure:
```swift
struct HistoricalHealthAction {
    let date: Date           // Day start (midnight)
    let hour: Int            // 0-23
    let minute: Int          // 0-59
    let type: HealthActionType // water, coffee, meals, exercise, sleep, light, recovery, focus
    let icon: String         // Emoji icon
    let timestamp: Date      // Exact start time
    let metadata: [String: String]? // Additional data (duration, amount, quality, etc.)
}
```

### Detailed Breakdown by Action Type

#### 1. Exercise (from HealthKit) 💪

**Storage Method**: `storeExerciseAction(date: session.startDate, duration: session.durationMinutes)`

**Data Stored in CloudKit**:
- ✅ **Start time**: Stored as `timestamp` (exact workout start)
- ✅ **Total Duration**: Stored in `metadata["duration"]` (in minutes)
- ❌ **End time**: **NOT stored** (can be calculated: start + duration)
- ❌ **Moderate Duration**: **NOT stored in CloudKit** (only stored locally in `ExerciseSession`)
- ❌ **Vigorous Duration**: **NOT stored in CloudKit** (only stored locally in `ExerciseSession`)

**Source**: 
- HealthKit workouts are processed by `HealthKitManager.processWorkoutsForIntensityTracking()`
- Heart rate samples are analyzed to calculate moderate/vigorous durations
- Stored in `ExerciseTrackingManager.addExerciseSession()` (local only)
- Creates health action with start time and total duration only

**Example**:
```swift
// ExerciseTrackingManager.swift:73
HistoricalHealthDataManager.shared.storeExerciseAction(
    date: session.startDate,  // Start time
    duration: session.durationMinutes  // Total duration only (NOT moderate/vigorous)
)
// session.moderateDuration and session.vigorousDuration are NOT passed to CloudKit
```

**Important Note**: 
- Moderate and vigorous durations are **calculated from heart rate zones** and stored locally in `ExerciseSession`
- These intensity durations are **NOT synced to CloudKit** - only total duration is stored
- On app reinstall, intensity duration data is **lost** unless HealthKit data is re-queried and re-processed

---

#### 2. Light ☀️

**Storage Method**: `storeLightAction(date: lightTime, duration: record.exposure.morningLightMinutes)`

**Data Stored in CloudKit**:
- ✅ **Start time**: Stored as `timestamp` (set to 8:00 AM of the record date - fixed time)
- ✅ **Duration**: Stored in `metadata["duration"]` (in minutes)
- ❌ **End time**: **NOT stored** (can be calculated: start + duration)

**Source**:
- `LightExposureStorageManager.storeRecord()`
- Light time is set to 8:00 AM (fixed time, not actual start time)

**Example**:
```swift
// LightExposureStorageManager.swift:90
let lightTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: record.date) ?? record.date
HistoricalHealthDataManager.shared.storeLightAction(
    date: lightTime,  // Start time (8:00 AM fixed)
    duration: record.exposure.morningLightMinutes  // Duration in metadata
)
```

---

#### 3. Recovery ☘️

**Storage Method**: `storeRecoveryAction(date: Date())`

**Data Stored in CloudKit**:
- ✅ **Start time**: Stored as `timestamp` (when recovery session starts)
- ❌ **Duration**: **NOT stored**
- ❌ **End time**: **NOT stored**

**Source**:
- `RecoveryTrackingService.recordUserResponse()` - only when user starts recovery
- Recovery completion is tracked separately in `RecoverySession` model (local only, not in CloudKit)

**Example**:
```swift
// RecoveryTrackingService.swift:52
HistoricalHealthDataManager.shared.storeRecoveryAction(
    date: Date()  // Start time only
    // NO duration, NO end time
)
```

**Note**: Recovery duration is stored in `RecoverySession.actualDuration` locally, but this is **NOT** synced to CloudKit as a health action.

---

#### 4. Focus 🎯

**Storage Method**: `storeFocusAction(date: newBlock.startTime, duration: durationMinutes)`

**Data Stored in CloudKit**:
- ✅ **Start time**: Stored as `timestamp` (focus block start time)
- ✅ **Duration**: Stored in `metadata["duration"]` (in minutes)
- ❌ **End time**: **NOT stored** (can be calculated: start + duration)

**Source**:
- `FocusBlockManager.addFocusBlock()`
- Duration is calculated from `newBlock.duration`

**Example**:
```swift
// FocusBlockManager.swift:271
let durationMinutes = Int(newBlock.duration / 60)
HistoricalHealthDataManager.shared.storeFocusAction(
    date: newBlock.startTime,  // Start time
    duration: durationMinutes  // Duration in metadata
)
```

---

#### 5. Sleep 😴 (Special Case)

**Storage Method**: `storeSleepAction(date: bedtime/wakeTime, isStart: true/false)`

**Data Stored in CloudKit**:
- ✅ **Start time**: Stored as bedtime action (`isStart: true`)
- ✅ **End time**: Stored as wake time action (`isStart: false`)
- ✅ **Duration**: Can be calculated from start and end times

**Source**:
- `ManualSleepManager.addSleepEntry()`
- Creates **2 separate actions**: bedtime and wake time

**Example**:
```swift
// ManualSleepManager.swift:130-131
HistoricalHealthDataManager.shared.storeSleepAction(date: bedtime, isStart: true)
HistoricalHealthDataManager.shared.storeSleepAction(date: wakeTime, isStart: false)
```

**Note**: Only **manual sleep entries** create health actions. HealthKit sleep data is stored locally only.

---

### Comparison Table

| Action Type | Start Time | End Time | Duration | Moderate/Vigorous | Can Calculate End? |
|------------|-----------|----------|----------|-------------------|-------------------|
| **Exercise** 💪 | ✅ (timestamp) | ❌ | ✅ (total only) | ❌ (local only, not CloudKit) | ✅ Yes (start + duration) |
| **Light** ☀️ | ✅ (8:00 AM fixed) | ❌ | ✅ (metadata) | N/A | ✅ Yes (start + duration) |
| **Recovery** ☘️ | ✅ (timestamp) | ❌ | ❌ | N/A | ❌ No (no duration) |
| **Focus** 🎯 | ✅ (timestamp) | ❌ | ✅ (metadata) | N/A | ✅ Yes (start + duration) |
| **Sleep** 😴 | ✅ (bedtime action) | ✅ (wake action) | ✅ (calculated) | N/A | ✅ Yes (explicit end) |

---

## Part 3: Exercise Intensity Durations - Critical Gap

### Current State

#### ✅ What IS Stored Locally

**ExerciseSession Model** (`ExerciseIntensityModels.swift`):
```swift
struct ExerciseSession {
    let moderateDuration: TimeInterval  // ✅ Stored locally
    let vigorousDuration: TimeInterval  // ✅ Stored locally
    let duration: TimeInterval          // ✅ Total duration stored locally
    // ... other fields
}
```

**HealthKit Processing** (`HealthKitManager.swift:3387-3427`):
- HealthKit workouts are processed
- Heart rate samples are analyzed
- Moderate and vigorous durations are **calculated** from heart rate zones
- These durations are **stored in ExerciseSession** locally

#### ❌ What is NOT Stored in CloudKit

**Exercise Action Storage** (`ExerciseTrackingManager.swift:73`):
```swift
// Store in historical database (only at start hour to match chart logic)
HistoricalHealthDataManager.shared.storeExerciseAction(
    date: session.startDate, 
    duration: session.durationMinutes  // ❌ Only total duration, NOT moderate/vigorous
)
```

**storeExerciseAction Method** (`HistoricalHealthDataManager.swift:273-294`):
```swift
func storeExerciseAction(date: Date, duration: Int? = nil) {
    // ...
    var metadata: [String: String]? = nil
    if let duration = duration {
        metadata = ["duration": "\(duration)"]  // ❌ Only total duration in metadata
    }
    // ❌ NO moderateDuration or vigorousDuration in metadata
}
```

### Data Flow

```
HealthKit Workout
  ↓
Process Workout (HealthKitManager)
  ↓
Calculate Intensity Durations from Heart Rate
  ↓
Create ExerciseSession with:
  - moderateDuration ✅ (local)
  - vigorousDuration ✅ (local)
  - duration ✅ (local)
  ↓
Store in ExerciseTrackingManager ✅ (local UserDefaults)
  ↓
Store Exercise Action in CloudKit ❌ (only total duration)
  - metadata["duration"] = total duration only
  - NO moderateDuration
  - NO vigorousDuration
```

### Impact on Reinstall

1. **Local Data Lost**: 
   - `ExerciseSession` objects are stored in UserDefaults
   - If UserDefaults are cleared, moderate/vigorous durations are **lost**

2. **CloudKit Data Available**:
   - Only total duration is available from CloudKit
   - **Cannot reconstruct** moderate/vigorous durations from CloudKit

3. **HealthKit Re-query**:
   - Can re-query HealthKit workouts
   - Can re-calculate moderate/vigorous durations from heart rate samples
   - But this requires:
     - HealthKit permission
     - Heart rate data availability
     - Re-processing all workouts

### Summary Table

| Data | Local Storage | CloudKit Storage |
|------|--------------|------------------|
| **Total Duration** | ✅ ExerciseSession | ✅ metadata["duration"] |
| **Moderate Duration** | ✅ ExerciseSession | ❌ **NOT stored** |
| **Vigorous Duration** | ✅ ExerciseSession | ❌ **NOT stored** |
| **Heart Rate** | ✅ ExerciseSession | ❌ **NOT stored** |
| **Activity Type** | ✅ ExerciseSession | ❌ **NOT stored** |

**Conclusion**: Moderate and vigorous durations are calculated and stored locally, but **only the total duration** is synced to CloudKit. On reinstall, intensity duration data is lost unless HealthKit data is re-queried and re-processed.

---

## Part 4: Data Retention and Storage Lifecycle

### Local Storage (UserDefaults)

- **Health Actions**: 
  - **Retention**: Since onboarding date (or 90 days if no onboarding date)
  - **Cleanup**: Automatic cleanup of data before onboarding date
  - **Location**: `historicalHealthActions.v1` key in UserDefaults

- **Exercise Sessions**:
  - **Retention**: 90 days
  - **Location**: `exerciseSessions.v1` key in UserDefaults
  - **Contains**: Full exercise data including moderate/vigorous durations

- **Manual Sleep Entries**:
  - **Retention**: 90 days
  - **Location**: `manualSleepEntries.v1` key in UserDefaults
  - **Note**: Can be reconstructed from CloudKit sleep actions

### CloudKit Storage (iCloud)

- **Retention**: **UNLIMITED** (no automatic deletion)
- **All health actions are kept permanently** in CloudKit
- **No cleanup** is performed on CloudKit data
- **Sync behavior**:
  - First sync: Uploads all existing local data to CloudKit
  - Subsequent syncs: Downloads from CloudKit and merges with local data
  - CloudKit data takes precedence during merge

### Retention Summary

| Storage Location | Retention Period | Cleanup Behavior |
|-----------------|------------------|------------------|
| **Local (UserDefaults)** | Since onboarding (or 90 days) | Automatic cleanup before onboarding date |
| **CloudKit (iCloud)** | **Unlimited** | No cleanup - all data kept permanently |

---

## Part 5: When Storage Starts

### Initial Sync Trigger

1. **App Initialization**
   - `HistoricalHealthDataManager` initializes on app launch
   - CloudKit sync starts **2 seconds after app launch** (delayed to avoid TCC privacy violations)
   - Location: `HistoricalHealthDataManager.init()`

2. **First Sync (One-Time Migration)**
   - Checks `historicalHealthActionsCloudKitSynced.v1` flag
   - If `false`: Uploads all existing local health actions to CloudKit
   - Sets flag to `true` after first upload
   - Location: `HistoricalHealthDataManager.uploadLocalDataToCloudKit()`

3. **Ongoing Sync**
   - Every time a health action is stored: Immediately syncs to CloudKit in background
   - On app launch: Downloads all CloudKit data and merges with local data
   - Location: `HistoricalHealthDataManager.storeAction()` → `CloudKitService.saveHistoricalHealthAction()`

### Timeline

```
App Launch
  ↓
HistoricalHealthDataManager.init()
  ↓
Wait 2 seconds (avoid TCC violations)
  ↓
Check CloudKit account status
  ↓
First time? → Upload all local data to CloudKit
  ↓
Download all CloudKit data
  ↓
Merge with local data (CloudKit takes precedence)
  ↓
Every action save → Sync to CloudKit immediately
```

---

## Part 6: Data Reconstruction on Reinstall

### What Can Be Reconstructed

#### ✅ Fully Reconstructable

1. **Manual Sleep Entries**
   - **Source**: CloudKit sleep actions (bedtime + wake time)
   - **Method**: Pair bedtime (`isStart: true`) and wake time (`isStart: false`) actions
   - **Implementation**: `ManualSleepManager.reconstructEntriesFromCloudKit()`
   - **Data Preserved**: Bedtime, wake time, duration
   - **Data Lost**: Notes

2. **All Other Manual Actions**
   - Water, Coffee, Meals, Light, Focus actions
   - **Source**: CloudKit health actions
   - **Data Preserved**: Start time, duration (where available), metadata

#### ⚠️ Partially Reconstructable

1. **Exercise Sessions**
   - **Source**: CloudKit exercise actions
   - **Data Preserved**: Start time, total duration
   - **Data Lost**: Moderate duration, vigorous duration, heart rate, activity type
   - **Recovery**: Can re-query HealthKit and re-calculate intensity durations

2. **Recovery Sessions**
   - **Source**: CloudKit recovery actions
   - **Data Preserved**: Start time only
   - **Data Lost**: Duration, completion status
   - **Recovery**: Cannot be fully reconstructed (duration not stored)

#### ❌ Not Reconstructable from CloudKit

1. **HealthKit Sleep Data**
   - Must be re-queried from HealthKit
   - Stored locally only, not in CloudKit

2. **Exercise Intensity Durations**
   - Must re-query HealthKit workouts
   - Must re-process heart rate samples
   - Requires HealthKit permissions and heart rate data

### Data Source Priority on Reinstall

When reconstructing historical data:
1. **Fresh HealthKit samples** (highest priority) - re-queried from HealthKit
2. **Manual entries** (user overrides) - reconstructed from CloudKit
3. **Persisted HealthKit data** (cached) - from local UserDefaults (if available)
4. **CloudKit health actions** (for manual entries only)

---

## Part 7: Key Findings and Limitations

### 1. Only Sleep Has Explicit End Time
- Sleep is the **only** action type that stores both start and end times explicitly
- All other actions store only start time (and duration where available)

### 2. Recovery Has No Duration
- Recovery actions store **only** the start time
- Duration is tracked locally in `RecoverySession` but **NOT** synced to CloudKit
- This means recovery actions cannot be fully reconstructed on reinstall

### 3. Exercise Intensity Data Not in CloudKit
- HealthKit workouts are processed and stored as exercise actions
- They have start time and **total duration**, but **NO explicit end time**
- **Critical**: Moderate and vigorous durations are **calculated from heart rate zones** but **NOT stored in CloudKit**
  - Stored locally in `ExerciseSession` (UserDefaults)
  - Lost on reinstall unless HealthKit data is re-queried
  - Only total duration is synced to CloudKit

### 4. Light Uses Fixed Time
- Light actions use a **fixed start time** of 8:00 AM
- This is not the actual light exposure start time, just a placeholder
- Duration represents total morning light minutes

### 5. HealthKit Data Not Synced
- HealthKit sleep data: Stored locally only, NOT in CloudKit
- HealthKit exercise data: Processed locally, only total duration in CloudKit
- Other HealthKit metrics: Queried directly, not stored as actions

---

## Part 8: Recommendations for Full Data Preservation

### Priority 1: Exercise Intensity Durations (Critical)

**Problem**: Moderate and vigorous durations are lost on reinstall

**Solution**: Add moderate/vigorous to metadata

Modify `storeExerciseAction` to accept and store intensity durations:

```swift
func storeExerciseAction(
    date: Date, 
    duration: Int? = nil,
    moderateDuration: Int? = nil,    // ✅ NEW
    vigorousDuration: Int? = nil      // ✅ NEW
) {
    var metadata: [String: String]? = [:]
    if let duration = duration {
        metadata?["duration"] = "\(duration)"
    }
    if let moderate = moderateDuration {
        metadata?["moderateDuration"] = "\(moderate)"  // ✅ NEW
    }
    if let vigorous = vigorousDuration {
        metadata?["vigorousDuration"] = "\(vigorous)"  // ✅ NEW
    }
    // ...
}
```

Then update `ExerciseTrackingManager.addExerciseSession()`:
```swift
HistoricalHealthDataManager.shared.storeExerciseAction(
    date: session.startDate,
    duration: session.durationMinutes,
    moderateDuration: session.moderateDurationMinutes,    // ✅ NEW
    vigorousDuration: session.vigorousDurationMinutes     // ✅ NEW
)
```

### Priority 2: Recovery Duration

**Problem**: Recovery actions cannot be fully reconstructed

**Solution**: Store duration in metadata when recovery session completes

```swift
// When recovery completes
HistoricalHealthDataManager.shared.storeRecoveryAction(
    date: startTime,
    duration: actualDuration  // ✅ NEW
)
```

### Priority 3: Explicit End Times (Optional)

**Problem**: End times must be calculated from start + duration

**Solution**: Store explicit end time for consistency

```swift
// Add endTime to metadata
metadata?["endTime"] = ISO8601DateFormatter().string(from: endTime)
```

### Priority 4: Store ExerciseSession in CloudKit (Alternative)

Create a separate CloudKit record type for `ExerciseSession` to preserve all data:
- Full exercise session data
- Moderate/vigorous durations
- Heart rate data
- Activity type
- etc.

---

## Part 9: Code Locations Reference

### Key Files

- **Health Action Storage**: `HistoricalHealthDataManager.swift`
  - `storeExerciseAction()`: Line 273-294
  - `storeSleepAction()`: Line 297-313
  - `storeLightAction()`: Line 316-337
  - `storeRecoveryAction()`: Line 340-355
  - `storeFocusAction()`: Line 358-378

- **Exercise Processing**: `HealthKitManager.swift`
  - `processWorkoutsForIntensityTracking()`: Line 3343-3437
  - Intensity calculation: Line 3514-3577

- **Exercise Storage**: `ExerciseTrackingManager.swift`
  - `addExerciseSession()`: Line 27-76

- **Exercise Model**: `ExerciseIntensityModels.swift`
  - `ExerciseSession` struct: Line 31-84

- **Sleep Reconstruction**: `ManualSleepManager.swift`
  - `reconstructEntriesFromCloudKit()`: Line 163-269

- **CloudKit Service**: `CloudKitService.swift`
  - `saveHistoricalHealthAction()`: Line 571-591
  - `fetchAllHistoricalHealthActions()`: Line 635-644

---

## Summary

### What's in iCloud?

✅ **All manually logged health actions**:
- Water, Coffee, Meals, Exercise (total duration only), Light, Recovery (start only), Focus
- Manual sleep entries (as bedtime/wake time actions)

❌ **NOT in iCloud**:
- HealthKit sleep data
- HealthKit exercise intensity durations (moderate/vigorous)
- Recovery duration
- Exercise end times (can be calculated)
- Other HealthKit metrics (HRV, heart rate, steps, etc.)

### Retention

- **Local**: Since onboarding date (or 90 days)
- **CloudKit**: **Unlimited** (all data kept permanently)

### When Storage Starts

- **First sync**: On first app launch (after 2 second delay)
- **Ongoing sync**: Every action save + on every app launch
- **Account creation**: Not relevant - sync starts on first app launch with CloudKit account

### Critical Gaps

1. **Exercise intensity durations** not stored in CloudKit
2. **Recovery duration** not stored in CloudKit
3. **HealthKit data** not synced to CloudKit (must be re-queried)

### Recommendations

1. **High Priority**: Add moderate/vigorous durations to exercise action metadata
2. **Medium Priority**: Add recovery duration to recovery action metadata
3. **Low Priority**: Add explicit end times for all actions

---

*This document consolidates information from:*
- `HEALTH_ACTIONS_DATA_STRUCTURE.md`
- `HEALTH_ACTIONS_ICLOUD_ASSESSMENT.md`
- `EXERCISE_INTENSITY_STORAGE_VALIDATION.md`

