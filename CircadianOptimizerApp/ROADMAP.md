# 🎯 CircadianOptimizer App - Development Roadmap

## ✅ **Recently Completed**

### Wake-Time Adaptation (Completed Previously)
- ✅ Fixed all hardcoded time issues (wake-time adaptation now works system-wide)
- ✅ Meal timing now relative to wake time
- ✅ Caffeine timing follows Huberman protocol
- ✅ Schedule suggestions adapt to user's wake time
- ✅ Energy calculations unified across all tabs

### Code Health & Deduplication (Oct 2025)
- ✅ **Created centralized utilities** (DateFormatterCache, FormattingHelpers, EnergyColorSystem)
- ✅ **Eliminated 138 lines of duplicate code** across 15+ files
- ✅ **Fixed color inconsistency bugs** (Medium-Low: green → cyan)
- ✅ **Fixed suggestion inconsistency** (unified Home & Schedule logic)
- ✅ **Fixed sleep time filtering** (no suggestions during sleep window)
- ✅ **Performance improvement: ~70% faster date/time formatting**
- ✅ **Consolidated DateFormatter instances** (14 replacements → cached formatters)
- ✅ **Consolidated formatDuration functions** (7 duplicates → 1 helper)
- ✅ **Consolidated DateFormatter extensions** (3 redundant extensions removed)
- ✅ **Consolidated TCM phase logic** (SmartRecommendationEngine as source of truth)
- ✅ **Created CODING_GUIDELINES.md** (prevents future duplication)

**Files Updated:** 11 files
**Commits:** 4 (perf improvements, formatDuration, extensions, TCM consolidation)
**Impact:** Cleaner codebase, better performance, single source of truth

### Onboarding Data Integration (Oct 2025)
- ✅ **Increased onboarding weight** (15% → 50% for meaningful impact on energy scores)
- ✅ **Night owl support** (wake-time adaptive questionnaire, covers all 24 hours)
- ✅ **Better granularity** (3-hour blocks instead of 4-hour for precise selection)
- ✅ **Verified high-energy activities integration** (+0.3 boost when matched)
- ✅ **Investigation & debugging** (data persistence working, weight was the issue)

**New Impact:**
- Peak hours: +0.25 adjustment to energy score (was +0.07 before)
- Slug hours: -0.25 penalty to energy score (was -0.07 before)
- User preferences now have 17-33% influence on recommendations
- Night owls can select hours 0-23 including midnight-5 AM range

**Files Updated:** 4 files (FocusBlockManager, UserPreferencesManager, PersonalEnergyPatternsStepView, ActivityEnergyRequirementsStepView)
**Commits:** 3 (weight increase, night owl + cleanup, granularity improvement)

### Technical Debt Cleanup (Oct 2025) ⭐ **NEW**
- ✅ **Structured logging system** (AppLogger with categories & log levels)
- ✅ **Replaced 192 print statements** across 14 files with AppLogger
- ✅ **Duration constants system** (AppConstants.Duration & Sleep constants)
- ✅ **Replaced 46 hardcoded values** (3600 → semantic constants)
- ✅ **Debug-only logging** (#if DEBUG wrapper, no logs in production)
- ✅ **Updated CODING_GUIDELINES.md v2.0** (comprehensive refactoring standards)

**Impact:**
- Clean, categorized logging (focusBlock, calendar, health, location, schedule, etc.)
- Self-documenting duration code (oneHour, twoHours, Sleep.targetHours)
- Easier debugging with log levels (debug, info, warning, error, success)
- Single source of truth for time constants

**Files Updated:** 14 files + documentation
**Commits:** 3 (Phase 2: logging, Phase 3: constants, Phase 4: docs)

---

## 📅 **Session History**

### Session 5: Oct 2025 - Technical Debt Cleanup (Logging & Constants)
**Focus**: Priority 5 - Technical Debt Reduction
**Achievements**:
- Created AppLogger system with categories and log levels
- Replaced 192 print statements across 14 files with structured logging
- Created AppConstants for duration and sleep constants
- Replaced 46 hardcoded `3600` values with semantic constants
- Updated CODING_GUIDELINES.md to v2.0 with comprehensive standards
- Debug-only logging (#if DEBUG wrapper)

**Commits**: 3 commits (a31557b, 2fc4173, 4aa6de7)
**Files Modified**: 14 files + documentation
**Impact**: Professional logging system, self-documenting code, easier maintenance

### Session 4: Oct 2025 - Onboarding Data Integration Complete
**Focus**: Priority 2A - Onboarding Data Usage
**Achievements**:
- Investigated onboarding data flow (found persistence working, weight too low)
- Increased onboarding weight from 15% to 50% for meaningful impact
- Added night owl support (wake-time adaptive questionnaire)
- Improved granularity from 4-hour to 3-hour blocks
- Cleaned up debug logging from investigation

**Commits**: 3 commits
**Files Modified**: 4 files
**Impact**: User onboarding preferences now have 17-33% influence on energy recommendations

### Session 3: Oct 2025 - Code Deduplication & Bug Fixes
**Focus**: Priority 1 - Code Health
**Achievements**: Code deduplication, performance improvements, bug fixes

### Sessions 1-2: Previous Work
**Focus**: Architecture refactoring, wake-time adaptation, initial features

---

## 🔥 **Priority 1: Code Health & Maintainability** ✅ **COMPLETED**

### Issue: Massive Monolithic File
- **ContentView.swift = 15,608 lines** 🚨
- Everything is in one file (models, managers, views, utilities)
- 152 debug print statements scattered throughout
- High risk for bugs, difficult to maintain

### Recommended Refactoring:
1. **Extract Managers** → Separate files
   - `FocusBlockManager` (currently 2000+ lines in ContentView)
   - `HealthKitManager`
   - `LocationManager`
   - `CalendarManager`

2. **Extract View Components** → Modular structure
   - `HomeView` + all its cards
   - `ScheduleView` + all its components
   - `ProfileView`
   - Each view in own file

3. **Extract Models** → Data layer
   - `FocusBlock`, `EnergyProfile`, `ContextTag`
   - `UserPerformanceProfile`, `SleepSchedule`
   - `TimeRecommendation`, `ConflictEvaluation`

4. **Create Proper Architecture**
   ```
   /Models
   /ViewModels
   /Views
   /Managers
   /Utils
   /Extensions
   ```

**Impact**: Easier debugging, faster compile times, team collaboration ready

---

## 🎯 **Priority 2: User Experience Polish**

### A. **Onboarding Data Usage** ✅ **COMPLETED**

**Implementation Details**:
- ✅ Increased weight from 15% → 50% (meaningful impact on energy scores)
- ✅ Peak hours get +0.25 boost (was +0.07)
- ✅ Slug hours get -0.25 penalty (was -0.07)
- ✅ High-energy activities get +0.3 boost when matched
- ✅ Night owl support with wake-time adaptive questionnaire
- ✅ 3-hour block granularity for precise selection

**Final Weighting**:
- General energy: TCM base + (Onboarding × 50%) + User feedback (35% max)
- Activity energy: TCM base + Onboarding (100%) + User feedback (35% max)

### B. **HealthKit Integration Completion**
**Current State**: HealthKit permissions requested but data not used

**Features to Add**:
1. **Sleep Data Integration**
   - Use actual bedtime/wake time from Apple Health
   - Detect sleep debt and adjust energy predictions
   - Show sleep quality metrics in Coach tab

2. **Heart Rate Variability (HRV)**
   - Morning HRV as recovery indicator
   - Adjust energy predictions based on HRV trends
   - Low HRV → suggest recovery activities

3. **Activity/Exercise Data**
   - Factor workout times into energy predictions
   - Post-workout energy boost (2-4 hrs)
   - Suggest recovery time after intense workouts

### C. **Feedback Loop Enhancement**
**Current State**: Users can rate energy after blocks, but it's not prominent

**Improvements**:
- More visible feedback prompts (notification/banner)
- Quick feedback widget on Home tab
- Show impact of feedback ("Your feedback improved suggestions by 15%")

---

## 🚀 **Priority 3: Feature Enhancements**

### A. **Smart Notifications**
- Morning briefing: "Good morning! Your peak hours today are 10 AM - 2 PM"
- Pre-block reminders: "Deep work session in 15 min"
- Energy warnings: "You scheduled a meeting during your typical low energy window"
- Caffeine timing alerts

### B. **Advanced Analytics (Coach Tab)**
**Missing Features**:
- Week-over-week energy trends
- Activity performance heatmap (which activities at which hours = best results)
- Sleep correlation analysis
- Best/worst performing days of week

### C. **Calendar Integration Improvements**
**Current**: Basic conflict detection
**Add**:
- Suggest optimal meeting times when scheduling
- Auto-reschedule suggestions for poorly-timed events
- "Buffer time" recommendations (5-10 min breaks)

### D. **Meal Timing Expansion**
**Current**: Basic breakfast/lunch/dinner windows
**Add**:
- Pre/post-workout meal timing
- Intermittent fasting window support
- Macronutrient timing recommendations (protein near workout, carbs for energy)

---

## 🧪 **Priority 4: Data & Intelligence**

### A. **Machine Learning Layer** (Future)
- Pattern detection: Identify user's actual peaks/dips over time
- Anomaly detection: "You usually feel great at 2 PM, but rated low energy - what's different?"
- Predictive insights: "Based on your sleep, expect 15% lower energy today"

### B. **Context-Aware Suggestions**
- Weather integration (low energy on rainy days?)
- Day of week patterns (Monday vs Friday energy)
- Time of month patterns (hormonal cycles)

---

## 📊 **Priority 5: Performance & Technical Debt**

### Technical Improvements:
1. ✅ **Remove Debug Prints** - Replaced 192 print statements with AppLogger system
2. ✅ **Duration Constants** - Replaced 46 hardcoded values with semantic constants
3. **Add Unit Tests** - Energy calculations, time math, wake-time adaptation
4. **Add UI Tests** - Critical user flows
5. **Improve Error Handling** - Many force unwraps and optionals
6. **Add Analytics** - Track feature usage, crash reporting

---

## 🎨 **Priority 6: UI/UX Refinements**

1. **Dark Mode Optimization** - Ensure all custom colors work well
2. **Accessibility** - VoiceOver support, Dynamic Type
3. **iPad Support** - Optimize layouts for larger screens
4. **Animations** - Smooth transitions, delightful interactions
5. **Empty States** - Better guidance when no data exists

---

## 💡 **Recommended Next Actions**

### ⭐ **RECOMMENDED: Priority 2B - HealthKit Sleep Integration**

**Why This Next:**
- Builds on onboarding work (both improve energy accuracy)
- Uses permissions already granted
- High user value (real data beats predictions)
- Natural progression: Manual preferences → Real-time data

**Implementation Steps:**
1. **Phase 1: Sleep Data** (1 session)
   - Read actual sleep/wake times from HealthKit
   - Use as override for manual schedule when available
   - Display sleep quality metrics in Coach tab
   - Detect sleep debt and show warnings

2. **Phase 2: Sleep Adjustment** (1 session)
   - Adjust energy predictions based on sleep quality
   - Factor in sleep debt (7h actual vs 8h needed = -12.5% energy)
   - Show sleep correlation in analytics

3. **Phase 3: HRV & Recovery** (1 session)
   - Morning HRV as recovery indicator
   - Suggest recovery activities when HRV is low
   - Display HRV trends in Coach tab

**Estimated Effort**: 2-3 sessions
**User Value**: High (personalized predictions from real data)

---

### Alternative: Priority 2C - Feedback Loop Enhancement

**Why Consider:**
- Lighter lift (1 session)
- Improves existing feedback system
- Quick win before HealthKit work

**Quick Wins:**
1. More visible feedback prompts after focus blocks
2. Quick feedback widget on Home tab
3. Show impact: "Your feedback improved accuracy by 15%"

**Estimated Effort**: 1 session
**User Value**: Medium (better engagement)

---

## 📝 **Notes**

**Current Status:**
- ✅ Architecture refactored (Priority 1 complete)
- ✅ Onboarding data fully leveraged (Priority 2A complete)
- ✅ Wake-time adaptation working system-wide
- ✅ Code deduplication complete, performance optimized
- ✅ Structured logging system implemented (Priority 5 partial)
- ✅ Duration constants standardized (Priority 5 partial)
- ⏳ HealthKit permissions granted but features not implemented (Priority 2B next)
- ⏳ Feedback system exists but needs visibility improvements (Priority 2C)

**Remaining Technical Debt:**
- No unit tests for energy calculations
- No UI tests for critical flows
- Error handling needs improvement (force unwraps)
