#!/bin/bash

# Verify Method Names in Energy Services
echo "🔍 Verifying method names used in FocusBlockManager..."

cd /Users/andai/Documents/Healthapp/src/CircadianOptimizerApp

echo ""
echo "📊 Checking EnergyScoringEngine methods used in FocusBlockManager..."

# Check what methods are called on energyScoringEngine in FocusBlockManager
echo "Methods called on energyScoringEngine:"
grep -n "energyEngine\." CircadianOptimizerApp/Managers/FocusBlockManager.swift

echo ""
echo "📊 Checking EnergyDataManager methods used in FocusBlockManager..."

# Check what methods are called on energyProfileManager in FocusBlockManager
echo "Methods called on energyProfileManager:"
grep -n "energyManager\." CircadianOptimizerApp/Managers/FocusBlockManager.swift

echo ""
echo "📚 Available methods in EnergyScoringEngine:"
grep -n "func.*EnergyScore" CircadianOptimizerApp/Managers/EnergyScoringEngine.swift | head -10

echo ""
echo "📚 Available methods in EnergyDataManager:"
grep -n "func.*EnergyScore" CircadianOptimizerApp/Managers/EnergyDataManager.swift | head -10

echo ""
echo "✅ Method verification complete!"