import Foundation
import CloudKit
import SwiftUI

// MARK: - Family Sharing Service
/// Manages CloudKit sharing for family member records
@MainActor
class FamilySharingService {
    static let shared = FamilySharingService()
    
    private let cloudKitService = CloudKitService.shared
    private let container: CKContainer
    
    private init() {
        container = CKContainer(identifier: "iCloud.com.CircadianOptimizerApp")
    }
    
    // MARK: - Share Creation
    
    /// Create a share for a family member record to invite another user
    /// - Parameters:
    ///   - memberId: The ID of the member record to share
    ///   - inviteeEmail: Email or ID of the user to share with (used for logging)
    /// - Returns: The created CKShare
    func createShareForMember(_ memberId: String, inviteeEmail: String) async throws -> CKShare {
        // Get the member record from private database
        let recordID = CKRecord.ID(recordName: memberId)
        let privateDatabase = container.privateCloudDatabase
        
        guard let record = try? await privateDatabase.record(for: recordID) else {
            throw FamilySharingError.memberRecordNotFound
        }
        
        // Check if share already exists
        // Query for shares and check if any share's root record matches our member record
        // We'll query all shares and check their parent references
        let shareQuery = CKQuery(recordType: "cloudkit.share", predicate: NSPredicate(value: true))
        if let existingShares = try? await privateDatabase.records(matching: shareQuery) {
            for (_, result) in existingShares.matchResults {
                if case .success(let shareRecord) = result, let share = shareRecord as? CKShare {
                    // Get the root record ID from the share's parent reference
                    // CKShare stores the root record reference in the parent field
                    if let parentRef = share["parent"] as? CKRecord.Reference,
                       parentRef.recordID == recordID {
                        AppLogger.info("[FamilySharing] Share already exists for member \(memberId)", category: .general)
                        return share
                    }
                }
            }
        }
        
        // Create new share
        let share = CKShare(rootRecord: record)
        share[CKShare.SystemFieldKey.title] = "Family Member: \(record["name"] as? String ?? "Member")"
        share.publicPermission = .none // Private share
        
        // Note: Participants will be added when the share is accepted via share metadata
        // For now, we create the share and the participant can accept it
        
        // Save share
        let modifyOperation = CKModifyRecordsOperation(recordsToSave: [record, share], recordIDsToDelete: nil)
        modifyOperation.savePolicy = .changedKeys
        modifyOperation.qualityOfService = .userInitiated
        
        return try await withCheckedThrowingContinuation { continuation in
            modifyOperation.modifyRecordsResultBlock = { result in
                switch result {
                case .success:
                    AppLogger.info("[FamilySharing] Successfully created share for member \(memberId)", category: .general)
                    continuation.resume(returning: share)
                case .failure(let error):
                    AppLogger.error("[FamilySharing] Failed to create share: \(error)", category: .general)
                    continuation.resume(throwing: self.mapError(error))
                }
            }
            
            privateDatabase.add(modifyOperation)
        }
    }
    
    /// Create share with retry logic for network failures
    func createShareWithRetry(_ memberId: String, inviteeEmail: String, maxRetries: Int = 3) async throws -> CKShare {
        var retryCount = 0
        var lastError: Error?
        
        while retryCount < maxRetries {
            do {
                return try await createShareForMember(memberId, inviteeEmail: inviteeEmail)
            } catch let error as FamilySharingError {
                if case .networkUnavailable = error, retryCount < maxRetries - 1 {
                    retryCount += 1
                    lastError = error
                    // Exponential backoff
                    let delay = pow(2.0, Double(retryCount))
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    continue
                } else {
                    throw error
                }
            } catch {
                lastError = error
                if retryCount < maxRetries - 1 {
                    retryCount += 1
                    let delay = pow(2.0, Double(retryCount))
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    continue
                } else {
                    throw error
                }
            }
        }
        
        throw lastError ?? FamilySharingError.sharingFailed(NSError(domain: "FamilySharing", code: -1))
    }
    
    // MARK: - Share Acceptance
    
    /// Accept a share using share metadata
    /// - Parameter shareMetadata: The share metadata from the invite
    func acceptShare(_ shareMetadata: CKShare.Metadata) async throws {
        let sharedDatabase = container.sharedCloudDatabase
        
        // Check if share is still valid
        guard let share = try? await sharedDatabase.record(for: shareMetadata.share.recordID) as? CKShare else {
            throw FamilySharingError.shareExpired
        }
        
        // Note: CKShare doesn't have a direct expirationDate property
        // CloudKit handles expiration automatically, so if we can fetch the share, it's valid
        
        // Accept the share using CloudKit's accept operation
        let acceptOperation = CKAcceptSharesOperation(shareMetadatas: [shareMetadata])
        acceptOperation.perShareResultBlock = { metadata, result in
            switch result {
            case .success:
                AppLogger.info("[FamilySharing] Successfully accepted share for \(metadata.share.recordID.recordName)", category: .general)
            case .failure(let error):
                AppLogger.error("[FamilySharing] Failed to accept share: \(error)", category: .general)
            }
        }
        
        return try await withCheckedThrowingContinuation { continuation in
            acceptOperation.acceptSharesResultBlock = { result in
                switch result {
                case .success:
                    continuation.resume()
                case .failure(let error):
                    continuation.resume(throwing: self.mapError(error))
                }
            }
            
            container.add(acceptOperation)
        }
    }
    
    // MARK: - Share Status
    
    /// Check the status of a share for a member
    /// - Parameter memberId: The member ID to check
    /// - Returns: The share status
    func checkShareStatus(for memberId: String) async -> ShareStatus {
        let privateDatabase = container.privateCloudDatabase
        let sharedDatabase = container.sharedCloudDatabase
        
        // Check if record exists in private database (owned by current user)
        let recordID = CKRecord.ID(recordName: memberId)
        
        do {
            // Try to fetch from private database first
            if let _ = try? await privateDatabase.record(for: recordID) {
                // Check if there's a share
                let query = CKQuery(recordType: "cloudkit.share", predicate: NSPredicate(format: "share.recordID.recordName == %@", memberId))
                let results = try await privateDatabase.records(matching: query)
                
                if !results.matchResults.isEmpty {
                    return .shared
                } else {
                    return .notShared
                }
            }
            
            // Try shared database (if we're a participant)
            if let _ = try? await sharedDatabase.record(for: recordID) {
                return .participant
            }
        } catch {
            AppLogger.warning("[FamilySharing] Error checking share status: \(error)", category: .general)
        }
        
        return .notShared
    }
    
    // MARK: - Share Management
    
    /// Remove a participant from a share (revoke access)
    /// - Parameters:
    ///   - shareRecordID: The record ID of the share to modify
    ///   - participant: The participant to remove
    func removeParticipant(from shareRecordID: CKRecord.ID, participant: CKShare.Participant) async throws {
        // Fetch the share fresh from the database to get a mutable copy
        let privateDatabase = container.privateCloudDatabase
        guard let share = try? await privateDatabase.record(for: shareRecordID) as? CKShare else {
            throw FamilySharingError.shareExpired
        }
        
        // Filter out the participant to remove
        // Note: participants is actually mutable when fetched fresh, but we need to be careful
        // The proper way is to create a new array and CloudKit will handle the update
        let updatedParticipants = share.participants.filter { 
            $0.userIdentity.userRecordID != participant.userIdentity.userRecordID
        }
        
        // Use KVC to update participants (CloudKit's recommended approach for immutable properties)
        share.setValue(updatedParticipants, forKey: "participants")
        
        try await privateDatabase.save(share)
    }
    
    /// Update participant permissions
    ///
    /// - Important: CloudKit does not support directly modifying `CKShare.Participant` permission
    ///   properties. The proper approach is to remove and re-add the participant with new permissions,
    ///   or use the system sharing UI (`UICloudSharingController`).
    ///
    /// - Parameters:
    ///   - shareRecordID: The record ID of the share to modify
    ///   - participant: The participant to update
    ///   - permission: The new permission level
    /// - Throws: `FamilySharingError.permissionUpdateNotSupported` always, as direct permission
    ///   updates are not supported by CloudKit.
    func updateParticipantPermission(_ shareRecordID: CKRecord.ID, participant: CKShare.Participant, permission: CKShare.ParticipantPermission) async throws {
        // CloudKit CKShare.Participant properties are read-only.
        // Attempting to save a share with modified participant permissions has no effect.
        // The only reliable ways to change permissions are:
        // 1. Remove the participant and re-invite with new permissions
        // 2. Use UICloudSharingController which handles this natively
        AppLogger.warning("[FamilySharing] updateParticipantPermission called but direct permission updates are not supported by CloudKit. Use UICloudSharingController or re-invite the participant.", category: .general)
        throw FamilySharingError.sharingFailed(NSError(domain: "FamilySharing", code: 501, userInfo: [NSLocalizedDescriptionKey: "Direct participant permission updates are not supported by CloudKit. Use UICloudSharingController or re-invite the participant."]))
    }
    
    // MARK: - Error Mapping
    
    private func mapError(_ error: Error) -> FamilySharingError {
        if let ckError = error as? CKError {
            switch ckError.code {
            case .networkUnavailable, .networkFailure:
                return .networkUnavailable(retryAfter: 30)
            case .quotaExceeded:
                return .quotaExceeded
            case .notAuthenticated:
                return .notAuthenticated
            case .permissionFailure:
                return .permissionDenied
            case .unknownItem:
                return .shareExpired
            default:
                return .sharingFailed(ckError)
            }
        }
        return .sharingFailed(error)
    }
}

// MARK: - Share Status

enum ShareStatus {
    case notShared      // Record exists but not shared
    case shared         // Record is shared (current user is owner)
    case participant    // Current user is a participant in the share
    case accessRevoked  // Access was revoked
}

// MARK: - Family Sharing Errors

enum FamilySharingError: LocalizedError {
    case networkUnavailable(retryAfter: TimeInterval)
    case quotaExceeded
    case notAuthenticated
    case permissionDenied
    case shareExpired
    case accessRevoked
    case memberRecordNotFound
    case sharingFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .networkUnavailable:
            return "Network unavailable. Please check your internet connection."
        case .quotaExceeded:
            return "CloudKit quota exceeded. Please try again later."
        case .notAuthenticated:
            return "Not signed in to iCloud. Please sign in to iCloud in Settings."
        case .permissionDenied:
            return "Permission denied. Please grant CloudKit access in Settings."
        case .shareExpired:
            return "This share invitation has expired. Please request a new invitation."
        case .accessRevoked:
            return "Access to this shared data has been revoked."
        case .memberRecordNotFound:
            return "Family member record not found."
        case .sharingFailed(let error):
            return "Failed to share data: \(error.localizedDescription)"
        }
    }
    
    var recoverySuggestion: String? {
        switch self {
        case .networkUnavailable:
            return "Check your internet connection and try again."
        case .quotaExceeded:
            return "Wait a few minutes and try again, or contact support."
        case .notAuthenticated:
            return "Go to Settings > [Your Name] > iCloud and sign in."
        case .permissionDenied:
            return "Go to Settings > Privacy & Security > CloudKit and enable access."
        case .shareExpired:
            return "Ask the family member to send a new invitation."
        case .accessRevoked:
            return "Contact the family member to request access again."
        case .memberRecordNotFound:
            return "The family member may have left the family. Try refreshing."
        case .sharingFailed:
            return "Please try again. If the problem persists, contact support."
        }
    }
}

