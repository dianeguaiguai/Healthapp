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
        // Public database (discovery only — non-sensitive)
        case familyInvite = "FamilyInvite"

        // Private database (current user's own data)
        case historicalEnergyScore = "HistoricalEnergyScore"
        case historicalHealthAction = "HistoricalHealthAction"
        case userPreferences = "UserPreferences"

        // Shared family zone (CKShare-protected, stored in owner's private database)
        case sharedFamilyMember = "SharedFamilyMember"
        case sharedChallenge = "SharedChallenge"
        case sharedNudge = "SharedNudge"

        // Legacy record types — kept only as raw string literals in
        // purgeAllPublicDatabaseRecords() for cleanup of pre-CKShare data:
        //   "FamilyMember", "FamilyChallenge", "Nudge",
        //   "FamilyMemberSync", "FamilyJoin", "PublicNudge", "PublicChallenge"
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
    // Family-member CRUD now lives in the shared family zone — see the "Family Zone CRUD"
    // section below for saveFamilyZoneMember / fetchFamilyZoneMembers / deleteFamilyZoneMember.
    // The legacy private-database FamilyMember methods were removed during the CKShare migration.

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
    
    // MARK: - Challenges
    // Challenge CRUD now lives in the shared family zone — see "Family Zone CRUD" below
    // for saveFamilyZoneChallenge / fetchFamilyZoneChallenges / deleteFamilyZoneChallenge.

    // MARK: - Nudges
    // Nudge CRUD now lives in the shared family zone — see saveFamilyZoneNudge /
    // fetchFamilyZoneNudges / deleteFamilyZoneNudge below.

    // MARK: - Subscriptions
    // Real-time updates use a single zone-wide subscription on the family zone,
    // installed by FamilyZoneManager.subscribeToFamilyZone() and triggered from
    // CloudSyncService.setupSubscriptions(). Per-record-type query subscriptions
    // on private/public databases were removed during the CKShare migration.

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
    
    /// Fetch all historical energy scores from CloudKit, streaming each batch to the handler
    /// ✅ FIX: Handles pagination to fetch ALL records, not just the first batch
    func fetchAllHistoricalEnergyScores(
        batchHandler: @escaping ([HistoricalEnergyScore]) -> Void
    ) async throws {
        let query = CKQuery(
            recordType: RecordType.historicalEnergyScore.rawValue,
            predicate: NSPredicate(value: true)
        )

        var cursor: CKQueryOperation.Cursor?
        var batchCount = 0
        var totalCount = 0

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

            // Process this batch and deliver immediately; let it go out of scope
            let batchScores = try matchResults.compactMap { recordID, result in
                try result.get().toHistoricalEnergyScore()
            }

            batchCount += 1
            totalCount += batchScores.count
            AppLogger.info("📥 [CLOUDKIT] Fetched batch \(batchCount): \(batchScores.count) scores (total so far: \(totalCount))", category: .energy)
            batchHandler(batchScores)

            cursor = queryCursor

        } while cursor != nil

        AppLogger.info("✅ [CLOUDKIT] Fetched all historical energy scores: \(totalCount) total scores in \(batchCount) batches", category: .energy)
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
    
    /// Fetch all historical health actions from CloudKit, streaming each batch to the handler
    /// ✅ FIX: Handles pagination to fetch ALL records, not just the first batch
    func fetchAllHistoricalHealthActions(
        batchHandler: @escaping ([HistoricalHealthAction]) -> Void
    ) async throws {
        let query = CKQuery(
            recordType: RecordType.historicalHealthAction.rawValue,
            predicate: NSPredicate(value: true)
        )

        var cursor: CKQueryOperation.Cursor?
        var batchCount = 0
        var totalCount = 0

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

            // Process this batch and deliver immediately; let it go out of scope
            let batchActions = try matchResults.compactMap { recordID, result in
                try result.get().toHistoricalHealthAction()
            }

            batchCount += 1
            totalCount += batchActions.count
            AppLogger.info("📥 [CLOUDKIT] Fetched batch \(batchCount): \(batchActions.count) health actions (total so far: \(totalCount))", category: .energy)
            batchHandler(batchActions)

            cursor = queryCursor

        } while cursor != nil

        AppLogger.info("✅ [CLOUDKIT] Fetched all historical health actions: \(totalCount) total actions in \(batchCount) batches", category: .energy)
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
    
    // MARK: - Removed: Public-Database Family Sharing
    // The following groups of methods were removed during the CKShare migration because
    // health data is no longer stored in the public CloudKit database:
    //   - FamilyMemberSync (saveFamilyMemberSync / fetchFamilyMembersSync / deleteFamilyMemberSync)
    //   - FamilyJoin discovery (saveFamilyJoin / fetchFamilyJoins / deleteFamilyJoins)
    //   - PublicNudge (savePublicNudge / fetchPublicNudges / deletePublicNudge / cleanupSentNudges / subscribeToPublicNudges)
    //   - PublicChallenge (savePublicChallenge / fetchPublicChallenges / deletePublicChallenge / updatePublicChallengeProgress / subscribeToPublicChallenges)
    // All of this functionality is now provided by the CKShare-protected family zone — see
    // saveFamilyZoneMember / saveFamilyZoneChallenge / saveFamilyZoneNudge below.
    // FamilyInvite remains in the public DB as a deliberately non-sensitive discovery layer
    // that carries the CKShare URL for joiners.

    
    // MARK: - Family Zone CRUD (CKShare-protected)
    // All family health data goes through these methods.
    // Records live in a shared CKRecordZone inside the creator's private database.
    // Participants access the zone via CKShare (Apple-managed access control).
    
    private var zoneManager: FamilyZoneManager { FamilyZoneManager.shared }
    
    // MARK: Shared Family Members
    
    /// Save or update a family member record in the shared family zone.
    func saveFamilyZoneMember(_ member: FamilyMemberActivity) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            throw FamilyZoneError.noFamilyZone
        }
        
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: member.id, zoneID: zoneID)
        
        let record: CKRecord
        if let existing = try? await database.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: RecordType.sharedFamilyMember.rawValue, recordID: recordID)
        }
        
        member.applyToRecord(record)
        
        do {
            try await database.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            guard let fresh = try? await database.record(for: recordID) else { throw error }
            member.applyToRecord(fresh)
            try await database.save(fresh)
        }
    }
    
    /// Fetch all family members from the shared family zone.
    func fetchFamilyZoneMembers() async throws -> [FamilyMemberActivity] {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            return []
        }
        
        let database = zoneManager.familyDatabase()
        let query = CKQuery(
            recordType: RecordType.sharedFamilyMember.rawValue,
            predicate: NSPredicate(value: true)
        )
        
        let results = try await database.records(matching: query, inZoneWith: zoneID)
        return results.matchResults.compactMap { _, result in
            guard let record = try? result.get() else { return nil }
            return try? record.toFamilyMember()
        }
    }
    
    /// Delete a family member from the shared family zone.
    func deleteFamilyZoneMember(memberId: String) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else { return }
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: memberId, zoneID: zoneID)
        try await database.deleteRecord(withID: recordID)
    }
    
    // MARK: Shared Challenges
    
    /// Save or update a challenge in the shared family zone.
    func saveFamilyZoneChallenge(_ challenge: FamilyChallenge) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            throw FamilyZoneError.noFamilyZone
        }
        
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: challenge.id, zoneID: zoneID)
        
        let record: CKRecord
        if let existing = try? await database.record(for: recordID) {
            record = existing
        } else {
            record = CKRecord(recordType: RecordType.sharedChallenge.rawValue, recordID: recordID)
        }
        
        challenge.applyToRecord(record)
        
        do {
            try await database.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            guard let fresh = try? await database.record(for: recordID) else { throw error }
            challenge.applyToRecord(fresh)
            try await database.save(fresh)
        }
    }
    
    /// Fetch all challenges from the shared family zone.
    func fetchFamilyZoneChallenges() async throws -> [FamilyChallenge] {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            return []
        }
        
        let database = zoneManager.familyDatabase()
        let query = CKQuery(
            recordType: RecordType.sharedChallenge.rawValue,
            predicate: NSPredicate(value: true)
        )
        
        let results = try await database.records(matching: query, inZoneWith: zoneID)
        return results.matchResults.compactMap { _, result in
            guard let record = try? result.get() else { return nil }
            return try? record.toFamilyChallenge()
        }
    }
    
    /// Delete a challenge from the shared family zone.
    func deleteFamilyZoneChallenge(challengeId: String) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else { return }
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: challengeId, zoneID: zoneID)
        try await database.deleteRecord(withID: recordID)
    }
    
    /// Update challenge progress in the shared family zone.
    func updateFamilyZoneChallengeProgress(challengeId: String, progress: Double, progressPercentage: Int) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else { return }
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: challengeId, zoneID: zoneID)
        
        let record = try await database.record(for: recordID)
        record["progress"] = progress
        record["progressPercentage"] = progressPercentage
        try await database.save(record)
    }
    
    // MARK: Shared Nudges
    
    /// Save a nudge in the shared family zone.
    func saveFamilyZoneNudge(_ nudge: NudgeData, recipientId: String, senderId: String, senderName: String) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            throw FamilyZoneError.noFamilyZone
        }
        
        let database = zoneManager.familyDatabase()
        let recordID = CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID)
        let record = CKRecord(recordType: RecordType.sharedNudge.rawValue, recordID: recordID)
        
        record["recipientId"] = recipientId
        record["senderId"] = senderId
        record["senderName"] = senderName
        record["type"] = nudge.type.rawValue
        record["message"] = nudge.message
        record["timestamp"] = nudge.timestamp
        
        try await database.save(record)
    }
    
    /// Fetch nudges for a recipient from the shared family zone.
    func fetchFamilyZoneNudges(recipientId: String) async throws -> [(nudge: NudgeData, senderId: String, senderName: String, recordId: CKRecord.ID)] {
        guard let zoneID = zoneManager.getFamilyZoneID() else {
            return []
        }
        
        let database = zoneManager.familyDatabase()
        let query = CKQuery(
            recordType: RecordType.sharedNudge.rawValue,
            predicate: NSPredicate(format: "recipientId == %@", recipientId)
        )
        
        let results = try await database.records(matching: query, inZoneWith: zoneID)
        return results.matchResults.compactMap { _, result in
            guard let record = try? result.get(),
                  let nudge = try? record.toNudgeData(),
                  let senderId = record["senderId"] as? String,
                  let senderName = record["senderName"] as? String else { return nil }
            return (nudge: nudge, senderId: senderId, senderName: senderName, recordId: record.recordID)
        }
    }
    
    /// Delete a nudge from the shared family zone.
    func deleteFamilyZoneNudge(recordId: CKRecord.ID) async throws {
        let database = zoneManager.familyDatabase()
        try await database.deleteRecord(withID: recordId)
    }
    
    /// Delete all nudges older than a given age from the shared family zone.
    func cleanupFamilyZoneNudges(olderThan seconds: TimeInterval = 300) async throws {
        guard let zoneID = zoneManager.getFamilyZoneID() else { return }
        
        let cutoff = Date().addingTimeInterval(-seconds)
        let database = zoneManager.familyDatabase()
        let query = CKQuery(
            recordType: RecordType.sharedNudge.rawValue,
            predicate: NSPredicate(format: "timestamp < %@", cutoff as NSDate)
        )
        
        do {
            let results = try await database.records(matching: query, inZoneWith: zoneID)
            let recordIDs = results.matchResults.compactMap { try? $0.1.get().recordID }
            if !recordIDs.isEmpty {
                _ = try await database.modifyRecords(saving: [], deleting: recordIDs)
                AppLogger.info("[CloudKit] Cleaned up \(recordIDs.count) old nudges from family zone", category: .general)
            }
        } catch {
            AppLogger.warning("[CloudKit] Nudge cleanup failed: \(error)", category: .general)
        }
    }
    
    // MARK: - Public Database Purge
    
    /// Delete all current-user records from the public database across both current and legacy
    /// family-related record types. CloudKit only allows deleting records you created, so this
    /// queries by user-specific fields.
    /// Returns the total number of deleted records.
    /// Active record types (current architecture): FamilyInvite.
    /// Legacy record types (kept here only to clean up dev/test data from earlier builds):
    /// FamilyMemberSync, FamilyJoin, PublicNudge, PublicChallenge.
    func purgeAllPublicDatabaseRecords() async throws -> Int {
        let currentUserId = UserPreferencesManager.shared.userId
        var totalDeleted = 0
        
        // 1. FamilyMemberSync (legacy) — record name IS the userId
        totalDeleted += await deletePublicRecordIfExists(
            CKRecord.ID(recordName: currentUserId),
            label: "FamilyMemberSync"
        )
        
        // 2. FamilyInvite (active) — query by inviterId
        totalDeleted += await purgePublicRecords(
            ofType: RecordType.familyInvite.rawValue,
            predicate: NSPredicate(format: "inviterId == %@", currentUserId),
            label: "FamilyInvite"
        )
        
        // 3. FamilyJoin (legacy) — query by inviterId, then joinerId
        totalDeleted += await purgePublicRecords(
            ofType: "FamilyJoin",
            predicate: NSPredicate(format: "inviterId == %@", currentUserId),
            label: "FamilyJoin(inviter)"
        )
        totalDeleted += await purgePublicRecords(
            ofType: "FamilyJoin",
            predicate: NSPredicate(format: "joinerId == %@", currentUserId),
            label: "FamilyJoin(joiner)"
        )
        
        // 4. PublicNudge (legacy) — query by senderId
        totalDeleted += await purgePublicRecords(
            ofType: "PublicNudge",
            predicate: NSPredicate(format: "senderId == %@", currentUserId),
            label: "PublicNudge"
        )
        
        // 5. PublicChallenge (legacy) — query by creatorId
        totalDeleted += await purgePublicRecords(
            ofType: "PublicChallenge",
            predicate: NSPredicate(format: "creatorId == %@", currentUserId),
            label: "PublicChallenge"
        )
        
        // 6. Also delete any known-pattern records (invites keyed by token)
        let localInvites = FamilyModeService.shared.getInvites()
        for invite in localInvites {
            totalDeleted += await deletePublicRecordIfExists(
                CKRecord.ID(recordName: invite.inviteToken),
                label: "FamilyInvite(token)"
            )
        }
        
        // 7. Delete legacy public challenge mirrors keyed by "challenge-<id>"
        let localChallenges = FamilyModeService.shared.getChallenges()
        for challenge in localChallenges {
            totalDeleted += await deletePublicRecordIfExists(
                CKRecord.ID(recordName: "challenge-\(challenge.id)"),
                label: "PublicChallenge(id)"
            )
        }
        
        AppLogger.info("[CloudKit] Purged \(totalDeleted) total records from public database", category: .general)
        return totalDeleted
    }
    
    /// Query and delete matching public DB records, handling pagination and errors.
    private func purgePublicRecords(ofType recordType: String, predicate: NSPredicate, label: String) async -> Int {
        var totalDeleted = 0
        var hasMore = true
        
        while hasMore {
            do {
                let query = CKQuery(recordType: recordType, predicate: predicate)
                let results = try await publicDatabase.records(matching: query, resultsLimit: 400)
                let recordIDs = results.matchResults.compactMap { try? $0.1.get().recordID }
                
                if recordIDs.isEmpty {
                    hasMore = false
                    break
                }
                
                for i in stride(from: 0, to: recordIDs.count, by: 400) {
                    let batch = Array(recordIDs[i..<min(i + 400, recordIDs.count)])
                    do {
                        _ = try await publicDatabase.modifyRecords(saving: [], deleting: batch)
                        totalDeleted += batch.count
                    } catch let error as CKError where error.code == .partialFailure {
                        if let partialErrors = error.partialErrorsByItemID {
                            totalDeleted += max(0, batch.count - partialErrors.count)
                            AppLogger.warning("[CloudKit] Partial failure deleting \(label): \(partialErrors.count) skipped", category: .general)
                        }
                    }
                }
                
                hasMore = results.queryCursor != nil
            } catch let error as CKError where error.code == .unknownItem {
                AppLogger.info("[CloudKit] Record type for \(label) does not exist — skipping", category: .general)
                hasMore = false
            } catch let error as CKError where error.code == .invalidArguments {
                AppLogger.warning("[CloudKit] Query field not indexed for \(label) — skipping (\(error.localizedDescription))", category: .general)
                hasMore = false
            } catch {
                AppLogger.warning("[CloudKit] Error purging \(label): \(error)", category: .general)
                hasMore = false
            }
        }
        
        if totalDeleted > 0 {
            AppLogger.info("[CloudKit] Purged \(totalDeleted) \(label) records", category: .general)
        }
        return totalDeleted
    }
    
    /// Attempt to delete a single record by ID. Returns 1 if deleted, 0 otherwise.
    private func deletePublicRecordIfExists(_ recordID: CKRecord.ID, label: String) async -> Int {
        do {
            try await publicDatabase.deleteRecord(withID: recordID)
            AppLogger.info("[CloudKit] Deleted \(label) record: \(recordID.recordName)", category: .general)
            return 1
        } catch let error as CKError where error.code == .unknownItem {
            return 0
        } catch {
            AppLogger.warning("[CloudKit] Could not delete \(label) \(recordID.recordName): \(error)", category: .general)
            return 0
        }
    }
    
    // MARK: - Schema Health Diagnostics
    
    /// Best-effort schema readiness checks for query fields the app actually uses.
    /// Logs actionable guidance when an index/queryable field is missing.
    func logSchemaHealthCheck(for userId: String) async {
        AppLogger.info("[CloudKit][SchemaCheck] Running schema health checks", category: .general)
        
        do {
            _ = try await fetchInvitesByCreator(userId)
        } catch let error as CKError where error.code == .invalidArguments {
            AppLogger.warning("[CloudKit][SchemaCheck] FamilyInvite.inviterId is not queryable. Mark it queryable in CloudKit Dashboard.", category: .general)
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

