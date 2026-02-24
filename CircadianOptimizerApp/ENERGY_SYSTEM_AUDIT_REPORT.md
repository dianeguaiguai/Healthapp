# Energy System Audit Report
**Date:** 2025-01-30  
**Status:** ✅ Clean - All systems using Scientific method only

## Executive Summary

The energy system has been successfully migrated to use **only the Scientific 3-pillar interference model**. All deprecated methods (TCM-based modifiers and Mitochondrial) have been properly marked and are no longer in active use.

## ✅ Verification Results

### 1. Core Calculation Methods
- **✅ `calculateEnergyScoreWithModifiers()`** → Always calls `calculateScientificScore()`
- **✅ `calculateScientificScore()`** → Uses `EnergyScientificLogic.calculate()` (Scientific 3-pillar)
- **✅ All energy calculations** → Return `calculationMethod: "Scientific"` or `"Scientific-3-Pillar"`

### 2. Deprecated Methods Status
- **✅ `getMitochondrialEnergyResult()`** → Properly marked `@deprecated`, throws error if called
- **✅ `generateBaselineEnergyProfileMitochondrial()`** → Properly marked `@deprecated`, internally uses Scientific
- **✅ `generateBaselineEnergyProfileWithComparison()`** → Properly marked `@deprecated`, simplified to use Scientific only

### 3. Historical Energy Scores
- **✅ All stored scores** → Use `calculationMethod: "Scientific"`
- **✅ Onboarding baseline** → Uses Scientific method
- **✅ Optimal profile** → Uses Scientific method
- **✅ Current energy** → Uses Scientific method
- **✅ Historical energy** → Uses Scientific method

### 4. Code Cleanup Completed
- **✅ Comments updated** → Changed "mitochondrial system" to "Scientific system"
- **✅ Calculation method strings** → Updated from "TCM" to "Scientific" in `SmartFocusBlockCreator`
- **✅ Metadata** → All use "Scientific-3-Pillar" or "Scientific"
- **✅ Cache invalidation comments** → Updated to reflect Scientific-only approach

## 📋 Remaining References (Acceptable)

### Helper Methods (Still Used - Acceptable)
- **`getTCMEnergyScore(for:)`** → Used to get circadian base score (hour-based rhythm)
  - This is a **helper method** for the Scientific calculation, not a full calculation method
  - Scientific system uses TCM base as input to the 3-pillar interference model
  - **Status:** ✅ Acceptable - part of Scientific calculation pipeline

- **`getTCMEnergyLevel(for:)`** → Used for basic energy level lookups
  - Used in non-enhanced mode for simple hour-based energy levels
  - **Status:** ✅ Acceptable - legacy helper, not a calculation method

### Archived Components
- **`ARCHIVED_MITOCHONDRIAL_COMPONENTS/`** → Properly archived, not in active code
- **`ARCHIVED_TCM_COMPONENTS/`** → Properly archived, not in active code

## 🎯 Key Findings

### ✅ All Active Calculations Use Scientific Method
1. **Current Energy** (`PerformanceOptimizedUnifiedEnergyService.getCurrentEnergyScore()`)
   - Returns `("Scientific", score)`
   - Uses `calculateEnergyScoreWithModifiers()` → `calculateScientificScore()`

2. **Historical Energy** (Onboarding baseline generation)
   - All scores stored with `calculationMethod: "Scientific"`
   - Uses `calculateEnergyScoreWithModifiers()` → `calculateScientificScore()`

3. **Optimal Energy Profile**
   - Uses Scientific method with optimal inputs
   - Stores with `calculationMethod: "Scientific"`

4. **Future Energy** (Forecasting)
   - Uses Scientific method with time decay
   - All calculations go through Scientific pipeline

### ✅ Deprecated Methods Properly Handled
- All deprecated methods are marked with `@available(*, deprecated, message: "...")`
- Deprecated methods either:
  - Throw errors (e.g., `getMitochondrialEnergyResult()`)
  - Internally redirect to Scientific method (e.g., `generateBaselineEnergyProfileMitochondrial()`)
  - Are simplified to call Scientific directly (e.g., `generateBaselineEnergyProfileWithComparison()`)

### ✅ No Active Calls to Deprecated Methods
- No active code calls `getMitochondrialEnergyResult()`
- No active code calls `generateBaselineEnergyProfileMitochondrial()`
- No active code calls `generateBaselineEnergyProfileWithComparison()`

## 📝 Code Quality Improvements Made

1. **Updated Comments:**
   - Changed "3-pillar mitochondrial system" → "Scientific 3-pillar system"
   - Updated cache invalidation comments to reflect Scientific-only approach
   - Clarified that TCM base is a helper, not a calculation method

2. **Fixed Calculation Method Strings:**
   - `SmartFocusBlockCreator` now uses "Scientific" instead of "TCM" in calculationMethod strings
   - All metadata uses "Scientific-3-Pillar" or "Scientific"

3. **Threading Fixes:**
   - All onboarding functions marked with `@MainActor` to prevent background thread updates
   - All `@Published` property updates happen on main thread

## 🔍 Verification Checklist

- [x] All energy calculations use Scientific method
- [x] All stored scores have `calculationMethod: "Scientific"`
- [x] Deprecated methods properly marked
- [x] No active calls to deprecated methods
- [x] Comments updated to reflect Scientific-only approach
- [x] Calculation method strings use "Scientific"
- [x] Metadata uses "Scientific-3-Pillar"
- [x] Threading issues resolved

## ✅ Conclusion

**The energy system is fully migrated to Scientific-only approach.** All deprecated methods are properly handled, and no legacy calculation methods are in active use. The system is clean and ready for production.

---

**Note:** The `getTCMEnergyScore()` helper method is intentionally kept as it provides the circadian base score that the Scientific 3-pillar interference model uses as input. This is not a full calculation method but a component of the Scientific calculation pipeline.

---

## 🏗️ Architecture & File Structure

### System Architecture Overview

The Scientific Energy System follows a **layered architecture** with clear separation of concerns:

```
┌─────────────────────────────────────────────────────────────┐
│                    UI Layer (Views)                          │
│  - EnergyScoreRing, EnergyEvolutionChart, etc.              │
└──────────────────────┬──────────────────────────────────────┘
                      │
┌──────────────────────▼──────────────────────────────────────┐
│              Service Layer (Orchestration)                 │
│  - PerformanceOptimizedUnifiedEnergyService                 │
│  - OnboardingBaselineEnergyGenerator                        │
└──────────────────────┬──────────────────────────────────────┘
                      │
┌──────────────────────▼──────────────────────────────────────┐
│            Engine Layer (Core Calculation)                   │
│  - EnergyScoringEngine (calculateScientificScore)           │
│  - EnergyScientificLogic (3-pillar interference model)      │
└──────────────────────┬──────────────────────────────────────┘
                      │
┌──────────────────────▼──────────────────────────────────────┐
│         Component Layer (Specialized Calculators)            │
│  - HomeostaticPressureCalculator (sleep pressure)           │
│  - DopamineMultiplierCalculator (motivation/spark)          │
│  - EnergyModifierCalculatorsScientific (caffeine, fuel)     │
└──────────────────────┬──────────────────────────────────────┘
                      │
┌──────────────────────▼──────────────────────────────────────┐
│            Data Layer (Storage & Management)                 │
│  - HistoricalEnergyScoreManager (score persistence)        │
│  - HealthKitManager, CoffeeManager, MealTrackingManager     │
└─────────────────────────────────────────────────────────────┘
```

### Calculation Flow

```
1. Request Energy Score
   ↓
2. PerformanceOptimizedUnifiedEnergyService.getCurrentEnergyScore()
   ↓
3. EnergyScoringEngine.calculateEnergyScoreWithModifiers()
   ↓
4. EnergyScoringEngine.calculateScientificScore()
   ↓
5. EnergyScientificLogic.calculate()
   ├─→ HomeostaticPressureCalculator (Pillar 2: Battery)
   ├─→ DopamineMultiplierCalculator (Pillar 3: Spark)
   ├─→ EnergyModifierCalculatorsScientific (Caffeine, Fuel)
   └─→ TCMEnergyCalculator.getTCMEnergyScore() (Pillar 1: Clock)
   ↓
6. Return EnergyScoreWithModifiers with ScientificPillarBreakdown
   ↓
7. Store in HistoricalEnergyScoreManager (if historical)
   ↓
8. Update AppStateStore for UI
```

---

## 📁 Complete File Reference

### Core Calculation Files

#### **Managers/EnergyScoringEngine.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/EnergyScoringEngine.swift`
- **Purpose:** Central energy scoring engine
- **Key Methods:**
  - `calculateEnergyScoreWithModifiers(context:)` → Entry point, always calls Scientific
  - `calculateScientificScore(context:)` → Scientific 3-pillar calculation
  - `getTCMEnergyScore(for:)` → Helper for circadian base (used by Scientific)
- **Lines:** ~2,100
- **Status:** ✅ Active - Core calculation engine

#### **Services/EnergyScientificLogic.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/EnergyScientificLogic.swift`
- **Purpose:** Core Scientific 3-pillar interference model implementation
- **Key Method:** `calculate(tcmBase:context:weights:) -> (score, breakdown)`
- **Algorithm:** 
  - Pillar 1 (Clock): TCM base + light amplification
  - Pillar 2 (Battery): Sleep pressure - caffeine blockade, then × metabolic efficiency
  - Pillar 3 (Spark): Dopamine multiplier
  - Final: `(drive - netPressure * 3.0) * fuel * hydration * dopamine`
- **Lines:** ~340
- **Status:** ✅ Active - Core Scientific logic

#### **Services/HomeostaticPressureCalculator.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/HomeostaticPressureCalculator.swift`
- **Purpose:** Calculates sleep pressure using Borbély Two-Process Model
- **Key Method:** `calculatePressure(hoursAwake:sleepDebt:) -> Double`
- **Formula:** `S(t) = (1 - e^(-0.055t)) * (1 + sleepDebt * 0.05)`
- **Status:** ✅ Active - Pillar 2 component

#### **Services/DopamineMultiplierCalculator.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/DopamineMultiplierCalculator.swift`
- **Purpose:** Calculates dopamine multiplier (motivation/spark)
- **Key Method:** `calculateMultiplier(context:) -> Double`
- **Factors:** Exercise (runner's high), caffeine neural drive, focus block completion
- **Status:** ✅ Active - Pillar 3 component

#### **Services/EnergyModifierCalculatorsScientific.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/EnergyModifierCalculatorsScientific.swift`
- **Purpose:** Scientific calculation of modifiers (caffeine blockade, metabolic state, hydration)
- **Key Methods:**
  - `calculateAdenosineBlockade(context:)` - Caffeine's adenosine receptor blockade (0-80%)
  - `calculateMetabolicState(context:)` - Fuel availability and digestion tax
  - `calculateHydrationEfficiency(context:)` - Hydration efficiency multiplier (0.85-1.0)
- **Status:** ✅ Active - Modifier calculations

### Service Layer Files

#### **Core/PerformanceOptimizedUnifiedEnergyService.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Core/PerformanceOptimizedUnifiedEnergyService.swift`
- **Purpose:** High-level service for fetching current energy scores
- **Key Methods:**
  - `getCurrentEnergyScore()` → Returns `(score, "Scientific")`
  - `updateEnergyState()` → Stores scores with `calculationMethod: "Scientific"`
- **Status:** ✅ Active - Main entry point for UI

#### **Services/OnboardingBaselineEnergyGenerator.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/OnboardingBaselineEnergyGenerator.swift`
- **Purpose:** Generates baseline and optimal energy profiles during onboarding
- **Key Methods:**
  - `generateBaselineEnergyProfile()` → Uses Scientific method
  - `generateOptimalEnergyProfile()` → Uses Scientific method with optimal inputs
  - `generateBaselineEnergyProfileTCM()` → Legacy name, uses Scientific internally
- **Deprecated Methods:**
  - `generateBaselineEnergyProfileMitochondrial()` → @deprecated, redirects to Scientific
  - `generateBaselineEnergyProfileWithComparison()` → @deprecated, simplified to Scientific
- **Status:** ✅ Active - Onboarding energy generation

#### **Services/OptimalDataFallbackService.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/OptimalDataFallbackService.swift`
- **Purpose:** Generates optimal temporary health data for energy calculations
- **Key Methods:**
  - `generateOptimalTemporaryData(for:)` → Creates optimal meal, coffee, exercise, light data
  - `getTemporaryDataForCalculation(for:)` → Merges real data with optimal fallbacks
- **Status:** ✅ Active - Data fallback service

### Data Management Files

#### **Managers/HistoricalEnergyScoreManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalEnergyScoreManager.swift`
- **Purpose:** Manages storage and retrieval of historical energy scores
- **Key Methods:**
  - `storeScore(_:)` → Stores score with `calculationMethod: "Scientific"`
  - `getScores(for:)` → Retrieves scores for a date
- **Storage:** UserDefaults with key `"historicalEnergyScores.v1"`
- **Status:** ✅ Active - Score persistence

#### **Managers/HealthKitManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HealthKitManager.swift`
- **Purpose:** Manages HealthKit data (sleep, exercise, etc.)
- **Key Methods:**
  - `getWakeTimeForDate(_:)` → Retrieves wake time for specific date (HealthKit > Manual > User Prefs)
  - `hasSleepData()` → Checks if meaningful HealthKit sleep data exists
- **Status:** ✅ Active - Health data source

#### **Managers/CoffeeManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/CoffeeManager.swift`
- **Purpose:** Manages coffee consumption data
- **Status:** ✅ Active - Coffee data source

#### **Managers/MealTrackingManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/MealTrackingManager.swift`
- **Purpose:** Manages meal tracking data
- **Status:** ✅ Active - Meal data source

#### **Managers/HydrationManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/HydrationManager.swift`
- **Purpose:** Manages hydration data
- **Status:** ✅ Active - Hydration data source

#### **Managers/FocusBlockManager.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Managers/FocusBlockManager.swift`
- **Purpose:** Manages focus block data (for dopamine multiplier)
- **Status:** ✅ Active - Focus block data source

### Model Files

#### **Models/EnergyCalculationModels.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Models/EnergyCalculationModels.swift`
- **Purpose:** Core data models for energy calculations
- **Key Types:**
  - `EnergyCalculationContext` → Context for calculation (current/historical/future)
  - `EnergyScoreWithModifiers` → Result with Scientific breakdown
  - `ScientificPillarBreakdown` → 3-pillar breakdown (Clock, Battery, Spark)
  - `TemporaryHealthData` → Temporary data injection for onboarding
- **Status:** ✅ Active - Core models

#### **Shared/EnergySharedTypes.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Shared/EnergySharedTypes.swift`
- **Purpose:** Shared energy-related types
- **Key Types:**
  - `HistoricalEnergyScore` → Stored score with `calculationMethod: "Scientific"`
- **Status:** ✅ Active - Shared types

#### **Core/AppStateStore.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Core/AppStateStore.swift`
- **Purpose:** Central app state management
- **Key Properties:**
  - `energyState.currentEnergyScore` → Current score
  - `energyState.cachedScientificBreakdown` → Pillar breakdown
- **Status:** ✅ Active - State management

### Helper & Utility Files

#### **Utils/TCMEnergyCalculator.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Utils/TCMEnergyCalculator.swift`
- **Purpose:** Calculates TCM base score (circadian rhythm)
- **Key Method:** `getTCMEnergyScore(for hour: Int) -> Double`
- **Note:** This is a **helper method** used by Scientific system, not a full calculation method
- **Status:** ✅ Active - Helper for Pillar 1 (Clock)

#### **Services/TimeDecayCalculators.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/TimeDecayCalculators.swift`
- **Purpose:** Calculates time decay for modifiers (for future predictions)
- **Status:** ✅ Active - Time decay calculations

#### **Services/EnergyServicePreWarmer.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Services/EnergyServicePreWarmer.swift`
- **Purpose:** Pre-warms energy calculations for performance
- **Status:** ✅ Active - Performance optimization

### UI Component Files

#### **Shared/EnergyScoreRing.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Shared/EnergyScoreRing.swift`
- **Purpose:** SwiftUI view for displaying energy score ring
- **Conversion:** Uses `/6.0` for percentage calculation
- **Status:** ✅ Active - UI component

#### **Views/Home/Components/EnergyEvolutionChart.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Views/Home/Components/EnergyEvolutionChart.swift`
- **Purpose:** Chart displaying energy evolution over time
- **Status:** ✅ Active - UI component

#### **Views/Onboarding/OnboardingEnergyComparisonChart.swift**
- **Path:** `CircadianOptimizerApp/CircadianOptimizerApp/Views/Onboarding/OnboardingEnergyComparisonChart.swift`
- **Purpose:** Chart comparing baseline vs optimal vs scenario energy profiles
- **Conversion:** Uses `/6.0` for percentage conversion
- **Status:** ✅ Active - UI component

### Archived Files (Not in Active Use)

#### **ARCHIVED_MITOCHONDRIAL_COMPONENTS/**
- **Location:** `CircadianOptimizerApp/ARCHIVED_MITOCHONDRIAL_COMPONENTS/`
- **Status:** ⚠️ Archived - Not in active code
- **Files:**
  - `MitochondrialEnergyEngine.swift`
  - `MitochondrialModels.swift`

#### **ARCHIVED_TCM_COMPONENTS/**
- **Location:** `CircadianOptimizerApp/ARCHIVED_TCM_COMPONENTS/`
- **Status:** ⚠️ Archived - Not in active code
- **Files:**
  - `EnergyScoringEngine+Scientific.swift` (inlined into main file)

---

## 🔄 Data Flow Diagrams

### Current Energy Calculation Flow

```
User Request (UI)
    ↓
PerformanceOptimizedUnifiedEnergyService.getCurrentEnergyScore()
    ↓
EnergyScoringEngine.calculateEnergyScoreWithModifiers(context: .current)
    ↓
EnergyScoringEngine.calculateScientificScore(context)
    ↓
EnergyScientificLogic.calculate(tcmBase, context, weights)
    ├─→ TCMEnergyCalculator.getTCMEnergyScore(hour) [Pillar 1: Clock]
    ├─→ HomeostaticPressureCalculator.calculatePressure() [Pillar 2: Battery]
    ├─→ EnergyModifierCalculatorsScientific.calculateAdenosineBlockade() [Caffeine]
    ├─→ EnergyModifierCalculatorsScientific.calculateMetabolicState() [Fuel]
    ├─→ EnergyModifierCalculatorsScientific.calculateHydrationEfficiency() [Hydration]
    └─→ DopamineMultiplierCalculator.calculateMultiplier() [Pillar 3: Spark]
    ↓
Return EnergyScoreWithModifiers(score, breakdown)
    ↓
Update AppStateStore.energyState
    ↓
UI Updates
```

### Onboarding Baseline Generation Flow

```
OnboardingBaselineEnergyGenerator.generateBaselineEnergyProfile()
    ↓
Generate TemporaryHealthData from onboarding answers
    ↓
For each hour (0-23):
    ↓
    Create EnergyCalculationContext.historical(at: hourDate, temporaryData)
    ↓
    EnergyScoringEngine.calculateEnergyScoreWithModifiers(context)
    ↓
    [Same Scientific calculation as above]
    ↓
    Create HistoricalEnergyScore(calculationMethod: "Scientific")
    ↓
    HistoricalEnergyScoreManager.storeScore(score)
    ↓
Store all 24 scores
```

### Optimal Profile Generation Flow

```
OnboardingBaselineEnergyGenerator.generateOptimalEnergyProfile()
    ↓
OptimalDataFallbackService.generateOptimalTemporaryData()
    ↓
Set perfect 8-hour sleep (sleepDebt = 0)
    ↓
For each hour (0-23):
    ↓
    Create EnergyCalculationContext.historical(at: hourDate, optimalTemporaryData)
    ↓
    EnergyScoringEngine.calculateEnergyScoreWithModifiers(context)
    ↓
    [Same Scientific calculation]
    ↓
    Create HistoricalEnergyScore(calculationMethod: "Scientific")
    ↓
Store all 24 scores
```

---

## 📊 Component Relationships

### Energy Calculation Dependencies

```
EnergyScoringEngine
├─→ EnergyScientificLogic (core calculation)
│   ├─→ TCMEnergyCalculator (Pillar 1: Clock base)
│   ├─→ HomeostaticPressureCalculator (Pillar 2: Sleep pressure)
│   ├─→ EnergyModifierCalculatorsScientific (Caffeine, Fuel, Hydration)
│   └─→ DopamineMultiplierCalculator (Pillar 3: Spark)
├─→ HealthKitManager (sleep, exercise data)
├─→ CoffeeManager (coffee consumption)
├─→ MealTrackingManager (meal data)
├─→ HydrationManager (hydration data)
└─→ FocusBlockManager (focus blocks for dopamine)
```

### Data Flow Dependencies

```
PerformanceOptimizedUnifiedEnergyService
├─→ EnergyScoringEngine (calculation)
├─→ OptimalDataFallbackService (data fallback)
├─→ AppStateStore (state management)
└─→ HistoricalEnergyScoreManager (score storage)

OnboardingBaselineEnergyGenerator
├─→ EnergyScoringEngine (calculation)
├─→ OnboardingHealthDataGenerator (temporary data)
├─→ OptimalDataFallbackService (optimal data)
└─→ HistoricalEnergyScoreManager (score storage)
```

---

## 🎯 Key Design Patterns

1. **Single Calculation Method:** All energy calculations go through `calculateScientificScore()`
2. **Context-Based Calculation:** `EnergyCalculationContext` determines mode (current/historical/future)
3. **Temporary Data Injection:** Onboarding uses `TemporaryHealthData` for baseline generation
4. **Optimal Data Fallback:** `OptimalDataFallbackService` provides fallback data when real data is missing
5. **Pillar Breakdown:** All calculations return `ScientificPillarBreakdown` for UI display
6. **Main Actor Safety:** All onboarding functions marked `@MainActor` for thread safety

---

## 📝 File Summary

| Category | Count | Status |
|----------|-------|--------|
| Core Calculation | 5 | ✅ Active |
| Service Layer | 3 | ✅ Active |
| Data Management | 6 | ✅ Active |
| Models | 3 | ✅ Active |
| Helpers/Utils | 3 | ✅ Active |
| UI Components | 3+ | ✅ Active |
| Archived | 2 folders | ⚠️ Archived |

**Total Active Files:** ~23 core files + UI components

