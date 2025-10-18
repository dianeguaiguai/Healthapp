# Coach Tab Optimization Plan
**Based on:** COACH_TAB_DIAGNOSTIC_REPORT.md
**Date:** 2025-10-16

---

## Overview

This plan addresses hardcoded content in Coach tab components, prioritizing the most critical issues first.

**Timeline:** 4 phases (Priority 1 → 4)
**Estimated Effort:** 3-4 hours total

---

## Phase 1: Remove Time Range Options ⚡ **QUICK WIN**

**Priority:** Immediate
**Effort:** 10 minutes
**Files:** EnergyInsightsView.swift

### Changes

1. Remove 30D and 90D from InsightsTimeRange enum (keep only 7D)
2. Hide time range picker UI (only 1 option = no choice needed)
3. Simplify all components to use 7-day constant

### Benefits

- ✅ Simpler UI
- ✅ Consistent with WeeklyProgressCard
- ✅ Matches weekly goal structure  
- ✅ Reduces cognitive load

---

## Phase 2: Fix CoachingInsightsCard ❌ **CRITICAL**

**Priority:** HIGH - Currently showing fake data
**Effort:** 45 minutes
**File:** CoachingInsightsCard.swift

### Problem

All three tips show hardcoded statistics:
- "80% of your deep work during peak energy hours" ← Not calculated
- "Consider light tasks during 2-4 PM" ← Not user-specific  
- "3 high-demand tasks during low energy" ← Made up number

### Solution

Calculate real insights from focusBlockManager.focusBlocks:
1. Energy Alignment Quality → Calculate actual % of deep work during peak hours
2. Schedule Optimization → Find actual energy dips in user's schedule
3. Energy Debt Warning → Count real misaligned high-demand tasks

### Benefits

- ✅ Shows real calculated data
- ✅ Builds user trust
- ✅ Actionable advice based on actual schedule

---

## Phase 3: Replace EnergyOptimizationTipsCard ❌ **CRITICAL**

**Priority:** HIGH - Generic wellness advice
**Effort:** 60 minutes
**File:** EnergyOptimizationTipsCard.swift

### Problem

Shows generic tips unrelated to user data:
- "Natural light exposure..." ← Generic
- "10-15 minute walk..." ← Not personalized
- Action buttons do nothing

### Solution

Rename to PersonalizedOptimizationCard and calculate:
1. Unused Peak Hours → Find user's peak hours with no blocks scheduled
2. Missing Recovery → Detect high intensity without recovery blocks
3. Schedule Density → Find overloaded days (4+ blocks)

Make action buttons actually work (navigate to create block, etc.)

### Benefits

- ✅ Shows real opportunities from user's schedule
- ✅ Actionable with specific times
- ✅ Functional action buttons

---

## Phase 4: Improve EnergyAlignmentScoreCard ⚠️

**Priority:** MEDIUM - Already mostly good
**Effort:** 30 minutes
**File:** EnergyAlignmentScoreCard.swift (line 198-207)

### Problem

Uses randomElement() for suggestions - not personalized

### Solution

Replace with intelligent analysis:
- Analyze worst hour misalignments
- Generate specific suggestion with exact times to reschedule
- "Move tasks from 14:00 to 9:00 for 2 points more energy"

### Benefits

- ✅ Specific, actionable suggestions
- ✅ Consistent advice (not random)
- ✅ Based on actual patterns

---

## Implementation Order

### Sprint 1: Quick Wins (Today)
1. Phase 1: Remove 30D/90D options (10 min) ← **START HERE**
2. Phase 2: Fix CoachingInsightsCard (45 min)

### Sprint 2: High Value (Later)
3. Phase 3: Replace EnergyOptimizationTipsCard (60 min)
4. Phase 4: Improve EnergyAlignmentScoreCard (30 min)

---

## Summary Matrix

| Component | Current Real Data % | After Fix | Priority |
|-----------|---------------------|-----------|----------|
| CoachingInsightsCard | 0% | 100% | **HIGH** |
| EnergyOptimizationTipsCard | 10% | 90% | **HIGH** |
| EnergyAlignmentScoreCard | 80% | 95% | Medium |
| DailyCoachingMessageCard | 70% | 70% | Low |
| EnergyHeatmapCard | 100% | 100% | ✅ Done |
| FocusBlockMomentumCard | 95% | 95% | ✅ Done |
| PerformanceMatrixCard | 90% | 90% | ✅ Done |

**Goal:** Bring Coach tab from 26% real data → 87% real data

---

## Ready to start Phase 1?
