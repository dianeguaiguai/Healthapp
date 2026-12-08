import Foundation
import CoreImage
import UIKit

// MARK: - QR Code Service
/// Generates QR codes and invite URLs for family mode.
/// Uses a direct URL format that encodes the inviter's info — no server-side record needed.
class QRCodeService {
    static let shared = QRCodeService()

    private init() {}

    // MARK: - Direct Invite URL (no stored invite record)

    /// Create an invite URL that encodes the sender's userId and name directly.
    /// Format: circadianoptimizer://join?id=USER_ID&name=URL_ENCODED_NAME
    func createDirectInviteURL(userId: String, userName: String) -> String {
        let shareURLString = FamilyZoneManager.shared.getShareURL()?.absoluteString
        return createDirectInviteURL(userId: userId, userName: userName, shareURLString: shareURLString)
    }

    /// Same as `createDirectInviteURL(userId:userName:)`, but allows specifying the CKShare URL.
    /// If provided, it is added as a `share` query parameter.
    func createDirectInviteURL(userId: String, userName: String, shareURLString: String?) -> String {
        let encodedName = userName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? userName
        var url = "circadianoptimizer://join?id=\(userId)&name=\(encodedName)"
        if let shareURLString {
            let encodedShare = shareURLString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? shareURLString
            url += "&share=\(encodedShare)"
        }
        return url
    }

    /// Extract inviter info from a direct invite URL.
    /// Returns (inviterId, inviterName, shareURLString?) or nil if the URL is not a valid invite.
    func extractDirectInviteInfo(from url: URL) -> (inviterId: String, inviterName: String, shareURLString: String?)? {
        // New format: circadianoptimizer://join?id=...&name=...
        if url.scheme == "circadianoptimizer" && url.host == "join" {
            guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  let queryItems = components.queryItems,
                  let id = queryItems.first(where: { $0.name == "id" })?.value,
                  let name = queryItems.first(where: { $0.name == "name" })?.value,
                  !id.isEmpty else {
                return nil
            }
            let shareURLString = queryItems.first(where: { $0.name == "share" })?.value
            return (inviterId: id, inviterName: name.isEmpty ? "Someone" : name, shareURLString: shareURLString)
        }
        return nil
    }

    // MARK: - Token-Based Invite URL

    /// Create an invite URL with an opaque token — no userId or userName in the URL.
    /// Format: circadianoptimizer://join?token=TOKEN
    func createTokenInviteURL(token: String) -> String {
        return "circadianoptimizer://join?token=\(token)"
    }

    /// Generate QR code image from an opaque invite token
    func generateInviteQRCode(token: String) -> UIImage? {
        let url = createTokenInviteURL(token: token)
        return generateQRCodeImage(from: url)
    }

    // MARK: - QR Code Generation

    /// Generate QR code image from the current user's invite URL
    func generateInviteQRCode(userId: String, userName: String) -> UIImage? {
        let url = createDirectInviteURL(userId: userId, userName: userName)
        return generateQRCodeImage(from: url)
    }

    /// Generate QR code image from string
    func generateQRCodeImage(from string: String) -> UIImage? {
        let data = Data(string.utf8)

        guard let filter = CIFilter(name: "CIQRCodeGenerator") else {
            AppLogger.error("[QRCode] Failed to create QR code filter", category: .general)
            return nil
        }

        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage else {
            AppLogger.error("[QRCode] Failed to generate QR code output image", category: .general)
            return nil
        }

        // Scale up the QR code for better quality
        let scaleX = 200 / outputImage.extent.size.width
        let scaleY = 200 / outputImage.extent.size.height
        let transformedImage = outputImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

        let context = CIContext()
        guard let cgImage = context.createCGImage(transformedImage, from: transformedImage.extent) else {
            AppLogger.error("[QRCode] Failed to create CGImage from CIImage", category: .general)
            return nil
        }

        return UIImage(cgImage: cgImage)
    }

    // MARK: - Shareable Content

    /// Create shareable content (message + QR image) for the current user's invite
    func createShareableContent(userId: String, userName: String, qrCodeImage: UIImage?) -> [Any] {
        let inviteURL = createDirectInviteURL(userId: userId, userName: userName)
        let message = """
        \(userName) invited you to join their family on CircadianOptimizer!

        Open this link in the app: \(inviteURL)

        Or scan the QR code with your camera or in-app scanner.
        """

        var items: [Any] = [message]
        if let qrImage = qrCodeImage {
            items.append(qrImage)
        }
        return items
    }

    // MARK: - Legacy Support

    /// Generate QR code for a FamilyInvite (legacy — kept for pending invites sheet)
    func generateQRCode(for invite: FamilyInvite) -> UIImage? {
        let inviteURL = getCustomSchemeURL(for: invite)
        return generateQRCodeImage(from: inviteURL)
    }

    /// Get custom scheme URL for a FamilyInvite (legacy)
    func getCustomSchemeURL(for invite: FamilyInvite) -> String {
        return "circadianoptimizer://invite/\(invite.inviteToken)"
    }

    /// Create shareable content for a FamilyInvite (legacy)
    func createShareableContent(for invite: FamilyInvite, qrCodeImage: UIImage?) -> [Any] {
        let inviteURL = getCustomSchemeURL(for: invite)
        let message = """
        \(invite.inviterName) invited you to join their family on CircadianOptimizer!

        Open this link in the app: \(inviteURL)

        Or scan the QR code with your camera app.
        """
        var items: [Any] = [message]
        if let qrImage = qrCodeImage { items.append(qrImage) }
        return items
    }

    /// Extract invite token from any supported URL format.
    /// Handles: circadianoptimizer://join?token=TOKEN, circadianoptimizer://invite/TOKEN,
    /// https://circadianoptimizer.app/invite/TOKEN
    func extractInviteToken(from url: URL) -> String? {
        // New token-based join URL: circadianoptimizer://join?token=TOKEN
        if url.scheme == "circadianoptimizer" && url.host == "join" {
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let token = components.queryItems?.first(where: { $0.name == "token" })?.value,
               !token.isEmpty {
                return token
            }
        }

        // Handle Universal Links: https://circadianoptimizer.app/invite/TOKEN
        if url.scheme == "https" && (url.host == "circadianoptimizer.app" || url.host == "www.circadianoptimizer.app") {
            let pathComponents = url.pathComponents
            if pathComponents.count >= 3 && pathComponents[1] == "invite" {
                return pathComponents[2]
            }
        }

        // Handle custom scheme: circadianoptimizer://invite/TOKEN
        if url.scheme == "circadianoptimizer" && url.host == "invite" {
            return String(url.path.dropFirst())
        }

        // Handle alternative Universal Link formats
        if url.pathComponents.contains("invite") {
            if let inviteIndex = url.pathComponents.firstIndex(of: "invite"),
               inviteIndex + 1 < url.pathComponents.count {
                return url.pathComponents[inviteIndex + 1]
            }
        }

        return nil
    }
}
