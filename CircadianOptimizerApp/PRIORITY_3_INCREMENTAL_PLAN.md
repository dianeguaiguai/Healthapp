# Priority 3: Achievement/Progress Manager Consolidation
## Safe, Step-by-Step Migration Plan

**Date**: 2025-10-14
**Scope**: Merge UnifiedAchievementManager + UnifiedProgressManager → AchievementProgressManager
**Risk Level**: 🟢 LOW - Mostly renaming and moving code
**Total Estimated Time**: 3-4 hours over 3 sessions

---

## 🎯 Goal

**Problem**: Two "Unified" managers that are tightly coupled
- `UnifiedAchievementManager.swift` (523 lines) - Achievements, learning, celebrations
- `UnifiedProgressManager.swift` (253 lines) - Aggregates data from achievement system
- **Issue**: Why "Unified" if there are two? They should be one!

**Solution**: Merge into single `AchievementProgressManager`
- Clear responsibility: System rewards (XP, levels, achievements, streaks)
- Keep `GoalManager` separate (user-defined goals)

---

## 📊 Current State

### UnifiedAchievementManager.swift (523 lines)
**Responsibilities**:
- Primary achievements (goal-based milestones)
- Supporting achievements (tool usage)
- Learning progression stages
- Achievement celebration system
- Persistence

**Dependencies**:
- FocusBlockManager (weak)
- GoalManager
- StreakManager

**Used by** (7 files):
- UnifiedProgressManager
- UnifiedProgressCard
- GoalManagementCard
- AchievementStatsCard
- AchievementProgressBanner
- AchievementCelebrationView
- Self-reference

### UnifiedProgressManager.swift (253 lines)
**Responsibilities**:
- Aggregates XP/Level from XPLevelSystem
- Aggregates achievements from UnifiedAchievementManager
- Aggregates streaks from StreakManager
- Aggregates goals from GoalManager
- Provides unified progress view

**Dependencies**:
- XPLevelSystem
- UnifiedAchievementManager ⚠️ (tight coupling!)
- StreakManager
- GoalManager

**Used by** (5 files):
- UnifiedProgressCard
- GoalManagementCard
- AchievementStatsCard
- AchievementProgressBanner
- Self-reference

### GoalManager.swift (639 lines)
**Responsibilities**:
- User-defined goal selection
- Baseline establishment
- Progress tracking
- Weekly updates

**Status**: ✅ Keep as-is (separate concern)

---

## 🎯 Target Architecture

```
┌────────────────────────────────────────┐
│   AchievementProgressManager           │
│   (System Rewards & Progression)       │
│                                        │
│   • XP & Levels (aggregate)            │
│   • Achievements (primary + support)   │
│   • Streaks (aggregate)                │
│   • Learning stages                    │
│   • Celebrations                       │
│   • Unified progress view              │
│   (~700 lines)                         │
└────────────────────────────────────────┘

┌────────────────────────────────────────┐
│   GoalManager                          │
│   (User-Defined Goals)                 │
│                                        │
│   • Goal CRUD                          │
│   • Baseline establishment             │
│   • Progress tracking                  │
│   • Weekly updates                     │
│   (~639 lines - unchanged)             │
└────────────────────────────────────────┘
```

**Clear Separation**:
- AchievementProgressManager = System-driven (XP, achievements, streaks)
- GoalManager = User-driven (personal goals)

---

## 📋 3-Session Plan (3-4 hours)

### Session 1: Create AchievementProgressManager (1-1.5 hours)
**Risk**: 🟢 LOW - New file, existing code unchanged

**What to do**:
1. Create `/Managers/AchievementProgressManager.swift`
2. Copy UnifiedAchievementManager content (523 lines)
3. Rename class: `UnifiedAchievementManager` → `AchievementProgressManager`
4. Keep singleton: `static let shared = AchievementProgressManager()`
5. **DO NOT integrate yet** - just create the file

**Testing**:
- [ ] App compiles
- [ ] App launches
- [ ] Existing achievement features work

**Rollback**: Delete new file

**Git Commit**: "refactor: Create AchievementProgressManager (copy of UnifiedAchievementManager)"

---

### Session 2: Merge Progress Logic (1.5-2 hours)
**Risk**: 🟡 MEDIUM - Merging two managers

**What to do**:
1. Add UnifiedProgressManager content to AchievementProgressManager:
   - Copy `userProgress` property and `UnifiedUserProgress` model
   - Copy `updateUnifiedProgress()` method
   - Copy helper methods from UnifiedProgressManager
2. Update dependencies in AchievementProgressManager:
   ```swift
   // Add XPLevelSystem dependency
   private let xpSystem = XPLevelSystem.shared

   // Keep existing dependencies
   private let goalManager = GoalManager.shared
   private let streakManager = StreakManager.shared
   ```
3. Merge `setupObservers()` to listen to all systems (XP, achievements, streaks, goals)
4. **DO NOT update consumers yet** - old managers still work

**Testing**:
- [ ] App compiles
- [ ] App launches
- [ ] AchievementProgressManager has all functionality
- [ ] Old managers still work

**Rollback**: Revert Session 2 commit

**Git Commit**: "refactor: Merge UnifiedProgressManager logic into AchievementProgressManager"

---

### Session 3: Update Consumers & Delete Old Files (1-1.5 hours)
**Risk**: 🟡 MEDIUM - Breaking changes to consumers

**What to do**:
1. Update all consumer files (7 files):

   **Find/Replace across codebase**:
   - `UnifiedAchievementManager.shared` → `AchievementProgressManager.shared`
   - `UnifiedProgressManager.shared` → `AchievementProgressManager.shared`
   - `@ObservedObject var achievementManager: UnifiedAchievementManager`
     → `@ObservedObject var achievementManager: AchievementProgressManager`
   - `@EnvironmentObject var progressManager: UnifiedProgressManager`
     → `@EnvironmentObject var progressManager: AchievementProgressManager`

2. Update specific files:
   - `/Views/Profile/Components/UnifiedProgressCard.swift`
   - `/Views/Profile/Components/GoalManagementCard.swift`
   - `/Views/Profile/Components/AchievementStatsCard.swift`
   - `/Views/Home/Components/AchievementProgressBanner.swift`
   - `/Views/Shared/AchievementCelebrationView.swift`

3. Update any `@Published` property access:
   - Most properties remain the same
   - Progress data now accessed via `achievementManager.userProgress` instead of `progressManager.userProgress`

4. Delete old files:
   - `UnifiedAchievementManager.swift`
   - `UnifiedProgressManager.swift`

5. Update UserDefaults keys (if needed) to avoid confusion:
   ```swift
   // In AchievementProgressManager
   private enum Keys {
       static let primaryAchievements = "achievementProgressPrimaryAchievements"
       static let supportingAchievements = "achievementProgressSupportingAchievements"
       static let learningStage = "achievementProgressLearningStage"
       static let lastAchievementCheck = "lastAchievementProgressCheck"
   }
   ```
   ⚠️ **IMPORTANT**: Add migration code to preserve existing user data!

**Testing**:
- [ ] App compiles without old manager files
- [ ] App launches successfully
- [ ] Achievements display correctly
- [ ] Progress displays correctly
- [ ] Learning stages work
- [ ] Celebration animations work
- [ ] XP and levels display correctly
- [ ] Streaks display correctly
- [ ] No data loss after app restart

**Rollback**:
- Restore old manager files
- Revert consumer changes
- User data preserved

**Git Commit**: "refactor: Complete achievement/progress consolidation, remove unified managers"

---

## 🧪 Testing Checklist

### After Session 1:
- [ ] App compiles with new manager
- [ ] Old features still work
- [ ] No crashes

### After Session 2:
- [ ] New manager has all functionality
- [ ] Old managers still functional
- [ ] No compilation errors

### After Session 3 (Critical!):
- [ ] App compiles without old managers
- [ ] **Profile Tab → View achievements**
- [ ] **Profile Tab → View progress card**
- [ ] **Profile Tab → View goal management**
- [ ] **Home Tab → Achievement banner shows**
- [ ] Complete a focus block → Check if XP updates
- [ ] Unlock achievement → Check celebration
- [ ] **Restart app → Data persists**
- [ ] No crashes, no data loss

---

## 🔄 Rollback Strategy

### Per-Session:
- **Session 1**: Delete AchievementProgressManager.swift
- **Session 2**: `git revert HEAD` - restore to after Session 1
- **Session 3**: `git revert HEAD` - restore old managers, keep new one

### Data Safety:
**CRITICAL**: UserDefaults key migration in Session 3

Add this code to `AchievementProgressManager.init()`:
```swift
// Migrate from old keys (one-time migration)
private func migrateFromOldKeys() {
    let oldPrimaryKey = "unifiedPrimaryAchievements"
    let oldSupportingKey = "unifiedSupportingAchievements"
    let oldStageKey = "unifiedLearningStage"

    // Check if migration needed
    if let oldData = UserDefaults.standard.data(forKey: oldPrimaryKey),
       UserDefaults.standard.data(forKey: Keys.primaryAchievements) == nil {
        // Migrate primary achievements
        UserDefaults.standard.set(oldData, forKey: Keys.primaryAchievements)
        print("✅ Migrated primary achievements from old key")
    }

    // Repeat for other keys...
}
```

Call `migrateFromOldKeys()` in `init()` before `loadAchievements()`

---

## 📊 Key Files to Update

### 1. UnifiedProgressCard.swift
**Current**:
```swift
@EnvironmentObject var progressManager: UnifiedProgressManager
let progress = progressManager.userProgress
```

**Updated**:
```swift
@EnvironmentObject var achievementManager: AchievementProgressManager
let progress = achievementManager.userProgress
```

### 2. AchievementStatsCard.swift
**Current**:
```swift
@ObservedObject var achievementManager = UnifiedAchievementManager.shared
@ObservedObject var progressManager = UnifiedProgressManager.shared
```

**Updated**:
```swift
@ObservedObject var achievementManager = AchievementProgressManager.shared
// Remove progressManager - now integrated in achievementManager
```

### 3. AchievementProgressBanner.swift
**Current**:
```swift
@ObservedObject var achievementManager = UnifiedAchievementManager.shared
@ObservedObject var progressManager = UnifiedProgressManager.shared
```

**Updated**:
```swift
@ObservedObject var achievementManager = AchievementProgressManager.shared
// Access progress via achievementManager.userProgress
```

### 4. GoalManagementCard.swift
**Current**:
```swift
@ObservedObject var achievementManager = UnifiedAchievementManager.shared
```

**Updated**:
```swift
@ObservedObject var achievementManager = AchievementProgressManager.shared
```

### 5. AchievementCelebrationView.swift
**Current**:
```swift
@ObservedObject var achievementManager = UnifiedAchievementManager.shared
```

**Updated**:
```swift
@ObservedObject var achievementManager = AchievementProgressManager.shared
```

---

## 🎯 Benefits After Completion

### Code Organization:
- ✅ Single manager for system rewards/progression
- ✅ Clear naming (no more "Unified" confusion)
- ✅ ~700 lines in one manager vs 776 lines across two
- ✅ Reduced coupling

### Clarity:
- ✅ AchievementProgressManager = System rewards
- ✅ GoalManager = User goals
- ✅ Clear separation of concerns

### Maintainability:
- ✅ One place for achievement/progress logic
- ✅ Easier to understand and modify
- ✅ No tight coupling between managers

---

## ⚠️ Important Notes

### DO NOT:
- ❌ Change data models during migration
- ❌ Skip UserDefaults migration code
- ❌ Rush Session 3 - test thoroughly!
- ❌ Delete old managers until Session 3 complete

### ALWAYS:
- ✅ Preserve user data (achievements, progress)
- ✅ Test data persistence after each session
- ✅ Keep rollback plan ready
- ✅ Git commit after each session

---

## 🚀 Ready to Start?

**Recommended Starting Point**: Session 1 (Create AchievementProgressManager)

**Estimated Time**: 1-1.5 hours

**Next Steps**:
1. Review this plan
2. Start Session 1
3. Test thoroughly
4. Commit and move to Session 2

---

**Last Updated**: 2025-10-14
**Status**: Ready for execution
