# Calendar-Aware "My Optimal Day" Plan

## Re-baseline Update (2026-03-11)

### Current implementation status
- Phase A (foundation): implemented
- Phase B (constraint-aware placement): implemented
- Phase C (normalization + smart filtering): implemented at core logic level
  - Remaining C work: stronger override controls and UX wiring

### New product priority (next)
Implement a **calendar-first merged timeline** in `My Optimal Day` so users can directly see calendar commitments (not only inferred movement reasons).

### Explicit UX decisions
- Keep title: `My Optimal Day`
- Do **not** add subtitle (`Calendar-aware plan for today`)
- Do **not** add compact stats row (`X calendar events`, `Y suggested`, etc.)
- Show minimal badges/reasons only when needed:
  - `Calendar`
  - `Moved`
  - `Blocked by calendar event`

### Revised phase order from now
1. Phase D (reframed): Calendar-first merged timeline UX
2. Phase E: Semi-auto + manual tagging completion (no AI)
3. Phase F: Apply-to-Today alignment with resolved plan
4. Phase G: Diagnostics + rollout hardening

### Notes
- Earlier sections remain as historical plan context.
- This re-baseline supersedes ordering where deeper tagging came before calendar-first visibility.

## Goal
Make `My Optimal Day` behave as a real **today-aware** schedule while keeping current UI:
- respects real calendar constraints,
- skips holiday/subscription noise,
- supports semi-auto + manual event tagging,
- avoids risky permission-system refactors for now.

---

## Scope decisions

- Skip Phase 1 **UI changes** (no new template/today toggle for now).
- Keep Phase 1 **architecture split** internally:
  - template = immutable input
  - today plan = derived output
- Skip Phase E (paid AI tagging) for now.
- Defer permission-system rewrite (#1) for now to reduce risk.

---

## Phase A — Foundation (No UI change)

### A1. Keep template immutable
Use `OptimizedScheduleManager.optimizedSchedule` as read-only baseline.

### A2. Add `TodayPlanComposer`
New service computes a derived today schedule from:
- template activities,
- `CalendarManager.todayEvents`,
- existing focus blocks (`FocusBlockManager`),
- current time.

### A3. Wire output to current UI
Render `OptimalDayCard` using composer output (same card UI).

### Acceptance criteria
- No mutations to template when daily constraints change.
- Re-opening app preserves template exactly.
- Today plan updates with real conditions.

---

## Phase B — Constraint-aware scheduling (True "Today's Optimal")

### B1. Build hour-slot lock map
For each hour mark:
- `calendarLocked`
- `focusBlockLocked`
- `pastLocked`
- `free`

### B2. Placement order
1. Place fixed activities first.
2. Place flexible activities into free windows using energy fit.
3. If no fit, mark unscheduled with explicit reason.

### B3. Conflict policy
Never place generated activity over:
- locked calendar commitment,
- existing focus block,
- past time.

### Acceptance criteria
- No overlapping generated activities with locked constraints.
- Each moved/unscheduled item has a reason.

---

## Phase C — Calendar normalization + smart filtering

### C1. Add normalized event model (`CalendarEventEnvelope`)
Fields:
- identity: `eventId`, `calendarId`, `sourceId`
- content: `title`, `notes`, `start`, `end`, `isAllDay`
- metadata: `calendarTitle`, `sourceTitle`, recurrence hint
- flags: `isSubscribedLike`, `isHolidayLike`, `isIgnored`
- derived: `category`, `confidence`, `reasons`

### C2. Deterministic skip policy (priority order)
1. User override (highest)
2. All-day skip for blocking logic
3. Holiday/subscription heuristic skip
4. Include by default

### C3. User override registry
Persist overrides:
- per calendar,
- per recurring title pattern,
- per event type/category.

### Acceptance criteria
- Holiday/subscription noise no longer blocks scheduling.
- User overrides are stable across launches.

---

## Phase D — Semi-auto + manual tagging (No AI)

### D1. Rule-based tagger
Map event -> category:
- Deep Work
- Meeting/Collab
- Admin
- Learning
- Exercise
- Recovery
- Family/Personal
- Ignore

### D2. Confidence + reasoning
Emit confidence score and reasons for observability.

### D3. Manual correction
Allow user to change tag and optionally:
- "apply to similar events."

### D4. Learn from corrections
Persist pattern-to-tag mapping and use before heuristics.

### Acceptance criteria
- Corrected tags stick.
- Similar events are tagged consistently over time.

---

## Phase F — Apply-to-today integration

### F1. Use composed today plan
`ApplyTemplateSheet` should create focus blocks from resolved today plan, not raw template.

### F2. Slot validity
Only create blocks in validated free windows.

### Acceptance criteria
- "Apply to Today" does not create conflict overlaps.
- Failed creations include clear reasons/logs.

---

## Phase G — Diagnostics + rollout safety

### G1. Diagnostics payload
Track:
- events fetched,
- excluded count by reason,
- tagged count by category/confidence,
- activities moved/unscheduled with reason.

### G2. Feature flags
- `todayPlanComposerEnabled`
- `calendarSmartFilterEnabled`
- `calendarTaggingEnabled`

### G3. Staged rollout
Enable progressively and monitor regressions.

### Acceptance criteria
- Rollback possible via flags.
- Metrics show fewer scheduling conflicts and lower manual cleanup.

---

## Out of scope for now
- Paid AI tagging (Phase E)
- Permission architecture overhaul

---

## Recommended implementation order (small PRs)

1. `TodayPlanComposer` service + non-mutating template boundary
2. Constraint engine and lock-map placement
3. `CalendarEventEnvelope` normalization + smart filtering
4. Override registry persistence
5. Rule-based tagging + manual correction memory
6. `Apply to Today` pipeline switch to composed plan
7. Diagnostics + feature flags + staged rollout

---

## Key guardrail (must keep)
Do **not** write constraint-adjusted today schedule back into template storage.  
Template remains source-of-truth baseline; today plan is always derived.
