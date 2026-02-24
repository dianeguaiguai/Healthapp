# Timezone Handling Analysis

## Current Implementation

### Overview
The Circadian Optimizer app uses a **device-local timezone strategy** throughout. All dates, times, and energy calculations are tied to the device's current timezone (`TimeZone.current`).

---

## How Timezone Works Currently

### 1. **Date and Time Calculations**
The app consistently uses `Calendar.current` and `TimeZone.current` for all temporal operations:

```swift
// Energy Scoring Engine (Line 144-145)
let calendar = Calendar.current
let timezone = TimeZone.current
let currentHour = calendar.component(.hour, from: now)
```

### 2. **Data Storage**
Historical data is stored using timezone-aware date keys:

```swift
// HistoricalEnergyScoreManager (Line 12-17)
var dateKey: String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd"
    formatter.timeZone = TimeZone.current // Device timezone
    return formatter.string(from: date)
}
```

### 3. **Timezone Logging**
Extensive debug logging tracks timezone information:

```swift
// EnergyScoringEngine (Line 150)
AppLogger.debug("🌍 [TIMEZONE] getUserEnergyScore - Timezone: \(timezone.identifier), UTC offset: \(timezone.secondsFromGMT() / 3600)h, Current time: \(now), Current hour: \(currentHour), Requested hour: \(hour)", category: .energy)
```

### 4. **Hour Extraction**
All hour-based calculations use the current timezone:

```swift
// EnergyEvolutionChart (Line 62-70)
let calendar = Calendar.current
let newHour = calendar.component(.hour, from: time)
let timezone = TimeZone.current
AppLogger.debug("🌍 [TIMEZONE] Hour changed from \(oldHour) to \(newHour) in timezone \(timezone.identifier)", category: .energy)
```

---

## What Happens When User Changes Timezone

### Current Behavior

#### ✅ **Works Correctly:**
1. **Real-time calculations** - Energy scores immediately use the new timezone
2. **Current hour detection** - The app correctly identifies the current hour in the new timezone
3. **Display formatting** - All time displays update to show local time
4. **New data storage** - New entries are stored with the new timezone

#### ⚠️ **Potential Issues:**

1. **Historical Data Interpretation**
   - Historical energy scores were calculated in the old timezone
   - Date keys (`yyyy-MM-dd`) may shift when crossing the International Date Line
   - Example: A score stored as "2026-02-04" in New York might display as "2026-02-03" if you travel to Los Angeles and view it at 11 PM EST (8 PM PST)

2. **No Active Timezone Change Detection**
   - The app does NOT listen for `NSSystemTimeZoneDidChange` notifications
   - No automatic recalculation of existing data when timezone changes
   - Data remains in the timezone it was calculated in

3. **Cross-Timezone Data Continuity**
   - Wake time (e.g., 7:00 AM) is stored as an absolute time
   - When you travel, "7:00 AM" in your new timezone might not match your circadian rhythm
   - The app doesn't distinguish between "7 AM local time" vs "7 AM home timezone"

4. **Energy Curve Continuity**
   - The 24-hour energy curve is calculated based on wake time in the current timezone
   - If you travel from NYC (wake 7 AM EST) to London, the app will use 7 AM GMT, which is 2 AM EST in your body's clock

---

## Detailed Component Analysis

### Key Files and Their Timezone Handling

| Component | File | Timezone Strategy |
|-----------|------|-------------------|
| Energy Calculation | `EnergyScoringEngine.swift` | Uses `Calendar.current` and `TimeZone.current` |
| Historical Storage | `HistoricalEnergyScoreManager.swift` | Date keys use `TimeZone.current` |
| Chart Display | `EnergyEvolutionChart.swift` | Hour extraction uses `Calendar.current` |
| Date Formatting | `DateFormatterCache.swift` | Most use auto-updating, ISO8601 uses GMT |
| Energy Data | `EnergyDataManager.swift` | TCM calculations use `TimeZone.current` |
| Sleep Data | `ManualSleepManager.swift` | Stores times with `TimeZone.current` |

### DateFormatter Timezone Settings

```swift
// DateFormatterCache.swift

// Auto-updating (uses current timezone)
static let shortTime: DateFormatter  // ✅ Adapts
static let hourMinute: DateFormatter // ✅ Adapts
static let dateKey: DateFormatter    // ✅ Adapts

// Fixed GMT (for API/export)
static let iso8601: DateFormatter    // ⚠️ Always GMT
formatter.timeZone = TimeZone(secondsFromGMT: 0)
```

---

## Travel Scenarios

### Scenario 1: Travel East (e.g., NYC → London)
**Time Change:** -5 hours (EST) → +0 hours (GMT)

**What Happens:**
- ✅ Current energy calculations use London time
- ✅ UI shows London time
- ⚠️ Historical NYC data stored under different date keys
- ⚠️ Your wake time preference (7 AM) now means 7 AM London time, not 7 AM body time

**Example:**
```
NYC (before travel):
- Wake time: 7:00 AM EST
- Energy peak: 10:00 AM EST
- Stored as: "2026-02-04" with hour 10

London (after travel):
- Wake time: 7:00 AM GMT (2:00 AM EST body time)
- Energy peak: 10:00 AM GMT (5:00 AM EST body time)
- Stored as: "2026-02-04" with hour 10
```

### Scenario 2: Cross International Date Line
**Time Change:** Hawaii (HST) → Japan (JST)

**What Happens:**
- ✅ App adjusts to JST
- ⚠️ Date boundary shifts significantly
- ⚠️ Historical data from "yesterday" in Hawaii might appear as "today" in Japan if you travel in the evening

---

## Recommendations for Different Use Cases

### For Users Who:

#### **Stay in One Timezone**
✅ **Current system works perfectly**
- No changes needed
- All data remains consistent

#### **Travel Occasionally (1-2 weeks)**
⚠️ **Minor issues, but manageable**
- Energy calculations will be off during jet lag period
- Historical data remains in old timezone
- Recommendations: Manually adjust wake/sleep times gradually

#### **Travel Frequently / Live Across Timezones**
❌ **Significant issues**
- Mixed timezone data in history
- Energy recommendations won't account for circadian misalignment
- Wake time settings don't track home timezone vs local timezone

---

## Missing Features for Robust Timezone Support

### 1. **Timezone Change Detection**
```swift
// Not currently implemented
NotificationCenter.default.addObserver(
    forName: NSNotification.Name.NSSystemTimeZoneDidChange,
    object: nil,
    queue: .main
) { _ in
    // Recalculate energy scores
    // Update UI
    // Log timezone change
}
```

### 2. **Timezone-Aware Wake Time**
```swift
// Current: Stores absolute time
UserPreferencesManager.shared.wakeTime // Date object (e.g., 7:00 AM current timezone)

// Better: Store relative time + timezone
struct WakeTimePreference {
    let hour: Int // 7
    let minute: Int // 0
    let timezone: TimeZone? // nil = use current, or store home timezone
}
```

### 3. **Historical Data Timezone Metadata**
```swift
// Current
struct HistoricalEnergyScore {
    let date: Date
    let hour: Int
    let energyScore: Double
}

// Better
struct HistoricalEnergyScore {
    let date: Date
    let hour: Int
    let energyScore: Double
    let timezone: TimeZone // Store timezone when calculated
    let utcOffset: Int // For easier comparison
}
```

### 4. **Jet Lag Adjustment**
```swift
// Not currently implemented
class JetLagAdjustmentService {
    // Detect timezone changes
    // Calculate circadian misalignment
    // Adjust energy calculations during adaptation period
    // Provide jet lag recovery recommendations
}
```

---

## Data Consistency Issues

### Issue 1: Date Key Ambiguity
```swift
// Problem: Same date key can represent different days
NYC: "2026-02-04" (Feb 4, 12:00 AM EST)
London: "2026-02-04" (Feb 4, 12:00 AM GMT = Feb 3, 7:00 PM EST)
```

### Issue 2: Hour Misalignment
```swift
// Problem: Hour 10 means different absolute times
NYC: hour=10 → 10:00 AM EST
Tokyo: hour=10 → 10:00 AM JST (previous day 8:00 PM EST)
```

### Issue 3: Wake Time Drift
```swift
// Problem: Wake time doesn't track timezone
Set in NYC: 7:00 AM EST
Travel to Paris: Still shows 7:00 AM, but now means 7:00 AM CET (1:00 AM EST body time)
```

---

## Testing Recommendations

### How to Test Timezone Handling

1. **Change Device Timezone**
   ```
   Settings → General → Date & Time → Set Automatically (OFF)
   → Time Zone (select different timezone)
   ```

2. **Test Scenarios**
   - [ ] Create energy data in timezone A
   - [ ] Change to timezone B
   - [ ] Verify historical data displays correctly
   - [ ] Create new energy data in timezone B
   - [ ] Change back to timezone A
   - [ ] Verify both datasets display correctly

3. **Check These Components**
   - [ ] Energy Now Card (current calculations)
   - [ ] Energy Evolution Chart (historical display)
   - [ ] Weekly/Monthly views
   - [ ] Wake/Sleep time preferences
   - [ ] Energy recommendations
   - [ ] CloudKit sync across devices in different timezones

---

## CloudKit Sync Considerations

### Current Implementation
```swift
// HistoricalEnergyScoreManager uses device timezone
formatter.timeZone = TimeZone.current
```

### Potential Issues
- **Device A (NYC)** stores energy score with dateKey "2026-02-04"
- **Device B (London)** syncs and interprets "2026-02-04" in GMT
- Both devices show different data for "the same day" if they're in different timezones

---

## Recommendations

### Short-term (Quick Fixes)

1. **Add Timezone Change Listener**
   - Detect when timezone changes
   - Invalidate cached calculations
   - Force UI refresh

2. **Document Current Behavior**
   - Add user-facing documentation about timezone handling
   - Warn users about traveling across timezones

3. **Enhanced Logging**
   - Already has good debug logging
   - Consider adding timezone to all stored records for debugging

### Medium-term (Better Support)

1. **Store Timezone with Historical Data**
   - Add timezone identifier to HistoricalEnergyScore
   - Allow proper interpretation when viewing from different timezones

2. **Jet Lag Detection**
   - Detect significant timezone changes
   - Adjust energy calculations during adaptation period
   - Provide specific recommendations for jet lag recovery

3. **Wake Time Modes**
   - "Fixed local time" (current behavior): Always 7 AM wherever you are
   - "Body clock time": Keep 7 AM in your home timezone, show what that means locally

### Long-term (Full Feature)

1. **Timezone-Aware Data Model**
   - Store all times with timezone information
   - Convert between timezones for display
   - Support multiple "home" timezones for frequent travelers

2. **Circadian Alignment Tracking**
   - Track when user changes timezone
   - Calculate circadian misalignment
   - Provide personalized jet lag recovery protocol
   - Adjust energy recommendations during adaptation

3. **Location-Based Auto-Adjustment**
   - Use location services to detect timezone changes
   - Automatically suggest wake time adjustments
   - Provide light exposure recommendations for faster adaptation

---

## Summary

### ✅ What Works Well
- Current timezone calculations are accurate
- Real-time displays update correctly
- Debug logging helps track timezone issues
- Consistent use of `Calendar.current` and `TimeZone.current`

### ⚠️ What Needs Attention
- No timezone change detection
- Historical data stored without timezone metadata
- Wake time preferences don't account for timezone travel
- No jet lag support or circadian misalignment detection
- CloudKit sync may cause confusion across devices in different timezones

### 🎯 Recommendation
For **most users** (staying in one timezone), the current implementation is solid. For **travelers**, consider implementing at minimum:
1. Timezone change detection
2. Timezone metadata in historical data
3. Jet lag detection and recommendations

The app's location permission feature mentions "Recommendations adapt when you travel" but there's currently no special timezone/circadian adjustment logic implemented.
