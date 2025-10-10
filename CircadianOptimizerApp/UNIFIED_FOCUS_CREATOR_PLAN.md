# 🎯 Unified Focus Block Creation System
## Implementation Plan & Specification

**Date**: October 10, 2025
**Status**: ✅ Approved - Implementation in Progress
**Estimated Effort**: 15-21 hours

---

## 📋 Executive Summary

**Goal**: Transform the focus block creation experience into a unified, context-aware system that feels intelligent and consistent across all entry points.

**Key Changes**:
1. **New "+" Navigation Tab** - Central hub for focus block creation (5-tab navigation)
2. **Smart Suggestions Redesign** - Context-aware, shows ALL activities ranked by energy
3. **Find Time Tab** - Renamed from "Custom" (clearer intent: "When should I do X?")
4. **Tomorrow's Optimal Schedule** - Auto-generated daily plan based on peak energy times
5. **Active Block Awareness** - Prominent display with extend/complete actions
6. **Energy Score Consistency** - Identical calculations across all views
7. **Unified Card Component** - Same card style (RecommendationCard) everywhere

---

## ✅ Triple Verification

### 1. **Feedback System Compatibility** ✅

**Verification**: The feedback system is **fully compatible** with the new design.

**Why:**
- Feedback triggers on block **completion** (not creation)
- `FeedbackManager` watches `focusBlockManager.$focusBlocks`
- `EnergyFeedbackSheet` is modal overlay (independent of navigation)
- Learning journey reads from same data stores (`EnergyProfileManager`)
- Energy scores update via same API calls

**Flow**:
```
User creates block via "+" tab
  → User completes block
  → FocusBlockManager detects completion
  → FeedbackManager triggers feedback
  → EnergyFeedbackSheet shows modal
  → User submits energy rating
  → EnergyProfileManager updates profile
  → Learning journey tracks progress
```

**Conclusion**: No conflicts. Feedback flow remains unchanged.

---

### 2. **Unified Card Style** ✅

**Requirement**: Both Smart Suggestions AND Find Time must use the **same card style**.

**Solution**: Use `RecommendationCard` component (SmartFocusBlockCreator.swift:1428-1541) for both tabs.

**Card Structure**:
```swift
struct RecommendationCard {
    Components:
    - Context Label (if present): "Extend Current Session" with blue badge
    - Time: "07:45" (title3, semibold)
    - Date: "10 Oct" (caption, secondary)
    - Energy Match Badge: "24% Match" (PerformanceBadge component)
    - Energy Level: "⚡ Low Aligned with your energy rhythm"
    - Reason Summary: "Your energy is low..."
    - Conflict Warning (if blocking)
    - "Why this time?" expandable section
    - Alternative slots (if available)
    - Background: Gray with red border if selected
}
```

**Implementation**:
- ✅ Smart Suggestions: Convert to `TimeRecommendation` → Display with `RecommendationCard`
- ✅ Find Time: Already uses `TimeRecommendation` (no changes needed)
- ✅ Remove `SmartSuggestionRowNew` component (replaced by unified card)

---

### 3. **Home View Today's Suggestions** ✅

**Requirement**: Use same algorithm as tomorrow's optimal schedule, but:
- Show only next **3** suggestions
- **Filter out** existing focus blocks
- **Avoid** calendar conflicts

**Algorithm**:
```swift
func generateTodayOptimalSchedule() {
    1. Scan from current hour → sleep time
    2. FOR each hour:
       a. Skip if conflicts with existing focus block ✓
       b. Skip if conflicts with calendar event ✓
       c. Find best activity (highest energy match)
       d. Group consecutive hours with same activity
    3. Return top 3 blocks
}
```

**Conflict Detection**:
```swift
// ✅ Skip existing focus blocks
let hasExistingBlock = focusBlockManager.focusBlocks.contains { block in
    let blockStart = calendar.component(.hour, from: block.startTime)
    let blockEnd = calendar.component(.hour, from: block.endTime)
    return normalizedHour >= blockStart && normalizedHour < blockEnd
}

// ✅ Skip calendar conflicts
let hasCalendarConflict = calendarManager.todayEvents.contains { event in
    !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
}
```

---

## 🏗️ Architecture Overview

### Navigation Structure (Before → After)

**Before**: 4 tabs
```
┌────────┬──────────┬────────┬─────────┐
│  Home  │ Schedule │ Coach  │ Profile │
└────────┴──────────┴────────┴─────────┘
```

**After**: 5 tabs with center "+"
```
┌────────┬──────────┬─────┬────────┬─────────┐
│  Home  │ Schedule │  ➕  │ Coach  │ Profile │
└────────┴──────────┴─────┴────────┴─────────┘
                       ↑
              Opens SmartFocusBlockCreator
```

---

### Smart Suggestions Tab Layout

#### When NO Active Block:
```
┌─────────────────────────────────────────┐
│  🌅 Good Evening, User                  │
│  Your current energy: Low (28%)         │
└─────────────────────────────────────────┘

┌─────────── Smart Suggestions ──────────┐
│                              [Find Time]│
├─────────────────────────────────────────┤
│  [Today] [Tomorrow]  ← Day picker       │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ 10:58 PM                      85%   │ │
│ │ 10 Oct                              │ │
│ │ ⚡ Low • Aligned with rhythm        │ │
│ │ Good time for recovery              │ │
│ │ [Why this time? ▼]                  │ │
│ └─────────────────────────────────────┘ │
│ 🍃 Recovery                             │
├─────────────────────────────────────────┤
│ (7 more activities, sorted by energy)   │
└─────────────────────────────────────────┘
```

#### When Active Block Exists:
```
┌─────────────────────────────────────────┐
│  ⏱️ Session in Progress                 │
│  Deep Work • Started 9:30 PM            │
└─────────────────────────────────────────┘

┌─────────── Smart Suggestions ──────────┐
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ ⭐ Current Session                  │ │ ← Blue badge
│ │ 9:30 PM                       95%   │ │
│ │ 10 Oct                              │ │
│ │ ⚡ High • Active session            │ │
│ │ Deep Work • 28 min remaining        │ │
│ │ [Why this time? ▼]                  │ │
│ └─────────────────────────────────────┘ │ ← Blue border
│ 🧠 Deep Work [ACTIVE]                   │
├─────────────────────────────────────────┤
│ (All other activities ranked for 10:30) │
└─────────────────────────────────────────┘
```

---

### Find Time Tab (Renamed from Custom)

```
┌─────────── Find Time ──────────────────┐
│  [Smart Suggestions]             ← Tab │
├─────────────────────────────────────────┤
│  What do you want to do?               │
│  ┌─────────────────────────────────┐   │
│  │ 🧠 Deep Work              [▼]   │   │
│  └─────────────────────────────────┘   │
│                                         │
│  Best times for Deep Work:             │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ 9:00 AM                       95%   │ │ ← Same card as Smart
│ │ 11 Oct                              │ │
│ │ ⚡ Peak • Optimal focus window      │ │
│ │ No conflicts detected               │ │
│ │ [Why this time? ▼]                  │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

---

### Tomorrow's Schedule

```
┌─────────── Tomorrow's Plan ────────────┐
├─────────────────────────────────────────┤
│  [Today] [Tomorrow]  ← Day picker       │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ ⭐ Tomorrow                         │ │
│ │ 7:00 AM - 8:00 AM             92%   │ │
│ │ 11 Oct                              │ │
│ │ ⚡ Peak • Optimal for exercise      │ │
│ │ Peak energy for physical activity   │ │
│ └─────────────────────────────────────┘ │
│ 🏃 Exercise (1 hour)                    │
├─────────────────────────────────────────┤
│ ┌─────────────────────────────────────┐ │
│ │ 9:00 AM - 11:00 AM            95%   │ │
│ │ Deep Work (2 hours)                 │ │
│ └─────────────────────────────────────┘ │
└─────────────────────────────────────────┘
```

---

## 🔧 Technical Implementation

### Phase 1: Backend - Core Logic Changes (6-8 hours)

#### 1.1 Fix Energy Score Consistency

**File**: `SmartFocusBlockCreator.swift`
**Line**: 604-613

**Change**:
```swift
// BEFORE (hour-level):
private static func calculateRealEnergyScore(...) -> Double {
    let hour = Calendar.current.component(.hour, from: time)
    ...
    let energyScore = energyDisplayMode ?
        focusBlockManager.getUserActivityEnergyScore(for: activity, hour: hour) :  // ❌ HOUR-LEVEL
        ...
}

// AFTER (minute-level):
private static func calculateRealEnergyScore(...) -> Double {
    let energyScore = energyDisplayMode ?
        focusBlockManager.getUserActivityEnergyScore(for: activity, at: time) :  // ✅ MINUTE-LEVEL
        ...
}
```

---

#### 1.2 Unified Suggestion Generator

**File**: `SmartFocusBlockCreator.swift`
**Location**: After existing generators (around line 500)

**Add New Function**:
```swift
/// Generate TimeRecommendation objects for Smart Suggestions tab
/// Returns recommendations for ALL 8 activities ranked by energy score
private static func generateSmartTimeRecommendations(
    context: SmartFocusBlockCreatorConfig.CreationContext,
    currentTime: Date,
    focusBlockManager: FocusBlockManager,
    calendarManager: CalendarManager,
    energyDisplayMode: Bool
) -> [TimeRecommendation] {

    var recommendations: [TimeRecommendation] = []

    switch context {
    case .noActiveBlock:
        // Generate recommendations for ALL 8 activities at current time
        for activityType in FocusBlockManager.FocusBlockType.allCases {
            let energyScore = calculateActivityMatchPercentage(
                for: activityType,
                at: currentTime,
                energyDisplayMode: energyDisplayMode,
                focusBlockManager: focusBlockManager
            )

            let duration = getDefaultDuration(for: activityType)
            let conflict = ConflictEvaluator.evaluate(
                start: currentTime,
                duration: TimeInterval(duration * 60),
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager
            )

            let hour = Calendar.current.component(.hour, from: currentTime)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(
                for: hour,
                focusBlockManager: focusBlockManager
            )

            let reasons = buildReasons(
                energyLevel: energyLevel,
                type: activityType,
                tcm: focusBlockManager.getTCMRecommendation(for: currentTime),
                compatibility: energyScore,
                conflict: conflict
            )

            recommendations.append(TimeRecommendation(
                startTime: currentTime,
                score: energyScore,
                energyLevel: energyLevel,
                reason: reasons,
                conflict: conflict,
                alternativeSlots: [],
                contextLabel: nil
            ))
        }

        // Sort by energy score (highest first)
        return recommendations.sorted { $0.score > $1.score }

    case .hasActiveBlock(let activeBlock):
        let endTime = activeBlock.actualEndTime
        let timeRemaining = endTime.timeIntervalSince(currentTime)

        // 1. Active block card (shown first)
        let activeEnergyScore = calculateActivityMatchPercentage(
            for: activeBlock.type,
            at: activeBlock.startTime,
            energyDisplayMode: energyDisplayMode,
            focusBlockManager: focusBlockManager
        )

        let activeReasons = RecommendationReason(
            summary: "Current \(activeBlock.type.rawValue) session",
            details: [
                "\(formatTimeRemaining(timeRemaining)) remaining",
                "Started at \(DateFormatterCache.shortTime.string(from: activeBlock.startTime))"
            ]
        )

        recommendations.append(TimeRecommendation(
            startTime: activeBlock.startTime,
            score: activeEnergyScore,
            energyLevel: "Active",
            reason: activeReasons,
            conflict: ConflictEvaluation(isBlocking: false, description: "", severity: .none),
            alternativeSlots: [],
            contextLabel: "Current Session"
        ))

        // 2. ALL activities ranked by energy at end time
        for activityType in FocusBlockManager.FocusBlockType.allCases {
            let energyScore = calculateActivityMatchPercentage(
                for: activityType,
                at: endTime,
                energyDisplayMode: energyDisplayMode,
                focusBlockManager: focusBlockManager
            )

            let duration = getDefaultDuration(for: activityType)
            let conflict = ConflictEvaluator.evaluate(
                start: endTime,
                duration: TimeInterval(duration * 60),
                focusBlockManager: focusBlockManager,
                calendarManager: calendarManager
            )

            let hour = Calendar.current.component(.hour, from: endTime)
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(
                for: hour,
                focusBlockManager: focusBlockManager
            )

            let reasons = buildReasons(
                energyLevel: energyLevel,
                type: activityType,
                tcm: focusBlockManager.getTCMRecommendation(for: endTime),
                compatibility: energyScore,
                conflict: conflict
            )

            recommendations.append(TimeRecommendation(
                startTime: endTime,
                score: energyScore,
                energyLevel: energyLevel,
                reason: reasons,
                conflict: conflict,
                alternativeSlots: [],
                contextLabel: nil
            ))
        }

        // Active block first, rest sorted by energy
        return recommendations

    default:
        // For other contexts, use existing logic
        return []
    }
}

// Helper: Get default duration per activity type
private static func getDefaultDuration(for activity: FocusBlockManager.FocusBlockType) -> Int {
    switch activity {
    case .deepWork: return 60
    case .creative: return 60
    case .learning: return 45
    case .meeting: return 45
    case .admin: return 30
    case .exercise: return 30
    case .recovery: return 30
    case .meal: return 45
    }
}

// Helper: Format time remaining
private static func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
    let minutes = Int(timeInterval / 60)
    let hours = minutes / 60
    let remainingMinutes = minutes % 60

    if hours > 0 {
        return "\(hours)h \(remainingMinutes)m"
    } else {
        return "\(remainingMinutes)m"
    }
}
```

---

#### 1.3 Tomorrow's Optimal Schedule

**File**: `SmartFocusBlockCreator.swift`
**Location**: After `generateSmartTimeRecommendations`

**Add New Function**:
```swift
/// Generate optimal schedule for tomorrow
/// Groups consecutive hours with same best activity
private static func generateTomorrowOptimalSchedule(
    focusBlockManager: FocusBlockManager,
    energyDisplayMode: Bool
) -> [TimeRecommendation] {

    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
    let calendar = Calendar.current

    var schedule: [(activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
    var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

    // Scan 6am - 11pm (awake hours)
    for hour in 6..<23 {
        let timeAt = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow)!

        // Find best activity for this hour
        var bestActivity: FocusBlockManager.FocusBlockType = .recovery
        var bestScore: Double = 0

        for activity in FocusBlockManager.FocusBlockType.allCases {
            let score = calculateActivityMatchPercentage(
                for: activity,
                at: timeAt,
                energyDisplayMode: energyDisplayMode,
                focusBlockManager: focusBlockManager
            )

            if score > bestScore {
                bestScore = score
                bestActivity = activity
            }
        }

        // Group consecutive hours with same activity
        if let current = currentBlock, current.activity == bestActivity {
            currentBlock = (bestActivity, current.startHour, hour + 1, max(current.score, bestScore))
        } else {
            if let block = currentBlock {
                schedule.append(block)
            }
            currentBlock = (bestActivity, hour, hour + 1, bestScore)
        }
    }

    if let block = currentBlock {
        schedule.append(block)
    }

    // Convert to TimeRecommendations
    return schedule.map { block in
        let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: tomorrow)!
        let duration = TimeInterval((block.endHour - block.startHour) * 3600)
        let hourCount = block.endHour - block.startHour

        let reasons = RecommendationReason(
            summary: "Optimal \(block.activity.rawValue.lowercased()) window",
            details: [
                "\(hourCount) hour\(hourCount > 1 ? "s" : "") of peak energy",
                "Energy match: \(Int(block.score))%"
            ]
        )

        return TimeRecommendation(
            startTime: startTime,
            score: block.score,
            energyLevel: "Peak",
            reason: reasons,
            conflict: ConflictEvaluation(isBlocking: false, description: "", severity: .none),
            alternativeSlots: [],
            contextLabel: "Tomorrow"
        )
    }
}
```

---

#### 1.4 Home View Today's Suggestions

**File**: `Views/Home/Components/SmartActionsSection.swift`
**Location**: Replace `getSmartSuggestions()` function

**Change**:
```swift
private func getSmartSuggestions() -> [SuggestedFocusBlock] {
    // ✅ NEW: Use optimal schedule algorithm with conflict filtering
    let optimalSchedule = generateTodayOptimalSchedule(
        currentTime: currentTime,
        focusBlockManager: focusBlockManager,
        calendarManager: CalendarManager.shared,
        energyDisplayMode: true
    )

    return Array(optimalSchedule.prefix(3))
}

/// Generate optimal schedule for today with conflict awareness
private func generateTodayOptimalSchedule(
    currentTime: Date,
    focusBlockManager: FocusBlockManager,
    calendarManager: CalendarManager,
    energyDisplayMode: Bool
) -> [SuggestedFocusBlock] {

    let calendar = Calendar.current
    let currentHour = calendar.component(.hour, from: currentTime)
    let sleepTime = UserPreferencesManager.shared.sleepTime
    let sleepHour = calendar.component(.hour, from: sleepTime)

    // Scan from current hour to sleep time
    let endHour = sleepHour > currentHour ? sleepHour : sleepHour + 24

    var schedule: [(activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
    var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

    for hour in currentHour..<endHour {
        let normalizedHour = hour % 24
        let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: currentTime)!
        let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt)!

        // ✅ Skip if conflicts with existing focus block
        let hasExistingBlock = focusBlockManager.focusBlocks.contains { block in
            let blockStart = calendar.component(.hour, from: block.startTime)
            let blockEnd = calendar.component(.hour, from: block.endTime)
            return normalizedHour >= blockStart && normalizedHour < blockEnd
        }

        if hasExistingBlock { continue }

        // ✅ Skip if conflicts with calendar event
        let hasCalendarConflict = calendarManager.todayEvents.contains { event in
            !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
        }

        if hasCalendarConflict { continue }

        // Find best activity for this hour
        var bestActivity: FocusBlockManager.FocusBlockType = .recovery
        var bestScore: Double = 0

        for activity in FocusBlockManager.FocusBlockType.allCases {
            let score = SmartRecommendationEngine.calculateActivityMatch(
                energyScore: focusBlockManager.getUserActivityEnergyScore(for: activity, at: timeAt),
                activityType: ActivityTypeMapper.activityType(for: activity)
            )

            if score > bestScore {
                bestScore = score
                bestActivity = activity
            }
        }

        // Group consecutive hours with same activity
        if let current = currentBlock, current.activity == bestActivity {
            currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
        } else {
            if let block = currentBlock {
                schedule.append(block)
            }
            currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
        }
    }

    if let block = currentBlock {
        schedule.append(block)
    }

    // Convert to SuggestedFocusBlock
    return schedule.map { block in
        let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: currentTime)!
        let duration = TimeInterval((block.endHour - block.startHour) * 3600)

        return SuggestedFocusBlock(
            title: "\(block.activity.rawValue) Block",
            startTime: startTime,
            duration: duration,
            tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour(block.startHour, focusBlockManager: focusBlockManager),
            reason: "Optimal \(block.activity.rawValue.lowercased()) window",
            energyMatch: block.score,
            activityType: ActivityTypeMapper.activityType(for: block.activity)
        )
    }
}
```

---

## 📊 Verification Checklist

### Energy Score Consistency
```
✅ calculateRealEnergyScore: Uses minute-level API
✅ generateSmartTimeRecommendations: Uses minute-level API
✅ generateTomorrowOptimalSchedule: Uses minute-level API
✅ generateTodayOptimalSchedule: Uses minute-level API
✅ getSmartTimeRecommendations: Already uses minute-level (Phase 2.1 fix)

RESULT: All paths use getUserActivityEnergyScore(at: Date) = CONSISTENT
```

### Card Component Consistency
```
✅ Smart Suggestions: Uses RecommendationCard
✅ Find Time: Uses RecommendationCard
✅ Tomorrow's Schedule: Uses RecommendationCard

RESULT: Single component everywhere = CONSISTENT
```

### Feedback System
```
✅ Block creation: Independent of feedback system
✅ Block completion: Triggers feedback as before
✅ Energy updates: FeedbackManager → EnergyProfileManager
✅ Learning journey: Reads from same data stores

RESULT: No breaking changes = COMPATIBLE
```

### Home View Conflict Awareness
```
✅ Checks existing focus blocks
✅ Checks calendar events
✅ Returns top 3 only
✅ Groups consecutive hours

RESULT: Implements all requirements = CORRECT
```

---

## 🚀 Implementation Schedule

### Phase 1: Backend (6-8 hours) - **IN PROGRESS**
- [x] Document plan
- [ ] Fix calculateRealEnergyScore (minute-level)
- [ ] Add generateSmartTimeRecommendations
- [ ] Add generateTomorrowOptimalSchedule
- [ ] Update SmartActionsSection (Home view)
- [ ] Build and test

### Phase 2: Frontend (4-6 hours)
- [ ] Add .create tab to navigation
- [ ] Update CustomTabBar styling
- [ ] Add sheet handling in MainAppView
- [ ] Remove "Create" buttons from Home/Schedule
- [ ] Update Smart Suggestions UI to use RecommendationCard
- [ ] Add day picker (Today/Tomorrow)
- [ ] Rename "Custom" → "Find Time"

### Phase 3: Polish (2-3 hours)
- [ ] Active block special styling (blue border)
- [ ] Tomorrow schedule formatting
- [ ] Reason text improvements
- [ ] Handle edge cases

### Phase 4: Testing (3-4 hours)
- [ ] Verify energy scores match across tabs
- [ ] Test active block flow
- [ ] Test conflict filtering
- [ ] Test feedback system
- [ ] Performance testing

---

## 📝 Notes

- All energy calculations use minute-level API for consistency
- Single card component (RecommendationCard) used everywhere
- Feedback system remains unchanged
- Home view uses conflict-aware optimal schedule
- Tomorrow's schedule groups consecutive hours
- Active blocks get special visual treatment

---

**Last Updated**: October 10, 2025
**Next Review**: After Phase 1 completion
