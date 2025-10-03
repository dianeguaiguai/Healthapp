# 🔍 Duplication Analysis - What's Already Extracted vs. What Remains

## 📊 **Key Findings: Significant Overlap Discovered**

### 🚨 **Major Duplications Found:**

---

## 1. **OnboardingManager vs. UserPreferencesManager**

### **OnboardingManager (in ContentView.swift - ~102 lines):**
```swift
class OnboardingManager: ObservableObject {
    @Published var isFirstTime: Bool
    @Published var currentStep: Int = 0
    @Published var hasCompletedOnboarding: Bool = false
    @Published var performanceProfile: UserPerformanceProfile = UserPerformanceProfile()
    
    // Magic Moment essential data
    @Published var userName: String = ""
    @Published var wakeTime: Date = Date()
    @Published var selectedGoals: Set<ProductivityGoal> = []
    @Published var hasGeneratedMagicMoment: Bool = false
    @Published var magicMomentResult: EnergyPrediction?
    @Published var hasCreatedFirstFocusBlock: Bool = false
}
```

### **UserPreferencesManager (already extracted - 278 lines):**
```swift
class UserPreferencesManager: ObservableObject {
    @Published var userName: String
    @Published var wakeTime: Date
    @Published var sleepTime: Date
    @Published var selectedGoals: Set<ProductivityGoal>
    @Published var workStartTime: Date
    @Published var workEndTime: Date
    @Published var hasFlexibleWorkHours: Bool
    @Published var personalEnergyPeaks: [Int]
    @Published var personalEnergySlugs: [Int]
    @Published var highEnergyActivities: [String]
}
```

### **🔍 Analysis:**
- **DUPLICATED:** `userName`, `wakeTime`, `selectedGoals`
- **OnboardingManager** has onboarding flow state (`currentStep`, `isFirstTime`)
- **UserPreferencesManager** has more comprehensive user data
- **Recommendation:** Merge onboarding flow state into UserPreferencesManager, remove OnboardingManager

---

## 2. **PersonalEnergyPatternsStepView vs. OnboardingManager**

### **PersonalEnergyPatternsStepView (already extracted - 243 lines):**
```swift
struct PersonalEnergyPatternsStepView: View {
    @ObservedObject var onboardingManager: OnboardingManager
    // ... handles energy pattern selection
    // Saves to: UserPreferencesManager.shared.personalEnergyPeaks
    // Saves to: UserPreferencesManager.shared.personalEnergySlugs
}
```

### **OnboardingManager (in ContentView.swift):**
- Contains `performanceProfile: UserPerformanceProfile`
- Has onboarding flow management

### **🔍 Analysis:**
- **PersonalEnergyPatternsStepView** already exists and works with OnboardingManager
- **OnboardingManager** is still needed for flow state, but data storage is duplicated
- **Recommendation:** Keep OnboardingManager for flow state, remove data duplication

---

## 3. **FocusBlockSuggestionCard vs. ScheduleManager**

### **FocusBlockSuggestionCard (already extracted - 216 lines):**
```swift
struct FocusBlockSuggestionCard: View {
    let block: SuggestedFocusBlock
    @ObservedObject var focusBlockManager: FocusBlockManager
    // ... handles suggestion display and interaction
}
```

### **ScheduleManager (already extracted - 401 lines):**
```swift
class ScheduleManager {
    static func getSuggestedFocusBlocks(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarEvents: [EKEvent]
    ) -> [SuggestedFocusBlock]
}
```

### **🔍 Analysis:**
- **ScheduleManager** generates suggestions
- **FocusBlockSuggestionCard** displays suggestions
- **No duplication** - they work together
- **Recommendation:** Both are correctly extracted, no changes needed

---

## 4. **CalendarManager vs. FocusBlockManager**

### **CalendarManager (in ContentView.swift - ~196 lines):**
```swift
class CalendarManager: ObservableObject {
    private let eventStore = EKEventStore()
    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined
    @Published var todayEvents: [EKEvent] = []
    // ... handles EventKit integration
}
```

### **FocusBlockManager (in ContentView.swift - ~2,000 lines):**
```swift
class FocusBlockManager: ObservableObject {
    var calendarManager: CalendarManager?
    // ... uses CalendarManager for conflict detection
}
```

### **🔍 Analysis:**
- **CalendarManager** handles EventKit integration
- **FocusBlockManager** uses CalendarManager for conflict detection
- **No duplication** - proper separation of concerns
- **Recommendation:** Extract both, they work together correctly

---

## 5. **HealthKitManager vs. EnergyManager**

### **HealthKitManager (in ContentView.swift - ~170 lines):**
```swift
class HealthKitManager: ObservableObject {
    @Published var lastNightSleep: TimeInterval = 0
    @Published var sleepQuality: String = "Unknown"
    @Published var bedtime: Date?
    @Published var wakeTime: Date?
    @Published var heartRateVariability: Double = 0
    @Published var restingHeartRate: Double = 0
    @Published var sleepDebt: TimeInterval = 0
    // ... handles HealthKit integration
}
```

### **EnergyManager (already extracted - 269 lines):**
```swift
class EnergyManager {
    static func getOptimalTimeForActivity(_ activityType: ActivityType) -> [Int]
    static func isActivityOptimalForTime(_ activityType: ActivityType, hour: Int) -> Bool
    // ... handles energy calculations and optimization
}
```

### **🔍 Analysis:**
- **HealthKitManager** handles health data collection
- **EnergyManager** handles energy calculations and optimization
- **No duplication** - different responsibilities
- **Recommendation:** Extract HealthKitManager, they work together correctly

---

## 📋 **Revised Extraction Plan**

### **❌ DON'T Extract (Duplicated/Redundant):**

1. **OnboardingManager** - Merge flow state into UserPreferencesManager
   - **Reason:** Data storage is duplicated with UserPreferencesManager
   - **Action:** Add onboarding flow state to UserPreferencesManager, remove OnboardingManager

### **✅ DO Extract (Unique/Needed):**

1. **HapticManager** (~15 lines) - Unique functionality
2. **LocationManager** (~119 lines) - CoreLocation integration
3. **HealthKitManager** (~170 lines) - HealthKit integration
4. **CalendarManager** (~196 lines) - EventKit integration
5. **FocusBlockManager** (~2,000 lines) - Core focus block management

### **🔧 Refactoring Actions:**

1. **Merge OnboardingManager into UserPreferencesManager:**
   - Add `currentStep`, `isFirstTime`, `hasCompletedOnboarding` to UserPreferencesManager
   - Update PersonalEnergyPatternsStepView to use UserPreferencesManager
   - Remove OnboardingManager from ContentView.swift

2. **Extract remaining managers:**
   - HapticManager → `/Managers/HapticManager.swift`
   - LocationManager → `/Managers/LocationManager.swift`
   - HealthKitManager → `/Managers/HealthKitManager.swift`
   - CalendarManager → `/Managers/CalendarManager.swift`
   - FocusBlockManager → `/Managers/FocusBlockManager.swift`

---

## 📊 **Updated Success Metrics**

### **Current State:**
- **ContentView.swift:** 15,015 lines
- **Already Extracted:** 7,603 lines (50.7%)
- **Duplicated/Redundant:** ~102 lines (OnboardingManager)
- **Actually Need to Extract:** ~2,500 lines (5 managers)

### **Expected Reductions:**
- **Phase 1:** Merge OnboardingManager into UserPreferencesManager (~102 lines)
- **Phase 2:** Extract HapticManager (~15 lines)
- **Phase 3:** Extract LocationManager (~119 lines)
- **Phase 4:** Extract HealthKitManager (~170 lines)
- **Phase 5:** Extract CalendarManager (~196 lines)
- **Phase 6:** Extract FocusBlockManager (~2,000 lines)

**Total Expected Reduction:** ~2,602 lines
**Final ContentView.swift Size:** ~12,413 lines (17% reduction from current)

### **Overall Project Reduction:**
- **Original:** 15,015 lines in ContentView.swift
- **Final:** ~12,413 lines in ContentView.swift
- **Total Reduction:** 2,602 lines (17% reduction)
- **Total Extracted:** 10,205 lines across all files (68% of original)

---

## 🎯 **Key Insights**

### **What We Discovered:**
- ✅ **50.7% already extracted** - More progress than initially thought
- 🚨 **OnboardingManager is duplicated** - Data storage overlaps with UserPreferencesManager
- ✅ **Most managers are unique** - No other major duplications found
- ✅ **Existing architecture is good** - Proper separation of concerns

### **Revised Strategy:**
- **Start with merging** OnboardingManager into UserPreferencesManager
- **Extract 5 remaining managers** (not 6)
- **Target 17% reduction** (not 30%)
- **Focus on eliminating duplication** first

### **Risk Level:**
- **Low** - Most complex components already extracted
- **OnboardingManager merge** - Medium risk (requires careful data migration)
- **Manager extractions** - Low risk (unique functionality)

---

**Status:** Ready to begin with OnboardingManager merge
**Risk Level:** Low-Medium (merge operation)
**Timeline:** 6 weeks for remaining refactoring
**Next Action:** Merge OnboardingManager into UserPreferencesManager
