# Actionable Coach Suggestions - UX Design
**Problem:** Coach tab provides excellent insights, but users can't easily act on them
**Goal:** Make suggestions instantly actionable with 1-tap actions

---

## Current User Flow (Too Much Friction) ❌

**Scenario:** Coach says "Move 3 blocks from 22:00 to 9:00"

Current steps:
1. Read suggestion
2. Remember the details
3. Navigate to Schedule tab manually
4. Search for blocks at 22:00
5. Edit each block individually
6. Change time to 9:00
7. Save each block

**Total: 7+ interactions, high cognitive load, easy to forget**

---

## Proposed User Flow (Minimal Friction) ✅

**Scenario:** Coach says "Move 3 blocks from 22:00 to 9:00"

New steps:
1. Read suggestion
2. Tap "Reschedule blocks" button
3. See pre-filtered schedule showing the 3 blocks
4. Tap bulk action "Move to 9:00 AM"
5. Confirm

**Total: 3 interactions, zero cognitive load, instant action**

---

## Design Principles

1. **Zero Context Switching** - Act without leaving the coach interface when possible
2. **Smart Defaults** - Pre-fill everything we know from the insight
3. **Progressive Disclosure** - Simple action → Details if needed
4. **Undo-able** - All actions should be reversible
5. **Non-Intrusive** - Don't force actions, just make them easy

---

## Action Type Taxonomy

### 1. **Quick Create Actions**
User needs to add new blocks based on suggestions

**Examples:**
- "You have 4 unused peak hours" → **Create blocks at those times**
- "Add recovery blocks" → **Create recovery session**

**UX Pattern:** Sheet modal with pre-filled form
```
┌─────────────────────────────────┐
│  Create Focus Block             │
│                                 │
│  Time: 9:00 AM  [Pre-filled] ✓│
│  Activity: Deep Work            │
│  Duration: 90 min               │
│                                 │
│  [Cancel]  [Create Block]       │
└─────────────────────────────────┘
```

---

### 2. **Navigation Actions**
User needs to review or modify existing blocks

**Examples:**
- "3 days with 4+ blocks" → **Review schedule**
- "Creative scheduled during low energy" → **View these blocks**

**UX Pattern:** Navigate to Schedule tab with context
- Highlight relevant blocks
- Filter to specific time range
- Show floating info banner

```
┌─────────────────────────────────┐
│ Showing blocks from Coach suggestion │
│ ✕ Clear filter                  │
└─────────────────────────────────┘

[Highlighted blocks in schedule view]
```

---

### 3. **Direct Modification Actions**
User can modify blocks directly from coach

**Examples:**
- "Move 3 blocks from 22:00 to 9:00" → **Bulk reschedule**
- "Tasks at 14:00 show energy deficit" → **Suggest lighter activities**

**UX Pattern:** Action sheet with smart suggestions
```
┌─────────────────────────────────┐
│  Reschedule 3 Blocks            │
│                                 │
│  Current: 22:00 (Low energy)    │
│  Suggested: 9:00 (Peak energy)  │
│                                 │
│  Blocks to move:                │
│  • Deep Work - Tomorrow         │
│  • Creative - Oct 16            │
│  • Admin - Oct 17               │
│                                 │
│  [Cancel]  [Move to 9:00 AM]    │
└─────────────────────────────────┘
```

---

### 4. **Informational Actions**
User needs to learn more about the insight

**Examples:**
- "Energy alignment is excellent" → **See details**
- "75% of blocks are well aligned" → **Learn more**

**UX Pattern:** Expandable detail view
```
[Tap to see details] ↓

┌─────────────────────────────────┐
│  Alignment Breakdown            │
│                                 │
│  ✓ Well aligned: 9 blocks       │
│    Deep Work at 9:00-11:00      │
│    Creative at 10:00-12:00      │
│                                 │
│  ⚠ Misaligned: 3 blocks         │
│    Admin at 22:00               │
│                                 │
│  [See in schedule]              │
└─────────────────────────────────┘
```

---

## Implementation Plan

### Phase 1: Define Action System (Week 1)

**1.1 Create Action Models**
```swift
enum CoachAction {
    case createBlock(suggestedTime: Date?, activityType: FocusBlockType?)
    case navigateToSchedule(filterContext: ScheduleFilterContext?)
    case bulkReschedule(blocks: [FocusBlock], suggestedTime: Date)
    case showDetails(insightType: InsightType)
    case createRecoveryBlock
}

struct ScheduleFilterContext {
    let highlightBlockIds: [UUID]
    let timeRange: DateInterval?
    let activityType: FocusBlockType?
    let bannerMessage: String
}
```

**1.2 Update Card Models**
Add optional `action` to each suggestion:
```swift
struct CoachingInsight {
    let id = UUID()
    let type: TipType
    let title: String
    let message: String
    let action: CoachAction? // NEW
    let actionLabel: String? // NEW - "Create blocks", "Review schedule"
}

struct Optimization {
    let id = UUID()
    let icon: String
    let title: String
    let description: String
    let actionText: String
    let action: CoachAction // NEW
}
```

---

### Phase 2: Implement Action Handlers (Week 1-2)

**2.1 Central Action Handler**
```swift
class CoachActionHandler: ObservableObject {
    @Published var showCreateBlockSheet = false
    @Published var createBlockDefaults: CreateBlockDefaults?
    @Published var showBulkRescheduleSheet = false
    @Published var bulkRescheduleContext: BulkRescheduleContext?

    func handle(_ action: CoachAction,
                focusBlockManager: FocusBlockManager,
                selectedTab: Binding<Tab>) {
        switch action {
        case .createBlock(let time, let activityType):
            createBlockDefaults = CreateBlockDefaults(
                suggestedTime: time,
                activityType: activityType
            )
            showCreateBlockSheet = true

        case .navigateToSchedule(let context):
            // Set filter context in ScheduleView
            if let context = context {
                ScheduleViewState.shared.apply(context)
            }
            selectedTab.wrappedValue = .schedule

        case .bulkReschedule(let blocks, let time):
            bulkRescheduleContext = BulkRescheduleContext(
                blocks: blocks,
                suggestedTime: time
            )
            showBulkRescheduleSheet = true

        case .createRecoveryBlock:
            createBlockDefaults = CreateBlockDefaults(
                suggestedTime: nil,
                activityType: .recovery
            )
            showCreateBlockSheet = true

        case .showDetails(let type):
            // Show detail sheet
            break
        }
    }
}
```

**2.2 Update Card Views**
Add action buttons and handler:
```swift
struct CoachingInsightsCard: View {
    @StateObject private var actionHandler = CoachActionHandler()
    @Binding var selectedTab: Tab

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(insights) { insight in
                    CoachingTip(
                        insight: insight,
                        onAction: { action in
                            actionHandler.handle(action,
                                focusBlockManager: focusBlockManager,
                                selectedTab: $selectedTab)
                        }
                    )
                }
            }
        }
        .sheet(isPresented: $actionHandler.showCreateBlockSheet) {
            CreateFocusBlockSheet(defaults: actionHandler.createBlockDefaults)
        }
        .sheet(isPresented: $actionHandler.showBulkRescheduleSheet) {
            BulkRescheduleSheet(context: actionHandler.bulkRescheduleContext)
        }
    }
}
```

---

### Phase 3: Create Action UI Components (Week 2)

**3.1 Create Block Sheet**
Pre-filled form for quick block creation:
```swift
struct CreateFocusBlockSheet: View {
    let defaults: CreateBlockDefaults?
    @Environment(\.dismiss) var dismiss

    @State private var selectedTime: Date
    @State private var selectedActivity: FocusBlockType
    @State private var duration: TimeInterval = 90 * 60

    init(defaults: CreateBlockDefaults?) {
        self.defaults = defaults
        _selectedTime = State(initialValue: defaults?.suggestedTime ?? Date())
        _selectedActivity = State(initialValue: defaults?.activityType ?? .deepWork)
    }

    var body: some View {
        NavigationView {
            Form {
                Section("When") {
                    DatePicker("Start Time", selection: $selectedTime, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Activity") {
                    Picker("Type", selection: $selectedActivity) {
                        ForEach(FocusBlockType.allCases) { type in
                            Label(type.rawValue, systemImage: type.icon)
                                .tag(type)
                        }
                    }
                }

                Section("Duration") {
                    Picker("Duration", selection: $duration) {
                        Text("30 min").tag(30.0 * 60)
                        Text("60 min").tag(60.0 * 60)
                        Text("90 min").tag(90.0 * 60)
                        Text("120 min").tag(120.0 * 60)
                    }
                }
            }
            .navigationTitle("Create Focus Block")
            .navigationBarItems(
                leading: Button("Cancel") { dismiss() },
                trailing: Button("Create") { createBlock() }
            )
        }
    }
}
```

**3.2 Bulk Reschedule Sheet**
```swift
struct BulkRescheduleSheet: View {
    let context: BulkRescheduleContext
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 8) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.largeTitle)
                        .foregroundColor(.blue)

                    Text("Reschedule \(context.blocks.count) Blocks")
                        .font(.title2)
                        .fontWeight(.bold)
                }

                // Current vs Suggested
                HStack(spacing: 40) {
                    VStack(spacing: 4) {
                        Text("Current")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(formatTime(context.currentTime))
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text("Low energy")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }

                    Image(systemName: "arrow.right")
                        .foregroundColor(.blue)

                    VStack(spacing: 4) {
                        Text("Suggested")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(formatTime(context.suggestedTime))
                            .font(.title3)
                            .fontWeight(.semibold)
                        Text("Peak energy")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
                .padding()
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(12)

                // Blocks to move
                VStack(alignment: .leading, spacing: 12) {
                    Text("Blocks to reschedule:")
                        .font(.headline)

                    ForEach(context.blocks) { block in
                        HStack {
                            Image(systemName: block.type.icon)
                                .foregroundColor(block.type.color)
                            Text(block.type.rawValue)
                            Spacer()
                            Text(formatDate(block.startTime))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding()

                Spacer()

                // Actions
                VStack(spacing: 12) {
                    Button(action: rescheduleAll) {
                        Text("Move All to \(formatTime(context.suggestedTime))")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(12)
                    }

                    Button("Cancel") { dismiss() }
                        .foregroundColor(.secondary)
                }
                .padding()
            }
            .padding()
        }
    }
}
```

---

### Phase 4: Enhanced Schedule Navigation (Week 3)

**4.1 Schedule View State Management**
```swift
class ScheduleViewState: ObservableObject {
    static let shared = ScheduleViewState()

    @Published var filterContext: ScheduleFilterContext?
    @Published var showFilterBanner = false

    func apply(_ context: ScheduleFilterContext) {
        self.filterContext = context
        self.showFilterBanner = true
    }

    func clearFilter() {
        self.filterContext = nil
        self.showFilterBanner = false
    }
}
```

**4.2 Enhanced Schedule View**
```swift
struct ScheduleView: View {
    @StateObject private var scheduleState = ScheduleViewState.shared

    var body: some View {
        ZStack(alignment: .top) {
            // Main schedule content
            ScrollView {
                // ... schedule blocks
                ForEach(blocks) { block in
                    FocusBlockCard(block: block)
                        .overlay(
                            // Highlight if in filter context
                            scheduleState.filterContext?.highlightBlockIds.contains(block.id) == true ?
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.blue, lineWidth: 3) :
                                nil
                        )
                }
            }

            // Filter banner
            if scheduleState.showFilterBanner, let context = scheduleState.filterContext {
                VStack {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        Text(context.bannerMessage)
                            .font(.subheadline)
                        Spacer()
                        Button(action: { scheduleState.clearFilter() }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                    .padding()
                }
                .transition(.move(edge: .top))
            }
        }
    }
}
```

---

## Updated Suggestion Examples

### Before (Not Actionable)
```
"Move 3 blocks (Admin, Creative) from 22:00 to 9:00 for 6.3 more energy points"
[Just text, no action]
```

### After (Fully Actionable)
```
"Move 3 blocks (Admin, Creative) from 22:00 to 9:00 for 6.3 more energy points"
[Reschedule blocks] ← Tapping opens bulk reschedule sheet
```

---

### Before (Generic)
```
"You have 4 unused peak hours"
[Plan blocks] ← Just haptic feedback
```

### After (Specific)
```
"You have 4 unused peak hours at 9:00, 10:00, 11:00, 14:00"
[Create block at 9:00] ← Opens create sheet with time pre-filled
[Create block at 10:00]
[See all suggestions] ← Shows all 4 time slots
```

---

## Success Metrics

### User Engagement
- **Action button tap rate**: Target 40%+ (vs current 0%)
- **Time to action**: <5 seconds (vs current ~2 minutes)
- **Completion rate**: 60%+ of started actions complete

### User Satisfaction
- **Perceived usefulness**: "Coach helps me improve" - 85%+ agree
- **Ease of use**: "Easy to act on suggestions" - 80%+ agree
- **NPS improvement**: +15 points after implementation

### Product Metrics
- **Blocks created from suggestions**: Track conversion rate
- **Schedule optimization rate**: % of suggestions acted upon
- **Return to coach tab**: Increased frequency after using actions

---

## Rollout Plan

### Week 1: Foundation
- ✅ Define action models and enums
- ✅ Update card models with actions
- ✅ Create CoachActionHandler

### Week 2: Core Actions
- ✅ Implement create block sheet
- ✅ Implement navigation with context
- ✅ Add action buttons to all cards

### Week 3: Advanced Features
- ✅ Bulk reschedule sheet
- ✅ Schedule view highlighting
- ✅ Filter banner system

### Week 4: Polish & Testing
- ✅ Haptic feedback
- ✅ Animations
- ✅ Error handling
- ✅ User testing

---

## Technical Considerations

### State Management
- Use `@StateObject` for action handler (persistent across view updates)
- Use `@EnvironmentObject` for shared state (ScheduleViewState)
- Pass `Binding<Tab>` for navigation between tabs

### Data Flow
```
CoachCard → Action → ActionHandler → Sheet/Navigation
                                   ↓
                            FocusBlockManager (updates data)
                                   ↓
                            All views refresh automatically
```

### Performance
- Pre-compute suggestions (don't recalculate on every action)
- Cache block lists for bulk operations
- Use lazy loading for block details

---

## Future Enhancements

### Phase 2 (Later)
1. **Smart Notifications**
   - "It's 9:00 AM (your peak hour) - create a focus block?"
   - "You have 3 blocks scheduled during low energy - reschedule?"

2. **AI-Powered Rescheduling**
   - Automatically suggest optimal times based on calendar
   - Find conflicts and propose alternatives
   - Learn from user preferences over time

3. **Batch Actions**
   - "Optimize entire week" button
   - Apply all suggestions at once
   - Preview before applying

4. **Action History**
   - Track which suggestions were acted upon
   - Show impact: "Blocks you rescheduled improved completion by 15%"
   - Undo recent actions

---

## Design Mockups

See separate Figma file: `coach-actions-ux.fig`

Key screens:
1. Coach card with action button (before/after)
2. Create block sheet with pre-filled data
3. Bulk reschedule confirmation
4. Schedule view with highlighted blocks
5. Success feedback after action

---

## Questions to Resolve

1. Should we allow users to edit suggested times before applying?
   - **Recommendation**: Yes, show editable fields with smart defaults

2. Should bulk reschedule move all blocks to same time or spread them?
   - **Recommendation**: Same time by default, with option to "spread across peak hours"

3. How do we handle conflicts when creating suggested blocks?
   - **Recommendation**: Show conflict warning, suggest alternative time slots

4. Should actions require confirmation or apply immediately?
   - **Recommendation**: Confirmation for bulk actions, immediate for single creates

---

## Conclusion

This system transforms the Coach tab from **informative** to **actionable**, reducing friction from 7+ steps to 1-3 taps. By making suggestions instantly actionable, we increase user engagement, improve schedule optimization rates, and make the app feel more intelligent and helpful.

**Key Innovation**: Zero-friction actions with smart defaults based on AI insights.
