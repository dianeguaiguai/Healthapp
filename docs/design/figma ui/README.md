# Health Tracker SwiftUI - Integration Guide

A gamified health tracking app with an interactive avatar character that provides first-person feedback on your health habits.

## 📱 Features

- **Interactive Avatar System**: Customizable avatar with 4 types (Blob, Cat, Robot, Human)
- **Three Pillar Health Tracking**:
  - 🔥 **Metabolic Pillar**: Glucose stability, meal timing, hydration
  - 🌙 **Circadian Pillar**: Sleep timing, light exposure, chronotype alignment
  - 🧠 **Neural Pillar**: Cognitive capacity, coffee timing, recovery practices
- **Seven Health Actions**: Water, Meals, Coffee, Exercise, Sleep, Light Exposure, Recovery
- **24-Hour Timeline Bars**: Visual representation with optimal time windows
- **Real-time Feedback**: Avatar mood changes based on your health metrics
- **Persistent Storage**: Data saves to UserDefaults and resets daily

## 📂 File Structure

```
swift-export/
├── HealthTracker.swift          # Main view and view model
├── Models.swift                 # Data models and store
├── AvatarView.swift            # Avatar section with pillars
├── AnimatedAvatarView.swift    # Avatar animations and types
├── FABSectionView.swift        # FAB buttons with timeline bars
├── PillarScores.swift          # Scoring calculations and logic
└── README.md                   # This file
```

## 🚀 Quick Start Integration

### Option 1: Add to Existing App

1. **Copy all Swift files** from `swift-export/` folder to your Xcode project
2. **Add to your ContentView or TabView**:

```swift
import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationView {
            HealthTrackerView()
        }
    }
}
```

### Option 2: New SwiftUI App

1. Create new SwiftUI project in Xcode
2. Replace `ContentView.swift` with:

```swift
import SwiftUI

@main
struct HealthTrackerApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationView {
                HealthTrackerView()
            }
        }
    }
}
```

3. Add all other Swift files to your project

## 🎨 Customization

### Avatar Configuration

Customize the avatar appearance:

```swift
var config = AvatarConfig(
    type: .human,              // .blob, .cat, .robot, .human
    skinTone: "#FFD4A3",       // Hex color
    hairColor: "#4A3728",      // Hex color
    hairStyle: .short          // .short, .long, .bald, .curly
)
```

**Note on Human Avatar Arms**: When implementing detailed arms/hands for the human avatar (as in the React version), position arms at `bottom-2` (shoulder level) rather than `top-1/2` (mid-body) to ensure anatomically correct positioning. Arms should start from the shoulder area, not the eye level.

### Adjust Pillar Scoring

Edit `PillarScores.swift` to modify scoring algorithms:

```swift
// Example: Adjust water requirement for metabolic score
let waterScore = min(Double(waterCount) / 10.0 * 30, 30)  // Changed from 8 to 10
```

### Optimal Time Windows

Modify optimal time windows in `FABSectionView.swift`:

```swift
private func getOptimalWindows(for type: ActionType) -> [(start: Double, end: Double)] {
    switch type {
    case .water:
        return [(6, 22)]  // Customize your hydration window
    case .meals:
        return [(7, 9), (12, 14), (19, 21)]  // Breakfast, lunch, dinner
    // ... more customizations
    }
}
```

## 🎯 Core Components

### 1. HealthData Model

```swift
struct HealthData: Codable {
    var water: [Int]         // 24-hour array
    var meals: [Int]         // 24-hour array
    var coffee: [Int]        // 24-hour array
    var exercise: [Int]      // 24-hour array
    var light: [Int]         // 24-hour array
    var recovery: [Int]      // 24-hour array
    var sleepDuration: Double?
    var isSleeping: Bool
    var lastUpdated: Date
}
```

### 2. Adding Custom Actions

To add a new health action:

1. **Update ActionType enum** in `HealthTracker.swift`:
```swift
enum ActionType: String, Codable {
    case water, meals, coffee, exercise, sleep, light, recovery, meditation  // Add here
    
    var emoji: String {
        switch self {
        case .meditation: return "🧘‍♀️"
        // ...
        }
    }
}
```

2. **Add to HealthData** in `Models.swift`:
```swift
struct HealthData: Codable {
    // ... existing properties
    var meditation: [Int]  // Add new array
}
```

3. **Add to HealthDataStore** in `Models.swift`:
```swift
func addMeditation(hour: Int) {
    guard hour >= 0 && hour < 24 else { return }
    data.meditation[hour] += 1
    save()
}
```

4. **Add FAB button** in `FABSectionView.swift`:
```swift
FABWithTimelineView(
    type: .meditation,
    healthData: healthData,
    currentTime: currentTime,
    onAction: onFABClick
)
```

### 3. Avatar Actions

Add custom avatar animations in `AnimatedAvatarView.swift`:

```swift
@ViewBuilder
private var actionOverlay: some View {
    switch action {
    case .meditation:
        Text("🧘‍♀️")
            .font(.title2)
            .offset(x: 25, y: -10)
    // ... other cases
    }
}
```

## 📊 Pillar Scoring System

### Metabolic Pillar (100 points)
- ✅ Meal timing: 40 points (15 breakfast + 15 lunch + 10 dinner)
- ✅ Hydration: 30 points (8 glasses target)
- ✅ Exercise: 30 points

### Circadian Pillar (100 points)
- ✅ Sleep duration: 50 points (7-9 hours optimal)
- ✅ Light exposure: 30 points (morning + afternoon)
- ✅ Meal timing: 20 points (no late meals)

### Neural Pillar (100 points)
- ✅ Coffee timing: 25 points (morning boost, avoid late caffeine)
- ✅ Recovery: 25 points (meditation, stretching)
- ✅ Bonuses: Hydration (10) + Exercise (15)

### Overall Energy Score
Average of all three pillars with color-coded feedback:
- 🟢 80-100: Excellent
- 🟡 60-79: Good
- 🟠 40-59: Fair
- 🔴 0-39: Needs improvement

## 🔧 Advanced Features

### Cloud Sync (Optional)

Replace UserDefaults with CloudKit:

```swift
// In HealthDataStore
import CloudKit

private let container = CKContainer.default()

func syncToCloud() async throws {
    let record = CKRecord(recordType: "HealthData")
    record["water"] = data.water as NSArray
    record["meals"] = data.meals as NSArray
    // ... set other fields
    
    try await container.publicCloudDatabase.save(record)
}
```

### HealthKit Integration

Add HealthKit for real health data:

```swift
import HealthKit

class HealthKitManager {
    let healthStore = HKHealthStore()
    
    func requestAuthorization() async throws {
        let types = Set([
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.quantityType(forIdentifier: .dietaryWater)!
        ])
        try await healthStore.requestAuthorization(toShare: types, read: types)
    }
    
    func fetchWaterIntake() async throws -> Double {
        let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater)!
        // ... fetch logic
    }
}
```

### Notifications

Add daily reminders:

```swift
import UserNotifications

class NotificationManager {
    static func scheduleWaterReminder() {
        let content = UNMutableNotificationContent()
        content.title = "Stay Hydrated! 💧"
        content.body = "I'm thirsty! Time for some water!"
        content.sound = .default
        
        var dateComponents = DateComponents()
        dateComponents.hour = 10
        dateComponents.minute = 0
        
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: dateComponents,
            repeats: true
        )
        
        let request = UNNotificationRequest(
            identifier: "waterReminder",
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request)
    }
}
```

## 🎭 Avatar Mood States

The avatar automatically changes mood based on health metrics:

- 😊 **Happy**: Good hydration (8+ glasses) + 3 meals
- 😐 **Neutral**: Baseline state
- 😢 **Sad**: Poor hydration (<2 glasses) + few meals
- 🥤 **Thirsty**: <4 glasses after noon
- 🍽️ **Hungry**: No meals after noon

## 🐛 Troubleshooting

### Data Not Persisting
Check UserDefaults permissions:
```swift
print(UserDefaults.standard.dictionaryRepresentation())
```

### Avatar Not Animating
Ensure state changes trigger view updates:
```swift
@State private var currentAction: AvatarAction = .idle {
    didSet {
        print("Action changed to: \(currentAction)")
    }
}
```

### Timeline Not Updating
Verify current hour calculation:
```swift
let hour = Calendar.current.component(.hour, from: Date())
print("Current hour: \(hour)")
```

## 📱 Minimum Requirements

- iOS 15.0+
- Xcode 13.0+
- Swift 5.5+
- SwiftUI 3.0+

## 🎨 UI/UX Notes

- Gradient background: Indigo → Purple → Pink
- Glass morphism: `.ultraThinMaterial` backdrop
- Smooth animations: Spring animations with custom dampening
- Accessibility: All buttons have semantic labels
- Dark mode: Automatically adapts

## 📝 License

This code is provided as-is for integration into your app. Feel free to modify and customize!

## 🙏 Credits

Converted from React/TypeScript gamified health tracker to native SwiftUI.

---

**Questions or issues?** Review the inline code comments for detailed explanations of each component.