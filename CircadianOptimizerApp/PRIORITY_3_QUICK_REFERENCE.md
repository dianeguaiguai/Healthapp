# Priority 3 Quick Reference

## 🎯 Goal
Merge `UnifiedAchievementManager` + `UnifiedProgressManager` → `AchievementProgressManager`

**Why**: Two "Unified" managers that should be one!

---

## 📊 What Changes

| Before | Lines | After | Lines |
|--------|-------|-------|-------|
| UnifiedAchievementManager | 523 | AchievementProgressManager | ~700 |
| UnifiedProgressManager | 253 | (merged) | - |
| **Total** | **776** | **Total** | **~700** |

**GoalManager** (639 lines) → **No change** (separate concern)

---

## 📋 3-Session Plan (3-4 hours)

### Session 1: Create New Manager (1-1.5 hrs, 🟢 LOW RISK)
- Copy UnifiedAchievementManager → AchievementProgressManager
- Keep old managers working
- **Test**: App still works

### Session 2: Merge Logic (1.5-2 hrs, 🟡 MEDIUM RISK)
- Add UnifiedProgressManager content to AchievementProgressManager
- Merge `userProgress`, `updateUnifiedProgress()`, observers
- Old managers still work
- **Test**: New manager has all functionality

### Session 3: Update Consumers (1-1.5 hrs, 🟡 MEDIUM RISK)
- Update 7 consumer files
- Delete old manager files
- ⚠️ **CRITICAL**: Add UserDefaults migration code!
- **Test**: Everything works, no data loss

---

## 🧪 Critical Tests (After Session 3)

```
✓ Profile → View achievements
✓ Profile → View progress card
✓ Profile → Goal management
✓ Home → Achievement banner
✓ Complete block → XP updates
✓ Unlock achievement → Celebration
✓ Restart app → Data persists
```

---

## 🔄 Rollback

**Session 1**: Delete new file
**Session 2**: `git revert HEAD`
**Session 3**: `git revert HEAD` + restore old managers

---

## ⚠️ CRITICAL: Data Migration

Add to `AchievementProgressManager.init()`:
```swift
migrateFromOldKeys() // Before loadAchievements()
```

Migrate UserDefaults:
- `unifiedPrimaryAchievements` → `achievementProgressPrimaryAchievements`
- `unifiedSupportingAchievements` → `achievementProgressSupportingAchievements`
- `unifiedLearningStage` → `achievementProgressLearningStage`

---

## 📝 Files to Update (Session 3)

1. UnifiedProgressCard.swift
2. AchievementStatsCard.swift
3. AchievementProgressBanner.swift
4. GoalManagementCard.swift
5. AchievementCelebrationView.swift

**Find/Replace**:
- `UnifiedAchievementManager.shared` → `AchievementProgressManager.shared`
- `UnifiedProgressManager.shared` → `AchievementProgressManager.shared`

---

## 🚀 Start with Session 1

**Time**: 1-1.5 hours
**Risk**: 🟢 LOW
**Action**: Create AchievementProgressManager.swift (copy of UnifiedAchievementManager)

For details, see `PRIORITY_3_INCREMENTAL_PLAN.md`
