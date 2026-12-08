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
    /// All family health data lives in a CKShare-protected zone (private DB for owner, shared DB for participants).
    /// Only invite records remain in the public DB for discovery.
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
        let hasFamilyZone = FamilyZoneManager.shared.hasFamilyZone()
        
        // 2. Save current user snapshot to family zone
        if hasFamilyZone,
           let currentUser = localMembers.first(where: { $0.isCurrentUser || $0.id == currentUserId }) {
            await mirrorCurrentUserToFamilyZone(currentUser, syncPrefix: syncPrefix)
        }
        
        // 3. Fetch all family members from the shared zone
        var zoneMembers: [FamilyMemberActivity] = []
        if hasFamilyZone {
            do {
                zoneMembers = try await cloudKitService.fetchFamilyZoneMembers()
                AppLogger.info("\(syncPrefix) Fetched \(zoneMembers.count) members from family zone", category: .general)
            } catch {
                AppLogger.warning("\(syncPrefix) Failed to fetch members from family zone: \(error)", category: .general)
            }
        }
        
        // 4. Merge: current user from local (has HealthKit data), remote members from zone
        var mergedMembers: [FamilyMemberActivity] = []
        var addedIds = Set<String>()
        
        if let currentUser = localMembers.first(where: { $0.isCurrentUser || $0.id == currentUserId }) {
            mergedMembers.append(currentUser)
            addedIds.insert(currentUser.id)
        }
        
        for zoneMember in zoneMembers {
            if addedIds.contains(zoneMember.id) { continue }
            
            // Preserve locally-stored UI fields (relationship, colorName, needsNudge)
            if let localMember = localMembers.first(where: { $0.id == zoneMember.id }) {
                var merged = zoneMember
                merged.email = localMember.email
                merged.relationship = localMember.relationship
                merged.needsNudge = localMember.needsNudge
                merged.colorName = localMember.colorName
                mergedMembers.append(merged)
            } else {
                mergedMembers.append(zoneMember)
            }
            addedIds.insert(zoneMember.id)
        }
        
        // Keep local-only members not yet in zone (recently added, pending first sync)
        for localMember in localMembers {
            if !addedIds.contains(localMember.id) {
                mergedMembers.append(localMember)
                addedIds.insert(localMember.id)
            }
        }
        
        // 5. Clean up duplicates and save locally
        let cleanedMembers = familyService.cleanupDuplicateMembers(mergedMembers)
        familyService.saveFamilyMembers(cleanedMembers)
        AppLogger.info("\(syncPrefix) Saved \(cleanedMembers.count) merged members to local storage", category: .general)
        
        // 6. Fetch and process nudges from family zone
        if hasFamilyZone {
            do {
                let nudges = try await cloudKitService.fetchFamilyZoneNudges(recipientId: currentUserId)
                var latestNudge: NudgeData?
                
                for (nudge, senderId, senderName, recordId) in nudges {
                    if senderId != currentUserId {
                        AppLogger.info("\(syncPrefix) Received nudge from \(senderName): \(nudge.message)", category: .general)

                        FamilyNotificationService.shared.sendLocalNudgeNotification(
                            type: nudge.type,
                            from: senderName
                        )

                        if latestNudge == nil || nudge.timestamp > latestNudge!.timestamp {
                            latestNudge = nudge
                        }
                    }

                    // Delete processed nudge record to keep the zone tidy.
                    do {
                        try await cloudKitService.deleteFamilyZoneNudge(recordId: recordId)
                    } catch {
                        AppLogger.warning("\(syncPrefix) Failed to delete processed nudge: \(error)", category: .general)
                    }
                }

                // Persist the latest nudge into the recipient's shared member record
                // so multiple devices remain consistent even after we delete the nudge record.
                if let latestNudge {
                    var members = familyService.getFamilyMembers()
                    if let idx = members.firstIndex(where: { $0.id == currentUserId }) {
                        members[idx].needsNudge = latestNudge
                        familyService.saveFamilyMembers(members)
                        do {
                            try await cloudKitService.saveFamilyZoneMember(members[idx])
                        } catch {
                            AppLogger.warning("\(syncPrefix) Failed to persist needsNudge to family zone: \(error)", category: .general)
                        }
                    }
                }
            } catch {
                AppLogger.warning("\(syncPrefix) Failed to fetch zone nudges: \(error)", category: .general)
            }
            
            // Cleanup old nudges
            do {
                try await cloudKitService.cleanupFamilyZoneNudges()
            } catch {
                AppLogger.warning("\(syncPrefix) Failed zone nudge cleanup: \(error)", category: .general)
            }
        }
        
        // 7. Sync challenges from family zone
        if hasFamilyZone {
            var zoneChallenges: [FamilyChallenge] = []
            do {
                zoneChallenges = try await cloudKitService.fetchFamilyZoneChallenges()
                AppLogger.info("\(syncPrefix) Fetched \(zoneChallenges.count) challenges from family zone", category: .general)
            } catch {
                AppLogger.warning("\(syncPrefix) Failed to fetch zone challenges: \(error)", category: .general)
            }
            
            let localChallenges = familyService.getChallenges()
            let deletedIds = Self.loadDeletedChallengeIds()
            
            // Merge: zone wins over local, skip tombstoned
            var allValidChallenges: [FamilyChallenge] = []
            var processedChallengeIds = Set<String>()
            
            for challenge in zoneChallenges {
                guard !deletedIds.contains(challenge.id) else { continue }
                allValidChallenges.append(challenge)
                processedChallengeIds.insert(challenge.id)
            }
            for challenge in localChallenges {
                guard !deletedIds.contains(challenge.id) else { continue }
                if !processedChallengeIds.contains(challenge.id) {
                    allValidChallenges.append(challenge)
                    processedChallengeIds.insert(challenge.id)
                }
            }
            
            familyService.saveChallenges(allValidChallenges)
            AppLogger.info("\(syncPrefix) Saved \(allValidChallenges.count) merged challenges (filtered \(deletedIds.count) deleted)", category: .general)
        }
        
        // 8. Sync invites (still uses public DB for discovery)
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
    
    /// Save current user data to the family zone with retry logic.
    private func mirrorCurrentUserToFamilyZone(_ currentUser: FamilyMemberActivity, syncPrefix: String) async {
        let maxAttempts = 3
        
        for attempt in 1...maxAttempts {
            do {
                try await cloudKitService.saveFamilyZoneMember(currentUser)
                if attempt > 1 {
                    AppLogger.info("\(syncPrefix) Saved current user to family zone after retry \(attempt)", category: .general)
                } else {
                    AppLogger.info("\(syncPrefix) Saved current user data to family zone", category: .general)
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
                    AppLogger.warning("\(syncPrefix) Failed to save current user to family zone: \(error)", category: .general)
                    return
                }
                
                let fallbackDelay = pow(2.0, Double(attempt - 1))
                let delaySeconds = error.retryAfterSeconds ?? fallbackDelay
                AppLogger.warning("\(syncPrefix) Zone mirror retry \(attempt + 1)/\(maxAttempts) in \(String(format: "%.1f", delaySeconds))s (\(error.code.rawValue))", category: .general)
                
                try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            } catch {
                guard attempt < maxAttempts else {
                    AppLogger.warning("\(syncPrefix) Failed to save current user to family zone: \(error)", category: .general)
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
    
    // MARK: - Real-time Updates Setup
    
    /// Set up CloudKit subscriptions for real-time updates.
    /// Uses a single zone subscription on the family zone to receive all member/challenge/nudge changes.
    func setupSubscriptions() async throws {
        // Subscribe to family zone changes (covers members, challenges, and nudges)
        try await FamilyZoneManager.shared.subscribeToFamilyZone()
        
        // Schema readiness diagnostics (best-effort logging only)
        if !didRunSchemaHealthCheck {
            didRunSchemaHealthCheck = true
            let userId = UserPreferencesManager.shared.userId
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

