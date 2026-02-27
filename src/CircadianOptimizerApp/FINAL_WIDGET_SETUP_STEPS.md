# Final Widget Setup Steps

## ✅ Current Status
- [x] Widget Extension target created in Xcode
- [x] Template `EnergyWidget.swift` replaced with our implementation
- [x] `Info.plist` configured for widget extension

## 🔧 Remaining Steps to Complete Setup

### 1. Add Missing Files to Widget Target

In Xcode, drag these files from our implementation into the `EnergyWidget` group:

**From `EnergyWidget/` folder, add to Xcode:**
- `EnergyWidgetEntry.swift`
- `EnergyWidgetProvider.swift`
- `WidgetDataManager.swift`

**How to add:**
1. In Finder, open `EnergyWidget/` folder
2. Drag `.swift` files into Xcode's `EnergyWidget` group
3. When prompted, ensure **Target Membership** = `EnergyWidget` only

### 2. Configure Target Membership for Shared Files

**For `WidgetDataManager.swift` in main app:**
1. In Xcode Project Navigator → `CircadianOptimizerApp` → `Services`
2. Click `WidgetDataManager.swift`
3. In **File Inspector** (right sidebar, press `⌘⌥1` if hidden)
4. **Target Membership** section:
   - ☑ **CircadianOptimizerApp** (should already be checked)
   - ☑ **EnergyWidget** (check this one)

### 3. Configure App Groups

**Main App Target:**
1. Select `CircadianOptimizerApp` target
2. **Signing & Capabilities** tab
3. Click **"+"** → Search "App Groups" → Add
4. In App Groups section, click **"+"**
5. Enter: `group.com.CircadianOptimizerApp.shared`

**Widget Extension Target:**
1. Select `EnergyWidget` target
2. **Signing & Capabilities** tab
3. Click **"+"** → Search "App Groups" → Add
4. In App Groups section, click **"+"**
5. Enter: `group.com.CircadianOptimizerApp.shared` (identical to main app)

### 4. Build and Test

1. **Select `EnergyWidget` scheme** (dropdown next to play button)
2. **Build**: `⌘B` (Cmd+B)
3. **Fix any errors** if they appear
4. **Run**: `⌘R` (Cmd+R) to install widget

### 5. Add Widget to Home Screen

1. **Long press** home screen
2. **Tap "+"** button (top left)
3. **Search** for your app name or scroll to find it
4. **Select "Energy Status"** widget
5. **Choose size**: Small or Medium
6. **Add Widget**

## 🔍 Expected Files in Widget Target

After adding files, your `EnergyWidget` group should contain:
```
EnergyWidget/
├── EnergyWidget.swift          ✅ (replaced with our implementation)
├── EnergyWidgetEntry.swift     📁 (add from folder)
├── EnergyWidgetProvider.swift  📁 (add from folder)
├── WidgetDataManager.swift     📁 (add from folder)
└── Info.plist                  ✅ (already configured)
```

## 🚀 Widget Should Display

**Small Widget:**
- Energy percentage circle (50pt)
- "Energy: XX%" or "Focus: [Title]" text

**Medium Widget:**
- Energy circle (60pt) with "Energy Now" label
- Energy percentage with color coding
- Focus block info (if active) with countdown
- Clean, professional layout

## 🔧 Troubleshooting

**Build Errors:**
- Check that all files are added to `EnergyWidget` target
- Verify `WidgetDataManager.swift` has both target memberships
- Ensure App Groups are identical between targets

**Widget Not Found:**
- Make sure you built the `EnergyWidget` scheme (not main app)
- Check that App Groups are configured on both targets
- Try restarting device/simulator

**Widget Crashes:**
- Verify App Group ID is identical: `group.com.CircadianOptimizerApp.shared`
- Check that widget target includes all required files

Once these steps are complete, the **"Energy Status"** widget should appear in your widget gallery and display your app's energy data!