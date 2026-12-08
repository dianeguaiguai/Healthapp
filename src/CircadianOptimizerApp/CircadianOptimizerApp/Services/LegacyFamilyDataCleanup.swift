import Foundation
import CloudKit

// MARK: - Legacy Family Data Cleanup
/// One-time removal of the records that Family Mode wrote to the CloudKit **public**
/// database: the user's health snapshot (FamilyMemberSync), invites they created,
/// family-join records, nudges they sent and challenges they created.
///
/// The public database is readable by every user of the app, so once Family Mode is
/// switched off these records should not stay there. Approved by the product owner
/// on 2026-12-08.
///
/// Runs once per device after the update. It only marks itself done when every step
/// succeeded, so a failed step (for example, no network) is retried on the next launch.
/// Only records created by this user can be deleted; others are skipped.
enum LegacyFamilyDataCleanup {
    private static let doneKey = "coach.legacyFamilyPublicDataCleaned.v1"

    @MainActor
    static func runIfNeeded() async {
        guard !CoachRedesignFlags.familyModeEnabled else { return }

        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: doneKey) else { return }

        // Family Mode identified users by this id. No id means this device never used it.
        guard let userId = defaults.string(forKey: "user_id"), !userId.isEmpty else {
            defaults.set(true, forKey: doneKey)
            return
        }

        let cloudKit = CloudKitService.shared

        // Without a signed-in iCloud account nothing can be deleted yet; try again next launch.
        guard let status = try? await cloudKit.checkAccountStatus(), status == .available else {
            AppLogger.info("[LegacyCleanup] iCloud not available, will retry later", category: .general)
            return
        }

        var allSucceeded = true

        func run(_ step: String, _ work: () async throws -> Void) async {
            do {
                try await work()
            } catch let error as CKError where error.code == .unknownItem {
                // Record or record type does not exist: nothing to delete.
            } catch {
                allSucceeded = false
                AppLogger.warning("[LegacyCleanup] \(step) failed: \(error)", category: .general)
            }
        }

        // 1. The user's health snapshot (sleep, energy curve, activities)
        await run("FamilyMemberSync") {
            try await cloudKit.deleteFamilyMemberSync(memberId: userId)
        }

        // 2. Family-join discovery records where the user is joiner or inviter
        await run("FamilyJoin") {
            try await cloudKit.deleteFamilyJoins(memberId: userId)
        }

        // 3. Nudges the user sent
        await run("PublicNudge") {
            try await cloudKit.cleanupSentNudges(senderId: userId)
        }

        // 4. Invites the user created
        await run("FamilyInvite") {
            let invites = try await cloudKit.fetchInvitesByCreator(userId)
            for invite in invites {
                try await cloudKit.deleteInvite(token: invite.inviteToken)
            }
        }

        // 5. Challenges known on this device (only the creator's delete succeeds)
        for challenge in FamilyModeService.shared.getChallenges() {
            try? await cloudKit.deletePublicChallenge(challengeId: challenge.id)
        }

        if allSucceeded {
            defaults.set(true, forKey: doneKey)
            AppLogger.success("[LegacyCleanup] Removed legacy Family Mode data from the public database", category: .general)
        }
    }
}
