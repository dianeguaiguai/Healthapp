# 🧪 Manual Testing Checklist - Services Refactor

**Date**: January 15, 2025  
**Version**: Phase 4 Complete  
**Status**: Ready for Production Testing

---

## 📋 Pre-Testing Setup

### Environment Requirements
- [ ] iOS Simulator or Physical Device
- [ ] Calendar app with test events
- [ ] Focus blocks with various energy levels
- [ ] Different wake/sleep schedules configured

### Test Data Setup
- [ ] Create 3-5 test focus blocks with different times
- [ ] Add 2-3 calendar events that overlap with focus block times
- [ ] Set up different energy levels (1-6) for completed blocks
- [ ] Configure wake time (7 AM) and sleep time (11 PM)

---

## 🎯 Core Functionality Tests

### 1. Focus Block Creation Flow

#### 1.1 HomeView Suggestions
- [ ] **Test**: Tap "Suggest My Next Focus" button
- [ ] **Expected**: Shows 8 activity suggestions with energy scores
- [ ] **Verify**: Energy scores are consistent (not hardcoded 100%)
- [ ] **Verify**: No conflicts with existing blocks
- [ ] **Verify**: Suggestions update when active block completes

#### 1.2 ScheduleView "Find Time"
- [ ] **Test**: Tap "Find Time" button in ScheduleView
- [ ] **Expected**: Shows available time slots
- [ ] **Verify**: Next available slot is calculated correctly
- [ ] **Verify**: Conflicts are properly detected and excluded
- [ ] **Verify**: Time slots respect wake/sleep windows

#### 1.3 Smart Focus Block Creator
- [ ] **Test**: Create focus block from suggestion
- [ ] **Expected**: No self-conflict errors
- [ ] **Verify**: Energy scores match between suggestion and creation
- [ ] **Verify**: Context updates after block creation
- [ ] **Verify**: Calendar sync works (if enabled)

### 2. Conflict Detection

#### 2.1 Focus Block Conflicts
- [ ] **Test**: Try to create block overlapping existing focus block
- [ ] **Expected**: Shows conflict error with resolution suggestions
- [ ] **Verify**: Error message is user-friendly (not technical)
- [ ] **Verify**: "Choose Different Time" suggestion works
- [ ] **Verify**: Active block's calendar events are excluded

#### 2.2 Calendar Conflicts
- [ ] **Test**: Try to create block overlapping calendar event
- [ ] **Expected**: Shows conflict warning
- [ ] **Verify**: All-day events are ignored
- [ ] **Verify**: Focus block calendar events are excluded
- [ ] **Verify**: Cross-day conflicts are handled correctly

#### 2.3 Editing Conflicts
- [ ] **Test**: Edit existing focus block to overlap with another
- [ ] **Expected**: No self-conflict (block excludes itself)
- [ ] **Verify**: Other conflicts are still detected
- [ ] **Verify**: Duplicate calendar events are excluded

### 3. Context Awareness

#### 3.1 Active Block Context
- [ ] **Test**: Create block while another is active
- [ ] **Expected**: Context shows "hasActiveBlock"
- [ ] **Verify**: Active block is excluded from conflict detection
- [ ] **Verify**: Suggestions show "After Session Ends" options
- [ ] **Verify**: Context updates when active block completes

#### 3.2 No Active Block Context
- [ ] **Test**: Create block when no active block exists
- [ ] **Expected**: Context shows "noActiveBlock"
- [ ] **Verify**: All time slots are available
- [ ] **Verify**: Suggestions show "Start Now" options

#### 3.3 Planning Mode Context
- [ ] **Test**: Create block for future date
- [ ] **Expected**: Context shows "planningMode"
- [ ] **Verify**: Calendar conflicts are checked appropriately
- [ ] **Verify**: Energy scores are calculated for target time

### 4. Energy Scoring

#### 4.1 TCM Mode
- [ ] **Test**: Switch to TCM energy display mode
- [ ] **Expected**: Energy scores follow TCM organ clock
- [ ] **Verify**: Spleen phase (9-11 AM) shows high energy for deep work
- [ ] **Verify**: Heart phase (11 AM-1 PM) shows high energy for meetings
- [ ] **Verify**: Scores are consistent across all views

#### 4.2 Smart Mode
- [ ] **Test**: Switch to Smart energy display mode
- [ ] **Expected**: Energy scores reflect user feedback
- [ ] **Verify**: Scores are personalized based on completed blocks
- [ ] **Verify**: Scores are consistent across all views
- [ ] **Verify**: No hardcoded 100% scores appear

#### 4.3 Hybrid Mode
- [ ] **Test**: Use hybrid energy calculation
- [ ] **Expected**: Scores combine TCM and Smart (60/40 ratio)
- [ ] **Verify**: Scores are between TCM and Smart values
- [ ] **Verify**: Recommendations reflect hybrid approach

### 5. Error Handling

#### 5.1 Validation Errors
- [ ] **Test**: Try to create block with empty title
- [ ] **Expected**: Shows "Title Required" error
- [ ] **Verify**: Error message is user-friendly
- [ ] **Verify**: "Add Title" recovery action is provided

- [ ] **Test**: Try to create block with duration < 15 minutes
- [ ] **Expected**: Shows "Invalid Duration" error
- [ ] **Verify**: Error message explains minimum duration
- [ ] **Verify**: "Adjust Duration" recovery action is provided

- [ ] **Test**: Try to create block in the past
- [ ] **Expected**: Shows "Invalid Time" error
- [ ] **Verify**: Error message explains time restriction
- [ ] **Verify**: "Select Future Time" recovery action is provided

#### 5.2 Calendar Permission Errors
- [ ] **Test**: Deny calendar permission, then try to sync
- [ ] **Expected**: Shows "Calendar Access Needed" error
- [ ] **Verify**: "Open Settings" recovery action works
- [ ] **Verify**: "Continue Without Calendar" allows creation

#### 5.3 Network Errors
- [ ] **Test**: Disable network, try to sync
- [ ] **Expected**: Shows "Connection Issue" error
- [ ] **Verify**: "Retry" recovery action is provided
- [ ] **Verify**: "Continue Offline" allows local creation

### 6. Performance Tests

#### 6.1 Response Times
- [ ] **Test**: Create focus block suggestion
- [ ] **Expected**: Response time < 200ms
- [ ] **Verify**: No UI freezing or delays

- [ ] **Test**: Check conflicts for multiple time slots
- [ ] **Expected**: Response time < 300ms
- [ ] **Verify**: Batch operations are efficient

- [ ] **Test**: Calculate energy scores for 8 activities
- [ ] **Expected**: Response time < 100ms
- [ ] **Verify**: Caching improves subsequent calls

#### 6.2 Memory Usage
- [ ] **Test**: Create and delete 20+ focus blocks
- [ ] **Expected**: No memory leaks
- [ ] **Verify**: Cache doesn't grow indefinitely
- [ ] **Verify**: Context updates don't accumulate

### 7. Edge Cases

#### 7.1 Cross-Day Conflicts
- [ ] **Test**: Create block from 11:45 PM to 1:15 AM
- [ ] **Expected**: Conflicts are detected across midnight
- [ ] **Verify**: Time calculations are correct
- [ ] **Verify**: Calendar events are checked properly

#### 7.2 Wake Window Boundaries
- [ ] **Test**: Create block at wake time (7:00 AM)
- [ ] **Expected**: Block is allowed (within wake window)
- [ ] **Verify**: Energy scores are appropriate

- [ ] **Test**: Create block at sleep time (11:00 PM)
- [ ] **Expected**: Warning shown (outside wake window)
- [ ] **Verify**: Block can still be created

#### 7.3 Invalid Energy Levels
- [ ] **Test**: Complete block with energy level 0
- [ ] **Expected**: Block is filtered out (no crash)
- [ ] **Verify**: Quality assessment doesn't crash
- [ ] **Verify**: Other blocks are processed normally

#### 7.4 Maximum Blocks
- [ ] **Test**: Try to create 13th focus block in one day
- [ ] **Expected**: Shows "Maximum Blocks Reached" error
- [ ] **Verify**: Error message explains limit
- [ ] **Verify**: "View Schedule" recovery action works

---

## 🔍 Regression Tests

### Previous Issues Fixed
- [ ] **Issue #1**: Quality assessment crashes with invalid energy levels
  - [ ] **Test**: Complete blocks with energy levels 0, 7, -1
  - [ ] **Expected**: No crashes, blocks are filtered out

- [ ] **Issue #2**: TODO error messages
  - [ ] **Test**: Trigger various error conditions
  - [ ] **Expected**: All errors show user-friendly messages

- [ ] **Issue #3**: Hardcoded energy scores
  - [ ] **Test**: Check all energy score displays
  - [ ] **Expected**: No hardcoded 100% scores

- [ ] **Issue #4**: Static context never updates
  - [ ] **Test**: Complete active block, check suggestions
  - [ ] **Expected**: Context updates, suggestions change

- [ ] **Issue #5**: Active block calendar conflicts
  - [ ] **Test**: Edit active block, check conflicts
  - [ ] **Expected**: No self-conflict with calendar events

- [ ] **Issue #6**: Stale next available time
  - [ ] **Test**: Delete block, check next available slot
  - [ ] **Expected**: Next slot recalculates immediately

- [ ] **Issue #7**: Basic conflict logging
  - [ ] **Test**: Create conflicting blocks
  - [ ] **Expected**: Detailed conflict information logged

- [ ] **Issue #8**: Cross-day conflict handling
  - [ ] **Test**: Create blocks spanning midnight
  - [ ] **Expected**: Conflicts detected correctly

---

## 📊 Success Criteria

### Functional Requirements
- [ ] ✅ Zero quality assessment crashes from invalid energy levels
- [ ] ✅ Zero self-conflict errors when editing blocks
- [ ] ✅ Correct "next" suggestions after active block completion
- [ ] ✅ Accurate next available time after any CRUD operation
- [ ] ✅ 100% user-friendly error messages (no TODOs)

### Performance Requirements
- [ ] ✅ Conflict detection < 200ms
- [ ] ✅ Energy score calculation < 100ms (with caching)
- [ ] ✅ Context update latency < 300ms

### Code Quality Requirements
- [ ] ✅ Zero duplicate conflict detection logic
- [ ] ✅ Zero duplicate energy calculation logic
- [ ] ✅ Single source of truth for each concern
- [ ] ✅ 100% test coverage for services

---

## 🚨 Known Issues & Limitations

### Current Limitations
- [ ] **Calendar Permission**: Some features require calendar access
- [ ] **Network Dependency**: Cloud sync requires internet connection
- [ ] **iOS Version**: Requires iOS 15.0+ for full functionality

### Future Enhancements
- [ ] **Recurring Blocks**: Not yet implemented
- [ ] **Team Scheduling**: Not yet implemented
- [ ] **Advanced Analytics**: Not yet implemented

---

## 📝 Test Results

### Test Environment
- **Device**: ________________
- **iOS Version**: ________________
- **App Version**: ________________
- **Test Date**: ________________
- **Tester**: ________________

### Results Summary
- **Total Tests**: 50+
- **Passed**: _____
- **Failed**: _____
- **Blocked**: _____

### Failed Tests
1. ________________
2. ________________
3. ________________

### Notes
________________
________________
________________

---

**Test Status**: ⏳ In Progress / ✅ Complete / ❌ Failed  
**Ready for Production**: ⏳ No / ✅ Yes  
**Next Action**: ________________


