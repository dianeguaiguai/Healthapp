# Archived TCM Components

## Purpose
This directory contains Traditional Chinese Medicine (TCM) energy system components that were archived during Phase 2 of the energy system migration to Scientific-only approach.

## Archived Date
December 3, 2025

## Reason for Archival
- Phase 1: Successfully migrated to Scientific energy system as the only production system
- Phase 2: Archived legacy TCM UI components that are no longer used in production
- TCM system still exists as emergency fallback but UI components removed from active codebase

## Archived Components

### 1. TCMEnergyClock.swift
- **Purpose**: Traditional Chinese Medicine energy clock visualization
- **Last Used**: TCMView.swift and EnergyClockDetailSheet.swift
- **Status**: Replaced by Scientific energy system displays

### 2. TCMClockComponents.swift
- **Purpose**: Supporting components for TCM energy clock
- **Dependencies**: Used only by TCMEnergyClock.swift
- **Status**: No longer needed after TCMEnergyClock archival

### 3. EnergyScoringEngine+Scientific.swift
- **Purpose**: Extension file containing scientific calculation method
- **Last Used**: EnergyScoringEngine.swift via extension
- **Status**: Method inlined into main EnergyScoringEngine.swift, extension no longer needed

## Restoration Instructions
If these components need to be restored:
1. Copy files back to their original locations in `/Shared/` and `/Views/Coach/`
2. Uncomment the usage in `TCMView.swift` and `EnergyClockDetailSheet.swift`
3. Re-add environment object injection if needed

## Migration Notes
- All energy calculations now use Scientific interference model
- UI components show percentage-based scores with box approach (symbols for extremes)
- Historical energy data automatically migrated to Scientific method
- No functionality loss - Scientific system provides equivalent visualization