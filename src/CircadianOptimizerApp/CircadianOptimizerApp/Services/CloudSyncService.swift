import Foundation
import CloudKit

// MARK: - Cloud Sync Service
/// Handles syncing family data between local storage and CloudKit
@MainActor
class CloudSyncService: ObservableObject {
    static let shared = CloudSyncService()
    
    private let cloudKitService = CloudKitService.shared
    // Lazy access to avoid circular dependency with FamilyModeService
    private var familyService: FamilyModeService {
        FamilyModeService.shared
    }
    
    @Published var isSyncing = false
    @Published var lastSyncDate: Date?
    @Published var syncError: String?
    private var didRunSchemaHealthCheck = false
    
    private init() {}
    
    // MARK: - Sync Operations
    
    /// Sync all family data with CloudKit.
    /// Uses public DB for cross-user member data sharing and nudges,
    /// private DB for personal backup and multi-device sync.
    func syncFamilyData(trigger: String = "unspecified", syncId: String = UUID().uuidString) async throws {
        let startedAt = Date()
        let syncPrefix = "[CloudSync][\(syncId.prefix(8))][\(trigger)]"
        AppLogger.info("\(syncPrefix) Starting family sync", category: .general)
        
        isSyncing = true
        syncError = nil
        defer { isSyncing = false }
        
        // 1. Check CloudKit account status
        let accountStatus = try await cloudKitService.checkAccountStatus()
        guard accountStatus == .available else {
            AppLogger.warning("\(syncPrefix) CloudKit account unavailable: \(accountStatus.rawValue)", category: .general)
            throw CloudKitError.accountNotAvailable
        }
        
        let currentUserId = UserPreferencesManager.shared.userId
        let localMembers = familyService.getFamilyMembers()
        
        // 2. Mirror current user data to public DB for family members to read
        if let currentUser = localMembers.first(where: { $0.isCurrentUser || $0.id == currentUserId }) {
            await mirrorCurrentUserToPublicDB(currentUser, syncPrefix: syncPrefix)
            
            do {
                try await cloudKitService.saveFamilyMember(currentUser)
            } catch {
                AppLogger.warning("[CloudSync] Failed to save current user to private DB: \(error)", category: .general)
            }
        }
        
        // 3. Discover new family members via FamilyJoin records in public DB
        var knownRemoteIds = Set(localMembers.filter { !$0.isCurrentUser && $0.id != currentUserId }.map { $0.id })
        
        do {
            let joins = try await cloudKitService.fetchFamilyJoins(forInviterId: currentUserId)
            for join in joins {
                if !knownRemoteIds.contains(join.joinerId) && join.joinerId != currentUserId {
                    knownRemoteIds.insert(join.joinerId)
                    AppLogger.info("[CloudSync] Discovered new family member via FamilyJoin: \(join.joinerName) (\(join.joinerId))", category: .general)
                }
            }
        } catch {
            AppLogger.warning("\(syncPrefix) Failed to fetch FamilyJoin records: \(error)", category: .general)
        }
        
        // 4. Fetch remote members' latest data from public DB
        var publicMembers: [FamilyMemberActivity] = []
        if !knownRemoteIds.isEmpty {
            do {
                publicMembers = try await cloudKitService.fetchFamilyMembersSync(memberIds: Array(knownRemoteIds))
                AppLogger.info("\(syncPrefix) Fetched \(publicMembers.count) members from public DB (requested \(knownRemoteIds.count))", category: .general)
            } catch {
                AppLogger.warning("\(syncPrefix) Failed to fetch members from public DB: \(error)", category: .general)
            }
        }
        
        // 5. Merge: current user from local (has HealthKit data), remote members from public DB
        var mergedMembers: [FamilyMemberActivity] = []
        var addedIds = Set<String>()
        
        if let currentUser = localMembers.first(where: { $0.isCurrentUser || $0.id == currentUserId }) {
            mergedMembers.append(currentUser)
            addedIds.insert(currentUser.id)
        }
        
        for publicMember in publicMembers {
            if addedIds.contains(publicMember.id) { continue }
            
            // Preserve locally-stored fields (relationship, colorName, needsNudge, challenges)
            if let localMember = localMembers.first(where: { $0.id == publicMember.id }) {
                var merged = publicMember
                merged.email = localMember.email
                merged.relationship = localMember.relationship
                merged.needsNudge = localMember.needsNudge
                merged.colorName = localMember.colorName
                merged.ownedChallenges = localMember.ownedChallenges
                merged.participatingChallengeIds = localMember.participatingChallengeIds
                mergedMembers.append(merged)
            } else {
                mergedMembers.append(publicMember)
            }
            addedIds.insert(publicMember.id)
        }
        
        // Keep local-only members not yet found in public DB (recently added, pending first sync)
        for localMember in localMembers {
            if !addedIds.contains(localMember.id) {
                mergedMembers.append(localMember)
                addedIds.insert(localMember.id)
            }
        }
        
        // 6. Clean up duplicates and save locally
        let cleanedMembers = familyService.cleanupDuplicateMembers(mergedMembers)
        familyService.saveFamilyMembers(cleanedMembers)
        AppLogger.info("\(syncPrefix) Saved \(cleanedMembers.count) merged members to local storage", category: .general)
        
        // 7. Fetch and process public nudges for current user
        do {
            let nudges = try await cloudKitService.fetchPublicNudges(recipientId: currentUserId)
            var processedNudgeIds = Self.loadProcessedNudgeIds()
            
            for (nudge, senderId, senderName, recordId) in nudges {
                let recordName = recordId.recordName
                
                // Skip already-processed nudges (couldn't be deleted due to permissions)
                if processedNudgeIds.contains(recordName) {
                    continue
                }
                
                // Skip nudges sent by the current user
                if senderId == currentUserId {
                    do { try await cloudKitService.deletePublicNudge(recordId: recordId) } catch {}
                    processedNudgeIds.insert(recordName)
                    continue
                }
                
                AppLogger.info("[CloudSync] Received nudge from \(senderName): \(nudge.message)", category: .general)
                
                FamilyNotificationService.shared.sendLocalNudgeNotification(
                    type: nudge.type,
                    from: senderName
                )
                
                // Mark as processed locally (even if delete fails)
                processedNudgeIds.insert(recordName)
                
                // Attempt delete — will only succeed if we created the record
                do {
                    try await cloudKitService.deletePublicNudge(recordId: recordId)
                    processedNudgeIds.remove(recordName)
                } catch {
                    // Expected: recipient can't delete records created by sender
                }
            }
            
            Self.saveProcessedNudgeIds(processedNudgeIds)
        } catch {
            AppLogger.warning("\(syncPrefix) Failed to fetch public nudges: \(error)", category: .general)
        }
        
        // 7b. Sender cleanup: delete own sent nudges that recipients have likely seen
        do {
            try await cloudKitService.cleanupSentNudges(senderId: currentUserId)
        } catch {
            // Non-critical — old sent nudges will just stay
            AppLogger.warning("\(syncPrefix) Failed sent nudge cleanup: \(error)", category: .general)
        }
        
        // 8. Sync challenges — fetch from private DB, public DB, and local
        var privateChallenges: [FamilyChallenge] = []
        do {
            privateChallenges = try await cloudKitService.fetchChallenges()
            AppLogger.info("\(syncPrefix) Fetched \(privateChallenges.count) challenges from private DB", category: .general)
        } catch {
            AppLogger.warning("\(syncPrefix) Failed to fetch private challenges: \(error)", category: .general)
        }
        
        // Fetch public challenges where current user is a participant
        var publicChallenges: [FamilyChallenge] = []
        do {
            publicChallenges = try await cloudKitService.fetchPublicChallenges(participantId: currentUserId)
            AppLogger.info("\(syncPrefix) Fetched \(publicChallenges.count) challenges from public DB", category: .general)
        } catch {
            AppLogger.warning("\(syncPrefix) Failed to fetch public challenges: \(error)", category: .general)
        }
        
        let localChallenges = familyService.getChallenges()
        let deletedIds = Self.loadDeletedChallengeIds()
        
        // Merge all challenge sources, preferring public > private > local
        // Skip any challenges the user has intentionally deleted (tombstoned)
        var allValidChallenges: [FamilyChallenge] = []
        var processedChallengeIds = Set<String>()
        
        for challenge in publicChallenges {
            guard !deletedIds.contains(challenge.id) else { continue }
            allValidChallenges.append(challenge)
            processedChallengeIds.insert(challenge.id)
        }
        for challenge in privateChallenges {
            guard !deletedIds.contains(challenge.id) else { continue }
            if !processedChallengeIds.contains(challenge.id) {
                allValidChallenges.append(challenge)
                processedChallengeIds.insert(challenge.id)
            }
        }
        for challenge in localChallenges {
            guard !deletedIds.contains(challenge.id) else { continue }
            if !processedChallengeIds.contains(challenge.id) {
                allValidChallenges.append(challenge)
                processedChallengeIds.insert(challenge.id)
            }
        }
        
        familyService.saveChallenges(allValidChallenges)
        AppLogger.info("\(syncPrefix) Saved \(allValidChallenges.count) merged challenges to local storage (filtered \(deletedIds.count) deleted)", category: .general)
        
        // 9. Sync invites
        do {
            try await syncInvites()
            AppLogger.info("\(syncPrefix) Successfully synced invites", category: .general)
        } catch {
            AppLogger.warning("\(syncPrefix) Failed to sync invites: \(error)", category: .general)
        }
        
        lastSyncDate = Date()
        let elapsedMs = Int(Date().timeIntervalSince(startedAt) * 1000)
        AppLogger.info("\(syncPrefix) Sync finished in \(elapsedMs)ms", category: .general)
    }
    
    private func mirrorCurrentUserToPublicDB(_ currentUser: FamilyMemberActivity, syncPrefix: String) async {
        let maxAttempts = 3
        
        for attempt in 1...maxAttempts {
            do {
                try await cloudKitService.saveFamilyMemberSync(currentUser)
                if attempt > 1 {
                    AppLogger.info("\(syncPrefix) Mirrored current user to public DB after retry \(attempt)", category: .general)
                } else {
                    AppLogger.info("\(syncPrefix) Mirrored current user data to public DB", category: .general)
                }
                return
            } catch let error as CKError {
                let retriableCodes: Set<CKError.Code> = [
                    .networkFailure,
                    .networkUnavailable,
                    .serviceUnavailable,
                    .requestRateLimited,
                    .zoneBusy
                ]
                
                guard retriableCodes.contains(error.code), attempt < maxAttempts else {
                    AppLogger.warning("\(syncPrefix) Failed to mirror current user to public DB: \(error)", category: .general)
                    return
                }
                
                let fallbackDelay = pow(2.0, Double(attempt - 1))
                let delaySeconds = error.retryAfterSeconds ?? fallbackDelay
                AppLogger.warning("\(syncPrefix) Mirror retry \(attempt + 1)/\(maxAttempts) in \(String(format: "%.1f", delaySeconds))s (\(error.code.rawValue))", category: .general)
                
                try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            } catch {
                guard attempt < maxAttempts else {
                    AppLogger.warning("\(syncPrefix) Failed to mirror current user to public DB: \(error)", category: .general)
                    return
                }
                
                let delaySeconds = pow(2.0, Double(attempt - 1))
                try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            }
        }
    }
    
    /// Sync invites
    func syncInvites() async throws {
        let localInvites = familyService.getInvites()

        // Fetch all invites from CloudKit
        let cloudInvites = try await cloudKitService.fetchAllInvites()

        // Merge invites (cloud wins for conflicts)
        let mergedInvites = mergeInvites(local: localInvites, cloud: cloudInvites)

        // Save merged invites locally
        familyService.saveInvites(mergedInvites)

        // Upload local invites that don't exist in cloud
        for invite in localInvites {
            if !cloudInvites.contains(where: { $0.id == invite.id }) {
                try await cloudKitService.createInvite(invite)
            }
        }
    }
    
    // MARK: - Merge Logic
    
    /// Smart merge: local wins for current user (has latest HealthKit data),
    /// cloud wins for remote members (has their latest uploaded data)
    private func mergeMembersSmartly(local: [FamilyMemberActivity], cloud: [FamilyMemberActivity]) -> [FamilyMemberActivity] {
        let currentUserId = UserPreferencesManager.shared.userId
        var merged: [FamilyMemberActivity] = []
        var processedIds = Set<String>()
        
        // For current user: prefer local data (has latest HealthKit/local metrics)
        if let localCurrentUser = local.first(where: { $0.id == currentUserId || $0.isCurrentUser }) {
            merged.append(localCurrentUser)
            processedIds.insert(localCurrentUser.id)
        }
        
        // For remote members: prefer cloud data (has their latest uploaded metrics)
        for cloudMember in cloud {
            if !processedIds.contains(cloudMember.id) {
                merged.append(cloudMember)
                processedIds.insert(cloudMember.id)
            }
        }
        
        // Add any local members not yet in merged (e.g., recently invited but not yet synced)
        for localMember in local {
            if !processedIds.contains(localMember.id) {
                merged.append(localMember)
                processedIds.insert(localMember.id)
            }
        }
        
        return merged
    }
    
    /// Legacy merge: cloud wins for all members
    private func mergeMembers(local: [FamilyMemberActivity], cloud: [FamilyMemberActivity]) -> [FamilyMemberActivity] {
        var merged: [FamilyMemberActivity] = []
        var processedIds = Set<String>()
        
        // Add cloud members first (newer data wins)
        for cloudMember in cloud {
            merged.append(cloudMember)
            processedIds.insert(cloudMember.id)
        }
        
        // Add local members that don't exist in cloud
        for localMember in local {
            if !processedIds.contains(localMember.id) {
                merged.append(localMember)
            }
        }
        
        return merged
    }
    
    private func mergeChallenges(local: [FamilyChallenge], cloud: [FamilyChallenge]) -> [FamilyChallenge] {
        var merged: [FamilyChallenge] = []
        var processedIds = Set<String>()
        
        // Add cloud challenges first (newer data wins)
        for cloudChallenge in cloud {
            merged.append(cloudChallenge)
            processedIds.insert(cloudChallenge.id)
        }
        
        // Add local challenges that don't exist in cloud
        for localChallenge in local {
            if !processedIds.contains(localChallenge.id) {
                merged.append(localChallenge)
            }
        }
        
        return merged
    }

    private func mergeInvites(local: [FamilyInvite], cloud: [FamilyInvite]) -> [FamilyInvite] {
        var merged: [FamilyInvite] = []
        var processedIds = Set<String>()
        let localById = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for cloudInvite in cloud {
            // If the user explicitly declined/cancelled locally, respect that over cloud
            if let localVersion = localById[cloudInvite.id],
               localVersion.status == .declined || localVersion.status == .expired {
                merged.append(localVersion)
            } else {
                merged.append(cloudInvite)
            }
            processedIds.insert(cloudInvite.id)
        }

        // Add local invites that don't exist in cloud
        for localInvite in local {
            if !processedIds.contains(localInvite.id) {
                merged.append(localInvite)
            }
        }

        return merged
    }

    // MARK: - Deleted Challenge Tombstones
    
    private static let deletedChallengeIdsKey = "deletedChallengeIds"
    
    nonisolated static func loadDeletedChallengeIds() -> Set<String> {
        let array = UserDefaults.standard.stringArray(forKey: deletedChallengeIdsKey) ?? []
        return Set(array)
    }
    
    nonisolated static func markChallengeDeleted(_ challengeId: String) {
        var ids = loadDeletedChallengeIds()
        ids.insert(challengeId)
        let trimmed = ids.count > 100 ? Set(ids.sorted().suffix(100)) : ids
        UserDefaults.standard.set(Array(trimmed), forKey: deletedChallengeIdsKey)
    }
    
    nonisolated static func clearDeletedChallenge(_ challengeId: String) {
        var ids = loadDeletedChallengeIds()
        ids.remove(challengeId)
        UserDefaults.standard.set(Array(ids), forKey: deletedChallengeIdsKey)
    }
    
    // MARK: - Processed Nudge Tracking
    
    private static let processedNudgeIdsKey = "processedNudgeRecordIds"
    
    private static func loadProcessedNudgeIds() -> Set<String> {
        let array = UserDefaults.standard.stringArray(forKey: processedNudgeIdsKey) ?? []
        return Set(array)
    }
    
    private static func saveProcessedNudgeIds(_ ids: Set<String>) {
        // Keep only last 200 entries to prevent unbounded growth
        let trimmed = ids.count > 200 ? Set(ids.sorted().suffix(200)) : ids
        UserDefaults.standard.set(Array(trimmed), forKey: processedNudgeIdsKey)
    }
    
    // MARK: - Real-time Updates Setup
    
    /// Set up CloudKit subscriptions for real-time updates
    func setupSubscriptions() async throws {
        // Subscribe to family member updates (private DB, for multi-device sync)
        try await cloudKitService.subscribeToFamilyUpdates()
        
        // Subscribe to challenge updates (private DB)
        try await cloudKitService.subscribeToChallenges()
        
        let userId = UserPreferencesManager.shared.userId
        
        // Subscribe to public nudges (public DB, for cross-user nudge delivery)
        try await cloudKitService.subscribeToPublicNudges(recipientId: userId)
        
        // Subscribe to public challenges (public DB, for cross-user challenge sharing)
        try await cloudKitService.subscribeToPublicChallenges(participantId: userId)
        
        // Schema readiness diagnostics (best-effort logging only)
        if !didRunSchemaHealthCheck {
            didRunSchemaHealthCheck = true
            await cloudKitService.logSchemaHealthCheck(for: userId)
        }
    }
    
    // MARK: - Handle Remote Notifications
    
    /// Handle CloudKit remote notification
    func handleRemoteNotification(_ userInfo: [AnyHashable: Any]) {
        guard let notification = CKNotification(fromRemoteNotificationDictionary: userInfo) else {
            return
        }
        
        // Trigger sync when notification received
        Task {
            do {
                try await syncFamilyData(trigger: "cloudSyncRemoteNotification")
            } catch {
                syncError = error.localizedDescription
            }
        }
    }
}

