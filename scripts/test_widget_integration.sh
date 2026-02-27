#!/bin/bash

# Test Widget Integration with Focus Blocks
echo "🧪 Testing Widget Integration with Focus Blocks..."

cd /Users/andai/Documents/Healthapp/src/CircadianOptimizerApp

echo ""
echo "📱 Building app to verify widget integration..."

# Clean and build the app
xcodebuild clean -project CircadianOptimizerApp.xcodeproj -scheme CircadianOptimizerApp &>/dev/null

if xcodebuild build -project CircadianOptimizerApp.xcodeproj -scheme CircadianOptimizerApp &>/dev/null; then
    echo "✅ App builds successfully with widget integration"
else
    echo "❌ Build failed - checking for errors..."
    xcodebuild build -project CircadianOptimizerApp.xcodeproj -scheme CircadianOptimizerApp 2>&1 | tail -20
    exit 1
fi

echo ""
echo "🔍 Verifying widget update calls in FocusBlockManager..."

# Check if widget updates are properly integrated
if grep -q "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift; then
    echo "✅ Widget update calls found in FocusBlockManager"

    # Count the number of widget update calls
    update_count=$(grep -c "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift)
    echo "   📊 Found $update_count widget update calls"

    # List where they are called
    echo "   📍 Widget updates called from:"
    grep -n "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift | head -10
else
    echo "❌ Widget update calls not found"
    exit 1
fi

echo ""
echo "📋 Checking SharedWidgetData integration..."

if grep -q "updateWidgetWithFocusBlock" CircadianOptimizerApp/Services/SharedWidgetData.swift; then
    echo "✅ SharedWidgetData has focus block update method"
else
    echo "❌ Focus block update method missing from SharedWidgetData"
    exit 1
fi

echo ""
echo "🎯 Testing widget data model compatibility..."

# Check if the widget data model includes all kawaii metrics
required_fields=("timingScore" "sparkTrend" "mascotExpression" "motivationalMessage" "currentHour")
missing_fields=()

for field in "${required_fields[@]}"; do
    if ! grep -q "$field" CircadianOptimizerApp/Services/SharedWidgetData.swift; then
        missing_fields+=("$field")
    fi
done

if [ ${#missing_fields[@]} -eq 0 ]; then
    echo "✅ All required kawaii metrics present in widget data model"
else
    echo "❌ Missing kawaii metrics: ${missing_fields[*]}"
    exit 1
fi

echo ""
echo "🎨 Verifying kawaii widget components..."

widget_components=("KawaiiEnergyMascot" "TripleEnergyRingSystem" "CuteFocusCountdown" "KawaiiWidgetBackground")
missing_components=()

for component in "${widget_components[@]}"; do
    if [ ! -f "EnergyWidget/${component}.swift" ]; then
        missing_components+=("$component")
    fi
done

if [ ${#missing_components[@]} -eq 0 ]; then
    echo "✅ All kawaii widget components present"
else
    echo "❌ Missing widget components: ${missing_components[*]}"
    exit 1
fi

echo ""
echo "🚀 Testing widget build specifically..."

if xcodebuild build -project CircadianOptimizerApp.xcodeproj -scheme EnergyWidget &>/dev/null; then
    echo "✅ Widget extension builds successfully"
else
    echo "❌ Widget build failed - checking errors..."
    xcodebuild build -project CircadianOptimizerApp.xcodeproj -scheme EnergyWidget 2>&1 | tail -15
    exit 1
fi

echo ""
echo "🎊 All tests passed! Widget integration is ready."
echo ""
echo "📝 Next steps to test the integration:"
echo "   1. Run the app on device/simulator"
echo "   2. Create a new focus block (should immediately update widget)"
echo "   3. Add widget to home screen to see live data"
echo "   4. Verify widget shows active focus session with countdown"
echo "   5. Check that widget shows 'Rest time! 🌙' when no active session"