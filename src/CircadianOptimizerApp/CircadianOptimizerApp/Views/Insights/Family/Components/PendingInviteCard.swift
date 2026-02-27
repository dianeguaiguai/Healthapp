import SwiftUI

// MARK: - Pending Invite Card
/// Card displaying a pending family invite with QR code and sharing options
struct PendingInviteCard: View {
    let invite: FamilyInvite
    let onResend: () -> Void
    let onCancel: () -> Void
    let onShare: () -> Void

    @State private var showQRCode = false
    @State private var qrCodeImage: UIImage?

    private var timeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: invite.createdAt, relativeTo: Date())
    }

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "envelope.fill")
                        .font(.system(size: 24))
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Invite Sent")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)

                        Text("to \(invite.inviteeName ?? "Unknown")")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                // Status badge
                HStack(spacing: 4) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)

                    Text(invite.status.displayName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(statusColor)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(statusColor.opacity(0.1))
                .cornerRadius(12)
            }

            // Invite details
            VStack(spacing: 8) {
                HStack {
                    Text("Email:")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(invite.inviteeEmail)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                    Spacer()
                }

                HStack {
                    Text("Relationship:")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(invite.relationship)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                    Spacer()
                }

                HStack {
                    Text("Sent:")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Text(timeAgo)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                    Spacer()
                }
            }

            // QR Code section (toggleable)
            if showQRCode {
                VStack(spacing: 12) {
                    Divider()

                    if let qrImage = qrCodeImage {
                        VStack(spacing: 8) {
                            Text("QR Code to Share")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.secondary)

                            Image(uiImage: qrImage)
                                .resizable()
                                .interpolation(.none)
                                .scaledToFit()
                                .frame(width: 120, height: 120)
                                .background(Color.white)
                                .cornerRadius(8)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8)
                                        .strokeBorder(Color.gray.opacity(0.2), lineWidth: 1)
                                )
                        }
                    } else {
                        ProgressView("Generating QR Code...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .frame(height: 40)
                    }
                }
            }

            // Action buttons
            HStack(spacing: 12) {
                // QR Code toggle
                Button(action: {
                    toggleQRCode()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: showQRCode ? "qrcode" : "qrcode.viewfinder")
                            .font(.system(size: 12))
                        Text(showQRCode ? "Hide QR" : "QR Code")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.blue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                }

                // Share button
                Button(action: onShare) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12))
                        Text("Share")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(12)
                }

                Spacer()

                // Cancel button
                Button(action: onCancel) {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                        Text("Cancel")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.red)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(12)
                }
            }
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [
                    Color.orange.opacity(0.05),
                    Color.yellow.opacity(0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.orange.opacity(0.3), Color.yellow.opacity(0.3)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2
                )
        )
        .padding(.horizontal, 16)
        .onAppear {
            generateQRCodeIfNeeded()
        }
    }

    // MARK: - Computed Properties

    private var statusColor: Color {
        switch invite.status {
        case .pending:
            return .orange
        case .accepted:
            return .green
        case .declined:
            return .red
        case .expired:
            return .gray
        }
    }

    // MARK: - Methods

    private func toggleQRCode() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            showQRCode.toggle()
        }
        generateQRCodeIfNeeded()
    }

    private func generateQRCodeIfNeeded() {
        if qrCodeImage == nil {
            qrCodeImage = QRCodeService.shared.generateQRCode(for: invite)
        }
    }
}

// MARK: - FamilyInvite Extension
extension FamilyInvite.InviteStatus {
    var displayName: String {
        switch self {
        case .pending:
            return "Pending"
        case .accepted:
            return "Accepted"
        case .declined:
            return "Declined"
        case .expired:
            return "Expired"
        }
    }
}

// MARK: - Preview
struct PendingInviteCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack(spacing: 16) {
                PendingInviteCard(
                    invite: FamilyInvite(
                        inviterId: "user1",
                        inviterName: "John Doe",
                        inviteeEmail: "jane@example.com",
                        inviteeName: "Jane Doe",
                        relationship: "Spouse",
                        status: .pending,
                        createdAt: Date().addingTimeInterval(-3600), // 1 hour ago
                        respondedAt: nil,
                        inviteToken: "abc123"
                    ),
                    onResend: {},
                    onCancel: {},
                    onShare: {}
                )
            }
            .padding()
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}