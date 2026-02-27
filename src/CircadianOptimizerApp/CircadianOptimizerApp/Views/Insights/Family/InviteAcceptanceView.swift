import SwiftUI

// MARK: - Invite Acceptance View (Simplified)
/// Simple confirmation screen: shows who invited you, Accept or Decline.
struct InviteAcceptanceView: View {
    let invite: FamilyInvite
    @ObservedObject var viewModel: FamilyModeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var isProcessing = false
    @State private var showSuccess = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            ZStack {
                // Background
                LinearGradient(
                    colors: [Color.blue.opacity(0.08), Color.purple.opacity(0.04), Color.white],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if showSuccess {
                    successView
                } else {
                    inviteView
                }
            }
            .navigationTitle("Family Invite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !isProcessing && !showSuccess {
                        Button("Cancel") { dismiss() }
                    }
                }
                if showSuccess {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Done") { dismiss() }
                    }
                }
            }
        }
    }

    // MARK: - Invite View

    private var inviteView: some View {
        VStack(spacing: 32) {
            Spacer()

            // Icon
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.15), Color.purple.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)

                Image(systemName: "person.2.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            // Message
            VStack(spacing: 12) {
                Text("\(invite.inviterName)")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.primary)

                Text("wants you to join their family")
                    .font(.system(size: 18))
                    .foregroundColor(.secondary)

                Text("You'll be able to see each other's energy patterns, share health goals, and participate in challenges together.")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.top, 4)
            }

            if let error = errorMessage {
                Text(error)
                    .font(.system(size: 14))
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            // Buttons
            VStack(spacing: 14) {
                Button(action: acceptInvite) {
                    HStack(spacing: 8) {
                        if isProcessing {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16))
                        }
                        Text("Join Family")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: Color.blue.opacity(0.3), radius: 8, y: 4)
                }
                .disabled(isProcessing)

                Button(action: declineInvite) {
                    Text("No Thanks")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .disabled(isProcessing)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    // MARK: - Success View

    private var successView: some View {
        VStack(spacing: 32) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.1))
                    .frame(width: 100, height: 100)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundColor(.green)
            }

            VStack(spacing: 12) {
                Text("You're In!")
                    .font(.system(size: 28, weight: .bold))

                Text("You've joined \(invite.inviterName)'s family. You can now see each other's progress and participate in challenges.")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            Button(action: { dismiss() }) {
                Text("Get Started")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.green)
                    .cornerRadius(16)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
    }

    // MARK: - Actions

    private func acceptInvite() {
        isProcessing = true
        errorMessage = nil

        Task {
            await viewModel.acceptInvite(invite)
            await MainActor.run {
                isProcessing = false
                withAnimation(.spring(response: 0.4)) {
                    showSuccess = true
                }
            }
        }
    }

    private func declineInvite() {
        Task {
            await viewModel.declineInvite(invite)
            await MainActor.run {
                dismiss()
            }
        }
    }
}

// MARK: - Preview
struct InviteAcceptanceView_Previews: PreviewProvider {
    static var previews: some View {
        InviteAcceptanceView(
            invite: FamilyInvite(
                inviterId: "user123",
                inviterName: "Mom",
                inviteeEmail: "",
                inviteeName: nil,
                relationship: "Family"
            ),
            viewModel: FamilyModeViewModel()
        )
    }
}
