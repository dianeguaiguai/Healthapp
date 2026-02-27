# iCloud Health Data Storage - Fix Plan

## Overview

This plan addresses critical gaps in iCloud data storage to ensure complete data reconstruction for energy curves and metrics on app reinstall.

---

## Priority 1: HealthKit Sleep Data (CRITICAL) 🔴

### Problem
- HealthKit sleep data is **NOT stored in CloudKit** as health actions
- Only stored locally in `UserDefaults` as `persistedHealthKitSleepData`
- On reinstall, HealthKit sleep data is **lost** unless HealthKit is re-queried
- Manual sleep entries are stored in CloudKit, but HealthKit sleep (which is more accurate) is not

### Impact
- **Critical**: Users lose all HealthKit sleep data on reinstall
- **High**: Energy calculations depend on sleep data
- **High**: Weekly sleep charts lose HealthKit data
- **Medium**: Users must re-query HealthKit (requires permissions, may fail)

### Solution

#### Step 1: Store HealthKit Sleep as Health Actions

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HealthKitManager.swift`

**Change**: After persisting HealthKit sleep data, also store as health actions

```swift
/// Persist HealthKit sleep data (hours and quality only)
private func persistHealthKitSleepData(date: Date, durationHours: Double, quality: String, wakeTime: Date? = nil, bedtime: Date? = nil) {
    let dateKey = formatDateKey(date)
    let persistedData = PersistedHealthKitSleepData(
        date: date,
        durationHours: durationHours,
        quality: quality,
        wakeTime: wakeTime,
        bedtime: bedtime,
        timestamp: Date()
    )
    
    persistedHealthKitSleepData[dateKey] = persistedData
    
    // Cleanup old data (keep only last 90 days)
    cleanupOldPersistedSleepData()
    
    // Save to UserDefaults
    savePersistedHealthKitSleepData()
    
    // ✅ NEW: Store HealthKit sleep as health actions in CloudKit
    // This ensures HealthKit sleep data is preserved on reinstall
    if let bedtime = bedtime, let wakeTime = wakeTime {
        // Store as sleep actions (same format as manual entries)
        // Use metadata to distinguish from manual entries
        HistoricalHealthDataManager.shared.storeSleepAction(date: bedtime, isStart: true, source: .healthKit)  // ✅ NEW: source parameter
        HistoricalHealthDataManager.shared.storeSleepAction(date: wakeTime, isStart: false, source: .healthKit)  // ✅ NEW: source parameter
        
        AppLogger.info("[SLEEP_PERSISTENCE] ✅ Stored HealthKit sleep to CloudKit: \(dateKey) - \(String(format: "%.1f", durationHours))h", category: .health)
    }
    
    let wakeTimeStr = wakeTime != nil ? DateFormatterCache.shortTime.string(from: wakeTime!) : "nil"
    let bedtimeStr = bedtime != nil ? DateFormatterCache.shortTime.string(from: bedtime!) : "nil"
    AppLogger.debug("[SLEEP_PERSISTENCE] 💾 Persisted HealthKit sleep: \(dateKey) - \(String(format: "%.1f", durationHours))h, \(quality), wakeTime: \(wakeTimeStr), bedtime: \(bedtimeStr)", category: .health)
}
```

#### Step 2: Update `storeSleepAction` to Accept Source

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift`

**Change**: Add optional source parameter to distinguish HealthKit vs Manual

```swift
// ✅ NEW: Enum to distinguish sleep action sources (add at top of file)
enum SleepActionSource: String {
    case manual = "manual"
    case healthKit = "healthKit"
}

/// Store a sleep action
func storeSleepAction(date: Date, isStart: Bool, source: SleepActionSource = .manual) {  // ✅ NEW: source parameter (defaults to .manual for backward compatibility)
    let calendar = Calendar.current
    let hour = calendar.component(.hour, from: date)
    let minute = calendar.component(.minute, from: date)
    let dayStart = calendar.startOfDay(for: date)
    
    var metadata: [String: String] = ["isStart": isStart ? "true" : "false"]
    metadata["source"] = source.rawValue  // ✅ NEW: Store source in metadata
    
    let action = HistoricalHealthAction(
        date: dayStart,
        hour: hour,
        minute: minute,
        type: .sleep,
        icon: "😴",
        timestamp: date,
        metadata: metadata
    )
    storeAction(action)
}
```

**Note**: The `source` parameter defaults to `.manual` for backward compatibility - existing code will continue to work without changes.

#### Step 3: Update ManualSleepManager (Backward Compatible)

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/ManualSleepManager.swift`

**Change**: Explicitly specify source when storing manual entries (optional, defaults to manual)

```swift
// Store in historical database (store both bedtime and wake time)
HistoricalHealthDataManager.shared.storeSleepAction(date: bedtime, isStart: true, source: .manual)  // ✅ Explicit source
HistoricalHealthDataManager.shared.storeSleepAction(date: wakeTime, isStart: false, source: .manual)  // ✅ Explicit source
```

#### Step 4: Update Reconstruction Logic

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/ManualSleepManager.swift`

**Change**: Update `reconstructEntriesFromCloudKit()` to handle both manual and HealthKit sleep actions

```swift
/// Reconstruct manual sleep entries from CloudKit sleep actions
/// This restores manual entries that were lost on app reinstall
/// Note: HealthKit sleep actions are also stored but should not be reconstructed as manual entries
func reconstructEntriesFromCloudKit() {
    // ... existing code ...
    
    for bedtimeAction in bedtimeActions {
        // ✅ NEW: Skip HealthKit sleep actions (they should be re-queried from HealthKit)
        if bedtimeAction.metadata?["source"] == "healthKit" {
            AppLogger.debug("[MANUAL_SLEEP] ⏭️ Skipping HealthKit sleep action (should be re-queried from HealthKit)", category: .health)
            continue
        }
        
        // Only reconstruct manual sleep entries
        // ... rest of existing reconstruction logic ...
    }
}
```

#### Step 5: Reconstruct HealthKit Sleep from CloudKit (Optional)

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HealthKitManager.swift`

**Change**: Add method to reconstruct persisted HealthKit sleep data from CloudKit actions

```swift
/// Reconstruct persisted HealthKit sleep data from CloudKit actions
/// This restores HealthKit sleep data that was lost on app reinstall
func reconstructHealthKitSleepFromCloudKit() {
    AppLogger.info("[SLEEP_PERSISTENCE] 🔄 Reconstructing HealthKit sleep data from CloudKit actions...", category: .health)
    
    let historicalManager = HistoricalHealthDataManager.shared
    let calendar = Calendar.current
    
    // Get all sleep actions from the last 90 days
    var sleepActions: [HistoricalHealthAction] = []
    for dayOffset in 0..<90 {
        guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
        let dayStart = calendar.startOfDay(for: date)
        
        let actions = historicalManager.getActions(for: dayStart)
        let sleepActionsForDate = actions.filter { 
            $0.type == .sleep && $0.metadata?["source"] == "healthKit"
        }
        sleepActions.append(contentsOf: sleepActionsForDate)
    }
    
    // Pair bedtime and wake time actions
    let bedtimeActions = sleepActions.filter { 
        $0.metadata?["isStart"] == "true" && $0.metadata?["source"] == "healthKit"
    }
    let wakeTimeActions = sleepActions.filter { 
        $0.metadata?["isStart"] == "false" && $0.metadata?["source"] == "healthKit"
    }
    
    var reconstructedCount = 0
    for bedtimeAction in bedtimeActions {
        // Find matching wake time action
        let matchingWakeAction = wakeTimeActions
            .filter { $0.timestamp > bedtimeAction.timestamp }
            .sorted { $0.timestamp < $1.timestamp }
            .first
        
        guard let wakeAction = matchingWakeAction else { continue }
        
        let bedtime = bedtimeAction.timestamp
        let wakeTime = wakeAction.timestamp
        let duration = wakeTime.timeIntervalSince(bedtime)
        let durationHours = duration / 3600.0
        let quality = calculateSleepQualityFromHours(durationHours)
        
        // Reconstruct persisted data
        let wakeDay = calendar.startOfDay(for: wakeTime)
        persistHealthKitSleepData(
            date: wakeDay,
            durationHours: durationHours,
            quality: quality,
            wakeTime: wakeTime,
            bedtime: bedtime
        )
        
        reconstructedCount += 1
    }
    
    if reconstructedCount > 0 {
        AppLogger.info("[SLEEP_PERSISTENCE] ✅ Reconstructed \(reconstructedCount) HealthKit sleep records from CloudKit", category: .health)
    }
}
```

**Call this method** after CloudKit sync completes (in `HistoricalHealthDataManager.downloadFromCloudKit()`).

#### Testing
- [ ] Verify HealthKit sleep actions are stored in CloudKit with `source: "healthKit"`
- [ ] Verify manual sleep actions still work correctly
- [ ] Test reconstruction on fresh install
- [ ] Verify HealthKit sleep data is preserved across reinstalls
- [ ] Check that HealthKit sleep takes priority over manual entries (existing behavior)

---

## Priority 2: Exercise Intensity Durations (CRITICAL) 🔴

### Current State
✅ **HealthKit exercise data IS already synced to CloudKit** with:
- ✅ **Start time**: Stored as `timestamp` (workout start time)
- ✅ **Total duration**: Stored in `metadata["duration"]` (in minutes)

### Problem
- Moderate and vigorous durations are calculated from heart rate zones but **NOT stored in CloudKit**
- Only total duration is synced to CloudKit
- On reinstall, intensity duration data is **lost** unless HealthKit is re-queried

### Impact
- **High**: Weekly exercise progress tracking loses intensity breakdown
- **High**: Energy calculations may be less accurate without intensity data
- **Medium**: User loses historical intensity zone data

### What Priority 2 Adds
Priority 2 **adds** moderate and vigorous durations to the existing CloudKit sync:
- ✅ Start time (already synced)
- ✅ Total duration (already synced)
- ✅ **NEW**: Moderate duration (`metadata["moderateDuration"]`)
- ✅ **NEW**: Vigorous duration (`metadata["vigorousDuration"]`)

### Solution

#### Step 1: Update `storeExerciseAction` Method

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift`

**Change**: Add optional parameters for moderate and vigorous durations

```swift
/// Store an exercise action
func storeExerciseAction(
    date: Date, 
    duration: Int? = nil,
    moderateDuration: Int? = nil,    // ✅ NEW
    vigorousDuration: Int? = nil      // ✅ NEW
) {
    let calendar = Calendar.current
    let hour = calendar.component(.hour, from: date)
    let minute = calendar.component(.minute, from: date)
    let dayStart = calendar.startOfDay(for: date)
    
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
    
    let action = HistoricalHealthAction(
        date: dayStart,
        hour: hour,
        minute: minute,
        type: .exercise,
        icon: "💪",
        timestamp: date,
        metadata: metadata.isEmpty ? nil : metadata
    )
    storeAction(action)
}
```

#### Step 2: Update ExerciseTrackingManager

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/ExerciseTrackingManager.swift`

**Change**: Pass moderate and vigorous durations when storing exercise action

```swift
// Store in historical database (only at start hour to match chart logic)
HistoricalHealthDataManager.shared.storeExerciseAction(
    date: session.startDate,
    duration: session.durationMinutes,
    moderateDuration: session.moderateDurationMinutes,    // ✅ NEW
    vigorousDuration: session.vigorousDurationMinutes     // ✅ NEW
)
```

#### Step 3: Add Reconstruction Logic (Optional)

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/ExerciseTrackingManager.swift`

**Change**: Add method to reconstruct exercise sessions from CloudKit actions

```swift
/// Reconstruct exercise sessions from CloudKit actions
/// This restores intensity durations that were lost on app reinstall
func reconstructSessionsFromCloudKit() {
    AppLogger.info("[EXERCISE_TRACKING] 🔄 Reconstructing exercise sessions from CloudKit actions...", category: .health)
    
    let historicalManager = HistoricalHealthDataManager.shared
    let calendar = Calendar.current
    
    // Get all exercise actions from the last 90 days
    var exerciseActions: [HistoricalHealthAction] = []
    for dayOffset in 0..<maxStorageDays {
        guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { continue }
        let dayStart = calendar.startOfDay(for: date)
        
        let actions = historicalManager.getActions(for: dayStart)
        let exerciseActionsForDate = actions.filter { $0.type == .exercise }
        exerciseActions.append(contentsOf: exerciseActionsForDate)
    }
    
    // Reconstruct ExerciseSession objects from actions
    var reconstructedCount = 0
    for action in exerciseActions {
        // Check if session already exists
        if let existingSession = exerciseSessions.first(where: { 
            calendar.isDate($0.startDate, inSameDayAs: action.timestamp) &&
            abs($0.startDate.timeIntervalSince(action.timestamp)) < 300 // Within 5 minutes
        }) {
            // Session already exists, skip
            continue
        }
        
        // Extract duration from metadata
        let totalDuration = action.metadata?["duration"].flatMap { Int($0) } ?? 0
        let moderateDuration = action.metadata?["moderateDuration"].flatMap { Int($0) } ?? 0
        let vigorousDuration = action.metadata?["vigorousDuration"].flatMap { Int($0) } ?? 0
        
        // Only reconstruct if we have intensity data
        guard moderateDuration > 0 || vigorousDuration > 0 else {
            continue
        }
        
        // Create ExerciseSession from action
        let session = ExerciseSession(
            startDate: action.timestamp,
            duration: TimeInterval(totalDuration * 60),
            intensity: vigorousDuration > moderateDuration ? .vigorous : .moderate,
            source: .healthKit,
            moderateDuration: TimeInterval(moderateDuration * 60),
            vigorousDuration: TimeInterval(vigorousDuration * 60)
        )
        
        exerciseSessions.append(session)
        reconstructedCount += 1
    }
    
    if reconstructedCount > 0 {
        saveExerciseSessions()
        AppLogger.info("[EXERCISE_TRACKING] ✅ Reconstructed \(reconstructedCount) exercise sessions from CloudKit", category: .health)
    }
}
```

**Call this method** after CloudKit sync completes (similar to sleep reconstruction).

#### Testing
- [ ] Verify moderate/vigorous durations are stored in CloudKit metadata
- [ ] Test reconstruction on fresh install
- [ ] Verify intensity data is preserved across reinstalls
- [ ] Check that existing exercise sessions still work correctly

---

## Priority 3: Recovery Duration (MEDIUM) 🟡

### Problem
- Recovery actions store **only** the start time
- Duration is tracked locally in `RecoverySession` but **NOT** synced to CloudKit
- Recovery actions cannot be fully reconstructed on reinstall

### Impact
- **Medium**: Recovery session duration is lost on reinstall
- **Low**: Recovery tracking still works, but historical data incomplete

### Solution

#### Step 1: Update `storeRecoveryAction` Method

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift`

**Change**: Add optional duration parameter

```swift
/// Store a recovery action
func storeRecoveryAction(date: Date, duration: Int? = nil) {  // ✅ NEW: duration parameter
    let calendar = Calendar.current
    let hour = calendar.component(.hour, from: date)
    let minute = calendar.component(.minute, from: date)
    let dayStart = calendar.startOfDay(for: date)
    
    var metadata: [String: String]? = nil
    if let duration = duration {
        metadata = ["duration": "\(duration)"]  // ✅ NEW
    }
    
    let action = HistoricalHealthAction(
        date: dayStart,
        hour: hour,
        minute: minute,
        type: .recovery,
        icon: "☘️",
        timestamp: date,
        metadata: metadata
    )
    storeAction(action)
}
```

#### Step 2: Update RecoveryTrackingService

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Services/RecoveryTrackingService.swift`

**Change**: Store duration when recovery session completes

```swift
/// Record when user completes a recovery session
func recordRecoveryCompletion(for sessionId: UUID, actualDuration: TimeInterval, selectedActivity: RecoveryActivity?, effectivenessRating: Int?) {
    if let index = recoveryHistory.firstIndex(where: { $0.id == sessionId }) {
        recoveryHistory[index].actualDuration = actualDuration
        recoveryHistory[index].selectedActivity = selectedActivity
        recoveryHistory[index].effectivenessRating = effectivenessRating
        recoveryHistory[index].completedAt = Date()
        recoveryHistory[index].userResponse = .completed

        saveRecoveryHistory()
        
        // ✅ NEW: Store recovery action with duration when completed
        if let startTime = recoveryHistory[index].actualStartTime ?? recoveryHistory[index].suggestedAt {
            let durationMinutes = Int(actualDuration / 60.0)
            HistoricalHealthDataManager.shared.storeRecoveryAction(
                date: startTime,
                duration: durationMinutes  // ✅ NEW: Store duration
            )
        }

        // Learn from this completion
        learnFromRecoverySession(recoveryHistory[index])

        AppLogger.info("Recorded recovery completion: \(actualDuration/60) minutes, effectiveness: \(effectivenessRating ?? -1)", category: .recovery)
    }
}
```

**Note**: The initial `storeRecoveryAction` call on start can remain without duration, or we can update it when completion happens.

#### Testing
- [ ] Verify recovery duration is stored in CloudKit metadata
- [ ] Test that recovery actions include duration after completion
- [ ] Verify reconstruction works with duration data

---

## Priority 4: Explicit End Times (LOW) 🟢

### Problem
- End times must be calculated from start + duration
- No explicit end time field in health actions

### Impact
- **Low**: End times can be calculated, but explicit storage would improve data integrity

### Solution (Optional)

#### Step 1: Add End Time to Metadata

**File**: `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift`

**Change**: Add end time to metadata for actions with duration

```swift
// In storeExerciseAction, storeLightAction, storeFocusAction
if let duration = duration {
    metadata?["duration"] = "\(duration)"
    
    // ✅ NEW: Calculate and store end time
    let endTime = calendar.date(byAdding: .minute, value: duration, to: date) ?? date
    let formatter = ISO8601DateFormatter()
    metadata?["endTime"] = formatter.string(from: endTime)
}
```

#### Testing
- [ ] Verify end times are stored correctly
- [ ] Test reconstruction using explicit end times

---

## Implementation Order

### Phase 1: Critical Fixes (Week 1)
1. ✅ **Priority 1: HealthKit Sleep Data**
   - Update `persistHealthKitSleepData` to store as health actions
   - Update `storeSleepAction` to accept source parameter
   - Add reconstruction logic for HealthKit sleep
   - Test and verify CloudKit storage

2. ✅ **Priority 2: Exercise Intensity Durations**
   - Update `storeExerciseAction` method
   - Update `ExerciseTrackingManager.addExerciseSession()`
   - Test and verify CloudKit storage

### Phase 2: Important Fixes (Week 2)
3. ✅ **Priority 3: Recovery Duration**
   - Update `storeRecoveryAction` method
   - Update `RecoveryTrackingService.recordRecoveryCompletion()`
   - Test and verify CloudKit storage

### Phase 3: Optional Improvements (Week 3)
4. ⚪ **Priority 4: Explicit End Times**
   - Add end time to metadata (optional)
   - Test reconstruction improvements

---

## Testing Checklist

### Pre-Implementation
- [ ] Document current CloudKit data structure
- [ ] Create test data with various action types
- [ ] Verify current reconstruction behavior

### Post-Implementation
- [ ] Test storing new actions with enhanced metadata
- [ ] Verify CloudKit contains new metadata fields
- [ ] Test reconstruction on fresh install
- [ ] Verify backward compatibility (old actions still work)
- [ ] Test data migration (if needed)

### Regression Testing
- [ ] Verify existing health actions still sync correctly
- [ ] Verify energy curve calculations still work
- [ ] Verify daily deep dive still displays correctly
- [ ] Verify weekly/monthly views still work

---

## Migration Strategy

### For Existing Data

**Option 1: Backfill on Next Sync** (Recommended)
- When app launches, check if exercise actions have intensity data
- If missing, try to re-query HealthKit and update actions
- Only for recent data (last 30 days)

**Option 2: One-Time Migration**
- Create migration script to backfill intensity data
- Run once on app update
- Re-query HealthKit for missing data

**Option 3: No Migration** (Simplest)
- Only new actions will have intensity data
- Historical data remains incomplete
- Acceptable if data loss is minimal

---

## Code Review Checklist

### Before Committing
- [ ] All new parameters are optional (backward compatible)
- [ ] Metadata keys are consistent and documented
- [ ] Error handling for missing metadata
- [ ] Logging added for debugging
- [ ] Unit tests updated (if applicable)

### Code Quality
- [ ] No breaking changes to existing APIs
- [ ] Proper null/optional handling
- [ ] Consistent naming conventions
- [ ] Code comments added where needed

---

## Success Criteria

### Must Have
- ✅ HealthKit sleep data stored in CloudKit
- ✅ Exercise intensity durations stored in CloudKit
- ✅ Recovery duration stored in CloudKit
- ✅ Data can be reconstructed on fresh install
- ✅ No breaking changes to existing functionality

### Nice to Have
- ⚪ Explicit end times in metadata
- ⚪ Backfill migration for existing data
- ⚪ Enhanced reconstruction logic

---

## Risk Assessment

### Low Risk
- Adding optional parameters to methods
- Storing additional metadata in CloudKit
- Backward compatible changes

### Medium Risk
- Reconstruction logic changes
- Data migration (if implemented)

### Mitigation
- Test thoroughly on development builds
- Gradual rollout (test with small user group first)
- Monitor CloudKit storage usage
- Keep old code paths for backward compatibility

---

## Timeline Estimate

- **Priority 1 (HealthKit Sleep)**: 2-3 hours
- **Priority 2 (Exercise Intensity)**: 2-3 hours
- **Priority 3 (Recovery Duration)**: 1-2 hours
- **Priority 4 (End Times)**: 1 hour (optional)
- **Testing**: 3-4 hours
- **Total**: 10-14 hours (excluding optional Priority 4)

---

## Notes

- All changes should be **backward compatible**
- Existing CloudKit data will continue to work
- New metadata fields are optional
- Reconstruction logic should handle missing metadata gracefully
- Consider CloudKit storage limits (metadata is small, should be fine)

---

*This plan addresses all critical gaps identified in `ICLOUD_HEALTH_DATA_STORAGE_COMPLETE.md`*

