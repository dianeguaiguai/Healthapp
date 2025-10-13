# Critical Path Refactoring Recommendations

Based on codebase analysis after completing Phase 1-3 refactoring.

**Analysis Date**: 2025-10-12
**Completed**: Services refactoring (ConflictDetection, EnergyScoring)
**Next Priority**: Manager consolidation and View decomposition

---

## 🔴 Priority 1: FocusBlockManager Decomposition (CRITICAL)

### Problem
**FocusBlockManager.swift** - 2,234 lines, 365+ properties/methods

**"God Object" Anti-Pattern**: Doing too many things:
- Focus block CRUD operations
- Energy profile management (general + activity-specific)
- Energy insights and analytics
- Feedback triggering
- Caching logic
- Adaptive learning system
- Sleep integration
- Calendar sync

### Impact
- ⚠️ Hard to maintain (changes affect many areas)
- ⚠️ Hard to test (too many dependencies)
- ⚠️ Hard to understand (2,234 lines)
- ⚠️ Tight coupling with 5+ other managers

### Recommendation: Split into 3 Managers

#### 1. FocusBlockManager (Core)
**Responsibility**: Focus block CRUD only
- Add/update/delete focus blocks
- Get active block
- Basic conflict checking (via ConflictDetectionService)
- Calendar sync
- ~400-500 lines

#### 2. EnergyProfileManager (Already exists, expand)
**Responsibility**: Energy profile storage and retrieval
- Store hourly energy profiles
- Store activity-specific energy profiles
- Provide raw energy data to scoring services
- ~300-400 lines

#### 3. EnergyAnalyticsManager (New)
**Responsibility**: Energy insights and analytics
- Weekly energy patterns
- Energy insights generation
- Trend analysis
- Coaching recommendations
- ~400-500 lines

### Benefits
- ✅ Single Responsibility Principle
- ✅ Easier to test in isolation
- ✅ Clear separation of concerns
- ✅ Easier to maintain and extend

### Estimated Time
**4-6 hours** over 2 sessions

### Risk Level
🟡 **MEDIUM** (many dependencies, but well-defined interfaces)

---

## 🟠 Priority 2: Energy Manager Consolidation

### Problem
**3 separate energy-related managers** with overlapping responsibilities:
- `EnergyManager.swift` - 266 lines
- `EnergyProfileManager.swift` - 225 lines
- `EnergyScoringEngine.swift` - 351 lines
- **Total**: 842 lines across 3 files

### Current Separation Issues
- EnergyManager: Color mapping, level conversion (presentation logic)
- EnergyProfileManager: Profile storage (data layer)
- EnergyScoringEngine: Minute-level interpolation (scoring logic)
- **Problem**: Unclear boundaries, some duplication

### Recommendation: Consolidate into 2 Managers

#### 1. EnergyDataManager (Rename EnergyProfileManager)
**Responsibility**: Energy data storage and retrieval
- Store/load energy profiles
- Store/load activity-specific profiles
- Provide raw data access
- ~300 lines

#### 2. EnergyCalculationService (Merge EnergyManager + EnergyScoringEngine)
**Responsibility**: Energy calculations and presentation
- Minute-level interpolation (from EnergyScoringEngine)
- Energy level conversion
- Color mapping for UI
- Integrate with existing EnergyScoringService (Phase 2)
- ~400 lines

### Benefits
- ✅ Clear separation: Data vs Calculation
- ✅ Remove duplication
- ✅ Better integration with Phase 2 services
- ✅ Easier to understand

### Estimated Time
**3-4 hours** in 1 session

### Risk Level
🟢 **LOW** (clear boundaries, good abstractions)

---

## 🟠 Priority 3: Achievement/Progress Manager Consolidation

### Problem
**3 managers for achievements/progress**:
- `UnifiedAchievementManager.swift` - 523 lines
- `UnifiedProgressManager.swift` - 253 lines
- `GoalManager.swift` - 639 lines
- **Total**: 1,415 lines

**Why "Unified" if there are 2?**
- Likely historical: First had separate achievement types, then unified, but kept both managers

### Recommendation: Consolidate into 2 Managers

#### 1. AchievementProgressManager (Merge Unified*)
**Responsibility**: XP, levels, achievements, streaks
- XP tracking and level-ups
- Achievement unlocking
- Streak tracking
- Progress analytics
- ~600-700 lines

#### 2. GoalManager (Keep, enhance)
**Responsibility**: User-defined goals only
- Goal CRUD
- Goal progress tracking
- Goal completion
- Goal reminders
- ~400-500 lines

### Benefits
- ✅ Clear separation: System rewards vs User goals
- ✅ Remove "Unified" ambiguity
- ✅ Reduce confusion
- ✅ Easier to maintain

### Estimated Time
**3-4 hours** in 1 session

### Risk Level
🟢 **LOW** (mostly renaming and moving code)

---

## 🟡 Priority 4: Large View Decomposition

### Problem
**Multiple massive view files**:
- `EnergyInsightsView.swift` - 2,551 lines (!)
- `ScheduleView.swift` - 1,597 lines
- `TCMClockComponents.swift` - 1,275 lines
- `EnergyPerformanceChart.swift` - 1,160 lines

### Recommendation: Extract Sub-Components

#### EnergyInsightsView.swift (2,551 lines → 300 lines)
**Extract** to separate files in `/Views/Coach/Components/`:
- `EnergyHeatmapCard.swift` (exists - 440 lines)
- `WeeklyEnergyChart.swift` (new)
- `EnergyTrendAnalysis.swift` (new)
- `PersonalizedCoachingTips.swift` (new)
- `OptimizationSuggestions.swift` (new)

**Keep in EnergyInsightsView.swift**:
- Layout and coordination only
- ~300 lines

#### ScheduleView.swift (1,597 lines → 400 lines)
**Extract** to `/Views/Schedule/Components/`:
- `ScheduleHeaderView.swift` (new)
- `TodayTomorrowPicker.swift` (new)
- `ScheduleConflictBanner.swift` (new)
- `EmptyScheduleView.swift` (new)
- Keep only: Main layout and state management

#### TCMClockComponents.swift (1,275 lines → 200 lines per component)
**Split into separate files**:
- `TCMClockView.swift` - Main clock display
- `TCMOrganClockView.swift` - Organ clock variant
- `TCMClockLegend.swift` - Legend component
- `TCMClockHelpers.swift` - Shared utilities

### Benefits
- ✅ Easier to navigate codebase
- ✅ Better SwiftUI preview performance
- ✅ Reusable components
- ✅ Easier to test individual components
- ✅ Faster compile times

### Estimated Time
**6-8 hours** over 2-3 sessions

### Risk Level
🟢 **LOW** (mostly moving code, minimal logic changes)

---

## 🟢 Priority 5: Notification Manager Simplification

### Problem
**2 notification managers**:
- `NotificationManager.swift` - 550 lines (system notifications)
- `InAppNotificationManager.swift` - ~100 lines (in-app banners)

### Recommendation: Keep Separate (Already Good!)

These are **correctly separated** by concern:
- NotificationManager: OS-level push notifications
- InAppNotificationManager: UI-level banners/toasts

**Action**: No refactoring needed, just document the distinction.

### Estimated Time
**15 minutes** (add comments)

---

## 📊 Prioritization Matrix

| Priority | Item | Impact | Effort | Risk | ROI |
|----------|------|--------|--------|------|-----|
| 🔴 P1 | FocusBlockManager Split | High | High | Medium | ⭐⭐⭐⭐⭐ |
| 🟠 P2 | Energy Manager Consolidation | Medium | Medium | Low | ⭐⭐⭐⭐ |
| 🟠 P3 | Achievement Consolidation | Medium | Medium | Low | ⭐⭐⭐⭐ |
| 🟡 P4 | View Decomposition | Medium | High | Low | ⭐⭐⭐ |
| 🟢 P5 | Notification Docs | Low | Low | None | ⭐⭐ |

---

## 🎯 Recommended Execution Order

### Session 1 (4-6 hours): FocusBlockManager Decomposition
1. Create EnergyAnalyticsManager
2. Move energy insights logic from FocusBlockManager
3. Move analytics methods
4. Update dependencies
5. Test critical flows

### Session 2 (3-4 hours): Energy Manager Consolidation
1. Create EnergyCalculationService
2. Merge EnergyManager + EnergyScoringEngine
3. Rename EnergyProfileManager → EnergyDataManager
4. Update all consumers
5. Remove old files

### Session 3 (3-4 hours): Achievement Consolidation
1. Create AchievementProgressManager
2. Merge UnifiedAchievementManager + UnifiedProgressManager
3. Update GoalManager dependencies
4. Test XP/achievement flows

### Session 4 (3-4 hours): View Decomposition (Part 1)
1. Extract EnergyInsightsView components
2. Extract ScheduleView components
3. Test UI rendering

### Session 5 (3-4 hours): View Decomposition (Part 2)
1. Split TCMClockComponents
2. Final cleanup
3. Documentation

**Total**: 16-22 hours over 5 sessions

---

## 🚦 Traffic Light Guide

### 🟢 Safe to Start Now
- Priority 2: Energy Manager Consolidation (low risk)
- Priority 3: Achievement Consolidation (low risk)
- Priority 5: Notification Docs (trivial)

### 🟡 Requires Planning
- Priority 1: FocusBlockManager Split (many dependencies)
- Priority 4: View Decomposition (large scope)

### 🔴 Prerequisites Required
- None (all recommendations are independent)

---

## 💡 Quick Wins (Can Do First)

### 1. Document Notification Managers (15 min)
Add clear comments explaining the separation.

### 2. Extract 1-2 Components from EnergyInsightsView (1 hour)
Start small: Extract EnergyHeatmapCard if not already done.

### 3. Create EnergyAnalyticsManager Stub (30 min)
Create the empty manager structure before moving logic.

---

## 📈 Expected Benefits After Completion

### Code Quality
- ✅ Average file size: 2,000 lines → 400-500 lines
- ✅ Clear separation of concerns
- ✅ Single Responsibility Principle throughout

### Maintainability
- ✅ Easier to locate code
- ✅ Faster to understand new areas
- ✅ Safer to make changes

### Developer Experience
- ✅ Faster compile times (smaller files)
- ✅ Better SwiftUI previews (isolated components)
- ✅ Easier onboarding for new developers

### Testing
- ✅ Easier to write unit tests
- ✅ Better test isolation
- ✅ Clearer test structure

---

## 🤔 Not Recommended (Why These Aren't Priority)

### CalendarManager (OK as-is)
- Clear responsibility (calendar integration)
- Reasonable size
- Good abstraction
- **Action**: Keep as-is

### HealthKitManager (OK as-is)
- External API wrapper (complexity is external)
- Clear boundary
- **Action**: Keep as-is

### UserPreferencesManager (OK as-is)
- Simple key-value store
- No business logic
- **Action**: Keep as-is

---

## 📝 Notes

- Start with low-risk items (P2, P3) to build confidence
- FocusBlockManager (P1) is highest value but requires careful planning
- View decomposition (P4) is optional but improves quality of life
- All recommendations are **independent** - can be done in any order
- Each session has clear rollback point (git commits)

---

## 🎉 Success Criteria

After completing all priorities:

**Code Metrics**:
- ✅ No file > 800 lines
- ✅ Manager count: 19 → 17 (-2)
- ✅ Average manager size: 400-500 lines
- ✅ Clear separation of concerns

**Developer Experience**:
- ✅ Faster to locate code
- ✅ Easier to understand
- ✅ Faster compile times
- ✅ Better previews

**Architecture**:
- ✅ Single Responsibility Principle
- ✅ Clear boundaries
- ✅ Testable components
- ✅ No "God Objects"

---

**Next Steps**: Review priorities with team, pick starting point, begin with Session 1 or quick wins.
