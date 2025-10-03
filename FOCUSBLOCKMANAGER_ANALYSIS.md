# 🔍 FocusBlockManager Dependency Analysis

## 📋 **Overview**
This document provides a comprehensive analysis of FocusBlockManager's dependencies and interactions with other components before extraction. This analysis will help avoid the mistakes we had during the previous refactoring attempt.

## 🏗️ **FocusBlockManager Structure**

### **Class Definition:**
```swift
class FocusBlockManager: ObservableObject {
    @Published var focusBlocks: [FocusBlock] = []
    @Published var energyProfiles: [Int: EnergyProfile] = [:]
    @Published var activityEnergyProfiles: [FocusBlockType: [Int: EnergyProfile]] = [:]
    @Published var weeklyEnergyPatterns: [String: Double] = [:]
    @Published var energyInsights: [EnergyInsight] = []
    
    var calendarManager: CalendarManager?
    private let saveKey = "focusBlocks.v1"
    private let energyProfilesKey = "energyProfiles.v1"
    private let activityEnergyProfilesKey = "activityEnergyProfiles.v1"
}
```

### **Nested Data Structures:**
1. **FocusBlock** (struct) - Main focus block data model
2. **FocusBlockType** (enum) - Activity types (deepWork, creative, admin, etc.)
3. **EnergyProfile** (struct) - Energy scoring data
4. **EnergyInsight** (struct) - Analytics insights
5. **InsightType** (enum) - Types of insights
6. **ContextTag** (enum) - Contextual factors for energy feedback
7. **IntelligentSuggestion** (struct) - AI-powered suggestions

## 🔗 **External Dependencies**

### **1. CalendarManager Integration:**
```swift
var calendarManager: CalendarManager?
func setCalendarManager(_ calendarManager: CalendarManager)
```
- **Usage:** Focus block calendar sync
- **Methods called:** `addFocusBlockToCalendar()`, `updateFocusBlockInCalendar()`, `removeFocusBlockFromCalendar()`

### **2. UserPreferencesManager Integration:**
```swift
let prefs = UserPreferencesManager.shared
```
- **Usage:** Smart mode baseline initialization
- **Properties accessed:** `personalEnergyPeaks`, `personalEnergySlugs`, `highEnergyActivities`

### **3. SmartRecommendationEngine Integration:**
- **Usage:** TCM energy calculations and recommendations
- **Methods called:** `getTCMEnergyLevel()`, `getTCMRecommendation()`

## 📞 **Method Dependencies Analysis**

### **Methods Called by ContentView.swift:**
1. `markFocusBlockCompleted(block)` - Mark block as completed
2. `deleteFocusBlock(block)` - Delete focus block
3. `setCalendarManager(calendarManager)` - Set calendar manager reference
4. `getCompletedBlocksAwaitingFeedback()` - Get blocks needing feedback
5. `getActiveBlock()` - Get currently active focus block
6. `extendFocusBlock(activeBlock.id, byMinutes: 15)` - Extend active block
7. `stopFocusBlock(withId: activeBlock.id)` - Stop active block
8. `getUserEnergyScore(for: hour)` - Get user's energy score for hour
9. `hasConflict(startTime:duration:)` - Check for scheduling conflicts
10. `focusBlocks` - Access focus blocks array

### **Methods Called by SmartFocusBlockCreator.swift:**
1. `getTCMRecommendation(for: customStartDate)` - Get TCM recommendation
2. `addFocusBlock(block)` - Add new focus block
3. `getUserActivityEnergyScore(for: type, hour: hour)` - Get activity-specific energy score
4. `hasConflict(startTime: duration:)` - Check for conflicts

### **Methods Called by FocusBlockSuggestionCard.swift:**
1. `calendarManager` - Access calendar manager
2. `getUserActivityEnergyScore(for: focusBlockType, hour: hour)` - Get energy score
3. `addFocusBlock(newBlock)` - Add suggested focus block

### **Methods Called by ScheduleManager.swift:**
1. `focusBlocks` - Access focus blocks array
2. `getUserActivityEnergyScore(for: focusBlockType, hour: hour)` - Get energy score

## 🎯 **Critical Methods to Extract**

### **Core Focus Block Management:**
1. `addFocusBlock(_ block: FocusBlock)` - Add new focus block
2. `updateFocusBlock(_ block: FocusBlock)` - Update existing focus block
3. `deleteFocusBlock(_ block: FocusBlock)` - Delete focus block
4. `deleteFocusBlock(withId id: UUID)` - Delete by ID
5. `extendFocusBlock(_ blockId: UUID, byMinutes: Int)` - Extend block duration
6. `stopFocusBlock(withId id: UUID)` - Stop active block
7. `markFocusBlockCompleted(_ block: FocusBlock)` - Mark as completed

### **Energy Management:**
1. `getUserEnergyScore(for hour: Int) -> Double` - Get user energy score
2. `getTCMEnergyScore(for hour: Int) -> Double` - Get TCM energy score
3. `getUserActivityEnergyScore(for activityType: FocusBlockType, hour: Int) -> Double` - Get activity-specific score
4. `getTCMRecommendation(for time: Date) -> String` - Get TCM recommendation

### **Conflict Detection:**
1. `hasConflict(startTime: Date, duration: TimeInterval, excludingId: UUID? = nil) -> Bool` - Check conflicts

### **Data Access:**
1. `getActiveBlock() -> FocusBlock?` - Get active block
2. `getUpcomingBlocks() -> [FocusBlock]` - Get upcoming blocks
3. `getCompletedBlocksAwaitingFeedback() -> [FocusBlock]` - Get blocks needing feedback
4. `getNextAvailableSlot(duration: TimeInterval, preferredTimes: [Int]) -> Date` - Find available slot

### **Feedback System:**
1. `submitEnergyFeedback(for blockId: UUID, energyLevel: Int, contextTags: [ContextTag])` - Submit feedback

### **Analytics:**
1. `generateEnergyInsights()` - Generate insights
2. `getIntelligentSuggestions(for date: Date) -> [IntelligentSuggestion]` - Get AI suggestions

### **Initialization:**
1. `initializeSmartModeBaseline()` - Initialize smart mode
2. `setCalendarManager(_ calendarManager: CalendarManager)` - Set calendar manager

## 📦 **Data Models to Extract**

### **Primary Models:**
1. **FocusBlock** - Main focus block data structure
2. **FocusBlockType** - Activity type enumeration
3. **EnergyProfile** - Energy scoring structure
4. **EnergyInsight** - Analytics insight structure
5. **InsightType** - Insight type enumeration
6. **ContextTag** - Contextual factor enumeration
7. **IntelligentSuggestion** - AI suggestion structure

### **Model Dependencies:**
- **FocusBlock** uses: `FocusBlockType`, `ContextTag`
- **EnergyInsight** uses: `InsightType`, `ContextTag`
- **IntelligentSuggestion** uses: `FocusBlockType`

## ⚠️ **Potential Issues & Solutions**

### **1. Circular Dependencies:**
- **Issue:** FocusBlockManager references CalendarManager, which might reference back
- **Solution:** Keep CalendarManager as optional dependency, inject via `setCalendarManager()`

### **2. UserPreferencesManager Access:**
- **Issue:** Direct access to `UserPreferencesManager.shared`
- **Solution:** Pass as dependency or use dependency injection

### **3. SmartRecommendationEngine Integration:**
- **Issue:** Static method calls to SmartRecommendationEngine
- **Solution:** Keep static calls or inject as dependency

### **4. Data Persistence:**
- **Issue:** UserDefaults keys and save/load methods
- **Solution:** Extract to separate persistence layer or keep in manager

### **5. Timer Management:**
- **Issue:** `saveTimer` for auto-saving
- **Solution:** Keep timer management within the manager

## 🎯 **Extraction Strategy**

### **Phase 1: Create New File**
1. Create `FocusBlockManager.swift` in `/Managers/` folder
2. Copy all data structures (FocusBlock, FocusBlockType, etc.)
3. Copy all methods and properties
4. Ensure all imports are included

### **Phase 2: Update Dependencies**
1. Update ContentView.swift to remove FocusBlockManager class
2. Update SmartFocusBlockCreator.swift imports
3. Update FocusBlockSuggestionCard.swift imports
4. Update ScheduleManager.swift imports

### **Phase 3: Test Integration**
1. Build and test all functionality
2. Verify calendar sync works
3. Verify energy scoring works
4. Verify conflict detection works
5. Verify feedback system works

### **Phase 4: Clean Up**
1. Remove any unused imports
2. Optimize method signatures if needed
3. Add documentation

## 📊 **Expected Results**

### **File Size Reduction:**
- **Current:** ~2,000 lines in ContentView.swift
- **Expected:** ~2,000 lines extracted to FocusBlockManager.swift
- **Net Reduction:** ~2,000 lines from ContentView.swift

### **Complexity Reduction:**
- **FocusBlockManager:** Self-contained with all focus block logic
- **ContentView.swift:** Focused on UI logic only
- **Better separation:** Clear boundaries between data and presentation

## ✅ **Success Criteria**

1. **Build Success:** No compilation errors
2. **Functionality Preserved:** All focus block features work
3. **Calendar Sync:** Focus block calendar integration works
4. **Energy Scoring:** TCM and user energy scoring works
5. **Conflict Detection:** Scheduling conflict detection works
6. **Feedback System:** Energy feedback submission works
7. **Analytics:** Energy insights and suggestions work
8. **Data Persistence:** Focus blocks save/load correctly

## 🚨 **Risk Mitigation**

### **High Risk Areas:**
1. **Calendar Integration** - Complex EventKit interactions
2. **Energy Scoring** - Complex TCM and user energy calculations
3. **Data Persistence** - UserDefaults and Codable serialization
4. **Timer Management** - Auto-save functionality

### **Mitigation Strategies:**
1. **Incremental Testing** - Test each feature after extraction
2. **Backup Strategy** - Keep original code until fully verified
3. **Dependency Injection** - Use proper dependency management
4. **Error Handling** - Ensure robust error handling

---

**Status:** Analysis Complete ✅
**Next Action:** Begin FocusBlockManager extraction with this comprehensive understanding
**Risk Level:** High (most complex manager)
**Confidence:** High (thorough analysis completed)
