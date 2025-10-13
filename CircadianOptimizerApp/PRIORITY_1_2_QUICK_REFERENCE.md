# Priority 1 & 2 Quick Reference Guide

## 🎯 Core Strategy (TL;DR)

**NEVER break existing code. Move logic internally, keep public interface unchanged.**

FocusBlockManager becomes a **facade/coordinator** that delegates to specialized managers.

---

## 📊 What We're Refactoring

| Current | Lines | Target | Lines | Risk |
|---------|-------|--------|-------|------|
| FocusBlockManager | 2,234 | FocusBlockManager (facade) | ~400 | 🔴 HIGH |
| | | → FocusBlockRepository | ~300 | 🔴 HIGH |
| | | → EnergyAnalyticsManager | ~400 | 🟡 MEDIUM |
| EnergyProfileManager | 225 | EnergyProfileManager (expanded) | ~400 | 🟡 MEDIUM |
| EnergyManager | 266 | EnergyScoringService (expand) | ~400 | 🟢 LOW |
| | | → EnergyPresentation (new) | ~100 | 🟢 LOW |
| **Total** | **2,725** | **Total** | **~2,000** | |

**Result**: Better organized, -25% code, clearer responsibilities

---

## 📋 7-Phase Plan (10 Sessions, 18-24 hours)

### Phase 1: Preparation (🟢 LOW RISK)
- **1.1**: Extract debug/UI components (300 lines)
- **1.2**: Create EnergyAnalyticsManager stub

### Phase 2: Analytics Migration (🟡 MEDIUM RISK)
- **2.1**: Move analytics logic, delegate internally
- **2.2**: Remove duplicated code

### Phase 3: Energy Profiles (🟡 MEDIUM RISK)
- **3.1**: Integrate existing EnergyProfileManager
- **3.2**: Migrate activity-specific energy logic

### Phase 4: Core CRUD (🔴 HIGH RISK)
- **4.1**: Create FocusBlockRepository (test extensively!)
- **4.2**: Integrate repository (careful with persistence!)

### Phase 5: Energy Consolidation (🟢 LOW RISK)
- **5.1**: Merge EnergyManager into services/utilities
- **5.2**: Remove EnergyManager file

### Phase 6: Learning System (🟡 MEDIUM RISK)
- **6.1**: Move adaptive learning to EnergyProfileManager

### Phase 7: Cleanup (🟢 LOW RISK)
- **7.1**: Final cleanup, documentation

---

## 🧪 Critical Tests (Run After EVERY Session)

```
✓ App compiles
✓ App launches
✓ Create focus block
✓ Edit focus block
✓ Delete focus block
✓ Stop active block
✓ View suggestions
✓ View energy insights
✓ Restart app (persistence)
✓ Onboarding flow
```

---

## 🔄 Rollback Plan

**Per Session**: `git revert HEAD` → Back to working state

**Emergency**: Revert to before Phase 1 start

**Data Safety**: Never modify data formats, always backward compatible

---

## ⚠️ DO NOT

- ❌ Change public APIs
- ❌ Modify data formats
- ❌ Skip testing
- ❌ Rush high-risk sessions
- ❌ Merge multiple sessions

---

## ✅ ALWAYS

- ✅ Test after each session
- ✅ Git commit after each session
- ✅ Keep rollback ready
- ✅ Maintain backward compatibility
- ✅ Document changes

---

## 🚀 Starting Point

**Recommended**: Session 1.1 (Extract Debug/UI Components)

**Why**: Lowest risk, builds confidence, immediate value

---

## 📅 Example Schedule

| Week | Sessions | Focus | Hours |
|------|----------|-------|-------|
| 1 | 1.1, 1.2, 2.1, 2.2 | Prep + Analytics | 6-8 |
| 2 | 3.1, 3.2, 4.1, 4.2 | Energy + CRUD | 8-10 |
| 3 | 5.1, 5.2, 6.1, 7.1 | Consolidation + Cleanup | 6-8 |

**Total**: 3 weeks, ~20 hours

---

## 🎯 Success Metrics

✅ FocusBlockManager: 2,234 → ~400 lines
✅ Clear separation of concerns
✅ Zero breaking changes
✅ No data loss
✅ Same or better performance

---

For detailed instructions, see `PRIORITY_1_2_INCREMENTAL_PLAN.md`
