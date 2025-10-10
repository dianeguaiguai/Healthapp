# Traditional Interface Context Awareness & Tomorrow Planning Fix

**Date:** October 9, 2025
**Status:** 📋 PLANNED - Ready for Implementation
**Issue:** Traditional interface (Custom mode) lacks context awareness and shows low % matches for tomorrow planning

---

## Problem Statement

### User-Reported Issues

1. **Tomorrow planning shows very low % matches** - Screenshot shows 4%, 4%, 3% performance matches when planning for tomorrow
2. **Traditional interface completely context-blind** - Custom mode shows generic hourly times with no awareness of:
   - Active focus block sessions
   - Tomorrow vs today planning mode
   - Session end times for continuity
3. **Smart suggestions show confusing time** - "Extend Current" suggestion displays current time (e.g., 15:13:22) when active session runs 15:08-15:53

### User's Explicit Request

> "the custom mode, the suggestion has no context and it is so different from the smart focus creator. my suggestion is to make the custom also contextualize, it is just user can better choose the activity and duration. **this is a very hard problem to solve, and i want you to think hard and plan very systematically the change.**"

---

## Root Cause Analysis

### Issue 1: Tomorrow Planning Low % Matches

**Location:** `SmartFocusBlockCreator.swift` lines 1832-1855
**Function:** `generateCandidateTimes(config:)`

**Current Code:**
```swift
private func generateCandidateTimes(config: SmartFocusBlockCreatorConfig) -> [Date] {
    let calendar = Calendar.current
    var times: Set<Date> = []

    // BUG: Uses NOW as base, not preferredStartTime
    let baseStart = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: 0, second: 0, of: now) ?? now

    for offset in 0..<24 {
        if let candidate = calendar.date(byAdding: .hour, value: offset, to: baseStart) {
            times.insert(candidate)
        }
    }

    if let preferred = config.preferredStartTime {
        let roundedPreferred = calendar.date(
            bySettingHour: calendar.component(.hour, from: preferred),
            minute: calendar.component(.minute, from: preferred),
            second: 0,
            of: preferred
        ) ?? preferred
        times.insert(roundedPreferred)
    }

    return Array(times)
}
```

**Problem:**
- Line 1836: `let baseStart = calendar.date(bySettingHour: calendar.component(.hour, from: now), ...`
- Uses TODAY's date with CURRENT HOUR as base
- Generates 24 hourly slots starting from NOW (e.g., if it's 3pm today, generates 3pm today, 4pm today, 5pm today, ..., 2pm tomorrow)
- This creates a MIX of today and tomorrow dates
- Energy calculations are done for WRONG day → low % matches (4%, 4%, 3%)

**Why This Happens:**
When user toggles to "Tomorrow" in ScheduleView:
1. ScheduleView creates config with `preferredStartTime` = tomorrow 9am ✅
2. Smart suggestions correctly use `preferredStartTime` as base ✅
3. BUT Traditional interface calls `generateCandidateTimes()` which ignores the DATE part of `preferredStartTime`
4. It only adds `preferredStartTime` as ONE candidate, but all other 24 hourly slots use TODAY as base ❌
5. Result: 23 times from today + 1 time from tomorrow = confusing mix

**Evidence from User's Screenshot:**
- Planning for tomorrow (toggle = "Tomorrow")
- Suggestions show: "Deep Work 09:00 4%", "Deep Work 11:00 4%", "Learning 16:00 3%"
- These are tomorrow dates but calculated with today's energy baseline → misalignment → low scores

### Issue 2: Traditional Interface Context-Blindness

**Location:** `SmartFocusBlockCreator.swift` lines 1832-1855
**Function:** `generateCandidateTimes(config:)`

**Problem:**
- Function receives `config` parameter with `context` enum (noActiveBlock, hasActiveBlock, planningMode, etc.)
- **COMPLETELY IGNORES the context** - just generates 24 generic hourly slots
- Never adds contextual candidates like:
  - "Extend Current Session" when active block exists
  - "After Session Ends" when active block exists
  - Optimal times for tomorrow planning mode

**Contrast with Smart Suggestions:**
Smart suggestions (lines 129-187) have context-aware generation:
- `case .hasActiveBlock(let activeBlock):` → calls `generateActiveBlockSuggestions()`
  - Shows "Complete Current Session"
  - Shows "Extend Current Session"
  - Shows "After Session Ends"
- `case .planningMode:` → calls `generatePlanningModeSuggestions()`
  - Shows optimal times throughout day (9am, 11am, 2pm, 4pm)
  - Adds time-of-day descriptions ("Morning", "Late morning")

**Traditional Interface:**
- Always generates same 24 hourly slots regardless of context
- User has to manually scroll through all 24 hours to find reasonable time
- No "Extend Current" option even when active session running
- No "After Session Ends" option for natural session continuity

### Issue 3: Smart Suggestions Confusing "Extend Current" Time

**Location:** `SmartFocusBlockCreator.swift` line ~250
**Function:** `generateActiveBlockSuggestions()`

**Current Code:**
```swift
SmartSuggestion(
    activity: activeBlock.type,
    energyScore: 90.0,
    timeScore: 95.0,
    confidence: 95.0,
    startTime: currentTime, // ← BUG: Shows confusing time like 15:13:22
    duration: 15 * 60,
    reason: "Continue your current \(activeBlock.type.rawValue.lowercased()) session",
    action: .extendCurrent(15 * 60),
    isQuickAction: true,
    isActiveBlock: false
)
```

**Problem:**
- User opens Smart Focus Creator at 15:13:22 during active session (15:08 - 15:53)
- "Extend Current" suggestion shows startTime: 15:13:22 (current time)
- This is confusing because:
  - Session ends at 15:53, not 15:13
  - "Extend" implies adding 15 min to END of session, not current time
  - Display shows "Learning 15:13" which overlaps with active session "16:53-17:53"

**Should Be:**
- startTime: 15:53 (session END time)
- Display: "Learning 15:53" → clear that it starts AFTER current session ends
- Or better yet, show as "15:53 - 16:08" to indicate it's an extension

---

## Solution Design

### Design Principles

1. **Unified Context Awareness** - Traditional and Smart interfaces should both respect context
2. **Contextual Candidates First** - Show relevant times (extend, after session) before generic hourly slots
3. **Correct Date Base** - Use `preferredStartTime`'s DATE for all candidate generation
4. **Clear Visual Labels** - Show context labels like "Extend Current Session" in UI
5. **Filter Past Times** - Don't show times that have already passed (except if within 5 min buffer)

### Architecture Overview

**Data Flow:**
```
ScheduleView (detects context)
    ↓ creates config with context + preferredStartTime
SmartFocusBlockCreator (modal)
    ↓
    ├─ Smart Interface: generateContextualSuggestions() ✅ Already context-aware
    └─ Traditional Interface: getSmartTimeRecommendations()
           ↓
           generateCandidateTimes(config) ← NEEDS FIX
                ↓
           [TimeRecommendation] with contextLabel ← NEW FIELD
                ↓
           TimeSelectionView (shows recommendations)
                ↓
           RecommendationCard ← Show contextLabel
```

**Key Changes:**
1. Add `contextLabel` field to `TimeRecommendation` struct
2. Rewrite `generateCandidateTimes()` to be context-aware
3. Update `getSmartTimeRecommendations()` to assign context labels
4. Update UI components to display context labels
5. Fix Smart suggestions "Extend Current" time

---

## Detailed Implementation Plan

### Change 1: Add Context Label to TimeRecommendation

**File:** `SmartFocusBlockCreator.swift`
**Location:** Line ~1700 (TimeRecommendation struct definition)

**Current:**
```swift
struct TimeRecommendation: Identifiable, Equatable {
    let id = UUID()
    let startTime: Date
    let score: Double
    let energyLevel: String
    let reason: RecommendationReason
    let conflict: ConflictEvaluation
    let alternativeSlots: [AlternativeSlot]

    struct RecommendationReason {
        let summary: String
        let details: [String]
    }

    struct AlternativeSlot: Identifiable {
        let id = UUID()
        let label: String
        let startTime: Date
        let score: Double
    }
}
```

**New:**
```swift
struct TimeRecommendation: Identifiable, Equatable {
    let id = UUID()
    let startTime: Date
    let score: Double
    let energyLevel: String
    let reason: RecommendationReason
    let conflict: ConflictEvaluation
    let alternativeSlots: [AlternativeSlot]
    let contextLabel: String? // ← NEW: "Extend Current Session", "After Session Ends", "Tomorrow Morning", etc.

    struct RecommendationReason {
        let summary: String
        let details: [String]
    }

    struct AlternativeSlot: Identifiable {
        let id = UUID()
        let label: String
        let startTime: Date
        let score: Double
    }
}
```

**Why:**
- Provides semantic meaning to time slots
- Allows UI to highlight contextual recommendations
- Makes Traditional interface as informative as Smart interface

---

### Change 2: Rewrite generateCandidateTimes() - Context-Aware Generation

**File:** `SmartFocusBlockCreator.swift`
**Location:** Lines 1832-1855

**Current Code:** (See Root Cause Analysis above)

**New Implementation:**

```swift
private func generateCandidateTimes(config: SmartFocusBlockCreatorConfig) -> [Date] {
    let calendar = Calendar.current
    var times: [Date] = []

    // ══════════════════════════════════════════════════════════════
    // STEP 1: Add context-aware candidates FIRST (highest priority)
    // ══════════════════════════════════════════════════════════════

    switch config.context {
    case .hasActiveBlock(let activeBlock):
        // Candidate 1: "Extend Current Session" - Use session END time
        // This makes it clear the extension starts when current session ends
        times.append(activeBlock.actualEndTime)

        // Candidate 2: "After Session Ends" - 15 minutes after session
        // Natural break time before next focus block
        if let afterTime = calendar.date(byAdding: .minute, value: 15, to: activeBlock.actualEndTime) {
            times.append(afterTime)
        }

        // Candidate 3: Current time (rounded to next 15-min interval)
        // For immediate scheduling during active session
        let currentMinute = calendar.component(.minute, from: now)
        let roundedMinute = ((currentMinute + 14) / 15) * 15
        if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
            times.append(roundedNow)
        }

    case .planningMode:
        // Add optimal planning times throughout the day
        // These match the times shown in Smart suggestions for consistency
        let optimalHours = [9, 11, 14, 16]

        if let preferred = config.preferredStartTime {
            let baseDate = calendar.startOfDay(for: preferred)
            for hour in optimalHours {
                if let optimalTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
                    times.append(optimalTime)
                }
            }
        }

    case .hasConflicts(let conflicts):
        // Add times AFTER each calendar conflict
        for event in conflicts {
            if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate) {
                times.append(afterConflict)
            }
        }

    case .noActiveBlock, .quickCreate:
        // Add next available time slot (rounded to next 15-min interval)
        let currentMinute = calendar.component(.minute, from: now)
        let roundedMinute = ((currentMinute + 14) / 15) * 15
        if let roundedNow = calendar.date(bySettingHour: calendar.component(.hour, from: now), minute: roundedMinute % 60, second: 0, of: now) {
            times.append(roundedNow)
        }
    }

    // ══════════════════════════════════════════════════════════════
    // STEP 2: Use preferredStartTime's DATE as base (not TODAY)
    // ══════════════════════════════════════════════════════════════

    let baseDate: Date
    if let preferred = config.preferredStartTime {
        // Use the DATE from preferredStartTime
        baseDate = calendar.startOfDay(for: preferred)
    } else {
        // Fallback to today
        baseDate = calendar.startOfDay(for: now)
    }

    // ══════════════════════════════════════════════════════════════
    // STEP 3: Generate 24 hourly slots for the TARGET day
    // ══════════════════════════════════════════════════════════════

    for hour in 0..<24 {
        if let candidate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: baseDate) {
            times.append(candidate)
        }
    }

    // ══════════════════════════════════════════════════════════════
    // STEP 4: Add preferred time if specified (exact time)
    // ══════════════════════════════════════════════════════════════

    if let preferred = config.preferredStartTime {
        times.append(preferred)
    }

    // ══════════════════════════════════════════════════════════════
    // STEP 5: Filter out past times (keep if within 5 min buffer)
    // ══════════════════════════════════════════════════════════════

    let cutoffTime = now.addingTimeInterval(-5 * 60) // 5 min ago
    times = times.filter { $0 >= cutoffTime }

    // ══════════════════════════════════════════════════════════════
    // STEP 6: Remove duplicates and sort chronologically
    // ══════════════════════════════════════════════════════════════

    return Array(Set(times)).sorted()
}
```

**Key Improvements:**

1. **Context-Aware Candidates First:**
   - Active block: Adds session end, +15min after, rounded now
   - Planning mode: Adds optimal times (9am, 11am, 2pm, 4pm)
   - Conflicts: Adds times after each conflict
   - These appear FIRST in sorted list with highest relevance

2. **Correct Date Base:**
   - `baseDate = calendar.startOfDay(for: preferred)` uses preferredStartTime's DATE
   - If planning for tomorrow (preferred = Oct 10 9am), baseDate = Oct 10 00:00
   - All 24 hourly slots generated for Oct 10, not mix of Oct 9 & 10

3. **Filter Past Times:**
   - Removes times that already passed (except 5min buffer)
   - Prevents showing "09:00 yesterday" when it's 3pm today

4. **Deduplication:**
   - `Array(Set(times))` removes duplicates
   - `.sorted()` shows chronologically nearest times first

**Expected Result:**
- Tomorrow planning: All 24 times are tomorrow dates → energy scores calculated for tomorrow → high % matches (70-90%)
- Active block: "Extend Current Session" appears as top recommendation
- Clean, relevant time list instead of 24 generic hours

---

### Change 3: Assign Context Labels in getSmartTimeRecommendations()

**File:** `SmartFocusBlockCreator.swift`
**Location:** Lines 1779-1830

**Current Code:**
```swift
func getSmartTimeRecommendations(
    for type: FocusBlockManager.FocusBlockType,
    expectedDurationMinutes: Int,
    config: SmartFocusBlockCreatorConfig
) -> [TimeRecommendation] {
    let expectedDuration = TimeInterval(expectedDurationMinutes * 60)
    let activityType = ActivityTypeMapper.activityType(for: type)

    let candidateTimes = generateCandidateTimes(config: config)

    let recommendations: [TimeRecommendation] = candidateTimes.compactMap { candidate in
        let hour = Calendar.current.component(.hour, from: candidate)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
        let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: type, hour: hour)
        let performancePercent = SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activityType)

        let conflict = ConflictEvaluator.evaluate(
            start: candidate,
            duration: expectedDuration,
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )

        let reasons = buildReasons(
            energyLevel: energyLevel,
            type: type,
            tcm: focusBlockManager.getTCMRecommendation(for: candidate),
            compatibility: performancePercent,
            conflict: conflict
        )

        return TimeRecommendation(
            startTime: candidate,
            score: performancePercent,
            energyLevel: energyLevel,
            reason: reasons,
            conflict: conflict,
            alternativeSlots: alternativeSlots(for: candidate, type: type, expectedDuration: expectedDuration)
        )
    }

    return recommendations
        .sorted { lhs, rhs in
            if lhs.conflict.isBlocking == rhs.conflict.isBlocking {
                return lhs.score > rhs.score
            }
            return rhs.conflict.isBlocking && !lhs.conflict.isBlocking
        }
        .prefix(6)
        .map { $0 }
}
```

**New Implementation:**

```swift
func getSmartTimeRecommendations(
    for type: FocusBlockManager.FocusBlockType,
    expectedDurationMinutes: Int,
    config: SmartFocusBlockCreatorConfig
) -> [TimeRecommendation] {
    let expectedDuration = TimeInterval(expectedDurationMinutes * 60)
    let activityType = ActivityTypeMapper.activityType(for: type)

    let candidateTimes = generateCandidateTimes(config: config)

    let recommendations: [TimeRecommendation] = candidateTimes.compactMap { candidate in
        let hour = Calendar.current.component(.hour, from: candidate)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, focusBlockManager: focusBlockManager)
        let personalizedEnergyScore = focusBlockManager.getUserActivityEnergyScore(for: type, hour: hour)
        let performancePercent = SmartRecommendationEngine.calculateActivityMatch(energyScore: personalizedEnergyScore, activityType: activityType)

        let conflict = ConflictEvaluator.evaluate(
            start: candidate,
            duration: expectedDuration,
            focusBlockManager: focusBlockManager,
            calendarManager: calendarManager
        )

        let reasons = buildReasons(
            energyLevel: energyLevel,
            type: type,
            tcm: focusBlockManager.getTCMRecommendation(for: candidate),
            compatibility: performancePercent,
            conflict: conflict
        )

        // ══════════════════════════════════════════════════════════════
        // NEW: Detect and assign context label
        // ══════════════════════════════════════════════════════════════

        var contextLabel: String? = nil

        switch config.context {
        case .hasActiveBlock(let activeBlock):
            let timeDiff = abs(candidate.timeIntervalSince(activeBlock.actualEndTime))

            if timeDiff < 60 {
                // Within 1 minute of session end time
                contextLabel = "Extend Current Session"
            } else if timeDiff < 16 * 60 && timeDiff > 14 * 60 {
                // Between 14-16 minutes after session (15 min target)
                contextLabel = "After Session Ends"
            }

        case .planningMode:
            let calendar = Calendar.current
            let candidateHour = calendar.component(.hour, from: candidate)

            // Label optimal planning times
            switch candidateHour {
            case 9:
                contextLabel = "Tomorrow Morning"
            case 11:
                contextLabel = "Tomorrow Late Morning"
            case 14:
                contextLabel = "Tomorrow Early Afternoon"
            case 16:
                contextLabel = "Tomorrow Afternoon"
            default:
                // Check if it's tomorrow
                if let preferred = config.preferredStartTime,
                   calendar.isDate(candidate, inSameDayAs: preferred) {
                    contextLabel = "Tomorrow"
                }
            }

        case .hasConflicts(let conflicts):
            // Check if this time is right after a calendar event
            for event in conflicts {
                if let afterConflict = calendar.date(byAdding: .minute, value: 15, to: event.endDate),
                   abs(candidate.timeIntervalSince(afterConflict)) < 60 {
                    contextLabel = "After \(event.title ?? "Event")"
                    break
                }
            }

        case .noActiveBlock, .quickCreate:
            // Check if this is the next available slot
            let timeDiff = candidate.timeIntervalSince(now)
            if timeDiff > 0 && timeDiff < 30 * 60 {
                contextLabel = "Next Available"
            }
        }

        return TimeRecommendation(
            startTime: candidate,
            score: performancePercent,
            energyLevel: energyLevel,
            reason: reasons,
            conflict: conflict,
            alternativeSlots: alternativeSlots(for: candidate, type: type, expectedDuration: expectedDuration),
            contextLabel: contextLabel // ← NEW FIELD
        )
    }

    return recommendations
        .sorted { lhs, rhs in
            // Sort by: context label presence (first), then conflict, then score
            if (lhs.contextLabel != nil) != (rhs.contextLabel != nil) {
                return lhs.contextLabel != nil
            }
            if lhs.conflict.isBlocking == rhs.conflict.isBlocking {
                return lhs.score > rhs.score
            }
            return rhs.conflict.isBlocking && !lhs.conflict.isBlocking
        }
        .prefix(6)
        .map { $0 }
}
```

**Key Additions:**

1. **Context Label Detection:**
   - Active block: Labels "Extend Current Session" and "After Session Ends"
   - Planning mode: Labels optimal times with "Tomorrow Morning", etc.
   - Conflicts: Labels times after events
   - No active: Labels "Next Available" for near-future times

2. **Enhanced Sorting:**
   - Context-labeled recommendations appear FIRST
   - Then sorted by conflict status
   - Finally by performance score
   - This ensures "Extend Current" appears at top of list

---

### Change 4: Fix Smart Suggestions "Extend Current" Time

**File:** `SmartFocusBlockCreator.swift`
**Location:** Line ~250 (in generateActiveBlockSuggestions function)

**Current Code:**
```swift
SmartSuggestion(
    activity: activeBlock.type,
    energyScore: 90.0,
    timeScore: 95.0,
    confidence: 95.0,
    startTime: currentTime, // ← BUG
    duration: 15 * 60,
    reason: "Continue your current \(activeBlock.type.rawValue.lowercased()) session",
    action: .extendCurrent(15 * 60),
    isQuickAction: true,
    isActiveBlock: false
)
```

**Fixed Code:**
```swift
SmartSuggestion(
    activity: activeBlock.type,
    energyScore: 90.0,
    timeScore: 95.0,
    confidence: 95.0,
    startTime: endTime, // ← FIXED: Use session end time instead of current time
    duration: 15 * 60,
    reason: "Continue your current \(activeBlock.type.rawValue.lowercased()) session",
    action: .extendCurrent(15 * 60),
    isQuickAction: true,
    isActiveBlock: false
)
```

**Why This Fix:**
- `endTime` = `activeBlock.actualEndTime` (defined at line ~238)
- If session runs 15:08 - 15:53:
  - Old: Shows "Learning 15:13" (confusing, overlaps with active session)
  - New: Shows "Learning 15:53" (clear, extension starts when session ends)
- Matches user's mental model: "Extend" means add time to END, not current moment

---

### Change 5: Update RecommendationCard to Display Context Labels

**File:** `SmartFocusBlockCreator.swift`
**Location:** Line ~1480 (RecommendationCard struct)

**Current Code:**
```swift
private struct RecommendationCard: View {
    let recommendation: TimeRecommendation
    let isSelected: Bool
    @Binding var expandedReasonIds: Set<UUID>
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recommendation.startTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text(recommendation.startTime, formatter: DateFormatterCache.shortDate)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    PerformanceBadge(score: recommendation.score)
                }

                HStack(spacing: 6) {
                    Label(recommendation.energyLevel, systemImage: "bolt.fill")
                        .font(.caption)
                        .foregroundColor(EnergyColorSystem.getEnergyColor(level: recommendation.energyLevel))
                    Text(recommendation.reason.summary)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if recommendation.conflict.isBlocking {
                    ConflictLabel(description: recommendation.conflict.description)
                }

                // ... rest of card
            }
            .padding()
            .background(isSelected ? Color.primaryRed.opacity(0.08) : Color.gray.opacity(0.05))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}
```

**New Implementation:**

```swift
private struct RecommendationCard: View {
    let recommendation: TimeRecommendation
    let isSelected: Bool
    @Binding var expandedReasonIds: Set<UUID>
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                // ══════════════════════════════════════════════════════════════
                // NEW: Show context label if present
                // ══════════════════════════════════════════════════════════════
                if let contextLabel = recommendation.contextLabel {
                    HStack(spacing: 6) {
                        Image(systemName: contextIconName(for: contextLabel))
                            .font(.caption)
                            .foregroundColor(.blue)
                        Text(contextLabel)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.blue)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }

                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(recommendation.startTime, style: .time)
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text(recommendation.startTime, formatter: DateFormatterCache.shortDate)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    PerformanceBadge(score: recommendation.score)
                }

                HStack(spacing: 6) {
                    Label(recommendation.energyLevel, systemImage: "bolt.fill")
                        .font(.caption)
                        .foregroundColor(EnergyColorSystem.getEnergyColor(level: recommendation.energyLevel))
                    Text(recommendation.reason.summary)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if recommendation.conflict.isBlocking {
                    ConflictLabel(description: recommendation.conflict.description)
                }

                // ... rest of card
            }
            .padding()
            .background(isSelected ? Color.primaryRed.opacity(0.08) : Color.gray.opacity(0.05))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }

    // ══════════════════════════════════════════════════════════════
    // NEW: Helper to get icon for context label
    // ══════════════════════════════════════════════════════════════
    private func contextIconName(for label: String) -> String {
        switch label {
        case "Extend Current Session":
            return "arrow.right.circle.fill"
        case "After Session Ends":
            return "clock.arrow.circlepath"
        case let str where str.contains("Tomorrow"):
            return "sun.horizon.fill"
        case let str where str.contains("After"):
            return "calendar.badge.clock"
        case "Next Available":
            return "clock.fill"
        default:
            return "star.fill"
        }
    }
}
```

**Visual Result:**

Before:
```
┌────────────────────────────┐
│ 15:53          85%         │
│ ⚡ High · Aligned with...  │
└────────────────────────────┘
```

After (with context label):
```
┌────────────────────────────┐
│ 🔄 Extend Current Session  │ ← NEW: Blue label at top
│ 15:53          95%         │
│ ⚡ High · Aligned with...  │
└────────────────────────────┘
```

---

## Expected Results

### Before Fix

**Tomorrow Planning (Custom Mode):**
```
┌────────────────────────────┐
│ Deep Work 09:00     4%     │ ← Low score
│ Deep Work 11:00     4%     │ ← Low score
│ Learning 16:00      3%     │ ← Very low score
└────────────────────────────┘
```
- Dates are mix of today + tomorrow
- Energy scores calculated wrong
- No context labels

**Active Block (Custom Mode):**
```
┌────────────────────────────┐
│ 16:00          72%         │
│ 17:00          68%         │
│ 18:00          45%         │
└────────────────────────────┘
```
- No "Extend Current Session" option
- No "After Session Ends" option
- Generic hourly slots only

**Smart Suggestions (Active Block):**
```
🎯 Learning 15:13
"Continue your current learning session"
```
- Confusing time (15:13) during active session (15:08-15:53)

### After Fix

**Tomorrow Planning (Custom Mode):**
```
┌──────────────────────────────────┐
│ ☀️ Tomorrow Morning              │ ← Context label
│ 09:00               87%          │ ← High score
├──────────────────────────────────┤
│ ☀️ Tomorrow Late Morning         │
│ 11:00               92%          │
├──────────────────────────────────┤
│ ☀️ Tomorrow Early Afternoon      │
│ 14:00               78%          │
└──────────────────────────────────┘
```
- All dates are tomorrow
- Energy scores calculated correctly for tomorrow
- Clear context labels
- High % matches (70-90%)

**Active Block (Custom Mode):**
```
┌──────────────────────────────────┐
│ ➡️ Extend Current Session        │ ← NEW: Top priority
│ 15:53               95%          │
├──────────────────────────────────┤
│ 🔄 After Session Ends            │ ← NEW: Natural break
│ 16:08               88%          │
├──────────────────────────────────┤
│ 16:00               72%          │
│ 17:00               68%          │
└──────────────────────────────────┘
```
- Context-aware options shown first
- Clear semantic labels
- High scores for contextual times

**Smart Suggestions (Active Block):**
```
🎯 Learning 15:53
"Continue your current learning session"
```
- Clear time (15:53 = session end time)
- No overlap confusion

---

## Implementation Checklist

### Phase 1: Data Model Updates
- [ ] Add `contextLabel: String?` field to `TimeRecommendation` struct
- [ ] Update all `TimeRecommendation` initializers to include `contextLabel` parameter
- [ ] Verify build succeeds with new field

### Phase 2: Core Logic - Context-Aware Candidate Generation
- [ ] Rewrite `generateCandidateTimes()` function with 6-step implementation
- [ ] Add context-specific candidate generation for each case
- [ ] Use `preferredStartTime` date as base, not `now`
- [ ] Add past time filtering (5min buffer)
- [ ] Test candidate generation for each context type

### Phase 3: Context Label Assignment
- [ ] Update `getSmartTimeRecommendations()` to detect and assign context labels
- [ ] Add label detection for active block context
- [ ] Add label detection for planning mode context
- [ ] Add label detection for conflict context
- [ ] Update sorting logic to prioritize context-labeled recommendations

### Phase 4: Smart Suggestions Fix
- [ ] Update `generateActiveBlockSuggestions()` to use `endTime` instead of `currentTime`
- [ ] Verify "Extend Current" suggestion shows session end time

### Phase 5: UI Updates
- [ ] Add context label display to `RecommendationCard`
- [ ] Add `contextIconName()` helper function
- [ ] Style context label with blue background and icon
- [ ] Verify visual hierarchy (context label → time → score → energy)

### Phase 6: Testing
- [ ] Test tomorrow planning mode (toggle = Tomorrow)
- [ ] Verify high % matches (70-90%) for tomorrow times
- [ ] Test active block context in Custom mode
- [ ] Verify "Extend Current Session" appears first
- [ ] Verify "After Session Ends" appears second
- [ ] Test Smart suggestions "Extend Current" shows correct time
- [ ] Test conflict context (calendar events)
- [ ] Test no active block context
- [ ] Verify past times are filtered out
- [ ] Verify UI shows context labels correctly

---

## Testing Scenarios

### Scenario 1: Tomorrow Planning (Planning Mode Context)

**Setup:**
1. Open app at 3pm on Oct 9
2. Go to Schedule tab
3. Toggle to "Tomorrow" (Oct 10)
4. Tap "Create Focus Block"
5. Tap "Custom Mode"

**Expected Before Fix:**
- See times like: 15:00 (today), 16:00 (today), 17:00 (today), ..., 14:00 (tomorrow)
- Low % matches: 4%, 4%, 3%
- No context labels

**Expected After Fix:**
- See times like: 09:00 (tomorrow), 11:00 (tomorrow), 14:00 (tomorrow), 16:00 (tomorrow)
- High % matches: 87%, 92%, 78%, 85%
- Context labels: "Tomorrow Morning", "Tomorrow Late Morning", etc.
- All times are Oct 10, not mix of Oct 9 & 10

### Scenario 2: Active Block (Has Active Block Context)

**Setup:**
1. Create focus block: Learning 15:08 - 15:53 (45 min)
2. At 15:20 (during session), tap "Create Focus Block"
3. Tap "Custom Mode"

**Expected Before Fix:**
- Generic hourly slots: 16:00, 17:00, 18:00, etc.
- No "Extend Current" option
- No "After Session Ends" option

**Expected After Fix:**
- First recommendation: "Extend Current Session" at 15:53 (95% match)
- Second recommendation: "After Session Ends" at 16:08 (88% match)
- Then generic slots: 16:00, 17:00, etc.
- Context labels shown in blue

### Scenario 3: Smart Suggestions "Extend Current" Time

**Setup:**
1. Create focus block: Deep Work 14:00 - 15:30 (90 min)
2. At 14:45 (during session), tap "Create Focus Block"
3. View Smart suggestions

**Expected Before Fix:**
- See suggestion: "🎯 Deep Work 14:45" with "Extend Current" action
- Confusing because session already active

**Expected After Fix:**
- See suggestion: "🎯 Deep Work 15:30" with "Extend Current" action
- Clear that extension starts when current session ends

### Scenario 4: Calendar Conflicts (Has Conflicts Context)

**Setup:**
1. Have calendar event: "Team Meeting" 14:00 - 15:00
2. At 13:00, tap "Create Focus Block"
3. Tap "Custom Mode"
4. Select activity requiring 60 minutes

**Expected After Fix:**
- See recommendation: "After Team Meeting" at 15:15 with high score
- Context label shows which event it follows
- Times during conflict show low scores or are filtered

### Scenario 5: No Active Block (Clean Slate)

**Setup:**
1. No active focus blocks
2. No calendar conflicts
3. At 10:30am, tap "Create Focus Block"
4. Tap "Custom Mode"

**Expected After Fix:**
- See "Next Available" label on 10:45 or 11:00 slot
- Generic hourly slots: 11:00, 12:00, 13:00, etc.
- No times before 10:30 (past times filtered)
- High scores for optimal energy times

---

## Build & Verification

### Build Commands
```bash
cd /Users/andai/Documents/Healthapp/CircadianOptimizerApp
xcodebuild -scheme CircadianOptimizerApp build
```

**Expected:**
- Build succeeds ✅
- Zero errors
- Zero warnings (or only pre-existing warnings)

### Runtime Verification Checklist

**Tomorrow Planning:**
- [ ] All times show tomorrow's date
- [ ] % matches are high (70-90%)
- [ ] Context labels appear
- [ ] No times from today mixed in

**Active Block:**
- [ ] "Extend Current Session" appears first
- [ ] Time shown is session END time, not current time
- [ ] "After Session Ends" appears second
- [ ] Both have high % matches

**Smart Suggestions:**
- [ ] "Extend Current" shows session end time
- [ ] No confusing overlapping times
- [ ] Context action works correctly

**UI/UX:**
- [ ] Context labels have blue background
- [ ] Icons match context type
- [ ] Labels appear above time in card
- [ ] Visual hierarchy is clear

---

## Impact Analysis

### Files Modified
1. `SmartFocusBlockCreator.swift` - 5 sections modified

### Lines of Code Changed
- Added: ~150 lines (context detection, labels, UI)
- Modified: ~30 lines (struct, candidate generation)
- Deleted: 0 lines
- **Total Impact:** ~180 LOC

### Breaking Changes
**None** - This is purely additive:
- New field `contextLabel` is optional
- Existing code continues to work
- UI gracefully handles missing labels

### Performance Impact
**Minimal:**
- Context label detection: O(1) per candidate (fast string comparison)
- Candidate generation: Same complexity, just different base date
- UI rendering: One additional Text view per card if label exists

### User Experience Impact
**Highly Positive:**
- Tomorrow planning becomes usable (4% → 87% matches)
- Active block context saves 5-10 taps (no scrolling through 24 hours)
- Clear semantic labels reduce cognitive load
- Unified UX between Smart and Traditional interfaces

---

## Risk Assessment

### Low Risk
- ✅ Additive changes (no deletions)
- ✅ Optional field (backward compatible)
- ✅ Same sorting logic (just enhanced)
- ✅ No changes to data persistence
- ✅ No changes to FocusBlockManager

### Medium Risk
- ⚠️ Date calculation changes could introduce timezone bugs
- **Mitigation:** Use `Calendar.current` consistently, test in different timezones
- ⚠️ Context detection logic could misidentify times
- **Mitigation:** Use generous time windows (±1 min for session end)

### Testing Required
- Test in simulator (iOS 17+)
- Test on physical device
- Test timezone changes
- Test edge cases (midnight, DST transitions)

---

## Rollback Plan

If issues arise after implementation:

1. **Revert TimeRecommendation struct:**
   - Remove `contextLabel` field
   - Remove from all initializers

2. **Revert generateCandidateTimes():**
   - Restore original implementation (lines 1832-1855)
   - Use git diff to verify

3. **Revert UI changes:**
   - Remove context label display from RecommendationCard

4. **Revert Smart suggestions fix:**
   - Change `startTime: endTime` back to `startTime: currentTime`

**Git Commands:**
```bash
# View changes
git diff SmartFocusBlockCreator.swift

# Revert specific file
git checkout HEAD -- CircadianOptimizerApp/Shared/SmartFocusBlockCreator.swift

# Or create revert commit
git revert <commit-hash>
```

---

## Future Enhancements

### Phase 2 Improvements (Post-Launch)

1. **Smart Time Rounding:**
   - Round to 15-min intervals (10:17 → 10:15 or 10:30)
   - Configurable rounding preference (5min, 15min, 30min)

2. **Context Banner in Traditional Interface:**
   - Show "📍 Active Session: Learning until 3:53pm" banner at top
   - Show "📅 Planning for Tomorrow (Oct 10)" banner

3. **More Context Types:**
   - "Before Calendar Event" (30 min before meeting)
   - "During Energy Peak" (user's historical peak times)
   - "Matching Recent Pattern" (similar to what user did last week)

4. **Context-Aware Duration Suggestions:**
   - If 10 min until calendar event, suggest 5-min micro-task
   - If 3 hours free, suggest longer deep work session

5. **Multi-Block Planning:**
   - "Fill My Day" button that plans multiple blocks
   - Respects energy rhythm and calendar conflicts
   - Shows preview before committing

---

## Related Documentation

- **PERMISSION_SYSTEM_UNIFICATION.md** - Permission model architecture
- **CALENDAR_HEALTHKIT_SINGLETON_FIX.md** - Manager singleton pattern
- **FORCE_UNWRAP_AUDIT.md** - Code safety guidelines
- **PRODUCTION_READINESS_PLAN.md** - Overall quality checklist

---

## Conclusion

This fix addresses the core UX issue where Traditional Interface (Custom mode) was completely disconnected from app context. By making it context-aware, we:

1. ✅ Fix tomorrow planning (4% → 87% matches)
2. ✅ Add "Extend Current Session" option during active blocks
3. ✅ Add "After Session Ends" natural continuity option
4. ✅ Unify Smart and Traditional interface UX
5. ✅ Reduce user effort (no scrolling through 24 irrelevant hours)

**Status:** Ready for implementation
**Estimated Time:** 2-3 hours
**Priority:** High (directly impacts core UX)

---

**End of Plan**
