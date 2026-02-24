# Scientific Energy System Integration

## Overview

This document describes the integration of the new scientific energy calculation system based on the interference model (Borbély Two-Process Model) into the existing CircadianOptimizerApp.

## Files Created

### 1. Services Layer

#### `Services/EnergyScientificLogic.swift`
- **Purpose**: Core scientific calculation logic implementing the interference model
- **Key Method**: `calculate(tcmBase:context:weights:) -> (score: Double, breakdown: PillarBreakdown)`
- **Algorithm**: 
  - Pillar 1 (Clock): TCM base + light amplification
  - Pillar 2 (Battery): Sleep pressure - caffeine blockade, then * metabolic efficiency
  - Pillar 3 (Spark): Dopamine multiplier
  - Final: `(drive - netPressure * 3.0) * fuel - tax) * hydration * dopamine`

#### `Services/EnergyModifierCalculatorsScientific.swift`
- **Purpose**: Scientific calculation of modifiers (caffeine blockade, metabolic state, hydration)
- **Key Methods**:
  - `calculateAdenosineBlockade(context:)` - Caffeine's adenosine receptor blockade (0-80%)
  - `calculateMetabolicState(context:)` - Fuel availability and digestion tax
  - `calculateHydrationEfficiency(context:)` - Hydration efficiency multiplier (0.85-1.0)

#### `Services/HomeostaticPressureCalculator.swift`
- **Purpose**: Calculates sleep pressure using Borbély Two-Process Model
- **Key Method**: `calculatePressure(hoursAwake:sleepDebt:) -> Double`
- **Formula**: `S(t) = (1 - e^(-0.055t)) * (1 + sleepDebt * 0.05)`

#### `Services/DopamineMultiplierCalculator.swift`
- **Purpose**: Calculates dopamine multiplier (motivation/spark)
- **Key Method**: `calculateMultiplier(context:) -> Double`
- **Factors**: Exercise (runner's high), caffeine neural drive, focus block completion (placeholder)

### 2. Models Layer

#### `Models/EnergyCalculationModels.swift` (Updated)
- **Added**: `PillarBreakdown` struct
- **Updated**: `EnergyScoreWithModifiers` to include optional `pillarBreakdown: PillarBreakdown?`

### 3. Managers Layer

#### `Managers/EnergyScoringEngine+Scientific.swift`
- **Purpose**: Extension to integrate scientific calculation into existing engine
- **Key Method**: `calculateScientificScore(context:) -> EnergyScoreWithModifiers`
- **Features**:
  - Backward compatibility mapping (maps scientific factors to old modifier buckets)
  - Integrates with existing TCM base calculation
  - Returns `EnergyScoreWithModifiers` with `pillarBreakdown` included

## Key Differences from Current System

### Current System (TCM-Based Modifiers)
```
Score = TCM_Base + Metabolic_Modifiers + Neural_Modifiers + Time_Decay
```
- Additive model
- Coffee adds energy directly
- Sleep debt is a penalty

### New Scientific System (Interference Model)
```
Physical_Energy = (Drive - Net_Pressure * 3.0) * Fuel - Tax
Final_Score = Physical_Energy * Hydration * Dopamine
```
- Multiplicative/interference model
- Coffee blocks sleep pressure (doesn't add energy)
- Sleep pressure subtracts from drive
- Metabolic constraints multiply energy

## Integration Points

### 1. To Use Scientific System

Replace the call in `EnergyScoringEngine.calculateEnergyScoreWithModifiers()`:

```swift
// Old:
let result = calculateEnergyScoreWithModifiers(context: context)

// New (option 1 - feature flag):
if useScientificSystem {
    let result = calculateScientificScore(context: context)
} else {
    let result = calculateEnergyScoreWithModifiers(context: context)
}

// New (option 2 - always use):
let result = calculateScientificScore(context: context)
```

### 2. Adaptive Learning Integration

Currently, the scientific system uses default `CrossTalkWeights()`. To integrate adaptive learning:

1. Add `adaptiveLearningEngine` property to `EnergyScoringEngine`
2. Update `calculateScientificScore()` to use:
   ```swift
   let weights = adaptiveLearningEngine?.getCurrentWeights() ?? CrossTalkWeights()
   ```

### 3. UI Integration

The system maintains backward compatibility by mapping scientific factors to old modifier buckets:
- `coffeeBonus` → `NeuralModifiers.coffee`
- `metabolicPenalty` → `EnergyMetabolicModifiers.meal`
- `exerciseBonus` → `NeuralModifiers.exercise`

For new UI features, use `pillarBreakdown` directly:
- `breakdown.circadianDrive` - Clock pillar
- `breakdown.metabolicEfficiency` - Battery efficiency
- `breakdown.neuralMultiplier` - Spark multiplier
- `breakdown.sleepPressure` - Net sleep pressure
- `breakdown.caffeineBlockade` - Adenosine blockade

## Testing Checklist

- [ ] Test with no health data (fasted state)
- [ ] Test with coffee consumption (verify blockade calculation)
- [ ] Test with meals (verify fuel and tax)
- [ ] Test with exercise (verify dopamine multiplier)
- [ ] Test with high sleep pressure (verify pressure impact)
- [ ] Test with onboarding temporary data
- [ ] Test future hour calculations
- [ ] Test historical hour calculations
- [ ] Verify scores stay in 0-6 range
- [ ] Compare results with current system

## Known Limitations

1. **Wake Time Calculation**: For historical/future dates, uses current effective wake time as approximation. Could be enhanced to get wake time for specific dates.

2. **Adaptive Learning**: Not yet integrated. Currently uses default weights.

3. **Focus Block Completion**: Placeholder in `DopamineMultiplierCalculator`. Needs integration with `FocusBlockManager`.

4. **Light Exposure**: Uses `LightExposureStorageManager.getRecord()`. May need enhancement for historical dates.

## Next Steps

1. **Feature Flag**: Add feature flag to toggle between old and new systems
2. **A/B Testing**: Compare results between systems
3. **Adaptive Learning**: Integrate `AdaptiveCrossTalkLearningEngine`
4. **UI Updates**: Add visualization for `PillarBreakdown`
5. **Documentation**: Update user-facing documentation
6. **Performance**: Profile and optimize if needed

## Scientific References

- **Borbély Two-Process Model**: Sleep pressure accumulation (Process S)
- **Adenosine Blockade**: Caffeine's mechanism of action
- **Metabolic Fuel**: Glucose availability and meal timing
- **Dopamine Dynamics**: Exercise and reward effects

## File Locations Summary

```
CircadianOptimizerApp/CircadianOptimizerApp/
├── Services/
│   ├── EnergyScientificLogic.swift                    [NEW]
│   ├── EnergyModifierCalculatorsScientific.swift      [NEW]
│   ├── HomeostaticPressureCalculator.swift            [NEW]
│   └── DopamineMultiplierCalculator.swift            [NEW]
├── Models/
│   └── EnergyCalculationModels.swift                  [UPDATED]
└── Managers/
    └── EnergyScoringEngine+Scientific.swift           [NEW]
```

## Migration Path

1. **Phase 1** (Current): Files created, ready for integration
2. **Phase 2**: Add feature flag, test in parallel
3. **Phase 3**: Gradual rollout (10% → 50% → 100%)
4. **Phase 4**: Remove old system if new system performs better


