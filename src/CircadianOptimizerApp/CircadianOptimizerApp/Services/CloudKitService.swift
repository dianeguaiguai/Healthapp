import Foundation
import CloudKit

// MARK: - CloudKit Service
/// Manages CloudKit operations for family mode data sync
class CloudKitService {
    static let shared = CloudKitService()
    
    private let container: CKContainer
    private let privateDatabase: CKDatabase
    private let sharedDatabase: CKDatabase
    private let publicDatabase: CKDatabase
    
    // Record Types
    enum RecordType: String {
        case familyMember = "FamilyMember"
        case familyInvite = "FamilyInvite"
        case familyChallenge = "FamilyChallenge"
        case nudge = "Nudge"
        case historicalEnergyScore = "HistoricalEnergyScore"
        case historicalHealthAction = "HistoricalHealthAction"
        case userPreferences = "UserPreferences"
        case familyMemberSync = "FamilyMemberSync"
        case familyJoin = "FamilyJoin"
        case publicNudge = "PublicNudge"
        case publicChallenge = "PublicChallenge"
    }
    
    private init() {
        // CloudKit container identifier - matches bundle identifier: com.CircadianOptimizerApp
        container = CKContainer(identifier: "iCloud.com.CircadianOptimizerApp")
        privateDatabase = container.privateCloudDatabase
        sharedDatabase = container.sharedCloudDatabase
        publicDatabase = container.publicCloudDatabase
    }
    
    // MARK: - Account Status
    
    /// Check CloudKit account status
    func checkAccountStatus() async throws -> CKAccountStatus {
        return try await container.accountStatus()
    }
    
    /// Get current user's CloudKit record ID
    func getCurrentUserRecordID() async throws -> CKRecord.ID? {
        return try await container.userRecordID()
    }
    
    // MARK: - Family Members
    
    /// Save or update a family member to CloudKit (fetch-first upsert)
    func saveFamilyMember(_ member: FamilyMemberActivity) async throws {
        let recordID = CKRecord.ID(recordName: member.id)
        
        // Fetch existing record first to avoid "record to insert already exists"
        let record: CKRecord
        if let existing = try? await privateDatabase.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: RecordType.familyMember.rawValue, recordID: recordID)
        }
        
        // Apply all member fields to the record
        record["name"] = member.name
        record["avatar"] = member.avatar
        record["email"] = member.email
        record["relationship"] = member.relationship
        record["isCurrentUser"] = member.isCurrentUser
        record["colorName"] = member.colorName
        record["timeZoneIdentifier"] = member.timeZoneIdentifier
        record["totalActivities"] = member.totalActivities
        record["waterCount"] = member.waterCount
        record["mealCount"] = member.mealCount
        record["workoutCount"] = member.workoutCount
        record["exerciseMinutes"] = member.exerciseMinutes
        record["sleepHours"] = member.sleepHours
        record["lightMinutes"] = member.lightMinutes
        record["movementMinutes"] = member.movementMinutes
        record["focusMinutes"] = member.focusMinutes
        record["recoveryMinutes"] = member.recoveryMinutes
        record["coffeeCount"] = member.coffeeCount
        record["wakeTime"] = member.wakeTime
        record["sleepTime"] = member.sleepTime
        record["lastUpdated"] = Date()
        
        if let energyData = try? JSONEncoder().encode(member.energyCurve), !member.energyCurve.isEmpty {
            record["energyCurve"] = energyData
        }
        if let activitiesData = try? JSONEncoder().encode(member.activities), !member.activities.isEmpty {
            record["activities"] = activitiesData
        }
        if let nudge = member.needsNudge, let nudgeData = try? JSONEncoder().encode(nudge) {
            record["needsNudge"] = nudgeData
        } else {
            record["needsNudge"] = nil
        }
        if let challengesData = try? JSONEncoder().encode(member.ownedChallenges) {
            record["ownedChallenges"] = challengesData
        }
        record["participatingChallengeIds"] = member.participatingChallengeIds
        
        do {
            try await privateDatabase.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            // Rare race condition — refetch and retry once
            guard let freshRecord = try? await privateDatabase.record(for: recordID) else { throw error }
            freshRecord["name"] = member.name
            freshRecord["avatar"] = member.avatar
            freshRecord["email"] = member.email
            freshRecord["relationship"] = member.relationship
            freshRecord["isCurrentUser"] = member.isCurrentUser
            freshRecord["totalActivities"] = member.totalActivities
            freshRecord["waterCount"] = member.waterCount
            freshRecord["mealCount"] = member.mealCount
            freshRecord["workoutCount"] = member.workoutCount
            freshRecord["exerciseMinutes"] = member.exerciseMinutes
            freshRecord["sleepHours"] = member.sleepHours
            freshRecord["lastUpdated"] = Date()
            try await privateDatabase.save(freshRecord)
        }
    }
    
    /// Fetch all family members from CloudKit (including shared records)
    func fetchFamilyMembers() async throws -> [FamilyMemberActivity] {
        var members: [FamilyMemberActivity] = []
        
        // 1. Fetch from private database (records owned by current user)
        let privateQuery = CKQuery(
            recordType: RecordType.familyMember.rawValue,
            predicate: NSPredicate(value: true)
        )
        let privateResults = try await privateDatabase.records(matching: privateQuery)
        let privateMembers = try privateResults.matchResults.compactMap {
            try $0.1.get().toFamilyMember()
        }
        members.append(contentsOf: privateMembers)
        
        // 2. Fetch from shared database (records shared with current user)
        let sharedQuery = CKQuery(
            recordType: RecordType.familyMember.rawValue,
            predicate: NSPredicate(value: true)
        )
        do {
            let sharedResults = try await sharedDatabase.records(matching: sharedQuery)
            let sharedMembers = try sharedResults.matchResults.compactMap {
                try $0.1.get().toFamilyMember()
            }
            members.append(contentsOf: sharedMembers)
        } catch {
            // Shared database might be empty or not accessible - this is OK
            AppLogger.info("[CloudKit] No shared records found or shared database not accessible: \(error)", category: .general)
        }
        
        // 3. Remove duplicates (in case a record exists in both)
        var uniqueMembers: [FamilyMemberActivity] = []
        var seenIds = Set<String>()
        for member in members {
            if !seenIds.contains(member.id) {
                uniqueMembers.append(member)
                seenIds.insert(member.id)
            }
        }
        
        return uniqueMembers
    }
    
    /// Delete a family member from CloudKit
    func deleteFamilyMember(memberId: String) async throws {
        let recordID = CKRecord.ID(recordName: memberId)
        try await privateDatabase.deleteRecord(withID: recordID)
    }
    
    // MARK: - Invites (Public Database)
    // Invites use the PUBLIC database so any user can look them up by token.
    // Only the creator can modify/delete their own records in the public DB.
    
    /// Create or update an invite in CloudKit (public database)
    func createInvite(_ invite: FamilyInvite) async throws {
        do {
            let record = try invite.toCKRecord()
            try await publicDatabase.save(record)
            AppLogger.info("[CloudKit] Invite saved to public database (token: \(invite.inviteToken))", category: .general)
        } catch let error as CKError {
            switch error.code {
            case .serverRecordChanged:
                // Record exists - fetch latest and update it
                let recordID = CKRecord.ID(recordName: invite.inviteToken)
                let existingRecord = try await publicDatabase.record(for: recordID)

                existingRecord["id"] = invite.id
                existingRecord["inviterId"] = invite.inviterId
                existingRecord["inviterName"] = invite.inviterName
                existingRecord["inviteeEmail"] = invite.inviteeEmail
                existingRecord["inviteeName"] = invite.inviteeName
                existingRecord["relationship"] = invite.relationship
                existingRecord["status"] = invite.status.rawValue
                existingRecord["createdAt"] = invite.createdAt
                existingRecord["respondedAt"] = invite.respondedAt
                existingRecord["inviteToken"] = invite.inviteToken

                try await publicDatabase.save(existingRecord)
            default:
                throw error
            }
        }
    }
    
    /// Fetch invites created by a specific user (from public database)
    func fetchInvitesByCreator(_ inviterId: String) async throws -> [FamilyInvite] {
        let query = CKQuery(
            recordType: RecordType.familyInvite.rawValue,
            predicate: NSPredicate(format: "inviterId == %@", inviterId)
        )
        let results = try await publicDatabase.records(matching: query)

        return try results.matchResults.compactMap {
            try $0.1.get().toFamilyInvite()
        }
    }

    /// Fetch all invites (for sync purposes — scoped to current user's invites)
    func fetchAllInvites() async throws -> [FamilyInvite] {
        let currentUserId = UserPreferencesManager.shared.userId
        do {
            return try await fetchInvitesByCreator(currentUserId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.info("[CloudKit] Invite query field not queryable — using local invites only. Mark 'inviterId' as queryable in CloudKit Dashboard.", category: .general)
            return []
        }
    }

    /// Update invite status in public database
    /// Note: Only the original creator can modify records in the public DB.
    /// For receiver-side status updates, handle locally only.
    func updateInvite(_ invite: FamilyInvite) async throws {
        do {
            let record = try invite.toCKRecord()
            try await publicDatabase.save(record)
        } catch let error as CKError {
            switch error.code {
            case .serverRecordChanged:
                let recordID = CKRecord.ID(recordName: invite.inviteToken)
                let existingRecord = try await publicDatabase.record(for: recordID)

                existingRecord["status"] = invite.status.rawValue
                existingRecord["respondedAt"] = invite.respondedAt

                try await publicDatabase.save(existingRecord)
            default:
                // If the receiver tries to update (they don't own the record), log and skip
                AppLogger.warning("[CloudKit] Could not update invite in public DB (may not be owner): \(error)", category: .general)
            }
        }
    }
    
    /// Delete an invite from the public database by its token.
    /// Only the original creator can delete records in the public DB.
    func deleteInvite(token: String) async throws {
        let recordID = CKRecord.ID(recordName: token)
        do {
            try await publicDatabase.deleteRecord(withID: recordID)
            AppLogger.info("[CloudKit] Deleted invite from public database (token: \(token))", category: .general)
        } catch {
            AppLogger.warning("[CloudKit] Could not delete invite from public DB (token: \(token)): \(error)", category: .general)
            throw error
        }
    }
    
    /// Fetch invite by token (direct record lookup from public database)
    func fetchInviteByToken(_ token: String) async throws -> FamilyInvite? {
        let recordID = CKRecord.ID(recordName: token)
        do {
            let record = try await publicDatabase.record(for: recordID)
            AppLogger.info("[CloudKit] Found invite in public database (token: \(token))", category: .general)
            return try record.toFamilyInvite()
        } catch {
            AppLogger.warning("[CloudKit] Invite not found in public database (token: \(token)): \(error)", category: .general)
            return nil
        }
    }
    
    // MARK: - Challenges (Private Database Only)

    /// Save or update a challenge to CloudKit (private database for backup storage)
    func saveChallenge(_ challenge: FamilyChallenge) async throws {
        do {
            let record = try challenge.toCKRecord()
            try await privateDatabase.save(record)
        } catch let error as CKError {
            switch error.code {
            case .serverRecordChanged:
                // Record exists - fetch latest and update it
                let recordID = CKRecord.ID(recordName: challenge.id)
                let existingRecord = try await privateDatabase.record(for: recordID)

                // Update existing record fields
                existingRecord["title"] = challenge.title
                existingRecord["description"] = challenge.description
                existingRecord["emoji"] = challenge.emoji
                existingRecord["challengeType"] = challenge.challengeType.rawValue
                existingRecord["targetValue"] = challenge.targetValue
                existingRecord["targetType"] = challenge.targetType.rawValue
                existingRecord["progress"] = challenge.progress
                existingRecord["progressPercentage"] = challenge.progressPercentage
                existingRecord["participants"] = challenge.participants
                existingRecord["endDate"] = challenge.endDate
                existingRecord["createdAt"] = challenge.createdAt

                try await privateDatabase.save(existingRecord)
            default:
                throw error
            }
        }
    }

    /// Fetch all challenges from CloudKit (private database)
    func fetchChallenges() async throws -> [FamilyChallenge] {
        do {
            let query = CKQuery(
                recordType: RecordType.familyChallenge.rawValue,
                predicate: NSPredicate(value: true)
            )
            let results = try await privateDatabase.records(matching: query)
            return try results.matchResults.compactMap {
                try $0.1.get().toFamilyChallenge()
            }
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.info("[CloudKit] Private challenge query failed (index issue) — using public + local only. Mark 'recordName' as queryable on FamilyChallenge in CloudKit Dashboard.", category: .general)
            return []
        }
    }

    /// Delete a challenge from CloudKit
    func deleteChallenge(challengeId: String) async throws {
        let recordID = CKRecord.ID(recordName: challengeId)
        try await privateDatabase.deleteRecord(withID: recordID)
    }
    
    // MARK: - Nudges
    
    /// Save a nudge to CloudKit
    func saveNudge(_ nudge: NudgeData, recipientId: String) async throws {
        let record = try nudge.toCKRecord(recipientId: recipientId)
        try await privateDatabase.save(record)
    }
    
    // MARK: - Subscriptions (for real-time updates)
    
    /// Subscribe to family member updates
    func subscribeToFamilyUpdates() async throws {
        let subscription = CKQuerySubscription(
            recordType: RecordType.familyMember.rawValue,
            predicate: NSPredicate(value: true),
            subscriptionID: "familyMemberUpdates",
            options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion]
        )
        
        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.shouldSendContentAvailable = true
        subscription.notificationInfo = notificationInfo
        
        try await privateDatabase.save(subscription)
    }
    
    /// Subscribe to invite updates (public database)
    func subscribeToInvites(for userId: String) async throws {
        let subscription = CKQuerySubscription(
            recordType: RecordType.familyInvite.rawValue,
            predicate: NSPredicate(value: true),
            subscriptionID: "familyInviteUpdates",
            options: [.firesOnRecordCreation, .firesOnRecordUpdate]
        )

        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.alertBody = "You received a family invite!"
        notificationInfo.shouldSendContentAvailable = true
        notificationInfo.soundName = "default"
        subscription.notificationInfo = notificationInfo

        try await publicDatabase.save(subscription)
    }
    
    /// Subscribe to nudge updates (zone-wide subscription)
    func subscribeToNudges(recipientId: String) async throws {
        // Use zone-wide subscription (no custom field predicates)
        let subscription = CKQuerySubscription(
            recordType: RecordType.nudge.rawValue,
            predicate: NSPredicate(value: true),
            subscriptionID: "nudgeUpdates",
            options: [.firesOnRecordCreation]
        )

        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.alertBody = "You received a nudge from your family!"
        notificationInfo.shouldSendContentAvailable = true
        notificationInfo.soundName = "default"
        subscription.notificationInfo = notificationInfo

        try await privateDatabase.save(subscription)
    }
    
    /// Subscribe to challenge updates
    func subscribeToChallenges() async throws {
        // Subscribe to challenges in private database (works perfectly)
        let subscription = CKQuerySubscription(
            recordType: RecordType.familyChallenge.rawValue,
            predicate: NSPredicate(value: true),
            subscriptionID: "challengeUpdates",
            options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion]
        )

        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.shouldSendContentAvailable = true
        subscription.notificationInfo = notificationInfo

        try await privateDatabase.save(subscription)
    }
    
    // MARK: - Historical Energy Scores
    
    /// Save a historical energy score to CloudKit
    func saveHistoricalEnergyScore(_ score: HistoricalEnergyScore) async throws {
        let maxRetries = 3
        var retryCount = 0
        
        while retryCount < maxRetries {
            do {
                let record = try score.toCKRecord()
                try await privateDatabase.save(record)
                return // Success, exit retry loop
            } catch let error as CKError {
                switch error.code {
                case .serverRecordChanged:
                    retryCount += 1
                    
                    // Add initial delay before first retry to give CloudKit time to stabilize
                    if retryCount == 1 {
                        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 second initial delay
                    }
                    
                    if retryCount >= maxRetries {
                        // Max retries reached, log and throw
                        AppLogger.warning("Failed to save energy score after \(maxRetries) retries (dateKey: \(score.dateKey), hour: \(score.hour))", category: .energy)
                        throw error
                    }
                    
                    // Fetch latest record and update it
                    let recordID = CKRecord.ID(recordName: "\(score.dateKey)-\(score.hour)")
                    guard let existingRecord = try? await privateDatabase.record(for: recordID) else {
                        // If fetch fails, wait and retry with exponential backoff
                        let delay = pow(2.0, Double(retryCount)) // Exponential backoff: 2s, 4s
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        continue
                    }
                    
                    // Update with new score data (use latest timestamp to determine which is newer)
                    let existingTimestamp = existingRecord["timestamp"] as? Date ?? Date.distantPast
                    if score.timestamp >= existingTimestamp {
                        // Local score is newer or same - update
                        existingRecord["date"] = score.date
                        existingRecord["hour"] = score.hour
                        existingRecord["energyScore"] = score.energyScore
                        existingRecord["timestamp"] = score.timestamp
                        existingRecord["dateKey"] = score.dateKey
                        if let method = score.calculationMethod {
                            existingRecord["calculationMethod"] = method
                        } else {
                            existingRecord["calculationMethod"] = nil
                        }
                    } else {
                        // Cloud score is newer - don't update, just return success
                        // The cloud version is already the latest
                        #if DEBUG
                        if EnergyLogConfig.shared.logCloudKitSync {
                            AppLogger.debug("CloudKit has newer energy score, keeping cloud version", category: .energy)
                        }
                        #endif
                        return
                    }
                    
                    // Try saving the record
                    do {
                        try await privateDatabase.save(existingRecord)
                        return // Success
                    } catch {
                        // If save still fails, wait and retry with exponential backoff
                        let delay = pow(2.0, Double(retryCount))
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        continue
                    }
                    
                case .unknownItem:
                    // Record doesn't exist - create new one
                    let newRecord = try score.toCKRecord()
                    try await privateDatabase.save(newRecord)
                    return
                    
                default:
                    throw error
                }
            }
        }
    }
    
    /// Fetch all historical energy scores from CloudKit
    /// ✅ FIX: Handles pagination to fetch ALL records, not just the first batch
    func fetchAllHistoricalEnergyScores() async throws -> [HistoricalEnergyScore] {
        let query = CKQuery(
            recordType: RecordType.historicalEnergyScore.rawValue,
            predicate: NSPredicate(value: true)
        )
        
        var allScores: [HistoricalEnergyScore] = []
        var cursor: CKQueryOperation.Cursor?
        var batchCount = 0
        
        repeat {
            let (matchResults, queryCursor): ([(CKRecord.ID, Result<CKRecord, Error>)], CKQueryOperation.Cursor?)
            if let existingCursor = cursor {
                // Continue from cursor using CKQueryOperation
                (matchResults, queryCursor) = try await withCheckedThrowingContinuation { continuation in
                    let operation = CKQueryOperation(cursor: existingCursor)
                    operation.resultsLimit = 400
                    operation.qualityOfService = .userInitiated
                    
                    var batchMatchResults: [(CKRecord.ID, Result<CKRecord, Error>)] = []
                    
                    operation.recordMatchedBlock = { recordID, result in
                        batchMatchResults.append((recordID, result))
                    }
                    
                    operation.queryResultBlock = { result in
                        switch result {
                        case .success(let cursor):
                            continuation.resume(returning: (batchMatchResults, cursor))
                        case .failure(let error):
                            continuation.resume(throwing: error)
                        }
                    }
                    
                    privateDatabase.add(operation)
                }
            } else {
                // Initial query - returns tuple directly
                let result = try await privateDatabase.records(matching: query)
                matchResults = result.matchResults
                queryCursor = result.queryCursor
            }
            
            // Process this batch
            let batchScores = try matchResults.compactMap { recordID, result in
                try result.get().toHistoricalEnergyScore()
            }
            
            allScores.append(contentsOf: batchScores)
            batchCount += 1
            AppLogger.info("📥 [CLOUDKIT] Fetched batch \(batchCount): \(batchScores.count) scores (total so far: \(allScores.count))", category: .energy)
            
            // Get cursor for next batch
            cursor = queryCursor
            
        } while cursor != nil
        
        AppLogger.info("✅ [CLOUDKIT] Fetched all historical energy scores: \(allScores.count) total scores in \(batchCount) batches", category: .energy)
        return allScores
    }
    
    /// Fetch historical energy scores for a specific date
    func fetchHistoricalEnergyScores(for dateKey: String) async throws -> [HistoricalEnergyScore] {
        let query = CKQuery(
            recordType: RecordType.historicalEnergyScore.rawValue,
            predicate: NSPredicate(format: "dateKey == %@", dateKey)
        )
        let results = try await privateDatabase.records(matching: query)
        return try results.matchResults.compactMap {
            try $0.1.get().toHistoricalEnergyScore()
        }
    }
    
    /// Delete historical energy scores older than a certain date
    func deleteHistoricalEnergyScores(before date: Date) async throws {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let cutoffKey = formatter.string(from: date)
        
        let query = CKQuery(
            recordType: RecordType.historicalEnergyScore.rawValue,
            predicate: NSPredicate(format: "dateKey < %@", cutoffKey)
        )
        let results = try await privateDatabase.records(matching: query)
        
        // Delete in batches
        let recordIDs = results.matchResults.compactMap { try? $0.1.get().recordID }
        if !recordIDs.isEmpty {
            let batchSize = 400 // CloudKit limit
            for i in stride(from: 0, to: recordIDs.count, by: batchSize) {
                let batch = Array(recordIDs[i..<min(i + batchSize, recordIDs.count)])
                _ = try await privateDatabase.modifyRecords(saving: [], deleting: batch)
            }
        }
    }
    
    // MARK: - Historical Health Actions
    
    /// Save a historical health action to CloudKit
    func saveHistoricalHealthAction(_ action: HistoricalHealthAction) async throws {
        let record = try action.toCKRecord()
        
        // ✅ FIX: Use modifyRecords with savePolicy to handle updates gracefully
        // This will update existing records with changed fields (like duration metadata)
        do {
            _ = try await privateDatabase.modifyRecords(
                saving: [record],
                deleting: [],
                savePolicy: .changedKeys  // This will update existing records with changed fields
            )
            // ✅ FIX: If we get here, the record was saved/updated successfully
            AppLogger.debug("Health action saved/updated in CloudKit successfully", category: .energy)
        } catch let error as CKError {
            // ✅ FIX: serverRecordChanged means the record exists and was updated - that's fine!
            if error.code == .serverRecordChanged {
                AppLogger.debug("Health action updated in CloudKit (record changed)", category: .energy)
                return
            }
            // Invalid arguments might mean duplicate, but we should still try to update
            if error.code == .invalidArguments {
                // Try to fetch and update the existing record
                do {
                    let existingRecord = try await privateDatabase.record(for: record.recordID)
                    // Update metadata if it changed
                    if let metadata = action.metadata, let metadataData = try? JSONEncoder().encode(metadata) {
                        existingRecord["metadata"] = metadataData
                        try await privateDatabase.save(existingRecord)
                        AppLogger.debug("Updated existing health action metadata in CloudKit", category: .energy)
                        return
                    }
                } catch {
                    AppLogger.warning("Could not update existing health action: \(error)", category: .energy)
                }
            }
            throw error
        }
    }
    
    /// Save multiple historical health actions to CloudKit (batch operation)
    func saveHistoricalHealthActions(_ actions: [HistoricalHealthAction]) async throws {
        let records = try actions.map { try $0.toCKRecord() }
        
        // ✅ FIX: Use modifyRecords with savePolicy to handle duplicates gracefully
        // Save in batches of 400 (CloudKit limit)
        let batchSize = 400
        for i in stride(from: 0, to: records.count, by: batchSize) {
            let batch = Array(records[i..<min(i + batchSize, records.count)])
            do {
                _ = try await privateDatabase.modifyRecords(
                    saving: batch,
                    deleting: [],
                    savePolicy: .changedKeys
                )
            } catch let error as CKError {
                // If some records already exist, filter them out and retry
                if error.code == .partialFailure, let partialErrors = error.partialErrorsByItemID {
                    let failedRecordIDs = Set(partialErrors.keys)
                    let recordsToRetry = batch.filter { !failedRecordIDs.contains($0.recordID) }
                    
                    if !recordsToRetry.isEmpty {
                        // Retry only the records that don't already exist
                        _ = try await privateDatabase.modifyRecords(
                            saving: recordsToRetry,
                            deleting: [],
                            savePolicy: .changedKeys
                        )
                    }
                    // Log but don't fail - duplicates are expected
                    AppLogger.debug("Some health actions already exist in CloudKit, skipped duplicates", category: .energy)
                } else if error.code == .serverRecordChanged || error.code == .invalidArguments {
                    // "Invalid Arguments" (12) error occurs when trying to save the same record twice
                    AppLogger.debug("Health actions already exist in CloudKit, skipping: \(error)", category: .energy)
                } else {
                    throw error
                }
            }
        }
    }
    
    /// Fetch all historical health actions from CloudKit
    /// ✅ FIX: Handles pagination to fetch ALL records, not just the first batch
    func fetchAllHistoricalHealthActions() async throws -> [HistoricalHealthAction] {
        let query = CKQuery(
            recordType: RecordType.historicalHealthAction.rawValue,
            predicate: NSPredicate(value: true)
        )
        
        var allActions: [HistoricalHealthAction] = []
        var cursor: CKQueryOperation.Cursor?
        var batchCount = 0
        
        repeat {
            let (matchResults, queryCursor): ([(CKRecord.ID, Result<CKRecord, Error>)], CKQueryOperation.Cursor?)
            if let existingCursor = cursor {
                // Continue from cursor using CKQueryOperation
                (matchResults, queryCursor) = try await withCheckedThrowingContinuation { continuation in
                    let operation = CKQueryOperation(cursor: existingCursor)
                    operation.resultsLimit = 400
                    operation.qualityOfService = .userInitiated
                    
                    var batchMatchResults: [(CKRecord.ID, Result<CKRecord, Error>)] = []
                    
                    operation.recordMatchedBlock = { recordID, result in
                        batchMatchResults.append((recordID, result))
                    }
                    
                    operation.queryResultBlock = { result in
                        switch result {
                        case .success(let cursor):
                            continuation.resume(returning: (batchMatchResults, cursor))
                        case .failure(let error):
                            continuation.resume(throwing: error)
                        }
                    }
                    
                    privateDatabase.add(operation)
                }
            } else {
                // Initial query - returns tuple directly
                let result = try await privateDatabase.records(matching: query)
                matchResults = result.matchResults
                queryCursor = result.queryCursor
            }
            
            // Process this batch
            let batchActions = try matchResults.compactMap { recordID, result in
                try result.get().toHistoricalHealthAction()
            }
            
            allActions.append(contentsOf: batchActions)
            batchCount += 1
            AppLogger.info("📥 [CLOUDKIT] Fetched batch \(batchCount): \(batchActions.count) health actions (total so far: \(allActions.count))", category: .energy)
            
            // Get cursor for next batch
            cursor = queryCursor
            
        } while cursor != nil
        
        AppLogger.info("✅ [CLOUDKIT] Fetched all historical health actions: \(allActions.count) total actions in \(batchCount) batches", category: .energy)
        return allActions
    }
    
    /// Fetch historical health actions for a specific date
    func fetchHistoricalHealthActions(for dateKey: String) async throws -> [HistoricalHealthAction] {
        let query = CKQuery(
            recordType: RecordType.historicalHealthAction.rawValue,
            predicate: NSPredicate(format: "dateKey == %@", dateKey)
        )
        let results = try await privateDatabase.records(matching: query)
        return try results.matchResults.compactMap {
            try $0.1.get().toHistoricalHealthAction()
        }
    }
    
    /// Delete historical health actions older than a certain date
    func deleteHistoricalHealthActions(before date: Date) async throws {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let cutoffKey = formatter.string(from: date)
        
        let query = CKQuery(
            recordType: RecordType.historicalHealthAction.rawValue,
            predicate: NSPredicate(format: "dateKey < %@", cutoffKey)
        )
        let results = try await privateDatabase.records(matching: query)
        
        // Delete in batches
        let recordIDs = results.matchResults.compactMap { try? $0.1.get().recordID }
        if !recordIDs.isEmpty {
            let batchSize = 400 // CloudKit limit
            for i in stride(from: 0, to: recordIDs.count, by: batchSize) {
                let batch = Array(recordIDs[i..<min(i + batchSize, recordIDs.count)])
                _ = try await privateDatabase.modifyRecords(saving: [], deleting: batch)
            }
        }
    }
    
    // MARK: - User Preferences
    
    /// Save user preferences to CloudKit
    func saveUserPreferences(_ preferences: UserPreferencesData) async throws {
        let recordID = CKRecord.ID(recordName: "userPreferences")
        
        do {
            // Try to fetch existing record
            let existingRecord = try await privateDatabase.record(for: recordID)
            
            // Update existing record
            existingRecord["userName"] = preferences.userName
            existingRecord["userEmail"] = preferences.userEmail
            existingRecord["wakeTime"] = preferences.wakeTime
            existingRecord["sleepTime"] = preferences.sleepTime
            existingRecord["workStartTime"] = preferences.workStartTime
            existingRecord["workEndTime"] = preferences.workEndTime
            existingRecord["preferredMealStartTime"] = preferences.preferredMealStartTime
            existingRecord["userAge"] = preferences.userAge as CKRecordValue?
            existingRecord["personalEnergyPeaks"] = preferences.personalEnergyPeaks
            existingRecord["personalEnergySlugs"] = preferences.personalEnergySlugs
            existingRecord["highEnergyActivities"] = preferences.highEnergyActivities
            existingRecord["hasCompletedOnboarding"] = preferences.hasCompletedOnboarding
            existingRecord["currentStep"] = preferences.currentStep
            existingRecord["hydrationRemindersEnabled"] = preferences.hydrationRemindersEnabled
            existingRecord["progressNudgesEnabled"] = preferences.progressNudgesEnabled
            existingRecord["familyDataSharingConsent"] = preferences.familyDataSharingConsent
            existingRecord["familyPrivacyConsentDate"] = preferences.familyPrivacyConsentDate
            existingRecord["hasGeneratedMagicMoment"] = preferences.hasGeneratedMagicMoment
            existingRecord["hasCreatedFirstFocusBlock"] = preferences.hasCreatedFirstFocusBlock
            existingRecord["onboardingCompletionDate"] = preferences.onboardingCompletionDate
            existingRecord["lastUpdated"] = Date()
            
            // Encode complex objects
            if let primaryEnergyProblem = preferences.primaryEnergyProblem,
               let encoded = try? JSONEncoder().encode(primaryEnergyProblem) {
                existingRecord["primaryEnergyProblem"] = encoded
            }
            
            if let performanceProfile = preferences.performanceProfile,
               let encoded = try? JSONEncoder().encode(performanceProfile) {
                existingRecord["performanceProfile"] = encoded
            }
            
            if let magicMomentResult = preferences.magicMomentResult,
               let encoded = try? JSONEncoder().encode(magicMomentResult) {
                existingRecord["magicMomentResult"] = encoded
            }
            
            // ✅ NEW: Encode typical day schedule
            if let typicalDay = preferences.typicalDay,
               let encoded = try? JSONEncoder().encode(typicalDay) {
                existingRecord["typicalDay"] = encoded
            }
            
            try await privateDatabase.save(existingRecord)
        } catch let error as CKError where error.code == .unknownItem {
            // Record doesn't exist, create new one
            let record = CKRecord(recordType: RecordType.userPreferences.rawValue, recordID: recordID)
            
            record["userName"] = preferences.userName
            record["userEmail"] = preferences.userEmail
            record["wakeTime"] = preferences.wakeTime
            record["sleepTime"] = preferences.sleepTime
            record["workStartTime"] = preferences.workStartTime
            record["workEndTime"] = preferences.workEndTime
            record["preferredMealStartTime"] = preferences.preferredMealStartTime
            record["userAge"] = preferences.userAge as CKRecordValue?
            record["personalEnergyPeaks"] = preferences.personalEnergyPeaks
            record["personalEnergySlugs"] = preferences.personalEnergySlugs
            record["highEnergyActivities"] = preferences.highEnergyActivities
            record["hasCompletedOnboarding"] = preferences.hasCompletedOnboarding
            record["currentStep"] = preferences.currentStep
            record["hydrationRemindersEnabled"] = preferences.hydrationRemindersEnabled
            record["progressNudgesEnabled"] = preferences.progressNudgesEnabled
            record["familyDataSharingConsent"] = preferences.familyDataSharingConsent
            record["familyPrivacyConsentDate"] = preferences.familyPrivacyConsentDate
            record["hasGeneratedMagicMoment"] = preferences.hasGeneratedMagicMoment
            record["hasCreatedFirstFocusBlock"] = preferences.hasCreatedFirstFocusBlock
            record["onboardingCompletionDate"] = preferences.onboardingCompletionDate
            record["lastUpdated"] = Date()
            
            // Encode complex objects
            if let primaryEnergyProblem = preferences.primaryEnergyProblem,
               let encoded = try? JSONEncoder().encode(primaryEnergyProblem) {
                record["primaryEnergyProblem"] = encoded
            }
            
            if let performanceProfile = preferences.performanceProfile,
               let encoded = try? JSONEncoder().encode(performanceProfile) {
                record["performanceProfile"] = encoded
            }
            
            if let magicMomentResult = preferences.magicMomentResult,
               let encoded = try? JSONEncoder().encode(magicMomentResult) {
                record["magicMomentResult"] = encoded
            }
            
            // ✅ NEW: Encode typical day schedule
            if let typicalDay = preferences.typicalDay,
               let encoded = try? JSONEncoder().encode(typicalDay) {
                record["typicalDay"] = encoded
            }
            
            try await privateDatabase.save(record)
        }
    }
    
    /// Fetch user preferences from CloudKit
    func fetchUserPreferences() async throws -> UserPreferencesData? {
        let recordID = CKRecord.ID(recordName: "userPreferences")
        
        do {
            let record = try await privateDatabase.record(for: recordID)
            return try UserPreferencesData(from: record)
        } catch let error as CKError where error.code == .unknownItem {
            // No preferences stored yet
            return nil
        }
    }
    
    // MARK: - Public Database: Family Member Sync
    
    /// Save/update family member data to public DB so other family members can read it (fetch-first upsert)
    func saveFamilyMemberSync(_ member: FamilyMemberActivity) async throws {
        let recordID = CKRecord.ID(recordName: member.id)
        
        let record: CKRecord
        if let existing = try? await publicDatabase.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: RecordType.familyMemberSync.rawValue, recordID: recordID)
        }
        
        record["name"] = member.name
        record["avatar"] = member.avatar
        record["colorName"] = member.colorName
        record["timeZoneIdentifier"] = member.timeZoneIdentifier
        record["totalActivities"] = member.totalActivities
        record["waterCount"] = member.waterCount
        record["mealCount"] = member.mealCount
        record["workoutCount"] = member.workoutCount
        record["exerciseMinutes"] = member.exerciseMinutes
        record["sleepHours"] = member.sleepHours
        record["lightMinutes"] = member.lightMinutes
        record["movementMinutes"] = member.movementMinutes
        record["focusMinutes"] = member.focusMinutes
        record["recoveryMinutes"] = member.recoveryMinutes
        record["coffeeCount"] = member.coffeeCount
        record["lastUpdated"] = Date()
        
        if let energyData = try? JSONEncoder().encode(member.energyCurve) {
            record["energyCurve"] = energyData
        }
        if let activitiesData = try? JSONEncoder().encode(member.activities) {
            record["activities"] = activitiesData
        }
        if let wakeTime = member.wakeTime {
            record["wakeTime"] = wakeTime
        }
        if let sleepTime = member.sleepTime {
            record["sleepTime"] = sleepTime
        }
        
        do {
            try await publicDatabase.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            // Rare race — refetch and retry once
            guard let fresh = try? await publicDatabase.record(for: recordID) else { throw error }
            fresh["name"] = member.name
            fresh["avatar"] = member.avatar
            fresh["totalActivities"] = member.totalActivities
            fresh["waterCount"] = member.waterCount
            fresh["mealCount"] = member.mealCount
            fresh["workoutCount"] = member.workoutCount
            fresh["exerciseMinutes"] = member.exerciseMinutes
            fresh["sleepHours"] = member.sleepHours
            fresh["lightMinutes"] = member.lightMinutes
            fresh["movementMinutes"] = member.movementMinutes
            fresh["focusMinutes"] = member.focusMinutes
            fresh["recoveryMinutes"] = member.recoveryMinutes
            fresh["coffeeCount"] = member.coffeeCount
            fresh["lastUpdated"] = Date()
            if let energyData = try? JSONEncoder().encode(member.energyCurve) {
                fresh["energyCurve"] = energyData
            }
            if let activitiesData = try? JSONEncoder().encode(member.activities) {
                fresh["activities"] = activitiesData
            }
            try await publicDatabase.save(fresh)
        }
    }
    
    /// Fetch multiple family members' sync data from public DB by their IDs
    func fetchFamilyMembersSync(memberIds: [String]) async throws -> [FamilyMemberActivity] {
        guard !memberIds.isEmpty else { return [] }
        
        var members: [FamilyMemberActivity] = []
        for memberId in memberIds {
            let recordID = CKRecord.ID(recordName: memberId)
            do {
                let record = try await publicDatabase.record(for: recordID)
                if record.recordType == RecordType.familyMemberSync.rawValue {
                    let member = try record.toFamilyMemberFromSync()
                    members.append(member)
                }
            } catch {
                AppLogger.warning("[CloudKit] Could not fetch sync record for member \(memberId): \(error)", category: .general)
            }
        }
        return members
    }
    
    /// Delete family member sync record from public DB
    func deleteFamilyMemberSync(memberId: String) async throws {
        let recordID = CKRecord.ID(recordName: memberId)
        do {
            try await publicDatabase.deleteRecord(withID: recordID)
            AppLogger.info("[CloudKit] Deleted public sync record for \(memberId)", category: .general)
        } catch {
            AppLogger.warning("[CloudKit] Could not delete public sync record for \(memberId): \(error)", category: .general)
        }
    }
    
    // MARK: - Public Database: Family Join (Discovery)
    
    /// Save a FamilyJoin record so the inviter can discover the joiner.
    /// Uses a deterministic record name to prevent duplicates.
    func saveFamilyJoin(inviterId: String, joinerId: String, joinerName: String) async throws {
        let recordName = "join-\(joinerId)-\(inviterId)"
        let record = CKRecord(
            recordType: RecordType.familyJoin.rawValue,
            recordID: CKRecord.ID(recordName: recordName)
        )
        
        record["inviterId"] = inviterId
        record["joinerId"] = joinerId
        record["joinerName"] = joinerName
        record["timestamp"] = Date()
        
        do {
            try await publicDatabase.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            let existing = try await publicDatabase.record(for: CKRecord.ID(recordName: recordName))
            existing["joinerName"] = joinerName
            existing["timestamp"] = Date()
            try await publicDatabase.save(existing)
        }
    }
    
    /// Fetch all FamilyJoin records where the given user is the inviter
    func fetchFamilyJoins(forInviterId inviterId: String) async throws -> [(joinerId: String, joinerName: String)] {
        let query = CKQuery(
            recordType: RecordType.familyJoin.rawValue,
            predicate: NSPredicate(format: "inviterId == %@", inviterId)
        )
        
        let results = try await publicDatabase.records(matching: query)
        return results.matchResults.compactMap { _, result in
            guard let record = try? result.get(),
                  let joinerId = record["joinerId"] as? String,
                  let joinerName = record["joinerName"] as? String else { return nil }
            return (joinerId: joinerId, joinerName: joinerName)
        }
    }
    
    /// Delete all FamilyJoin records involving this member (as joiner or inviter)
    func deleteFamilyJoins(memberId: String) async throws {
        let joinerQuery = CKQuery(
            recordType: RecordType.familyJoin.rawValue,
            predicate: NSPredicate(format: "joinerId == %@", memberId)
        )
        let joinerResults = try await publicDatabase.records(matching: joinerQuery)
        let joinerRecordIDs = joinerResults.matchResults.compactMap { try? $0.1.get().recordID }
        
        let inviterQuery = CKQuery(
            recordType: RecordType.familyJoin.rawValue,
            predicate: NSPredicate(format: "inviterId == %@", memberId)
        )
        let inviterResults = try await publicDatabase.records(matching: inviterQuery)
        let inviterRecordIDs = inviterResults.matchResults.compactMap { try? $0.1.get().recordID }
        
        let allIDs = joinerRecordIDs + inviterRecordIDs
        if !allIDs.isEmpty {
            _ = try await publicDatabase.modifyRecords(saving: [], deleting: allIDs)
            AppLogger.info("[CloudKit] Deleted \(allIDs.count) FamilyJoin records for member \(memberId)", category: .general)
        }
    }
    
    // MARK: - Public Database: Nudges
    
    /// Save a nudge to public DB so the recipient can receive it
    func savePublicNudge(_ nudge: NudgeData, recipientId: String, senderId: String, senderName: String) async throws {
        let record = try nudge.toPublicCKRecord(
            recipientId: recipientId,
            senderId: senderId,
            senderName: senderName
        )
        try await publicDatabase.save(record)
    }
    
    /// Fetch all public nudges addressed to a specific recipient
    func fetchPublicNudges(recipientId: String) async throws -> [(nudge: NudgeData, senderId: String, senderName: String, recordId: CKRecord.ID)] {
        let query = CKQuery(
            recordType: RecordType.publicNudge.rawValue,
            predicate: NSPredicate(format: "recipientId == %@", recipientId)
        )
        
        let results = try await publicDatabase.records(matching: query)
        return results.matchResults.compactMap { _, result in
            guard let record = try? result.get(),
                  let nudge = try? record.toNudgeData(),
                  let senderId = record["senderId"] as? String,
                  let senderName = record["senderName"] as? String else { return nil }
            return (nudge: nudge, senderId: senderId, senderName: senderName, recordId: record.recordID)
        }
    }
    
    /// Delete a processed nudge from public DB
    func deletePublicNudge(recordId: CKRecord.ID) async throws {
        try await publicDatabase.deleteRecord(withID: recordId)
    }
    
    /// Sender cleanup: fetch and delete nudges created by this user that are older than 60 seconds
    func cleanupSentNudges(senderId: String) async throws {
        let cutoff = Date().addingTimeInterval(-60)
        let predicate = NSPredicate(format: "senderId == %@ AND timestamp < %@", senderId, cutoff as NSDate)
        let query = CKQuery(recordType: RecordType.publicNudge.rawValue, predicate: predicate)
        
        let results = try await publicDatabase.records(matching: query)
        let recordIDs = results.matchResults.compactMap { try? $0.1.get().recordID }
        
        if !recordIDs.isEmpty {
            _ = try await publicDatabase.modifyRecords(saving: [], deleting: recordIDs)
            AppLogger.info("[CloudKit] Cleaned up \(recordIDs.count) sent nudges", category: .general)
        }
    }
    
    /// Subscribe to public nudges addressed to the current user
    func subscribeToPublicNudges(recipientId: String) async throws {
        let subscription = CKQuerySubscription(
            recordType: RecordType.publicNudge.rawValue,
            predicate: NSPredicate(format: "recipientId == %@", recipientId),
            subscriptionID: "publicNudgeUpdates",
            options: [.firesOnRecordCreation]
        )
        
        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.alertBody = "You received a nudge from your family!"
        notificationInfo.shouldSendContentAvailable = true
        notificationInfo.soundName = "default"
        subscription.notificationInfo = notificationInfo
        
        try await publicDatabase.save(subscription)
    }
    
    // MARK: - Public Challenges (shared across family)
    
    /// Save a challenge to the public database so all participants can see it
    func savePublicChallenge(_ challenge: FamilyChallenge, creatorId: String) async throws {
        let recordID = CKRecord.ID(recordName: "challenge-\(challenge.id)")
        
        // Try to fetch existing record first (upsert pattern)
        let record: CKRecord
        if let existing = try? await publicDatabase.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: RecordType.publicChallenge.rawValue, recordID: recordID)
        }
        
        record["challengeId"] = challenge.id
        record["title"] = challenge.title
        record["description"] = challenge.description
        record["emoji"] = challenge.emoji
        record["challengeType"] = challenge.challengeType.rawValue
        record["targetValue"] = challenge.targetValue
        record["targetType"] = challenge.targetType.rawValue
        record["participants"] = challenge.participants
        record["endDate"] = challenge.endDate
        record["createdAt"] = challenge.createdAt
        record["creatorId"] = creatorId
        record["progress"] = challenge.progress
        record["progressPercentage"] = challenge.progressPercentage
        
        try await publicDatabase.save(record)
        AppLogger.info("[CloudKit] Saved public challenge: \(challenge.title)", category: .general)
    }
    
    /// Fetch all public challenges where the given user is a participant
    func fetchPublicChallenges(participantId: String) async throws -> [FamilyChallenge] {
        do {
            let query = CKQuery(
                recordType: RecordType.publicChallenge.rawValue,
                predicate: NSPredicate(format: "%@ IN participants", participantId)
            )
            
            let results = try await publicDatabase.records(matching: query)
            var challenges: [FamilyChallenge] = []
            
            for result in results.matchResults {
                if let record = try? result.1.get() {
                    if let challenge = publicChallengeFromRecord(record) {
                        challenges.append(challenge)
                    }
                }
            }
            
            AppLogger.info("[CloudKit] Fetched \(challenges.count) public challenges for participant \(participantId)", category: .general)
            return challenges
        } catch let error as CKError where error.code == .unknownItem {
            AppLogger.info("[CloudKit] PublicChallenge record type not yet created — returning empty", category: .general)
            return []
        }
    }
    
    /// Delete a public challenge
    func deletePublicChallenge(challengeId: String) async throws {
        let recordID = CKRecord.ID(recordName: "challenge-\(challengeId)")
        do {
            try await publicDatabase.deleteRecord(withID: recordID)
        } catch let error as CKError where error.code == .unknownItem {
            // Record type or record doesn't exist — nothing to delete
        }
    }
    
    /// Update progress on a public challenge; throws if record doesn't exist so caller can fall back to full save
    func updatePublicChallengeProgress(challengeId: String, progress: Double, progressPercentage: Int) async throws {
        let recordID = CKRecord.ID(recordName: "challenge-\(challengeId)")
        let record = try await publicDatabase.record(for: recordID)
        record["progress"] = progress
        record["progressPercentage"] = progressPercentage
        try await publicDatabase.save(record)
    }
    
    /// Subscribe to public challenges where the user is a participant
    func subscribeToPublicChallenges(participantId: String) async throws {
        do {
            let subscription = CKQuerySubscription(
                recordType: RecordType.publicChallenge.rawValue,
                predicate: NSPredicate(format: "%@ IN participants", participantId),
                subscriptionID: "publicChallengeUpdates",
                options: [.firesOnRecordCreation, .firesOnRecordUpdate, .firesOnRecordDeletion]
            )
            
            let notificationInfo = CKSubscription.NotificationInfo()
            notificationInfo.alertBody = "A family challenge was updated!"
            notificationInfo.shouldSendContentAvailable = true
            subscription.notificationInfo = notificationInfo
            
            try await publicDatabase.save(subscription)
        } catch let error as CKError where error.code == .unknownItem {
            AppLogger.info("[CloudKit] PublicChallenge record type not yet created — subscription deferred", category: .general)
        }
    }
    
    /// Parse a PublicChallenge CKRecord into a FamilyChallenge
    private func publicChallengeFromRecord(_ record: CKRecord) -> FamilyChallenge? {
        guard let challengeId = record["challengeId"] as? String,
              let title = record["title"] as? String,
              let description = record["description"] as? String,
              let emoji = record["emoji"] as? String,
              let challengeTypeRaw = record["challengeType"] as? String,
              let challengeType = ChallengeType(rawValue: challengeTypeRaw),
              let targetValue = record["targetValue"] as? Int,
              let participants = record["participants"] as? [String],
              let endDate = record["endDate"] as? Date else {
            return nil
        }
        
        let targetTypeRaw = record["targetType"] as? String
        let targetType = targetTypeRaw.flatMap { ChallengeTargetType(rawValue: $0) }
        let progress = record["progress"] as? Double ?? 0.0
        let progressPercentage = record["progressPercentage"] as? Int ?? 0
        let createdAt = record["createdAt"] as? Date ?? Date()
        
        return FamilyChallenge(
            id: challengeId,
            title: title,
            description: description,
            emoji: emoji,
            challengeType: challengeType,
            targetValue: targetValue,
            targetType: targetType,
            progress: progress,
            progressPercentage: progressPercentage,
            participants: participants,
            endDate: endDate,
            createdAt: createdAt
        )
    }
    
    // MARK: - Schema Health Diagnostics
    
    /// Best-effort schema readiness checks for common query fields.
    /// Logs actionable guidance when index/queryable fields are missing.
    func logSchemaHealthCheck(for userId: String) async {
        AppLogger.info("[CloudKit][SchemaCheck] Running schema health checks", category: .general)
        
        do {
            _ = try await fetchFamilyJoins(forInviterId: userId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.warning("[CloudKit][SchemaCheck] FamilyJoin.inviterId is not queryable. Mark it queryable in CloudKit Dashboard.", category: .general)
        } catch {}
        
        do {
            _ = try await fetchInvitesByCreator(userId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.warning("[CloudKit][SchemaCheck] FamilyInvite.inviterId is not queryable. Mark it queryable in CloudKit Dashboard.", category: .general)
        } catch {}
        
        do {
            _ = try await fetchPublicNudges(recipientId: userId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.warning("[CloudKit][SchemaCheck] PublicNudge.recipientId is not queryable. Mark it queryable in CloudKit Dashboard.", category: .general)
        } catch {}
        
        do {
            _ = try await fetchPublicChallenges(participantId: userId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.warning("[CloudKit][SchemaCheck] PublicChallenge.participants is not queryable. Mark it queryable in CloudKit Dashboard.", category: .general)
        } catch let error as CKError where error.code == .unknownItem {
            AppLogger.warning("[CloudKit][SchemaCheck] PublicChallenge record type is missing in current environment. Create/deploy schema in CloudKit Dashboard.", category: .general)
        } catch {}
    }
}

// MARK: - CloudKit Errors
enum CloudKitError: LocalizedError {
    case accountNotAvailable
    case invalidRecord
    case networkError
    case unknownError(Error)
    
    var errorDescription: String? {
        switch self {
        case .accountNotAvailable:
            return "iCloud account not available. Please sign in to iCloud in Settings."
        case .invalidRecord:
            return "Invalid CloudKit record data."
        case .networkError:
            return "Network error. Please check your connection."
        case .unknownError(let error):
            return "CloudKit error: \(error.localizedDescription)"
        }
    }
}

