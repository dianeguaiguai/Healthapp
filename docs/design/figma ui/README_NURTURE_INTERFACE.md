# The Nurture Interface - iOS Swift Implementation

## 🎯 Overview

This is a production-ready SwiftUI implementation of **"The Nurture Interface"** - a gamified health tracking app where users nurture their digital twin through daily health actions. The interface transforms health data into an emotional, interactive experience.

## 🏗️ Architecture

### Core Components

#### 1. **DynamicSkyHabitatView.swift**
The living background that visualizes circadian rhythm through time-based sky changes.

**Features:**
- 6 time-of-day states: Sunrise, Morning, Noon, Afternoon, Sunset, Night
- Animated stars (night), clouds (day), sun/moon
- Smooth gradient transitions
- Floating animations

**Integration:**
```swift
DynamicSkyHabitatView(currentTime: Date()) {
    // Your content here
}
```

#### 2. **CircularPillarGaugeView.swift**
HUD-style circular progress indicators for health pillars.

**Features:**
- Animated progress circles (0-100%)
- Color-coded scores: Green (80+), Orange (60-79), Red (<60)
- Smooth 1-second animations
- Blur backdrop for depth

**Integration:**
```swift
CircularPillarGaugeView(
    label: "Metabolic",
    score: 75.0,
    icon: "🔥",
    position: .left
)
```

#### 3. **ParticleEffectView.swift**
Energy transfer visualization when user logs actions.

**Features:**
- Creates 8 particles per trigger
- 1.5-second rise animation
- Color-matched to action type
- Auto-cleanup after animation

**Integration:**
```swift
ParticleEffectView(
    color: .blue,
    triggerID: UUID() // Change this to trigger animation
)
```

#### 4. **FABWithTimelineView.swift**
Floating Action Button with 24-hour timeline visualization.

**Features:**
- Glowing optimal time windows (pulsing gradient)
- Activity markers with emoji icons
- Real-time playhead indicator
- Particle effect on tap
- Optimal time badge

**Integration:**
```swift
FABWithTimelineView(
    type: .water,
    icon: "💧",
    label: "Water",
    color: .blue,
    activities: [0, 0, 1, 1, 0, ...], // 24 hours
    optimalWindows: [
        OptimalWindow(startHour: 7, endHour: 9, color: .green)
    ],
    currentTime: Date(),
    onAction: {
        // Handle action
    }
)
```

#### 5. **AvatarHabitatView.swift**
Main component combining avatar, HUD gauges, and speech bubble.

**Features:**
- Dynamic sky background
- HUD gauges (left: Metabolic, right: Neural)
- Enlarged avatar (2.5x scale)
- Speech bubble with avatar message
- Circadian/Energy info bar

**Integration:**
```swift
AvatarHabitatView(
    healthData: healthData,
    currentTime: Date(),
    onCustomizeAvatar: {
        // Show customizer
    }
)
```

#### 6. **HealthTrackingAppView.swift**
Complete app implementation with all 7 FAB timelines.

**Features:**
- Full vertical scroll layout
- 7 action types: Water, Meals, Coffee, Exercise, Sleep, Light, Recovery
- ViewModel with reactive updates
- Timer for real-time updates

---

## 📊 Data Models

### HealthData
```swift
struct HealthData {
    // Pillar scores (0-100)
    var metabolicScore: Double
    var circadianScore: Double
    var neuralScore: Double
    
    // Avatar state
    var mood: AvatarMood
    var avatarMessage: String
    
    // Computed energy score
    var energyScore: Double {
        (metabolicScore + circadianScore + neuralScore) / 3.0
    }
    
    // Activity data (24-hour arrays)
    var waterActivities: [Int] // 24 elements
    var mealActivities: [Int]
    var coffeeActivities: [Int]
    var exerciseActivities: [Int]
    var sleepHours: [Int]
    var lightExposure: [Int]
    var recoveryActivities: [Int]
    
    // Sleep tracking
    var isSleeping: Bool
    var sleepDuration: Double
}
```

### OptimalWindow
```swift
struct OptimalWindow {
    let startHour: Int    // 0-23
    let endHour: Int      // 0-23
    let color: Color
}
```

### ActionType
```swift
enum ActionType {
    case water, meals, coffee, exercise, sleep, light, recovery
}
```

---

## 🔌 Backend Integration Guide

### 1. Replace Mock Data with API Calls

In `HealthTrackingViewModel`:

```swift
class HealthTrackingViewModel: ObservableObject {
    @Published var healthData: HealthData
    
    init() {
        self.healthData = HealthData.example // Replace with API call
        fetchHealthData()
    }
    
    // MARK: - API Integration
    func fetchHealthData() {
        // TODO: Replace with your backend API
        Task {
            do {
                let data = try await YourBackendService.fetchHealthData()
                await MainActor.run {
                    self.healthData = data
                }
            } catch {
                print("Error fetching health data: \(error)")
            }
        }
    }
    
    func logAction(_ type: ActionType) {
        // Update local state (optimistic update)
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        // TODO: Send to backend
        Task {
            do {
                try await YourBackendService.logAction(type, hour: hour)
                // Backend will calculate new scores
                await fetchHealthData()
            } catch {
                print("Error logging action: \(error)")
                // Rollback if needed
            }
        }
    }
}
```

### 2. Backend API Endpoints

Recommended endpoints:

```
GET  /api/health/current        -> HealthData
POST /api/health/log-action     -> { type: String, timestamp: Date }
GET  /api/health/history         -> [HealthData]
GET  /api/health/optimal-windows -> [OptimalWindow]
```

### 3. Score Calculation (Backend)

Move pillar score calculations to your backend:

```swift
// Backend should return calculated scores
struct HealthDataResponse: Codable {
    let metabolicScore: Double
    let circadianScore: Double
    let neuralScore: Double
    let mood: String // "happy", "neutral", "sad"
    let message: String
    let activities: ActivitiesData
}

struct ActivitiesData: Codable {
    let water: [Int]      // 24 hours
    let meals: [Int]
    let coffee: [Int]
    let exercise: [Int]
    let sleep: [Int]
    let light: [Int]
    let recovery: [Int]
}
```

---

## 🎨 Customization

### Colors

All colors are defined inline but can be extracted to a theme:

```swift
struct AppTheme {
    // Pillar colors
    static let metabolic = Color.green
    static let circadian = Color.indigo
    static let neural = Color.purple
    
    // Action colors
    static let water = Color.blue
    static let meals = Color(red: 0.13, green: 0.59, blue: 0.95)
    static let coffee = Color(red: 0.6, green: 0.4, blue: 0.2)
    static let exercise = Color(red: 1.0, green: 0.34, blue: 0.13)
    static let sleep = Color(red: 0.29, green: 0.0, blue: 0.51)
    static let light = Color(red: 1.0, green: 0.84, blue: 0.0)
    static let recovery = Color(red: 0.4, green: 0.8, blue: 0.67)
}
```

### Optimal Windows

Define optimal windows per user (backend):

```swift
// Example: Morning person vs Night owl
let morningPersonOptimalWindows = [
    OptimalWindow(startHour: 6, endHour: 8, color: .green),
    OptimalWindow(startHour: 12, endHour: 14, color: .green),
    OptimalWindow(startHour: 18, endHour: 20, color: .green)
]

let nightOwlOptimalWindows = [
    OptimalWindow(startHour: 9, endHour: 11, color: .green),
    OptimalWindow(startHour: 14, endHour: 16, color: .green),
    OptimalWindow(startHour: 21, endHour: 23, color: .green)
]
```

---

## 🚀 Quick Start

### Step 1: Add Files to Your Xcode Project

1. Create a new group: `HealthTracking`
2. Add all `.swift` files from `/swift-export/`
3. Make sure to include:
   - `AnimatedAvatarView.swift` (existing)
   - All new Nurture Interface files

### Step 2: Update Your Root View

```swift
import SwiftUI

@main
struct YourApp: App {
    var body: some Scene {
        WindowGroup {
            HealthTrackingAppView()
        }
    }
}
```

### Step 3: Test with Mock Data

The app includes `HealthData.example` for testing:

```swift
let previewData = HealthData.example
```

### Step 4: Integrate with Backend

Replace mock data with your API calls (see Backend Integration Guide above).

---

## 📱 Features Implemented

### ✅ Dynamic Sky Habitat
- [x] Time-based sky gradients (6 states)
- [x] Animated stars at night
- [x] Floating clouds during day
- [x] Sun/Moon with animations
- [x] Smooth transitions

### ✅ HUD-Style Gauges
- [x] Circular progress indicators
- [x] Color-coded scores
- [x] Smooth animations
- [x] Blur backdrop

### ✅ Central Avatar
- [x] 2.5x scale (150x150 equivalent)
- [x] Speech bubble UI
- [x] Customize button
- [x] Energy/Circadian info bar

### ✅ FAB Timelines
- [x] 7 action types
- [x] Glowing optimal zones
- [x] Activity markers with icons
- [x] Real-time playhead
- [x] Optimal time badges

### ✅ Particle Effects
- [x] Energy transfer visualization
- [x] Color-matched particles
- [x] Smooth rise animation
- [x] Auto-cleanup

### ✅ Animations
- [x] Twinkle stars
- [x] Floating clouds
- [x] Pulse glow (optimal zones)
- [x] Pulse ring (optimal FABs)
- [x] Particle rise
- [x] Score transitions

---

## 🎯 Recommended Enhancements

### 1. **Haptic Feedback**
```swift
import CoreHaptics

func logAction(_ type: ActionType) {
    // Trigger haptic
    let generator = UIImpactFeedbackGenerator(style: .medium)
    generator.impactOccurred()
    
    // Log action...
}
```

### 2. **Local Notifications**
```swift
// Notify user when entering optimal window
func scheduleOptimalTimeNotification(for window: OptimalWindow, action: String) {
    let content = UNMutableNotificationContent()
    content.title = "Optimal Time!"
    content.body = "Now is a great time for \(action) 🌟"
    content.sound = .default
    
    // Schedule...
}
```

### 3. **HealthKit Integration**
```swift
import HealthKit

func syncWithHealthKit() {
    let healthStore = HKHealthStore()
    
    // Request authorization
    // Sync sleep, exercise, water data
}
```

### 4. **Widget Support**
Create a small widget showing:
- Energy score
- Current avatar state
- Next optimal window

### 5. **Watch App**
- Quick action logging
- Energy score complication
- Optimal time alerts

---

## 🐛 Troubleshooting

### Issue: Stars not animating
**Solution:** Ensure `generateStars()` is called in `.onAppear` of `DynamicSkyHabitatView`

### Issue: Particle effect not visible
**Solution:** Check that `triggerID` is actually changing (use `UUID()`)

### Issue: Timeline playhead not moving
**Solution:** Ensure `currentTime` is updated via Timer in ViewModel

### Issue: Gauges showing 0
**Solution:** Verify `healthData.metabolicScore` etc. are properly initialized

---

## 📝 Notes for Colleagues

### Performance Considerations
- Particle animations are lightweight (8 particles max per trigger)
- Timer updates every 60 seconds (not every second) to save battery
- Blur effects use native `UIVisualEffectView` for performance

### State Management
- Uses `@Published` properties for reactive updates
- Optimistic UI updates (update local state immediately, sync with backend)
- Timer automatically invalidated on deinit

### Testing
- All components have SwiftUI Previews
- Mock data available via `HealthData.example`
- Can test without backend integration

### Accessibility
- All interactive elements support VoiceOver
- Color contrast meets WCAG AA standards
- Dynamic Type supported (uses `.system` fonts)

---

## 📚 Additional Resources

- **Design Document**: See React implementation for detailed UX rationale
- **Animation Reference**: `/styles/globals.css` contains CSS animations that map to SwiftUI
- **Avatar System**: `AnimatedAvatarView.swift` for avatar customization

---

## 👥 Credits

**Design Concept**: "The Nurture Interface" - Digital Twin UI Strategy
**Implementation**: Swift/SwiftUI for iOS 16+
**Architecture**: MVVM with reactive updates

---

## 📄 License

MIT License - Feel free to use in your projects

---

**Questions?** 
Contact your team lead or check the main project documentation.

**Ready to build?** 🚀
Start with `HealthTrackingAppView.swift` and work your way through each component!
