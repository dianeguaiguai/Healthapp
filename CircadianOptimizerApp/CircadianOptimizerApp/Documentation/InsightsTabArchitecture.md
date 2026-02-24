# Insights Tab Architecture Documentation

## Overview

The Insights Tab provides goal-centric analytics and recommendations to help users optimize their energy patterns and achieve their personal objectives. It transforms raw focus block data into actionable insights through sophisticated analysis engines.

## Table of Contents

1. [Data Flow Architecture](#data-flow-architecture)
2. [Core Components](#core-components)
3. [Analysis Infrastructure](#analysis-infrastructure)
4. [Goal-Specific Logic](#goal-specific-logic)
5. [Key Metrics Definitions](#key-metrics-definitions)
6. [File Structure](#file-structure)
7. [Calculation Logic](#calculation-logic)
8. [Troubleshooting](#troubleshooting)

## Data Flow Architecture

```mermaid
graph TD
    A[Focus Block Data] --> B[EnergyDataManager]
    C[HealthKit Data] --> D[HealthKitManager]
    E[User Goals] --> F[GoalManager]

    B --> G[EnergyProblemDetector]
    D --> G
    B --> H[ProtocolOptimizationEngine]
    B --> I[PatternDetector]

    G --> J[Goal-Specific Filtering]
    H --> J
    I --> J

    J --> K[GoalRecommendationMapper]
    K --> L[Insights UI]

    F --> J
    F --> L
```

## Core Components

### 1. Main Views

#### InsightsView.swift
- **Purpose**: Main entry point for insights tab
- **Responsibilities**:
  - Goal selection and period filtering
  - View coordination and navigation
  - Empty state handling
- **Key Features**:
  - Horizontal goal pill selector
  - Week period segmented control
  - Loading test data functionality

#### GoalDetailView.swift
- **Purpose**: Container for goal-specific analysis sections
- **Responsibilities**:
  - Shared analyzer orchestration
  - Analysis timing coordination
  - State synchronization
- **Architecture Pattern**: Shared state with dependency injection

### 2. Analysis Sections

#### GoalDiagnosticsView.swift
- **Purpose**: "What's Working vs What's Not" section
- **Displays**:
  - Goal-specific success highlights
  - Filtered problem detection
  - Root cause analysis (for Energy Optimization)
- **Filtering**: Problems filtered based on goal relevance

#### GoalRecommendationsView.swift
- **Purpose**: "How Can I Improve?" section
- **Displays**:
  - Goal-specific actionable recommendations
  - Fallback guidance for insufficient data
  - Impact/effort badges
- **Sources**: Protocol optimizations, pattern insights, problem-based recommendations

## Analysis Infrastructure

### 1. Problem Detection

#### EnergyProblemDetector.swift
- **Minimum Data Requirement**: 10 focus blocks within 14 days
- **Analysis Window**: Rolling 14-day period
- **Problem Types Detected**:
  - `energyDecline`: Declining energy trend over time
  - `energyVolatility`: Unpredictable energy fluctuations
  - `schedulingProblems`: Suboptimal timing choices
  - `sleepEnergyDisconnect`: Poor sleep-energy correlation
  - `chronotypeMisalignment`: Schedule mismatched with natural rhythm
  - `consistentLowPerformance`: Persistent below-baseline performance
  - `recoveryDeficit`: Insufficient recovery between sessions

### 2. Pattern Analysis

#### PatternDetector.swift
- **Purpose**: Identifies recurring patterns in focus data
- **Analysis Areas**:
  - Time-of-day performance patterns
  - Energy level consistency
  - Activity type effectiveness
  - Duration optimization

#### ProtocolOptimizationEngine.swift
- **Purpose**: Generates schedule and protocol improvements
- **Optimization Categories**:
  - `scheduling`: Timing adjustments
  - `duration`: Session length optimization
  - `recovery`: Break and recovery recommendations
  - `activity`: Task type suggestions

### 3. Root Cause Analysis

#### RootCauseDiagnosticEngine.swift
- **Purpose**: Diagnoses underlying causes of energy mismatches
- **Data Sources**: Energy data, HealthKit, coffee logs, external factors
- **Analysis Output**: Prioritized list of potential root causes with confidence scores

## Goal-Specific Logic

### Energy Optimization
- **Focus Areas**: Energy patterns, circadian alignment, sustainability
- **Relevant Problems**: `energyDecline`, `energyVolatility`, `schedulingProblems`, `sleepEnergyDisconnect`, `chronotypeMisalignment`
- **Success Metrics**:
  - Activity-Energy Match Score ≥60%
  - Timing Alignment Score ≥50%
  - Energy Consistency ≤30%
- **Recommendations**: Schedule optimization, energy tracking, morning routines

### Peak Performance
- **Focus Areas**: Performance gaps, peak hour utilization, quality metrics
- **Relevant Problems**: `consistentLowPerformance`, `schedulingProblems`, `chronotypeMisalignment`, `recoveryDeficit`
- **Success Metrics**:
  - Performance Gap ≥2.0 points
  - Peak Hour Utilization ≥60%
  - High Energy Performance Average ≥4.0/5
- **Recommendations**: Performance tracking, condition optimization, peak window identification

### Focus Consistency
- **Focus Areas**: Habit building, completion rates, routine establishment
- **Relevant Problems**: `consistentLowPerformance`, `recoveryDeficit`, `energyVolatility` (reframed)
- **Success Metrics**:
  - Weekly Focus Target Achievement ≥80%
  - Consistency Days Per Week ≥5
  - Completion Rate ≥75%
  - Current Streak ≥5 days
- **Problem Reframing**: Energy issues become "Focus Session Quality Declining"
- **Recommendations**: Habit building, environment optimization, routine consistency

### Work-Life Balance
- **Focus Areas**: Sustainability, recovery, holistic wellness
- **Relevant Problems**: `sleepEnergyDisconnect`, `recoveryDeficit`, `energyDecline` (reframed)
- **Success Metrics**:
  - Self-Care Score ≥60/100
  - Average Sleep Hours ≥7.0
  - Exercise Frequency ≥3/week
  - Recovery Blocks ≥3/week
  - Hydration Progress ≥80%
- **Problem Reframing**: Energy issues become "Sleep-Life Balance Misalignment"
- **Recommendations**: Life balance tracking, recovery scheduling, HealthKit integration

## Key Metrics Definitions

### Core Metrics

#### Activity-Energy Match Score
```swift
// Percentage of work sessions where activity difficulty aligns with energy level
let matchScore = (alignedSessions / totalSessions) * 100
```

#### Timing Alignment Score
```swift
// Percentage of work scheduled during optimal energy windows
let alignmentScore = (optimalTimingSessions / totalSessions) * 100
```

#### Energy Consistency
```swift
// Standard deviation of energy levels (lower = more consistent)
let consistency = standardDeviation(energyLevels)
```

#### Performance Gap
```swift
// Difference between peak and valley performance ratings
let gap = maxPerformanceRating - minPerformanceRating
```

#### Peak Hour Utilization
```swift
// Percentage of important work done during identified peak hours
let utilization = (peakHourImportantWork / totalImportantWork) * 100
```

#### Completion Rate
```swift
// Percentage of focus sessions completed successfully
let completionRate = (completedSessions / totalSessions) * 100
```

### Analysis Thresholds

| Metric | Threshold | Category |
|--------|-----------|----------|
| Minimum Data Points | 10 blocks | Analysis Requirement |
| Analysis Window | 14 days | Rolling Period |
| Energy Decline Threshold | 0.5 points | Problem Detection |
| Volatility Threshold | 1.5 std dev | Problem Detection |
| Performance Gap Minimum | 2.0 points | Success Criterion |
| Consistency Days Target | 5 days/week | Success Criterion |

## File Structure

### Main Entry Points
```
Views/Coach/
├── InsightsView.swift              # Main insights tab
└── Components/
    ├── GoalDetailView.swift        # Goal-specific container
    ├── GoalDiagnosticsView.swift   # Problem detection display
    └── GoalRecommendationsView.swift # Recommendation display
```

### Analysis Services
```
Services/
├── EnergyProblemDetector.swift     # Problem detection engine
├── GoalRecommendationMapper.swift  # Goal-specific mapping
├── ProtocolOptimizationEngine.swift # Schedule optimization
├── EnergyMismatchAnalyzer.swift    # Energy pattern analysis
└── RootCauseDiagnosticEngine.swift # Root cause analysis

Utils/
└── PatternDetector.swift           # Pattern recognition
```

### Data Management
```
Managers/
├── GoalManager.swift              # Goal progress tracking
├── EnergyDataManager.swift        # Energy data coordination
├── FocusBlockManager.swift        # Focus session management
└── HealthKitManager.swift         # Health data integration
```

### Supporting Infrastructure
```
Models/
├── EnergyModels.swift             # Energy data structures
├── GoalModels.swift               # Goal-related models
└── AnalyticsModels.swift          # Analysis result models

Views/Coach/Components/
├── GoalMetricsDashboard.swift     # Metrics visualization
├── GoalPatternAnalysisView.swift  # Pattern display
└── Various visualization components
```

## Calculation Logic

### Problem Detection Algorithm

1. **Data Collection**
   ```swift
   // Get recent focus blocks with energy data
   let recentBlocks = getRecentBlocks(focusBlockManager: focusBlockManager)
   let validBlocks = recentBlocks.filter { $0.reportedEnergyLevel != nil }

   // Minimum data requirement
   guard validBlocks.count >= minimumDataPoints else { return }
   ```

2. **Energy Decline Detection**
   ```swift
   let energyScores = blocks.compactMap { $0.reportedEnergyLevel }
   let midPoint = energyScores.count / 2
   let firstHalf = Array(energyScores[0..<midPoint])
   let secondHalf = Array(energyScores[midPoint...])

   let firstAverage = firstHalf.reduce(0, +) / Double(firstHalf.count)
   let secondAverage = secondHalf.reduce(0, +) / Double(secondHalf.count)

   let decline = firstAverage - secondAverage
   if decline > declineThreshold {
       // Create energy decline problem
   }
   ```

3. **Goal-Specific Filtering**
   ```swift
   func getGoalSpecificProblems(from allProblems: [EnergyProblem], for goal: UserGoal) -> [EnergyProblem] {
       switch goal {
       case .energyOptimization:
           return allProblems.filter {
               [.energyDecline, .energyVolatility, .schedulingProblems,
                .sleepEnergyDisconnect, .chronotypeMisalignment].contains($0.type)
           }
       // ... other goal filters
       }
   }
   ```

### Recommendation Generation

1. **Data-Driven Recommendations**
   ```swift
   // Generated from detected problems
   for problem in goalFilteredProblems {
       let recommendation = mapProblemToRecommendation(problem, for: goal)
       recommendations.append(recommendation)
   }
   ```

2. **Fallback Recommendations**
   ```swift
   // When insufficient data for analysis
   if recommendations.isEmpty {
       recommendations.append(contentsOf: getFallbackRecommendations(for: goal))
   }
   ```

3. **Priority Scoring**
   ```swift
   // Sort by impact-to-effort ratio
   return recommendations.sorted { rec1, rec2 in
       let score1 = rec1.impactPotential * (1.0 - rec1.effortRequired)
       let score2 = rec2.impactPotential * (1.0 - rec2.effortRequired)
       return score1 > score2
   }
   ```

## SwiftUI Architecture Notes

### View Identity Management
```swift
// Critical: Force new view instances per goal to prevent state sharing
GoalDetailView(goal: goal, period: selectedPeriod)
    .id("\(goal.rawValue)-\(selectedPeriod.rawValue)")
```

### Shared State Pattern
```swift
// Parent view creates shared analyzers
@StateObject private var problemDetector = EnergyProblemDetector()
@StateObject private var recommendationMapper = GoalRecommendationMapper()

// Child views receive analyzers as dependencies
GoalDiagnosticsView(
    problemDetector: problemDetector,
    // ... other dependencies
)
```

### Analysis Coordination
```swift
// Parent coordinates analysis timing
@State private var analysisComplete = false

// Children only render after analysis completes
if analysisComplete {
    GoalDiagnosticsView(...)
    GoalRecommendationsView(...)
} else {
    ProgressView("Analyzing patterns...")
}
```

## Troubleshooting

### Common Issues

1. **Same recommendations across goals**
   - **Cause**: SwiftUI view reuse without proper `.id()`
   - **Fix**: Ensure GoalDetailView has unique identifier

2. **Empty recommendations**
   - **Cause**: Insufficient focus block data (<10 blocks)
   - **Fix**: User needs to complete more focus sessions with energy feedback

3. **No problems detected**
   - **Cause**: Analysis thresholds not met or recent data missing
   - **Check**: Verify focus blocks have `reportedEnergyLevel` data

4. **Race conditions**
   - **Cause**: Child views loading before parent analysis completes
   - **Fix**: Use `analysisComplete` state coordination

### Debug Logging

Key debug points for troubleshooting:
```swift
print("🔄 GoalDetailView body rendered for goal: \(goal.rawValue)")
print("🔍 Total focus blocks: \(focusManager.focusBlocks.count)")
print("🔍 Blocks with energy data: \(blocks.count)")
print("🔍 After analysis - detected problems: \(problemDetector.detectedProblems.count)")
print("🔍 Filtered problems for \(goal.rawValue): \(detectedProblems.count)")
```

### Performance Considerations

- Analysis runs once per goal switch (not continuously)
- Results cached within view lifecycle
- Heavy computations performed on background queue where possible
- SwiftUI view recreation minimized through proper state management

---

*Last updated: November 2024*
*Documentation reflects the goal-specific insights architecture implementation*