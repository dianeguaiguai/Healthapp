# Energy Scoring and Activity Matching Architecture Documentation

## Overview

The Energy Scoring and Activity Matching system is the core intelligence layer of the CircadianOptimizer app. It transforms user feedback, biometric data, and temporal patterns into predictive energy scores and activity recommendations. The system employs multi-layered scoring algorithms combining Traditional Chinese Medicine (TCM) principles, personalized learning, sleep debt analysis, and context-aware adjustments.

## Table of Contents

1. [Data Flow Architecture](#data-flow-architecture)
2. [Core Components](#core-components)
3. [Energy Scoring Infrastructure](#energy-scoring-infrastructure)
4. [Activity Matching System](#activity-matching-system)
5. [Calculation Logic](#calculation-logic)
6. [Context-Aware System](#context-aware-system)
7. [Personalization Layers](#personalization-layers)
8. [File Structure](#file-structure)
9. [Caching and Performance](#caching-and-performance)
10. [Integration Points](#integration-points)
11. [Troubleshooting](#troubleshooting)

## Data Flow Architecture

```mermaid
graph TD
    A[User Feedback] --> B[EnergyDataManager]
    C[HealthKit Data] --> D[HealthKitManager]
    E[TCM Baseline] --> F[EnergyScoringEngine]
    G[User Preferences] --> H[UserPreferencesManager]

    B --> F
    D --> F
    H --> F

    F --> I[Base Energy Score]
    I --> J[Onboarding Adjustment]
    J --> K[Sleep Debt Penalty]
    K --> L[Adaptive Learning]
    L --> M[Final Energy Score]

    M --> N[Context Modifier]
    N --> O[Context-Aware Score]

    O --> P[Activity Matching]
    P --> Q[SmartRecommendationEngine]
    Q --> R[Time Recommendations]

    S[FocusBlockType] --> T[ActivityTypeMapper]
    T --> U[ActivityType]
    U --> P
```

## Core Components

### 1. EnergyScoringEngine.swift
- **Purpose**: Central scoring engine with multi-layered calculation
- **Location**: `/Managers/EnergyScoringEngine.swift` (779 lines)
- **Key Features**:
  - TCM baseline calculation
  - Personalized learning algorithms
  - Sleep debt integration
  - Activity-specific energy scoring
  - Performance caching

### 2. SmartRecommendationEngine.swift
- **Purpose**: Activity matching and time recommendation engine
- **Location**: `/Services/SmartRecommendationEngine.swift` (734 lines)
- **Key Features**:
  - Base activity demand calculation
  - Personalized activity matching
  - Time recommendation generation
  - TCM phase integration

### 3. EnergyDataManager.swift
- **Purpose**: Energy data coordination and profile management
- **Key Features**:
  - Activity energy profiles
  - Feedback history management
  - TCM score calculation
  - Profile persistence

### 4. ActivityTypeMapper
- **Purpose**: Maps between FocusBlockType and ActivityType enums
- **Activity Types**:
  - `.deepWork` - Cognitive challenges, creative work, decisions
  - `.creative` - Creative work, artistic activities
  - `.administrative` - Email, planning, organizational tasks
  - `.physical` - Exercise, movement, sports activities
  - `.social` - Meetings, collaboration, family time
  - `.learning` - Skill practice, study, knowledge consolidation
  - `.recovery` - NSDR, meditation, light activities

## Energy Scoring Infrastructure

### Multi-Layered Scoring Algorithm

The energy scoring system uses a sophisticated 4-layer calculation:

#### Layer 1: TCM Baseline Score
```swift
func getUserEnergyScore(for hour: Int) -> Double {
    // 1. Base TCM energy score
    let systemScore = getTCMEnergyScore(for: hour)

    // Wake-time relative calculation
    var hoursAfterWake = hour - wakeHour
    if hoursAfterWake < 0 { hoursAfterWake += 24 }

    switch hoursAfterWake {
    case 0..<1: return 1.5   // Sleep inertia
    case 1..<2: return 2.5   // Cortisol surge
    case 2..<4: return 4.5   // Peak alertness
    case 4..<6: return 4.0   // High performance
    case 6..<8: return 3.0   // Afternoon dip
    case 8..<10: return 4.0  // Second peak
    case 10..<12: return 3.5 // Evening decline
    case 12..<14: return 2.5 // Pre-sleep wind down
    case 14..<16: return 1.5 // Sleep window
    default: return 1.5      // Deep sleep
    }
}
```

#### Layer 2: Onboarding Adjustment (50% weight)
```swift
// 2. Onboarding preferences adjustment (50% weight)
let onboardingAdjustment = getOnboardingEnergyAdjustmentGeneral(for: hour)
var onboardingAdjustedScore = systemScore + (onboardingAdjustment * 0.50)
```

#### Layer 3: Sleep Debt Penalty
```swift
// 3. Sleep debt adjustment
if let sleepDebt = getCurrentSleepDebt(), sleepDebt > 0 {
    let sleepDebtPenalty = calculateSleepDebtPenalty(sleepDebt)
    onboardingAdjustedScore = max(1.0, onboardingAdjustedScore - sleepDebtPenalty)
}
```

#### Layer 4: Adaptive Learning
```swift
// 4. Apply adaptive learning based on feedback history
let adaptiveLearning = getAdaptiveLearningAdjustment(for: hour)
let finalScore = onboardingAdjustedScore + adaptiveLearning
```

### Activity-Specific Energy Scoring

```swift
func getUserActivityEnergyScore(for activityType: FocusBlockType, at time: Date) -> Double {
    let hour = Calendar.current.component(.hour, from: time)
    let minute = Calendar.current.component(.minute, from: time)

    // Get activity-specific profile
    guard let profile = energyProfileManager.activityEnergyProfiles[activityType]?[hour] else {
        return getUserEnergyScore(for: hour) // Fallback to general
    }

    // Linear interpolation for minute-level precision
    let nextHour = (hour + 1) % 24
    let nextProfile = energyProfileManager.activityEnergyProfiles[activityType]?[nextHour]

    if let nextProfile = nextProfile {
        let weight = Double(minute) / 60.0
        return profile.averageScore * (1.0 - weight) + nextProfile.averageScore * weight
    }

    return profile.averageScore
}
```

## Activity Matching System

### Base Activity Demand

Activity demands are research-based and represent objective energy requirements:

```swift
static func getBaseActivityDemand(for activity: ActivityType) -> Double {
    switch activity {
    case .deepWork:
        return 5.75  // Highest cognitive load (sustained System 2 thinking)
    case .creative:
        return 5.0   // High cognitive but flow-accessible
    case .learning:
        return 5.25  // High memory encoding cost
    case .physical:
        return 5.25  // High physical + activation energy
    case .social:
        return 4.5   // High emotional labor (personalizable)
    case .administrative:
        return 3.0   // Low cognitive, moderate willpower
    case .recovery:
        return 1.0   // Minimal energy by design
    }
}
```

### Activity Match Calculation

#### Basic Match Algorithm
```swift
static func calculateActivityMatch(energyScore: Double, activityType: ActivityType) -> Double {
    let requirement = getBaseActivityDemand(for: activityType)
    let difference = abs(energyScore - requirement)
    let maxDifference = 5.0  // Maximum possible difference (6.0 - 1.0)
    let compatibility = max(0.0, 1.0 - (difference / maxDifference))
    return compatibility * 100  // Convert to percentage
}
```

#### Personalized Match Algorithm
```swift
static func calculatePersonalizedActivityMatch(
    energyScore: Double,
    activityType: ActivityType,
    hour: Int,
    energyProfileManager: EnergyDataManager
) -> Double {
    let personalizedDemand = getPersonalizedActivityDemand(
        for: activityType,
        hour: hour,
        energyProfileManager: energyProfileManager
    )

    let difference = abs(energyScore - personalizedDemand)
    let maxDifference = 5.5  // Slightly larger due to personalization range

    let compatibility = max(0.0, 1.0 - (difference / maxDifference))
    return compatibility * 100
}
```

## Context-Aware System

### Context-Aware Energy Scoring

The system applies contextual modifiers based on detected environmental and personal factors:

```swift
func getContextAwareEnergyScore(
    for activityType: FocusBlockType,
    at time: Date,
    includeContext: Bool = true
) -> ContextAdjustedResult {
    // Get base energy score
    let baseScore = getUserActivityEnergyScore(for: activityType, at: time)

    guard includeContext else {
        return ContextAdjustedResult(
            originalScore: baseScore,
            adjustedScore: baseScore,
            totalAdjustment: 0.0,
            appliedModifiers: [],
            detectedTags: []
        )
    }

    // Apply context modifiers
    let result = contextModifier.applyContextModifiers(
        baseScore: baseScore,
        activityType: activityType,
        time: time,
        energyProfileManager: energyProfileManager
    )

    return result
}
```

### Context Modifier Types

Context modifiers adjust energy scores based on:
- **Environmental factors**: Weather, air quality, location
- **Personal state**: Stress levels, recent activities, social context
- **Temporal patterns**: Time since last meal, exercise, social interaction
- **Biometric data**: Heart rate variability, sleep quality metrics

## Personalization Layers

### Layer 1: Onboarding Preferences
- Explicit user inputs during app setup
- Morning vs. evening person preferences
- High-energy activity preferences
- Sleep schedule preferences

### Layer 2: Feedback-Based Learning
- Performance vs. energy correlations
- Success pattern recognition
- Difficulty adjustment learning
- Time-specific preference patterns

### Layer 3: Adaptive Demand Calculation
```swift
static func getPersonalizedActivityDemand(
    for activity: ActivityType,
    hour: Int,
    energyProfileManager: EnergyDataManager
) -> Double {
    // 1. Base demand (universal)
    let baseDemand = getBaseActivityDemand(for: activity)

    // 2. Onboarding adjustment
    let onboardingAdjustment = getOnboardingDemandAdjustment(for: activity)

    // 3. Affinity adjustment (learned from feedback)
    let affinityAdjustment = calculateAffinityAdjustment(
        for: activity,
        hour: hour,
        energyProfileManager: energyProfileManager
    )

    // 4. Combine with bounds
    let personalizedDemand = baseDemand + onboardingAdjustment + affinityAdjustment

    return max(1.0, min(6.5, personalizedDemand))
}
```

### Affinity Learning
```swift
private static func calculateAffinityAdjustment(
    for activity: ActivityType,
    hour: Int,
    energyProfileManager: EnergyDataManager
) -> Double {
    // Get historical feedback for this activity at this hour
    guard let profile = energyProfileManager.activityEnergyProfiles[focusBlockType]?[hour],
          profile.samples >= 5 else {
        return 0.0  // Need minimum 5 samples
    }

    // Calculate affinity gap for each feedback point
    var affinityGaps: [Double] = []

    for feedback in feedbackHistory {
        guard let performanceScore = feedback.performanceScore else { continue }

        let energyScore = Double(feedback.energyScore)
        let performance = Double(performanceScore)

        // Affinity gap: positive = overperformed, negative = underperformed
        let gap = performance - energyScore
        affinityGaps.append(gap)
    }

    let avgAffinityGap = affinityGaps.reduce(0, +) / Double(affinityGaps.count)

    // Convert to demand adjustment
    // Positive gap (overperform) → lower demand
    // Negative gap (underperform) → higher demand
    let demandAdjustment = -avgAffinityGap * 0.3

    return max(-1.0, min(1.0, demandAdjustment))
}
```

## Calculation Logic

### Sleep Debt Integration
```swift
private func calculateSleepDebtPenalty(_ sleepDebt: TimeInterval) -> Double {
    let hoursOfDebt = sleepDebt / 3600.0

    switch hoursOfDebt {
    case 0..<0.5:
        return 0.0  // No penalty for < 30 min debt
    case 0.5..<1.0:
        return 0.2  // Light penalty
    case 1.0..<2.0:
        return 0.5  // Moderate penalty
    case 2.0..<3.0:
        return 1.0  // Significant penalty
    default:
        return 1.5  // Severe penalty for 3+ hours debt
    }
}
```

### Learning Stage Progression
```swift
enum LearningStage {
    case unified        // Basic TCM + onboarding (first 2 weeks)
    case qualityWeighted // Add performance feedback (weeks 3-6)
    case contextAware   // Full context integration (week 7+)
}
```

## File Structure

### Core Infrastructure
```
Managers/
├── EnergyScoringEngine.swift         # Core scoring engine (779 lines)
├── EnergyDataManager.swift          # Data coordination and profiles
└── HealthKitManager.swift           # Biometric data integration

Services/
├── SmartRecommendationEngine.swift  # Activity matching (734 lines)
├── SmartSuggestionEngine.swift      # Context-aware suggestions
└── UnifiedEnergyService.swift       # Service orchestration

Utils/
├── EnergyHelpers.swift              # Energy conversion utilities
├── ContextTimingOptimizer.swift     # Context-aware timing
└── ContextEnergyModifier.swift      # Context adjustment logic
```

### Models and Types
```
Models/
├── ScheduleModels.swift             # ActivityType enum definition
├── EnergyModels.swift               # Energy data structures
└── AnalyticsModels.swift            # Result model definitions
```

### Integration Components
```
Views/Coach/Components/
├── SmartSuggestionCard.swift        # Energy-aware UI components
├── EnergyProfileChart.swift         # Energy visualization
└── ActivityMatchingView.swift       # Match percentage display
```

## Caching and Performance

### Energy Score Caching
```swift
private var energyScoreCache: [Int: (score: Double, timestamp: Date, sleepDebt: TimeInterval)] = [:]
private var activityEnergyScoreCache: [String: (score: Double, timestamp: Date, sleepDebt: TimeInterval)] = [:]
private let cacheValidityDuration: TimeInterval = 30 // 30 seconds
```

### Cache Invalidation Triggers
- Sleep data changes (sleep debt affects all scores)
- New feedback submission
- Time-based expiration (30 seconds)
- Learning stage transitions
- User preference updates

### Performance Optimizations
- Minute-level linear interpolation for smooth transitions
- Background calculation threads for heavy computations
- Batch processing of historical data analysis
- Efficient feedback history querying

## Integration Points

### HealthKit Integration
```swift
private func setupSleepDebtObserver(manager: HealthKitManager) {
    manager.$currentSleepDebt
        .sink { [weak self] newSleepDebt in
            self?.invalidateEnergyScoreCache()
        }
        .store(in: &cancellables)
}
```

### Focus Block Manager Integration
- Real-time energy scoring during active sessions
- Post-session feedback integration
- Performance correlation analysis
- Activity completion tracking

### Smart Suggestions Integration
```swift
private static func calculateActivityMatchPercentage(
    for activity: FocusBlockType,
    at time: Date,
    energyDisplayMode: Bool,
    energyProfileManager: EnergyDataManager,
    includeContext: Bool = true
) -> Double {
    if energyDisplayMode && includeContext {
        let energyScoringEngine = EnergyScoringEngine(
            energyProfileManager: energyProfileManager,
            healthKitManager: healthKitManager
        )

        let contextResult = energyScoringEngine.getContextAwareEnergyScore(
            for: activity,
            at: time,
            includeContext: true
        )

        let match = SmartRecommendationEngine.calculateActivityMatch(
            energyScore: contextResult.adjustedScore,
            activityType: ActivityTypeMapper.activityType(for: activity)
        )

        return Double(match)
    }
    // ... fallback logic
}
```

## Troubleshooting

### Common Issues

#### 1. Inconsistent Energy Scores
**Symptoms**: Energy scores fluctuating unexpectedly
**Causes**:
- Cache invalidation issues
- Sleep debt calculation errors
- Incorrect wake time settings
**Debug**: Check `energyScoreCache` timestamps and sleep debt values

#### 2. Poor Activity Matching
**Symptoms**: Low match percentages for appropriate activities
**Causes**:
- Insufficient feedback data (< 5 samples)
- Incorrect activity demand mappings
- Onboarding preference mismatches
**Debug**: Verify `activityEnergyProfiles` data and sample counts

#### 3. Context Modifiers Not Applied
**Symptoms**: Context-aware scores same as base scores
**Causes**:
- `includeContext: false` parameter
- Missing context detection logic
- ContextEnergyModifier initialization issues
**Debug**: Check `ContextAdjustedResult.appliedModifiers` array

#### 4. Sleep Debt Integration Failures
**Symptoms**: Energy scores not affected by poor sleep
**Causes**:
- HealthKit permission issues
- Sleep data parsing errors
- Cache not invalidating on sleep updates
**Debug**: Verify HealthKit sleep data availability and observer setup

### Debug Logging

Key debug points for troubleshooting:
```swift
print("🔋 EnergyScoringEngine: Base TCM score for hour \(hour): \(systemScore)")
print("🔋 Onboarding adjustment: \(onboardingAdjustment)")
print("🔋 Sleep debt penalty: \(sleepDebtPenalty)")
print("🔋 Adaptive learning adjustment: \(adaptiveLearning)")
print("🔋 Final energy score: \(finalScore)")

print("🎯 Activity match for \(activityType): \(compatibility * 100)%")
print("🎯 Energy score: \(energyScore), Demand: \(requirement), Difference: \(difference)")

print("🔍 Context-aware result: Original=\(result.originalScore), Adjusted=\(result.adjustedScore)")
print("🔍 Applied modifiers: \(result.appliedModifiers.map { $0.source })")
```

### Performance Monitoring
- Track cache hit rates for optimization
- Monitor calculation times for bottlenecks
- Analyze feedback data completeness
- Verify learning stage progression timing

---

*Last updated: November 2024*
*Documentation reflects the multi-layered energy scoring and activity matching system implementation*