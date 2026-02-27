# Sleep Data iCloud Storage Analysis

## Current State

### ✅ What IS Stored in iCloud (CloudKit)

1. **Historical Health Actions** (`HistoricalHealthAction`)
   - **Sleep Actions**: When a manual sleep entry is created, two actions are stored:
     - Bedtime action: `type: .sleep`, `metadata: ["isStart": "true"]`
     - Wake time action: `type: .sleep`, `metadata: ["isStart": "false"]`
   - **Data stored**: Date, hour, minute, type, icon, timestamp, metadata
   - **Location**: `HistoricalHealthDataManager` → `CloudKitService`
   - **Sync**: Automatic on save, downloads on app launch

### ❌ What is NOT Stored in iCloud

1. **Manual Sleep Entries** (`ManualSleepEntry`)
   - **Storage**: Local `UserDefaults` only (`manualSleepEntries.v1`)
   - **Data**: Full sleep entry with duration, bedtime, wakeTime, notes, createdAt
   - **NOT synced to CloudKit**
   - **Lost on reinstall** if UserDefaults are cleared

2. **Persisted HealthKit Sleep Data**
   - **Storage**: Local `UserDefaults` only (`persistedHealthKitSleepData.v1`)
   - **Data**: Cached HealthKit sleep data (duration, quality, wake time, bedtime)
   - **NOT synced to CloudKit**
   - **Can be re-queried** from HealthKit on reinstall

## What Happens on App Reinstall

### Scenario 1: UserDefaults Persist (e.g., app update)
- ✅ Manual sleep entries are preserved (local storage)
- ✅ Persisted HealthKit data is preserved (local storage)
- ✅ Sleep actions are downloaded from CloudKit
- ⚠️ **Issue**: Manual entries may conflict with HealthKit data after sync

### Scenario 2: UserDefaults Cleared (e.g., fresh install)
- ❌ Manual sleep entries are **LOST** (not in CloudKit)
- ❌ Persisted HealthKit data is **LOST** (not in CloudKit)
- ✅ Sleep actions are downloaded from CloudKit (bedtime/wake time timestamps)
- ⚠️ **Issue**: Manual entries cannot be reconstructed from CloudKit actions

## Current Limitations

1. **No Reconstruction Logic**: The app does NOT reconstruct `ManualSleepEntry` objects from CloudKit sleep actions
2. **Partial Data Loss**: On reinstall, you lose:
   - Sleep duration (can be calculated from bedtime/wake time)
   - Notes (not stored in CloudKit)
   - Exact `ManualSleepEntry` structure
3. **No CloudKit Sync for Manual Entries**: `ManualSleepManager` only saves to local `UserDefaults`

## Data Flow

```
Manual Sleep Entry Created
  ↓
1. Save to UserDefaults (ManualSleepManager)
  ↓
2. Store 2 HistoricalHealthActions:
   - Bedtime action (isStart: true)
   - Wake time action (isStart: false)
  ↓
3. HistoricalHealthActions → CloudKit (synced)
  ↓
4. ManualSleepEntry → UserDefaults only (NOT synced)
```

## Recommendations

### Option 1: Add CloudKit Sync for Manual Sleep Entries
- Store `ManualSleepEntry` objects in CloudKit
- Reconstruct on app launch from CloudKit
- **Pros**: Full data preservation
- **Cons**: Requires CloudKit schema changes

### Option 2: Reconstruct Manual Entries from CloudKit Actions
- On app launch, find sleep actions with `isStart: true/false`
- Pair them to create `ManualSleepEntry` objects
- **Pros**: Uses existing CloudKit data
- **Cons**: Loses notes, may have pairing issues

### Option 3: Store Sleep Duration in Action Metadata
- Add duration to sleep action metadata
- **Pros**: Simple, preserves duration
- **Cons**: Still loses notes

## Current Code Locations

- **Manual Sleep Storage**: `ManualSleepManager.swift` (UserDefaults only)
- **Sleep Actions to CloudKit**: `ManualSleepManager.addSleepEntry()` → `HistoricalHealthDataManager.storeSleepAction()`
- **CloudKit Sync**: `HistoricalHealthDataManager.syncWithCloudKit()`
- **CloudKit Service**: `CloudKitService.saveHistoricalHealthAction()`

