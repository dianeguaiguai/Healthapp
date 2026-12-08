import Foundation
import CloudKit
import Security

// MARK: - Family Zone Manager
/// Manages the CKRecordZone + CKShare lifecycle for secure family data sharing.
/// All family health data lives in a shared zone within the creator's private database.
/// Other family members access it via CKShare (Apple's built-in access control).
class FamilyZoneManager {
    static let shared = FamilyZoneManager()
    
    private let container: CKContainer
    private let privateDatabase: CKDatabase
    
    private init() {
        container = CKContainer(identifier: "iCloud.com.CircadianOptimizerApp")
        privateDatabase = container.privateCloudDatabase
    }
    
    // MARK: - Zone Lifecycle
    
    /// Create a new family zone and CKShare. Called when the current user creates the first invite.
    /// Returns the share URL that should be embedded in invite records.
    @discardableResult
    func createFamilyZone() async throws -> URL {
        let zoneID = CKRecordZone.ID(zoneName: "FamilyZone", ownerName: CKCurrentUserDefaultName)
        
        // Create the zone
        let zone = CKRecordZone(zoneID: zoneID)
        do {
            _ = try await privateDatabase.save(zone)
            AppLogger.info("[FamilyZone] Created zone: \(zoneID.zoneName)", category: .general)
        } catch let error as CKError where error.code == .serverRecordChanged {
            AppLogger.info("[FamilyZone] Zone already exists, reusing", category: .general)
        }
        
        // Create a share on the zone
        let shareID = CKRecord.ID(recordName: "FamilyShare", zoneID: zoneID)
        
        // Check if share already exists
        if let existingShare = try? await privateDatabase.record(for: shareID) as? CKShare,
           let existingURL = existingShare.url {
            AppLogger.info("[FamilyZone] Share already exists, reusing URL", category: .general)
            saveZoneConfig(zoneID: zoneID, shareURL: existingURL)
            return existingURL
        }
        
        // We need a root record in the zone for the share to attach to.
        // This record holds the family metadata.
        let rootRecordID = CKRecord.ID(recordName: "FamilyRoot", zoneID: zoneID)
        let rootRecord: CKRecord
        if let existing = try? await privateDatabase.record(for: rootRecordID) {
            rootRecord = existing
        } else {
            rootRecord = CKRecord(recordType: "FamilyRoot", recordID: rootRecordID)
            rootRecord["createdBy"] = UserPreferencesManager.shared.userId
            rootRecord["createdAt"] = Date()
        }
        
        let share = CKShare(rootRecord: rootRecord, shareID: shareID)
        share[CKShare.SystemFieldKey.title] = "Family Health Data"
        share.publicPermission = .none
        
        // Save root record + share together
        _ = try await privateDatabase.modifyRecords(
            saving: [rootRecord, share],
            deleting: [],
            savePolicy: .changedKeys
        )
        
        guard let shareURL = share.url else {
            throw FamilyZoneError.shareURLMissing
        }
        
        AppLogger.success("[FamilyZone] Created share with URL: \(shareURL)", category: .general)
        saveZoneConfig(zoneID: zoneID, shareURL: shareURL)
        
        return shareURL
    }
    
    /// Accept a CKShare from another user. Called when the joiner accepts an invite.
    func acceptShare(metadata: CKShare.Metadata) async throws {
        let operation = CKAcceptSharesOperation(shareMetadatas: [metadata])
        
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var didResume = false
            
            operation.perShareResultBlock = { meta, result in
                switch result {
                case .success:
                    AppLogger.info("[FamilyZone] Accepted share for zone: \(meta.share.recordID.zoneID.zoneName)", category: .general)
                case .failure(let error):
                    AppLogger.error("[FamilyZone] Per-share acceptance failed: \(error)", category: .general)
                }
            }
            
            operation.acceptSharesResultBlock = { result in
                guard !didResume else { return }
                didResume = true
                switch result {
                case .success:
                    continuation.resume()
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
            
            container.add(operation)
        }
        
        // Store the zone info from the accepted share
        let zoneID = metadata.share.recordID.zoneID
        saveZoneConfig(zoneID: zoneID, shareURL: nil, role: .participant)
        
        AppLogger.success("[FamilyZone] Share accepted, zone: \(zoneID.zoneName), owner: \(zoneID.ownerName)", category: .general)
    }
    
    /// Accept a share by fetching metadata from a URL first, then accepting.
    /// This is the programmatic path used when the user taps "Accept" in our custom UI.
    func acceptShare(from shareURL: URL) async throws {
        let metadata = try await fetchShareMetadata(from: shareURL)
        try await acceptShare(metadata: metadata)
    }
    
    /// Fetch CKShare.Metadata from a share URL.
    func fetchShareMetadata(from shareURL: URL) async throws -> CKShare.Metadata {
        let operation = CKFetchShareMetadataOperation(shareURLs: [shareURL])
        operation.shouldFetchRootRecord = false
        
        return try await withCheckedThrowingContinuation { continuation in
            var didResume = false
            var fetchedMetadata: CKShare.Metadata?
            
            operation.perShareMetadataResultBlock = { url, result in
                switch result {
                case .success(let metadata):
                    fetchedMetadata = metadata
                case .failure(let error):
                    AppLogger.error("[FamilyZone] Failed to fetch share metadata: \(error)", category: .general)
                }
            }
            
            operation.fetchShareMetadataResultBlock = { result in
                guard !didResume else { return }
                didResume = true
                switch result {
                case .success:
                    if let metadata = fetchedMetadata {
                        continuation.resume(returning: metadata)
                    } else {
                        continuation.resume(throwing: FamilyZoneError.shareMetadataNotFound)
                    }
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
            
            container.add(operation)
        }
    }
    
    // MARK: - Zone Access
    
    /// Get the family zone ID. Returns nil if user hasn't created or joined a family.
    func getFamilyZoneID() -> CKRecordZone.ID? {
        guard let config = loadZoneConfig() else { return nil }
        return CKRecordZone.ID(zoneName: config.zoneName, ownerName: config.ownerName)
    }
    
    /// Get the stored share URL for embedding in invites.
    func getShareURL() -> URL? {
        guard let config = loadZoneConfig(), let urlString = config.shareURLString else { return nil }
        return URL(string: urlString)
    }
    
    /// Whether the current user is the zone owner (family creator) or a participant (joiner).
    func isZoneOwner() -> Bool {
        guard let config = loadZoneConfig() else { return false }
        return config.role == .owner
    }
    
    /// Whether the user has an active family zone (created or joined).
    func hasFamilyZone() -> Bool {
        return loadZoneConfig() != nil
    }
    
    /// The correct database to use for reading family zone records.
    /// Zone owner reads from privateDatabase; participants read from sharedDatabase.
    func familyDatabase() -> CKDatabase {
        if isZoneOwner() {
            return container.privateCloudDatabase
        } else {
            return container.sharedCloudDatabase
        }
    }
    
    // MARK: - Zone Subscriptions
    
    /// Subscribe to all changes in the family zone for real-time push updates.
    func subscribeToFamilyZone() async throws {
        guard let zoneID = getFamilyZoneID() else {
            AppLogger.warning("[FamilyZone] No family zone to subscribe to", category: .general)
            return
        }
        
        let subscriptionID = "familyZoneChanges"
        let subscription = CKRecordZoneSubscription(zoneID: zoneID, subscriptionID: subscriptionID)
        
        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.shouldSendContentAvailable = true
        subscription.notificationInfo = notificationInfo
        
        let database = familyDatabase()
        
        do {
            try await database.save(subscription)
            AppLogger.info("[FamilyZone] Subscribed to zone changes: \(zoneID.zoneName)", category: .general)
        } catch let error as CKError where error.code == .serverRejectedRequest {
            AppLogger.info("[FamilyZone] Zone subscription already exists", category: .general)
        }
    }
    
    // MARK: - Leave / Delete Family
    
    /// Leave the family. Removes the current user's data from the shared zone
    /// and clears the local zone config.
    func leaveFamilyZone(currentUserId: String) async {
        guard let zoneID = getFamilyZoneID() else { return }
        let database = familyDatabase()
        
        // Delete current user's SharedFamilyMember record from the zone
        let memberRecordID = CKRecord.ID(recordName: currentUserId, zoneID: zoneID)
        do {
            try await database.deleteRecord(withID: memberRecordID)
            AppLogger.info("[FamilyZone] Deleted own member record from shared zone", category: .general)
        } catch {
            AppLogger.warning("[FamilyZone] Could not delete own member record: \(error)", category: .general)
        }
        
        // If owner, delete the entire zone (removes all data for all participants)
        if isZoneOwner() {
            do {
                _ = try await privateDatabase.modifyRecordZones(
                    saving: [],
                    deleting: [zoneID]
                )
                AppLogger.info("[FamilyZone] Deleted family zone", category: .general)
            } catch {
                AppLogger.warning("[FamilyZone] Could not delete zone: \(error)", category: .general)
            }
        }
        
        clearZoneConfig()
        AppLogger.info("[FamilyZone] Left family zone, config cleared", category: .general)
    }
    
    // MARK: - Keychain Storage
    
    private struct ZoneConfig: Codable {
        let zoneName: String
        let ownerName: String
        let shareURLString: String?
        let role: FamilyRole
        
        enum FamilyRole: String, Codable {
            case owner
            case participant
        }
    }
    
    private let keychainAccount = "com.circadianoptimizer.familyZoneConfig"
    
    private func saveZoneConfig(zoneID: CKRecordZone.ID, shareURL: URL?, role: ZoneConfig.FamilyRole = .owner) {
        let config = ZoneConfig(
            zoneName: zoneID.zoneName,
            ownerName: zoneID.ownerName,
            shareURLString: shareURL?.absoluteString,
            role: role
        )
        
        guard let data = try? JSONEncoder().encode(config) else {
            AppLogger.error("[FamilyZone] Failed to encode zone config", category: .general)
            return
        }
        
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrService as String: "FamilyZone"
        ]
        
        // Delete existing
        SecItemDelete(query as CFDictionary)
        
        // Add new
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        if status != errSecSuccess {
            AppLogger.error("[FamilyZone] Keychain save failed: \(status)", category: .general)
        }
    }
    
    private func loadZoneConfig() -> ZoneConfig? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrService as String: "FamilyZone",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        guard status == errSecSuccess,
              let data = result as? Data,
              let config = try? JSONDecoder().decode(ZoneConfig.self, from: data) else {
            return nil
        }
        
        return config
    }
    
    private func clearZoneConfig() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrService as String: "FamilyZone"
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Errors

enum FamilyZoneError: LocalizedError {
    case shareURLMissing
    case shareMetadataNotFound
    case noFamilyZone
    case zoneCreationFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .shareURLMissing:
            return "Failed to get share URL after creating the share."
        case .shareMetadataNotFound:
            return "Could not fetch share metadata. The share may have been revoked."
        case .noFamilyZone:
            return "No family zone found. Create or join a family first."
        case .zoneCreationFailed(let error):
            return "Failed to create family zone: \(error.localizedDescription)"
        }
    }
}
