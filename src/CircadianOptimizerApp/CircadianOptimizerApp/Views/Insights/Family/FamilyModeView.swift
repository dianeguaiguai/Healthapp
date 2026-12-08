import SwiftUI
import Combine

// MARK: - Family Mode View
/// Family mode with member activity curves, challenges, and nudge functionality
struct FamilyModeView: View {
    @StateObject private var viewModel = FamilyModeViewModel()
    @StateObject private var deepLinkManager = DeepLinkManager.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var shareSheet: ShareSheet?
    @State private var showInviteError = false
    @State private var showPendingInvitesSheet = false
    @State private var showDeleteChallengeAlert = false
    @State private var challengeToDelete: FamilyChallenge?
    @State private var showLeaveFamilyAlert = false
    @State private var showRemoveMemberAlert = false
    @State private var memberToRemove: FamilyMemberActivity?
    @State private var showPrivacyConsent = false
    @State private var showQRScanner = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Title and subtitle (consistent with other tabs)
            headerSection
            
            Group {
                if userPreferences.hasFamilyDataSharingConsent {
                    familyContent
                } else {
                    consentGateView
                }
            }
        }
        .sheet(isPresented: $showPrivacyConsent) {
            FamilyDataSharingConsentView(
                onConsentGranted: {
                    // Consent granted — family content will appear automatically via @Published
                },
                onConsentDenied: {
                    // User declined — stay on gate view
                }
            )
        }
    }
    
    // MARK: - Consent Gate
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Family")
                .font(.h1)

            Text("Stay healthy together with your family")
                .font(.bodySecondary)
                .foregroundColor(.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 4)
        .background(.ultraThinMaterial.opacity(0.3))
    }
    
    // MARK: - Consent Gate
    /// Shown the first time a user visits the Family tab before granting privacy consent
    private var consentGateView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.purple.opacity(0.15), Color.blue.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 120, height: 120)
                
                Image(systemName: "person.3.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            
            VStack(spacing: 12) {
                Text("Family Mode")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Share energy patterns, set goals, and stay healthy together with your family.")
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
            
            VStack(spacing: 12) {
                privacyFeatureRow(icon: "chart.line.uptrend.xyaxis", text: "See each other's energy levels")
                privacyFeatureRow(icon: "trophy.fill", text: "Create health challenges together")
                privacyFeatureRow(icon: "bell.badge.fill", text: "Send friendly health nudges")
                privacyFeatureRow(icon: "lock.shield.fill", text: "Shared privately via your iCloud (CloudKit Sharing)")
            }
            .padding(.horizontal, 32)
            
            Spacer()
            
            Button(action: { showPrivacyConsent = true }) {
                HStack(spacing: 8) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 16))
                    Text("Review Privacy & Get Started")
                        .font(.system(size: 18, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    LinearGradient(
                        colors: [Color.purple, Color.blue],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(16)
                .shadow(color: Color.purple.opacity(0.4), radius: 12, y: 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }
    
    private func privacyFeatureRow(icon: String, text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 24)
            
            Text(text)
                .font(.system(size: 15))
                .foregroundColor(.white.opacity(0.85))
            
            Spacer()
        }
    }
    
    // MARK: - Family Content (after consent)
    
    private var familyContent: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Family summary card
                familySummaryCard
                
                // Loading indicator during sync
                if viewModel.isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                            .tint(.white)
                        Text("Syncing...")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(.vertical, 8)
                }
                
                // Family activity curves
                if !viewModel.familyMembers.isEmpty {
                    familyActivitySection
                }
                
                // Challenges carousel
                challengesSection
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
        }
        .refreshable {
            await viewModel.syncWithCloud()
        }
        // Background uses parent's oceanDepthGradient from MainAppView
        .sheet(isPresented: $viewModel.showInviteModal) {
            InviteFamilyModal(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showInviteAcceptance) {
            if let invite = viewModel.pendingInvite {
                InviteAcceptanceView(invite: invite, viewModel: viewModel)
                    .onAppear {
                        AppLogger.info("[FamilyModeView] Presenting InviteAcceptanceView for invite: \(invite.id)", category: .general)
                    }
            } else {
                Text("No invite available")
                    .onAppear {
                        AppLogger.warning("[FamilyModeView] No pendingInvite available for sheet", category: .general)
                    }
            }
        }
        .sheet(isPresented: $viewModel.showCreateChallengeModal) {
            CreateChallengeModal(viewModel: viewModel)
        }
        .sheet(isPresented: $showPendingInvitesSheet) {
            PendingInvitesSheetView(
                invites: viewModel.pendingInvites,
                onResend: { invite in
                    viewModel.resendInvite(invite)
                },
                onCancel: { invite in
                    viewModel.cancelInvite(invite)
                },
                onShare: { invite in
                    let shareContent = viewModel.createShareableContent(for: invite)
                    shareSheet = ShareSheet(items: shareContent)
                }
            )
        }
        .fullScreenCover(isPresented: $showQRScanner) {
            QRScannerView { inviterId, inviterName, shareURLString in
                AppLogger.info("[FamilyModeView] QR scanner: join request from \(inviterName)", category: .general)
                viewModel.handleDirectJoinRequest(inviterId: inviterId, inviterName: inviterName, shareURLString: shareURLString)
            }
        }
        .alert("Invitation Error", isPresented: $showInviteError) {
            Button("OK") {
                deepLinkManager.clearInviteState()
            }
        } message: {
            if let error = deepLinkManager.inviteError {
                Text(error.localizedDescription)
            }
        }
        .alert("Delete Challenge", isPresented: $showDeleteChallengeAlert) {
            Button("Cancel", role: .cancel) {
                challengeToDelete = nil
            }
            Button("Delete", role: .destructive) {
                if let challenge = challengeToDelete {
                    viewModel.deleteChallenge(challenge)
                    challengeToDelete = nil
                }
            }
        } message: {
            Text("Are you sure you want to delete this challenge? This action cannot be undone.")
        }
        .alert("Leave Family", isPresented: $showLeaveFamilyAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Leave", role: .destructive) {
                viewModel.leaveFamily()
            }
        } message: {
            Text("Are you sure you want to leave the family? You will be removed from all challenges and will need to be re-invited to join again.")
        }
        .alert("Remove Member", isPresented: $showRemoveMemberAlert) {
            Button("Cancel", role: .cancel) {
                memberToRemove = nil
            }
            Button("Remove", role: .destructive) {
                if let member = memberToRemove {
                    viewModel.removeFamilyMember(memberId: member.id)
                    memberToRemove = nil
                }
            }
        } message: {
            if let member = memberToRemove {
                Text("Remove \(member.name) from your family? They will no longer see your activity or participate in challenges.")
            }
        }
        .overlay {
            if deepLinkManager.isProcessingInvite {
                inviteProcessingOverlay
            }
        }
        .overlay(alignment: .top) {
            if let message = viewModel.nudgeConfirmationMessage {
                HStack(spacing: 8) {
                    Image(systemName: "bell.badge.fill")
                        .foregroundColor(.white)
                    Text(message)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.orange, .pink],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: .orange.opacity(0.4), radius: 8, y: 4)
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: viewModel.nudgeConfirmationMessage)
                .padding(.top, 8)
            }
        }
        .onAppear {
            viewModel.handleFamilyViewAppeared()
        }
        .onDisappear {
            viewModel.handleFamilyViewDisappeared()
        }
        .onReceive(NotificationCenter.default.publisher(for: .familyInviteReceived)) { notification in
            AppLogger.info("[FamilyModeView] Received familyInviteReceived notification", category: .general)
            
            // New format: direct join with inviterId + inviterName
            if let inviterId = notification.userInfo?["inviterId"] as? String,
               let inviterName = notification.userInfo?["inviterName"] as? String {
                AppLogger.info("[FamilyModeView] Direct join request from \(inviterName)", category: .general)
                let shareURLString = notification.userInfo?["shareURLString"] as? String
                viewModel.handleDirectJoinRequest(inviterId: inviterId, inviterName: inviterName, shareURLString: shareURLString)
                return
            }
            
            // Legacy format: token-based lookup
            if let token = notification.userInfo?["token"] as? String {
                AppLogger.info("[FamilyModeView] Processing legacy invite token: \(token)", category: .general)
                viewModel.handleInviteToken(token)
            } else {
                AppLogger.warning("[FamilyModeView] No valid invite data in notification", category: .general)
            }
        }
        .onChange(of: viewModel.showInviteAcceptance) { oldValue, newValue in
            AppLogger.info("[FamilyModeView] showInviteAcceptance changed from \(oldValue) to \(newValue)", category: .general)
        }
        .onChange(of: deepLinkManager.inviteError) { oldValue, newValue in
            if newValue != nil {
                showInviteError = true
            }
        }
    }
    
    // MARK: - Family Summary Card
    
    private var familySummaryCard: some View {
        HStack(spacing: 16) {
            // Left: Family icon and count
            HStack(spacing: 12) {
                Image(systemName: "person.3.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.white)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Family")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    
                    Text("\(viewModel.familyMembers.count) members")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            
            Spacer()
            
            // Right: Action buttons
            HStack(spacing: 8) {
                // Pending invites button
                if !viewModel.pendingInvites.isEmpty {
                    Button(action: {
                        showPendingInvitesSheet = true
                    }) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "envelope.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.white)
                            
                            // Badge
                            Text("\(viewModel.pendingInvites.count)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(4)
                                .background(Color.orange)
                                .clipShape(Circle())
                                .offset(x: 8, y: -8)
                        }
                        .frame(width: 44, height: 44)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                    }
                }
                
                // Scan QR code button
                Button(action: {
                    showQRScanner = true
                }) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                
                // Add Member button (shows your QR code for others to scan)
                Button(action: {
                    viewModel.presentInviteModal()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 12, weight: .semibold))
                        
                        Text("Add")
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(12)
                }
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color.purple, Color.pink],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .cornerRadius(20)
        .shadow(color: Color.purple.opacity(0.3), radius: 12, y: 4)
    }
    
    // MARK: - Family Activity Section
    
    private var familyActivitySection: some View {
        VStack(spacing: 12) {
            VStack(spacing: 12) {
                ForEach(viewModel.familyMembers) { member in
                    FamilyMemberActivityCard(
                        member: member,
                        onNudge: { nudgeType in
                            viewModel.sendNudge(to: member.id, type: nudgeType)
                        },
                        onLeaveFamily: member.isCurrentUser ? {
                            showLeaveFamilyAlert = true
                        } : nil,
                        onRemoveMember: !member.isCurrentUser ? {
                            memberToRemove = member
                            showRemoveMemberAlert = true
                        } : nil
                    )
                }
            }
        }
    }
    
    // MARK: - Challenges Section
    
    private var challengesSection: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.orange)
                
                Text("Family Challenges")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            if viewModel.challenges.isEmpty {
                // Add Challenge button when no challenges exist
                Button(action: {
                    viewModel.showCreateChallengeModal = true
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 20))
                        Text("Create New Challenge")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: Color.purple.opacity(0.4), radius: 8, y: 4)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(viewModel.challenges) { challenge in
                            ChallengeCard(
                                challenge: challenge,
                                members: viewModel.familyMembers,
                                onDelete: {
                                    challengeToDelete = challenge
                                    showDeleteChallengeAlert = true
                                }
                            )
                        }
                        
                        // Add Challenge button at the end
                        Button(action: {
                            viewModel.showCreateChallengeModal = true
                        }) {
                            VStack(spacing: 8) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 32))
                                    .foregroundColor(.purple)
                                Text("Add Challenge")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.primary)
                            }
                            .frame(width: 120, height: 140)
                            .background(Color.white)
                            .cornerRadius(16)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .strokeBorder(Color.purple.opacity(0.3), lineWidth: 2)
                            )
                        }
                    }
                    .padding(.vertical, 4) // Add vertical padding to prevent clipping
                }
            }
        }
    }
    
    // MARK: - Processing Overlay

    private var inviteProcessingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ProgressView()
                    .scaleEffect(1.2)
                    .progressViewStyle(CircularProgressViewStyle(tint: .white))

                Text("Loading Invitation...")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
            }
            .padding(32)
            .background(Color.black.opacity(0.7))
            .cornerRadius(16)
        }
    }
}

// MARK: - Preview
struct FamilyModeView_Previews: PreviewProvider {
    static var previews: some View {
        FamilyModeView()
    }
}

