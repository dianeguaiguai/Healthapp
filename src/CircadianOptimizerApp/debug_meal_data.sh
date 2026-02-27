#!/bin/bash

echo "🔍 Debug: Checking meal data sources for historical energy calculation issues"
echo "==========================================================================="

# This script helps debug the meal data issue by searching for relevant log patterns
# Run this while looking at your app logs

echo ""
echo "1. Key log patterns to look for in your app console:"
echo "   - Auto-logging: [AUTO_LOG]"
echo "   - Meal recording: [MEAL_TRACKING]"
echo "   - Historical calc: [HISTORICAL]"
echo "   - Scientific calc: [SCIENTIFIC]"
echo ""

echo "2. In Xcode Console, filter by these categories:"
echo "   - category:energy"
echo "   - category:health"
echo ""

echo "3. Expected sequence after onboarding:"
echo "   a) [AUTO_LOG] ✅ Auto-logged activities on first day: [meal, coffee, hydration]"
echo "   b) [MEAL_TRACKING] 📊 Updated todaysMeals array. Total meals today: 3"
echo "   c) [HISTORICAL] Calculating historical score for hour X with auto-logged data: 3 total meals"
echo "   d) [SCIENTIFIC] 🍽️ METABOLIC INPUT: 1 meal(s) affecting target time"
echo ""

echo "4. Debug steps:"
echo "   Step 1: Clear historical scores in Debug Menu"
echo "   Step 2: Check current meal count in console"
echo "   Step 3: Trigger energy chart refresh"
echo "   Step 4: Look for [HISTORICAL] logs with meal counts"
echo ""

echo "5. Common issues to check:"
echo "   - Are auto-logged meals showing up in [MEAL_TRACKING] logs?"
echo "   - Do [HISTORICAL] logs show meal count > 0?"
echo "   - Do [SCIENTIFIC] logs show 'No meals found' or actual meal processing?"
echo "   - Is timing correct (auto-log before historical calculation)?"
echo ""

echo "Run this in your app to check meal data:"
echo "Print in Console: MealTrackingManager.shared.todaysMeals.count"
echo "Print in Console: CoffeeManager.shared.coffeeLogs.count"
echo "Print in Console: HydrationManager.shared.hydrationLogs"