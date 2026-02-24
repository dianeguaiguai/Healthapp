# Body Clock Jet Lag Model - Scientific Approach

## Why Body Clock > Multiplier

### ❌ Old Approach (Multiplier - WRONG)
```
Beijing 10 AM: Base score 5.0 × 50% = 2.5
→ Implies you have "reduced energy"
```

**Problem:** This doesn't reflect reality. At 10 AM Beijing time, you don't have "half your normal energy" - you have **the energy your body would have at 9 PM** (when it's exhausted and ready for bed).

### ✅ New Approach (Body Clock Shift - CORRECT)
```
Beijing 10 AM = NYC 9 PM (body time)
→ Use energy score for 9 PM (low, sleepy)
→ Gradually blend to 10 AM energy over 13 days
```

**Why this works:** Jet lag is a **circadian rhythm shift**, not energy reduction. Your body's 24-hour cycle is still running on home time.

---

## How It Works

### Example: NYC → Beijing (13 hours ahead)

#### Day 1 - Just Arrived
```
Local time: 10:00 AM Beijing
Body clock time: 9:00 PM NYC (previous day)

Energy calculation:
- Body clock score (9 PM): 2.0/6.0 (tired, ready for bed)
- Local time score (10 AM): 5.0/6.0 (peak energy)
- Adaptation: 0% (100% on body clock, 0% on local time)

Final score: (1.0 × 2.0) + (0.0 × 5.0) = 2.0

You feel: Exhausted at 10 AM, want to sleep
```

#### Day 7 - Half Adapted
```
Local time: 10:00 AM Beijing
Body clock time: 9:00 PM NYC (previous day)
Adaptation: 54% (46% body clock, 54% local time)

Energy calculation:
- Body clock score (9 PM): 2.0/6.0
- Local time score (10 AM): 5.0/6.0
- Blend: (0.46 × 2.0) + (0.54 × 5.0) = 3.62

You feel: Significantly better, but still not 100%
```

#### Day 13 - Fully Adapted
```
Local time: 10:00 AM Beijing
Body clock time: 9:00 PM NYC (previous day) - but irrelevant now
Adaptation: 100% (0% body clock, 100% local time)

Energy calculation:
- Body clock score (9 PM): 2.0/6.0 (ignored)
- Local time score (10 AM): 5.0/6.0
- Blend: (0.0 × 2.0) + (1.0 × 5.0) = 5.0

You feel: Normal 10 AM energy, fully adapted
```

---

## Real-World Pattern Simulation

### The Midnight Problem

**Scenario:** It's 2 AM Beijing time (1 PM previous day NYC body time)

#### Day 1 - Can't Sleep
```
Local time: 2:00 AM (should be sleeping)
Body clock: 1:00 PM (peak energy time!)

- Body clock score (1 PM): 5.5/6.0 (wide awake, alert)
- Local time score (2 AM): 0.5/6.0 (deep sleep)
- Adaptation: 0%
- Final: 5.5

Result: Wide awake at 2 AM, can't sleep (classic jet lag)
```

#### Day 1 - Exhausted at Noon
```
Local time: 12:00 PM (lunch time, should be alert)
Body clock: 11:00 PM (bedtime!)

- Body clock score (11 PM): 1.5/6.0 (very tired)
- Local time score (12 PM): 5.0/6.0 (lunch energy)
- Adaptation: 0%
- Final: 1.5

Result: Falling asleep during lunch meeting
```

This is **exactly what you experienced in China** - energy at the wrong times.

---

## Adaptation Timeline Visualization

### NYC → Beijing (13 hours ahead)

| Time | Day 1 | Day 4 | Day 7 | Day 10 | Day 13 |
|------|-------|-------|-------|--------|--------|
| 6 AM Beijing | 😴 5 PM (tired) | 🟡 Improving | 🟢 Getting there | ✅ Almost | ✅ Normal |
| 12 PM Beijing | 😴 11 PM (bed) | 🟡 Still tough | 🟢 Better | ✅ Good | ✅ Normal |
| 6 PM Beijing | 😫 5 AM (alert!) | 🟡 Less wired | 🟢 Calmer | ✅ Good | ✅ Normal |
| 12 AM Beijing | 🚨 11 AM (awake!) | 🟡 Struggling | 🟢 Drowsy | ✅ Sleepy | ✅ Asleep |

**Legend:**
- 😴😫🚨 = Severe misalignment (0-30% adapted)
- 🟡 = Moderate misalignment (30-70% adapted)
- 🟢 = Minor misalignment (70-90% adapted)
- ✅ = Fully adapted (90-100%)

---

## Energy Chart Patterns

### Before Adaptation (Day 1)

```
Body Clock Energy Curve (NYC time):
6 AM: ████░░ (4.0) ← Wake up
12 PM: █████░ (5.0) ← Peak
6 PM: ███░░░ (3.0) ← Declining
12 AM: █░░░░░ (1.0) ← Sleep

Beijing Local Time Translation:
6 AM = 7 PM NYC → Show 3.0 (declining)
12 PM = 1 AM NYC → Show 0.5 (deep sleep)
6 PM = 7 AM NYC → Show 4.0 (waking up)
12 AM = 1 PM NYC → Show 5.5 (peak!)
```

**Result:** Energy curve is completely inverted - high at night, low during day.

### After Full Adaptation (Day 13+)

```
Beijing Local Time (fully adapted):
6 AM: ████░░ (4.0) ← Wake up normally
12 PM: █████░ (5.0) ← Peak energy
6 PM: ███░░░ (3.0) ← Declining
12 AM: █░░░░░ (1.0) ← Sleep time

Body clock has fully shifted to Beijing time
```

**Result:** Normal energy curve aligned with local time.

---

## Implementation Details

### Core Calculation

```swift
// Get current local time and body clock time
let localHour = 10 // 10 AM Beijing
let bodyClockHour = 21 // 9 PM NYC (10 - 13 = -3 → 21)

// Calculate energy for each
let bodyClockScore = getEnergyScore(for: bodyClockHour) // 2.0
let localTimeScore = getEnergyScore(for: localHour) // 5.0

// Blend based on adaptation progress
let adaptationProgress = 0.54 // Day 7
let weight_body = 1.0 - adaptationProgress // 0.46
let weight_local = adaptationProgress // 0.54

let finalScore = (weight_body * bodyClockScore) + (weight_local * localTimeScore)
// = (0.46 × 2.0) + (0.54 × 5.0)
// = 0.92 + 2.70
// = 3.62
```

### Adaptation Formula

```swift
// ~1 day per hour of timezone change
let totalOffsetHours = 13
let totalAdaptationDays = 13 * 1.0 = 13 days
let currentDay = 7

let adaptationProgress = min(1.0, currentDay / totalAdaptationDays)
// = 7 / 13 = 0.538 ≈ 54%
```

---

## Why This Is More Accurate

### ✅ Matches Real Experience

**What you actually feel with jet lag:**
- ❌ NOT "I have 50% less energy all day"
- ✅ "I'm wide awake at 2 AM and exhausted at noon"

### ✅ Explains Classic Symptoms

**Jet Lag Symptoms:**
- Insomnia at local bedtime → Body clock says "it's afternoon!"
- Fatigue during day → Body clock says "it's nighttime!"
- Hunger at wrong times → Body clock says "lunchtime!" at 3 AM
- Digestive issues → Eating when body expects sleep

All explained by **circadian rhythm shift**, not energy reduction.

### ✅ Provides Better Recommendations

**Multiplier model:**
- "You have less energy, rest more"
- Doesn't explain when to get light, exercise, eat

**Body clock model:**
- "Your rhythm is shifted 13 hours, here's how to shift it faster"
- Specific light exposure timing (advance vs. delay)
- Meal timing to entrain new rhythm
- Exercise timing based on phase shift direction

---

## Light Exposure Strategy

### Traveling East (NYC → Beijing)

**Goal:** Advance your circadian clock (wake earlier)

**Day 1-3:**
```
6-9 AM Beijing: ☀️☀️☀️ BRIGHT LIGHT (force advance)
9 PM+ Beijing: 🌙 Dark, no screens (allow melatonin)
```

**Why:**
- Morning light advances your clock
- You need to shift 13 hours forward (wake earlier)
- Avoid evening light which would delay you

### Traveling West (Beijing → NYC)

**Goal:** Delay your circadian clock (stay up later)

**Day 1-3:**
```
Before 8 AM NYC: 🌙 Stay dark (no light)
5-8 PM NYC: ☀️☀️☀️ BRIGHT LIGHT (force delay)
```

**Why:**
- Evening light delays your clock
- You need to shift 13 hours backward (stay up later)
- Avoid morning light which would advance you

---

## Comparison Table

| Aspect | Multiplier Approach | Body Clock Approach |
|--------|-------------------|-------------------|
| **Model** | Energy reduction | Circadian shift |
| **Day 1 Energy** | 50% all day | 100% at wrong times |
| **Accuracy** | Oversimplified | Scientifically accurate |
| **Symptoms** | "Feel weak" | "Energy at wrong times" |
| **Chart Pattern** | Uniformly lower | Shifted/inverted |
| **Recommendations** | "Rest more" | "Get light at specific times" |
| **Meal Timing** | Not addressed | Critical for entrainment |
| **Sleep Issues** | Not explained | Fully explained |
| **Adaptation** | Linear improvement | Gradual rhythm shift |

---

## Debug Output Examples

### Day 1 - Severe Jet Lag
```
✈️ [JET_LAG] Hour 10 (Day 1, -13h offset):
• Local time: 10:00 → Score: 5.0
• Body clock: 21:00 → Score: 2.0
• Adaptation: 0%
• Blended: 2.0 (100% body, 0% local)
```

### Day 7 - Improving
```
✈️ [JET_LAG] Hour 10 (Day 7, -13h offset):
• Local time: 10:00 → Score: 5.0
• Body clock: 21:00 → Score: 2.0
• Adaptation: 54%
• Blended: 3.6 (46% body, 54% local)
```

### Day 13 - Fully Adapted
```
✈️ [JET_LAG] Hour 10 (Day 13, -13h offset):
• Local time: 10:00 → Score: 5.0
• Body clock: 21:00 → Score: 2.0
• Adaptation: 100%
• Blended: 5.0 (0% body, 100% local)
```

---

## UI Changes

### JetLagStatusCard

**Before (Multiplier):**
- "Adaptation Progress: 50%"
- "Your energy levels are adjusted for jet lag"

**After (Body Clock):**
- "Circadian Shift Progress: 54%"
- "Your body clock is 46% on home time, 54% on local time"

**Why:**
- More accurate description
- Helps users understand what's happening
- Explains why they feel energetic at midnight

---

## Testing The Difference

### Test Scenario: NYC → Tokyo (14 hours)

**At 2 AM Tokyo time (12 PM NYC body time):**

**Multiplier Model:**
```
Base score for 2 AM: 0.5
Multiplier: 0.5
Final: 0.25
→ "Very low energy" (sleep)
```

**Body Clock Model:**
```
Local time (2 AM): 0.5 (sleep)
Body clock (12 PM): 5.0 (peak!)
Adaptation: 0% (Day 1)
Final: 5.0
→ "Wide awake" (can't sleep!)
```

**Which matches reality?** Body clock model ✅

---

## Conclusion

The **body clock shift model** is scientifically accurate and matches real jet lag experience:

1. ✅ Energy is **shifted**, not reduced
2. ✅ Explains insomnia and daytime fatigue
3. ✅ Provides actionable light/meal timing recommendations
4. ✅ Shows realistic energy curve patterns
5. ✅ Matches your actual China experience

This is why you experienced energy profiles "not adjusting" in China - the old multiplier model couldn't represent the circadian shift properly. The new model **shifts your entire energy curve** gradually from NYC time to Beijing time over 13 days.
