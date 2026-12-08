import Foundation
import SwiftUI

// MARK: - Deep Link Manager
/// Manages deep linking for family invites and other app features
@MainActor
class DeepLinkManager: ObservableObject {
    static let shared = DeepLinkManager()
    
    @Published var pendingInviteToken: String?
    @Published var shouldShowInviteAcceptance: Bool = false
    @Published var pendingInvite: FamilyInvite?
    @Published var inviteError: InviteError?
    @Published var isProcessingInvite: Bool = false

    enum InviteError: LocalizedError, Equatable {
        case invalidToken
        case inviteNotFound
        case inviteExpired
        case inviteAlreadyUsed
        case networkError
        case unknownError(String)

        var errorDescription: String? {
            switch self {
            case .invalidToken:
                return "Invalid invitation link. Please check the link and try again."
            case .inviteNotFound:
                return "Invitation not found. It may have been cancelled or deleted."
            case .inviteExpired:
                return "This invitation has expired. Please ask for a new invitation."
            case .inviteAlreadyUsed:
                return "This invitation has already been used."
            case .networkError:
                return "Unable to connect. Please check your internet connection and try again."
            case .unknownError(let message):
                return "An error occurred: \(message)"
            }
        }
    }
    
    private init() {}
    
    // MARK: - URL Handling
    
    /// Handle incoming URL (from universal links or custom URL scheme)
    func handleURL(_ url: URL) {
        AppLogger.info("[DeepLink] Received URL: \(url.absoluteString)", category: .general)

        // Handle Universal Links: https://circadianoptimizer.app/...
        if url.scheme == "https" && (url.host == "circadianoptimizer.app" || url.host == "www.circadianoptimizer.app") {
            AppLogger.info("[DeepLink] Processing Universal Link", category: .general)
            handleUniversalLink(url)
            return
        }

        // Handle custom URL scheme: circadianoptimizer://...
        if url.scheme == "circadianoptimizer" {
            AppLogger.info("[DeepLink] Processing custom scheme", category: .general)
            handleCustomScheme(url)
            return
        }

        AppLogger.warning("[DeepLink] Unrecognized URL scheme: \(url.scheme ?? "none")", category: .general)
    }
    
    /// Handle Universal Link (https://circadianoptimizer.app/...)
    private func handleUniversalLink(_ url: URL) {
        let pathComponents = url.pathComponents

        // Handle invite Universal Links: /invite/TOKEN
        if pathComponents.count >= 3 && pathComponents[1] == "invite" {
            let token = pathComponents[2]
            handleInviteToken(token)
        }
    }

    /// Handle custom URL scheme (circadianoptimizer://...)
    private func handleCustomScheme(_ url: URL) {
        // Token-based join: circadianoptimizer://join?token=TOKEN
        if url.host == "join" {
            handleDirectJoinURL(url)
            return
        }
        
        // Legacy format: circadianoptimizer://invite/TOKEN
        if url.host == "invite" {
            let token = String(url.path.dropFirst())
            handleInviteToken(token)
        }
    }
    
    /// Handle the join URL — extracts the opaque token and fetches the invite from CloudKit.
    /// Format: circadianoptimizer://join?token=TOKEN
    private func handleDirectJoinURL(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let token = components.queryItems?.first(where: { $0.name == "token" })?.value,
              !token.isEmpty else {
            AppLogger.error("[DeepLink] Invalid join URL (no token): \(url)", category: .general)
            inviteError = .invalidToken
            return
        }

        AppLogger.info("[DeepLink] Token-based join request, fetching invite from CloudKit (token: \(token))", category: .general)
        inviteError = nil
        isProcessingInvite = true

        Task {
            guard let invite = try? await CloudKitService.shared.fetchInviteByToken(token) else {
                AppLogger.error("[DeepLink] Invite not found for token: \(token)", category: .general)
                isProcessingInvite = false
                inviteError = .invalidToken
                return
            }

            AppLogger.info("[DeepLink] Found invite from \(invite.inviterName) (id: \(invite.inviterId))", category: .general)
            isProcessingInvite = false

            var userInfo: [AnyHashable: Any] = [
                "inviterId": invite.inviterId,
                "inviterName": invite.inviterName
            ]
            if let shareURLString = invite.shareURLString {
                userInfo["shareURLString"] = shareURLString
            }
            NotificationCenter.default.post(
                name: .familyInviteReceived,
                object: nil,
                userInfo: userInfo
            )
        }
    }

    /// Legacy: handle invite token from old-format URLs
    private func handleInviteToken(_ token: String) {
        AppLogger.info("[DeepLink] Processing legacy invite token: \(token)", category: .general)

        inviteError = nil

        guard validateTokenFormat(token) else {
            AppLogger.error("[DeepLink] Invalid token format: \(token)", category: .general)
            inviteError = .invalidToken
            return
        }

        pendingInviteToken = token
        isProcessingInvite = true

        NotificationCenter.default.post(
            name: .familyInviteReceived,
            object: nil,
            userInfo: ["token": token]
        )
    }

    /// Validate invite token format
    private func validateTokenFormat(_ token: String) -> Bool {
        // Basic validation - token should be alphanumeric (with hyphens for UUIDs) and of reasonable length
        let tokenRegex = "^[a-zA-Z0-9\\-]{8,64}$"
        let tokenPredicate = NSPredicate(format: "SELF MATCHES %@", tokenRegex)
        return tokenPredicate.evaluate(with: token)
    }

    /// Handle invite fetch success
    func handleInviteFetchSuccess(_ invite: FamilyInvite) {
        isProcessingInvite = false
        pendingInvite = invite
        shouldShowInviteAcceptance = true
    }

    /// Handle invite fetch failure
    func handleInviteFetchFailure(_ error: Error) {
        isProcessingInvite = false

        // Map error to appropriate invite error
        if let networkError = error as? URLError {
            inviteError = .networkError
        } else if error.localizedDescription.contains("not found") {
            inviteError = .inviteNotFound
        } else if error.localizedDescription.contains("expired") {
            inviteError = .inviteExpired
        } else if error.localizedDescription.contains("already used") {
            inviteError = .inviteAlreadyUsed
        } else {
            inviteError = .unknownError(error.localizedDescription)
        }
    }

    /// Clear invite state
    func clearInviteState() {
        pendingInviteToken = nil
        pendingInvite = nil
        inviteError = nil
        isProcessingInvite = false
        shouldShowInviteAcceptance = false
    }
    
    /// Generate Universal Link invite URL (preferred)
    func generateUniversalLinkURL(token: String) -> URL? {
        return URL(string: "https://circadianoptimizer.app/invite/\(token)")
    }

    /// Generate custom scheme URL (fallback for app-to-app)
    func generateCustomInviteURL(token: String) -> URL? {
        return URL(string: "circadianoptimizer://invite/\(token)")
    }

    /// Generate invite URL with preference for Universal Links
    func generateInviteURL(token: String, preferUniversalLink: Bool = true) -> URL? {
        if preferUniversalLink {
            return generateUniversalLinkURL(token: token)
        } else {
            return generateCustomInviteURL(token: token)
        }
    }
}

