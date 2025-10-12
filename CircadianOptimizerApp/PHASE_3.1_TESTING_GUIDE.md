# Phase 3.1 Migration - Testing Guide
## EditFocusBlockView → ConflictDetectionService

**Migration Date**: 2025-10-12
**Risk Level**: 🟢 LOW
**Files Changed**: 1 file, 1 method
**Build Status**: ✅ SUCCEEDED

---

## What Changed

**File**: `/CircadianOptimizerApp/Views/Schedule/EditFocusBlockView.swift`

**Changed Method**: `hasConflict` computed property (lines 121-138)

**Before**:
```swift
private var hasConflict: Bool {
    let durationSeconds = TimeInterval(durationMinutes * 60)
    return focusBlockManager.hasConflict(startTime: startDate, duration: durationSeconds, excludingId: block.id)
}
```

**After**:
```swift
private var hasConflict: Bool {
    let durationSeconds = TimeInterval(durationMinutes * 60)

    // Create service instance with required managers
    let conflictService = ConflictDetectionService(
        focusBlockManager: focusBlockManager,
        calendarManager: CalendarManager.shared
    )

    // Use service for conflict detection
    return conflictService.hasConflict(
        startTime: startDate,
        duration: durationSeconds,
        excludingBlockId: block.id,
        excludingEventIds: Set()
    )
}
```

**Impact**:
- Now uses centralized ConflictDetectionService
- Same behavior, cleaner architecture
- Single source of truth for conflict detection

---

## Manual Testing Checklist

### Prerequisites
- [ ] Build succeeded (✅ already verified)
- [ ] App launches without crashes
- [ ] At least 2 existing focus blocks in schedule

### Test Case 1: Edit Without Conflict (Happy Path)
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on any existing focus block
4. In Edit screen, change duration to +15 minutes (no conflict)
5. Verify NO warning appears
6. Tap "Save Changes"
7. Verify block updates successfully

**Expected Result**: ✅ No conflict warning, save works

---

### Test Case 2: Edit With Conflict (Error Path)
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on a focus block that has another block after it
4. In Edit screen, change duration to overlap the next block
5. Verify warning appears: "⚠️ This time overlaps another focus block."
6. Verify "Save Changes" button is DISABLED (grayed out)
7. Try to tap "Save Changes" (should not work)
8. Change duration back to non-conflicting time
9. Verify warning disappears
10. Verify "Save Changes" button is ENABLED
11. Tap "Save Changes"
12. Verify block updates successfully

**Expected Result**: ✅ Conflict warning shows/hides correctly, button disables/enables

---

### Test Case 3: Edit Start Time With Conflict
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on any focus block
4. In Edit screen, change the start time to overlap an existing block
5. Verify warning appears
6. Verify "Save Changes" button is DISABLED
7. Tap "Cancel"
8. Verify returns to schedule without changes

**Expected Result**: ✅ Start time conflicts detected, cancel works

---

### Test Case 4: Edit Type Only (No Conflict)
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on any focus block
4. In Edit screen, change only the Type (e.g., Deep Work → Recovery)
5. Keep start time and duration the same
6. Verify NO warning appears
7. Tap "Save Changes"
8. Verify block type updates successfully

**Expected Result**: ✅ Type change works without conflict issues

---

### Test Case 5: Delete Focus Block
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on any focus block
4. In Edit screen, tap "Delete" button (red)
5. Verify focus block is deleted from schedule
6. Verify Edit screen closes automatically

**Expected Result**: ✅ Delete works correctly

---

### Test Case 6: Edge Case - Edit Last Block of Day
**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on the last focus block of the day (no block after it)
4. In Edit screen, change duration to +60 minutes
5. Verify NO warning appears (no block to conflict with)
6. Tap "Save Changes"
7. Verify block updates successfully

**Expected Result**: ✅ No false positive conflicts

---

### Test Case 7: Calendar Event Conflict
**Setup**: Ensure you have a calendar event in your calendar

**Steps**:
1. Open the app
2. Go to Schedule tab
3. Tap on any focus block
4. In Edit screen, change start time to overlap a calendar event
5. Verify warning appears (if calendar permission granted)
6. Verify "Save Changes" button is DISABLED

**Expected Result**: ✅ Calendar conflicts also detected

**Note**: If calendar permission is denied, this test will not show a warning (expected behavior)

---

## Validation Criteria

### Must Pass (Critical)
- [ ] Test Case 1: Edit without conflict works
- [ ] Test Case 2: Conflict warning shows and blocks save
- [ ] Test Case 3: Start time conflicts detected
- [ ] No crashes during any test
- [ ] Build succeeded

### Should Pass (Important)
- [ ] Test Case 4: Type-only edits work
- [ ] Test Case 5: Delete works
- [ ] Test Case 6: No false positives
- [ ] Test Case 7: Calendar conflicts detected (if permission granted)

### Performance Check
- [ ] Edit screen opens quickly (<1 second)
- [ ] Conflict check is instant (no lag when changing duration)
- [ ] No console errors or warnings

---

## Rollback Procedure

**If any test fails**:

1. Check console logs for errors
2. Document the specific failure
3. Rollback changes:

```bash
# See the last commit
git log -1

# Revert the commit
git revert HEAD

# Push the revert
git push
```

4. Report the issue with:
   - Which test case failed
   - What was expected
   - What actually happened
   - Any console error messages

---

## Success Metrics

**Phase 3.1 is successful if**:
- ✅ All critical tests pass
- ✅ No regressions in edit functionality
- ✅ No crashes or console errors
- ✅ Performance is same or better

**If successful, proceed to**: Phase 3.2 (UnifiedSuggestionEngine migration)

**If issues found**:
- Document issues
- Decide: Fix forward or rollback
- Do NOT proceed to Phase 3.2 until resolved

---

## Notes

- **Risk Level**: LOW - Only 1 file, 1 method changed
- **User Impact**: None (behavior unchanged)
- **Blast Radius**: Isolated to EditFocusBlockView only
- **Rollback Time**: ~2 minutes (single git revert)
- **Dependencies**: None (leaf node in dependency graph)

---

## Comparison with Old Behavior

Both implementations:
- ✅ Check focus block conflicts
- ✅ Check calendar event conflicts
- ✅ Exclude the current block being edited
- ✅ Use actualEndTime for stopped blocks
- ✅ Handle completed blocks correctly

**Difference**:
- Old: Direct call to FocusBlockManager
- New: Centralized service layer
- **Result**: Same behavior, better architecture

---

## Next Steps After Testing

1. ✅ Complete all test cases
2. ✅ Verify no issues found
3. ✅ Commit and push changes
4. ⏸️ **CHECKPOINT**: Monitor for 24 hours (optional but recommended)
5. 📋 Review results before starting Phase 3.2

---

**Testing Completed By**: _____________
**Date**: _____________
**All Tests Passed**: ⬜ YES  ⬜ NO
**Issues Found**: _____________
**Ready for Phase 3.2**: ⬜ YES  ⬜ NO

---

## Questions or Issues?

- Review: `/Services/README.md` for service documentation
- Check: `/Services/ConflictDetectionService.swift` for implementation
- Rollback: Follow procedure above
- Contact: Review Phase 3 migration plan for support
