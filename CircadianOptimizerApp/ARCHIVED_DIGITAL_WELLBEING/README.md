# Archived: Digital Wellbeing Features

This directory contains all digital wellbeing features that have been removed from the active codebase.

## Archive Date
December 2024

## Reason for Archive
Based on the analysis in `IOS_SHORTCUTS_FAILURE_ANALYSIS.md`, the iOS Shortcuts automation approach for automatic app intervention was determined to be fundamentally incompatible with iOS security architecture. The feature has been archived pending future implementation using Screen Time API (Family Controls framework).

## Archived Components

### Core Managers
- `Managers/InterventionHandler.swift` - Main intervention handling logic
- `Shared/SharedFocusBlockDetector.swift` - Shared focus block detection for extension

### iOS Shortcuts Extension
- `ShortcutsExtension/CircadianOptimizerShortcuts/` - Entire iOS Shortcuts extension target
  - `SmartInterventionIntent.swift` - App Intent for intervention detection
  - `CircadianOptimizerShortcutsProvider.swift` - Shortcuts provider
  - `CircadianOptimizerShortcutsExtension.swift` - Extension entry point
  - `SharedFocusBlockDetector.swift` - Extension-side focus block detector
  - All other extension files

### Views
- `Views/InterventionView.swift` - Main intervention UI
- `Views/DigitalWellbeingSettingsView.swift` - Settings UI for digital wellbeing
- `Views/DigitalWellbeingCard.swift` - Coach card for digital wellbeing
- `Views/DigitalWellbeingProfileCard.swift` - Profile card component
- `Views/ShortcutsSetupInstructionsView.swift` - Setup instructions
- `Views/ShortcutsSetupPromptView.swift` - Setup prompt
- `Views/SmartAlertsSetupInterface.swift` - Unified setup interface
- `Views/DigitalHabitsStepView.swift` - Onboarding step

### Services
- `Services/InterventionShortcutGenerator.swift` - Shortcut generation service
- `Services/InterventionAnalytics.swift` - Analytics service

## Removed from Active Codebase

### Code References Removed
1. **MainAppView.swift**
   - Removed intervention handler initialization
   - Removed intervention request checking
   - Removed intervention UI overlays and sheets
   - Removed shortcuts setup prompt

2. **CircadianOptimizerAppApp.swift**
   - Removed URL scheme handling for intervention shortcuts

3. **UserPreferencesManager.swift**
   - Removed `distractingApps` property
   - Removed `shortcutsSetupDeclined` property
   - Removed related UserDefaults keys

4. **SettingsModal.swift**
   - Removed Digital Wellbeing settings row
   - Removed setup sheet
   - Removed status helper functions

5. **DistractionManager.swift**
   - Removed `logWellbeingIntervention()` method

6. **OnboardingFlowView.swift**
   - Removed `digitalHabits` case handling (auto-advances past it)

## Future Implementation

If digital wellbeing features are to be re-implemented, they should use:

1. **Screen Time API (Family Controls Framework)**
   - Requires Apple entitlement approval (3-5 weeks)
   - Official iOS framework for app restrictions
   - Can intercept app launches before completion
   - Prevents infinite loops by design

2. **Architecture Changes Needed**
   - New extension target for Family Controls
   - Managed Settings framework integration
   - Significant code restructuring

## Notes

- The `.wellbeing` source in `DistractionSource` enum is kept for backwards compatibility with existing data
- The `digitalHabits` case in `OnboardingStep` enum is kept but auto-advances to prevent breaking existing onboarding flows
- All archived files preserve their original structure and can be restored if needed

