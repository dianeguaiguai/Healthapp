# 🎯 Accurate Refactoring Plan - ContentView.swift (15,015 lines)

## 📊 **Current State Analysis**

### ✅ **Already Extracted (6,645 lines total):**

**Managers (670 lines):**
- ✅ `EnergyManager.swift` (269 lines) - Energy calculations, wake-relative timing
- ✅ `ScheduleManager.swift` (401 lines) - Focus block suggestions, conflict detection

**Models (288 lines):**
- ✅ `EnergyModels.swift` (155 lines) - User performance profiles, energy patterns
- ✅ `ScheduleModels.swift` (133 lines) - Schedule items, conflicts, activity types

**Shared Components (6,645 lines):**
- ✅ `EnergyInsightsView.swift` (2,549 lines) - Coach tab functionality
- ✅ `SmartFocusBlockCreator.swift` (1,383 lines) - Focus block creation logic
- ✅ `TCMClockComponents.swift` (1,272 lines) - TCM clock UI components
- ✅ `UserPreferencesManager.swift` (278 lines) - User preferences management
- ✅ `ActivityEnergyRequirementsStepView.swift` (248 lines) - Onboarding step
- ✅ `PersonalEnergyPatternsStepView.swift` (243 lines) - Onboarding step
- ✅ `FocusBlockSuggestionCard.swift` (216 lines) - Suggestion card UI
- ✅ `VideoPlayerDemoView.swift` (186 lines) - Video demo component
- ✅ `ClockComponents.swift` (149 lines) - Clock UI components
- ✅ `TCMEnergyClock.swift` (121 lines) - TCM energy clock

**Total Already Extracted:** 7,603 lines (50.7% of original codebase)

---

## 🚨 **Still in ContentView.swift (15,015 lines):**

### **Major Manager Classes (6 remaining):**
1. **FocusBlockManager** (line ~12810) - ~2,000 lines - Core focus block management
2. **HealthKitManager** (line ~12444) - ~170 lines - Health data integration
3. **CalendarManager** (line ~12614) - ~196 lines - Calendar integration
4. **LocationManager** (line ~12325) - ~119 lines - Location services
5. **OnboardingManager** (line ~175) - ~102 lines - Onboarding flow
6. **HapticManager** (line ~277) - ~15 lines - Haptic feedback

### **Major View Components:**
- **TCMEnergyCalculator** (line ~25) - ~127 lines - TCM energy calculations
- **OnboardingFlowView** (line ~1585) - ~115 lines - Main onboarding flow
- **WelcomeStepView** (line ~1700) - ~121 lines - Welcome step
- **NameStepView** (line ~1821) - ~101 lines - Name input step
- **SleepScheduleStepView** (line ~1922) - ~304 lines - Sleep schedule step
- **GoalsStepView** (line ~2226) - ~200+ lines - Goals selection step
- **PermissionsStepView** (line ~395) - ~188 lines - Permissions step
- **PrivacyStepView** (line ~813) - ~112 lines - Privacy step
- **ProfileSetupStepView** (line ~954) - ~150 lines - Profile setup step
- **PerformanceBaselineStepView** (line ~1139) - ~143 lines - Performance baseline step

### **UI Components:**
- **CardView** (line ~292) - ~29 lines - Generic card component
- **ProgressBar** (line ~321) - ~31 lines - Progress indicator
- **FeatureCard** (line ~352) - ~43 lines - Feature display card
- **PermissionCard** (line ~583) - ~45 lines - Permission request card
- **CalendarPermissionCard** (line ~628) - ~145 lines - Calendar permission card
- **SyncOptionRow** (line ~773) - ~40 lines - Sync option row
- **PrivacyPoint** (line ~925) - ~29 lines - Privacy information point
- **GoalCard** (line ~1104) - ~35 lines - Goal display card

### **Question Components:**
- **BasicInfoQuestionView** (line ~1298) - ~21 lines
- **SleepScheduleQuestionView** (line ~1319) - ~45 lines
- **EnergyPatternsQuestionView** (line ~1364) - ~71 lines
- **LifestyleFactorsQuestionView** (line ~1435) - ~46 lines
- **PerformanceGoalsQuestionView** (line ~1481) - ~75 lines
- **WorkScheduleQuestionView** (line ~1556) - ~29 lines

### **Data Models:**
- **QuestionData** (line ~1282) - ~6 lines
- **QuestionType** (line ~1288) - ~10 lines
- **OnboardingStep** (line ~152) - ~23 lines

---

## 🎯 **Revised Refactoring Strategy**

### **Phase 1: Extract Remaining Managers (Week 1-2)**

**Priority Order (by size and complexity):**
1. **HapticManager** (~15 lines) - Simplest, no dependencies
2. **OnboardingManager** (~102 lines) - Medium complexity
3. **LocationManager** (~119 lines) - CoreLocation integration
4. **HealthKitManager** (~170 lines) - HealthKit integration
5. **CalendarManager** (~196 lines) - EventKit integration
6. **FocusBlockManager** (~2,000 lines) - Most complex, extract last

**Expected Reduction:** ~2,602 lines

### **Phase 2: Extract Utility Classes (Week 3)**

**Target:** TCMEnergyCalculator (~127 lines)
- TCM energy calculations
- Energy level conversions
- TCM phase calculations

**Expected Reduction:** ~127 lines

### **Phase 3: Extract Onboarding Views (Week 4-5)**

**Target:** All onboarding-related views (~1,200+ lines)
- OnboardingFlowView
- WelcomeStepView, NameStepView, SleepScheduleStepView
- GoalsStepView, PermissionsStepView, PrivacyStepView
- ProfileSetupStepView, PerformanceBaselineStepView
- All question view components

**Expected Reduction:** ~1,200 lines

### **Phase 4: Extract UI Components (Week 6)**

**Target:** Reusable UI components (~400+ lines)
- CardView, ProgressBar, FeatureCard
- PermissionCard, CalendarPermissionCard
- SyncOptionRow, PrivacyPoint, GoalCard

**Expected Reduction:** ~400 lines

### **Phase 5: Extract Data Models (Week 7)**

**Target:** Remaining data models (~50 lines)
- QuestionData, QuestionType, OnboardingStep
- Any other embedded models

**Expected Reduction:** ~50 lines

### **Phase 6: Final Cleanup (Week 8)**

**Target:** Debug prints and final integration
- Replace 144 print statements with proper logging
- Update imports and dependencies
- Final testing and optimization

**Expected Reduction:** ~100-200 lines

---

## 📊 **Updated Success Metrics**

### **Current State:**
- **ContentView.swift:** 15,015 lines
- **Already Extracted:** 7,603 lines (50.7%)
- **Remaining to Extract:** ~4,479 lines

### **Expected Reductions by Phase:**
- **Phase 1:** 2,602 lines (Managers)
- **Phase 2:** 127 lines (Utilities)
- **Phase 3:** 1,200 lines (Onboarding Views)
- **Phase 4:** 400 lines (UI Components)
- **Phase 5:** 50 lines (Data Models)
- **Phase 6:** 150 lines (Cleanup)

**Total Expected Reduction:** 4,529 lines
**Final ContentView.swift Size:** ~10,486 lines (30% reduction from current)

### **Overall Project Reduction:**
- **Original:** 15,015 lines in ContentView.swift
- **Final:** ~10,486 lines in ContentView.swift
- **Total Reduction:** 4,529 lines (30% reduction)
- **Total Extracted:** 12,132 lines across all files (80.8% of original)

---

## ⚠️ **Key Insights from Analysis**

### **What's Already Been Done:**
- ✅ **Major view components extracted** (Coach tab, TCM components, onboarding steps)
- ✅ **Core managers extracted** (EnergyManager, ScheduleManager)
- ✅ **Data models extracted** (EnergyModels, ScheduleModels)
- ✅ **50.7% of codebase already refactored**

### **What Remains:**
- 🚨 **FocusBlockManager** - Still the largest component (~2,000 lines)
- 🚨 **6 Manager classes** - Still embedded in ContentView.swift
- 🚨 **Onboarding views** - Large collection of onboarding components
- 🚨 **UI components** - Various reusable UI elements

### **Revised Strategy:**
- **Start with smallest managers** (HapticManager, OnboardingManager)
- **Extract FocusBlockManager last** (most complex, highest risk)
- **Focus on remaining 30%** rather than 50-60% reduction
- **Build on existing extracted components**

---

## 🎯 **Next Steps**

### **Immediate Action:**
1. **Start with HapticManager** (~15 lines) - Smallest, safest
2. **Test thoroughly** - Ensure haptic feedback works
3. **Move to OnboardingManager** (~102 lines) - Next smallest
4. **Continue incrementally** - Build confidence with smaller extractions

### **Success Criteria:**
- **App compiles** after each extraction
- **Functionality preserved** - No broken features
- **30% reduction achieved** - From 15,015 to ~10,486 lines
- **Maintainable architecture** - Clear separation of concerns

---

**Status:** Ready to begin with HapticManager extraction
**Risk Level:** Low (incremental approach, building on existing work)
**Timeline:** 8 weeks for remaining refactoring
**Next Action:** Extract HapticManager (~15 lines)
