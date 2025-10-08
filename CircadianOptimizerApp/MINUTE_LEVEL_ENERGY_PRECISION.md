# Minute-Level Energy Precision Documentation

**Date**: October 7, 2025
**Feature**: Interpolated Energy Scoring for Minute-Granular Predictions
**Status**: ✅ Implemented (Available via new API methods)

---

## 📊 Overview

**Minute-Level Energy Precision** provides more granular energy predictions by interpolating between hourly energy scores. Instead of reporting "14:00 = Medium Energy", the system can now report "14:37 = Medium-High Energy" by calculating the exact energy at that specific minute.

### Before vs After

| Before (Hour-Level) | After (Minute-Level) |
|---------------------|----------------------|
| 14:00 → Score: 4.2 | 14:00 → Score: 4.2 |
| 14:15 → Score: 4.2 (same) | 14:15 → Score: 4.45 (interpolated) |
| 14:30 → Score: 4.2 (same) | 14:30 → Score: 4.7 (interpolated) |
| 14:45 → Score: 4.2 (same) | 14:45 → Score: 4.95 (interpolated) |
| 15:00 → Score: 5.2 | 15:00 → Score: 5.2 |

**Result**: Energy changes smoothly throughout the hour instead of jumping at hour boundaries.

---

## 🎯 Why Minute-Level Precision?

### 1. **User Perception**
- Users notice energy changes within the hour, not just at exact hour marks
- At 2:45 PM, you're closer to 3:00 PM energy than 2:00 PM energy
- Gradual transitions feel more natural and accurate

### 2. **Real-World Scenarios**
- **Meetings that start at 2:30 PM** should use 2:30 energy, not 2:00 energy
- **Focus blocks starting at odd times** (e.g., 14:17) get precise energy predictions
- **Smart suggestions** can rank activities by exact start time, not rounded hour

### 3. **Circadian Science**
- Energy levels change gradually, not in discrete hourly jumps
- Circadian rhythms follow smooth sinusoidal patterns
- Linear interpolation approximates this continuous change accurately

---

## 🔧 Technical Implementation

### API Methods Added

#### 1. General Energy (Minute-Level)
```swift
func getUserEnergyScore(at time: Date) -> Double
```

**Example**:
```swift
let energyScore = energyScoringEngine.getUserEnergyScore(at: Date())
// Returns interpolated score for current exact time (e.g., 14:37)
```

#### 2. Activity-Specific Energy (Minute-Level)
```swift
func getUserActivityEnergyScore(for activityType: FocusBlockManager.FocusBlockType, at time: Date) -> Double
```

**Example**:
```swift
let deepWorkScore = energyScoringEngine.getUserActivityEnergyScore(
    for: .deepWork,
    at: Date()
)
// Returns interpolated deep work energy for exact current time
```

### How Interpolation Works

**Algorithm**: Linear interpolation between adjacent hours

```swift
// Example: Calculate energy at 14:37
let hour = 14           // Current hour
let minute = 37         // Current minute
let minuteFraction = 37 / 60.0 = 0.617  // Position in hour

// Get boundary scores
let score_14_00 = 4.2   // Energy at 14:00
let score_15_00 = 5.2   // Energy at 15:00

// Interpolate
let interpolatedScore = 4.2 + (5.2 - 4.2) × 0.617
                      = 4.2 + (1.0 × 0.617)
                      = 4.817  // ✅ Energy at 14:37
```

**Visualization**:
```
Energy
  ^
5.2|                    ●  15:00
   |                  /
   |                /
   |              /
4.8|            ★  14:37 (interpolated)
   |          /
   |        /
4.2|      ●  14:00
   |
   +-----|-----|-----|-----> Time
       14:00 14:30 15:00
```

---

## 🔗 Integration with Feedback Mechanism

### How Feedback Works (Unchanged)

1. **User completes focus block** at 14:37-15:07 (30 minutes)
2. **User submits feedback**: "Energy was 5/5"
3. **System stores feedback**: Hourly bucket `14:00 → 5.0` (rounded to hour)
4. **Energy profile updates**: Blends feedback into hour 14's profile

### Why Minute-Level Doesn't Change Feedback

**Feedback is intentionally stored at hour-level because**:

1. **Cognitive Limitation**: Users can't accurately distinguish energy at 14:37 vs 14:42
   - "My energy was 5/5 at this hour" is reliable
   - "My energy was 5/5 at 14:37 specifically" is unreliable (false precision)

2. **Sample Size**: Circadian patterns are hourly, not minutely
   - TCM phases span 2 hours (e.g., 9-11 AM = Spleen)
   - Energy waves follow ultradian rhythms (90-120 min cycles)
   - Collecting 1440 data points/day (per minute) is overkill

3. **Statistical Stability**: Hour-level aggregation reduces noise
   - 20 samples at hour 14 → reliable average
   - 1 sample at minute 14:37 → noisy, unreliable

### How They Work Together

```
┌─────────────────────────────────────────────────────────────┐
│                    FEEDBACK COLLECTION                       │
│  (Hour-Level: Coarse but Reliable)                          │
│                                                              │
│  User completes block 14:37-15:07 → Feedback: 5/5           │
│  Stored as: Hour 14 = 5.0, Hour 15 = 5.0                    │
│                                                              │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│                  ENERGY CALCULATION                          │
│  (Hour-Level: Foundational Scores)                          │
│                                                              │
│  Base Score Calculation:                                    │
│  • TCM baseline (hour-level)                                │
│  • Onboarding preferences (hour-level)                      │
│  • Sleep debt adjustment (hour-level)                       │
│  • User feedback blending (hour-level)                      │
│                                                              │
│  Result: 24 hourly scores (0:00, 1:00, ..., 23:00)          │
│                                                              │
└──────────────────┬──────────────────────────────────────────┘
                   │
                   ▼
┌─────────────────────────────────────────────────────────────┐
│                   INTERPOLATION LAYER                        │
│  (Minute-Level: UI Presentation)                            │
│                                                              │
│  For UI display at exact times:                             │
│  • Smart Creator shows suggestion at 14:37                  │
│  • Calculate: score = interpolate(14:00, 15:00, minute=37)  │
│  • Display: "Medium-High Energy (4.8/6)"                    │
│                                                              │
│  Benefits:                                                   │
│  • Smooth transitions in UI                                 │
│  • Precise timing for suggestions                           │
│  • Better user perception of accuracy                       │
│                                                              │
└─────────────────────────────────────────────────────────────┘
```

### Key Insight

**Feedback stays hour-level (data collection)**
↓
**Calculation uses hour-level (algorithmic core)**
↓
**Display uses minute-level (UI presentation)**

This separation ensures:
- ✅ **Reliable data**: Hour-level feedback is cognitively accurate
- ✅ **Efficient storage**: 24 data points/day instead of 1440
- ✅ **Smooth UX**: Interpolation makes UI feel responsive and precise

---

## 📍 Current Adoption Status

### ✅ Implemented (Available)
- `getUserEnergyScore(at: Date)` method in EnergyScoringEngine
- `getUserActivityEnergyScore(for:at:)` method in EnergyScoringEngine
- Comprehensive documentation and examples

### ⏳ Not Yet Adopted (Backward Compatible)
The new methods exist but are **not yet used** by default. The app still uses hour-level methods:

**Files Still Using Hour-Level**:
1. `TCMClockComponents.swift` - Hour circle colors
2. `ScheduleItemView.swift` - Schedule item energy display
3. `SmartFocusBlockCreator.swift` - Suggestion scoring
4. `EnergyInsightsView.swift` - Analytics charts
5. `FocusBlockSuggestionCard.swift` - Suggestion cards
6. `SmartActionsSection.swift` - Home view suggestions

### 🚀 Migration Path

**Phase 1: High-Priority UI** (Recommended First)
```swift
// TCMClockComponents.swift - Real-time clock pointer
// Before:
let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)

// After:
let energyScore = energyScoringEngine.getUserEnergyScore(at: Date())
```

**Phase 2: Smart Suggestions**
```swift
// SmartFocusBlockCreator.swift - Exact-time scoring
// Before:
let score = calculateEnergyScore(for: .deepWork, at: hour, ...)

// After:
let score = energyScoringEngine.getUserActivityEnergyScore(
    for: .deepWork,
    at: suggestion.startTime  // Use exact start time, not rounded hour
)
```

**Phase 3: Schedule Items**
```swift
// ScheduleItemView.swift - Display energy at exact block start time
// Before:
let hour = Calendar.current.component(.hour, from: item.startTime)
let energyScore = focusBlockManager.getUserEnergyScore(for: hour)

// After:
let energyScore = energyScoringEngine.getUserEnergyScore(at: item.startTime)
```

---

## ⚠️ Important Notes

### 1. Backward Compatibility
The original hour-level methods still exist and work:
```swift
func getUserEnergyScore(for hour: Int) -> Double  // ✅ Still available
```

No breaking changes - you can migrate gradually.

### 2. Performance
- **No additional API calls**: Interpolation uses existing hourly calculations
- **Negligible overhead**: Simple arithmetic (1 addition, 1 multiplication)
- **Cache-friendly**: Hour-level cache still works

### 3. Accuracy Trade-offs
- **Best for**: Energy changes gradually (circadian patterns)
- **Limitation**: Won't capture sudden energy spikes (e.g., coffee at 14:23)
- **Acceptable**: Users don't expect minute-perfect predictions

---

## 🎓 Example Use Cases

### Use Case 1: Smart Suggestions at 14:37
**Without Interpolation**:
```
Deep Work suggestion at 14:37
Energy: 4.2/6 (Medium)  ← Uses 14:00 score
```

**With Interpolation**:
```
Deep Work suggestion at 14:37
Energy: 4.8/6 (Medium-High)  ← Uses exact 14:37 score
```

**Impact**: More accurate ranking of suggestions by exact start time.

---

### Use Case 2: Focus Block Starting at 14:15
**Without Interpolation**:
```
Block: 14:15-15:15 Deep Work
Expected Energy: 4.2/6  ← Hour 14 score
Actual Energy: User reports 5/5
Prediction Error: Large (user feels misled)
```

**With Interpolation**:
```
Block: 14:15-15:15 Deep Work
Expected Energy: 4.45/6  ← Interpolated 14:15 score
Actual Energy: User reports 5/5
Prediction Error: Smaller (feels more accurate)
```

**Impact**: Better user trust in predictions.

---

### Use Case 3: Real-time Energy Clock
**Without Interpolation**:
```
Time: 14:00 → Energy: 4.2 (Medium)
Time: 14:30 → Energy: 4.2 (Medium)  ← Feels static
Time: 14:59 → Energy: 4.2 (Medium)  ← No change
Time: 15:00 → Energy: 5.2 (High)    ← Sudden jump!
```

**With Interpolation**:
```
Time: 14:00 → Energy: 4.2 (Medium)
Time: 14:30 → Energy: 4.7 (Medium-High)  ← Gradual rise
Time: 14:59 → Energy: 5.18 (High)        ← Almost at 15:00
Time: 15:00 → Energy: 5.2 (High)         ← Smooth transition
```

**Impact**: Energy clock feels alive and responsive.

---

## 📊 Summary

| Aspect | Hour-Level | Minute-Level (Interpolated) |
|--------|------------|----------------------------|
| **Feedback Collection** | ✅ Hour buckets | ✅ Hour buckets (unchanged) |
| **Energy Calculation** | ✅ 24 scores/day | ✅ 24 scores/day (unchanged) |
| **UI Display** | Hour boundaries | ✅ Exact minute precision |
| **Storage Overhead** | ~200 bytes/day | ~200 bytes/day (no change) |
| **User Perception** | "Rough estimates" | ✅ "Accurate predictions" |
| **Circadian Accuracy** | Good | ✅ Excellent |
| **Adoption Required?** | N/A | ⏳ Optional (backward compatible) |

---

## ✅ Conclusion

**Minute-Level Energy Precision** is a **UI enhancement layer** that:
- ✅ Doesn't change feedback collection (still hour-level)
- ✅ Doesn't change energy calculations (still hour-level internally)
- ✅ Adds smooth interpolation for display purposes
- ✅ Provides better UX with no data overhead
- ✅ Is backward compatible (gradual migration possible)

**Next Step**: Adopt the new `getUserEnergyScore(at:)` methods in high-visibility UI components (TCM clock, smart suggestions, schedule items) to improve perceived accuracy.

---

**Questions? See**: `EnergyScoringEngine.swift:90-177` for implementation details.
