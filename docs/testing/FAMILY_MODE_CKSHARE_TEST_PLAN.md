# Family Mode — CKShare Migration Test Plan

End-to-end validation script for the CKShare-based Family Mode. Walk this top-to-bottom; do not skip the smoke path before running the coverage matrix.

**App container:** `iCloud.com.CircadianOptimizerApp`
**Bundle ID:** `com.CircadianOptimizerApp`
**Architecture under test:** CKShare-protected `FamilyZone` (record zone in zone-owner's private database) for all sensitive family health data; public CloudKit DB used only for `FamilyInvite` discovery records.

---

## Pre-Flight Checklist (do this once, ~5 min)

### Hardware / accounts
- [ ] **Two distinct iCloud accounts** signed in to two devices (or 1 device + 1 simulator/second device). Real devices preferred — simulators frequently silently fail to deliver CloudKit pushes and have flaky iCloud sign-in.
- [ ] Each device is signed in via Settings → Apple ID (NOT just signed into the app).
- [ ] Both devices are on the same network with internet connectivity.
- [ ] Notifications permission granted to the app on both devices (push delivery requires this).

### Xcode / build settings
- [ ] Build target signing team set; provisioning profile includes the `iCloud.com.CircadianOptimizerApp` container and the `CloudKit` capability.
- [ ] `aps-environment = development` is correct for development testing — push tokens are issued for the dev push gateway. No change needed unless you're testing TestFlight/AppStore builds.
- [ ] `CKSharingSupported = YES` in `CircadianOptimizerApp-Info.plist` (already present — don't remove). This is what allows the system to invoke `application(_:userDidAcceptCloudKitShareWith:)` when a share URL is opened on a recipient device.

### CloudKit Dashboard ([icloud.developer.apple.com](https://icloud.developer.apple.com/dashboard/))
- [ ] Container: `iCloud.com.CircadianOptimizerApp`, **Development** environment selected.
- [ ] Schema → Record Types — confirm these exist (and re-deploy from local dev runs if missing):
  - `FamilyInvite` (public DB)
  - `FamilyRoot` (private DB, in `FamilyZone`)
  - `SharedFamilyMember` (private DB, in `FamilyZone`)
  - `SharedChallenge` (private DB, in `FamilyZone`)
  - `SharedNudge` (private DB, in `FamilyZone`)
  - `HistoricalEnergyScore`, `HistoricalHealthAction`, `UserPreferences` (private DB) — pre-existing
- [ ] Indexes (mark **Queryable**):
  - `FamilyInvite.inviterId` (Queryable)
  - `FamilyInvite.recordName` (Queryable) — needed for direct-token lookup
  - `SharedNudge.recipientId` (Queryable) — used by zone nudge fetch
- [ ] **Public DB cleanup before testing**: open Debug Menu → "☢️ Purge ALL Public DB Records" on the inviter device, to wipe any stale `FamilyMemberSync`/`FamilyJoin`/`PublicNudge`/`PublicChallenge` records left from earlier builds. Do this on both accounts.

### Local app state
- [ ] On both devices: delete the app fully (or use Debug Menu → "Reset Family Data") so there's no carry-over `FamilyZone` keychain config from earlier test runs. The keychain key persists across reinstalls in some cases, so the explicit reset is more reliable than uninstall.
- [ ] Verify each account's profile email is set in Settings (used for invitee email matching).

---

## Smoke Path (15 min — must pass before doing anything else)

The minimum viable flow. If any step here fails, **stop**, fix the bug, and re-run from step 1. None of the coverage matrix is meaningful until the smoke path is green.

We refer to the two accounts as **A (inviter / zone owner)** and **B (invitee / zone participant)**.

### Step 1 — A creates the family + share

| Action | A taps "Family" tab → "Get Started" → consents to data sharing → "Add Family Member" → enters B's name and email → confirms invite. |
|---|---|
| Expected log lines (A) | `[FamilyZone] Created zone: FamilyZone` → `[FamilyZone] Created share with URL: https://www.icloud.com/share/...` |
| Expected dashboard (private DB) | `FamilyZone` zone exists with one `FamilyRoot` record. The `FamilyRoot` record has an attached share. |
| Expected dashboard (public DB) | One `FamilyInvite` record with `inviterId = <A's userId>`, `inviteeEmail = <B's email>`, `shareURLString` populated. |
| Likely failures | (a) "Permission denied" creating zone → check container ID matches entitlements. (b) `shareURLString` is null on `FamilyInvite` → `createFamilyZone` ran *after* `createInvite` saved; check that `FamilyModeViewModel.inviteMember` calls `updateInvite` with the share URL after share creation. |

### Step 2 — A shares the join link to B

Pick **one** path for the smoke run (do the others in the matrix):

**Path 2a — QR code:**
- A opens the invite modal showing the QR code.
- B opens the app → Family tab → "Scan QR".
- B scans A's QR.

**Path 2b — Direct join link (Universal Link):**
- A taps "Copy Link" or "Share via Messages" on the invite modal.
- B taps the received link on their device.

| Expected log lines (B) | `[DeepLink] handleDirectJoinURL` → `[FamilyModeView] Direct join request from <A's name>` → consent screen displayed. |
| Likely failures | (a) Link doesn't open the app → check `applinks:circadianoptimizer.app` association is reachable (requires the apple-app-site-association file on the domain). (b) QR scan extracts inviter info but no `share` query parameter → `QRCodeService.createDirectInviteURL` was called before the zone was created; check `InviteFamilyModal.onAppear` awaits `FamilyZoneManager.createFamilyZone()` before generating the QR. |

### Step 3 — B accepts the invite

| Action | B taps "Accept" on the invite acceptance screen. |
|---|---|
| Expected log lines (B) | `[FamilyZone] Accepted share for zone: FamilyZone` → `[FamilyZone] Share accepted, zone: FamilyZone, owner: <A's CK userRecordID>` → `[FamilyMode] Wrote joiner's SharedFamilyMember to family zone`. |
| Expected dashboard (A's private DB) | A new `SharedFamilyMember` record appears in `FamilyZone` with `recordName = <B's userId>`. |
| Expected dashboard (B's shared DB)  | The `FamilyZone` and its records are visible from B's perspective. Note: in CloudKit Dashboard, switch the database selector to **Shared** to see records B has access to via shares. |
| Likely failures | (a) `Per-share acceptance failed: ... CKError` → most commonly `participantNotInvited` if A's share URL was regenerated and B is using a stale link, or `unknownItem` if A's zone was deleted. (b) Accept succeeds but no `SharedFamilyMember` record appears for B → `FamilyModeViewModel.acceptInvite` skipped the post-accept member write, or `FamilyZoneManager.familyDatabase()` is returning the wrong database for participants. |

### Step 4 — Bidirectional energy snapshot visibility (the headline feature)

| Action | A logs an action (e.g., a glass of water in the Coach tab). Wait ~5–10s for sync. Pull-to-refresh on B's Family tab. |
|---|---|
| Expected on B | A's tile shows non-zero `waterCount` (or whichever metric A logged), and A's `lastUpdated` is within the last minute. |
| Action | Reverse: B logs an action; pull-to-refresh on A's Family tab. |
| Expected on A | B's tile updates with the new metric. |
| Likely failures | (a) Local A view updates but B never sees it → A's `saveFamilyZoneMember` may be writing to a non-shared zone; check the recordID's `zoneID.zoneName` is `FamilyZone` and not `_defaultZone`. (b) B sees stale data and never refreshes → zone subscription not installed; check for `[FamilyZone] Subscribed to zone changes: FamilyZone` log on B. |

If all four steps pass, smoke test is **green**. Proceed to coverage.

---

## Coverage Matrix (30–45 min)

Run these in order; each subsection assumes the smoke path is green.

### M1 — Nudges (real-time push)

- [ ] **M1.1 A → B nudge**: A taps the "send nudge" affordance on B's tile, picks a type ("drink water"), sends. Within ~5–10s B receives a push notification AND the in-app indicator shows the nudge.
  - Log on A: `[FamilyMode] Sent nudge to <B's userId>` (or similar — depends on `FamilyNotificationService.sendNudge`).
  - Log on B: `[CloudSync] Processed N nudge(s) from family zone` and the `SharedNudge` record is **deleted** from the zone immediately after processing (verify in dashboard).
- [ ] **M1.2 Cross-device nudge consistency**: After processing the nudge, B should still see the most recent received nudge persisted on their own `SharedFamilyMember.needsNudge` field — so a fresh device install would still pick it up. Verify the field is set in the dashboard.
- [ ] **M1.3 B → A nudge** (reverse direction): symmetry check. Confirms participants can write `SharedNudge` records into the zone (this is the most common CKShare permission failure point).

**Likely failure**: `[FamilyMode] Failed to send nudge: ... CKError 10/2025 "permission failure"` on the participant side → the `CKShare.publicPermission = .none` is correct, but participants need write access; verify the share's per-participant permission defaults to `readWrite`. If it defaults to `readOnly`, change it explicitly when calling `share` setup, or accept that only the owner can write certain record types.

### M2 — Challenges

- [ ] **M2.1 Owner creates challenge**: A creates a challenge ("Drink 8 glasses of water for 7 days"). Within seconds B sees the challenge appear.
  - Dashboard: a `SharedChallenge` record exists in `FamilyZone`, with `participants` containing both userIds.
- [ ] **M2.2 Owner progress increments**: A logs water 3 times. A's tile and the challenge progress bar both update on B's screen.
- [ ] **M2.3 Participant progress increments**: B logs water. The challenge's `progress`/`progressPercentage` updates on the `SharedChallenge` record (and on A's screen). This validates participants can write to the shared challenge record.
- [ ] **M2.4 Owner deletes challenge**: A deletes the challenge. Within ~10s B's challenge list updates and the local tombstone prevents the challenge from re-appearing on next sync.
  - Log: `[FamilyMode] Successfully deleted challenge <id> from family zone` on A.
- [ ] **M2.5 Participant attempts to delete challenge** (negative test): If your UI exposes delete-challenge to participants, B taps delete. Expect: either UI prevents it, OR the zone delete fails with a permission error, but the local list still removes it. **Document the actual behavior** — this is a known design question.

### M3 — Member management

- [ ] **M3.1 Pending invites view (A side)**: A's Family tab shows the pending invite to B before B accepts. After B accepts, the invite moves to "Accepted" (or is removed) and B appears in the member list.
- [ ] **M3.2 Resend invite**: While invite is pending, A taps "Resend". Verify the `FamilyInvite` record in public DB is not duplicated (same `inviteToken` reused) and the `shareURLString` is preserved.
- [ ] **M3.3 Cancel invite**: A cancels a pending invite. The `FamilyInvite` public record is updated to `cancelled` (or deleted) and the QR/link no longer works for B.
- [ ] **M3.4 Decline invite**: B declines instead of accepting. The invite is marked declined locally on both sides; no `SharedFamilyMember` record is created for B.

### M4 — Leave / re-join

- [ ] **M4.1 Participant leaves**: B taps "Leave Family". Logs show `[FamilyZone] Deleted own member record from shared zone` and `[FamilyZone] Left family zone, config cleared`. On A's device, B disappears from the member list within ~10s.
- [ ] **M4.2 B re-joins via fresh invite**: A creates a new invite to B. Run smoke steps 2 + 3 again. Should work; verify a *new* `SharedFamilyMember` record is created (not a stale one).
- [ ] **M4.3 Owner leaves (destroys family)**: A taps "Leave Family". Logs show `[FamilyZone] Deleted family zone`. The zone is removed from CloudKit. On B's device, the family zone becomes inaccessible (records disappear, sync errors gracefully).

### M5 — Schema/permission edge cases

- [ ] **M5.1 Cold start (B reinstalls)**: After M4.2, uninstall+reinstall the app on B's device. Sign back in to the same iCloud account. The keychain `FamilyZone` config is gone, so B is no longer in the family — they need to be re-invited. Confirm behavior matches expectation; document if you want re-bootstrap-from-shared-DB instead.
- [ ] **M5.2 No iCloud account**: Sign out of iCloud on B's device (Settings → Apple ID → Sign Out). Open the app. The Family tab should display a clear "iCloud required" state, not crash. Look for `CKAccountStatus.noAccount` handling.
- [ ] **M5.3 Stale share URL**: Take a QR code A generated, then have A delete-and-recreate the family. The old QR should now produce `participantNotInvited` or `shareMetadataNotFound` errors when B scans it. Confirm B sees a friendly error, not a crash.

### M6 — Public DB cleanliness (the whole point of this migration)

After completing M1–M5, on a *fresh CloudKit Dashboard browse* of the **Public** database for container `iCloud.com.CircadianOptimizerApp`:

- [ ] Only `FamilyInvite` records exist.
- [ ] **No** `FamilyMemberSync`, `FamilyJoin`, `PublicNudge`, or `PublicChallenge` records.
- [ ] No record contains health metrics (waterCount, sleepHours, etc.). The only fields on `FamilyInvite` should be: `id`, `inviterId`, `inviterName`, `inviteeEmail`, `inviteeName`, `relationship`, `status`, `createdAt`, `respondedAt`, `inviteToken`, `shareURLString`.

If anything else shows up here, file it as a high-severity bug — it's exactly the privacy issue the migration was meant to fix.

---

## Reference: Useful log greps

When watching the device console with `os_log` or via Xcode → Devices → "View Device Logs", these prefixes are most relevant:

| Prefix | Source |
|---|---|
| `[FamilyZone]` | `FamilyZoneManager.swift` — zone/share lifecycle |
| `[FamilyMode]` | `FamilyModeService.swift`, `FamilyModeViewModel.swift` — local domain logic |
| `[CloudSync]` | `CloudSyncService.swift` — periodic + on-demand sync |
| `[CloudKit]` | `CloudKitService.swift` — raw CloudKit ops |
| `[AppDelegate]` | CKShare metadata acceptance |
| `[DeepLink]` | Universal-link/QR handling |
| `[CloudKit][SchemaCheck]` | One-time schema diagnostic on app start |

---

## Reference: CloudKit Dashboard checks at-a-glance

| What you want to verify | Where to look |
|---|---|
| The zone exists for A | **Private DB** → Zones → `FamilyZone` |
| The share exists | **Private DB** → Zones → `FamilyZone` → Records → `FamilyShare` (record type CKShare) |
| B accepted the share | **Private DB** of A → CKShare record's `Participants` list includes B's iCloud ID |
| B can read the zone | **Shared DB** of B → Zones → `FamilyZone` (owner is A's iCloud ID) |
| Health data is in the zone | **Private DB** of A → `FamilyZone` → records of type `SharedFamilyMember`/`SharedChallenge`/`SharedNudge` |
| No leakage to public DB | **Public DB** → search for `SharedFamilyMember`, `FamilyMemberSync`, `PublicNudge`, `PublicChallenge` — must return nothing |

---

## Open questions / things this plan does NOT cover

- **TestFlight / production**: this plan targets the **Development** CloudKit environment. Before submission, deploy schema to Production, switch `aps-environment` to `production`, and re-run the smoke path on a TestFlight build with two iCloud accounts.
- **3+ family members**: smoke path covers a 1:1 share; M2/M3 implicitly assume two participants. To cover 3+, repeat M3.1–M3.2 with a third account C.
- **Concurrent edits**: two participants writing the same `SharedChallenge.progress` simultaneously is not exercised. CloudKit's `serverRecordChanged` retry path is exercised in `saveFamilyZoneChallenge` but only validate it when you have load.
- **Notification permission denied**: M1 assumes pushes work. If a user denied notifications, sync still happens on app foreground but real-time push doesn't — verify graceful degradation.
- **Invite-receiver subscription**: there is currently no subscription on `FamilyInvite` records, so an invitee won't get a push when an invite is created — they'll only see it when they next open the app or follow the QR/link. This is intentional for v1 (the unfiltered subscription that previously existed was a privacy issue) but worth documenting as a known UX gap.

---

## Sign-off

When you complete a successful test pass, append below with date + build number:

| Date | Build | Tester | Devices used | Notes |
|---|---|---|---|---|
|  |  |  |  |  |
