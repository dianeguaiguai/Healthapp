# Timezone Change Detection - Testing Guide

## Quick Test (5 minutes)

### Test 1: Timezone Change Detection

1. **Open the app** on your device or simulator
2. **Note the current timezone** (e.g., "America/New_York")
3. **Change timezone manually**:
   - iOS Settings → General → Date & Time
   - Turn OFF "Set Automatically"
   - Tap "Time Zone"
   - Select a different timezone (e.g., "Asia/Tokyo" or "Europe/London")
   - Choose one with significant offset (>2 hours)
4. **Return to the app** (within 5 minutes)

**Expected Results:**
- ✅ In-app notification appears: "Timezone changed by Xh. Energy calculations adjusted for jet lag."
- ✅ JetLagStatusCard appears on home screen between HabitatHeroCard and Energy Evolution Chart
- ✅ Card shows: "Day 1 • Xh timezone change"
- ✅ Progress bar shows ~50% (red color)
- ✅ Energy scores on chart are lower than before

**Debug Console Output:**
```
🌍 [TIMEZONE] Timezone changed:
• From: America/New_York (UTC-5)
• To: Asia/Tokyo (UTC+9)
• Change: 14 hours
• Significant: true

✈️ [TIMEZONE] Significant timezone change detected - entering travel mode

✈️ [TIMEZONE] Jet lag adjustment:
• Days in new timezone: 0
• Hours offset: 14
• Adaptation progress: 0%
• Adjustment factor: 0.50
```

---

### Test 2: Daily Adaptation Progress

1. **With timezone still changed from Test 1**
2. **Fast-forward time by 1 day**:
   - iOS Settings → General → Date & Time
   - Manually change date to tomorrow
3. **Return to app**

**Expected Results:**
- ✅ JetLagStatusCard updates to "Day 2"
- ✅ Progress bar increases slightly (still red/orange)
- ✅ Energy scores slightly higher than Day 1

**Debug Console Output:**
```
📅 [TIME] Day changed, triggering daily updates

✈️ [TIMEZONE] Jet lag adjustment:
• Days in new timezone: 1
• Hours offset: 14
• Adaptation progress: 7%
• Adjustment factor: 0.54
```

---

### Test 3: Return Home

1. **Change timezone back to original**:
   - Settings → General → Date & Time
   - Select your original timezone (e.g., "America/New_York")
2. **Return to app**

**Expected Results:**
- ✅ JetLagStatusCard disappears
- ✅ Energy scores return to normal (100% capacity)

**Debug Console Output:**
```
🌍 [TIMEZONE] Timezone changed:
• From: Asia/Tokyo (UTC+9)
• To: America/New_York (UTC-5)
• Change: -14 hours
• Significant: true

🏠 [TIMEZONE] Returned to home timezone
```

---

### Test 4: Full Adaptation Cycle

This test simulates complete adaptation over time.

1. **Change timezone** to one with 6-hour offset
   - Example: NYC → London (5-6 hours)
2. **Fast-forward through 6 days**:
   - Day 1: 50% → Red progress bar
   - Day 2: 58% → Orange
   - Day 3: 67% → Orange
   - Day 4: 75% → Orange
   - Day 5: 83% → Green
   - Day 6: 92% → Green
   - Day 7+: 100% → Shows "Fully Adapted" message

**Expected Results:**
- ✅ Progress bar gradually fills and changes color
- ✅ Adaptation percentage increases each day
- ✅ Energy scores gradually improve
- ✅ After ~6 days, shows green "Fully Adapted" card
- ✅ Can dismiss the adapted card with X button

---

## Detailed Testing

### Test 5: Expandable Recommendations

1. **While JetLagStatusCard is visible**
2. **Tap the info icon (ⓘ)**

**Expected Results:**
- ✅ Recommendations section expands with animation
- ✅ Shows 5+ tips with emoji icons:
  - 💡 Light exposure timing
  - 🌙 Dark exposure avoidance
  - 🏃 Exercise recommendations
  - 🍽️ Meal timing
  - 😴 Sleep hygiene

**For Eastward Travel (e.g., US → Asia):**
- ✅ "Get bright light in the morning (7-9 AM local time)"
- ✅ "Avoid bright light in the evening"

**For Westward Travel (e.g., Asia → US):**
- ✅ "Get bright light in the late afternoon/evening"
- ✅ "Avoid bright light in the early morning"

3. **Tap info icon again**
   - ✅ Recommendations collapse smoothly

---

### Test 6: Energy Score Adjustment Verification

1. **Note your energy score at 10 AM** (e.g., 5.0)
2. **Change timezone** to one with 10+ hour offset
3. **Check energy score at same time**

**Expected Results:**
- ✅ Energy score reduced to ~50% of original
  - Original: 5.0 → Adjusted: 2.5
  - Original: 4.0 → Adjusted: 2.0
- ✅ Energy Evolution Chart reflects lower scores across all hours
- ✅ HabitatHeroCard shows lower energy percentage

**Debug Console (check for each hour):**
```
✈️ [JET_LAG] Hour 10: Base score 5.0 → Adjusted 2.5 (multiplier: 0.50)
✈️ [JET_LAG] Hour 11: Base score 5.2 → Adjusted 2.6 (multiplier: 0.50)
```

---

### Test 7: Chart Real-Time Updates

1. **With JetLagStatusCard visible**
2. **Observe Energy Evolution Chart**
3. **Wait for new hour to start** (e.g., 10:59 → 11:00)

**Expected Results:**
- ✅ Chart updates with new hour's score
- ✅ New score reflects jet lag adjustment
- ✅ Chart smoothly animates to new data point

**Debug Console:**
```
🌍 [TIMEZONE] Hour changed from 10 to 11 in timezone Asia/Tokyo
🌍 [TIMEZONE] EnergyEvolutionChart: Timezone changed, reloading data
✈️ [JET_LAG] EnergyEvolutionChart: Energy calculation refresh requested
```

---

### Test 8: Small Timezone Changes (< 2 hours)

1. **Change timezone** to one with only 1-hour difference
   - Example: NYC (EST) → Toronto (EST) - 0 hours
   - Example: London → Paris - 1 hour

**Expected Results:**
- ✅ Timezone change detected but NOT treated as significant
- ✅ NO JetLagStatusCard appears
- ✅ NO jet lag adjustment applied
- ✅ Energy scores remain at 100%

**Debug Console:**
```
🌍 [TIMEZONE] Timezone changed:
• From: Europe/London (UTC+0)
• To: Europe/Paris (UTC+1)
• Change: 1 hours
• Significant: false
```

---

### Test 9: Automatic Detection (Real World)

This test simulates actual travel where iOS automatically detects timezone.

1. **Enable automatic timezone**:
   - Settings → General → Date & Time
   - Turn ON "Set Automatically"

2. **Simulate travel** (choose one method):
   
   **Method A: If you have access to VPN**:
   - Connect to VPN server in different timezone
   - iOS may automatically update timezone
   
   **Method B: Using Location Simulation (Xcode)**:
   - Run app in simulator
   - Debug → Simulate Location → Select different city
   - Note: Simulator timezone doesn't change, but location does
   
   **Method C: Actual Travel** (most accurate):
   - When you travel internationally
   - iOS will automatically detect new timezone
   - App should respond immediately

**Expected Results:**
- ✅ Within 5 minutes of timezone change, app detects it
- ✅ All behaviors from Test 1 occur automatically
- ✅ No manual intervention needed

---

## Edge Cases

### Test 10: Multiple Timezone Changes

1. **Start in timezone A** (e.g., New York)
2. **Change to timezone B** (e.g., Tokyo - 14h ahead)
   - Observe JetLagStatusCard appears
3. **Immediately change to timezone C** (e.g., London - 5h ahead of NY)

**Expected Results:**
- ✅ First change detected and card shows 14h offset
- ✅ Second change updates card to show 5h offset
- ✅ Adaptation progress resets to Day 1
- ✅ Energy adjustment changes from 14h offset to 5h offset

---

### Test 11: International Date Line Crossing

1. **Change from timezone west of IDL to east**
   - Example: Hawaii (UTC-10) → New Zealand (UTC+12)
   - This is a 22-hour jump forward

**Expected Results:**
- ✅ Detected as 22-hour change (or -2 hour, depending on calculation)
- ✅ JetLagStatusCard shows appropriate offset
- ✅ Expected adaptation time: ~22 days (if 22h) or ~2 days (if 2h)

---

### Test 12: Dismissing Adaptation Message

1. **Complete adaptation** (fast-forward 7+ days with 7h offset)
2. **Green "Fully Adapted" card appears**
3. **Tap the X button**

**Expected Results:**
- ✅ Card disappears with animation
- ✅ Travel state changes to `.home`
- ✅ Card doesn't reappear on next app launch
- ✅ Energy scores remain at 100%

---

## Visual Verification Checklist

### JetLagStatusCard Appearance

**Header:**
- ✈️ Airplane icon (blue)
- "Jet Lag Adjustment" title
- "Day X • Yh timezone change" subtitle
- Info button (ⓘ) or up chevron when expanded

**Progress Bar:**
- Gray background
- Colored fill based on progress:
  - < 60%: Red
  - 60-80%: Orange
  - > 80%: Green
- Percentage label aligned right
- Smooth animation when updating

**Energy Impact Notice:**
- ⚡ Bolt icon (orange)
- "Your energy levels are adjusted for jet lag" text (gray)

**Recommendations (when expanded):**
- Divider line
- "Recovery Tips" header
- 5 bullet points with icons
- Proper text wrapping

**Card Styling:**
- White background (system background)
- Rounded corners (16px)
- Subtle shadow
- Padding: 16px all sides
- Horizontal margins: 16px

---

## Performance Verification

### Test 13: Background Detection

1. **Change timezone** while app is backgrounded
2. **Wait 1-5 minutes**
3. **Bring app to foreground**

**Expected Results:**
- ✅ Timezone change detected immediately or within 5 min
- ✅ Card appears on return to foreground
- ✅ No lag or delay in UI updates

---

### Test 14: Cold Start

1. **Change timezone**
2. **Force quit the app** (swipe up from app switcher)
3. **Wait 1 minute**
4. **Relaunch app**

**Expected Results:**
- ✅ Travel state persisted and restored
- ✅ JetLagStatusCard appears immediately on home screen
- ✅ Progress reflects time since last update
- ✅ Recommendations still available

---

## Debug Console Filters

To monitor timezone operations in Xcode console:

```
# All timezone events
🌍 [TIMEZONE]

# Jet lag calculations
✈️ [JET_LAG]

# Daily updates
📅 [TIME]

# Home timezone operations
🏠 [TIMEZONE]

# Combined filter
[TIMEZONE]|[JET_LAG]
```

---

## Known Limitations to Test

1. **No notification on very first timezone change detection**
   - App needs to be initialized first
   - Second change onwards should show notifications

2. **5-minute detection window**
   - If app is closed, change is detected on next launch
   - Or within 5 minutes of periodic check

3. **Progress updates only at midnight local time**
   - Daily progression happens at day boundary
   - Manual date change triggers update immediately

---

## Real World Validation

### Your China Experience Test

This is the most important test - replicating your exact experience:

1. **Start in your home timezone** (verify app is working normally)
2. **Note your current energy scores** (screenshot)
3. **Change to Asia/Shanghai timezone** (+8 or +13 hours depending on your location)
4. **Verify JetLagStatusCard appears**
5. **Check energy scores are reduced** (should be ~50% of original)
6. **Tap recommendations** and verify they make sense for eastward travel
7. **Fast-forward 3-4 days** to see progression
8. **Verify energy scores gradually improve**

**Success Criteria:**
- ✅ Energy profiles adjust to China time
- ✅ Scores reflect jet lag impact
- ✅ Daily improvements tracked
- ✅ Recommendations appropriate for your situation

---

## Troubleshooting

### Issue: Card doesn't appear

**Possible Causes:**
1. Timezone change < 2 hours (by design, not treated as significant)
2. App not initialized (force quit and relaunch)
3. TimezoneManager not started (check console for initialization log)

**Check:**
```
🌍 [TIMEZONE] TimezoneManager initialized - Home: ..., Current: ...
```

---

### Issue: Energy scores not adjusted

**Check:**
1. JetLagStatusCard is visible (confirms travel mode active)
2. Debug console shows multiplier being applied:
   ```
   ✈️ [JET_LAG] Hour 10: Base score 5.0 → Adjusted 2.5 (multiplier: 0.50)
   ```
3. Cache might need clearing - wait for next hour transition

---

### Issue: Progress doesn't update daily

**Check:**
1. Device date changed past midnight
2. TimeUpdateService running (minute timer active)
3. Console shows day change detection:
   ```
   📅 [TIME] Day changed, triggering daily updates
   ```

---

## Success Metrics

After completing all tests, you should see:

✅ **Automatic Detection**: Timezone changes detected within 5 minutes
✅ **Visual Feedback**: JetLagStatusCard appears and updates appropriately
✅ **Energy Adjustment**: Scores reduced to 50-100% based on adaptation
✅ **Daily Progression**: Progress bar and percentage update each day
✅ **Recommendations**: Contextual tips provided based on travel direction
✅ **Real-time Updates**: Charts and scores refresh on timezone change
✅ **Persistence**: Travel state survives app restart
✅ **Return Home**: Automatic detection when returning to home timezone

---

## Next Steps

After testing:

1. **Report any issues** found during testing
2. **Provide feedback** on UX and recommendations
3. **Test in real travel scenario** when opportunity arises
4. **Consider enhancements** based on actual usage

The implementation is complete and ready for real-world testing!
