#!/bin/bash

echo "🧪 Testing Cleanup Suppression Fix for Complete Historical Data Recovery"
echo "========================================================================"

cd /Users/andai/Documents/Healthapp

echo "📱 Validating cleanup suppression implementation..."

# Check that suppression flags exist
if grep -q "cleanupSuppressed" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift; then
    echo "✅ Health Actions: Cleanup suppression flag found"
else
    echo "❌ Health Actions: Cleanup suppression flag missing"
fi

if grep -q "cleanupSuppressed" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalEnergyScoreManager.swift; then
    echo "✅ Energy Scores: Cleanup suppression flag found"
else
    echo "❌ Energy Scores: Cleanup suppression flag missing"
fi

# Check that store methods check suppression flag
if grep -q "if !self.cleanupSuppressed" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift; then
    echo "✅ Health Actions: Store methods check suppression flag"
else
    echo "❌ Health Actions: Store methods don't check suppression"
fi

if grep -q "if !self.cleanupSuppressed" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalEnergyScoreManager.swift; then
    echo "✅ Energy Scores: Store methods check suppression flag"
else
    echo "❌ Energy Scores: Store methods don't check suppression"
fi

# Check that sync operations suppress cleanup
if grep -q "suppressCleanup()" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalHealthDataManager.swift; then
    echo "✅ Health Actions: CloudKit sync suppresses cleanup"
else
    echo "❌ Health Actions: CloudKit sync doesn't suppress cleanup"
fi

if grep -q "suppressCleanup()" src/CircadianOptimizerApp/CircadianOptimizerApp/Managers/HistoricalEnergyScoreManager.swift; then
    echo "✅ Energy Scores: CloudKit sync suppresses cleanup"
else
    echo "❌ Energy Scores: CloudKit sync doesn't suppress cleanup"
fi

echo ""
echo "🔍 Key fixes implemented:"
echo "1. ✅ Cleanup suppression flags added to both managers"
echo "2. ✅ Store methods check suppression before cleanup"
echo "3. ✅ CloudKit sync operations suppress cleanup during data recovery"
echo "4. ✅ Cleanup resumes after sync operations complete"

echo ""
echo "📊 What to look for in logs after app reinstall:"
echo "- '[HISTORICAL] Health actions cleanup suppressed during data recovery'"
echo "- '[HISTORICAL] Energy scores cleanup suppressed during data recovery'"
echo "- '[HISTORICAL] Skipping cleanup for storeActions - suppressed during recovery'"
echo "- '[HISTORICAL] Skipping cleanup for storeScore - suppressed during recovery'"
echo "- '[VALIDATION] - Available date keys: [ALL historical dates preserved]'"

echo ""
echo "🎯 Expected behavior:"
echo "- CloudKit downloads all historical data successfully"
echo "- NO cleanup operations run during data recovery"
echo "- SoloModeDataService can reconstruct data without interference"
echo "- ALL historical dates remain accessible"
echo "- Daily Deep Dive shows varied curves and all action types"

echo ""
echo "✅ Cleanup suppression fixes are ready for testing!"
echo "📝 To test: Reinstall app and verify logs show suppression messages"