# 🔄 Incremental Refactoring Plan - ContentView.swift

## 🎯 **Revised Strategy: Incremental & Low-Risk Approach**

**Problem with Previous Approach:**
- Too aggressive - tried to extract entire FocusBlockManager (2000+ lines) at once
- High risk of breaking functionality
- Complex interdependencies not properly handled
- Missing method implementations caused build failures

**New Strategy:**
- **Incremental extraction** - one small component at a time
- **Test after each step** - ensure functionality works
- **Start with smallest, least dependent components**
- **Build up gradually** to larger components

---

## 📋 **Phase 1: Foundation Setup (Week 1)**

### Step 1.1: Create Directory Structure ✅ (Already Done)
```
/Managers/     ✅ (exists)
/Models/       ✅ (exists) 
/Views/        ✅ (exists)
/ViewModels/   ✅ (exists)
/Utils/        ✅ (exists)
/Extensions/   ✅ (exists)
/Shared/       ✅ (exists)
```

### Step 1.2: Start with Smallest Components
**Target:** Extract the smallest, most independent components first

**Priority Order:**
1. **HapticManager** (~15 lines) - Simplest, no dependencies
2. **Utility functions** - Date formatting, color helpers
3. **Small view components** - CardView, ProgressBar
4. **Data models** - Simple structs and enums
5. **Medium components** - OnboardingManager, LocationManager
6. **Large components** - HealthKitManager, CalendarManager
7. **Massive components** - FocusBlockManager (last, most complex)

---

## 📋 **Phase 2: Start with HapticManager (Week 1)**

### Step 2.1: Extract HapticManager
**Why Start Here:**
- Smallest component (~15 lines)
- No dependencies on other managers
- Self-contained functionality
- Low risk of breaking anything

**Process:**
1. Copy HapticManager class to `/Managers/HapticManager.swift`
2. Add proper imports
3. Remove from ContentView.swift
4. Test build
5. Verify haptic feedback still works

**Expected Reduction:** ~15 lines from ContentView.swift

---

## 📋 **Phase 3: Extract Utility Functions (Week 2)**

### Step 3.1: Create Utils Directory Structure
```
/Utils/
├── DateUtils.swift
├── ColorUtils.swift
├── ValidationUtils.swift
└── Constants.swift
```

### Step 3.2: Extract Date Utilities
**Target:** Date formatting and calculation functions
- Date formatters
- Time calculation helpers
- Wake-time relative calculations

### Step 3.3: Extract Color Utilities
**Target:** Color generation and theme functions
- Custom color definitions
- Theme management
- UI styling helpers

### Step 3.4: Extract Constants
**Target:** App-wide constants and configuration
- Default values
- Configuration settings
- Magic numbers

**Expected Reduction:** ~200-300 lines from ContentView.swift

---

## 📋 **Phase 4: Extract Small View Components (Week 3)**

### Step 4.1: Extract Basic UI Components
**Target:** Small, reusable view components
- `CardView` (~30 lines)
- `ProgressBar` (~30 lines)
- `FeatureCard` (~40 lines)

### Step 4.2: Extract Permission Components
**Target:** Permission-related UI components
- `PermissionCard` (~50 lines)
- `CalendarPermissionCard` (~50 lines)

**Expected Reduction:** ~200 lines from ContentView.swift

---

## 📋 **Phase 5: Extract Data Models (Week 4)**

### Step 5.1: Extract Simple Models
**Target:** Basic data structures
- `QuestionData` struct
- `QuestionType` enum
- `OnboardingStep` enum

### Step 5.2: Extract Onboarding Models
**Target:** Onboarding-related data structures
- Onboarding question models
- User preference models

**Expected Reduction:** ~100-150 lines from ContentView.swift

---

## 📋 **Phase 6: Extract Medium Managers (Week 5-6)**

### Step 6.1: Extract OnboardingManager
**Target:** Onboarding flow management
- State management
- Step progression
- User preference collection

### Step 6.2: Extract LocationManager
**Target:** Location services
- CoreLocation integration
- Permission handling
- Location-based features

**Expected Reduction:** ~200-300 lines from ContentView.swift

---

## 📋 **Phase 7: Extract Large Managers (Week 7-8)**

### Step 7.1: Extract HealthKitManager
**Target:** Health data integration
- HealthKit permissions
- Sleep data retrieval
- Heart rate data access

### Step 7.2: Extract CalendarManager
**Target:** Calendar integration
- EventKit integration
- Calendar permissions
- Event CRUD operations

**Expected Reduction:** ~400-500 lines from ContentView.swift

---

## 📋 **Phase 8: Extract FocusBlockManager (Week 9-10)**

### Step 8.1: Extract in Sections
**Target:** Break FocusBlockManager into manageable pieces
- Data models first (FocusBlock, FocusBlockType, etc.)
- Basic CRUD operations
- Energy calculation methods
- Advanced features last

### Step 8.2: Implement Gradually
**Process:**
1. Extract data models
2. Extract basic methods
3. Test each addition
4. Add complex methods incrementally

**Expected Reduction:** ~2000 lines from ContentView.swift

---

## 📋 **Phase 9: Extract View Components (Week 11-12)**

### Step 9.1: Extract Main Views
**Target:** Major view components
- HomeView
- ScheduleView
- ProfileView
- OnboardingView

### Step 9.2: Extract Supporting Views
**Target:** Supporting UI components
- Energy feedback views
- Debug views
- Complex UI components

**Expected Reduction:** ~3000-4000 lines from ContentView.swift

---

## 📋 **Phase 10: Final Cleanup (Week 13)**

### Step 10.1: Debug Print Cleanup
**Target:** Replace 144 print statements with proper logging
- Create Logger utility
- Replace print statements systematically
- Add proper log levels

### Step 10.2: Final Integration
**Target:** Ensure everything works together
- Update imports
- Fix any remaining issues
- Comprehensive testing

**Expected Reduction:** ~100-200 lines from ContentView.swift

---

## 📊 **Success Metrics**

### Target Reductions by Phase:
- **Phase 2:** 15 lines (HapticManager)
- **Phase 3:** 200-300 lines (Utilities)
- **Phase 4:** 200 lines (Small Views)
- **Phase 5:** 100-150 lines (Data Models)
- **Phase 6:** 200-300 lines (Medium Managers)
- **Phase 7:** 400-500 lines (Large Managers)
- **Phase 8:** 2000 lines (FocusBlockManager)
- **Phase 9:** 3000-4000 lines (View Components)
- **Phase 10:** 100-200 lines (Cleanup)

**Total Expected Reduction:** 6,215-7,665 lines
**Final ContentView.swift Size:** 7,350-8,800 lines (50-60% reduction)

---

## ⚠️ **Risk Mitigation**

### Low-Risk Approach:
1. **Start small** - Extract smallest components first
2. **Test frequently** - After each extraction
3. **One component at a time** - No parallel extractions
4. **Incremental builds** - Ensure app compiles at each step
5. **Feature branch** - Easy rollback if issues arise

### Safety Measures:
1. **Automated testing** - Run tests after each extraction
2. **Manual testing** - Verify key functionality works
3. **Code review** - Review each extraction
4. **Rollback plan** - Quick revert if problems occur

---

## 🎯 **Next Steps**

### Immediate Action:
1. **Start with HapticManager** - Smallest, safest component
2. **Test thoroughly** - Ensure haptic feedback works
3. **Document process** - Record what works and what doesn't
4. **Plan next extraction** - Based on lessons learned

### Success Criteria:
- **App compiles** after each extraction
- **Functionality preserved** - No broken features
- **Gradual reduction** - Steady progress toward goal
- **Maintainable code** - Each extracted component is clean and focused

---

**Status:** Ready to begin with HapticManager extraction
**Risk Level:** Low (incremental approach)
**Timeline:** 13 weeks for complete refactoring
**Next Action:** Extract HapticManager (~15 lines)
