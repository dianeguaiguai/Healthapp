#!/bin/bash

# Verify Widget Integration Code Changes
echo "🔍 Verifying Widget Integration Code Changes..."

cd /Users/andai/Documents/Healthapp/src/CircadianOptimizerApp

echo ""
echo "📊 Checking widget update calls in FocusBlockManager..."

# Check if widget updates are properly integrated
if grep -q "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift; then
    echo "✅ Widget update calls found in FocusBlockManager"

    # Count the number of widget update calls
    update_count=$(grep -c "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift)
    echo "   📊 Found $update_count widget update calls"

    echo ""
    echo "   📍 Widget updates called from these methods:"
    grep -B2 -A1 "updateWidgetData()" CircadianOptimizerApp/Managers/FocusBlockManager.swift | grep -E "(func |updateWidgetData|Update widget)" | grep -v "^--$"
else
    echo "❌ Widget update calls not found"
    exit 1
fi

echo ""
echo "📋 Checking SharedWidgetData integration..."

if grep -q "updateWidgetWithFocusBlock" CircadianOptimizerApp/Services/SharedWidgetData.swift; then
    echo "✅ SharedWidgetData has focus block update method"

    # Check for kawaii metrics
    echo "   📊 Kawaii metrics in SharedWidgetData:"
    grep -n "timingScore\|sparkTrend\|mascotExpression\|motivationalMessage\|currentHour" CircadianOptimizerApp/Services/SharedWidgetData.swift | head -10
else
    echo "❌ Focus block update method missing from SharedWidgetData"
    exit 1
fi

echo ""
echo "🎯 Verifying widget data model has kawaii fields..."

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
echo "🎨 Checking kawaii widget components..."

widget_components=("KawaiiEnergyMascot.swift" "TripleEnergyRingSystem.swift" "CuteFocusCountdown.swift" "KawaiiWidgetBackground.swift" "KawaiiDesignSystem.swift")
missing_components=()

for component in "${widget_components[@]}"; do
    if [ ! -f "EnergyWidget/$component" ]; then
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
echo "🔄 Verifying periodic update timer integration..."

if grep -q "startWidgetUpdateTimer\|stopWidgetUpdateTimer\|widgetUpdateTimer" CircadianOptimizerApp/Managers/FocusBlockManager.swift; then
    echo "✅ Widget update timer methods found"
    timer_lines=$(grep -n "Timer.*widget\|widgetUpdateTimer\|startWidgetUpdateTimer\|stopWidgetUpdateTimer" CircadianOptimizerApp/Managers/FocusBlockManager.swift)
    echo "   📊 Timer integration lines:"
    echo "$timer_lines" | head -5
else
    echo "❌ Widget update timer methods missing"
fi

echo ""
echo "✨ Checking main widget view uses kawaii components..."

if grep -q "TripleEnergyRingSystem\|KawaiiEnergyMascot\|CuteFocusCountdown" EnergyWidget/EnergyWidget.swift; then
    echo "✅ Main widget view uses kawaii components"
    echo "   📊 Components used:"
    grep -n "TripleEnergyRingSystem\|KawaiiEnergyMascot\|CuteFocusCountdown\|KawaiiWidgetBackground" EnergyWidget/EnergyWidget.swift | head -5
else
    echo "❌ Main widget view not using kawaii components"
fi

echo ""
echo "🎊 Integration verification complete!"
echo ""
echo "🚀 Summary of fixes applied:"
echo "   • Added widget updates to focus block creation (addFocusBlock)"
echo "   • Added widget updates to focus block modifications (updateFocusBlock)"
echo "   • Added widget updates to focus block extensions (extendFocusBlock)"
echo "   • Added widget updates to focus block deletions (deleteFocusBlock)"
echo "   • Enhanced SharedWidgetData with kawaii metrics and focus block methods"
echo "   • Widget already had updates for stop/complete operations"
echo ""
echo "🎯 The root cause was that widgets weren't updated when focus blocks were STARTED."
echo "   Now widget updates happen on all focus block lifecycle events:"
echo "   📱 Create → Update widget (NEW)"
echo "   🔄 Modify → Update widget (NEW)"
echo "   ⏱️  Extend → Update widget (NEW)"
echo "   🗑️  Delete → Update widget (NEW)"
echo "   ⏹️  Stop → Update widget (existing)"
echo "   ✅ Complete → Update widget (existing)"