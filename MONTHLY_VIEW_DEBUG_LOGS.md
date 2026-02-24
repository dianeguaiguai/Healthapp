# Monthly View Debug Logs Guide

## Key Debug Logs to Check

When debugging why the monthly view only shows Dec 13-14 instead of all December dates, check these logs in order:

### 1. CloudKit Sync Logs

**Location**: When monthly view loads or when `forceResyncFromCloudKit()` is called

Look for:
```
📥 [MONTHLY] Starting force re-sync from CloudKit to recover all historical data
✅ [MONTHLY] CloudKit is available, proceeding with sync
🔄 [MONTHLY] Force re-syncing energy scores...
📊 [HISTORICAL] Merging X scores from CloudKit...
📊 [HISTORICAL] CloudKit dateKeys: [list of dateKeys from CloudKit]
📊 [HISTORICAL] Set calculationMethod='Scientific' for X CloudKit scores that were missing it
📊 [HISTORICAL] Total available dateKeys after merge: [list of all dateKeys after merge]
✅ Merged X energy scores from iCloud
```

**What to check:**
- Are all December dateKeys (2024-12-08, 2024-12-09, etc.) in the CloudKit dateKeys list?
- Are scores being merged successfully?
- How many scores had their method set?

### 2. Load Scores from UserDefaults

**Location**: When app starts or after CloudKit sync

Look for:
```
📊 [HISTORICAL] Loading scores from UserDefaults: X total scores across Y dates
📊 [HISTORICAL] Initial dateKeys: [list of all dateKeys before filtering]
📊 [HISTORICAL] DateKey 2024-12-08: X scores - Methods: [count by method]
📊 [HISTORICAL] Preserving historical score without method: dateKey=2024-12-08, hour=X, date=...
📊 [HISTORICAL] After filtering: X total scores across Y dates
📊 [HISTORICAL] Final dateKeys: [list of all dateKeys after filtering]
✅ Loaded historical energy scores for X days (preserved and updated Y historical scores without method)
```

**What to check:**
- Are December dateKeys present in Initial dateKeys?
- What methods do the scores have? (nil, Scientific, Mitochondrial)
- Are scores being preserved or filtered out?
- Are the Final dateKeys missing any December dates?

### 3. Get Scores Lookup

**Location**: When `getScores(for:)` is called for each date

Look for:
```
📊 [HISTORICAL] getScores() - Looking for dateKey: 2024-12-08, available keys: [list of available keys]
📊 [HISTORICAL] No scores found for dateKey: 2024-12-08 (scoreList is nil)
OR
📊 [HISTORICAL] Found X scores for dateKey: 2024-12-08, now filtering for date match
📊 [HISTORICAL] After filtering: X scores remain for 2024-12-08
```

**What to check:**
- Is the dateKey being looked up present in available keys?
- If found, how many scores remain after filtering?
- Are scores being filtered out due to date mismatch?

### 4. Monthly Data Loading

**Location**: When `getEnergyData()` is called for each date in the month

Look for:
```
🔍 [MONTHLY] Getting energy data for 2024-12-08: found X stored scores
⚠️ [MONTHLY] No historical scores found for 2024-12-08. Date: ...
OR
🔍 [MONTHLY] Found scores for hours: [list of hours] (total: X)
⚠️ [MONTHLY] Missing hours for 2024-12-08: [list of missing hours]
```

**What to check:**
- Are scores found for each December date?
- If found, how many hours have scores?
- Are scores missing for certain hours?

### 5. Monthly View Summary

**Location**: After monthly data is loaded

Look for:
```
📊 [MONTHLY] Loaded monthly data: X days with energy data out of Y total days
📊 [MONTHLY] Dates WITH data: [list of dates with data]
📊 [MONTHLY] Dates WITHOUT data: [list of dates without data]
```

**What to check:**
- Which specific dates have data?
- Which dates are missing data?
- Are the missing dates the ones you expect to see?

### 6. Validation Logs

**Location**: After CloudKit sync completes

Look for:
```
📊 [VALIDATION] Historical Energy Scores State:
📊 [VALIDATION] - Total dates: X
📊 [VALIDATION] - Total scores: X
📊 [VALIDATION] - Available date keys: [list of all dateKeys]
```

**What to check:**
- Are all December dateKeys present?
- How many total scores are stored?

## Common Issues and What to Look For

### Issue 1: Scores Not in CloudKit
**Symptom**: CloudKit dateKeys list doesn't include December dates
**Solution**: Check if scores were uploaded to CloudKit

### Issue 2: Scores Filtered During Load
**Symptom**: Initial dateKeys has December dates, but Final dateKeys doesn't
**Solution**: Check the method counts - are scores being filtered out?
**Look for**: `DateKey 2024-12-08: X scores - Methods: [counts]`

### Issue 3: Date Key Mismatch
**Symptom**: Scores found but filtered out due to date mismatch
**Solution**: Check timezone consistency
**Look for**: `Filtering out score for hour X: date mismatch`

### Issue 4: Scores Not Found During Lookup
**Symptom**: Available keys doesn't include the dateKey being looked up
**Solution**: Check if scores were saved after merge
**Look for**: `Looking for dateKey: 2024-12-08, available keys: [...]`

### Issue 5: Empty Energy Data
**Symptom**: Scores found but energyData is empty
**Solution**: Check if scores have valid energyScore values
**Look for**: `Found X scores for dateKey: 2024-12-08, now filtering for date match`

## How to Check Logs

1. **Xcode Console**: Filter by `[HISTORICAL]`, `[MONTHLY]`, or `[CLOUDKIT]`
2. **Device Logs**: Use Console.app on Mac, filter by your app name
3. **File Logs**: Check if AppLogger writes to files (if configured)

## Next Steps

After checking these logs, you should be able to identify:
1. Where the data is being lost (CloudKit sync, load, lookup, or display)
2. Why scores are being filtered out
3. What specific dates are missing and why

Share the relevant log sections to help diagnose the exact issue!


