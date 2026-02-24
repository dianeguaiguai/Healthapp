# Energy Scoring System Files

This folder contains copies of all relevant files for the Energy Scoring System.

## Important Notes

- **Original files are NOT moved or deleted** - they remain in their original locations
- These are **copies** for documentation and reference purposes
- File structure mirrors the original project structure

## File Organization

### Managers/
- `EnergyScoringEngine.swift` - Main energy scoring engine (2,179 lines)
- `HistoricalEnergyScoreManager.swift` - Historical score storage
- `EnergyDataManager.swift` - Energy profile data management
- `EnergyAnalyticsManager.swift` - Energy analytics

### Models/
- `EnergyCalculationModels.swift` - Core calculation models (250 lines)
- `EnergyModels.swift` - Energy data models
- `EnergyDataModels.swift` - Additional energy structures
- `EnergyDataSource.swift` - Data source protocols

### Services/
- `EnergyModifierCalculators.swift` - Modifier calculations (292 lines)
- `TimeDecayCalculators.swift` - Time decay calculations (467 lines)
- `OnboardingBaselineEnergyGenerator.swift` - Baseline generation (879 lines)
- `OnboardingHealthDataGenerator.swift` - Onboarding data generation

### Utils/
- `TCMEnergyCalculator.swift` - TCM base score calculation
- `ContextEnergyModifier.swift` - Context-aware modifications
- `EnergyHelpers.swift` - Helper functions
- `EnergyColorSystem.swift` - Color mapping

### Core/
- `PerformanceOptimizedUnifiedEnergyService.swift` - Performance wrapper
- `DecayOnRenderEnergyCalculator.swift` - Render-time calculations

### Views/
- `Home/Components/` - UI components for energy display
- `Onboarding/` - Onboarding energy comparison chart

## Original File Locations

All original files remain in:
- `CircadianOptimizerApp/CircadianOptimizerApp/Managers/`
- `CircadianOptimizerApp/CircadianOptimizerApp/Models/`
- `CircadianOptimizerApp/CircadianOptimizerApp/Services/`
- `CircadianOptimizerApp/CircadianOptimizerApp/Utils/`
- `CircadianOptimizerApp/CircadianOptimizerApp/Core/`
- `CircadianOptimizerApp/CircadianOptimizerApp/Views/`

## Documentation

See `ENERGY_SCORING_SYSTEM_DOCUMENTATION.md` for complete system documentation.

## Last Updated

Sat Nov 29 09:25:36 CET 2025
