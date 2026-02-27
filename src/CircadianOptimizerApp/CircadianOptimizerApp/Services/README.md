# Services Layer

This directory contains centralized business logic services that consolidate duplicate code and provide single sources of truth for core functionality.

## Overview

As part of Phase 2 incremental refactoring, these services extract and consolidate logic that was previously duplicated across 4-5 different files, reducing code duplication by ~200+ lines and providing consistent behavior.

## Services

### 1. ConflictDetectionService

**Purpose**: Single source of truth for detecting scheduling conflicts between focus blocks and calendar events.

**Consolidates**:
- `UnifiedSuggestionEngine.hasConflict` (27 lines)
- `FocusBlockManager.hasConflict` (100 lines)
- `OptimalScheduleEngine` inline checks (15 lines)
- `ConflictEvaluator.evaluate` (24 lines)

**Key Features**:
- ✅ Handles completed blocks (they don't occupy time)
- ✅ Uses `actualEndTime` for blocks stopped early
- ✅ Cross-day conflict detection
- ✅ Block and event ID exclusion
- ✅ Tomorrow's events properly fetched
- ✅ Protocol-based for testing

**Usage Example**:

```swift
// Initialize service
let conflictService = ConflictDetectionService(
    focusBlockManager: focusBlockManager,
    calendarManager: calendarManager
)

// Simple conflict check
let hasConflict = conflictService.hasConflict(
    startTime: Date(),
    duration: 60 * 60, // 1 hour
    excludingBlockId: nil,
    excludingEventIds: []
)

// Detailed conflict information
let result = conflictService.detectConflicts(
    startTime: Date(),
    duration: 60 * 60,
    excludingBlockId: nil,
    excludingEventIds: []
)

if result.hasAnyConflict {
    print("Found \(result.conflictCount) conflicts")
    print("Focus blocks: \(result.conflictingBlocks.count)")
    print("Calendar events: \(result.conflictingEvents.count)")
}

// Find next available slot
if let nextSlot = conflictService.findNextAvailableSlot(
    after: Date(),
    duration: 60 * 60,
    maxSearchHours: 12
) {
    print("Next available time: \(nextSlot)")
}
```

**Edge Cases Handled**:
1. **Completed Blocks**: `status == .completed` blocks are skipped
2. **Early Stops**: Uses `actualEndTime` instead of `startTime + duration`
3. **Cross-Day**: Properly handles blocks spanning midnight
4. **Updates**: Can exclude current block when updating
5. **Synced Events**: Can exclude calendar events created by focus blocks

### 2. EnergyScoringService

**Purpose**: Single source of truth for calculating energy scores and activity matches.

**Consolidates**:
- `UnifiedSuggestionEngine.calculateEnergyScore` (13 lines)
- `SmartSuggestionEngine.calculateActivityMatchPercentage` (25 lines)
- `OptimalScheduleEngine` inline scoring (3 lines)

**Key Features**:
- ✅ Supports both energy modes (User Activity vs TCM)
- ✅ Integrates with `SmartRecommendationEngine`
- ✅ Uses `ActivityTypeMapper` for conversions
- ✅ References `FocusBlockConstants` for thresholds
- ✅ Protocol-based for testing
- ✅ Batch operations for efficiency

**Usage Example**:

```swift
// Create service from user preferences
let scoringService = EnergyScoringFactory.createFromPreferences(
    focusBlockManager: focusBlockManager
)

// Calculate energy score for specific activity
let score = scoringService.calculateEnergyScore(
    for: .deepWork,
    at: Date()
)

// Check match quality
if scoringService.isGoodMatch(score: score) {
    print("Good time for deep work!")
}

// Find best activity for current time
let (bestActivity, bestScore) = scoringService.findBestActivity(at: Date())
print("Best activity: \(bestActivity) with score \(bestScore)")

// Get all activity scores
let allScores = scoringService.calculateScoresForAllActivities(at: Date())
for (activity, score) in allScores {
    print("\(activity): \(score)%")
}

// Find peak energy hours
let peakHours = scoringService.findPeakEnergyHours(
    startDate: Date(),
    endDate: Date().addingTimeInterval(12 * 3600),
    minimumScore: 60.0
)

// Get optimal times for specific activity
let optimalTimes = scoringService.getOptimalTimesForActivity(
    .deepWork,
    on: Date(),
    topN: 3
)
```

**Energy Modes**:
- **User Activity Mode** (`energyDisplayMode = true`): Uses personalized energy profile learned from focus block performance
- **TCM Mode** (`energyDisplayMode = false`): Uses Traditional Chinese Medicine organ clock theory

## Migration Guide

### From Old Code to New Services

#### Conflict Detection

**Before** (UnifiedSuggestionEngine):
```swift
// Duplicate implementation with inconsistencies
private func hasConflict(startTime: Date, duration: TimeInterval) -> Bool {
    let hasFocusBlockConflict = focusBlockManager.focusBlocks.contains { block in
        guard block.status != .completed else { return false }
        // ... 20 more lines
    }
    // ... calendar check
}
```

**After**:
```swift
// Single line using service
let hasConflict = conflictService.hasConflict(
    startTime: startTime,
    duration: duration
)
```

#### Energy Scoring

**Before** (SmartSuggestionEngine):
```swift
// Duplicate implementation
private static func calculateActivityMatchPercentage(
    for activity: FocusBlockManager.FocusBlockType,
    at time: Date,
    energyDisplayMode: Bool,
    focusBlockManager: FocusBlockManager
) -> Double {
    let rawEnergyScore: Double
    if energyDisplayMode {
        // ... 25 lines
    }
    // ...
}
```

**After**:
```swift
// Single line using service
let score = scoringService.calculateEnergyScore(for: activity, at: time)
```

## Testing

Both services implement protocols for easy testing:

```swift
// Mock conflict detection for tests
class MockConflictDetector: ConflictDetectionProtocol {
    var shouldHaveConflict = false

    func hasConflict(startTime: Date, duration: TimeInterval,
                    excludingBlockId: UUID?, excludingEventIds: Set<String>) -> Bool {
        return shouldHaveConflict
    }

    func detectConflicts(...) -> ConflictResult {
        // Mock implementation
    }
}

// Mock energy scoring for tests
class MockEnergyScorer: EnergyScoringProtocol {
    var mockScore: Double = 75.0

    func calculateEnergyScore(for activity: FocusBlockManager.FocusBlockType,
                             at time: Date) -> Double {
        return mockScore
    }

    // ...
}
```

## Benefits

### Code Reduction
- **Conflict Detection**: 4 implementations → 1 service (~150 lines saved)
- **Energy Scoring**: 3 implementations → 1 service (~60 lines saved)
- **Total**: ~210 lines of duplicate code eliminated

### Consistency
- ✅ Same logic everywhere
- ✅ Same edge case handling
- ✅ Same bug fixes benefit all consumers

### Maintainability
- ✅ Single place to update logic
- ✅ Clear documentation
- ✅ Protocol-based for flexibility

### Testability
- ✅ Protocol-based design
- ✅ Dependency injection
- ✅ Easy to mock

## Next Steps (Future Phases)

### Phase 3: Migration
- Migrate `UnifiedSuggestionEngine` to use services
- Migrate `SmartFocusBlockCreator` to use services
- Remove old duplicate implementations
- Add feature flags for gradual rollout

### Phase 4: Additional Services
- `SuggestionOrchestrationService`: Consolidate suggestion generation
- `ValidationService`: Centralize validation rules
- `SchedulingService`: High-level scheduling operations

### Phase 5: Performance
- Add caching layer to services
- Implement index-based conflict detection
- Async/await for expensive operations

## Architecture Principles

These services follow key principles:

1. **Single Responsibility**: Each service has one clear purpose
2. **Protocol-Oriented**: Interfaces defined by protocols
3. **Dependency Injection**: Dependencies passed in constructor
4. **Testability**: Easy to mock and test
5. **Documentation**: Comprehensive docs and examples
6. **Constants**: Uses `FocusBlockConstants` for magic numbers
7. **Type Safety**: Strong typing with clear models

## File Structure

```
Services/
├── README.md                           (this file)
├── ConflictDetectionService.swift      (246 lines)
└── EnergyScoringService.swift          (281 lines)
```

## Related Files

These services depend on:
- `/Managers/FocusBlockManager.swift` - Focus block data
- `/Managers/CalendarManager.swift` - Calendar event data
- `/Mappers/ActivityTypeMapper.swift` - Type conversions
- `/Constants/FocusBlockConstants.swift` - Thresholds and defaults
- `/Models/ScheduleModels.swift` - ActivityType enum
- `SmartRecommendationEngine` - Activity matching algorithm

## Questions or Issues?

See the comprehensive refactoring analysis in the project root or session logs for detailed information about the refactoring strategy and risk mitigation.
