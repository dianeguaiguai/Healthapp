import SwiftUI

// MARK: - Invite Family Modal
/// Shows a QR code and share link backed by an opaque CloudKit invite token.
/// The QR code/link contains only the token — no userId or userName exposed in the URL.
struct InviteFamilyModal: View {
    @ObservedObject var viewModel: FamilyModeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var inviteToken: String?
    @State private var qrCodeImage: UIImage?
    @State private var linkCopied = false
    @State private var shareSheet: ShareSheet?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 28) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 44))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.purple, Color.blue],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )

                        Text("Add Family Member")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.primary)

                        Text("Share this code with someone who has the app installed. They can scan it or open the link to join your family.")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .padding(.top, 24)

                    // QR Code
                    VStack(spacing: 16) {
                        if let qrImage = qrCodeImage {
                            Image(uiImage: qrImage)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(width: 200, height: 200)
                                .padding(20)
                                .background(Color.white)
                                .cornerRadius(20)
                                .shadow(color: .black.opacity(0.1), radius: 12, y: 4)
                        } else {
                            ProgressView("Generating QR Code...")
                                .frame(width: 200, height: 200)
                        }

                        Text("Scan with camera or in-app scanner")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }

                    // Action Buttons
                    VStack(spacing: 12) {
                        // Copy Link button
                        Button(action: copyLink) {
                            HStack(spacing: 8) {
                                Image(systemName: linkCopied ? "checkmark.circle.fill" : "doc.on.doc.fill")
                                    .font(.system(size: 16))
                                Text(linkCopied ? "Link Copied!" : "Copy Invite Link")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                linkCopied ?
                                LinearGradient(colors: [Color.green, Color.green.opacity(0.8)], startPoint: .leading, endPoint: .trailing) :
                                LinearGradient(colors: [Color.purple, Color.blue], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(16)
                        }

                        // Share button
                        Button(action: shareInvite) {
                            HStack(spacing: 8) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 16))
                                Text("Share via Messages, AirDrop...")
                                    .font(.system(size: 16, weight: .medium))
                            }
                            .foregroundColor(.purple)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color.purple.opacity(0.1))
                            .cornerRadius(16)
                        }
                    }
                    .padding(.horizontal, 24)

                    // Info note
                    HStack(spacing: 10) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.blue)

                        Text("The other person needs to have CircadianOptimizer installed and be signed in with their iCloud account.")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                    .padding(14)
                    .background(Color.blue.opacity(0.05))
                    .cornerRadius(12)
                    .padding(.horizontal, 24)

                    Spacer(minLength: 20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .sheet(item: $shareSheet) { sheet in
                ShareSheetView(items: sheet.items)
            }
            .onAppear {
                qrCodeImage = nil
                inviteToken = nil
                Task {
                    do {
                        if !FamilyZoneManager.shared.hasFamilyZone() {
                            _ = try await FamilyZoneManager.shared.createFamilyZone()
                        }
                        let token = try await viewModel.prepareInvite()
                        inviteToken = token
                        qrCodeImage = QRCodeService.shared.generateInviteQRCode(token: token)
                    } catch {
                        AppLogger.warning("[InviteFamilyModal] Failed to prepare invite: \(error)", category: .general)
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func copyLink() {
        guard let token = inviteToken else { return }
        let link = viewModel.getInviteURL(token: token)
        UIPasteboard.general.string = link

        withAnimation(.spring(response: 0.3)) {
            linkCopied = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation {
                linkCopied = false
            }
        }
    }

    private func shareInvite() {
        guard let token = inviteToken else { return }
        let content = viewModel.createShareableContent(token: token)
        shareSheet = ShareSheet(items: content)
    }
}

// MARK: - Preview
struct InviteFamilyModal_Previews: PreviewProvider {
    static var previews: some View {
        InviteFamilyModal(viewModel: FamilyModeViewModel())
    }
}
