# FAB Optimal Time Window Algorithm Review

This document reviews the data inputs and algorithms used by each FAB (Floating Action Button) to determine optimal time windows displayed on the timeline bars.

---

## Overview

Each FAB uses a multi-step algorithm:
1. **Base Time-Based Windows**: Initial windows based on circadian rhythms and user preferences
2. **Energy-Based Refinement** (optional): Filters windows based on predicted energy scores
3. **Focus Block Context Adjustments**: Modifies windows based on scheduled focus blocks

---

## 1. ☕ Coffee FAB (Adenosine Blocking)

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `EnergyScoringEngine.getCaffeineWindow()` - Returns window from `wakeTime + 1.5 hours` to `wakeTime + 8 hours`
- `EnergyScoringEngine.getUserEnergyScoreForFuture()` - Future energy score predictions (for refinement)
- `AppStateStore.shared.energyState.currentEnergyScore` - Current mitochondrial energy score
- `AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown` - Energy pillar breakdown
- `AppStateStore.shared.energyState.cachedScientificBreakdown` - Scientific pillar breakdown (for Neural Spark %)
- `EnergyScientificLogic.calculatePillarPercentages()` - Calculates Neural Spark percentage (0-100%)
- `HomeostaticPressureCalculator.calculatePressure()` - Sleep pressure calculation (adenosine pressure)
- `HealthKitManager.shared.sleepDebtHours` - Sleep debt for pressure calculation
- `scheduledFocusBlocks` - Scheduled focus blocks (for context adjustments)

### Algorithm:

**Step 1: Base Window Calculation**
```swift
// From EnergyScoringEngine.getCaffeineWindow()
caffeineStart = wakeTime + 90 minutes  // Avoids blunting CAR, lets adenosine clear naturally
caffeineEnd = wakeTime + 8 hours
```

**Step 2: Enhanced Energy-Based Refinement** ✅ (Enabled)
- Uses energy threshold: **3.0** (lowered from 3.5 for higher ROI)
- **NEW: Sleep Pressure Check** - Coffee optimal when sleep pressure > 0.4 (high adenosine pressure)
- **NEW: Adenosine "Gap" Logic** - Suggests coffee 90-150 minutes before scheduled focus blocks to "shield" from upcoming fatigue
- **✅ NEW: Neural Spark Check** - Coffee optimal when Neural Spark % < 35% (low dopamine/motivation)
- For each hour in base window:
  - Get energy score using `getUserEnergyScoreForFuture()` or current score
  - Get Neural Spark percentage: `EnergyScientificLogic.calculatePillarPercentages(breakdown).sparkPercentage`
  - Calculate sleep pressure: `HomeostaticPressureCalculator.calculatePressure(hoursAwake, sleepDebt)`
  - Check adenosine gap: If focus block is 1.5-2.5 hours away, suggest coffee now
  - Coffee is optimal if: **(energy < 3.0) OR (sleep pressure > 0.4) OR (adenosine gap exists) OR (spark < 35%)**

**Step 3: Focus Block Context Adjustments**
- Adds pre-focus caffeine windows: **90-45 minutes before** each scheduled focus block
- Only adds if window doesn't overlap with existing windows

**Scientific Rationale:**
- Wake + 90m: Excellent - avoids blunting Cortisol Awakening Response (CAR) and lets adenosine clear naturally
- Energy < 3.0: Smart trigger - caffeine most effective when adenosine pressure is building (low energy)
- **✅ NEURAL SPARK**: Coffee can boost Neural Spark (dopamine/motivation) when it's low (< 35%), making it valuable for motivation recovery
- Sleep Pressure > 0.4: Indicates high adenosine accumulation, making caffeine more valuable
- Adenosine Gap: Proactive timing to prevent fatigue during scheduled focus work

**Location**: `FABTimelineBar.swift` lines 816-821, 430-536, 587-633

---

## 2. 💧 Water/Hydration FAB (Metabolic Efficiency)

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `UserPreferencesManager.shared.sleepTime` - User's sleep time
- `CoffeeManager.shared.getCoffeeLogs()` - Coffee logs for post-caffeine hydration windows
- `scheduledFocusBlocks` - Scheduled focus blocks (for context adjustments)

### Algorithm:

**Step 1: Base Window Calculation**
```swift
// Three hydration windows:
1. Morning Bolus: wakeTime to wakeTime + 0.5 hours (30 minutes)
   // Critical for metabolic efficiency after sleep dehydration
   
2. All-Day Window: wakeTime + 0.5 hours to sleepTime - 2.0 hours
   // Continuous hydration throughout day
   
3. Post-Caffeine Windows: Dynamic - 15-30 minutes after each coffee log
   // Prevents diuretic efficiency drop from caffeine
```

**Step 2: Energy-Based Refinement** ❌ (Disabled)
- Hydration should be consistent throughout day, not energy-dependent

**Step 3: Focus Block Context Adjustments**
- Adds pre-focus hydration windows: **30-10 minutes before** each scheduled focus block
- Only adds if window doesn't overlap with existing windows

**Scientific Rationale:**
- Morning Bolus: Rehydrating immediately after sleep (when most dehydrated) is a high-leverage habit for metabolic efficiency
- Post-Caffeine: Caffeine is a mild diuretic; pairing with water prevents efficiency drop
- Pre-Focus: Mild dehydration impairs cognitive performance

**Location**: `FABTimelineBar.swift` lines 806-830, 540-604

---

## 3. 🍽️ Meals/IF FAB

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `UserPreferencesManager.shared.sleepTime` - User's sleep time
- `IntermittentFastingManager.shared.isActive` - IF status
- `IntermittentFastingManager.shared.eatingWindowStart` - IF eating window start (if active)
- `IntermittentFastingManager.shared.eatingWindowEnd` - IF eating window end (if active)
- `MealTimingManager.shared.calculateMealTimes()` - Standard meal timing
- `EnergyScoringEngine.getUserEnergyScoreForFuture()` - Future energy score predictions (for refinement)
- `scheduledFocusBlocks` - Scheduled focus blocks (for context adjustments)

### Algorithm:

**Step 1: Base Window Calculation**

**If IF is Active:**
- Uses `IntermittentFastingManager` eating window
- If eating window ≤ 4 hours: Single meal window
- If eating window > 4 hours: Creates 2 meal windows within eating period
  - First meal: Start of eating window + 1.5 hours
  - Second meal: 60% through eating window + 1.5 hours

**If IF is NOT Active:**
- Uses `MealTimingManager.calculateMealTimes()`:
  - **Breakfast**: `wakeTime + 1 hour` to `wakeTime + 2 hours` (or user's preferred meal start time)
  - **Lunch**: `breakfastStart + 4.5 hours` to `breakfastStart + 5.5 hours`
  - **Dinner**: `sleepTime - 4 hours` to `sleepTime - 3 hours`

**Step 2: Energy-Based Refinement** ✅ (Enabled)
- Uses energy threshold: **2.5** (meals optimal when energy is 2.5-3.5)
- For each hour in base window:
  - Get energy score
  - If energy >= 2.5 && energy <= 3.5: Include hour in refined window
  - Otherwise: Exclude hour from refined window

**Step 3: Focus Block Context Adjustments**
- **Removes** meal windows that are **60-90 minutes before** scheduled focus blocks
- Prevents heavy meals before focus work

**Location**: `FABTimelineBar.swift` lines 812-814, 868-934, 540-604

---

## 4. 💪 Exercise FAB (Dopamine & Cortisol)

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `EnergyScoringEngine.getUserEnergyScoreForFuture()` - Future energy score predictions (for refinement)
- `AppStateStore.shared.energyState.cachedScientificBreakdown` - Scientific pillar breakdown (for Neural Spark %)
- `EnergyScientificLogic.calculatePillarPercentages()` - Calculates Neural Spark percentage (0-100%)
- `scheduledFocusBlocks` - Scheduled focus blocks (for context adjustments)

### Algorithm:

**Step 1: Base Window Calculation**
```swift
// Dual peak system
Morning Window:
  start = wakeTime + 2 hours (cortisol peak)
  end = wakeTime + 4 hours

Afternoon Window:
  start = wakeTime + 8 hours (body temperature peak)
  end = wakeTime + 10 hours
```

**Step 2: Energy-Based Refinement** ✅ (Enabled with Spark Effect)
- Uses energy threshold: **3.0** (looser than 4.0 - exercise creates energy/Spark effect)
- **✅ NEW: Neural Spark Check** - Exercise optimal when Neural Spark % < 35% (low dopamine/motivation)
- **Spark Effect Logic**: When energy > 3.0 OR spark < 35%, exercise can help boost energy and motivation
- For each hour in base window:
  - Get energy score
  - Get Neural Spark percentage: `EnergyScientificLogic.calculatePillarPercentages(breakdown).sparkPercentage`
  - If energy > 3.0 OR spark < 35%: Include hour in refined window (exercise can help boost energy/spark)
  - Otherwise: Exclude hour from refined window
- **Rationale**: Exercise creates energy and boosts Neural Spark (dopamine/BDNF), so we show exercise when it can help boost moderate-low energy or low motivation

**Step 3: Focus Block Context Adjustments**
- **Removes** exercise windows that **overlap** with scheduled focus blocks
- Prevents exercise conflicts with focus work

**Scientific Rationale:**
- **Windows**: Wake + 2-4h coincides with cortisol peak. Wake + 8-10h (approx 4-6 PM) coincides with body temperature peak, optimal for physical performance and injury prevention
- **Energy > 3.0**: Exercise creates energy (Spark effect), so we use a looser filter to show exercise when it can help boost moderate-low energy
- **✅ NEURAL SPARK**: Exercise boosts Neural Spark (dopamine/BDNF) when it's low (< 35%), making it valuable for motivation recovery

**Future Enhancement Consideration:**
- **"Spark" Logic**: Consider inverting or widening logic for Light Exercise (Walking). If Energy < 3.0, a walk is the best intervention to boost it
- **High Intensity**: Keep >= 4.0 threshold for HIIT/Heavy Lifting, as those require high physical baseline
- **Recommendation**: Split Exercise into "Movement" (for low energy recovery) and "Training" (for high energy performance)

**Location**: `FABTimelineBar.swift` lines 823-829, 540-604

---

## 5. 🎯 Focus FAB (The Output)

### Data Inputs:
- `EnergyScoringEngine.getUserEnergyScoreForFuture()` - Future energy score predictions
- `AppStateStore.shared.energyState.currentEnergyScore` - Current mitochondrial energy score
- `AppStateStore.shared.energyState.cachedMitochondrialResult?.pillarBreakdown` - Energy pillar breakdown
- `AppStateStore.shared.energyState.cachedScientificBreakdown` - Scientific pillar breakdown (for Neural Spark %)
- `EnergyScientificLogic.calculatePillarPercentages()` - Calculates Neural Spark percentage (0-100%)
- `SmartRecommendationEngine.calculateActivityMatch()` - Activity match scoring
- `SmartRecommendationEngine.getPersonalizedActivityDemand()` - Activity energy demand
- `UserPreferencesManager.shared.highEnergyActivities` - User's high energy activities from onboarding
- `scheduledFocusBlocks` - Scheduled focus blocks (for ultradian rhythm)

### Algorithm:

**Display Method**: Red gradient bars (same style and transparency as other FABs)

**Optimal Window Algorithm:**
1. **Find Highest Energy Activity**: From user's `highEnergyActivities` (onboarding settings), find the activity with highest energy demand using `getPersonalizedActivityDemand()`
2. **Process each hour** (0-23):
   - **Ultradian Rhythm Respect**: Check if focus block ended within last 90 minutes
     - If yes, enforce recovery gap (skip this hour even if energy is high)
     - This respects 90-minute cycles and replenishes neurotransmitters
   - Get energy score using `getUserEnergyScoreForFuture()` or current score
   - Get Neural Spark percentage: `EnergyScientificLogic.calculatePillarPercentages(breakdown).sparkPercentage`
   - Calculate match score for highest energy activity: `SmartRecommendationEngine.calculateActivityMatch(energyScore, highestEnergyActivityType)`
   - **✅ NEURAL SPARK**: If spark < 35% AND energy > 3.0, show window - focus can boost spark when energy is sufficient
   - **✅ SPARK EFFECT**: When energy is low (< 3.0), also check lighter activities (admin, meetings) that can help boost energy
   - **Show red bar if**: (match > 50% for highest activity) OR (spark < 35% AND energy > 3.0) OR (energy < 3.0 AND lighter activity match > 50%)
   - **Hide bar otherwise**: Close current window
3. **Display**: Red gradient bars with same style and transparency as other FABs (active: 0.7 opacity, inactive: 0.6 opacity)

**Scientific Rationale:**
- **Highest Energy Activity**: Uses user's onboarding settings to determine which activity requires most energy
- **50% Match Threshold**: Ensures energy is sufficient for the most demanding activity
- **✅ NEURAL SPARK**: Focus activities can boost Neural Spark (dopamine/motivation) when it's low (< 35%) AND energy is sufficient (> 3.0), making focus valuable for motivation recovery when the user has enough energy to focus
- **✅ SPARK EFFECT**: When energy is low (< 3.0), lighter activities (admin, meetings) can help boost energy through task completion and dopamine release
- **Ultradian Rhythms**: 90-minute cycles are fundamental to cognitive performance. Enforcing gaps after focus blocks prevents neurotransmitter depletion
- **Red Gradient Bars**: Clearer visual indication than icons, consistent with other FABs

**Location**: `FABTimelineBar.swift` lines 225-436

---

## 6. ☀️ Light Exposure FAB (The Anchor)

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time

### Algorithm:

**Step 1: Base Window Calculation**
```swift
start = wakeTime
end = wakeTime + 2 hours
```

**Step 2: Energy-Based Refinement** ❌ (Disabled)
- Light exposure is about circadian timing, not energy level

**Step 3: Focus Block Context Adjustments** ❌ (None)

**Location**: `FABTimelineBar.swift` lines 843-849

---

## 7. ☘️ Recovery FAB

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `UserPreferencesManager.shared.sleepTime` - User's sleep time
- `EnergyScoringEngine.getUserEnergyScoreForFuture()` - Future energy score predictions (for refinement)
- `scheduledFocusBlocks` - Scheduled focus blocks (for context adjustments)

### Algorithm:

**Step 1: Base Window Calculation**
```swift
// Three recovery windows:
1. Afternoon dip: wakeTime + 6 hours to wakeTime + 7 hours
2. Pre-sleep wind-down: sleepTime - 3 hours to sleepTime - 1 hour
3. Post-intensive work: wakeTime + 10 hours to wakeTime + 11 hours
```

**Step 2: Energy-Based Refinement** ✅ (Enabled)
- Uses energy threshold: **2.0** (recovery optimal when energy < 2.0)
- For each hour in base window:
  - Get energy score
  - If energy < 2.0: Include hour in refined window
  - Otherwise: Exclude hour from refined window

**Step 3: Focus Block Context Adjustments**
- Adds post-focus recovery windows: **30-90 minutes after** each scheduled focus block ends
- Only adds if window doesn't overlap with existing windows

**Location**: `FABTimelineBar.swift` lines 851-853, 936-957, 540-604

---

## 8. 😴 Sleep FAB

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `UserPreferencesManager.shared.sleepTime` - User's sleep time

### Algorithm:

**Step 1: Base Window Calculation**
```swift
start = sleepTime - 1 hour
end = wakeTime + 0.5 hours (30 minutes)
// Handles midnight spanning
```

**Step 2: Energy-Based Refinement** ❌ (Disabled)
- Sleep is about bedtime, not energy level

**Step 3: Focus Block Context Adjustments** ❌ (None)

**Location**: `FABTimelineBar.swift` lines 831-841

---

## 9. 🚶‍♂️ Movement FAB

### Data Inputs:
- `UserPreferencesManager.shared.wakeTime` - User's wake time
- `UserPreferencesManager.shared.sleepTime` - User's sleep time
- `MealTimingManager.shared.calculateMealTimes()` - Meal timing for post-meal windows

### Algorithm:

**Step 1: Base Window Calculation**
```swift
// Post-meal movement windows (30 minutes after each meal):
Breakfast movement: breakfastEnd to breakfastEnd + 0.5 hours
Lunch movement: lunchEnd to lunchEnd + 0.5 hours
Dinner movement: dinnerEnd to dinnerEnd + 0.5 hours
```

**Step 2: Energy-Based Refinement** ❌ (Disabled)
- Movement is about post-meal timing, not energy level

**Step 3: Focus Block Context Adjustments** ❌ (None)

**Location**: `FABTimelineBar.swift` lines 855-857, 959-992

---

## Energy Refinement Details

### Energy Score Calculation:
- **Current hour**: Uses `PerformanceOptimizedUnifiedEnergyService.getEnergyScore(for: hour, energyDisplayMode: true)`
- **Future/Past hours**: Uses `EnergyScoringEngine.getUserEnergyScoreForFuture(hour:currentMitochondrialScore:currentPillarBreakdown:)`

### Energy Thresholds by FAB Type:
| FAB Type | Threshold | Condition | Refinement Enabled |
|----------|-----------|-----------|-------------------|
| Coffee | **3.0** ⬇️ | energy < 3.0 **OR** sleep pressure > 0.4 **OR** adenosine gap | ✅ Yes (Enhanced - Spark effect) |
| Meals | 2.5 | 2.5 <= energy <= 3.5 | ✅ Yes |
| Exercise | **3.0** ⬇️ | energy > 3.0 (looser filter - Spark effect) | ✅ Yes (Spark effect) |
| Recovery | 2.0 | energy < 2.0 | ✅ Yes |
| Focus | 4.5 | match > 50% **OR** (energy < 3.0 AND lighter activity match > 50%) | ✅ Yes (Spark effect) |
| Water | 3.0 | N/A | ❌ No |
| Light | 2.5 | N/A | ❌ No |
| Sleep | 1.5 | N/A | ❌ No |
| Movement | 3.0 | N/A | ❌ No |
| Focus | 4.5 | energy >= 4.5 (for icons) + ultradian rhythm | Special (icons) |

**Note**: Coffee threshold lowered from 3.5 to 3.0 for higher ROI. Now includes sleep pressure and adenosine gap logic.

---

## Focus Block Context Adjustments

The `FocusBlockContextAwareOptimizer` adjusts windows based on scheduled focus blocks:

| FAB Type | Adjustment Type | Details |
|----------|----------------|---------|
| Water | Add windows | 30-10 min before focus blocks |
| Coffee | Add windows | 90-45 min before focus blocks |
| Meals | Remove windows | Remove windows 60-90 min before focus blocks |
| Exercise | Remove windows | Remove windows that overlap with focus blocks |
| Recovery | Add windows | 30-90 min after focus blocks end |
| Light | None | No adjustments |
| Sleep | None | No adjustments |
| Movement | None | No adjustments |
| Focus | None | Uses scheduled blocks for icon priority |

---

## Key Algorithm Files

1. **FABTimelineBar.swift** (lines 777-1000): Base window calculations
2. **FABTimelineBar.swift** (lines 430-536): Energy-based refinement
3. **FABTimelineBar.swift** (lines 257-344): Focus activity icon logic
4. **FocusBlockContextAwareOptimizer.swift**: Focus block context adjustments
5. **EnergyScoringEngine.swift** (lines 1284-1293): Caffeine window calculation
6. **MealTimingManager.swift** (lines 200-292): Meal timing calculations
7. **IntermittentFastingManager**: IF eating window management

---

## Summary

- **Time-based windows** form the foundation for all FABs
- **Energy refinement** is applied to: Coffee (enhanced), Meals, Exercise, Recovery
- **Focus block context** adjusts windows for: Water, Coffee, Meals, Exercise, Recovery
- **Focus FAB** uses a unique icon-based system instead of gradient windows
- All algorithms respect user's wake/sleep times and handle midnight spanning

## Recent Improvements (December 2025)

### ☕ Coffee FAB Enhancements:
- **Lowered threshold** from 3.5 to 3.0 for higher ROI
- **Added sleep pressure check** (> 0.4) - indicates high adenosine pressure
- **Added adenosine "gap" logic** - suggests coffee 90-150 minutes before scheduled focus blocks to shield from upcoming fatigue
- **✅ NEW: Neural Spark check** (< 35%) - coffee can boost low dopamine/motivation

### 💧 Water FAB Enhancements:
- **Added morning hydration window** (Wake to Wake + 30m) - critical for metabolic efficiency after sleep dehydration
- **Added post-caffeine windows** (15-30m after each coffee) - prevents diuretic efficiency drop

### ☀️ Light FAB:
- **Window**: Wake to Wake + 2h (reverted to 2 hours for broader circadian reset window)

### 🎯 Focus FAB Enhancements:
- **Replaced activity icons with red gradient bars** - clearer visual indication, consistent with other FABs
- **Uses highest energy activity from onboarding** - shows optimal windows when match > 50% for user's most demanding activity
- **✅ NEW: Neural Spark check** (< 35% AND energy > 3.0) - focus can boost low dopamine/motivation when energy is sufficient
- **✅ SPARK EFFECT**: When energy < 3.0, also shows windows for lighter activities (admin, meetings) that can help boost energy
- **Added ultradian rhythm respect** - enforces 90-minute recovery gaps after focus blocks to replenish neurotransmitters

### 💪 Exercise FAB Enhancements (Spark Effect):
- **Loosened energy threshold** from 4.0 to 3.0 - exercise creates energy (Spark effect)
- **Shows when energy > 3.0** - allows exercise to help boost moderate-low energy rather than requiring high energy
- **✅ NEW: Neural Spark check** (< 35%) - exercise can boost low dopamine/BDNF, making it valuable for motivation recovery