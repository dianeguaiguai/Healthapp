# Timezone Change Detection & Travel Support Implementation

## Summary

I've implemented comprehensive timezone change detection and travel support to fix the issue you experienced in China where energy profiles didn't adjust properly. The app now:

1. **Automatically detects timezone changes** when you travel
2. **Adjusts energy calculations** based on jet lag severity
3. **Tracks adaptation progress** day by day
4. **Provides personalized recommendations** for faster recovery
5. **Shows a visual jet lag status card** during travel

---

## What Was Implemented

### 1. **TimezoneManager.swift** (New File)
A comprehensive timezone management system that:

- **Detects timezone changes** via:
  - `NSSystemTimeZoneDidChange` notification (system-level)
  - Periodic checks every 5 minutes (backup mechanism)
  
- **Tracks travel state**:
  - `.home` - In your home timezone
  - `.traveling(days, hoursOffset)` - Actively adapting to new timezone
  - `.adapted` - Fully adapted after ~1 day per hour of timezone change

- **Calculates jet lag severity**:
  - Starts at 50% energy capacity when you first arrive
  - Gradually improves by ~10% per day for each hour of timezone change
  - Formula: `0.5 + (0.5 * adaptationProgress)`
  
- **Provides recommendations**:
  - Light exposure timing (morning vs evening based on travel direction)
  - Exercise timing for circadian rhythm reset
  - Meal timing adaptation
  - Sleep hygiene tips

- **Stores home timezone**:
  - Set automatically on first use
  - Can be manually updated if you relocate permanently

### 2. **Energy Scoring Integration**
Modified `EnergyScoringEngine.swift` to:

- Apply jet lag multiplier to all energy calculations
- Example: If you're at 70% adaptation, your energy score of 5.0 becomes 3.5
- Debug logging shows: `Base score 5.0 → Adjusted 3.5 (multiplier: 0.70)`

### 3. **UI Components**

#### **JetLagStatusCard.swift** (New File)
A beautiful, informative card that shows:

- Current adaptation progress with color-coded progress bar:
  - Red (< 60%) - Severe jet lag
  - Orange (60-80%) - Moderate jet lag
  - Green (> 80%) - Nearly adapted
  
- Days in new timezone and hours offset
- Expandable recommendations section
- Automatic dismissal when fully adapted

#### **HomeView Integration**
- JetLagStatusCard appears automatically when traveling
- Shows between HabitatHeroCard and EnergyEvolutionChart
- Only visible when in `.traveling` or `.adapted` state

### 4. **Real-Time Updates**

#### **EnergyEvolutionChart Updates**
Added listeners for:
- `.timezoneDidChange` - Reloads chart when timezone changes
- `.energyCalculationShouldRefresh` - Updates when adaptation progresses

#### **Daily Progression Tracking**
Modified `TimeUpdateService.swift` to:
- Detect day changes at midnight
- Automatically call `TimezoneManager.shared.updateTravelState()`
- Update adaptation progress daily

### 5. **App Initialization**
Modified `CircadianOptimizerAppApp.swift` to:
- Initialize `TimezoneManager.shared` on app launch
- Starts monitoring timezone changes immediately

---

## How It Works

### Travel Scenario Example: NYC → Beijing

1. **Day 0 - Arrival in Beijing (13 hours ahead)**
   ```
   Timezone change detected: -13 hours
   Travel state: traveling(daysInNewTimezone: 0, hoursOffset: -13)
   Jet lag adjustment factor: 0.50 (50% energy capacity)
   Expected adaptation: 13 days
   ```

2. **Day 1 in Beijing**
   ```
   Automatic daily update at midnight
   Travel state: traveling(daysInNewTimezone: 1, hoursOffset: -13)
   Jet lag adjustment factor: 0.54 (54% energy capacity)
   Progress: Day 2/13
   ```

3. **Day 7 in Beijing**
   ```
   Travel state: traveling(daysInNewTimezone: 7, hoursOffset: -13)
   Jet lag adjustment factor: 0.77 (77% energy capacity)
   Progress: Day 8/13
   ```

4. **Day 13+ in Beijing**
   ```
   Travel state: adapted
   Jet lag adjustment factor: 1.00 (100% energy capacity)
   Shows "Fully Adapted" success message
   ```

### Energy Calculation Impact

**Before (In China without detection):**
- System calculated energy as if you were still in home timezone
- Wake time "7 AM" meant 7 AM Beijing time, but your body thought it was 6 PM previous day
- Energy recommendations were completely wrong

**After (With detection):**
- System detects 13-hour timezone change
- Applies 50-100% multiplier based on adaptation progress
- Energy score: `actualScore * jetLagMultiplier`
- Recommendations adjust for your current circadian misalignment

---

## User Experience

### Automatic Detection
When you travel, the app:
1. Detects timezone change within 5 minutes
2. Shows in-app notification: "Timezone changed by 13h. Energy calculations adjusted for jet lag."
3. Displays JetLagStatusCard on home screen
4. Reduces energy scores proportionally
5. Updates daily as you adapt

### Visual Indicators
- **Progress bar** shows adaptation status
- **Color coding** indicates severity (red → orange → green)
- **Recommendations** button provides actionable tips
- **Energy chart** reflects reduced capacity

### Recommendations Provided

**Traveling East (e.g., USA → China):**
- 💡 Get bright light in the morning (7-9 AM local time)
- 🌙 Avoid bright light in the evening
- 🏃 Exercise in the morning to help reset circadian rhythm
- 🍽️ Eat meals at local mealtimes
- 😴 Take short naps (20-30 min) if needed

**Traveling West (e.g., China → USA):**
- 💡 Get bright light in the late afternoon/evening
- 🌙 Avoid bright light in the early morning
- 🏃 Exercise in the morning
- 🍽️ Eat meals at local mealtimes
- 😴 Take short naps (20-30 min) if needed

---

## Technical Details

### Timezone Storage
```swift
// Home timezone stored in UserDefaults
UserDefaults.standard.set("America/New_York", forKey: "homeTimezone")

// Travel state persisted
{
  "currentTimezone": "Asia/Shanghai",
  "homeTimezone": "America/New_York",
  "travelStateRaw": "traveling:2:13",
  "jetLagAdjustmentFactor": 0.54,
  "lastUpdate": Date()
}
```

### Jet Lag Calculation
```swift
let totalOffsetHours = abs(hoursOffset) // 13
let totalAdaptationDays = Double(totalOffsetHours) * 1.0 // 13 days
let adaptationProgress = min(1.0, Double(days) / totalAdaptationDays)
jetLagAdjustmentFactor = 0.5 + (0.5 * adaptationProgress)
```

### Body Clock Hour
```swift
// Get the hour your body thinks it is
let localHour = 10 // 10 AM Beijing time
let hoursOffset = -13
let bodyClockHour = 10 - (-13) = 23 // 11 PM previous day (body time)
```

---

## Testing the Implementation

### Manual Testing

1. **Simulate timezone change:**
   ```
   Settings → General → Date & Time → Set Automatically (OFF)
   Change Time Zone → Select different timezone (e.g., Tokyo)
   ```

2. **Expected behavior:**
   - App detects change within 5 minutes
   - In-app notification appears
   - JetLagStatusCard shows on home screen
   - Energy scores are reduced proportionally
   - Debug logs show timezone change in console

3. **Test daily progression:**
   - Change device date forward by 1 day
   - App should update travel state
   - Adaptation progress should increase
   - Energy scores should improve slightly

4. **Test return home:**
   - Change timezone back to original
   - App should detect return to home timezone
   - Travel state should change to `.home`
   - Energy scores should return to normal

### Debug Logging

All timezone operations are logged with emoji prefixes:

```
🌍 [TIMEZONE] - Timezone detection and changes
✈️ [JET_LAG] - Jet lag calculations and adjustments
📅 [TIME] - Daily updates and day changes
🏠 [TIMEZONE] - Home timezone operations
```

To see logs:
1. Run app in Xcode
2. Filter console for "[TIMEZONE]" or "[JET_LAG]"
3. Watch for timezone change detection and energy adjustments

---

## What This Fixes

### ✅ Your China Experience Issue
**Before:** Energy profiles didn't adjust when you traveled to China
**After:** 
- Automatic detection of 13-hour timezone change
- Energy scores reduced to 50% initially (reflecting jet lag)
- Daily improvements tracked over 13 days
- Personalized recommendations for adaptation

### ✅ Energy Calculation Accuracy
**Before:** Energy calculated as if you're always in home timezone
**After:** Energy adjusted based on:
- Days since timezone change
- Severity of timezone shift
- Current adaptation progress

### ✅ Wake Time Handling
**Before:** Wake time "7 AM" became 7 AM local, ignoring body clock
**After:** Energy calculations account for circadian misalignment
- System knows your body clock is offset
- Recommendations adjust accordingly
- Charts show reduced energy during adaptation

---

## Limitations & Future Enhancements

### Current Limitations
1. **Linear adaptation model** - Real adaptation is more complex
2. **No sleep-based adaptation tracking** - Could use sleep data to gauge actual adaptation
3. **No historical timezone metadata** - Past data doesn't store which timezone it was calculated in
4. **Manual home timezone** - Doesn't automatically set home timezone based on spending most time there

### Potential Enhancements
1. **Smart home timezone detection** - Track which timezone you spend most time in
2. **Sleep quality tracking** - Use sleep onset/quality to gauge actual adaptation
3. **Light exposure integration** - Already have light tracking, could provide jet lag-specific light protocols
4. **Travel mode preparation** - Recommendations before travel to minimize jet lag
5. **Multiple timezone profiles** - For frequent travelers between same locations

---

## API Reference

### TimezoneManager

```swift
// Singleton access
let manager = TimezoneManager.shared

// Get current travel state
switch manager.travelState {
case .home:
    // At home
case .traveling(let days, let offset):
    // Traveling: days in new timezone, hours offset
case .adapted:
    // Fully adapted
}

// Get jet lag multiplier
let multiplier = manager.getJetLagEnergyMultiplier() // 0.5 to 1.0

// Get circadian misalignment
let hours = manager.getCircadianMisalignmentHours() // Hours off from home

// Get body clock hour
let bodyHour = manager.getBodyClockHour(for: Date()) // What hour body thinks it is

// Get recommendations
let tips = manager.getJetLagRecommendations() // Array of strings

// Set home timezone
manager.setCurrentAsHomeTimezone()
manager.setHomeTimezone(TimeZone(identifier: "America/New_York")!)

// Manual daily update (automatic via TimeUpdateService)
manager.updateTravelState()
```

### Notifications

```swift
// Listen for timezone changes
NotificationCenter.default.addObserver(
    forName: .timezoneDidChange,
    object: nil,
    queue: .main
) { notification in
    if let event = notification.object as? TimezoneChangeEvent {
        print("Timezone changed by \(event.offsetChangeHours) hours")
    }
}

// Listen for energy refresh requests
NotificationCenter.default.addObserver(
    forName: .energyCalculationShouldRefresh,
    object: nil,
    queue: .main
) { _ in
    // Refresh UI
}
```

---

## Files Modified/Created

### Created:
- `CircadianOptimizerApp/Managers/TimezoneManager.swift` (397 lines)
- `CircadianOptimizerApp/Views/Home/Components/JetLagStatusCard.swift` (219 lines)
- `TIMEZONE_HANDLING_ANALYSIS.md` (Comprehensive analysis document)
- `TIMEZONE_IMPLEMENTATION_SUMMARY.md` (This document)

### Modified:
- `CircadianOptimizerApp/CircadianOptimizerAppApp.swift` - Initialize TimezoneManager
- `CircadianOptimizerApp/Managers/EnergyScoringEngine.swift` - Apply jet lag multiplier
- `CircadianOptimizerApp/Views/Home/Components/EnergyEvolutionChart.swift` - Listen for timezone changes
- `CircadianOptimizerApp/Views/Home/HomeView.swift` - Add JetLagStatusCard
- `CircadianOptimizerApp/Services/TimeUpdateService.swift` - Daily update tracking

---

## Conclusion

Your energy profiles will now properly adjust when you travel internationally. The system:

1. ✅ **Detects** timezone changes automatically
2. ✅ **Adjusts** energy calculations based on jet lag
3. ✅ **Tracks** daily adaptation progress
4. ✅ **Recommends** evidence-based recovery strategies
5. ✅ **Visualizes** your adaptation status

The next time you travel to China (or anywhere with a significant timezone change), the app will immediately recognize it and adjust your energy profiles accordingly, fixing the issue you experienced.
