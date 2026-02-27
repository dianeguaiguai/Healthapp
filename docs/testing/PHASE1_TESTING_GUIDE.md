# Phase 1 Testing Guide: CloudKit Sharing

## Overview
This guide helps you verify that CloudKit Sharing is working correctly for family member data sharing.

## Prerequisites
1. Two iOS devices (or simulators) with different iCloud accounts
2. Both devices have the app installed
3. Both devices signed into iCloud
4. CloudKit Dashboard access: https://icloud.developer.apple.com/dashboard

---

## Test 1: Share Creation (When Inviting)

### Steps:
1. **On Device A (Inviter):**
   - Open the app
   - Go to Family Mode
   - Tap "Invite Family Member"
   - Enter Device B's email address
   - Tap "Send Invite"

### What to Check:

#### ✅ In Xcode Console (Device A):
Look for these log messages:
```
[FamilyMode] Created share for member <user-id> with <email>
[FamilySharing] Successfully created share for member <user-id>
```

#### ✅ In CloudKit Dashboard:
1. Go to **Data > Private Database**
2. Click **Query Records**
3. Select record type: `cloudkit.share`
4. Click **Query**
5. **Expected:** You should see a share record with:
   - Record type: `cloudkit.share`
   - Title: "Family Member: [Name]"
   - Parent reference pointing to a `FamilyMember` record

#### ✅ Error Scenarios:
- If you see: `[FamilySharing] Failed to create share: ...`
  - Check the error message
  - Common issues: Network unavailable, quota exceeded, not authenticated

---

## Test 2: Share Acceptance (When Accepting Invite)

### Steps:
1. **On Device B (Invitee):**
   - Open the app (or use the invite link/QR code)
   - Accept the family invite
   - Wait for processing

### What to Check:

#### ✅ In Xcode Console (Device B):
Look for these log messages:
```
[FamilyMode] Created share for current user <user-id> with inviter
[FamilySharing] Successfully created share for member <user-id>
```

#### ✅ In CloudKit Dashboard (Device B's account):
1. Go to **Data > Shared Database**
2. Click **Query Records**
3. Select record type: `FamilyMember`
4. Click **Query**
5. **Expected:** You should see Device A's member record in the shared database

#### ✅ In CloudKit Dashboard (Device A's account):
1. Go to **Data > Shared Database**
2. **Expected:** You should see Device B's member record in the shared database

---

## Test 3: Data Access (Bidirectional Sharing)

### Steps:
1. **On Device A:**
   - Log some activities (water, exercise, etc.)
   - Wait a few seconds for sync

2. **On Device B:**
   - Go to Family Mode
   - Check if Device A's data appears

### What to Check:

#### ✅ In Xcode Console (Device A):
```
[FamilyMode] Updated member metrics - exercise: Xmin, sleep: Xh, water: Xml
[FamilyMode] Updating familyMembers with X members (after async data load)
```

#### ✅ In Xcode Console (Device B):
```
[FamilyMode] loadLocalDataImmediately - Found X members, X challenges
[FamilyMode] Member: [Device A Name] - water: Xml, meals: X, exercise: Xmin, sleep: Xh
```

#### ✅ In the App (Device B):
- Device A should appear in the family members list
- Device A's data should show real values (not zeros)
- Challenge progress should update if Device A is a participant

---

## Test 4: Fetching Shared Records

### Steps:
1. **On Device B:**
   - Force refresh family data (pull to refresh or restart app)
   - Check family members list

### What to Check:

#### ✅ In Xcode Console:
Look for:
```
[CloudKit] Got X members from private database
[CloudKit] Got X members from shared database
[FamilyMode] Member: [Device A Name] - water: Xml, exercise: Xmin
```

#### ✅ Verify in Code:
The `fetchFamilyMembers()` method should:
- Query private database (returns Device B's own record)
- Query shared database (returns Device A's shared record)
- Merge and return both

---

## Test 5: Challenge Progress with Shared Data

### Steps:
1. **On Device A:**
   - Create a challenge (e.g., "Drink 2000ml water")
   - Add both Device A and Device B as participants
   - Log some water (e.g., 500ml)

2. **On Device B:**
   - View the challenge
   - Check if progress shows Device A's contribution

### What to Check:

#### ✅ Challenge Progress:
- Should show progress > 0% (not stuck at 0%)
- Should include Device A's data in calculation
- Logs should show:
  ```
  [ChallengeProgress] Total value calculated: 500 (target: 2000)
  [ChallengeProgress] Progress calculated: 25%
  ```

---

## Test 6: Error Handling

### Test Network Failure:
1. Turn off WiFi/Cellular on Device A
2. Try to create an invite
3. **Expected:** Should see retry logic in logs:
   ```
   [FamilySharing] Network unavailable, will retry
   ```

### Test Share Expiration:
1. Wait 30+ days (or modify share expiration in code)
2. Try to accept expired share
3. **Expected:** Should see:
   ```
   [FamilySharing] Share expired
   ```

---

## Quick Verification Checklist

### ✅ Share Creation Works:
- [ ] Invite creates share (check console logs)
- [ ] Share appears in CloudKit Dashboard (Private Database)
- [ ] No errors in console

### ✅ Share Acceptance Works:
- [ ] Accepting invite creates share for current user
- [ ] Both users' records appear in each other's Shared Database
- [ ] No errors in console

### ✅ Data Access Works:
- [ ] Device B can see Device A's data
- [ ] Device A can see Device B's data
- [ ] Data shows real values (not zeros)
- [ ] Data updates when activities are logged

### ✅ Challenge Progress Works:
- [ ] Challenges calculate progress from shared data
- [ ] Progress updates when shared member logs activities
- [ ] Progress percentage is correct

---

## Debugging Tips

### If Shares Don't Appear:

1. **Check CloudKit Account Status:**
   ```swift
   // Add this test code
   Task {
       let status = try await CloudKitService.shared.checkAccountStatus()
       print("CloudKit Status: \(status)")
   }
   ```

2. **Check Share Creation Logs:**
   - Look for `[FamilySharing]` logs
   - Check for any error messages

3. **Verify Record Exists:**
   - In CloudKit Dashboard, check if `FamilyMember` record exists
   - Share can only be created if the record exists first

### If Shared Data Doesn't Appear:

1. **Check fetchFamilyMembers():**
   - Should query both private and shared databases
   - Check console logs for "Got X members from shared database"

2. **Verify Share Status:**
   ```swift
   // Add this test code
   Task {
       let status = await FamilySharingService.shared.checkShareStatus(for: memberId)
       print("Share Status: \(status)")
   }
   ```

3. **Check Share Acceptance:**
   - Verify share was accepted (not just created)
   - Check Shared Database in CloudKit Dashboard

---

## Expected Console Output (Success)

### When Inviting:
```
[FamilyMode] Created share for member <id> with <email>
[FamilySharing] Successfully created share for member <id>
```

### When Accepting:
```
[FamilyMode] Created share for current user <id> with inviter
[FamilySharing] Successfully created share for member <id>
```

### When Fetching Members:
```
[CloudKit] Got 1 members from private database
[CloudKit] Got 1 members from shared database
[FamilyMode] Member: [Name] - water: 500ml, exercise: 30min, sleep: 8.0h
```

### When Calculating Challenge Progress:
```
[ChallengeProgress] calculateProgress for 'Challenge Name' - participants: 2, found members: 2
[ChallengeProgress] Total value calculated: 500 (target: 2000)
[ChallengeProgress] Progress calculated: 25%
```

---

## Common Issues & Solutions

### Issue: "Share already exists" but can't find it
**Solution:** The query might not be finding existing shares. Try creating a new share - CloudKit will handle duplicates.

### Issue: Shared data shows zeros
**Solution:** 
- Verify share was accepted (check Shared Database)
- Check if `fetchFamilyMembers()` queries shared database
- Verify member data is being synced to CloudKit

### Issue: "Permission denied" errors
**Solution:**
- Check iCloud account is signed in
- Verify CloudKit permissions in Settings
- Check container identifier matches

### Issue: Network errors
**Solution:**
- Verify internet connection
- Check CloudKit service status
- Retry logic should handle temporary failures

---

## Next Steps After Testing

If all tests pass:
- ✅ Phase 1 is working correctly
- ✅ Ready to proceed to Phase 2 (Automatic Data Sync)

If tests fail:
- Check error messages in console
- Verify CloudKit Dashboard setup
- Review share creation/acceptance flow
- Check network connectivity

---

## Test Script (Quick Test)

Run this in the app to quickly test sharing:

```swift
// Add to FamilyModeViewModel for testing
func testSharing() {
    Task {
        if let currentUser = familyMembers.first(where: { $0.isCurrentUser }) {
            do {
                // Test share creation
                let share = try await sharingService.createShareForMember(
                    currentUser.id,
                    inviteeEmail: "test@example.com"
                )
                AppLogger.success("[Test] Share created: \(share.recordID)", category: .general)
                
                // Test share status
                let status = await sharingService.checkShareStatus(for: currentUser.id)
                AppLogger.info("[Test] Share status: \(status)", category: .general)
            } catch {
                AppLogger.error("[Test] Share test failed: \(error)", category: .general)
            }
        }
    }
}
```

Call `viewModel.testSharing()` from your UI to test.






