# Architecture Diagrams

Visual guide to understanding the Nurture Interface architecture.

## 🏗️ Component Hierarchy

```
HealthTrackingAppView (Main Entry Point)
│
├─── ScrollView
│    │
│    ├─── AvatarHabitatView ━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
│    │    │                                              ┃
│    │    ├─── DynamicSkyHabitatView                     ┃ TOP CARD
│    │    │    │                                         ┃ (Habitat)
│    │    │    ├─── Sky Gradient (time-based)           ┃
│    │    │    ├─── Stars (if night)                    ┃
│    │    │    ├─── Clouds (if day)                     ┃
│    │    │    ├─── Sun/Moon                            ┃
│    │    │    └─── Content Overlay:                    ┃
│    │    │         │                                    ┃
│    │    │         ├─── CircularPillarGaugeView (L)    ┃
│    │    │         │    └─── Metabolic 🔥              ┃
│    │    │         │                                    ┃
│    │    │         ├─── CircularPillarGaugeView (R)    ┃
│    │    │         │    └─── Neural 🧠                 ┃
│    │    │         │                                    ┃
│    │    │         ├─── AnimatedAvatarView (Center)    ┃
│    │    │         │    ├─── Avatar Graphics           ┃
│    │    │         │    ├─── Action Animations         ┃
│    │    │         │    └─── Arm Positioning           ┃
│    │    │         │                                    ┃
│    │    │         ├─── Speech Bubble                  ┃
│    │    │         │    └─── Avatar Message            ┃
│    │    │         │                                    ┃
│    │    │         └─── Info Bar                       ┃
│    │    │              ├─── Circadian Score           ┃
│    │    │              └─── Energy Score              ┃
│    │    │                                              ┃
│    │    └─── Customize Button                         ┃
│    │                                                   ┃
│    └─────────────────────────────────────────────────┛
│
│
├─── FABWithTimelineView (Water) ━━━━━━━━━━━━━━━━━━━━┓
│    │                                                 ┃
│    ├─── HStack                                      ┃ ACTION CARD
│    │    │                                           ┃
│    │    ├─── FAB Button (Circle)                   ┃
│    │    │    ├─── Icon: 💧                         ┃
│    │    │    ├─── Shadow                           ┃
│    │    │    └─── Optimal Badge (if optimal)       ┃
│    │    │                                           ┃
│    │    └─── Timeline Section                      ┃
│    │         │                                      ┃
│    │         ├─── Header                           ┃
│    │         │    ├─── Label: "Water"              ┃
│    │         │    ├─── "Optimal time" badge        ┃
│    │         │    └─── Count: "5 times today"      ┃
│    │         │                                      ┃
│    │         └─── TimelineBarView                  ┃
│    │              ├─── Background (gray)           ┃
│    │              ├─── Optimal Windows (glow)      ┃
│    │              ├─── Activity Markers (icons)    ┃
│    │              └─── Playhead (white line)       ┃
│    │                                                ┃
│    └─── ParticleEffectView (Overlay)               ┃
│         └─── Particles (when triggered)            ┃
│                                                     ┃
└───────────────────────────────────────────────────┛

├─── FABWithTimelineView (Meals) ...
├─── FABWithTimelineView (Coffee) ...
├─── FABWithTimelineView (Exercise) ...
├─── FABWithTimelineView (Sleep) ...
├─── FABWithTimelineView (Light) ...
└─── FABWithTimelineView (Recovery) ...
```

---

## 🔄 Data Flow

### App Launch Flow
```
┌─────────────────────────────────────────────────┐
│ User Opens App                                  │
└────────────────┬────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────┐
│ HealthTrackingViewModel.init()                  │
│  • Set currentTime = Date()                     │
│  • Load healthData (from API or mock)          │
│  • Start timer (update every 60 seconds)       │
└────────────────┬────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────┐
│ AvatarHabitatView renders                       │
│  • Sky shows current time state                 │
│  • Gauges display pillar scores                 │
│  • Avatar shows current mood                    │
│  • Message displays based on scores             │
└─────────────────────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────┐
│ FAB Timeline Cards render                       │
│  • Each card loads 24-hour activity data        │
│  • Optimal windows highlighted                  │
│  • Playhead shows current time                  │
└─────────────────────────────────────────────────┘
```

---

### User Action Flow
```
┌─────────────────────────────────────────────────┐
│ User Taps "Water" FAB Button                    │
└────────────────┬────────────────────────────────┘
                 │
                 ├──────────────┬──────────────────┐
                 │              │                  │
                 ▼              ▼                  ▼
    ┌────────────────┐  ┌──────────────┐  ┌──────────────┐
    │ UI Updates     │  │ Particle     │  │ Backend API  │
    │ (Optimistic)   │  │ Animation    │  │ Call         │
    └────────┬───────┘  └──────┬───────┘  └──────┬───────┘
             │                 │                  │
             ▼                 ▼                  ▼
    ┌────────────────┐  ┌──────────────┐  ┌──────────────┐
    │ Activity count │  │ 8 particles  │  │ POST to      │
    │ increments     │  │ rise up      │  │ /log-action  │
    └────────┬───────┘  └──────┬───────┘  └──────┬───────┘
             │                 │                  │
             │                 │                  ▼
             │                 │         ┌──────────────────┐
             │                 │         │ Backend          │
             │                 │         │ • Logs action    │
             │                 │         │ • Recalculates   │
             │                 │         │   scores         │
             │                 │         │ • Returns new    │
             │                 │         │   data           │
             │                 │         └────────┬─────────┘
             │                 │                  │
             ▼                 ▼                  ▼
    ┌────────────────────────────────────────────────────┐
    │ UI Reflects All Changes                            │
    │  • Score bars update                               │
    │  • Avatar message changes                          │
    │  • Timeline shows new activity                     │
    │  • Particles complete animation                    │
    └────────────────────────────────────────────────────┘
```

---

## 🎨 Visual Layout

### Habitat Card (Top Card)
```
╔═══════════════════════════════════════════════════════╗
║  🌅 DYNAMIC SKY (Sunrise/Day/Sunset/Night)           ║
║                                                       ║
║   ┌─────┐                                   ┌─────┐  ║
║   │ 🔥  │         ☀️ or 🌙                  │ 🧠  │  ║
║   │ 75  │                                   │ 88  │  ║
║   └─────┘                                   └─────┘  ║
║  Metabolic                                   Neural   ║
║                                                       ║
║                    ┌─────────┐                        ║
║                    │         │                        ║
║                    │ AVATAR  │ (150x150)             ║
║                    │  🙂     │                        ║
║                    │         │                        ║
║                    └─────────┘                        ║
║                                                       ║
║                   [Customize]                         ║
║                                                       ║
║              ╔════════════════════╗                   ║
║              ║ "Great job today!" ║                   ║
║              ║ "Keep it up! 💪"   ║                   ║
║              ╚════════════════════╝                   ║
║                       △                               ║
║                                                       ║
║              🌙 Circadian: 45% • Energy: 69%         ║
║                                                       ║
╚═══════════════════════════════════════════════════════╝
```

### FAB Timeline Card
```
╔═══════════════════════════════════════════════════════╗
║  ┌────┐  Water                          5 times today║
║  │ 💧 │  ═══════════════════════════════════════════ ║
║  └────┘  │░░█░░░█░░░░░█░░░░░█░░░░│                  ║
║   FAB    └─0──6───12──18──24─┘                      ║
║          └────┬────┘                                 ║
║            Optimal                                    ║
║            Windows                                    ║
║          (glowing)                                    ║
║                                                       ║
║  Legend:                                              ║
║  ░ = Optimal window (glowing green)                  ║
║  █ = Activity logged (icon marker)                   ║
║  │ = Current time (playhead)                         ║
╚═══════════════════════════════════════════════════════╝
```

---

## 📊 State Management

### ViewModel Architecture
```
┌─────────────────────────────────────────────────────┐
│ HealthTrackingViewModel (ObservableObject)          │
├─────────────────────────────────────────────────────┤
│                                                     │
│ @Published Properties:                              │
│  • healthData: HealthData                          │
│  • currentTime: Date                               │
│  • showCustomizer: Bool                            │
│                                                     │
│ Private Properties:                                 │
│  • timer: Timer?                                    │
│                                                     │
│ Methods:                                            │
│  • logAction(type: ActionType)                     │
│  • fetchHealthData()                               │
│  • updateScores(...)                               │
│  • updateAvatarMessage()                           │
│                                                     │
└─────────────────┬───────────────────────────────────┘
                  │
                  │ publishes changes
                  │
                  ▼
┌─────────────────────────────────────────────────────┐
│ SwiftUI Views (Subscribers)                         │
├─────────────────────────────────────────────────────┤
│  • AvatarHabitatView                               │
│  • FABWithTimelineView x7                          │
│  • CircularPillarGaugeView x2                      │
│                                                     │
│  All auto-update when @Published properties change │
└─────────────────────────────────────────────────────┘
```

---

## 🎯 Score Calculation Pipeline

```
User Actions
    │
    ├── Water Logged ──┐
    ├── Meal Logged ───┤
    ├── Coffee Logged ─┤
    ├── Exercise ──────┤
    ├── Sleep ─────────┤
    ├── Light ─────────┤
    └── Recovery ──────┤
                       │
                       ▼
          ┌──────────────────────────┐
          │ Backend Score Calculator │
          └─────────┬────────────────┘
                    │
        ┌───────────┼───────────┐
        │           │           │
        ▼           ▼           ▼
┌──────────┐  ┌──────────┐  ┌──────────┐
│Metabolic │  │Circadian │  │  Neural  │
│  Score   │  │  Score   │  │  Score   │
│          │  │          │  │          │
│  Factors:│  │  Factors:│  │  Factors:│
│• Meals   │  │• Sleep   │  │• Exercise│
│• Water   │  │• Light   │  │• Focus   │
│• Coffee  │  │• Timing  │  │• Recovery│
│          │  │          │  │          │
│  0-100   │  │  0-100   │  │  0-100   │
└────┬─────┘  └────┬─────┘  └────┬─────┘
     │            │            │
     └────────┬───┴───┬────────┘
              │       │
              ▼       ▼
        ┌────────────────┐
        │  Energy Score  │
        │  (Average)     │
        │                │
        │  (M+C+N) / 3   │
        │                │
        │    0-100       │
        └────────┬───────┘
                 │
                 ▼
        ┌────────────────┐
        │  Avatar Mood   │
        │  & Message     │
        │                │
        │  80+: Happy 😊 │
        │  60+: Neutral  │
        │  40+: Neutral  │
        │  <40: Sad 😔   │
        └────────────────┘
```

---

## ⏱️ Time-Based Systems

### Sky State Machine
```
Hour    State       Sky Colors                 Elements
─────────────────────────────────────────────────────────
05-06   Sunrise     Indigo → Orange → Yellow  Stars fade, Sun rises
07-10   Morning     Blue → Cyan → Yellow      Clouds, Sun bright
11-14   Noon        Bright Blue               Clouds, Sun high
15-17   Afternoon   Blue → Orange             Clouds, Golden hour
18-19   Sunset      Purple → Pink → Orange    Sun sets, Stars appear
20-04   Night       Deep Indigo → Purple      Stars twinkle, Moon
```

### Timer System
```
App Launch
    │
    ▼
┌──────────────────────┐
│ Timer starts         │
│ Interval: 60 seconds │
└──────┬───────────────┘
       │
       │ Every minute:
       │
       ├─► Update currentTime
       │
       ├─► Check if hour changed
       │   └─► If yes: Update sky gradient
       │
       ├─► Check if entered optimal window
       │   └─► If yes: Show notification
       │
       └─► Update playhead position on all timelines
```

---

## 🎭 Animation System

### Particle Animation Lifecycle
```
User Taps FAB
    │
    ▼
┌──────────────────────────┐
│ Change triggerID (UUID)  │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ Create 8 particles       │
│  • Random X offsets      │
│  • Bottom Y position     │
│  • Opacity: 1.0          │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ Animate each particle    │
│  • Y: -200px             │
│  • Opacity: 0            │
│  • Duration: 1.5s        │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ After 1.5s: Remove       │
│ particles from array     │
└──────────────────────────┘
```

### Gauge Animation
```
Score Changes (e.g., 65 → 75)
    │
    ▼
┌──────────────────────────┐
│ @Published score updates │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ SwiftUI detects change   │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ .animation() modifier    │
│  • Duration: 1.0s        │
│  • Curve: easeOut        │
└──────┬───────────────────┘
       │
       ▼
┌──────────────────────────┐
│ Circle stroke animates   │
│  • From: 65% arc         │
│  • To: 75% arc           │
│  • Smooth interpolation  │
└──────────────────────────┘
```

---

## 🔄 Backend Integration Points

```
                    ┌──────────────┐
                    │   iOS App    │
                    └──────┬───────┘
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                  │
        ▼                  ▼                  ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│GET /health/  │  │POST /health/ │  │GET /health/  │
│current       │  │log-action    │  │optimal-windows│
└──────┬───────┘  └──────┬───────┘  └──────┬───────┘
       │                 │                  │
       ▼                 ▼                  ▼
┌─────────────────────────────────────────────────────┐
│                Backend Server                        │
├─────────────────────────────────────────────────────┤
│  • Authentication & Authorization                   │
│  • Score Calculation Engine                         │
│  • Database (User Data, Actions, Scores)           │
│  • Optimal Window Personalization                   │
│  • Analytics & Logging                              │
└─────────────────────────────────────────────────────┘
       │                 │                  │
       ▼                 ▼                  ▼
   Returns          Returns             Returns
   HealthData       Updated Scores      Optimal Windows
```

---

## 📱 Memory Management

```
┌─────────────────────────────────────────────────────┐
│ App Memory Architecture                             │
├─────────────────────────────────────────────────────┤
│                                                     │
│ ViewModel (Light)                                   │
│  • HealthData struct: ~2KB                         │
│  • Timer: minimal                                   │
│                                                     │
│ Views (Efficient)                                   │
│  • SwiftUI body computed on-demand                 │
│  • No retained graphics                            │
│                                                     │
│ Animations (Controlled)                             │
│  • Max 8 particles at once                         │
│  • Auto-cleanup after 1.5s                         │
│  • GPU-accelerated (CoreAnimation)                 │
│                                                     │
│ Images/Assets                                       │
│  • No bitmap images (vector only)                  │
│  • SF Symbols (system provided)                    │
│  • Emoji (Unicode, no files)                       │
│                                                     │
│ Total Typical Usage: < 20MB                        │
└─────────────────────────────────────────────────────┘
```

---

## 🎯 Summary

This architecture provides:

✅ **Separation of Concerns**
- UI components are independent
- ViewModel handles business logic
- Backend handles data persistence

✅ **Reactive Updates**
- SwiftUI automatically re-renders on state changes
- No manual view updates needed
- Smooth 60fps animations

✅ **Performance**
- Lightweight components
- Efficient animations
- Lazy loading where applicable

✅ **Maintainability**
- Clear component hierarchy
- Well-documented data flow
- Easy to extend

✅ **Testability**
- ViewModels can be unit tested
- Mock data provided
- Preview support for all components

---

**Need more details?** See the component documentation files!
