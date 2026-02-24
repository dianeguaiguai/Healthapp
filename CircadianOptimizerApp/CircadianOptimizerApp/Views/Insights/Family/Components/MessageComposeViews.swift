import SwiftUI
import MessageUI
import Contacts

// MARK: - Email Compose View
/// SwiftUI wrapper for MFMailComposeViewController
struct EmailComposeView: UIViewControllerRepresentable {
    let invite: FamilyInvite
    let onCompletion: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let composer = MFMailComposeViewController()
        composer.mailComposeDelegate = context.coordinator

        // Set up email content
        composer.setToRecipients([invite.inviteeEmail])
        composer.setSubject("🌙 Join my CircadianOptimizer family!")

        let inviteURL = QRCodeService.shared.getCustomSchemeURL(for: invite)
        let emailBody = createEmailBody(inviteURL: inviteURL)

        composer.setMessageBody(emailBody, isHTML: true)

        // Attach QR code if available
        if let qrImage = QRCodeService.shared.generateQRCode(for: invite),
           let imageData = qrImage.pngData() {
            composer.addAttachmentData(
                imageData,
                mimeType: "image/png",
                fileName: "CircadianOptimizer_Invite_QR.png"
            )
        }

        return composer
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {
        // No updates needed
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: EmailComposeView

        init(_ parent: EmailComposeView) {
            self.parent = parent
        }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            // Don't manually dismiss when used in SwiftUI sheet - SwiftUI handles dismissal
            // controller.dismiss(animated: true)

            switch result {
            case .sent:
                parent.onCompletion(true)
            case .cancelled, .failed, .saved:
                parent.onCompletion(false)
            @unknown default:
                parent.onCompletion(false)
            }
        }
    }

    private func createEmailBody(inviteURL: String) -> String {
        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1.0">
            <title>CircadianOptimizer Family Invite</title>
        </head>
        <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.6; color: #333; max-width: 600px; margin: 0 auto; padding: 20px;">

        <div style="text-align: center; margin-bottom: 30px;">
            <div style="width: 80px; height: 80px; background: linear-gradient(135deg, #667eea, #764ba2); border-radius: 20px; display: inline-flex; align-items: center; justify-content: center; font-size: 40px; margin-bottom: 20px;">🌙</div>
            <h1 style="color: #1a1a1a; margin: 0; font-size: 28px;">You're invited to join CircadianOptimizer!</h1>
        </div>

        <div style="background: #f8f9fa; padding: 25px; border-radius: 15px; margin-bottom: 25px;">
            <p style="margin: 0 0 15px 0; font-size: 18px;"><strong>Hi \(invite.inviteeName ?? "there")!</strong></p>
            <p style="margin: 0 0 15px 0;">\(invite.inviterName) has invited you to join their family on <strong>CircadianOptimizer</strong> - the app that helps optimize your daily energy and sleep patterns.</p>
            <p style="margin: 0;"><strong>Relationship:</strong> \(invite.relationship)</p>
        </div>

        <div style="text-align: center; margin: 30px 0;">
            <a href="\(inviteURL)"
               style="display: inline-block; background: #007AFF; color: white; text-decoration: none; padding: 15px 30px; border-radius: 25px; font-weight: 600; font-size: 16px; box-shadow: 0 4px 15px rgba(0, 122, 255, 0.3);">
                📱 Accept Invitation
            </a>
        </div>

        <div style="background: #e3f2fd; padding: 20px; border-radius: 12px; margin: 25px 0;">
            <h3 style="margin: 0 0 15px 0; color: #1565c0;">📲 How to join:</h3>
            <ol style="margin: 0; padding-left: 20px;">
                <li style="margin-bottom: 10px;">Tap the "Accept Invitation" button above</li>
                <li style="margin-bottom: 10px;">If you don't have the app, you'll be directed to download it from the App Store</li>
                <li style="margin-bottom: 10px;">Open the app and the invitation will be automatically processed</li>
                <li style="margin-bottom: 0;">Or scan the QR code attached to this email</li>
            </ol>
        </div>

        <div style="background: #fff3cd; padding: 20px; border-radius: 12px; margin: 25px 0;">
            <h3 style="margin: 0 0 15px 0; color: #856404;">🌟 What you'll get:</h3>
            <ul style="margin: 0; padding-left: 20px;">
                <li style="margin-bottom: 8px;">Track your daily energy patterns together</li>
                <li style="margin-bottom: 8px;">Share motivation and health goals</li>
                <li style="margin-bottom: 8px;">See family activity and encourage each other</li>
                <li style="margin-bottom: 8px;">Participate in family wellness challenges</li>
                <li style="margin-bottom: 0;">Get personalized insights based on your circadian rhythm</li>
            </ul>
        </div>

        <div style="text-align: center; margin: 30px 0; padding: 20px; background: #f1f3f4; border-radius: 12px;">
            <p style="margin: 0 0 10px 0; font-size: 14px; color: #666;">Can't click the button? Copy and paste this link:</p>
            <p style="margin: 0; font-family: 'SF Mono', Monaco, monospace; font-size: 12px; color: #0066cc; word-break: break-all;">\(inviteURL)</p>
        </div>

        <div style="text-align: center; margin-top: 40px; padding-top: 25px; border-top: 1px solid #e1e5e9;">
            <p style="margin: 0; font-size: 14px; color: #666;">
                This invitation was sent by \(invite.inviterName)<br>
                CircadianOptimizer - Optimize your daily energy and sleep patterns
            </p>
        </div>

        </body>
        </html>
        """
    }
}

// MARK: - Message Compose View
/// SwiftUI wrapper for MFMessageComposeViewController
struct MessageComposeView: UIViewControllerRepresentable {
    let invite: FamilyInvite
    let onCompletion: (Bool) -> Void

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let composer = MFMessageComposeViewController()
        composer.messageComposeDelegate = context.coordinator

        // Set recipients if we have phone number info
        // For now, we'll let the user choose the recipient
        // composer.recipients = [phoneNumber]

        let inviteURL = QRCodeService.shared.getCustomSchemeURL(for: invite)
        let messageBody = createMessageBody(inviteURL: inviteURL)

        composer.body = messageBody

        return composer
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {
        // No updates needed
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let parent: MessageComposeView

        init(_ parent: MessageComposeView) {
            self.parent = parent
        }

        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            // Don't manually dismiss when used in SwiftUI sheet - SwiftUI handles dismissal
            // controller.dismiss(animated: true)

            switch result {
            case .sent:
                parent.onCompletion(true)
            case .cancelled, .failed:
                parent.onCompletion(false)
            @unknown default:
                parent.onCompletion(false)
            }
        }
    }

    private func createMessageBody(inviteURL: String) -> String {
        return """
        🌙 Hey \(invite.inviteeName ?? "there")!

        \(invite.inviterName) invited you to join their CircadianOptimizer family! Track energy, optimize sleep, and stay motivated together.

        Tap to join: \(inviteURL)

        Don't have the app? No worries - the link will guide you to download it first! 📱
        """
    }
}

// MARK: - AirDrop Share View
/// SwiftUI wrapper for AirDrop sharing
struct AirDropShareView: UIViewControllerRepresentable {
    let invite: FamilyInvite

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let qrCodeImage = QRCodeService.shared.generateQRCode(for: invite)
        let shareItems = QRCodeService.shared.createShareableContent(for: invite, qrCodeImage: qrCodeImage)

        // Ensure we have content to share
        let finalShareItems = shareItems.isEmpty ? ["Join me on CircadianOptimizer! Use invite code: \(invite.inviteToken)"] : shareItems

        let activityViewController = UIActivityViewController(
            activityItems: finalShareItems,
            applicationActivities: nil
        )

        // Configure for AirDrop specifically
        activityViewController.completionWithItemsHandler = { activityType, completed, _, error in
            // Track AirDrop usage
            if let activityType = activityType {
                AppLogger.info("[InviteDelivery] Shared via: \(activityType.rawValue)", category: .general)
            }
        }

        // Exclude activities that aren't useful for family invites
        activityViewController.excludedActivityTypes = [
            .addToReadingList,
            .assignToContact,
            .saveToCameraRoll, // QR code should go through dedicated flow
            .postToFacebook,
            .postToTwitter,
            .postToWeibo,
            .postToVimeo,
            .postToTencentWeibo,
            .openInIBooks
        ]

        return activityViewController
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // No updates needed
    }
}

// MARK: - Contact Suggestion View
/// Helper view for suggesting contacts for invitations
struct ContactSuggestionView: View {
    @StateObject private var deliveryService = InviteDeliveryService.shared
    @State private var suggestedContacts: [ContactSuggestion] = []
    @State private var isLoadingContacts = false

    let onContactSelected: (ContactSuggestion) -> Void

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Choose Contact")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.primary)

                    Spacer()

                    if isLoadingContacts {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }
                .padding(.horizontal)

                if suggestedContacts.isEmpty && !isLoadingContacts {
                    VStack(spacing: 16) {
                        Image(systemName: "person.crop.circle.badge.questionmark")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        
                        Text("No contacts available")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                        
                        Text("Contacts access may be denied. You can still enter contact information manually.")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(suggestedContacts, id: \.id) { contact in
                                ContactSuggestionCard(
                                    contact: contact,
                                    onTap: { onContactSelected(contact) }
                                )
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.top)
            .navigationTitle("Contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        // Dismiss handled by parent
                    }
                }
            }
        }
        .task {
            await loadContactSuggestions()
        }
    }

    private func loadContactSuggestions() async {
        isLoadingContacts = true

        let contacts = await deliveryService.getContactSuggestions()
        let suggestions = contacts.map { contact in
            ContactSuggestion(
                id: contact.identifier,
                name: "\(contact.givenName) \(contact.familyName)".trimmingCharacters(in: .whitespaces),
                email: contact.emailAddresses.first?.value as String? ?? "",
                relationship: extractRelationship(from: contact) ?? "Family"
            )
        }

        await MainActor.run {
            self.suggestedContacts = suggestions
            self.isLoadingContacts = false
        }
    }

    private func extractRelationship(from contact: CNContact) -> String? {
        // Try to extract relationship from contact relations
        for relation in contact.contactRelations {
            if let label = relation.label {
                let localizedLabel = CNLabeledValue<NSString>.localizedString(forLabel: label)
                return localizedLabel.capitalized
            }
        }
        return nil
    }
}

// MARK: - Contact Suggestion Card

struct ContactSuggestionCard: View {
    let contact: ContactSuggestion
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Avatar
                Text(String(contact.name.prefix(1)))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.blue)
                    .cornerRadius(20)

                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.name)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)

                    if !contact.email.isEmpty {
                        Text(contact.email)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }

                    Text(contact.relationship)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color.white)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.gray.opacity(0.2), lineWidth: 1)
            )
        }
    }
}

// MARK: - Supporting Types

struct ContactSuggestion: Identifiable {
    let id: String
    let name: String
    let email: String
    let relationship: String
}