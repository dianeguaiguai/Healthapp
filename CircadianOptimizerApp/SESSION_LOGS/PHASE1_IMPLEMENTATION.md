# Phase 1 Implementation - Goal Integration

## Overview
Phase 1 focused on Profile Tab redesign and enhanced goal selection system. This phase established the foundation for the new energy-centric goal system.

## Implementation Date
January 2025

## Phase 1.1: Profile Tab Redesign (Complete ✅)

### Objectives
- Transform Profile tab from settings-focused to dashboard-focused
- Move Learning Journey from Coach to Profile
- Create Achievement Stats section
- Move all settings to a modal

### Files Created

#### 1. **SimplifiedLearningJourneyCard.swift** (360 lines)
**Location**: `Views/Profile/Components/SimplifiedLearningJourneyCard.swift`

**Purpose**: Compact learning journey display for Profile dashboard

**Key Features**:
- Shows current stage (Newcomer → Beginner → Intermediate → Advanced → Expert)
- Displays progress percentage to next milestone
- Next milestone preview
- Opens detailed modal with full stats
- Stage calculation based on completed focus blocks

**Stage Progression**:
```swift
Newcomer: 0-2 blocks
Beginner: 3-9 blocks
Intermediate: 10-19 blocks
Advanced: 20-49 blocks
Expert: 50+ blocks
```

**Integration**: Displayed in Profile tab, opens `LearningJourneyDetailModal` on tap

---

#### 2. **AchievementStatsCard.swift** (450 lines)
**Location**: `Views/Profile/Components/AchievementStatsCard.swift`

**Purpose**: Display key achievement metrics on Profile dashboard

**Key Features**:
- 3 primary metrics: Focus Blocks, Day Streak, Energy Score
- Energy optimization score calculation (TCM vs reported energy alignment)
- Circle chart visualization for completion rates
- Opens detailed modal with comprehensive statistics

**Energy Score Formula**:
```swift
alignment = max(0, 1.0 - (energyDiff / 6.0))
energyScore = (totalAlignment / blockCount) * 100
```

**Integration**: Uses `FocusBlockManager` and `StreakManager` as `@EnvironmentObject`

---

#### 3. **GoalManagementCard.swift** (165 lines - Phase 1.1 version)
**Location**: `Views/Profile/Components/GoalManagementCard.swift`

**Purpose**: Basic goal display card (placeholder for Phase 1.2)

**Features**:
- Shows existing ProductivityGoal if any
- "Coming soon" messaging for enhanced features
- Opens `GoalInfoSheet` with future feature details

**Note**: Completely replaced in Phase 1.2

---

#### 4. **SettingsModal.swift** (630 lines)
**Location**: `Views/Profile/SettingsModal.swift`

**Purpose**: Consolidate ALL settings from ProfileView into a modal

**Sections**:
1. **Preferences**
   - Location Settings
   - Health & Fitness
   - Notifications (with sub-categories)
   - Calendar Access
   - Dark Mode
   - Energy System Info

2. **About**
   - Version info
   - Credits

3. **Developer**
   - Debug options
   - Test data

4. **Data Management**
   - Reset data
   - Export data

**Integration**: Full-screen modal accessed via gear button in Profile header

---

### Files Modified

#### 1. **ProfileView.swift**
**Changes**:
- Removed ~500 lines of settings sections
- Added gear button to open SettingsModal
- Changed subtitle to "Your personal dashboard and progress"
- New structure:
  ```
  - User Info Header
  - GoalManagementCard
  - SimplifiedLearningJourneyCard
  - AchievementStatsCard
  ```
- Reduced from 677 lines to 127 lines (80% reduction)

**Before/After**:
```swift
// BEFORE (677 lines)
ProfileView {
  UserInfo
  Settings Section 1
  Settings Section 2
  Settings Section 3
  ...
}

// AFTER (127 lines)
ProfileView {
  UserInfo + Gear Button
  GoalManagementCard
  SimplifiedLearningJourneyCard
  AchievementStatsCard
}
```

---

#### 2. **EnergyInsightsView.swift** (Coach tab)
**Changes**:
- Removed `LearningJourneyCard()` at line 78
- Learning Journey now exclusive to Profile tab
- No duplication between Coach and Profile

---

### Build Fixes (Phase 1.1)

#### Error 1: Method not found - getTCMEnergyScore
**Location**: `AchievementStatsCard.swift` lines 101, 394

**Error**:
```
type 'SmartRecommendationEngine' has no member 'getTCMEnergyScore'
```

**Fix**:
```swift
// BEFORE
SmartRecommendationEngine.getTCMEnergyScore(for: hour)

// AFTER
focusBlockManager.getTCMEnergyScore(for: hour)
```

---

#### Error 2: Enum case not found - inProgress
**Location**: `AchievementStatsCard.swift` line 350

**Error**:
```
type 'FocusBlockManager.FocusBlockStatus' has no member 'inProgress'
```

**Fix**:
```swift
// BEFORE
.inProgress

// AFTER
.active
```

**Verification**: Checked `FocusBlockManager.swift` enum showing cases: `scheduled`, `active`, `completed`

---

### Result
✅ **BUILD SUCCEEDED** (Phase 1.1) - Only warnings, no errors

---

## Phase 1.2: Enhanced Goal System (Complete ✅)

### Objectives
- Replace ProductivityGoal with new UserGoal enum
- Implement GoalManager for baseline tracking
- Create enhanced goal selection UI
- Integrate progress tracking system

### Files Created

#### 1. **UserGoal.swift** (295 lines)
**Location**: `Models/UserGoal.swift`

**Purpose**: New energy-centric goal model replacing ProductivityGoal

**Goals Defined**:
1. **Energy Optimization** (Blue)
   - Icon: `bolt.fill`
   - Focus: Maximize energy efficiency throughout the day

2. **Peak Performance** (Orange)
   - Icon: `chart.line.uptrend.xyaxis`
   - Focus: Achieve best results during high-energy periods

3. **Focus Consistency** (Purple)
   - Icon: `target`
   - Focus: Build reliable focus block habits

4. **Work-Life Balance** (Emerald Green)
   - Icon: `scale.3d`
   - Focus: Optimize energy for both work and personal time

**Key Properties per Goal**:
```swift
var icon: String
var color: Color
var whatItMeans: String
var howWeHelp: [String]
var measurableMetrics: [String]
var expectedOutcomes: [String]
var shortDescription: String
```

**Supporting Structures**:
- `GoalProgress`: Tracks baseline and current metrics
- `BaselineMetrics`: 8 metrics captured at baseline
- `CurrentMetrics`: 8 metrics for progress comparison
- `WeeklyProgressSnapshot`: Historical progress tracking

---

#### 2. **GoalManager.swift** (470 lines)
**Location**: `Managers/GoalManager.swift`

**Purpose**: Singleton manager for goal tracking, baseline establishment, and progress calculation

**Key Features**:
- Goal selection/deselection (max 4 goals)
- Baseline establishment (requires 5+ completed focus blocks)
- 8 different metrics calculation
- Weekly progress snapshots
- Persistence via UserDefaults

**Metrics Calculated**:
1. **energyOptimizationScore**: TCM vs reported energy alignment
   ```swift
   alignment = max(0, 1.0 - (energyDiff / 6.0))
   score = (totalAlignment / blockCount) * 100
   ```

2. **energyCrashFrequency**: Energy drops of 2+ levels
   ```swift
   crashes / totalBlocks * 100
   ```

3. **peakHourUtilization**: % of blocks in peak hours
   ```swift
   blocksInPeakHours / totalBlocks * 100
   ```

4. **peakHourPerformanceQuality**: Average energy in peak hours
   ```swift
   averageEnergyInPeak / 6.0 * 100
   ```

5. **completionRate**: % of completed blocks
   ```swift
   completedBlocks / totalBlocks * 100
   ```

6. **balanceScore**: Distribution across time periods
   ```swift
   max(0, min(100, (1.0 - normalizedVariance) * 100))
   ```

7. **workEnergyRatio**: Work hours (9-17) vs total
   ```swift
   workHourBlocks / totalBlocks
   ```

8. **currentStreak**: From StreakManager

**Key Methods**:
```swift
func selectGoal(_ goal: UserGoal)
func deselectGoal(_ goal: UserGoal)
func checkAndEstablishBaseline(for goal: UserGoal)
func updateProgress(for goal: UserGoal)
func checkAndPerformWeeklyUpdate()
func getBaselineProgress(for goal: UserGoal) -> (current: Int, required: Int)
```

**Persistence Keys**:
- `userSelectedGoals_v2`
- `goalProgresses_v2`
- `lastWeeklyGoalUpdate`

**Architecture**:
- Weak reference to `FocusBlockManager` (set via `setFocusBlockManager()`)
- Direct reference to `StreakManager.shared`
- Combine observers for focus block changes

---

#### 3. **EnhancedGoalCard.swift** (265 lines)
**Location**: `Views/Onboarding/Components/EnhancedGoalCard.swift`

**Purpose**: Detailed goal selection card with comprehensive goal information

**Features**:
- Shows goal icon, title, whatItMeans
- Displays first 2 items from howWeHelp
- Displays first 2 items from expectedOutcomes
- "See all benefits" button opens GoalDetailSheet
- Selection indicator (checkmark.circle.fill vs circle)
- Color-coded border when selected

**GoalDetailSheet**:
- Full goal details
- All howWeHelp items
- All measurableMetrics
- All expectedOutcomes
- Baseline info (5 blocks requirement)

---

### Files Modified

#### 1. **GoalsStepView.swift**
**Location**: `Views/Onboarding/GoalsStepView.swift`

**Changes**:
```swift
// BEFORE
@State private var selectedGoals: Set<ProductivityGoal> = []
@ObservedObject private var prefs = UserPreferencesManager.shared

// AFTER
@State private var selectedGoals: Set<UserGoal> = []
@ObservedObject private var goalManager = GoalManager.shared
```

**New Features**:
- Goal count indicator: "\(selectedGoals.count) of 4 goals selected"
- "Clear All" button
- Max 4 goals with haptic warning if limit reached
- Uses `EnhancedGoalCard` component
- Introduction message about energy-focused goals

**Save Logic**:
```swift
// BEFORE
userPrefs.selectedGoals = selectedGoals

// AFTER
for goal in selectedGoals {
    goalManager.selectGoal(goal)
}
```

---

#### 2. **GoalManagementCard.swift**
**Location**: `Views/Profile/Components/GoalManagementCard.swift`

**Complete Rewrite**: 165 lines → 282 lines

**New Features**:
- Shows baseline progress: "3/5" for establishing baseline
- Shows improvement progress: "15%" after baseline established
- Color-coded progress bars
- `GoalProgressRow` component for individual goal display
- `GoalSelectionModal` for managing goals from Profile
- Status messages: "Establishing baseline...", "Good improvement", etc.

**GoalProgressRow Structure**:
```swift
VStack {
  HStack {
    Icon + Goal Name
    Progress % or Baseline Count
  }
  Progress Bar (colored by goal)
  Status Message
}
```

**Progress Status Messages**:
- 30%+: "Excellent progress! Keep it up!"
- 15-29%: "Good improvement, you're on track"
- 5-14%: "Making progress, stay consistent"
- 1-4%: "Starting to see improvement"
- 0%: "Continue tracking to see progress"
- No baseline: "Establishing baseline..."

---

#### 3. **UserPreferencesManager.swift**
**Location**: `Managers/UserPreferencesManager.swift`

**Removed**:
- `@Published var selectedGoals: Set<ProductivityGoal>`
- `var primaryGoal: ProductivityGoal` computed property
- `loadGoals()` method
- `saveGoals()` method
- `migrateGoalsIfNeeded()` method
- `hasGoal()` method
- `toggleGoal()` method
- `getGoalNames()` method
- ProductivityGoal extension (displayDescription, coachingFocus)

**Removed Keys**:
- `selectedGoals`
- `legacyUserGoals`
- `hasMigratedGoals`

**Updated**:
- `generateMagicMoment()`: Now uses default `.clarity` goal instead of `primaryGoal`

**Rationale**: Goal management completely moved to `GoalManager`

---

#### 4. **EditProfileView.swift**
**Location**: `Views/Profile/EditProfileView.swift`

**Changes**:
```swift
// BEFORE
@State private var selectedGoals: Set<ProductivityGoal>
ForEach(ProductivityGoal.allCases, id: \.self)

// AFTER
@ObservedObject private var goalManager = GoalManager.shared
@State private var selectedGoals: Set<UserGoal>
ForEach(UserGoal.allCases, id: \.self)
```

**New Features**:
- Max 4 goals enforcement with haptic warning
- Uses goal.color instead of fixed .primaryRed
- Uses goal.whatItMeans instead of goal.description

**Save Logic**:
```swift
// Remove deselected goals
for goal in goalManager.selectedGoals {
    if !selectedGoals.contains(goal) {
        goalManager.deselectGoal(goal)
    }
}

// Add newly selected goals
for goal in selectedGoals {
    if !goalManager.selectedGoals.contains(goal) {
        goalManager.selectGoal(goal)
    }
}
```

---

#### 5. **EnergyInsightsView.swift**
**Location**: `Shared/EnergyInsightsView.swift`

**Changes**:

**getGoalContextMessage()**:
```swift
// BEFORE
let primaryGoal = userPrefs.primaryGoal
switch primaryGoal {
    case .sleep: ...
    case .clarity: ...
    case .performance: ...
    case .stress: ...
}

// AFTER
let goalManager = GoalManager.shared
if goalManager.selectedGoals.isEmpty {
    return "Set your goals in the Profile tab..."
}
let goalNames = goalManager.selectedGoals.map { $0.rawValue }.joined(separator: ", ")
return "Your goals: \(goalNames)"
```

**getActionSuggestion()**:
```swift
// BEFORE
let primaryGoal = userPrefs.primaryGoal
switch primaryGoal {
    case .sleep: return "Great energy for exercise..."
    case .clarity: return "Schedule deep work..."
    case .performance: return "Tackle demanding tasks..."
    case .stress: return "Optimize this peak time..."
}

// AFTER
let goalManager = GoalManager.shared
if goalManager.hasGoal(.energyOptimization) || goalManager.hasGoal(.peakPerformance) {
    return "Tackle your most demanding tasks..."
} else if goalManager.hasGoal(.focusConsistency) {
    return "Schedule a 90-minute deep work block..."
} else {
    return "This is your peak energy time..."
}
```

---

#### 6. **MainAppView.swift**
**Location**: `Views/MainAppView.swift`

**Addition**:
```swift
.onAppear {
    // ... existing setup code ...

    // Phase 1.2: Set up GoalManager with FocusBlockManager
    GoalManager.shared.setFocusBlockManager(focusBlockManager)

    // ... rest of setup code ...
}
```

---

#### 7. **ContentView.swift**
**Location**: `ContentView.swift`

**Addition**:
```swift
.onAppear {
    // Set up GoalManager with FocusBlockManager for onboarding
    GoalManager.shared.setFocusBlockManager(focusBlockManager)
}
```

---

### Build Fixes (Phase 1.2)

#### Error 1: FocusBlockManager has no member 'shared'
**Location**: `GoalManager.swift` line 13

**Error**:
```
type 'FocusBlockManager' has no member 'shared'
```

**Root Cause**: `FocusBlockManager` is not a singleton

**Fix**:
```swift
// BEFORE
private let focusBlockManager = FocusBlockManager.shared

// AFTER
private weak var focusBlockManager: FocusBlockManager?

// Added method:
func setFocusBlockManager(_ manager: FocusBlockManager) {
    self.focusBlockManager = manager
    setupObservers()
}
```

**Additional Changes**: Added `guard let` checks throughout all methods that access `focusBlockManager`

---

#### Error 2: UserPreferencesManager has no member 'primaryGoal'
**Location**: `EnergyInsightsView.swift` lines 2349, 2423

**Error**:
```
value of type 'UserPreferencesManager' has no dynamic member 'primaryGoal'
```

**Root Cause**: `primaryGoal` removed in Phase 1.2

**Fix**: Updated both methods to use `GoalManager` instead

---

### Result
✅ **BUILD SUCCEEDED** (Phase 1.2) - Only warnings, no errors

---

## Summary

### Phase 1.1 Accomplishments
- ✅ Transformed Profile tab into dashboard (80% code reduction)
- ✅ Created compact Learning Journey card
- ✅ Created Achievement Stats card with energy scoring
- ✅ Moved all settings to modal
- ✅ Eliminated Learning Journey duplication

### Phase 1.2 Accomplishments
- ✅ Created 4 new energy-centric goals
- ✅ Implemented comprehensive GoalManager with 8 metrics
- ✅ Created enhanced goal selection UI
- ✅ Integrated progress tracking with color-coded progress bars
- ✅ Removed ProductivityGoal system entirely
- ✅ Updated all references throughout codebase

### Total Files Created: 7
1. SimplifiedLearningJourneyCard.swift
2. AchievementStatsCard.swift
3. SettingsModal.swift
4. UserGoal.swift
5. GoalManager.swift
6. EnhancedGoalCard.swift
7. GoalManagementCard.swift (rewritten)

### Total Files Modified: 7
1. ProfileView.swift (677 → 127 lines)
2. EnergyInsightsView.swift (2 method updates)
3. GoalsStepView.swift (ProductivityGoal → UserGoal)
4. UserPreferencesManager.swift (removed goal management)
5. EditProfileView.swift (updated to UserGoal)
6. MainAppView.swift (added GoalManager setup)
7. ContentView.swift (added GoalManager setup)

### Key Metrics
- **Lines Added**: ~2,700 lines
- **Lines Removed**: ~1,200 lines
- **Net Change**: +1,500 lines
- **Build Status**: ✅ SUCCESS
- **Warnings**: 35 (deprecation warnings, unused variables)
- **Errors**: 0

---

## Next Steps: Phase 2
Phase 2 will focus on baseline integration and component reuse, including weekly progress tracking and cross-goal synergy analysis.
