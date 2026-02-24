# Testing Onboarding with Scientific Energy System

## Quick Start

### Option 1: Using Debug Menu (Recommended)

1. **Open Debug Menu** (accessible from Profile or Settings)
2. **Enable Scientific System**:
   - Toggle "🔬 Use Scientific Energy System" to **ON**
   - Status should show "🔬 Scientific" in green
3. **Reset Onboarding**:
   - Click "🔄 Reset Onboarding" button
   - Or use "🧪 Test Onboarding with Scientific System" (does both steps)
4. **Restart the App**:
   - Force quit and reopen the app
   - Onboarding flow will start automatically
5. **Complete Onboarding**:
   - Go through all onboarding steps
   - When you reach the final "Health Insights" page, baseline generation will use scientific system
6. **Check Logs**:
   - Look for `🔬 [SCIENTIFIC] Using scientific interference model` in logs
   - Look for `🔬 [SCIENTIFIC]` prefix in energy calculation logs

### Option 2: Manual Setup

1. **Enable Feature Flag** (before starting onboarding):
   ```swift
   // In Debug Menu or via code:
   UserDefaults.standard.set(true, forKey: "useScientificEnergySystem")
   ```

2. **Reset Onboarding State**:
   ```swift
   UserPreferencesManager.shared.hasCompletedOnboarding = false
   UserPreferencesManager.shared.isFirstTime = true
   UserPreferencesManager.shared.currentStep = 0
   ```

3. **Restart App** and complete onboarding

## What to Look For

### During Baseline Generation

**Scientific System (Enabled)**:
```
🔬 [SCIENTIFIC] Using scientific interference model
🔬 [SCIENTIFIC] Starting calculation for hour X, mode: historical
🔬 [SCIENTIFIC] 📊 TCM Base: X.XX
🔬 [SCIENTIFIC] 📊 Sleep Pressure: X.XX
🔬 [SCIENTIFIC] 📊 Caffeine Blockade: X.XX
🔬 [SCIENTIFIC] 📊 Metabolic Fuel: X.XX
🔬 [SCIENTIFIC] 📊 Dopamine Multiplier: X.XX
```

**Old System (Disabled)**:
```
🎯 [TCM_MODIFIERS] Starting calculation for hour X, mode: historical
🎯 [TCM_MODIFIERS] 📊 TCM Base: X.XX
🎯 [TCM_MODIFIERS] 📊 Metabolic modifiers: meal=X.XX, ...
🎯 [TCM_MODIFIERS] 📊 Neural modifiers: coffee=X.XX, ...
```

### In Energy Comparison Chart

The `OnboardingEnergyComparisonChart` will show:
- **Baseline scores** (your current patterns) - calculated with scientific system if enabled
- **Optimal scores** (with health actions) - also calculated with scientific system if enabled

### Expected Differences

**Scientific System**:
- Coffee doesn't add energy directly - it blocks sleep pressure
- Sleep pressure subtracts from drive (not just a penalty)
- Metabolic constraints multiply energy (not just add/subtract)
- More realistic energy curves throughout the day

**Old System**:
- Coffee adds energy directly
- Sleep debt is a penalty
- Modifiers are additive

## Verification Steps

1. **Before Onboarding**:
   - [ ] Scientific system toggle is ON in debug menu
   - [ ] Status shows "🔬 Scientific" in green

2. **During Onboarding**:
   - [ ] Complete all steps normally
   - [ ] On final "Health Insights" page, baseline generation runs
   - [ ] Check logs for `🔬 [SCIENTIFIC]` messages

3. **After Onboarding**:
   - [ ] Check energy comparison chart shows baseline vs optimal
   - [ ] Verify scores look realistic (not too high/low)
   - [ ] Check HomeView energy score uses scientific system

4. **Compare Results**:
   - [ ] Reset onboarding again
   - [ ] Disable scientific system
   - [ ] Complete onboarding again
   - [ ] Compare baseline scores between old and new systems

## Troubleshooting

### Scientific System Not Used During Onboarding

**Problem**: Logs show `🎯 [TCM_MODIFIERS]` instead of `🔬 [SCIENTIFIC]`

**Solution**:
1. Check feature flag is set: `UserDefaults.standard.bool(forKey: "useScientificEnergySystem")` should be `true`
2. Ensure flag is set **before** baseline generation starts
3. The flag is checked at the start of `calculateEnergyScoreWithModifiers()`

### Onboarding Doesn't Reset

**Problem**: App still shows MainAppView after reset

**Solution**:
1. Force quit the app completely
2. Reopen the app
3. `ContentView` checks `isFirstTime` on launch

### Baseline Scores Look Wrong

**Problem**: Scores are 0, NaN, or unrealistic

**Solution**:
1. Check logs for errors
2. Verify temporary data is being generated correctly
3. Check that `onboardingData` is passed to `generateBaselineEnergyProfileTCM()`
4. Verify health habits data is saved in UserDefaults

## Advanced Testing

### Test Both Systems Side-by-Side

1. **Generate Baseline with Old System**:
   - Disable scientific system
   - Complete onboarding
   - Note baseline scores

2. **Generate Baseline with Scientific System**:
   - Enable scientific system
   - Reset onboarding
   - Complete onboarding again
   - Compare scores

3. **Analyze Differences**:
   - Look for differences in:
     - Morning energy (should be similar - TCM base)
     - Afternoon energy (scientific may show more pressure impact)
     - Evening energy (scientific may show more realistic decline)

### Test with Different Health Patterns

1. **High Coffee User**:
   - Set first coffee time early (8 AM)
   - Enable afternoon coffee
   - Compare: Scientific should show blockade, old system shows boost

2. **Poor Sleep**:
   - Set late sleep time
   - Compare: Scientific should show higher pressure, old system shows penalty

3. **Good Habits**:
   - Set optimal meal times
   - Enable post-meal movement
   - Compare: Both should show benefits, but scientific may be more nuanced

## Log Analysis

### Key Log Patterns

**Scientific System Working**:
```
🔬 [SCIENTIFIC] Using scientific interference model
🔬 [SCIENTIFIC] Starting calculation for hour 9, mode: historical
🔬 [SCIENTIFIC] 📊 TCM Base: 5.50
🔬 [SCIENTIFIC] 📊 Sleep Pressure: 0.15
🔬 [SCIENTIFIC] 📊 Caffeine Blockade: 0.30
🔬 [SCIENTIFIC] 📊 Net Pressure: 0.11
🔬 [SCIENTIFIC] 📊 Metabolic Fuel: 0.95
🔬 [SCIENTIFIC] 📊 Dopamine Multiplier: 1.05
```

**Old System (Fallback)**:
```
🎯 [TCM_MODIFIERS] Starting calculation for hour 9, mode: historical
🎯 [TCM_MODIFIERS] 📊 TCM Base: 5.50
🎯 [TCM_MODIFIERS] 📊 Metabolic modifiers: meal=-0.12, postMeal=0.04, hydration=0.02
🎯 [TCM_MODIFIERS] 📊 Neural modifiers: coffee=0.06, exercise=0.00
```

## Success Criteria

✅ **Onboarding Test Successful If**:
1. Scientific system logs appear during baseline generation
2. Baseline scores are generated (24 hours)
3. Optimal scores are generated (24 hours)
4. Energy comparison chart displays both profiles
5. Scores are in valid range (0.5-6.0)
6. No crashes or errors in logs

## Next Steps After Testing

1. **Compare Results**: Document differences between old and new systems
2. **User Feedback**: If possible, get user feedback on which feels more accurate
3. **Performance**: Check if scientific system is slower (should be minimal)
4. **Edge Cases**: Test with extreme scenarios (no sleep, lots of coffee, etc.)

## Quick Reference

**Debug Menu Location**: Profile → Settings → Debug Menu (or via navigation)

**Feature Flag Key**: `"useScientificEnergySystem"`

**Onboarding State Keys**:
- `"hasCompletedOnboarding"`
- `"isFirstTime"`
- `"currentStep"`
- `"onboardingHealthHabits.v1"`

**Log Prefixes**:
- Scientific: `🔬 [SCIENTIFIC]`
- Old System: `🎯 [TCM_MODIFIERS]`
- Baseline: `[BASELINE_ENERGY]`


