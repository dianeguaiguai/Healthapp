# 🎯 Phase 1: Coach Session Enhancement (Retention-Driven)

**Timeline**: Sprint 1-3 (3 weeks)
**Focus**: Daily Habit Formation (RETENTION_ROADMAP Phase 1)
**Retention Impact**: 🔥🔥🔥 Critical for D1-D7 retention
**Last Updated**: Oct 8, 2025

---

## 📊 Current State (Pre-Phase 1)

### ✅ Already Implemented (75% of Phase 1):
- **StreakManager.swift** - Full streak tracking system
- **MorningBriefingCard** - Personalized morning ritual (6-10 AM)
- **EveningReflectionCard** - Daily reflection (7 PM - 1 AM)
- **CurrentMealGuidanceCard** - Contextual meal timing
- **Profile Streak Stats** - Current/longest streak display

### ❌ Missing Features (25% to complete):
- Streak banner on Home tab (only in Profile)
- Milestone celebration cards
- Streak risk notification (11 PM)
- Dynamic contextual cards (5 types)
- Coach tab analytics (heatmap, matrix, reports)

---

## 🚀 Sprint 1: Complete Streak System (Duolingo-Inspired)

**Timeline**: Week 1 (6-8 hours)
**Status**: 🔄 In Progress
**Retention Impact**: 🔥🔥🔥 Critical

### What We're Building:

#### 1.1 StreakProgressBanner (Replaces DailyProgressSection)
**Design Philosophy**: Inspired by Duolingo's persistent streak display

**Visual Design**:
```
┌──────────────────────────────────────────────┐
│ 🔥🔥🔥  12 Day Streak                        │
│ ┌──────────────────┐                         │
│ │ ████████░░░░░░░░ │  2/3 activities today   │
│ └──────────────────┘                         │
│ "Keep it up! Complete 1 more to maintain"    │
└──────────────────────────────────────────────┘
```

**Features**:
- **Evolving Flame Emoji**:
  - 💫 0 days: "Start your streak"
  - 🔥 1-2 days: Single flame
  - 🔥🔥 3-6 days: Double flame
  - 🔥🔥🔥 7-29 days: Triple flame
  - 🏆 30+ days: Trophy

- **Daily Progress Bar**:
  - Tracks activities completed vs daily goal (default: 3)
  - Visual fill animation as user completes activities
  - Color coding: Green (on track), Orange (needs 1 more), Red (at risk)

- **Motivational Messages**:
  - "Amazing! You're on fire 🔥" (streak > 7 days)
  - "Keep it up! Complete 1 more to maintain" (1 activity away from goal)
  - "You've got this! Start your first activity" (0 activities)
  - "Don't break the streak! Tap to create a block" (after 8 PM, 0 activities)

- **Visual Effects**:
  - Subtle glow animation when streak at risk (after 8 PM)
  - Pulsing effect on milestone days
  - Tap gesture → Navigate to Profile streak stats

**Placement**: HomeView.swift, replacing `DailyProgressSection` (line 85-87)

**File**: `Views/Home/Components/StreakProgressBanner.swift` (~180 lines)

---

#### 1.2 Milestone Celebration System
**Design Philosophy**: Duolingo's confetti + badge celebration

**Milestone Tiers**:
1. **🔰 3 Days - "Getting Started!"**
   - Badge: Bronze flame
   - Message: "You're building an incredible habit!"
   - Unlock: Basic streak tracking

2. **🔥 7 Days - "One Week Warrior!"**
   - Badge: Silver flame
   - Message: "A full week of dedication - you're unstoppable!"
   - Unlock: Streak freeze feature

3. **⭐ 14 Days - "Two Week Champion!"**
   - Badge: Gold star
   - Message: "Two weeks of consistency - you're a champion!"
   - Unlock: Weekly progress reports

4. **💎 30 Days - "Monthly Master!"**
   - Badge: Diamond
   - Message: "One month of excellence - you're mastering your energy!"
   - Unlock: Advanced analytics

5. **🏆 100 Days - "Centurion!"**
   - Badge: Platinum trophy
   - Message: "100 days of dedication - you're legendary!"
   - Unlock: Hall of Fame

**Celebration Design**:
```
┌──────────────────────────────────────────────┐
│               🎉 AMAZING! 🎉                  │
│         [Confetti Animation]                  │
│                                               │
│              🔥🔥🔥                           │
│           7-DAY STREAK!                       │
│                                               │
│   "You're building an incredible habit!"     │
│                                               │
│        [Claim Your Badge]                     │
│        [Share Achievement]                    │
└──────────────────────────────────────────────┘
```

**Technical Features**:
- Confetti particle animation (SwiftUI particle system)
- Badge unlock animation (scale + rotate effect)
- Haptic feedback (celebration pattern)
- Share sheet integration (share image + text)
- One-time display per milestone (UserDefaults tracking)
- Auto-dismiss after 10 seconds or user interaction

**Placement**: `.overlay()` on HomeView, presented when milestone triggered

**Files**:
- `Views/Home/Components/MilestoneCelebrationCard.swift` (~200 lines)
- `Models/MilestoneManager.swift` (~120 lines)

---

#### 1.3 Streak Risk Notification
**Design Philosophy**: Gentle reminder, not nagging

**Notification Strategy**:
- **Trigger Condition**: 11 PM + no activity today + current streak > 0
- **Frequency**: Daily (if condition met)
- **Tone**: Encouraging, not punitive

**Notification Content**:
```
Title: ⏰ Streak at Risk!
Body: Don't break your 12-day streak! Quick check-in saves it.

Actions:
[Create Block] → Deep link to SmartFocusBlockCreator
[Check Energy] → Deep link to QuickEnergyCheck
[Dismiss]
```

**Technical Implementation**:
```swift
// In NotificationManager.swift
func scheduleStreakRiskNotification() {
    guard StreakManager.shared.isStreakAtRisk() else { return }

    let content = UNMutableNotificationContent()
    content.title = "⏰ Streak at Risk!"
    content.body = "Don't break your \(StreakManager.shared.currentStreak)-day streak! Quick check-in saves it."
    content.sound = .default
    content.categoryIdentifier = "STREAK_RISK"

    // Schedule for 11 PM
    var dateComponents = DateComponents()
    dateComponents.hour = 23
    dateComponents.minute = 0

    let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
    let request = UNNotificationRequest(identifier: "streak_risk_\(Date())", content: content, trigger: trigger)

    UNUserNotificationCenter.current().add(request)
}
```

**Deep Link Actions**:
- "Create Block" → `circadianoptimizer://create-block`
- "Check Energy" → `circadianoptimizer://energy-check`

**File to Modify**: `Managers/NotificationManager.swift` (add method + call in `scheduleSmartNotifications()`)

---

#### 1.4 Streak Protection Badge (Duolingo-Style)
**Design Philosophy**: Safety net for committed users

**Feature Design**:
```
┌──────────────────────────────────────────────┐
│ Your Progress                                 │
│                                               │
│ 🔥 12        🏆 15        📅 45               │
│ Current     Longest     Total Days            │
│                                               │
│ 🛡️ Streak Freeze Available                  │
│ "Use within 24h if you miss a day"           │
│ [Learn More]                                  │
└──────────────────────────────────────────────┘
```

**Features**:
- **Unlock Condition**: 7-day streak achieved
- **Mechanics**:
  - One-time use per week
  - 24-hour grace period to record activity
  - Auto-resets every Sunday
  - Visual indicator (shield icon + text)

- **User Benefits**:
  - Reduces anxiety about breaking streak
  - Encourages long-term consistency
  - Builds trust in the system

**Technical Implementation**:
```swift
// In StreakManager.swift
@Published var streakFreezeAvailable: Bool = false
@Published var streakFreezeUsedThisWeek: Bool = false

func checkStreakFreeze() {
    // Unlock after 7-day streak
    if currentStreak >= 7 {
        streakFreezeAvailable = true
    }
}

func useStreakFreeze() {
    guard streakFreezeAvailable && !streakFreezeUsedThisWeek else { return }

    // Extend grace period by 24h
    let gracePeriodEnd = Date().addingTimeInterval(86400)
    UserDefaults.standard.set(gracePeriodEnd, forKey: "streakFreeze_gracePeriodEnd")
    streakFreezeUsedThisWeek = true

    // Reset every Sunday
    // ... implementation
}
```

**Placement**: ProfileView.swift, in streak stats section (after line 100)

**File to Modify**: `Views/Profile/ProfileView.swift` (add streak freeze badge)

---

### Files Summary - Sprint 1:

**Files to Create** (3 files):
1. `Views/Home/Components/StreakProgressBanner.swift` (~180 lines)
2. `Views/Home/Components/MilestoneCelebrationCard.swift` (~200 lines)
3. `Models/MilestoneManager.swift` (~120 lines)

**Files to Modify** (4 files):
1. `Views/Home/HomeView.swift` (replace DailyProgressSection → StreakProgressBanner)
2. `Managers/NotificationManager.swift` (add streak risk notification)
3. `Views/Profile/ProfileView.swift` (add streak freeze badge)
4. `Models/StreakManager.swift` (add milestone tracking + freeze logic)

**Total Lines**: ~500 new lines + ~100 modified lines

---

### Success Criteria - Sprint 1:

**User Experience**:
- ✅ Streak counter always visible on Home tab
- ✅ Daily progress bar shows activities completed
- ✅ Milestone celebrations appear on achievement
- ✅ Streak risk notification fires at 11 PM (if needed)
- ✅ Streak freeze badge visible in Profile (after 7-day streak)

**Technical**:
- ✅ No crashes or performance issues
- ✅ Smooth animations (60 FPS)
- ✅ Proper UserDefaults persistence
- ✅ Deep links work correctly
- ✅ Haptic feedback feels satisfying

**Metrics**:
- D1 retention: 80%+ (return next day)
- Streak maintenance: 60%+ maintain 3+ day streak
- Milestone completion: 40%+ reach 7-day milestone
- Notification engagement: 25%+ tap streak risk notification

---

## 🎯 Sprint 2: Dynamic Contextual Cards

**Timeline**: Week 2 (6-8 hours)
**Status**: 📋 Planned
**Retention Impact**: 🔥🔥 High

### What We'll Build:

#### 2.1 ContextualCardEngine
**Purpose**: Intelligent card selection and priority ordering

**Card Types** (5 cards):
1. **🚨 EnergyWarningCard** (Priority 1 - Highest)
   - Trigger: Scheduled block during slug hours (energy < 2.5/6)
   - Message: "⚠️ Meeting at 3 PM during low energy window"
   - Action: "Consider rescheduling to 10 AM (peak energy)"

2. **⏰ RechargeReminderCard** (Priority 2)
   - Trigger: Active focus block running 3+ hours
   - Message: "⏰ You've been working for 3.5 hours"
   - Action: "5-minute break recommended for sustained energy"

3. **🌙 WindDownCard** (Priority 3)
   - Trigger: 2 hours before sleep time
   - Message: "🌙 Sleep in 2 hours - start winding down"
   - Action: "Avoid screens, try NSDR or light reading"

4. **🎯 PerfectTimingCard** (Priority 4)
   - Trigger: Current hour matches high-energy activity well
   - Message: "🎯 Great timing for Deep Work right now!"
   - Action: "Your energy is at 4.5/6 - perfect match"

5. **📈 TrendingUpCard** (Priority 5 - Lowest)
   - Trigger: 3-day improvement in energy scores (15%+ increase)
   - Message: "📈 Your energy is up 15% this week!"
   - Action: "Keep up the momentum - you're optimizing well"

**Display Logic**:
- Max 2 cards displayed at once
- Priority ordering (highest priority first)
- Daily dismissible (date-keyed UserDefaults)
- Smart filtering (don't show conflicting cards)

**Placement**: HomeView, before StreakProgressBanner

**Files**:
- `Models/ContextualCardEngine.swift` (~150 lines)
- `Views/Home/Components/EnergyWarningCard.swift` (~80 lines)
- `Views/Home/Components/RechargeReminderCard.swift` (~80 lines)
- `Views/Home/Components/WindDownCard.swift` (~80 lines)
- `Views/Home/Components/PerfectTimingCard.swift` (~80 lines)
- `Views/Home/Components/TrendingUpCard.swift` (~80 lines)
- `Views/Home/Components/ContextualCardsSection.swift` (~100 lines)

---

#### 2.2 HomeView Integration

**New HomeView Order** (after Sprint 2):
1. Greeting + Name
2. MorningBriefingCard (6-10 AM)
3. CurrentMealGuidanceCard (meal windows)
4. EveningReflectionCard (7 PM - 1 AM)
5. EnergyNowCard (energy status)
6. SmartActionsSection (suggestions)
7. QuickFeedbackWidget
8. **→ NEW: ContextualCardsSection ← HERE**
9. StreakProgressBanner

**Expected Impact**:
- Proactive coaching throughout day
- Timely interventions
- Increased engagement with smart suggestions

---

### Success Criteria - Sprint 2:

**User Experience**:
- ✅ Contextual cards appear at right moments
- ✅ Max 2 cards displayed at once
- ✅ Cards dismissible per day
- ✅ Messages feel timely and relevant

**Technical**:
- ✅ Efficient card generation (<10ms)
- ✅ Proper priority ordering
- ✅ No duplicate cards

**Metrics**:
- Card engagement: 40%+ tap on card actions
- Daily active users: 50%+ increase
- Session length: 20%+ increase

---

## 📊 Sprint 3: Coach Tab Analytics

**Timeline**: Week 3 (8-10 hours)
**Status**: 📋 Planned
**Retention Impact**: 🔥 Medium-High

### What We'll Build:

#### 3.1 Energy Heatmap Card
**Purpose**: Visualize energy patterns over time

**Design**:
```
         8  9  10 11 12 13 14 15 16 17 18 19 20 21 22
Mon     🟢 🟢 🟢 🟡 🟡 🟠 🟠 🟡 🟢 🟢 🟡 🟡 🟠 🔴 🔴
Tue     🟢 🟢 🟢 🟢 🟡 🟡 🟡 🟡 🟢 🟢 🟡 🟡 🟠 🔴 🔴
Wed     🟡 🟢 🟢 🟡 🟡 🟠 🟠 🟡 🟢 🟡 🟡 🟠 🟠 🔴 🔴
...
```

**Features**:
- 7x15 grid (Mon-Sun × 8 AM - 10 PM)
- Color intensity = energy level
- Tap cell → "You feel best on Tuesday at 10 AM"
- Time range picker: 7D/30D/90D

**File**: `Views/Coach/Components/EnergyHeatmapCard.swift` (~250 lines)

---

#### 3.2 Performance Matrix Card
**Purpose**: Show optimal times for each activity

**Design**:
```
                 Morning  Midday  Afternoon  Evening
Deep Work          🟢      🟢       🟡        🔴
Creative Work      🟡      🟢       🟢        🟡
Meetings           🔴      🟢       🟡        🟡
Admin Tasks        🟡      🟡       🟢        🟢
Exercise           🟢      🟡       🟡        🟢
```

**Legend**:
- 🟢 Excellent (80-100% match)
- 🟡 Good (60-79% match)
- 🟠 Fair (40-59% match)
- 🔴 Poor (<40% match)

**Features**:
- Based on user ratings + completion data
- Minimum 3 samples per cell to show color
- Tap cell → See specific blocks & feedback

**File**: `Views/Coach/Components/PerformanceMatrixCard.swift` (~200 lines)

---

#### 3.3 Weekly Progress Card
**Purpose**: Automated weekly summary and report

**Design**:
```
┌──────────────────────────────────────────────┐
│ Week in Review (Oct 1 - Oct 7)               │
│                                               │
│ 🔥 Streak: 7 days maintained                 │
│ ✅ Focus Blocks: 15 completed (75% of goal)  │
│ 📈 Energy Optimization: ↑18% from last week  │
│ ⭐ Best Performance: Tuesday at 10 AM        │
│                                               │
│ Next Week Preview:                            │
│ Peak hours: Mon-Wed 9-11 AM                  │
└──────────────────────────────────────────────┘
```

**Features**:
- Automated Sunday 8 PM notification
- Shows: Streak, blocks completed, energy trend, best day/time
- Next week forecast
- Shareable summary image

**Files**:
- `Views/Coach/Components/WeeklyProgressCard.swift` (~150 lines)
- `Managers/WeeklyReportManager.swift` (~200 lines)

---

#### 3.4 Coach Tab Integration

**Current CoachView Structure** (KEEP ALL 5 EXISTING CARDS):
```
CoachView (EnergyInsightsView.swift)
├── Header + Time Range Picker (7D/30D/90D)
├── DailyCoachingMessageCard ← KEEP
├── EnergyActivityOptimizationCard ← KEEP
├── FocusBlockMomentumCard ← KEEP
├── CoachingInsightsCard ← KEEP
├── EnergyOptimizationTipsCard ← KEEP
└── [New cards appended below] ↓
```

**New CoachView Structure** (after Sprint 3):
```
CoachView
├── [All 5 existing cards] ← UNCHANGED
├── **NEW: EnergyHeatmapCard** ← ADD
├── **NEW: PerformanceMatrixCard** ← ADD
└── **NEW: WeeklyProgressCard** ← ADD
```

**File to Modify**: `Shared/EnergyInsightsView.swift` (append 3 new cards after line 99)

---

### Success Criteria - Sprint 3:

**User Experience**:
- ✅ Heatmap reveals visual patterns
- ✅ Performance matrix guides scheduling
- ✅ Weekly report feels comprehensive
- ✅ All existing coach cards still work

**Technical**:
- ✅ Efficient rendering (heatmap < 100ms)
- ✅ Accurate data calculations
- ✅ No breaking changes to existing cards

**Metrics**:
- Power user engagement: 30%+ view analytics weekly
- Data-driven optimization: 20%+ reschedule based on insights
- Weekly report opens: 50%+ open Sunday notification

---

## 📈 Overall Phase 1 Success Metrics

### Activation Metrics (First 7 Days):
- **D1 retention**: 80%+ (return next day)
- **D7 retention**: 50%+ (return within 7 days)
- **3+ day streak**: 40%+ of users
- **First milestone**: 70%+ reach 3-day milestone

### Engagement Metrics (D7-D30):
- **DAU/MAU ratio**: 35%+ (use at least 12 days/month)
- **Daily check-ins**: 50%+ of active users
- **Card interactions**: 40%+ tap on contextual cards
- **Streak maintenance**: 60%+ maintain 7+ day streak

### Retention Metrics (D30+):
- **D30 retention**: 60%+ (return after 30 days)
- **Monthly milestone**: 30%+ reach 30-day streak
- **Weekly engagement**: 5+ sessions/week
- **Analytics usage**: 30%+ view coach tab analytics

---

## 🎯 Implementation Strategy

### Week 1: Sprint 1 - Streak System
**Focus**: Foundation for daily habit formation

**Day 1-2**: StreakProgressBanner + MilestoneManager
**Day 3-4**: MilestoneCelebrationCard + animations
**Day 5**: Notifications + streak freeze
**Day 6**: Testing + polish

### Week 2: Sprint 2 - Contextual Cards
**Focus**: Proactive engagement throughout day

**Day 1-2**: ContextualCardEngine + card logic
**Day 3-4**: 5 card components
**Day 5**: HomeView integration
**Day 6**: Testing + refinement

### Week 3: Sprint 3 - Coach Analytics
**Focus**: Long-term retention through insights

**Day 1-3**: Energy heatmap + performance matrix
**Day 4-5**: Weekly progress card + report manager
**Day 6**: CoachView integration + testing

---

## 📝 Notes

**Design Principles**:
- **Duolingo-inspired**: Gamification, gentle reminders, visual progression
- **Non-intrusive**: Max 2 contextual cards, daily dismissible
- **Data-driven**: Analytics based on real user data
- **Retention-first**: Every feature drives daily return

**Technical Considerations**:
- Maintain backward compatibility (don't break existing features)
- Efficient rendering (60 FPS on all devices)
- Proper UserDefaults management (daily reset keys)
- Haptic feedback for key moments

**Future Enhancements** (Post-Phase 1):
- Social features (compare streaks with friends)
- Custom milestone rewards (user-defined goals)
- Advanced analytics (ML-powered predictions)
- Widget support (home screen streak display)

---

**Next Step**: Execute Sprint 1 (Complete Streak System)
