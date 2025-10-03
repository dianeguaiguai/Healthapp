# 🎯 Phase 1: Merge OnboardingManager into UserPreferencesManager

## 📋 **Objective**
Eliminate duplication between OnboardingManager and UserPreferencesManager by merging onboarding flow state into UserPreferencesManager.

## 🔍 **Current State Analysis**

### **OnboardingManager (in ContentView.swift - ~102 lines):**
```swift
class OnboardingManager: ObservableObject {
    @Published var isFirstTime: Bool
    @Published var currentStep: Int = 0
    @Published var hasCompletedOnboarding: Bool = false
    @Published var performanceProfile: UserPerformanceProfile = UserPerformanceProfile()
    
    // DUPLICATED DATA (already in UserPreferencesManager):
    @Published var userName: String = ""
    @Published var wakeTime: Date = Date()
    @Published var selectedGoals: Set<ProductivityGoal> = []
    
    // Magic Moment specific:
    @Published var hasGeneratedMagicMoment: Bool = false
    @Published var magicMomentResult: EnergyPrediction?
    @Published var hasCreatedFirstFocusBlock: Bool = false
}
```

### **UserPreferencesManager (already extracted - 278 lines):**
```swift
class UserPreferencesManager: ObservableObject {
    // ALREADY HAS:
    @Published var userName: String
    @Published var wakeTime: Date
    @Published var selectedGoals: Set<ProductivityGoal>
    // ... plus many more properties
}
```

### **OnboardingStep Enum (in ContentView.swift):**
```swift
enum OnboardingStep: Int, CaseIterable {
    case videoDemo = 0      // VideoPlayerDemoView
    case welcome = 1        // WelcomeStepView
    case name = 2           // NameStepView
    case sleepSchedule = 3  // SleepScheduleStepView
    case goals = 4          // GoalsStepView
    case energyPatterns = 5 // PersonalEnergyPatternsStepView (already extracted)
    case activityRequirements = 6 // ActivityEnergyRequirementsStepView (already extracted)
}
```

## 🎯 **Merge Strategy**

### **Step 1: Add Onboarding Flow State to UserPreferencesManager**
Add these properties to UserPreferencesManager:
```swift
// Onboarding flow state
@Published var isFirstTime: Bool
@Published var currentStep: Int = 0
@Published var hasCompletedOnboarding: Bool = false
@Published var performanceProfile: UserPerformanceProfile = UserPerformanceProfile()

// Magic Moment specific
@Published var hasGeneratedMagicMoment: Bool = false
@Published var magicMomentResult: EnergyPrediction?
@Published var hasCreatedFirstFocusBlock: Bool = false
```

### **Step 2: Add Onboarding Methods to UserPreferencesManager**
Add these methods to UserPreferencesManager:
```swift
// Onboarding flow management
func nextStep()
func previousStep()
func completeOnboarding()
func savePerformanceProfile()
func loadPerformanceProfile()

// Computed properties
var currentStepEnum: OnboardingStep
var progress: Double
```

### **Step 3: Update All References**
Update all files that reference OnboardingManager:
- ContentView.swift (main onboarding flow)
- PersonalEnergyPatternsStepView.swift
- ActivityEnergyRequirementsStepView.swift
- Any other onboarding step views

### **Step 4: Remove OnboardingManager**
Remove the entire OnboardingManager class from ContentView.swift

## 📋 **Implementation Steps**

### **Step 1: Update UserPreferencesManager**
1. Add onboarding flow properties
2. Add onboarding flow methods
3. Add computed properties for step management
4. Update initialization to handle onboarding state

### **Step 2: Update ContentView.swift**
1. Replace `@StateObject var onboardingManager = OnboardingManager()` with `@ObservedObject var userPreferences = UserPreferencesManager.shared`
2. Update all `onboardingManager.` references to `userPreferences.`
3. Update onboarding flow logic

### **Step 3: Update Extracted Onboarding Views**
1. Update PersonalEnergyPatternsStepView.swift
2. Update ActivityEnergyRequirementsStepView.swift
3. Update any other onboarding step views

### **Step 4: Remove OnboardingManager**
1. Remove OnboardingManager class from ContentView.swift
2. Remove OnboardingStep enum (move to UserPreferencesManager or separate file)
3. Test build and functionality

## ⚠️ **Risk Mitigation**

### **Low Risk Approach:**
1. **Add first, then remove** - Add new properties to UserPreferencesManager before removing from OnboardingManager
2. **Test after each step** - Ensure app compiles and onboarding works
3. **Keep backup** - Don't remove OnboardingManager until everything works
4. **Incremental updates** - Update one file at a time

### **Testing Checklist:**
- [ ] App compiles after adding properties to UserPreferencesManager
- [ ] Onboarding flow still works
- [ ] VideoPlayerDemoView displays correctly
- [ ] All onboarding steps work
- [ ] Data persistence works
- [ ] Magic Moment functionality works

## 📊 **Expected Results**

### **Reduction:**
- **Remove:** ~102 lines (OnboardingManager class)
- **Add:** ~50 lines (onboarding state to UserPreferencesManager)
- **Net Reduction:** ~52 lines from ContentView.swift

### **Benefits:**
- ✅ Eliminates data duplication
- ✅ Centralizes user state management
- ✅ Simplifies onboarding flow
- ✅ Reduces memory usage
- ✅ Improves maintainability

## 🎯 **Success Criteria**
- [ ] OnboardingManager removed from ContentView.swift
- [ ] All onboarding functionality works through UserPreferencesManager
- [ ] No data duplication between managers
- [ ] App compiles and runs successfully
- [ ] Onboarding flow works end-to-end

---

**Status:** Ready to begin implementation
**Risk Level:** Low-Medium (merge operation)
**Timeline:** 1-2 days
**Next Action:** Add onboarding flow state to UserPreferencesManager
