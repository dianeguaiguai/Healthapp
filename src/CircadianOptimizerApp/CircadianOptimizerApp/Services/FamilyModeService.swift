import Foundation
import CloudKit

// MARK: - Family Mode Service
/// Manages family member data in UserDefaults and CloudKit
class FamilyModeService {
    static let shared = FamilyModeService()
    
    private let userDefaults = UserDefaults.standard
    private let familyMembersKey = "familyMembers.v1"
    private let challengesKey = "familyChallenges.v1"
    private let invitesKey = "familyInvites.v1"
    
    // CloudKit integration
    private let cloudKitService = CloudKitService.shared
    private let lastSnapshotRefreshKey = "familyMode.lastSnapshotRefreshAt"
    
    private init() {}
    
    // MARK: - Family Members
    
    /// Get all family members
    func getFamilyMembers() -> [FamilyMemberActivity] {
        guard let data = userDefaults.data(forKey: familyMembersKey),
              let members = try? JSONDecoder().decode([FamilyMemberActivity].self, from: data) else {
            // Return current user as default
            return [createCurrentUserMember()]
        }
        // Filter duplicates before returning
        return cleanupDuplicateMembers(members)
    }
    
    /// Clean up duplicate family members
    /// - Keeps only ONE member with isCurrentUser: true
    /// - Removes duplicates by ID (keeps first occurrence)
    /// - Removes members that have current user's ID but isCurrentUser: false (from self-invites)
    func cleanupDuplicateMembers(_ members: [FamilyMemberActivity]) -> [FamilyMemberActivity] {
        let currentUserId = UserPreferencesManager.shared.userId
        var uniqueMembers: [FamilyMemberActivity] = []
        var seenIds = Set<String>()
        var hasCurrentUser = false
        
        for member in members {
            // Skip if we've already seen this ID
            if seenIds.contains(member.id) {
                AppLogger.info("[FamilyMode] Removing duplicate member with ID: \(member.id)", category: .general)
                continue
            }
            
            // Check if this is the current user by ID match OR by isCurrentUser flag
            let isCurrentUserMember = member.id == currentUserId || member.isCurrentUser
            
            if isCurrentUserMember {
                // Only keep ONE current user entry
                if hasCurrentUser {
                    AppLogger.info("[FamilyMode] Removing extra current-user member with ID: \(member.id) (already have one)", category: .general)
                    continue
                }
                
                // Fix the member to use the canonical current user ID
                var corrected = member
                if corrected.id != currentUserId {
                    AppLogger.warning("[FamilyMode] Fixing current user ID from \(corrected.id) to \(currentUserId)", category: .general)
                    corrected.id = currentUserId
                }
                corrected.isCurrentUser = true
                corrected.relationship = "You"
                uniqueMembers.append(corrected)
                hasCurrentUser = true
                seenIds.insert(currentUserId)
                // Also mark the old ID as seen so we skip any other entries with it
                seenIds.insert(member.id)
            } else {
                // Regular member - just add if not duplicate
                uniqueMembers.append(member)
                seenIds.insert(member.id)
            }
        }
        
        // If no current user found, create one (with the correct ID now)
        if !hasCurrentUser {
            AppLogger.info("[FamilyMode] No current user found, creating one with ID: \(currentUserId)", category: .general)
            uniqueMembers.insert(createCurrentUserMember(), at: 0)
        }
        
        // Save cleaned up members if duplicates were found
        if uniqueMembers.count != members.count {
            let removedCount = members.count - uniqueMembers.count
            AppLogger.info("[FamilyMode] Cleaned up \(removedCount) duplicate members (was: \(members.count), now: \(uniqueMembers.count))", category: .general)
            saveFamilyMembers(uniqueMembers)
            
            // Also delete duplicate records from CloudKit so they don't come back on next sync
            let keptIds = Set(uniqueMembers.map { $0.id })
            let removedMembers = members.filter { !keptIds.contains($0.id) }
            if !removedMembers.isEmpty {
                Task {
                    for removed in removedMembers {
                        do {
                            try await cloudKitService.deleteFamilyMember(memberId: removed.id)
                            AppLogger.info("[FamilyMode] Deleted duplicate member \(removed.id) from CloudKit", category: .general)
                        } catch {
                            // Not critical - they'll be cleaned up next time
                            AppLogger.warning("[FamilyMode] Failed to delete duplicate \(removed.id) from CloudKit: \(error)", category: .general)
                        }
                    }
                    AppLogger.info("[FamilyMode] CloudKit cleanup: attempted to delete \(removedMembers.count) duplicate records", category: .general)
                }
            }
        }
        
        return uniqueMembers
    }
    
    /// Add a new family member
    func addFamilyMember(_ member: FamilyMemberActivity) {
        let currentUserId = UserPreferencesManager.shared.userId
        var members = getFamilyMembers()
        
        // Prevent adding duplicate current user
        if member.id == currentUserId {
            // If trying to add current user, ensure isCurrentUser is true
            if !member.isCurrentUser {
                AppLogger.warning("[FamilyMode] Attempted to add current user with isCurrentUser=false, correcting", category: .general)
                // Don't add - current user should already exist
                return
            }
            // Check if current user already exists
            if members.contains(where: { $0.id == currentUserId && $0.isCurrentUser }) {
                AppLogger.info("[FamilyMode] Current user already exists, skipping duplicate", category: .general)
                return
            }
            // Remove any existing members with current user ID but isCurrentUser=false
            members.removeAll { $0.id == currentUserId && !$0.isCurrentUser }
        }
        
        // Check if member already exists
        if !members.contains(where: { $0.id == member.id }) {
            members.append(member)
            // Clean up duplicates before saving
            let cleanedMembers = cleanupDuplicateMembers(members)
            saveFamilyMembers(cleanedMembers)
            
            // Sync to CloudKit (async, don't block)
            Task {
                do {
                    try await cloudKitService.saveFamilyMember(member)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to sync member to CloudKit: \(error)", category: .general)
                }
            }
        } else {
            AppLogger.info("[FamilyMode] Member with ID \(member.id) already exists, skipping", category: .general)
        }
    }
    
    /// Update a family member's activity
    func updateMemberActivity(memberId: String, activities: [HealthAction], energyCurve: [EnergyPoint]) {
        var members = getFamilyMembers()
        
        if let index = members.firstIndex(where: { $0.id == memberId }) {
            members[index].energyCurve = energyCurve
            members[index].activities = activities
            members[index].totalActivities = activities.count
            members[index].waterCount = activities.filter { $0.type == .water }.count
            members[index].mealCount = activities.filter { $0.type == .meals }.count
            members[index].workoutCount = activities.filter { $0.type == .exercise }.count
            
            saveFamilyMembers(members)
            
            // Notify that member activity was updated (for challenge recalculation)
            NotificationCenter.default.post(name: .familyMemberActivityUpdated, object: nil)
        }
    }
    
    /// Remove a family member
    func removeFamilyMember(memberId: String) {
        let currentUserId = UserPreferencesManager.shared.userId
        
        // Safety check: Don't allow deleting current user
        if memberId == currentUserId {
            AppLogger.warning("[FamilyMode] Attempted to delete current user, preventing deletion", category: .general)
            return
        }
        
        var members = getFamilyMembers()
        let memberToRemove = members.first(where: { $0.id == memberId })
        members.removeAll { $0.id == memberId }
        saveFamilyMembers(members)
        
        // Delete from CloudKit (async, don't block)
        Task {
            do {
                try await cloudKitService.deleteFamilyMember(memberId: memberId)
                AppLogger.info("[FamilyMode] Successfully deleted member \(memberId) from CloudKit", category: .general)
            } catch {
                AppLogger.error("[FamilyMode] Failed to delete member \(memberId) from CloudKit: \(error)", category: .general)
                // If CloudKit deletion fails, we still removed it locally
                // It might reappear on next sync, but that's better than blocking the UI
            }
        }
    }
    
    /// Send a nudge to a family member
    func sendNudge(to memberId: String, type: HealthActionType) {
        var members = getFamilyMembers()
        
        if let index = members.firstIndex(where: { $0.id == memberId }) {
            let nudge = NudgeData(
                type: type,
                message: "Reminder: \(type.displayName) needed"
            )
            
            members[index].needsNudge = nudge
            saveFamilyMembers(members)
            
            // Send nudge via CloudKit (async, don't block)
            Task {
                do {
                    try await FamilyNotificationService.shared.sendNudge(
                        to: memberId,
                        type: type,
                        message: nudge.message
                    )
                } catch {
                    AppLogger.error("[FamilyMode] Failed to send nudge via CloudKit: \(error)", category: .general)
                    // Fallback to local notification
                    FamilyNotificationService.shared.sendLocalNudgeNotification(
                        type: type,
                        from: UserPreferencesManager.shared.userName
                    )
                }
            }
        }
    }
    
    // MARK: - Invites
    
    /// Get all invites
    func getInvites() -> [FamilyInvite] {
        guard let data = userDefaults.data(forKey: invitesKey),
              let invites = try? JSONDecoder().decode([FamilyInvite].self, from: data) else {
            return []
        }
        return invites
    }
    
    /// Create a new invite
    func createInvite(_ invite: FamilyInvite) {
        var invites = getInvites()

        // Check if invite already exists (prevent duplicates)
        if !invites.contains(where: { $0.id == invite.id || ($0.inviteeEmail == invite.inviteeEmail && $0.status == .pending) }) {
            invites.append(invite)
            saveInvites(invites)
        } else {
            AppLogger.info("[FamilyMode] Invite already exists for \(invite.inviteeEmail), skipping duplicate", category: .general)
        }
        
        // Sync to CloudKit (async, don't block)
        Task {
            do {
                try await cloudKitService.createInvite(invite)
            } catch {
                AppLogger.error("[FamilyMode] Failed to sync invite to CloudKit: \(error)", category: .general)
            }
        }
    }
    
    /// Update an invite
    /// Remove an invite from local storage entirely
    func removeInvite(inviteId: String) {
        var invites = getInvites()
        invites.removeAll { $0.id == inviteId }
        saveInvites(invites)
    }
    
    func updateInvite(_ invite: FamilyInvite) {
        var invites = getInvites()
        if let index = invites.firstIndex(where: { $0.id == invite.id }) {
            invites[index] = invite
            saveInvites(invites)
            
            // Sync to CloudKit (async, don't block)
            Task {
                do {
                    try await cloudKitService.updateInvite(invite)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to sync invite update to CloudKit: \(error)", category: .general)
                }
            }
        }
    }
    
    /// Get invite by token
    func getInviteByToken(_ token: String) -> FamilyInvite? {
        return getInvites().first(where: { $0.inviteToken == token && $0.status == .pending })
    }
    
    /// Get pending invites for current user (by email)
    func getPendingInvites(for email: String) -> [FamilyInvite] {
        return getInvites().filter { $0.inviteeEmail == email && $0.status == .pending }
    }

    /// Clean up duplicate invites (keep only the latest for each email)
    func cleanupDuplicateInvites() {
        let allInvites = getInvites()
        var uniqueInvites: [FamilyInvite] = []
        var processedEmails: Set<String> = []

        // Process invites in reverse order (newest first) to keep latest
        for invite in allInvites.sorted(by: { $0.createdAt > $1.createdAt }) {
            let key = "\(invite.inviteeEmail)-\(invite.status.rawValue)"
            if !processedEmails.contains(key) {
                uniqueInvites.append(invite)
                processedEmails.insert(key)
            }
        }

        // Save cleaned up invites if duplicates were found
        if uniqueInvites.count != allInvites.count {
            AppLogger.info("[FamilyMode] Cleaned up \(allInvites.count - uniqueInvites.count) duplicate invites", category: .general)
            saveInvites(uniqueInvites.sorted(by: { $0.createdAt > $1.createdAt }))
        }
    }
    
    // MARK: - Challenges
    
    /// Get all family challenges
    func getChallenges() -> [FamilyChallenge] {
        guard let data = userDefaults.data(forKey: challengesKey),
              let challenges = try? JSONDecoder().decode([FamilyChallenge].self, from: data) else {
            return []
        }
        return challenges
    }
    
    /// Create a new family challenge (distributed via family member records)
    func createChallenge(_ challenge: FamilyChallenge) {
        // 1. Save challenge locally as backup
        var challenges = getChallenges()
        challenges.append(challenge)
        saveChallenges(challenges)

        // 2. Add challenge to creator's family member record
        let currentUserId = UserPreferencesManager.shared.userId
        var members = getFamilyMembers()

        if let creatorIndex = members.firstIndex(where: { $0.id == currentUserId }) {
            members[creatorIndex].ownedChallenges.append(challenge)

            // 3. Add challenge ID to all participants' records
            for participantId in challenge.participants {
                if let participantIndex = members.firstIndex(where: { $0.id == participantId && $0.id != currentUserId }) {
                    if !members[participantIndex].participatingChallengeIds.contains(challenge.id) {
                        members[participantIndex].participatingChallengeIds.append(challenge.id)
                    }
                }
            }

            saveFamilyMembers(members)

            // 4. Sync to CloudKit — save to BOTH private (backup) and public (shared) databases
            let updatedCreator = members[creatorIndex]
            Task {
                do {
                    try await cloudKitService.saveChallenge(challenge)
                    try await cloudKitService.saveFamilyMember(updatedCreator)
                    
                    // Save to public DB so all participants can discover it
                    try await cloudKitService.savePublicChallenge(challenge, creatorId: currentUserId)
                    
                    ChallengeNotificationService.shared.notifyNewChallenge(challenge)
                    AppLogger.success("[FamilyMode] Challenge synced to both private and public DB", category: .general)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to sync challenge to CloudKit: \(error)", category: .general)
                }
            }
        }
    }
    
    /// Update a challenge's progress
    func updateChallengeProgress(challengeId: String, progress: Double) {
        var challenges = getChallenges()
        
        // Check if challenge exists before trying to update
        guard let index = challenges.firstIndex(where: { $0.id == challengeId }) else {
            // Challenge doesn't exist (might have been deleted), skip update
            AppLogger.warning("[FamilyMode] Attempted to update progress for non-existent challenge: \(challengeId)", category: .general)
            return
        }
        
        let challenge = challenges[index]
        let roundedProgress = max(0.0, min(1.0, progress))
        let roundedPercentage = Int(roundedProgress * 100)
        
        // Skip no-op updates to prevent write storms and CloudKit conflicts.
        if abs(challenge.progress - roundedProgress) < 0.001 && challenge.progressPercentage == roundedPercentage {
            return
        }
        
        let currentUserId = UserPreferencesManager.shared.userId
        let members = getFamilyMembers()
        let isCurrentUserOwner = members.first(where: { $0.isCurrentUser || $0.id == currentUserId })?
            .ownedChallenges
            .contains(where: { $0.id == challengeId }) ?? false
        
        let updatedChallenge = FamilyChallenge(
            id: challenge.id,
            title: challenge.title,
            description: challenge.description,
            emoji: challenge.emoji,
            challengeType: challenge.challengeType,
            targetValue: challenge.targetValue,
            targetType: challenge.targetType,
            progress: roundedProgress,
            progressPercentage: roundedPercentage,
            participants: challenge.participants,
            endDate: challenge.endDate,
            createdAt: challenge.createdAt
        )
        challenges[index] = updatedChallenge
        saveChallenges(challenges)
        
        // Sync to CloudKit (private + public) and notify
        Task {
            do {
                try await cloudKitService.saveChallenge(updatedChallenge)
            } catch let error as CKError where error.code == .unknownItem || error.code == .serverRecordChanged {
                AppLogger.info("[FamilyMode] Challenge \(challengeId) private DB sync skipped: \(error.code)", category: .general)
            } catch {
                AppLogger.error("[FamilyMode] Failed to sync challenge progress to private DB: \(error)", category: .general)
            }
            
            if isCurrentUserOwner {
                do {
                    try await cloudKitService.updatePublicChallengeProgress(
                        challengeId: challengeId,
                        progress: roundedProgress,
                        progressPercentage: roundedPercentage
                    )
                } catch let error as CKError where error.code == .permissionFailure {
                    // Current user didn't create this public record — skip
                } catch {
                    do {
                        try await cloudKitService.savePublicChallenge(updatedChallenge, creatorId: currentUserId)
                    } catch let saveError as CKError where saveError.code == .permissionFailure {
                        // Record exists but was created by another user — skip
                    } catch {
                        AppLogger.warning("[FamilyMode] Failed to save public challenge: \(error)", category: .general)
                    }
                }
            }
            
            ChallengeNotificationService.shared.notifyChallengeProgress(updatedChallenge, progress: roundedProgress)
        }
    }
    
    /// Refresh current-user family snapshot from live data and mirror it to CloudKit.
    /// Called from app lifecycle so invitees see fresher curves even when Family tab isn't open.
    func refreshCurrentUserSnapshotAndMirror(force: Bool = false) async {
        let now = Date()
        if !force,
           let lastRefresh = userDefaults.object(forKey: lastSnapshotRefreshKey) as? Date,
           now.timeIntervalSince(lastRefresh) < 120 {
            return
        }
        userDefaults.set(now, forKey: lastSnapshotRefreshKey)
        
        let currentUserId = UserPreferencesManager.shared.userId
        var members = getFamilyMembers()
        var currentUser = members.first(where: { $0.isCurrentUser || $0.id == currentUserId }) ?? createCurrentUserMember()
        
        let today = Calendar.current.startOfDay(for: now)
        let dayData = await SoloModeDataService.shared.getDayData(for: today)
        
        currentUser.id = currentUserId
        currentUser.isCurrentUser = true
        currentUser.relationship = "You"
        currentUser.energyCurve = dayData.energyData
        currentUser.activities = dayData.actions
        currentUser.totalActivities = dayData.actions.count
        currentUser.waterCount = dayData.waterCount
        currentUser.mealCount = dayData.mealCount
        currentUser.workoutCount = dayData.workoutCount
        currentUser.exerciseMinutes = ExerciseTrackingManager.shared.exerciseSessions
            .filter { Calendar.current.isDate($0.startDate, inSameDayAs: today) }
            .reduce(0) { $0 + $1.durationMinutes }
        
        let calendar = Calendar.current
        if let sleepRecord = HealthKitManager.shared.dailySleepData.first(where: { record in
            calendar.isDate(record.date, inSameDayAs: today)
        }) {
            currentUser.sleepHours = sleepRecord.duration / 3600.0
        }
        
        currentUser.wakeTime = UserPreferencesManager.shared.wakeTime
        currentUser.sleepTime = UserPreferencesManager.shared.sleepTime
        currentUser.timeZoneIdentifier = TimeZone.current.identifier
        
        if let idx = members.firstIndex(where: { $0.isCurrentUser || $0.id == currentUserId }) {
            members[idx] = currentUser
        } else {
            members.insert(currentUser, at: 0)
        }
        saveFamilyMembers(cleanupDuplicateMembers(members))
        NotificationCenter.default.post(name: .familyMemberActivityUpdated, object: nil)
        
        do {
            try await cloudKitService.saveFamilyMemberSync(currentUser)
        } catch {
            AppLogger.warning("[FamilyMode] Failed to mirror refreshed current user snapshot: \(error)", category: .general)
        }
        
        do {
            try await cloudKitService.saveFamilyMember(currentUser)
        } catch {
            AppLogger.warning("[FamilyMode] Failed to save refreshed current user snapshot to private DB: \(error)", category: .general)
        }
    }
    
    /// Remove a challenge
    func removeChallenge(challengeId: String) {
        var challenges = getChallenges()
        challenges.removeAll { $0.id == challengeId }
        saveChallenges(challenges)
        
        // Mark as deleted so sync won't re-add it from CloudKit
        CloudSyncService.markChallengeDeleted(challengeId)
        ChallengeNotificationService.shared.clearNotificationTracking(for: challengeId)
        
        // Also remove from family member records
        var members = getFamilyMembers()
        
        for index in members.indices {
            members[index].ownedChallenges.removeAll { $0.id == challengeId }
            members[index].participatingChallengeIds.removeAll { $0 == challengeId }
        }
        saveFamilyMembers(members)
        
        // Sync current user's member record to remove challenge references
        let currentUserId = UserPreferencesManager.shared.userId
        Task {
            if let currentUser = members.first(where: { $0.isCurrentUser || $0.id == currentUserId }) {
                do {
                    try await cloudKitService.saveFamilyMember(currentUser)
                } catch {
                    // Non-critical — tombstone prevents reappearance
                }
            }
            
            do {
                try await cloudKitService.deleteChallenge(challengeId: challengeId)
                AppLogger.info("[FamilyMode] Successfully deleted challenge \(challengeId) from CloudKit", category: .general)
            } catch {
                // May fail if record doesn't exist or belongs to another user
            }
        }
    }
    
    /// Clear all family members (except current user) - used for admin cleanup
    func clearAllFamilyMembers() {
        let members = getFamilyMembers()
        let currentUserId = UserPreferencesManager.shared.userId
        
        // Keep only current user
        let currentUser = members.first { $0.id == currentUserId } ?? createCurrentUserMember()
        saveFamilyMembers([currentUser])
        
        // Delete all other members from CloudKit
        Task {
            for member in members where member.id != currentUserId {
                do {
                    try await cloudKitService.deleteFamilyMember(memberId: member.id)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to delete member \(member.id) from CloudKit: \(error)", category: .general)
                }
            }
        }
        
        AppLogger.info("[FamilyMode] Cleared all family members (kept current user)", category: .general)
    }
    
    /// Leave the family completely - removes current user from CloudKit (private + public),
    /// clears all local family data (members, challenges, invites),
    /// and resets to a clean standalone state.
    func leaveFamilyCompletely() {
        let currentUserId = UserPreferencesManager.shared.userId
        
        // 1. Clear all local data
        saveFamilyMembers([createCurrentUserMember()])
        saveChallenges([])
        saveInvites([])
        
        // 2. Remove current user from CloudKit (private DB, public sync, and FamilyJoin records)
        Task {
            do {
                try await cloudKitService.deleteFamilyMember(memberId: currentUserId)
                AppLogger.info("[FamilyMode] Removed current user from private CloudKit DB", category: .general)
            } catch {
                AppLogger.error("[FamilyMode] Failed to remove from private CloudKit DB: \(error)", category: .general)
            }
            
            do {
                try await cloudKitService.deleteFamilyMemberSync(memberId: currentUserId)
                AppLogger.info("[FamilyMode] Removed current user from public sync DB", category: .general)
            } catch {
                AppLogger.error("[FamilyMode] Failed to remove from public sync DB: \(error)", category: .general)
            }
            
            do {
                try await cloudKitService.deleteFamilyJoins(memberId: currentUserId)
                AppLogger.info("[FamilyMode] Removed FamilyJoin records", category: .general)
            } catch {
                AppLogger.error("[FamilyMode] Failed to remove FamilyJoin records: \(error)", category: .general)
            }
        }
        
        AppLogger.info("[FamilyMode] Left family completely - all local data cleared", category: .general)
    }
    
    /// Clear all challenges
    func clearAllChallenges() {
        let challenges = getChallenges()
        saveChallenges([])
        
        // Also remove challenges from family member records
        var members = getFamilyMembers()
        
        for index in members.indices {
            members[index].ownedChallenges = []
            members[index].participatingChallengeIds = []
        }
        saveFamilyMembers(members)
        
        // Delete all challenges from CloudKit
        Task {
            for challenge in challenges {
                do {
                    try await cloudKitService.deleteChallenge(challengeId: challenge.id)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to delete challenge \(challenge.id) from CloudKit: \(error)", category: .general)
                }
            }
            
            // Update member records in CloudKit
            for member in members {
                do {
                    try await cloudKitService.saveFamilyMember(member)
                } catch {
                    AppLogger.error("[FamilyMode] Failed to update member \(member.id) in CloudKit: \(error)", category: .general)
                }
            }
        }
        
        AppLogger.info("[FamilyMode] Cleared all challenges", category: .general)
    }
    
    // MARK: - Private Helpers
    
    func saveFamilyMembers(_ members: [FamilyMemberActivity]) {
        if let data = try? JSONEncoder().encode(members) {
            userDefaults.set(data, forKey: familyMembersKey)
        }
    }
    
    func saveChallenges(_ challenges: [FamilyChallenge]) {
        if let data = try? JSONEncoder().encode(challenges) {
            userDefaults.set(data, forKey: challengesKey)
        }
    }
    
    func saveInvites(_ invites: [FamilyInvite]) {
        if let data = try? JSONEncoder().encode(invites) {
            userDefaults.set(data, forKey: invitesKey)
        }
    }
    
    private func createCurrentUserMember() -> FamilyMemberActivity {
        // Create default energy curve (will be updated with real data)
        var energyPoints: [EnergyPoint] = []
        for hour in 0..<24 {
            energyPoints.append(EnergyPoint(hour: hour, energy: 50.0))
        }
        
        // CRITICAL: Use the actual user ID so cleanup can match this member
        let currentUserId = UserPreferencesManager.shared.userId
        let currentUserName = UserPreferencesManager.shared.userName.isEmpty ? "You" : UserPreferencesManager.shared.userName
        
        return FamilyMemberActivity(
            id: currentUserId,
            name: currentUserName,
            avatar: "👤",
            relationship: "You",
            isCurrentUser: true,
            energyCurve: energyPoints,
            activities: [],
            totalActivities: 0,
            waterCount: 0,
            mealCount: 0,
            workoutCount: 0,
            exerciseMinutes: 0,
            sleepHours: 0.0,
            lightMinutes: 0,
            movementMinutes: 0,
            focusMinutes: 0,
            recoveryMinutes: 0,
            coffeeCount: 0,
            wakeTime: nil,
            sleepTime: nil,
            colorName: "blue",
            timeZoneIdentifier: TimeZone.current.identifier
        )
    }
    
    
    /// Update an existing family member's data in-place (used by sync)
    func updateFamilyMember(_ updatedMember: FamilyMemberActivity) {
        var members = getFamilyMembers()
        if let index = members.firstIndex(where: { $0.id == updatedMember.id }) {
            members[index] = updatedMember
            saveFamilyMembers(members)
        }
    }
}

