# Energy Scoring Algorithm: Scientific Theory & Implementation

## Overview

The CircadianOptimizer app uses an advanced **Enhanced Energy Equation** that combines five weighted components to predict user energy levels with high accuracy. This system evolved from Traditional Chinese Medicine (TCM) principles and incorporates modern chronobiology, neuroscience, and adaptive machine learning.

## Core Algorithm Formula

```
Enhanced Energy Score = W₁×Circadian + W₂×Dopamine + W₃×Recovery + W₄×Caffeine + W₅×AttentionFatigue
```

### Default Component Weights (Baseline)
- **Circadian (W₁)**: 40% - Fundamental biological rhythm
- **Dopamine (W₂)**: 25% - Motivation and novelty effects
- **Recovery (W₃)**: 20% - Recovery sessions + exercise effects
- **Attention Fatigue (W₄)**: 15% - Cognitive load and session count
- **Caffeine (W₅)**: 10% - Caffeine timing and effects

*Weights are dynamically adapted based on user feedback through machine learning.*

---

## Component 1: Circadian Rhythm (40% baseline weight)

### Scientific Theory
Based on Traditional Chinese Medicine energy flow patterns and modern chronobiology research. Energy follows predictable waves throughout the day relative to wake time.

### Implementation
```swift
func calculateCircadianComponent(for hour: Int) -> Double {
    // 1. Base TCM energy score
    let systemScore = getTCMEnergyScore(for: hour)

    // 2. Onboarding preferences adjustment (50% weight)
    let onboardingAdjustment = getOnboardingEnergyAdjustmentGeneral(for: hour)
    var adjustedScore = systemScore + (onboardingAdjustment * 0.50)

    // 3. Sleep debt adjustment
    if let healthKit = healthKitManager, healthKit.sleepDebt > 0 {
        let sleepDebtHours = healthKit.sleepDebtHours
        let sleepPenalty = sleepDebtHours * 0.625 // AppConstants.SleepDebt.energyPenaltyPerHour
        adjustedScore = max(0.5, adjustedScore - sleepPenalty) // Minimum 0.5 energy
    }

    return adjustedScore
}
```

### TCM Energy Pattern (Wake-Relative)
```swift
func getTCMEnergyScore(for hour: Int) -> Double {
    var hoursAfterWake = hour - wakeHour
    if hoursAfterWake < 0 { hoursAfterWake += 24 }

    switch hoursAfterWake {
    case 0...1:   return 2.0  // Wake adjustment period
    case 2...4:   return 4.5  // Morning peak (cortisol + rising body temp)
    case 5...8:   return 5.5  // Primary peak (optimal focus window)
    case 9...12:  return 4.0  // Post-lunch sustained energy
    case 13...15: return 3.0  // Afternoon dip (natural circadian low)
    case 16...18: return 2.5  // Evening decline
    default:      return 1.5  // Pre-sleep wind down
    }
}
```

### Sleep Window Detection
```swift
private func isHourDuringSleep(hour: Int, sleepHour: Int, wakeHour: Int) -> Bool {
    if sleepHour < wakeHour {
        // Normal sleep (e.g., sleep 22:00, wake 6:00)
        return hour >= sleepHour && hour < wakeHour
    } else {
        // Cross-midnight sleep (e.g., sleep 23:00, wake 7:00)
        return hour >= sleepHour || hour < wakeHour
    }
}
```

---

## Component 2: Dopamine System (25% baseline weight)

### Scientific Theory
Dopamine drives motivation, focus, and task engagement. The system tracks:
- **Novelty**: New tasks/projects provide dopamine boost
- **Success**: Recent achievements increase engagement
- **Task Switching**: Frequent switching creates cognitive penalty

### Implementation
```swift
func calculateDopamineComponent() -> Double {
    guard let dopamineManager = dopamineManager else { return 3.0 } // Default neutral

    // Get dopamine energy boost (0.0 = no boost, 1.0 = maximum boost)
    let dopamineBoost = dopamineManager.getDopamineEnergyBoost()

    // Convert to 0-6 scale: base 3.0 + boost range of -1.5 to +2.5
    return 3.0 + (dopamineBoost * 2.5) - 1.5
}
```

### Novelty Calculation
- Tracks task/project repetition frequency
- User novelty ratings (1-5 scale) override automatic detection
- Activity-specific novelty sensitivity (creative work benefits more than administrative)

### Success Tracking
- Recent completion rate affects motivation
- Quality of completed blocks weighted by duration
- Success streaks provide compound benefits

---

## Component 3: Recovery System (20% baseline weight)

### Scientific Theory
Combines two recovery mechanisms:
1. **Recovery Sessions**: Meditation, breathing exercises, rest periods
2. **Exercise Effects**: Biphasic response pattern from exercise research

### Implementation
```swift
func calculateRecoveryComponent() -> Double {
    // 1. Recovery sessions effectiveness
    let recoverySessionBoost = recoveryManager?.getRecoveryEnergyBoost() ?? 0.0

    // 2. Biphasic exercise effects
    let exerciseEffect = calculateExerciseEnergyEffect()

    // Combine both sources (cap at 1.0)
    let combinedRecovery = min(1.0, recoverySessionBoost + exerciseEffect)

    // Convert to 0-6 scale: base 3.0 + boost up to +3.0
    return 3.0 + (combinedRecovery * 3.0)
}
```

### Exercise Biphasic Effect (Based on UCL 2024 Research)
```swift
func calculateExerciseEnergyEffect() -> Double {
    // Phase 1: Immediate fatigue (0-2 hours) - negative impact
    if hoursSinceExercise <= 2.0 {
        let fatigueDepth = intensityEstimate * 0.8 // Max 0.8 fatigue
        let recoveryProgress = hoursSinceExercise / 2.0 // 0 to 1 over 2 hours
        let currentFatigue = fatigueDepth * (1.0 - recoveryProgress)
        return -currentFatigue
    }

    // Phase 2: Cognitive boost (2-24 hours) - positive impact
    else if hoursSinceExercise <= 24.0 {
        let timeSince2Hours = hoursSinceExercise - 2.0
        let decay = max(0.0, 1.0 - (timeSince2Hours / 22.0)) // Decay over 22 hours
        let boost = intensityEstimate * 0.6 * decay // Max 0.6 boost
        return boost
    }

    return 0.0 // No effect beyond 24 hours
}
```

---

## Component 4: Caffeine System (10% baseline weight)

### Scientific Theory
Based on Institute of Medicine research showing caffeine effectiveness follows predictable patterns:
- **Peak Effect**: 1-2 hours after consumption
- **Duration**: 10+ hours with linear decay
- **Timing**: Optimal window 1.5-8 hours after wake (Huberman Protocol)

### Implementation
```swift
func calculateCaffeineComponent() -> Double {
    let activeCoffees = todayCoffees.filter { coffee in
        coffee.timestamp >= last10Hours // 10-hour effect window
    }

    var totalCaffeineEffect: Double = 0.0

    for coffee in activeCoffees {
        let hoursSinceConsumption = now.timeIntervalSince(coffee.timestamp) / 3600.0
        let caffeineAmount: Double = 150.0 // Standard coffee mg

        if hoursSinceConsumption <= 10.0 {
            let baseEffect = caffeineAmount / 150.0 // Normalize to 1.0
            let timeDecay = max(0.0, 1.0 - (hoursSinceConsumption / 10.0)) // Linear decay
            totalCaffeineEffect += baseEffect * timeDecay
        }
    }

    // Cap at 4 coffee equivalent, convert to 0-6 scale
    totalCaffeineEffect = min(totalCaffeineEffect, 4.0)
    return 3.0 + (totalCaffeineEffect * 0.75) // Base 3.0 + max boost +3.0
}
```

### Optimal Caffeine Window
```swift
static func getCaffeineWindow() -> (start: Date, end: Date) {
    let wakeTime = UserPreferencesManager.shared.wakeTime
    let caffeineStart = calendar.date(byAdding: .minute, value: 90, to: wakeTime) // +1.5 hours
    let caffeineEnd = calendar.date(byAdding: .hour, value: 8, to: wakeTime) // +8 hours
    return (start: caffeineStart, end: caffeineEnd)
}
```

---

## Component 5: Attention Fatigue (15% baseline weight)

### Scientific Theory
Attention is a finite cognitive resource that depletes with use. Different activities drain attention at different rates based on cognitive load.

### Implementation
```swift
func calculateAttentionFatigueComponent() -> Double {
    guard let attentionFatigueManager = attentionFatigueManager else { return 3.0 }

    // Get fatigue impact (0.0 = no reduction, 1.0 = maximum reduction)
    let fatigueImpact = attentionFatigueManager.getFatigueEnergyImpact()

    // Convert to 0-6 scale: start at 6.0 and reduce by fatigue
    return 6.0 - (fatigueImpact * 3.0) // Max reduction of 3 points
}
```

### Activity-Specific Fatigue Weights
```swift
let fatigueWeights: [FocusBlockType: Double] = [
    .deepWork: 0.35,      // Most demanding
    .learning: 0.30,      // High cognitive load
    .meeting: 0.15,       // Social/mental fatigue
    .creative: 0.12,      // Moderate demand
    .admin: 0.05,         // Low cognitive load
    .exercise: 0.03       // Physical, not mental
]
```

---

## Adaptive Learning System

### Three Learning Stages

#### Stage 1: Unified (Building Profile)
- **Threshold**: 0-19 feedback samples
- **Algorithm**: Simple averaging of all feedback
- **Features**: TCM base + onboarding preferences + sleep debt

#### Stage 2: Quality Weighted (Learning Patterns)
- **Threshold**: 20-99 samples + 5 hours covered
- **Algorithm**: Duration and recency weighting
- **Features**: All Stage 1 + quality confidence scoring

#### Stage 3: Context Aware (Expert Mode)
- **Threshold**: 100+ samples + 10 hours covered + 20% context usage
- **Algorithm**: Pattern detection and context analysis
- **Features**: All Stage 2 + day-of-week patterns + anomaly detection

### Weight Adaptation Algorithm

```swift
func learnWeights() {
    // Use recent samples for learning (last 100)
    let recentSamples = Array(predictionSamples.suffix(100))

    var weightAdjustments: [EnergyComponent: Double] = [:]

    for component in EnergyComponent.allCases {
        let componentLearning = calculateComponentLearning(for: component, samples: recentSamples)
        weightAdjustments[component] = componentLearning
    }

    // Apply conservative adjustments with gradient descent
    applyWeightAdjustments(weightAdjustments)
}

private func calculateComponentLearning(for component: EnergyComponent, samples: [PredictionSample]) -> Double {
    var totalAdjustment: Double = 0.0

    for sample in samples {
        let error = sample.predictionError
        let componentScore = sample.componentScores[component] ?? 0.0
        let currentWeight = sample.weightsUsed.weight(for: component)

        // Gradient-based adjustment: if error is positive and component was high, increase weight
        let gradientSignal = error * componentScore * learningRate // learningRate = 0.02
        totalAdjustment += gradientSignal
    }

    return totalAdjustment / Double(samples.count) // Average adjustment
}
```

### Prediction Accuracy Tracking
```swift
struct PredictionSample {
    let timestamp: Date
    let hour: Int
    let predictedScore: Double    // From weighted components
    let actualScore: Double      // From user feedback
    let componentScores: [EnergyComponent: Double]
    let weightsUsed: ComponentWeights

    var predictionError: Double {
        return actualScore - predictedScore
    }
}
```

---

## Performance Optimizations

### Caching Strategy
- **Energy Score Cache**: 30-second validity with sleep debt validation
- **Activity Score Cache**: Per-activity caching with conflict detection
- **Debouncing**: Prevent redundant calculations for same-second calls

### Instance Management
```swift
class EnergyScoringEngineManager {
    static let shared = EnergyScoringEngineManager()
    private var sharedEngine: EnergyScoringEngine?

    func getSharedEngine(
        energyProfileManager: EnergyDataManager,
        healthKitManager: HealthKitManager? = nil
    ) -> EnergyScoringEngine {
        // Singleton pattern with dependency injection
    }
}
```

---

## Known Issues & Fixes

### Issue: Unrealistic Bedtime Energy (54% at 22:00)
**Root Cause**: Sleep window detection bug in `isHourDuringSleep()` function
```swift
// BUGGY CODE:
if sleepHour < wakeHour {
    return hour >= sleepHour && hour < wakeHour // This excludes 22:00 when sleep=22, wake=6
}

// SHOULD BE:
if sleepHour <= wakeHour {
    return hour >= sleepHour || hour < wakeHour // Include cross-midnight sleep
}
```

**Additional Issue**: Component defaults too high
- Dopamine defaults to 3.0 (should be lower baseline)
- Attention fatigue starts at 6.0 (maximum score)
- Components add 15-18 points when they should total ~6 maximum

### Percentage Calculation Fix
Current UI shows raw scores (0-6) as percentages. Should convert:
```swift
func convertToPercentage(energyScore: Double) -> Int {
    return Int((energyScore / 6.0) * 100) // Convert 0-6 scale to 0-100%
}
```

---

## Research Citations

1. **Traditional Chinese Medicine Energy Flow**: Based on organ energy cycles and circadian patterns
2. **Exercise Biphasic Effects**: UCL 2024 study on cognitive benefits 2-24 hours post-exercise
3. **Caffeine Effectiveness**: Institute of Medicine research on 10-hour effectiveness window
4. **Circadian Optimization**: Huberman Lab protocols for wake-relative timing
5. **Attention Fatigue**: Cognitive load theory and mental resource depletion research

---

## File Locations

- **Main Engine**: `EnergyScoringEngine.swift:626-656` (Enhanced calculation)
- **Component Weights**: `ComponentWeights.swift:24-33` (Baseline weights)
- **Learning Stages**: `LearningStageEngine.swift:11-88` (Stage definitions)
- **Adaptive Manager**: `AdaptiveWeightManager.swift:129-147` (Weight learning)
- **Conflict Detection**: `ConflictDetectionService.swift:46-324` (Caching optimization)

This documentation serves as the complete specification for the CircadianOptimizer energy scoring algorithm, combining scientific research with practical implementation details.