import SwiftUI

// MARK: - Pending Invites Sheet View
/// Sheet view displaying all pending invites
struct PendingInvitesSheetView: View {
    let invites: [FamilyInvite]
    let onResend: (FamilyInvite) -> Void
    let onCancel: (FamilyInvite) -> Void
    let onShare: (FamilyInvite) -> Void
    
    @Environment(\.dismiss) private var dismiss
    @State private var shareSheet: ShareSheet?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    if invites.isEmpty {
                        // Empty state
                        VStack(spacing: 16) {
                            Image(systemName: "envelope.open.fill")
                                .font(.system(size: 48))
                                .foregroundColor(.gray.opacity(0.5))
                            
                            Text("No Pending Invites")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundColor(.primary)
                            
                            Text("All your invites have been responded to")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 60)
                    } else {
                        ForEach(invites) { invite in
                            PendingInviteCard(
                                invite: invite,
                                onResend: {
                                    onResend(invite)
                                },
                                onCancel: {
                                    onCancel(invite)
                                },
                                onShare: {
                                    onShare(invite)
                                }
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
            }
            .navigationTitle("Pending Invites")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(item: $shareSheet) { shareSheet in
            ShareSheetView(items: shareSheet.items)
        }
    }
}

// MARK: - Preview
struct PendingInvitesSheetView_Previews: PreviewProvider {
    static var previews: some View {
        PendingInvitesSheetView(
            invites: [
                FamilyInvite(
                    inviterId: "user1",
                    inviterName: "John Doe",
                    inviteeEmail: "jane@example.com",
                    inviteeName: "Jane Doe",
                    relationship: "Spouse",
                    status: .pending,
                    createdAt: Date().addingTimeInterval(-3600),
                    respondedAt: nil,
                    inviteToken: "abc123"
                )
            ],
            onResend: { _ in },
            onCancel: { _ in },
            onShare: { _ in }
        )
    }
}






