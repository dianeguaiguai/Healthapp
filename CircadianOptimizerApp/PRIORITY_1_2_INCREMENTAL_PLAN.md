# Priority 1 & 2 Incremental Refactoring Plan
## Ultra-Safe, Step-by-Step Migration Strategy

**Date**: 2025-10-14
**Scope**: FocusBlockManager Decomposition (P1) + Energy Manager Consolidation (P2)
**Risk Level**: CRITICAL - Must not break existing functionality
**Total Estimated Time**: 18-24 hours over 10-12 sessions

---

## 🎯 Core Strategy: Facade Pattern with Internal Delegation

**Key Principle**: **NEVER break existing public interface**

Instead of:
- ❌ Deleting FocusBlockManager
- ❌ Forcing all consumers to use new managers
- ❌ Big-bang migration

We do:
- ✅ Keep FocusBlockManager as-is externally
- ✅ Create new managers alongside it
- ✅ Move INTERNAL logic to new managers
- ✅ FocusBlockManager delegates to new managers
- ✅ All existing consumers continue working unchanged
- ✅ Only optimize internally

**Result**: Zero impact on existing views/consumers until the very end.

---

## 📊 Current State Analysis

### FocusBlockManager.swift (2,234 lines, 278 properties/methods)

**Responsibilities** (from MARK sections):
1. **Data Models** (line 141) - FocusBlock, EnergyProfile, etc.
2. **Persistence** (line 484) - Load/save focus blocks and energy profiles
3. **CRUD Operations** (line 544) - Add, update, delete focus blocks
4. **Conflict Detection** (line 813) - Check for conflicts
5. **Smart Suggestions** (line 1043) - Generate suggestions
6. **Energy Profile Management** (line 1081) - Store/retrieve energy profiles
7. **Adaptive Learning** (line 1187) - Learning stage management
8. **Activity-Specific Energy** (line 1284) - Activity-based energy tracking
9. **Onboarding Integration** (line 1578) - Smart mode baseline
10. **Analytics & Insights** (line 1657) - Weekly patterns, insights
11. **Intelligent Suggestions** (line 1826) - More suggestion logic
12. **Debug/Reset** (line 1912) - Development tools
13. **UI Components** (line 1935+) - Debug views moved from ContentView

**Dependencies**:
- CalendarManager (conflict detection)
- HealthKitManager (sleep data)
- FeedbackManager (feedback triggers)
- EnergyScoringEngine (minute-level scoring) - ALREADY EXISTS!

**Used by**: 20+ files (views, services, utilities)

### Current Energy-Related Files

1. **EnergyManager.swift** (266 lines)
   - Optimal time calculations
   - Energy mismatch warnings
   - Color mapping (UI presentation)
   - Energy level conversion

2. **EnergyProfileManager.swift** (225 lines) - ALREADY SEPARATE!
   - Energy profile storage
   - Activity-specific profiles
   - Persistence
   - Profile updates

3. **EnergyScoringService.swift** (288 lines) - ALREADY CREATED!
   - Energy score calculation
   - Raw energy level calculation
   - Match quality assessment

---

## 🚦 Risk Assessment

### High-Risk Areas (MUST be careful)
- **CRUD Operations**: Core functionality, used everywhere
- **@Published Properties**: Many views observe these
- **Conflict Detection**: Critical for data integrity
- **Persistence**: Data loss would be catastrophic

### Medium-Risk Areas
- **Energy Profile Management**: Already somewhat isolated
- **Analytics**: Not critical to core functionality
- **Smart Suggestions**: Can fallback if broken

### Low-Risk Areas
- **Debug Views**: Only used in development
- **UI Components**: Can be separated easily

---

## 📋 10-Session Incremental Plan

### Phase 1: Preparation & Low-Risk Wins (2 sessions, 3-4 hours)

#### Session 1.1: Extract Debug/UI Components (1.5 hours)
**Risk**: 🟢 LOW - Only affects debug views

**What to do**:
1. Create `/Views/Debug/FocusBlockDebugViews.swift`
2. Move these sections from FocusBlockManager (lines 1935-2234):
   - ActivityTypeButton
   - ActivityType Extension
   - LocationSunInfoSection
   - EnergyDebugView
   - HourEnergyDebugCard
   - ActivityEnergyDebugCard
3. Update imports in any files using these views
4. **DO NOT touch FocusBlockManager logic yet**

**Testing**:
- [ ] Debug views still render correctly
- [ ] No compilation errors
- [ ] App launches successfully

**Rollback**: Delete new file, restore FocusBlockManager

**Git Commit**: "refactor: Extract debug/UI components from FocusBlockManager (300 lines)"

---

#### Session 1.2: Create EnergyAnalyticsManager Stub (1.5 hours)
**Risk**: 🟢 LOW - New file, no consumers yet

**What to do**:
1. Create `/Managers/EnergyAnalyticsManager.swift`
2. Define the interface (empty implementations):
   ```swift
   class EnergyAnalyticsManager: ObservableObject {
       @Published var weeklyEnergyPatterns: [String: Double] = [:]
       @Published var energyInsights: [EnergyInsight] = []

       func generateEnergyInsights(from blocks: [FocusBlock]) { }
       func calculateWeeklyPatterns(from blocks: [FocusBlock]) { }
       func getEnergyTrend(for hour: Int, days: Int) -> Double { return 0 }
   }
   ```
3. Add property to FocusBlockManager:
   ```swift
   private lazy var analyticsManager = EnergyAnalyticsManager()
   ```
4. **DO NOT move logic yet** - just create the structure

**Testing**:
- [ ] App compiles
- [ ] App launches
- [ ] No functionality broken

**Rollback**: Delete new file, remove property from FocusBlockManager

**Git Commit**: "refactor: Add EnergyAnalyticsManager stub for future migration"

---

### Phase 2: Analytics Migration (2 sessions, 4-5 hours)

#### Session 2.1: Move Analytics Logic (2-2.5 hours)
**Risk**: 🟡 MEDIUM - Used by Coach/Insights views

**What to do**:
1. Copy (not move) analytics methods from FocusBlockManager to EnergyAnalyticsManager:
   - `generateEnergyInsights()` (line 1657)
   - `calculateWeeklyPatterns()`
   - Related helper methods
2. Update EnergyAnalyticsManager implementations to work with passed data
3. FocusBlockManager delegates to EnergyAnalyticsManager:
   ```swift
   func generateEnergyInsights() {
       analyticsManager.generateEnergyInsights(from: focusBlocks)
       self.energyInsights = analyticsManager.energyInsights
       self.weeklyEnergyPatterns = analyticsManager.weeklyEnergyPatterns
   }
   ```
4. **Keep old methods** - just delegate internally

**Testing**:
- [ ] Energy insights still generate correctly
- [ ] Weekly patterns display properly
- [ ] Coach view shows correct data
- [ ] No performance degradation

**Rollback**: Remove delegation, restore direct implementation

**Git Commit**: "refactor: Delegate analytics logic to EnergyAnalyticsManager"

---

#### Session 2.2: Remove Duplicated Analytics Code (1.5-2 hours)
**Risk**: 🟢 LOW - Already delegating, just cleanup

**What to do**:
1. Remove old analytics implementation from FocusBlockManager (keep delegation)
2. Keep @Published properties in FocusBlockManager (updated by delegation)
3. Verify all analytics features work

**Testing**:
- [ ] Run full app test suite
- [ ] Energy insights work
- [ ] Weekly patterns work
- [ ] Coach view functional

**Rollback**: Restore old implementation if delegation fails

**Git Commit**: "refactor: Complete analytics migration to EnergyAnalyticsManager"

---

### Phase 3: Energy Profile Management (2 sessions, 4-5 hours)

#### Session 3.1: Integrate Existing EnergyProfileManager (2-2.5 hours)
**Risk**: 🟡 MEDIUM - Used by energy scoring, suggestions

**What to do**:
1. Add EnergyProfileManager as dependency in FocusBlockManager:
   ```swift
   private lazy var energyProfileManager = EnergyProfileManager()
   ```
2. Delegate energy profile operations to EnergyProfileManager:
   ```swift
   // Delegation wrapper
   func updateEnergyProfile(for hour: Int, with dataPoint: FeedbackDataPoint) {
       energyProfileManager.updateEnergyProfile(for: hour, with: dataPoint)
       // Sync published properties
       self.energyProfiles = energyProfileManager.energyProfiles
       self.activityEnergyProfiles = energyProfileManager.activityEnergyProfiles
   }
   ```
3. **Keep all existing methods** - just delegate internally
4. Sync @Published properties from EnergyProfileManager to FocusBlockManager

**Testing**:
- [ ] Energy profile updates work
- [ ] Activity-specific profiles work
- [ ] Smart suggestions use correct energy data
- [ ] Feedback updates profiles correctly

**Rollback**: Remove delegation, restore direct implementation

**Git Commit**: "refactor: Delegate energy profile operations to EnergyProfileManager"

---

#### Session 3.2: Migrate Activity-Specific Energy Logic (1.5-2 hours)
**Risk**: 🟡 MEDIUM - Used by suggestions, optimal scheduling

**What to do**:
1. Move activity-specific energy methods to EnergyProfileManager:
   - `getUserActivityEnergyScore(for:at:)` (line 1284+)
   - `updateActivityEnergyProfile()`
   - Related helpers
2. FocusBlockManager delegates to EnergyProfileManager
3. Keep public interface unchanged

**Testing**:
- [ ] Activity energy scores calculate correctly
- [ ] Suggestions use correct activity energy
- [ ] OptimalScheduleEngine works
- [ ] SmartFocusBlockCreator works

**Rollback**: Restore old implementation

**Git Commit**: "refactor: Migrate activity-specific energy to EnergyProfileManager"

---

### Phase 4: Core CRUD + Persistence (2 sessions, 4-5 hours)

#### Session 4.1: Create FocusBlockRepository (2-2.5 hours)
**Risk**: 🔴 HIGH - Data persistence, core CRUD

**What to do**:
1. Create `/Repositories/FocusBlockRepository.swift`
2. Define repository interface:
   ```swift
   class FocusBlockRepository {
       private let saveKey = "focusBlocks.v1"

       func loadBlocks() -> [FocusBlock] { }
       func saveBlocks(_ blocks: [FocusBlock]) { }
       func addBlock(_ block: FocusBlock, to blocks: [FocusBlock]) -> [FocusBlock] { }
       func updateBlock(_ block: FocusBlock, in blocks: [FocusBlock]) -> [FocusBlock] { }
       func deleteBlock(withId id: UUID, from blocks: [FocusBlock]) -> [FocusBlock] { }
   }
   ```
3. Copy (not move) persistence and CRUD logic
4. **Test repository in isolation first** before integrating

**Testing**:
- [ ] Repository can load existing data
- [ ] Repository can save data
- [ ] CRUD operations work correctly
- [ ] Data integrity maintained
- [ ] Backward compatibility with v1 format

**Rollback**: Delete repository, keep existing implementation

**Git Commit**: "refactor: Create FocusBlockRepository for data persistence"

---

#### Session 4.2: Integrate FocusBlockRepository (1.5-2 hours)
**Risk**: 🔴 HIGH - Core CRUD operations

**What to do**:
1. Add repository to FocusBlockManager:
   ```swift
   private let repository = FocusBlockRepository()
   ```
2. Delegate CRUD operations to repository:
   ```swift
   func addFocusBlock(_ block: FocusBlock) {
       focusBlocks = repository.addBlock(block, to: focusBlocks)
   }
   ```
3. **Keep all existing method signatures**
4. Test extensively after each method delegation

**Testing**:
- [ ] Create focus block works
- [ ] Update focus block works
- [ ] Delete focus block works
- [ ] Stop focus block works
- [ ] Data persists across app restarts
- [ ] No data loss

**Rollback**: Remove delegation, restore direct implementation

**Git Commit**: "refactor: Delegate CRUD operations to FocusBlockRepository"

---

### Phase 5: Energy Manager Consolidation (2 sessions, 3-4 hours)

#### Session 5.1: Merge EnergyManager into EnergyScoringService (1.5-2 hours)
**Risk**: 🟢 LOW - EnergyManager already mostly utilities

**What to do**:
1. Review EnergyManager.swift (266 lines):
   - Optimal time calculations → Move to EnergyScoringService
   - Color mapping → Move to new `EnergyPresentation` utility
   - Energy level conversion → Already in EnergyScoringService
2. Create `/Utils/EnergyPresentation.swift`:
   ```swift
   enum EnergyPresentation {
       static func colorForEnergyLevel(_ level: Int) -> Color { }
       static func labelForEnergyLevel(_ level: Int) -> String { }
       static func iconForEnergyLevel(_ level: Int) -> String { }
   }
   ```
3. Move optimal time logic to EnergyScoringService
4. Update consumers to use new locations

**Testing**:
- [ ] Energy colors display correctly
- [ ] Optimal time calculations work
- [ ] No UI regressions

**Rollback**: Restore EnergyManager.swift

**Git Commit**: "refactor: Consolidate EnergyManager into services and utilities"

---

#### Session 5.2: Remove EnergyManager (1-1.5 hours)
**Risk**: 🟢 LOW - Logic already moved

**What to do**:
1. Verify no remaining references to EnergyManager
2. Delete EnergyManager.swift
3. Final cleanup

**Testing**:
- [ ] App compiles without EnergyManager
- [ ] All energy features work
- [ ] No missing imports

**Rollback**: Restore EnergyManager.swift

**Git Commit**: "refactor: Remove deprecated EnergyManager file"

---

### Phase 6: Adaptive Learning & Onboarding (1 session, 2-3 hours)

#### Session 6.1: Move Learning System to EnergyProfileManager (2-3 hours)
**Risk**: 🟡 MEDIUM - Used by onboarding, adaptive system

**What to do**:
1. Move adaptive learning logic to EnergyProfileManager:
   - `currentLearningStage` property
   - `determineCurrentLearningStage()` (line 1187+)
   - `initializeSmartModeBaseline()` (line 60+)
2. FocusBlockManager delegates to EnergyProfileManager
3. Keep public interface unchanged

**Testing**:
- [ ] Onboarding initializes baseline correctly
- [ ] Learning stage transitions work
- [ ] Smart mode functionality intact

**Rollback**: Restore old implementation

**Git Commit**: "refactor: Move adaptive learning to EnergyProfileManager"

---

### Phase 7: Final Cleanup & Optimization (1 session, 2-3 hours)

#### Session 7.1: Clean Up FocusBlockManager (2-3 hours)
**Risk**: 🟢 LOW - Only cleanup at this point

**What to do**:
1. Review remaining FocusBlockManager code
2. Move any remaining "god object" responsibilities
3. Keep only:
   - @Published focusBlocks array
   - Coordinator/facade methods
   - Dependency injection
   - ~300-400 lines total
4. Add comprehensive documentation
5. Update architecture documentation

**Testing**:
- [ ] Full app regression test
- [ ] All features work
- [ ] Performance is same or better
- [ ] Memory usage acceptable

**Rollback**: Restore previous commits if issues found

**Git Commit**: "refactor: Final cleanup of FocusBlockManager facade"

---

## 🧪 Testing Strategy

### After Each Session:
1. **Build Test**: App must compile
2. **Launch Test**: App must launch without crash
3. **Feature Test**: Changed functionality must work
4. **Regression Test**: Existing features must still work
5. **Data Test**: No data loss or corruption

### Critical Test Scenarios (test after EVERY session):
- [ ] Create a focus block
- [ ] Edit a focus block
- [ ] Delete a focus block
- [ ] Stop an active focus block
- [ ] View suggestions
- [ ] View energy insights
- [ ] App restart (persistence)
- [ ] Onboarding flow

### Performance Benchmarks:
- App launch time: Must not increase significantly
- Suggestion generation: Must not slow down
- Energy calculation: Must not slow down

---

## 🔄 Rollback Strategy

### Per-Session Rollback:
Each session has a clear rollback plan:
1. Revert last git commit
2. App returns to previous working state
3. No data loss

### Emergency Rollback:
If multiple sessions fail:
1. Revert to before Phase 1
2. Keep all code but disable delegation
3. Use feature flags to switch between old/new

### Data Protection:
- Never modify data format during migration
- Always maintain backward compatibility
- Test data migration separately

---

## 📊 Success Metrics

### Code Quality (after completion):
- ✅ FocusBlockManager: 2,234 lines → ~400 lines
- ✅ Clear separation of concerns
- ✅ Single responsibility per manager
- ✅ No god objects

### Architecture:
- ✅ Repository pattern for persistence
- ✅ Service layer for business logic
- ✅ Manager as coordinator/facade
- ✅ Clear dependencies

### Functionality:
- ✅ Zero breaking changes
- ✅ All existing features work
- ✅ No data loss
- ✅ Same or better performance

---

## 🎯 Final Architecture (Target State)

```
┌─────────────────────────────────────────┐
│         FocusBlockManager               │
│         (Coordinator/Facade)            │
│         - @Published properties         │
│         - Dependency injection          │
│         - Delegates to:                 │
│           • FocusBlockRepository        │
│           • EnergyProfileManager        │
│           • EnergyAnalyticsManager      │
│         (~400 lines)                    │
└─────────────────────────────────────────┘
                    │
        ┌───────────┼───────────┬──────────────┐
        │           │           │              │
        ▼           ▼           ▼              ▼
┌──────────────┐ ┌──────────┐ ┌──────────┐ ┌─────────────┐
│FocusBlock    │ │Energy    │ │Energy    │ │Energy       │
│Repository    │ │Profile   │ │Analytics │ │Scoring      │
│              │ │Manager   │ │Manager   │ │Service      │
│- Persistence │ │          │ │          │ │(existing)   │
│- CRUD        │ │- Profiles│ │- Insights│ │             │
│(~300 lines)  │ │- Activity│ │- Patterns│ │             │
└──────────────┘ │- Learning│ │- Trends  │ └─────────────┘
                 │(~400 ln) │ │(~400 ln) │
                 └──────────┘ └──────────┘
```

---

## ⚠️ Critical Warnings

### DO NOT:
- ❌ Change data formats during migration
- ❌ Break existing public APIs
- ❌ Skip testing after any session
- ❌ Rush through high-risk sessions
- ❌ Merge multiple sessions without testing

### ALWAYS:
- ✅ Test after each session
- ✅ Git commit after each session
- ✅ Keep rollback plan ready
- ✅ Maintain backward compatibility
- ✅ Document changes

---

## 📅 Recommended Schedule

**Week 1**: Sessions 1.1, 1.2, 2.1, 2.2 (Preparation + Analytics)
**Week 2**: Sessions 3.1, 3.2, 4.1, 4.2 (Energy Profiles + Core CRUD)
**Week 3**: Sessions 5.1, 5.2, 6.1, 7.1 (Energy Consolidation + Cleanup)

**Total**: 3 weeks, 2-3 sessions per week, 1.5-2.5 hours per session

---

## 🚀 Ready to Start?

**Recommended Starting Point**: Session 1.1 (Extract Debug/UI Components)

This is the lowest-risk session and will build confidence in the approach.

**Next Steps**:
1. Review this plan
2. Choose starting session (recommend 1.1)
3. Execute one session at a time
4. Test thoroughly
5. Commit and move to next session

---

**Last Updated**: 2025-10-14
**Status**: Ready for review and approval
