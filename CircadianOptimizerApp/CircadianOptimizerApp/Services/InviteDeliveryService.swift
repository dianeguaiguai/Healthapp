import Foundation
import MessageUI
import Contacts
import SwiftUI

// MARK: - Invite Delivery Service
/// Handles multiple delivery channels for family invites
@MainActor
class InviteDeliveryService: NSObject, ObservableObject {
    static let shared = InviteDeliveryService()

    @Published var isDelivering = false
    @Published var deliveryStatus: [String: DeliveryStatus] = [:]
    @Published var lastDeliveryError: String?

    let qrCodeService = QRCodeService.shared
    private let contactStore = CNContactStore()

    // MARK: - Delivery Methods

    enum DeliveryMethod: String, CaseIterable, Codable {
        case email = "email"
        case sms = "sms"
        case airdrop = "airdrop"
        case qrCode = "qr_code"
        case share = "share"

        var displayName: String {
            switch self {
            case .email: return "Email"
            case .sms: return "Messages"
            case .airdrop: return "AirDrop"
            case .qrCode: return "QR Code"
            case .share: return "Share Sheet"
            }
        }

        var systemImage: String {
            switch self {
            case .email: return "envelope.fill"
            case .sms: return "message.fill"
            case .airdrop: return "airpodsmax"
            case .qrCode: return "qrcode"
            case .share: return "square.and.arrow.up.fill"
            }
        }
    }

    enum DeliveryStatus {
        case pending
        case delivering
        case delivered
        case failed(String)
        case cancelled

        var isCompleted: Bool {
            switch self {
            case .delivered, .failed, .cancelled:
                return true
            case .pending, .delivering:
                return false
            }
        }
    }

    // MARK: - Primary Delivery Method

    /// Send invite using preferred delivery method with automatic fallbacks
    func deliverInvite(
        _ invite: FamilyInvite,
        preferredMethods: [DeliveryMethod],
        completion: @escaping (Bool, [DeliveryMethod: DeliveryStatus]) -> Void
    ) {
        isDelivering = true
        deliveryStatus[invite.id] = .delivering

        Task {
            var results: [DeliveryMethod: DeliveryStatus] = [:]
            var successfulDelivery = false

            for method in preferredMethods {
                if successfulDelivery { break } // Stop on first success

                do {
                    let success = try await attemptDelivery(invite, method: method)
                    results[method] = success ? .delivered : .failed("Delivery failed")
                    if success {
                        successfulDelivery = true
                    }
                } catch {
                    results[method] = .failed(error.localizedDescription)
                }
            }

            await MainActor.run {
                self.isDelivering = false
                self.deliveryStatus[invite.id] = successfulDelivery ? .delivered : .failed("All delivery methods failed")
                completion(successfulDelivery, results)
            }
        }
    }

    // MARK: - Individual Delivery Methods

    /// Attempt delivery via specific method
    private func attemptDelivery(_ invite: FamilyInvite, method: DeliveryMethod) async throws -> Bool {
        switch method {
        case .email:
            return try await deliverViaEmail(invite)
        case .sms:
            return try await deliverViaSMS(invite)
        case .airdrop:
            return try await deliverViaAirDrop(invite)
        case .qrCode:
            return try await deliverViaQRCode(invite)
        case .share:
            return try await deliverViaShareSheet(invite)
        }
    }

    /// Deliver invite via email
    private func deliverViaEmail(_ invite: FamilyInvite) async throws -> Bool {
        guard MFMailComposeViewController.canSendMail() else {
            throw DeliveryError.emailNotConfigured
        }

        // Email delivery will be handled by presenting MFMailComposeViewController
        // This is a placeholder that indicates email composition is available
        return true
    }

    /// Deliver invite via SMS/iMessage
    private func deliverViaSMS(_ invite: FamilyInvite) async throws -> Bool {
        guard MFMessageComposeViewController.canSendText() else {
            throw DeliveryError.smsNotConfigured
        }

        // SMS delivery will be handled by presenting MFMessageComposeViewController
        // This is a placeholder that indicates messaging is available
        return true
    }

    /// Deliver invite via AirDrop
    private func deliverViaAirDrop(_ invite: FamilyInvite) async throws -> Bool {
        // AirDrop uses the standard UIActivityViewController with specific activity types
        return true
    }

    /// Deliver invite via QR Code display
    private func deliverViaQRCode(_ invite: FamilyInvite) async throws -> Bool {
        // QR code generation (always available)
        let qrImage = qrCodeService.generateQRCode(for: invite)
        return qrImage != nil
    }

    /// Deliver invite via share sheet
    private func deliverViaShareSheet(_ invite: FamilyInvite) async throws -> Bool {
        // Share sheet is always available on iOS
        return true
    }

    // MARK: - Smart Delivery Suggestions

    /// Get suggested delivery methods based on invite data and device capabilities
    func getSuggestedDeliveryMethods(for invite: FamilyInvite) -> [DeliveryMethod] {
        var suggestions: [DeliveryMethod] = []

        // Email preferred if available
        if hasEmail(invite) && MFMailComposeViewController.canSendMail() {
            suggestions.append(.email)
        }

        // SMS for phone numbers or general messaging
        if MFMessageComposeViewController.canSendText() {
            suggestions.append(.sms)
        }

        // AirDrop for nearby sharing
        suggestions.append(.airdrop)

        // QR Code always available as fallback
        suggestions.append(.qrCode)

        // Share sheet as ultimate fallback
        suggestions.append(.share)

        return suggestions
    }

    /// Check if invite has email information
    private func hasEmail(_ invite: FamilyInvite) -> Bool {
        return !invite.inviteeEmail.isEmpty && invite.inviteeEmail.contains("@")
    }

    // MARK: - Contact Integration

    /// Get contact suggestions based on relationships
    func getContactSuggestions() async -> [CNContact] {
        // Check authorization status on main thread
        let authorizationStatus = await MainActor.run {
            CNContactStore.authorizationStatus(for: .contacts)
        }

        // Request access if not authorized
        if authorizationStatus != .authorized {
            do {
                try await requestContactsAccess()
            } catch {
                AppLogger.warning("[InviteDelivery] Contacts access denied or failed: \(error.localizedDescription)", category: .general)
                return []
            }
        }

        // Double-check authorization status after request
        let finalStatus = await MainActor.run {
            CNContactStore.authorizationStatus(for: .contacts)
        }

        guard finalStatus == .authorized else {
            AppLogger.warning("[InviteDelivery] Contacts access not granted, status: \(finalStatus.rawValue)", category: .general)
            return []
        }

        // Now safely access contacts (must be off main thread to avoid blocking UI)
        do {
            return try await Task.detached(priority: .userInitiated) { [familyRelationships] in
                let keysToFetch = [
                    CNContactGivenNameKey,
                    CNContactFamilyNameKey,
                    CNContactEmailAddressesKey,
                    CNContactPhoneNumbersKey,
                    CNContactRelationsKey
                ] as [CNKeyDescriptor]

                let request = CNContactFetchRequest(keysToFetch: keysToFetch)
                var contacts: [CNContact] = []
                
                let contactStore = CNContactStore()
                try contactStore.enumerateContacts(with: request) { contact, _ in
                    // Filter for contacts that might be family members
                    if Self.isFamilyContact(contact, familyRelationships: familyRelationships) {
                        contacts.append(contact)
                    }
                }

                return Array(contacts.prefix(10)) // Limit to 10 suggestions
            }.value
        } catch {
            AppLogger.error("[InviteDelivery] Failed to fetch contact suggestions: \(error)", category: .general)
            return []
        }
    }

    /// Check if contact might be a family member
    private static func isFamilyContact(_ contact: CNContact, familyRelationships: [String]) -> Bool {
        // Check for family relationships
        for relation in contact.contactRelations {
            let label = relation.label?.lowercased() ?? ""
            if familyRelationships.contains(where: { label.contains($0) }) {
                return true
            }
        }

        // Check if contact has both email and is not a business contact
        let hasEmail = !contact.emailAddresses.isEmpty
        let hasPersonalInfo = !contact.givenName.isEmpty || !contact.familyName.isEmpty

        return hasEmail && hasPersonalInfo
    }

    private let familyRelationships = [
        "spouse", "partner", "husband", "wife",
        "parent", "mother", "father", "mom", "dad",
        "child", "son", "daughter", "kids",
        "sibling", "brother", "sister",
        "family"
    ]

    /// Request contacts access (must be called on main thread)
    private func requestContactsAccess() async throws {
        // Permission requests must happen on main thread
        return try await withCheckedThrowingContinuation { continuation in
            // Ensure we're on main thread for the permission request
            DispatchQueue.main.async {
                self.contactStore.requestAccess(for: .contacts) { granted, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if granted {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: DeliveryError.contactsAccessDenied)
                    }
                }
            }
        }
    }

    // MARK: - Delivery History & Analytics

    /// Track delivery attempt
    func trackDeliveryAttempt(inviteId: String, method: DeliveryMethod, success: Bool) {
        // Store delivery analytics
        let attempt = DeliveryAttempt(
            inviteId: inviteId,
            method: method,
            timestamp: Date(),
            success: success
        )

        saveDeliveryAttempt(attempt)
    }

    private func saveDeliveryAttempt(_ attempt: DeliveryAttempt) {
        // Save to UserDefaults for now (could be moved to Core Data later)
        var attempts = getDeliveryHistory()
        attempts.append(attempt)

        // Keep only last 100 attempts
        if attempts.count > 100 {
            attempts.removeFirst(attempts.count - 100)
        }

        if let data = try? JSONEncoder().encode(attempts) {
            UserDefaults.standard.set(data, forKey: "deliveryHistory")
        }
    }

    /// Get delivery history for analytics
    func getDeliveryHistory() -> [DeliveryAttempt] {
        guard let data = UserDefaults.standard.data(forKey: "deliveryHistory"),
              let attempts = try? JSONDecoder().decode([DeliveryAttempt].self, from: data) else {
            return []
        }
        return attempts
    }

    /// Get delivery success rate by method
    func getDeliveryStats() -> [DeliveryMethod: Double] {
        let history = getDeliveryHistory()
        var stats: [DeliveryMethod: Double] = [:]

        for method in DeliveryMethod.allCases {
            let attempts = history.filter { $0.method == method }
            let successes = attempts.filter { $0.success }

            if !attempts.isEmpty {
                stats[method] = Double(successes.count) / Double(attempts.count)
            }
        }

        return stats
    }
}

// MARK: - Supporting Types

enum DeliveryError: LocalizedError {
    case emailNotConfigured
    case smsNotConfigured
    case contactsAccessDenied
    case networkError
    case invalidInviteData
    case userCancelled

    var errorDescription: String? {
        switch self {
        case .emailNotConfigured:
            return "Email is not configured on this device. Please set up Mail app."
        case .smsNotConfigured:
            return "Messages is not configured on this device."
        case .contactsAccessDenied:
            return "Access to contacts was denied. Enable in Settings → Privacy → Contacts."
        case .networkError:
            return "Network connection failed. Please check your internet connection."
        case .invalidInviteData:
            return "Invalid invite information. Please try creating a new invite."
        case .userCancelled:
            return "User cancelled the operation."
        }
    }
}

struct DeliveryAttempt: Codable {
    let inviteId: String
    let method: InviteDeliveryService.DeliveryMethod
    let timestamp: Date
    let success: Bool
}