# Energy Scoring System Documentation

## Table of Contents
1. [Architecture Overview](#architecture-overview)
2. [Core Components](#core-components)
3. [Methods & Algorithms](#methods--algorithms)
4. [Parameters](#parameters)
5. [Data Inputs](#data-inputs)
6. [Data Outputs](#data-outputs)
7. [Relevant Files](#relevant-files)
8. [Calculation Flow](#calculation-flow)

---

## Architecture Overview

The Energy Scoring System is a **universal TCM-based modifier system** that calculates energy scores on a 0-6 scale (converted to 0-100% for display). The system uses a **circadian rhythm (TCM) base score** as the foundation, which is then modified by metabolic and neural factors with time decay applied.

### Key Design Principles

1. **TCM Base as Foundation**: The circadian rhythm (Traditional Chinese Medicine cortisol pattern) provides the baseline energy curve throughout the day
2. **Modifier System**: Metabolic (meals, hydration, post-meal movement) and neural (coffee, exercise) factors modify the base score
3. **Time Decay**: All modifiers decay over time based on biological half-lives
4. **Universal Approach**: Same calculation method for:
   - Current energy score (real-time)
   - Historical scores (past hours, baseline generation)
   - Future predictions (with time decay projection)

### Energy Score Scale

- **Range**: 0.0 - 6.0 (internal calculation)
- **Display**: 0% - 100% (percentage conversion)
- **Conversion Formula**: `percentage = ((score - 2.0) / 6.0) * 100`, clamped to 0-100%

---

## Core Components

### 1. EnergyScoringEngine (`Managers/EnergyScoringEngine.swift`)

**Purpose**: Central engine for all energy score calculations

**Key Responsibilities**:
- Main entry point for energy score queries
- Manages calculation context (current/historical/future)
- Caches results for performance
- Coordinates modifier calculations

**Key Methods**:
- `getUserEnergyScore(for hour: Int) -> Double`
- `getUserEnergyScore(at time: Date) -> Double`
- `getUserEnergyScoreForFuture(hour: Int) -> Double`
- `calculateEnergyScoreWithModifiers(context: EnergyCalculationContext) -> EnergyScoreWithModifiers`

### 2. EnergyCalculationContext (`Models/EnergyCalculationModels.swift`)

**Purpose**: Context object that encapsulates all parameters for energy calculation

**Properties**:
- `targetTime: Date` - Time for which to calculate energy
- `currentTime: Date` - Current real time (for time decay)
- `temporaryData: TemporaryHealthData?` - Optional injected data (for onboarding)
- `mode: CalculationMode` - `.current`, `.historical`, or `.future`

**Factory Methods**:
- `EnergyCalculationContext.current(at: Date, temporaryData: TemporaryHealthData?)`
- `EnergyCalculationContext.historical(at: Date, temporaryData: TemporaryHealthData?)`
- `EnergyCalculationContext.future(targetTime: Date, currentTime: Date, temporaryData: TemporaryHealthData?)`

### 3. EnergyModifierCalculators (`Services/EnergyModifierCalculators.swift`)

**Purpose**: Calculate modifier values at a specific point in time

**Methods**:
- `calculateMealModifier(at: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculatePostMealMovementModifier(at: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateHydrationModifier(at: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateCoffeeModifier(at: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateExerciseModifier(at: Date, temporaryData: TemporaryHealthData?) -> Double`

**Key Features**:
- Filters data based on timestamp (only includes data up to target time)
- Calculates immediate effect of health actions
- Returns modifier value (positive or negative)

### 4. TimeDecayCalculators (`Services/TimeDecayCalculators.swift`)

**Purpose**: Calculate how modifiers decay over time from current to target time

**Methods**:
- `calculateCoffeeDecay(from: Date, to: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateMealDecay(from: Date, to: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateExerciseDecay(from: Date, to: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculateHydrationDecay(from: Date, to: Date, temporaryData: TemporaryHealthData?) -> Double`
- `calculatePostMealMovementDecay(from: Date, to: Date, temporaryData: TemporaryHealthData?) -> Double`

**Key Features**:
- Calculates difference between effect at current time vs. target time
- Uses biological half-lives for decay modeling
- Returns decay adjustment (typically negative for future hours)

### 5. TCMEnergyCalculator (`Utils/TCMEnergyCalculator.swift`)

**Purpose**: Calculate the circadian rhythm base score

**Key Method**:
- `calculateTCMScore(for hour: Int, wakeTime: Date, sleepTime: Date) -> Double`

**Features**:
- Models cortisol curve throughout the day
- Peak energy: 2 hours after wake (~5.5-6.0)
- Afternoon dip: 6-8 hours after wake (~3.0-4.0)
- Evening decline: 12+ hours after wake (~1.5-2.5)
- Sleep hours: Very low (~0.5-1.0)

---

## Methods & Algorithms

### Main Calculation Flow

```
1. getUserEnergyScore(for hour: Int)
   ↓
2. Determine calculation mode (current/historical/future)
   ↓
3. Create EnergyCalculationContext
   ↓
4. calculateEnergyScoreWithModifiers(context:)
   ↓
5. Calculate TCM base score
   ↓
6. Calculate modifiers at current time
   ↓
7. Calculate time decay factors (if future mode)
   ↓
8. Apply modifiers and decay to base score
   ↓
9. Return final score (0-6 scale)
```

### calculateEnergyScoreWithModifiers Algorithm

```swift
func calculateEnergyScoreWithModifiers(context: EnergyCalculationContext) -> EnergyScoreWithModifiers {
    // 1. Calculate TCM base score
    let tcmBase = calculateTCMBaseScore(for: context.targetTime)
    
    // 2. Calculate modifiers at current time (where data exists)
    let metabolicModifiers = calculateMetabolicModifiers(at: context.currentTime)
    let neuralModifiers = calculateNeuralModifiers(at: context.currentTime)
    
    // 3. For future mode: calculate time decay
    let timeDecayFactors = (context.mode == .future) 
        ? calculateTimeDecay(from: context.currentTime, to: context.targetTime)
        : TimeDecayFactors.zero
    
    // 4. Apply modifiers with decay
    let scoreAfterModifiers = tcmBase 
        + metabolicModifiers.total
        + neuralModifiers.total
        + timeDecayFactors.total
    
    // 5. Apply sleep debt penalty (if applicable)
    let sleepDebtPenalty = calculateSleepDebtPenalty(...)
    
    // 6. Apply onboarding adjustment (if applicable)
    let onboardingAdjustment = calculateOnboardingAdjustment(...)
    
    // 7. Clamp to 0-6 range
    let finalScore = max(0.0, min(6.0, scoreAfterModifiers + sleepDebtPenalty + onboardingAdjustment))
    
    return EnergyScoreWithModifiers(score: finalScore, ...)
}
```

### TCM Base Score Calculation

The TCM base score follows a cortisol curve pattern:

- **Hours 0-2 after wake**: Rising energy (2.0 → 5.5)
- **Hours 2-4 after wake**: Peak energy (5.5-6.0)
- **Hours 4-6 after wake**: High energy (5.0-5.5)
- **Hours 6-8 after wake**: Afternoon dip (3.0-4.0)
- **Hours 8-12 after wake**: Moderate energy (2.5-3.5)
- **Hours 12-16 after wake**: Evening decline (1.5-2.5)
- **Hours 16+ after wake**: Pre-sleep low (0.5-1.5)
- **Sleep hours**: Very low (0.5-1.0)

### Modifier Calculations

#### Meal Modifier
- **Immediate effect**: Negative (post-meal dip)
  - Small meal: -0.08
  - Medium meal: -0.12
  - Large meal: -0.16
- **Timeline**: Effect peaks 30-60 minutes after meal, lasts ~2 hours
- **Quality impact**: High-quality meals reduce penalty by 30%

#### Post-Meal Movement Modifier
- **Effect**: Positive energy boost
- **Timeline**: 2-3 hour duration
- **Magnitude**: +0.04 to +0.08 (reduces meal dip)

#### Coffee Modifier
- **Immediate effect**: Positive (alertness boost)
- **Peak boost**: +0.06
- **Half-life**: 5 hours
- **Timeline**: Effect lasts ~10 hours (with decay)

#### Exercise Modifier
- **Immediate effect**: Negative (fatigue: -0.045)
- **Delayed effect**: Positive (boost: +0.06)
- **Time-of-day bonus**: Morning exercise gets +0.02 bonus
- **Timeline**: Fatigue 0-2 hours, boost 2-5 hours

#### Hydration Modifier
- **Effect**: Positive metabolic boost
- **Timeline**: ~1 hour duration
- **Magnitude**: +0.02 to +0.05 (based on daily intake percentage)

### Time Decay Calculations

For **future hour** calculations, modifiers are calculated at the current time (where data exists), then decay is applied to project their effect into the future:

```swift
// Example: Coffee decay
let effectAtCurrent = calculateCoffeeEffect(at: currentTime)  // e.g., +0.06
let effectAtTarget = calculateCoffeeEffect(at: targetTime)    // e.g., +0.03 (decayed)
let decay = effectAtTarget - effectAtCurrent                  // e.g., -0.03
```

**Decay Half-Lives**:
- Coffee: 5 hours
- Meal: 2 hours
- Exercise: 3 hours (fatigue), 4 hours (boost)
- Hydration: 1 hour
- Post-meal movement: 2.5 hours

---

## Parameters

### EnergyCalculationContext Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `targetTime` | `Date` | Time for which to calculate energy score |
| `currentTime` | `Date` | Current real time (for time decay calculations) |
| `temporaryData` | `TemporaryHealthData?` | Optional injected data (for onboarding) |
| `mode` | `CalculationMode` | `.current`, `.historical`, or `.future` |

### TemporaryHealthData Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `meals` | `[EnhancedMealEntry]?` | Meal entries with quality, size, post-meal movement |
| `coffeeLogs` | `[CoffeeLog]?` | Coffee consumption timestamps |
| `hydrationLogs` | `[HydrationLog]?` | Water intake logs with amounts |
| `exerciseSessions` | `[ExerciseSession]?` | Exercise sessions with intensity and duration |
| `lightExposure` | `LightExposure?` | Light exposure data (optional, handled by TCM base) |

### Modifier Parameters

#### Meal Parameters
- `mealQuality: MealQualityLevel` - Quality of meal (affects penalty magnitude)
- `estimatedSize: MealSize` - Size of meal (small/medium/large)
- `postMealMovement: Bool` - Whether user moved after meal
- `movementMinutes: Int` - Minutes of post-meal movement

#### Coffee Parameters
- `timestamp: Date` - When coffee was consumed
- `duringFocusBlock: Bool` - Context flag (not used in calculation)

#### Exercise Parameters
- `startDate: Date` - Exercise start time
- `duration: TimeInterval` - Exercise duration in seconds
- `intensity: ExerciseIntensity` - Low/moderate/high

#### Hydration Parameters
- `timestamp: Date` - When water was consumed
- `amount: Int` - Amount in milliliters
- `dailyGoal: Int` - Daily hydration goal (default: 2000ml)

---

## Data Inputs

### Real-Time Data Sources

1. **Meal Data** (`MealTrackingManager`)
   - Source: `MealDataService` (HealthKit or manual entry)
   - Fields: timestamp, quality, size, post-meal movement
   - Access: `MealTrackingManager.shared.getAllMeals()`

2. **Coffee Data** (`CoffeeManager`)
   - Source: Manual logging
   - Fields: timestamp
   - Access: `CoffeeManager.shared.getAllCoffeeLogs()`

3. **Hydration Data** (`HydrationManager`)
   - Source: Manual logging
   - Fields: timestamp, amount (ml)
   - Access: `HydrationManager.shared.getAllHydrationLogs()`

4. **Exercise Data** (`ExerciseTrackingManager`)
   - Source: HealthKit or manual entry
   - Fields: startDate, duration, intensity
   - Access: `ExerciseTrackingManager.shared.getAllExerciseSessions()`

5. **Sleep Data** (`HealthKitManager`)
   - Source: HealthKit sleep analysis
   - Fields: sleep debt, wake time, sleep time
   - Access: `HealthKitManager.shared.sleepDebt`, `UserPreferencesManager.shared.wakeTime`

6. **Light Exposure** (`LightExposureInsightsManager`)
   - Source: HealthKit "Time in Daylight" or estimation
   - Fields: timestamp, duration, intensity
   - Note: Primarily affects TCM base (circadian entrainment), not direct modifier

### Onboarding Data Injection

For baseline generation during onboarding, temporary data is injected via `TemporaryHealthData`:

- Generated from `OnboardingHealthData` (user's health habits)
- Created by `OnboardingHealthDataGenerator`
- Passed through `EnergyCalculationContext.temporaryData`
- Used only during baseline generation, not in real-time calculations

---

## Data Outputs

### EnergyScoreWithModifiers

```swift
struct EnergyScoreWithModifiers {
    let score: Double                    // Final score (0-6)
    let tcmBase: Double                  // TCM base score
    let metabolicModifiers: EnergyMetabolicModifiers
    let neuralModifiers: NeuralModifiers
    let timeDecayFactors: TimeDecayFactors
    let sleepDebtPenalty: Double
    let onboardingAdjustment: Double
    let metadata: EnergyCalculationMetadata
}
```

### EnergyMetabolicModifiers

```swift
struct EnergyMetabolicModifiers {
    let meal: Double              // Meal modifier (negative)
    let postMealMovement: Double // Post-meal movement boost (positive)
    let hydration: Double        // Hydration boost (positive)
    let total: Double            // Sum of all metabolic modifiers
}
```

### NeuralModifiers

```swift
struct NeuralModifiers {
    let coffee: Double      // Coffee alertness boost (positive)
    let exercise: Double    // Exercise effect (can be positive or negative)
    let total: Double       // Sum of all neural modifiers
}
```

### TimeDecayFactors

```swift
struct TimeDecayFactors {
    let coffee: Double              // Coffee decay
    let meal: Double                // Meal decay
    let exercise: Double            // Exercise decay
    let hydration: Double          // Hydration decay
    let postMealMovement: Double   // Post-meal movement decay
    let total: Double              // Sum of all decay factors
}
```

### HistoricalEnergyScore

```swift
struct HistoricalEnergyScore {
    let date: Date
    let hour: Int
    let energyScore: Double
    let timestamp: Date
}
```

### Display Conversion

Energy scores are converted to percentages for UI display:

```swift
func convertToPercentage(_ score: Double) -> Double {
    let percentage = ((score - 2.0) / 4.0) * 100.0
    return max(0.0, min(100.0, percentage))
}
```

- **Score 2.0** → **0%** (minimum)
- **Score 4.0** → **50%** (midpoint)
- **Score 6.0** → **100%** (maximum)

---

## Relevant Files

### Core Engine Files

1. **`Managers/EnergyScoringEngine.swift`** (2,179 lines)
   - Main energy scoring engine
   - Entry point for all energy calculations
   - Manages caching and context switching

2. **`Models/EnergyCalculationModels.swift`** (250 lines)
   - `EnergyCalculationContext` struct
   - `TemporaryHealthData` struct
   - `EnergyScoreWithModifiers` result struct
   - `EnergyMetabolicModifiers`, `NeuralModifiers`, `TimeDecayFactors`
   - `EnergyCalculationMetadata`

### Modifier Calculation Files

3. **`Services/EnergyModifierCalculators.swift`** (292 lines)
   - Calculates modifier values at specific times
   - Methods: `calculateMealModifier`, `calculateCoffeeModifier`, etc.

4. **`Services/TimeDecayCalculators.swift`** (467 lines)
   - Calculates time decay for future projections
   - Methods: `calculateCoffeeDecay`, `calculateMealDecay`, etc.

### TCM Base Calculation

5. **`Utils/TCMEnergyCalculator.swift`**
   - Calculates circadian rhythm base score
   - Models cortisol curve throughout the day

### Supporting Calculators (Legacy, Not Used in Universal System)

6. **`Services/MetabolicStabilityCalculator.swift`** (731 lines)
   - Legacy metabolic calculations (used by old mitochondrial engine)
   - Not used in universal TCM-based system

7. **`Services/NeuralResourceCalculator.swift`** (1,120 lines)
   - Legacy neural calculations (used by old mitochondrial engine)
   - Not used in universal TCM-based system

8. **`Services/CircadianAlignmentCalculator.swift`**
   - Legacy circadian calculations
   - Not used in universal TCM-based system (TCM base replaces this)

### Data Management Files

9. **`Managers/HistoricalEnergyScoreManager.swift`**
   - Stores and retrieves historical energy scores
   - Used for baseline generation and charting

10. **`Managers/EnergyDataManager.swift`**
    - Manages energy profile data
    - Coordinates with HealthKit

11. **`Core/PerformanceOptimizedUnifiedEnergyService.swift`**
    - Performance-optimized wrapper
    - Caching and debouncing
    - UI integration layer

### Data Model Files

12. **`Models/EnergyModels.swift`**
    - Energy-related data models
    - Historical score storage

13. **`Models/EnergyDataModels.swift`**
    - Additional energy data structures

14. **`Models/EnergyDataSource.swift`**
    - Data source protocol definitions

### Onboarding Integration

15. **`Services/OnboardingBaselineEnergyGenerator.swift`** (879 lines)
    - Generates baseline energy profiles during onboarding
    - Uses `generateBaselineEnergyProfileTCM` with temporary data injection
    - Generates optimal profiles for comparison

16. **`Services/OnboardingHealthDataGenerator.swift`**
    - Generates temporary health data from onboarding responses
    - Creates meals, coffee, hydration, exercise data

### UI Integration Files

17. **`Views/Home/Components/HabitatHeroCard.swift`**
    - Displays current energy score
    - Uses `PerformanceOptimizedUnifiedEnergyService`

18. **`Views/Home/Components/EnergyEvolutionChart.swift`**
    - Displays 24-hour energy evolution
    - Uses `getUserEnergyScore(for: hour)` for each hour

19. **`Views/Home/Components/EnergyPlaybackOverlay.swift`**
    - Playback overlay for energy chart
    - Uses same energy calculation methods

20. **`Views/Onboarding/OnboardingEnergyComparisonChart.swift`**
    - Displays baseline vs. optimal comparison
    - Uses baseline scores from `OnboardingBaselineEnergyGenerator`

### Utility Files

21. **`Utils/ContextEnergyModifier.swift`**
    - Context-aware energy modifications
    - Used for focus block context

22. **`Utils/EnergyHelpers.swift`**
    - Helper functions for energy calculations
    - Conversion utilities

23. **`Utils/EnergyColorSystem.swift`**
    - Color mapping for energy scores
    - UI visualization helpers

---

## Calculation Flow

### Current Hour Calculation

```
User Action (e.g., logs coffee)
    ↓
CoffeeManager.addCoffeeLog()
    ↓
PerformanceOptimizedUnifiedEnergyService.invalidateCache()
    ↓
EnergyScoringEngine.getUserEnergyScore(for: currentHour)
    ↓
EnergyCalculationContext.current(at: now)
    ↓
calculateEnergyScoreWithModifiers(context:)
    ↓
1. Calculate TCM base (from hour)
2. Calculate modifiers at current time
3. Apply modifiers to base
4. Return score (0-6)
    ↓
Convert to percentage (0-100%)
    ↓
Update UI (HabitatHeroCard)
```

### Future Hour Calculation

```
EnergyEvolutionChart requests hour 15 (future)
    ↓
EnergyScoringEngine.getUserEnergyScore(for: 15)
    ↓
Detect: hour 15 > current hour → future mode
    ↓
EnergyCalculationContext.future(targetTime: hour15, currentTime: now)
    ↓
calculateEnergyScoreWithModifiers(context:)
    ↓
1. Calculate TCM base (from hour 15)
2. Calculate modifiers at current time (where data exists)
3. Calculate time decay (from now to hour 15)
4. Apply modifiers + decay to base
5. Return projected score
    ↓
Display in chart
```

### Historical Hour Calculation (Baseline)

```
OnboardingBaselineEnergyGenerator.generateBaselineEnergyProfileTCM()
    ↓
For each hour 0-23:
    ↓
Generate TemporaryHealthData from onboarding responses
    ↓
EnergyCalculationContext.historical(at: hour, temporaryData: tempData)
    ↓
calculateEnergyScoreWithModifiers(context:)
    ↓
1. Calculate TCM base (from hour)
2. Calculate modifiers at hour (using temporary data)
3. Apply modifiers to base
4. Store HistoricalEnergyScore
    ↓
Return 24-hour baseline profile
```

### Optimal Profile Generation

```
OnboardingBaselineEnergyGenerator.generateOptimalEnergyProfile()
    ↓
Generate optimal TemporaryHealthData:
  - Optimal meal times (8am, 12pm, 6pm)
  - High-quality meals
  - Coffee 2 hours after wake
  - Regular hydration (8 logs, 2000ml)
  - Morning exercise
  - Post-meal movement
    ↓
For each hour 0-23:
    ↓
EnergyCalculationContext.historical(at: hour, temporaryData: optimalData)
    ↓
calculateEnergyScoreWithModifiers(context:)
    ↓
Return 24-hour optimal profile
```

---

## Key Design Decisions

### 1. Universal TCM-Based Modifier System

**Decision**: Use TCM base as foundation, modifiers on top (instead of separate mitochondrial/TCM approaches)

**Rationale**:
- Circadian rhythm is the natural energy clock
- All other factors (metabolic, neural) are modifiers
- Ensures consistent energy curve throughout day
- Simpler architecture, easier to maintain

### 2. Time Decay for Future Projections

**Decision**: Calculate modifiers at current time, then apply decay (instead of calculating at future time)

**Rationale**:
- Data only exists up to current time
- Biological effects decay over time (half-lives)
- More accurate than assuming no change
- Allows realistic future predictions

### 3. Temporary Data Injection for Onboarding

**Decision**: Use `TemporaryHealthData` parameter instead of modifying global managers

**Rationale**:
- Doesn't pollute real user data
- Allows multiple baseline scenarios
- Easy to test and validate
- Clean separation of concerns

### 4. Three Calculation Modes

**Decision**: `.current`, `.historical`, `.future` modes in `EnergyCalculationContext`

**Rationale**:
- Different logic needed for each mode
- Clear intent in code
- Easier to debug and maintain
- Supports all use cases (real-time, baseline, prediction)

### 5. Modifier Separation (Metabolic vs. Neural)

**Decision**: Separate metabolic and neural modifiers

**Rationale**:
- Different biological mechanisms
- Different time scales
- Easier to understand and debug
- Allows independent tuning

---

## Performance Optimizations

1. **Caching**: Energy scores cached per hour with timestamp validation
2. **Debouncing**: Same-hour calls within 1 second return cached result
3. **Sleep Debt Observer**: Only invalidates cache when sleep debt actually changes
4. **Lazy Calculation**: Modifiers only calculated when needed
5. **Batch Processing**: Onboarding baseline generated in batches with UI updates

---

## Future Enhancements

1. **Light Exposure Modifier**: Direct alertness boost (currently only affects TCM base)
2. **Sleep Quality Impact**: Incorporate sleep quality into TCM base
3. **Stress/Recovery Factors**: Add stress and recovery modifiers
4. **Adaptive Learning**: Machine learning to personalize modifier weights
5. **Cross-Modifier Interactions**: Model interactions between modifiers (e.g., coffee + exercise)

---

## Version History

- **v2.0** (Current): Universal TCM-based modifier system
  - Single calculation method for all modes
  - Time decay for future projections
  - Temporary data injection for onboarding
  
- **v1.0** (Legacy): Separate mitochondrial and TCM approaches
  - Different engines for different use cases
  - No unified modifier system
  - Limited future prediction accuracy

---

## Contact & Maintenance

For questions or issues with the energy scoring system, refer to:
- `EnergyScoringEngine.swift` for main calculation logic
- `EnergyCalculationModels.swift` for data structures
- `EnergyModifierCalculators.swift` and `TimeDecayCalculators.swift` for modifier logic



