# 🎯 CircadianOptimizer - User Retention Roadmap

**Goal**: Transform first-time users into daily active users with 60%+ 30-day retention

**Last Updated**: Oct 2025

---

## 📊 Current State Analysis

### ✅ What's Already Implemented

**Home Tab** (5 sections):
- ✅ EnergyNowCard - Real-time energy level display
- ✅ MealGuidance - Meal timing recommendations
- ✅ SmartActions - 3 daily suggestions with one-tap creation
- ✅ DailyProgress - Energy optimization ring + aligned activities count
- ✅ QuickEnergyCheck - 1-5 energy rating (2-hour cooldown)

**Schedule Tab**:
- ✅ Today/Tomorrow switcher
- ✅ Focus block creation and editing
- ✅ Conflict detection & resolution
- ✅ Calendar sync status
- ✅ One-tap creation from suggestions

**Coach Tab** (EnergyInsightsView):
- ✅ Time range picker (7D/30D/90D)
- ✅ Daily coaching message
- ✅ Energy-activity optimization insights
- ✅ Focus block momentum tracking
- ✅ Sub-tabs: TCM, Sleep, Performance

**Data Collection**:
- ✅ Onboarding preferences (50% weight on energy scores)
- ✅ Energy ratings after focus blocks
- ✅ Focus block completion tracking
- ✅ Activity-energy correlations

**Onboarding**:
- ✅ 6-step onboarding flow
- ✅ Wake-time adaptive questionnaire
- ✅ Personal energy patterns (3-hour granularity)
- ✅ High-energy activities selection
- ✅ Magic moment generation

### ❌ Critical Gaps for Retention

**Daily Habit Formation**:
- ❌ No streak tracking
- ❌ No daily check-in prompts
- ❌ No habit rewards/achievements
- ❌ No morning routine ritual

**Proactive Engagement**:
- ❌ No notifications (morning briefing, reminders, alerts)
- ❌ No contextual cards (weather, energy warnings)
- ❌ No "coaching moments" throughout day
- ❌ No end-of-day reflection

**Visible Progress**:
- ❌ No energy heatmap (what hours = best results)
- ❌ No weekly/monthly trend charts
- ❌ No performance matrix (activity × time)
- ❌ No personal records/milestones

**Social Proof & Gamification**:
- ❌ No achievements/badges
- ❌ No progress levels
- ❌ No "wins" celebration
- ❌ No comparative insights ("better than 70% of users")

**Feedback Loop**:
- ✅ Energy ratings exist BUT:
  - ❌ Not visible enough (buried in sections)
  - ❌ No notification to prompt rating
  - ❌ No "impact" shown after rating
  - ❌ No weekly summary of improvements

---

## 🎯 Retention Strategy Framework

### The Hook: First 7 Days

**Goal**: Get user to complete 3 focus blocks in first week

**Key Metrics**:
- D1 retention: 80%+ (return next day)
- D7 retention: 50%+ (return within 7 days)
- 3 blocks completed: 70%+ (high correlation with long-term retention)

### The Habit: Days 8-30

**Goal**: Establish daily check-in habit (morning + evening)

**Key Metrics**:
- DAU/MAU ratio: 40%+ (use at least 12 days/month)
- 3+ day streak: 60%+ of users
- Daily check-ins: 50%+ of active users

### The Sticky: Days 31+

**Goal**: User sees measurable improvement in energy/productivity

**Key Metrics**:
- D30 retention: 60%+
- 7+ day streak: 40%+ of users
- Weekly engagement: 5+ sessions/week

---

## 🚀 Implementation Phases

### **Phase 1: Daily Habit Formation** ⭐ HIGHEST PRIORITY

**Timeline**: 2-3 sessions
**Retention Impact**: 🔥🔥🔥 (Critical for D1-D7 retention)

#### 1.1 Streak System (Session 1)

**What to Build**:
```swift
// New file: Models/StreakManager.swift
- Track current streak (consecutive days with activity)
- Track longest streak
- Track total active days
- Fire notification if streak at risk (11 PM, no activity today)
- Reset at midnight if no activity
```

**Where to Display**:
- Home tab header: "🔥 12 day streak" (prominent placement)
- Profile tab: Streak stats + calendar heatmap
- Milestone cards: "Amazing! 7 day streak 🎉"

**User Value**:
- Creates daily return habit
- Loss aversion (don't break the streak!)
- Visible progress

#### 1.2 Morning Briefing Ritual (Session 1)

**What to Build**:
```swift
// Enhance existing HomeView with morning ritual section
- Show when user opens app before 10 AM
- "Good morning, [Name]! Your peak hours today are 10 AM - 2 PM"
- 3 key insights: Energy forecast, Best time for [high-energy activity], Caffeine timing
- "Start your day" CTA → Create morning focus block
```

**User Value**:
- Establishes morning check-in habit
- Immediate value (actionable insights)
- Reduces decision fatigue

#### 1.3 Evening Reflection (Session 2)

**What to Build**:
```swift
// New section: EveningReflectionCard (shown 7 PM - midnight)
- "How was your energy today?" (1-5 rating)
- "Did you accomplish your top priority?" (Yes/No)
- "Tomorrow's focus:" (text input, optional)
- Shows daily progress ring + streak status
```

**User Value**:
- Bookends the day (morning + evening ritual)
- Reinforces daily habit
- Prepares for next day

**Files to Create/Modify**:
- `Models/StreakManager.swift` (NEW)
- `Views/Home/Components/StreakBanner.swift` (NEW)
- `Views/Home/Components/MorningBriefingCard.swift` (NEW)
- `Views/Home/Components/EveningReflectionCard.swift` (NEW)
- `Views/Home/HomeView.swift` (MODIFY - add conditional sections)
- `Views/Profile/ProfileView.swift` (MODIFY - add streak stats)

---

### **Phase 2: Proactive Engagement** ⭐ HIGH PRIORITY

**Timeline**: 2-3 sessions
**Retention Impact**: 🔥🔥 (Critical for D7-D30 retention)

#### 2.1 Smart Notifications (Session 1)

**What to Build**:
```swift
// New file: Managers/NotificationManager.swift
- Morning briefing: 8 AM (personalized to wake time)
- Pre-block reminder: 15 min before scheduled block
- Streak risk: 11 PM if no activity today
- Energy warning: "Meeting at 2 PM during low energy window"
- Feedback prompt: "Rate your energy after [Activity]" (1 hour after block ends)
```

**Notification Strategy**:
- Max 3 notifications/day (avoid spam)
- All notifications actionable
- User can customize in settings

**User Value**:
- Brings user back to app
- Timely, contextual reminders
- Prevents missed opportunities

#### 2.2 Contextual Home Cards (Session 2)

**What to Build**:
```swift
// Dynamic cards that appear based on context
- "⚠️ Energy Warning" - Scheduled block during slug hours
- "🎯 Perfect Timing" - Current hour matches activity energy
- "📈 Trending Up" - 3-day improvement in energy scores
- "⏰ Time to Recharge" - Been working 3+ hours straight
- "🌙 Wind Down" - Approaching sleep window
```

**Display Logic**:
- Insert between existing Home sections
- Max 2 contextual cards at once
- Dismiss button (user control)
- Smart ordering (warnings first)

**User Value**:
- App feels intelligent and aware
- Timely interventions
- Proactive coaching

#### 2.3 Enhanced Feedback Loop (Session 3)

**What to Build**:
```swift
// Improve existing QuickEnergyCheckSection
- Make more prominent (move to top of Home)
- Add notification 1 hour after block ends
- Show immediate feedback: "Thanks! This helps us improve suggestions by 15%"
- Weekly summary: "You rated 5 energy blocks this week. Here's what we learned..."
```

**User Value**:
- Closes feedback loop
- Shows impact of participation
- Reinforces engagement

**Files to Create/Modify**:
- `Managers/NotificationManager.swift` (NEW)
- `Views/Home/Components/ContextualCard.swift` (NEW)
- `Views/Home/Components/QuickEnergyCheckSection.swift` (MODIFY - enhance UI)
- `Views/Home/HomeView.swift` (MODIFY - add contextual cards)
- `ContentView.swift` (MODIFY - request notification permissions)

---

### **Phase 3: Visible Progress** ⭐ MEDIUM-HIGH PRIORITY

**Timeline**: 3-4 sessions
**Retention Impact**: 🔥 (Critical for D30+ retention)

#### 3.1 Energy Heatmap (Session 1)

**What to Build**:
```swift
// New tab in Coach section: "Insights" → "Heatmap"
- 7x24 grid (days × hours)
- Color intensity = energy level
- Tap cell → "You feel best on Tuesdays at 10 AM"
- Shows patterns over time (7D/30D/90D)
```

**User Value**:
- Visualize energy patterns at a glance
- Discover insights (e.g., "I'm always low on Monday mornings")
- Makes abstract data concrete

#### 3.2 Performance Matrix (Session 2)

**What to Build**:
```swift
// New section in Coach tab
- Matrix: Activities (rows) × Time blocks (columns)
- Shows "optimal times" for each activity
- Color coding: Green = high performance, Red = poor performance
- Based on user ratings + completion data
```

**Example Display**:
```
               Morning  Midday  Afternoon  Evening
Deep Work        🟢      🟢       🟡        🔴
Creative         🟡      🟢       🟢        🟡
Meetings         🔴      🟢       🟡        🟡
Admin            🟡      🟡       🟢        🟢
```

**User Value**:
- Actionable insights (schedule deep work in morning)
- Data-driven optimization
- Validates app's recommendations

#### 3.3 Weekly Progress Report (Session 3)

**What to Build**:
```swift
// Automated weekly email/notification (Sundays at 8 PM)
- "Your week in review"
- Streak status (maintained/broken)
- Focus blocks completed (X/Y goal)
- Energy optimization score (↑15% from last week)
- Best performing day/time
- Insight: "You're most productive on Tuesdays at 10 AM"
- Preview: "Next week's peak hours: [forecast]"
```

**User Value**:
- Regular engagement touchpoint
- Celebrates progress
- Encourages return

#### 3.4 Achievements & Milestones (Session 4)

**What to Build**:
```swift
// New file: Models/AchievementManager.swift
- Track achievements:
  - First focus block ✅
  - 3-day streak 🔥
  - 7-day streak 🔥🔥
  - 30-day streak 🔥🔥🔥
  - 10 focus blocks completed
  - 50 energy ratings submitted
  - Perfect week (7 days active)
  - Early bird (5 morning check-ins)
  - Night owl optimization
- Toast notification when unlocked
- Badge display in Profile tab
```

**User Value**:
- Gamification
- Sense of progress
- Social proof (can share achievements)

**Files to Create/Modify**:
- `Views/Coach/Components/EnergyHeatmap.swift` (NEW)
- `Views/Coach/Components/PerformanceMatrix.swift` (NEW)
- `Models/AchievementManager.swift` (NEW)
- `Views/Profile/Components/AchievementsGrid.swift` (NEW)
- `Managers/WeeklyReportManager.swift` (NEW)
- `Views/Coach/EnergyInsightsView.swift` (MODIFY - add heatmap tab)

---

### **Phase 4: Optimization & Polish** ⭐ MEDIUM PRIORITY

**Timeline**: 2-3 sessions
**Retention Impact**: 🔥 (Improves overall experience)

#### 4.1 Onboarding Optimization (Session 1)

**What to Build**:
- Reduce onboarding to 4 steps (currently 6)
- Add "Skip" option (can fill in later)
- Show value immediately after step 2
- Progressive disclosure (don't ask everything upfront)

**User Value**:
- Faster time-to-value
- Reduces drop-off
- Can skip and explore

#### 4.2 Empty States & Guidance (Session 2)

**What to Build**:
```swift
// Add helpful empty states everywhere
- Schedule tab (no blocks): "Create your first focus block" + CTA
- Coach tab (no data): "Complete 3 blocks to unlock insights"
- Streak broken: "Start fresh today!" (encouraging, not punitive)
```

**User Value**:
- Clear next steps
- Reduces confusion
- Encouraging tone

#### 4.3 Settings & Customization (Session 3)

**What to Build**:
```swift
// Expand Profile/Settings
- Notification preferences (choose which notifications)
- Streak settings (reminder time)
- Daily goal (X focus blocks/day)
- Theme preference (dark mode optimization)
- Data export (CSV/PDF reports)
```

**User Value**:
- User control
- Personalization
- Power user features

**Files to Create/Modify**:
- `Views/Onboarding/OnboardingFlowView.swift` (MODIFY - reduce steps)
- `Views/Components/EmptyState.swift` (NEW - reusable component)
- `Views/Profile/SettingsView.swift` (MODIFY - expand settings)

---

## 📈 Success Metrics & Tracking

### Key Metrics to Track

**Activation Metrics** (First 7 Days):
- % users who complete onboarding
- % users who create first focus block within 24h
- % users who return on D1 (next day)
- % users who complete 3 blocks by D7

**Engagement Metrics** (D7-D30):
- DAU/MAU ratio
- Average session length
- Average sessions per week
- % users with 3+ day streak
- % users who rate energy after blocks

**Retention Metrics** (D30+):
- D7 retention rate
- D30 retention rate
- D90 retention rate
- Cohort retention curves
- Churn rate

**Feature Adoption**:
- % users with notifications enabled
- % users who check morning briefing
- % users who complete evening reflection
- % users who view Coach insights

### Target Benchmarks

**Phase 1 Complete** (Habit Formation):
- D1 retention: 80%+
- D7 retention: 50%+
- 3+ day streak: 40%+ of D7 users

**Phase 2 Complete** (Proactive Engagement):
- DAU/MAU: 35%+
- Daily check-ins: 40%+ of active users
- Energy ratings: 60%+ of blocks rated

**Phase 3 Complete** (Visible Progress):
- D30 retention: 60%+
- 7+ day streak: 30%+ of D30 users
- Weekly engagement: 5+ sessions/week

---

## 🎯 Recommended Implementation Order

### Sprint 1-2: Foundation (Weeks 1-2)
1. **Streak System** - Core habit formation
2. **Morning Briefing** - Daily ritual
3. **Smart Notifications** - Bring users back

**Rationale**: Establishes daily habit loop (morning check-in → streak motivation → notifications)

### Sprint 3-4: Engagement (Weeks 3-4)
1. **Evening Reflection** - Bookend the day
2. **Contextual Cards** - Proactive coaching
3. **Enhanced Feedback Loop** - Close the loop

**Rationale**: Deepens engagement with multiple touchpoints per day

### Sprint 5-6: Progress (Weeks 5-6)
1. **Energy Heatmap** - Visual insights
2. **Performance Matrix** - Actionable data
3. **Achievements** - Gamification

**Rationale**: Shows value of data collection, encourages continued use

### Sprint 7: Polish (Week 7)
1. **Weekly Report** - Regular touchpoint
2. **Onboarding Optimization** - Reduce friction
3. **Settings Expansion** - User control

**Rationale**: Rounds out experience, reduces friction

---

## 🔄 Retention Loops

### Daily Loop
1. Morning briefing (8 AM notification)
2. Check app → See streak + peak hours
3. Create focus block
4. Work during block
5. Rate energy after block (notification)
6. Evening reflection (9 PM)
7. See daily progress + streak maintained
8. **Return tomorrow to continue streak**

### Weekly Loop
1. Complete 5+ days this week
2. Sunday evening: Weekly report
3. See progress (energy ↑15%, 6 blocks completed)
4. Get excited for next week
5. **Return Monday to start strong**

### Monthly Loop
1. View 30-day trends in Coach tab
2. See heatmap patterns emerge
3. Unlock achievements (30-day streak!)
4. Compare to previous month
5. **Continue optimizing**

---

## 💡 Quick Wins (High Impact, Low Effort)

1. **Streak counter in Home tab** (2 hours)
   - Instant habit formation trigger
   - Files: Add StreakBanner to HomeView

2. **Notification for streak risk** (3 hours)
   - Prevents streak loss
   - Files: NotificationManager + local notification

3. **Morning greeting personalization** (1 hour)
   - Makes app feel personal
   - Files: HomeView.swift line 72-75 (already exists, enhance)

4. **Feedback impact message** (2 hours)
   - Shows value of participation
   - Files: QuickEnergyCheckSection.swift

5. **Achievement toast notifications** (4 hours)
   - Celebrates milestones
   - Files: AchievementManager + ToastView component

---

## 🚫 Anti-Patterns to Avoid

1. **Spam notifications** - Max 3/day, all actionable
2. **Overwhelming empty state** - Show one CTA at a time
3. **Punitive language** - "Streak broken" → "Start fresh!"
4. **Feature bloat** - Build retention first, features second
5. **Data without insights** - Always show "so what?"
6. **Dark patterns** - No fake urgency, no manipulation

---

## 📝 Notes

- This roadmap prioritizes **user retention** over new features
- All phases build on existing foundation (no major refactoring needed)
- Focus on **daily habits** first, then weekly/monthly engagement
- **Data-driven**: Track metrics after each phase, iterate
- **User-centric**: Every feature answers "Why would user return tomorrow?"

**Next Step**: Start with Phase 1 (Streak System + Morning Briefing) for maximum retention impact.
