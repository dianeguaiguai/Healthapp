# Calendar-Aware Optimal Day Implementation Tracker

## Objective
Implement a stable, calendar-aware `My Optimal Day` without UI redesign, while preserving template integrity and reducing scheduling conflicts.

## Re-baseline Update (2026-03-11)

- Completed in code: Foundation + constraint-aware placement + core normalization/filtering.
- Next priority: **calendar-first merged timeline visibility** (show calendar rows directly in `My Optimal Day`).
- Confirmed UX exclusions:
  - no subtitle (`Calendar-aware plan for today`)
  - no compact stats row
- Keep minimal badges/reasons only for clarity.

---

## Global constraints

- No Phase 1 UI changes (no new mode toggle yet).
- Template remains immutable baseline.
- Today plan is always derived at runtime.
- Skip paid AI tagging for now.
- Defer permission-system refactor.

---

## Milestones

- [x] M1: Derived Today Plan foundation
- [x] M2: Constraint-aware scheduling
- [x] M3: Calendar normalization + filtering (core)
- [ ] M4: Calendar-first merged timeline UX
- [ ] M5: Semi-auto tagging + manual corrections
- [ ] M6: Apply-to-Today integration
- [ ] M7: Diagnostics + feature flags + rollout

---

## PR-1 — Derived Today Plan Foundation

### Scope
Create internal architecture split (without UI split):
- Template input from `OptimizedScheduleManager`
- Derived today output from new `TodayPlanComposer`

### Tasks
- [ ] Add `TodayPlanComposer` service
- [ ] Define output model `ResolvedTodayPlan`
- [ ] Define `ResolvedActivity` fields:
  - [ ] activity type/name
  - [ ] planned start/end
  - [ ] resolved start/end
  - [ ] status (`scheduled`, `moved`, `unscheduled`, `locked`)
  - [ ] reason
  - [ ] source (`template`, `calendar_lock`, `focus_block_lock`)
- [ ] Wire `OptimalDayCard` to composer output (same UI rendering style)
- [ ] Ensure template object is never mutated by compose pipeline

### Acceptance criteria
- [ ] Card still renders with existing UI
- [ ] Runtime today changes do not alter saved template
- [ ] App relaunch keeps template untouched

### Tests
- [ ] Unit: compose returns deterministic output for fixed inputs
- [ ] Unit: template remains byte-equal before/after compose
- [ ] Integration: `OptimalDayCard` displays composed list

---

## PR-2 — Constraint-Aware Scheduling Engine

### Scope
Implement real blocking and relocation for today.

### Tasks
- [ ] Build `HourLockMap` for today:
  - [ ] `pastLocked`
  - [ ] `calendarLocked`
  - [ ] `focusBlockLocked`
  - [ ] `free`
- [ ] Place fixed activities first
- [ ] Place flexible activities into best free slots by energy fit
- [ ] Mark unplaceable activities as `unscheduled` with reason
- [ ] Add overlap guardrail (no generated conflict with locked slots)

### Acceptance criteria
- [ ] No overlap between resolved activities and locks
- [ ] Moved activities include clear reason
- [ ] Unscheduled activities include clear reason

### Tests
- [ ] Unit: overlap detection
- [ ] Unit: fixed-first placement
- [ ] Unit: unschedulable path with reason
- [ ] Integration: existing focus blocks block placement as expected

---

## PR-3 — Calendar Event Normalization

### Scope
Add unified event envelope model for external events.

### Tasks
- [ ] Add `CalendarEventEnvelope` model with:
  - [ ] ids (`eventId`, `calendarId`, `sourceId`)
  - [ ] content (`title`, `notes`, `start`, `end`, `isAllDay`)
  - [ ] metadata (`calendarTitle`, `sourceTitle`, recurrence hint)
  - [ ] flags (`isSubscribedLike`, `isHolidayLike`, `isIgnored`)
  - [ ] derived (`category`, `confidence`, `reasons`)
- [ ] Add converter from `EKEvent` -> envelope
- [ ] Integrate composer to use envelopes, not raw `EKEvent`

### Acceptance criteria
- [ ] Every candidate event has envelope fields populated
- [ ] Missing metadata handled safely (no crash)

### Tests
- [ ] Unit: conversion with nil/missing title/end-date edge cases
- [ ] Unit: all-day handling represented correctly

---

## PR-4 — Smart Filtering + Override Registry

### Scope
Deterministic filtering with stable user overrides.

### Tasks
- [ ] Implement filter priority:
  1. user override
  2. all-day skip for blocking
  3. holiday/subscription skip heuristics
  4. include default
- [ ] Add `CalendarOverrideRegistry` persistence:
  - [ ] per `calendarId`
  - [ ] per title pattern
  - [ ] per event type/category
- [ ] Add read/write APIs for overrides
- [ ] Integrate override check before heuristics

### Acceptance criteria
- [ ] Overrides always win over heuristics
- [ ] Ignore/include decisions persist across app relaunch
- [ ] Holiday/subscription noise excluded from blocking

### Tests
- [ ] Unit: precedence order works
- [ ] Unit: persistence load/save roundtrip
- [ ] Unit: known holiday/subscription fixtures skipped

---

## PR-5 — Semi-Auto Tagging + Manual Learning

### Scope
Rule-based tagging with correction memory (no AI).

### Tasks
- [ ] Implement `CalendarTagger` rule engine
- [ ] Categories:
  - [ ] Deep Work
  - [ ] Meeting/Collaboration
  - [ ] Admin
  - [ ] Learning
  - [ ] Exercise
  - [ ] Recovery
  - [ ] Family/Personal
  - [ ] Ignore
- [ ] Add confidence scoring (0..1)
- [ ] Store reasons for explainability
- [ ] Add manual correction endpoint
- [ ] Add "apply to similar events" learning map
- [ ] Re-run tagger with correction map precedence

### Acceptance criteria
- [ ] Ambiguous events still receive deterministic fallback
- [ ] Manual corrections persist
- [ ] Similar events inherit corrected tag when enabled

### Tests
- [ ] Unit: keyword/source/time rule scoring
- [ ] Unit: correction map precedence over raw rules
- [ ] Unit: confidence bounds and fallback behavior

---

## PR-6 — Apply-to-Today Integration

### Scope
Ensure "Apply to Today" creates blocks from resolved plan only.

### Tasks
- [ ] Update `ApplyTemplateSheet` input source to resolved today plan
- [ ] Validate each creation slot against lock map before create
- [ ] Skip/notify for invalid slots
- [ ] Add idempotency guard (avoid duplicate create on repeated taps)

### Acceptance criteria
- [ ] No block created on locked/conflicting slot
- [ ] Selected valid activities create successfully
- [ ] Duplicate apply action does not double-create same slot

### Tests
- [ ] Integration: apply with mixed valid/invalid slots
- [ ] Integration: repeated apply click path
- [ ] Regression: existing create flow still works when no constraints

---

## PR-7 — Diagnostics, Flags, Rollout

### Scope
Add visibility and safe progressive rollout.

### Tasks
- [ ] Add diagnostics counters:
  - [ ] events fetched
  - [ ] excluded by reason
  - [ ] tagged by category/confidence bucket
  - [ ] moved vs unscheduled activities
- [ ] Add feature flags:
  - [ ] `todayPlanComposerEnabled`
  - [ ] `calendarSmartFilterEnabled`
  - [ ] `calendarTaggingEnabled`
- [ ] Add fallback behavior when flags off
- [ ] Document rollback procedure

### Acceptance criteria
- [ ] Flags can disable new behavior without crash
- [ ] Diagnostics visible in logs/debug panel
- [ ] Rollback path tested

### Tests
- [ ] Integration: each flag on/off combination
- [ ] Smoke: app startup and schedule screen with all flags off
- [ ] Smoke: schedule rendering with all flags on

---

## Regression checklist (run each PR)

- [ ] Template remains unchanged after today recompute
- [ ] No schedule overlaps from generated items
- [ ] No crashes with missing/empty calendar data
- [ ] Timezone/day-boundary behavior verified
- [ ] Performance remains acceptable on schedule screen

---

## Definition of Done

- [ ] `My Optimal Day` is calendar-aware in behavior (without UI redesign)
- [ ] Holiday/subscription noise no longer blocks schedule
- [ ] Semi-auto/manual tagging works and learns
- [ ] Apply-to-Today respects resolved constraints
- [ ] Feature flags + diagnostics + rollback are in place
- [ ] All acceptance criteria and regression checks pass
