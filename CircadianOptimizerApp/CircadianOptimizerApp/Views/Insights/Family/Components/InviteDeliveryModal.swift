import SwiftUI
import MessageUI

// MARK: - Invite Delivery Modal
/// Modal for selecting and configuring invite delivery methods
struct InviteDeliveryModal: View {
    let invite: FamilyInvite
    @Binding var isPresented: Bool
    let onDeliveryComplete: (Bool) -> Void

    @StateObject private var deliveryService = InviteDeliveryService.shared
    @State private var selectedMethods: Set<InviteDeliveryService.DeliveryMethod> = []
    @State private var deliveryInProgress = false
    @State private var deliveryResults: [InviteDeliveryService.DeliveryMethod: InviteDeliveryService.DeliveryStatus] = [:]
    @State private var errorMessage: String?

    // Consolidated sheet presentation state
    @State private var activeSheet: ActiveSheet?

    enum ActiveSheet: Identifiable {
        case emailComposer
        case messageComposer
        case shareSheet
        case airDropSheet

        var id: Int {
            switch self {
            case .emailComposer: return 1
            case .messageComposer: return 2
            case .shareSheet: return 3
            case .airDropSheet: return 4
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    methodSelectionSection
                    previewSection
                    actionButtons
                }
                .padding(24)
            }
            .navigationTitle("Send Invite")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        isPresented = false
                    }
                }
            }
            .onAppear {
                setupDefaultMethods()
            }
        }
        .sheet(item: $activeSheet) { sheet in
            Group {
                switch sheet {
                case .emailComposer:
                    if MFMailComposeViewController.canSendMail() {
                        EmailComposeView(invite: invite) { success in
                            handleDeliveryResult(.email, success: success)
                            activeSheet = nil
                        }
                    } else {
                        UnavailableFeatureView(
                            title: "Email Not Available",
                            message: "Email is not configured on this device. Please set up Mail app in Settings.",
                            onDismiss: { activeSheet = nil }
                        )
                    }

                case .messageComposer:
                    if MFMessageComposeViewController.canSendText() {
                        MessageComposeView(invite: invite) { success in
                            handleDeliveryResult(.sms, success: success)
                            activeSheet = nil
                        }
                    } else {
                        UnavailableFeatureView(
                            title: "Messages Not Available",
                            message: "Messages is not configured on this device.",
                            onDismiss: { activeSheet = nil }
                        )
                    }

                case .shareSheet:
                    let qrImage = deliveryService.qrCodeService.generateQRCode(for: invite)
                    let shareContent = deliveryService.qrCodeService.createShareableContent(for: invite, qrCodeImage: qrImage)

                    if !shareContent.isEmpty {
                        ShareSheetView(items: shareContent)
                            .onDisappear {
                                handleDeliveryResult(.share, success: true)
                                activeSheet = nil
                            }
                    } else {
                        UnavailableFeatureView(
                            title: "Share Not Available",
                            message: "Unable to create share content. Please try again.",
                            onDismiss: { activeSheet = nil }
                        )
                    }

                case .airDropSheet:
                    AirDropShareView(invite: invite)
                        .onDisappear {
                            handleDeliveryResult(.airdrop, success: true)
                            activeSheet = nil
                        }
                }
            }
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 16) {
            HStack(spacing: 16) {
                Text("👤")
                    .font(.system(size: 48))
                    .frame(width: 72, height: 72)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(16)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Inviting \(invite.inviteeName ?? "Family Member")")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)

                    Text(invite.inviteeEmail)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)

                    Text("Relationship: \(invite.relationship)")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
        }
    }

    // MARK: - Method Selection

    private var methodSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose Delivery Method")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)

            Text("Select one or more ways to send the invitation. We'll try them in order until one succeeds.")
                .font(.system(size: 14))
                .foregroundColor(.secondary)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(availableMethods, id: \.self) { method in
                    DeliveryMethodCard(
                        method: method,
                        isSelected: selectedMethods.contains(method),
                        onToggle: { toggleMethod(method) }
                    )
                }
            }
        }
    }

    // MARK: - Preview Section

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Invite Preview")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)

            VStack(spacing: 12) {
                HStack {
                    Text("Universal Link:")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Spacer()
                }

                Text(deliveryService.qrCodeService.getCustomSchemeURL(for: invite))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.blue)
                    .padding(12)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)

                if let qrImage = deliveryService.qrCodeService.generateQRCode(for: invite) {
                    HStack {
                        Text("QR Code:")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.secondary)
                        Spacer()
                    }

                    Image(uiImage: qrImage)
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                        .frame(width: 100, height: 100)
                        .background(Color.white)
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.gray.opacity(0.2), lineWidth: 1)
                        )
                }
            }
            .padding(16)
            .background(Color.gray.opacity(0.05))
            .cornerRadius(12)
        }
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        VStack(spacing: 12) {
            if deliveryInProgress {
                HStack(spacing: 12) {
                    ProgressView()
                        .scaleEffect(0.8)

                    Text("Sending invite...")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(12)
            } else {
                Button(action: sendInvite) {
                    HStack(spacing: 8) {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 16))

                        Text("Send Invite")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        selectedMethods.isEmpty ? Color.gray : Color.blue
                    )
                    .cornerRadius(12)
                }
                .disabled(selectedMethods.isEmpty)
            }

            // Error message
            if let errorMessage = errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(errorMessage)
                        .font(.system(size: 14))
                        .foregroundColor(.red)
                }
                .padding(12)
                .background(Color.red.opacity(0.1))
                .cornerRadius(8)
            }

            // Delivery results
            if !deliveryResults.isEmpty {
                deliveryResultsSection
            }
        }
    }

    private var deliveryResultsSection: some View {
        VStack(spacing: 8) {
            Text("Delivery Results")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)

            ForEach(Array(deliveryResults.keys), id: \.self) { method in
                if let status = deliveryResults[method] {
                    HStack {
                        Image(systemName: method.systemImage)
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)

                        Text(method.displayName)
                            .font(.system(size: 14))
                            .foregroundColor(.primary)

                        Spacer()

                        statusIcon(for: status)
                    }
                    .padding(8)
                    .background(statusColor(for: status).opacity(0.1))
                    .cornerRadius(8)
                }
            }
        }
        .padding(16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(12)
    }

    // MARK: - Computed Properties

    private var availableMethods: [InviteDeliveryService.DeliveryMethod] {
        return deliveryService.getSuggestedDeliveryMethods(for: invite)
    }

    // MARK: - Methods

    private func setupDefaultMethods() {
        let suggestions = deliveryService.getSuggestedDeliveryMethods(for: invite)
        // Pre-select email if available, otherwise first suggestion
        if suggestions.contains(.email) {
            selectedMethods.insert(.email)
        } else if let firstMethod = suggestions.first {
            selectedMethods.insert(firstMethod)
        }
    }

    private func toggleMethod(_ method: InviteDeliveryService.DeliveryMethod) {
        if selectedMethods.contains(method) {
            selectedMethods.remove(method)
        } else {
            selectedMethods.insert(method)
        }
    }

    private func sendInvite() {
        guard !selectedMethods.isEmpty else {
            errorMessage = "Please select at least one delivery method"
            return
        }

        // Clear any previous errors
        errorMessage = nil
        deliveryInProgress = true
        deliveryResults.removeAll()

        let methodsArray = Array(selectedMethods)

        // Handle UI-based methods by presenting appropriate sheet
        if methodsArray.contains(.email) {
            activeSheet = .emailComposer
            deliveryInProgress = false
            return
        }

        if methodsArray.contains(.sms) {
            activeSheet = .messageComposer
            deliveryInProgress = false
            return
        }

        if methodsArray.contains(.share) {
            activeSheet = .shareSheet
            deliveryInProgress = false
            return
        }

        if methodsArray.contains(.airdrop) {
            activeSheet = .airDropSheet
            deliveryInProgress = false
            return
        }

        // For QR code method, handle directly
        if methodsArray.contains(.qrCode) {
            // Generate QR code and mark as successful
            if deliveryService.qrCodeService.generateQRCode(for: invite) != nil {
                handleDeliveryResult(.qrCode, success: true)
            } else {
                handleDeliveryResult(.qrCode, success: false)
                errorMessage = "Failed to generate QR code"
            }
            deliveryInProgress = false
            return
        }

        // For other methods, use the delivery service
        deliveryService.deliverInvite(invite, preferredMethods: methodsArray) { success, results in
            DispatchQueue.main.async {
                deliveryInProgress = false
                deliveryResults = results

                if success {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        onDeliveryComplete(true)
                        isPresented = false
                    }
                } else {
                    errorMessage = "All delivery methods failed. Please try again."
                }
            }
        }
    }

    private func handleDeliveryResult(_ method: InviteDeliveryService.DeliveryMethod, success: Bool) {
        deliveryResults[method] = success ? .delivered : .failed("User cancelled or failed")
        deliveryInProgress = false

        deliveryService.trackDeliveryAttempt(
            inviteId: invite.id,
            method: method,
            success: success
        )

        if success {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                onDeliveryComplete(true)
                isPresented = false
            }
        }
    }

    private func statusIcon(for status: InviteDeliveryService.DeliveryStatus) -> some View {
        Group {
            switch status {
            case .delivered:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
            case .failed:
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.red)
            case .delivering:
                ProgressView()
                    .scaleEffect(0.8)
            case .pending:
                Image(systemName: "clock.circle.fill")
                    .foregroundColor(.orange)
            case .cancelled:
                Image(systemName: "minus.circle.fill")
                    .foregroundColor(.gray)
            }
        }
        .font(.system(size: 16))
    }

    private func statusColor(for status: InviteDeliveryService.DeliveryStatus) -> Color {
        switch status {
        case .delivered: return .green
        case .failed: return .red
        case .delivering: return .blue
        case .pending: return .orange
        case .cancelled: return .gray
        }
    }
}

// MARK: - Delivery Method Card

struct DeliveryMethodCard: View {
    let method: InviteDeliveryService.DeliveryMethod
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            VStack(spacing: 12) {
                Image(systemName: method.systemImage)
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? .white : .blue)

                Text(method.displayName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .primary)

                if !isMethodAvailable(method) {
                    Text("Not Available")
                        .font(.system(size: 10))
                        .foregroundColor(.red)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 80)
            .background(
                isSelected ? Color.blue : Color.white
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        isSelected ? Color.blue : Color.gray.opacity(0.3),
                        lineWidth: isSelected ? 2 : 1
                    )
            )
            .cornerRadius(12)
        }
        .disabled(!isMethodAvailable(method))
    }

    private func isMethodAvailable(_ method: InviteDeliveryService.DeliveryMethod) -> Bool {
        switch method {
        case .email:
            return MFMailComposeViewController.canSendMail()
        case .sms:
            return MFMessageComposeViewController.canSendText()
        case .airdrop, .qrCode, .share:
            return true
        }
    }
}

// MARK: - Unavailable Feature View
/// Shows when a delivery method is not available on the device
struct UnavailableFeatureView: View {
    let title: String
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Spacer()

                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.orange)

                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.primary)

                    Text(message)
                        .font(.system(size: 16))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                Spacer()

                Button("OK") {
                    onDismiss()
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.blue)
                .cornerRadius(12)
                .padding(.horizontal, 24)
            }
            .navigationTitle("Not Available")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        onDismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Preview

struct InviteDeliveryModal_Previews: PreviewProvider {
    static var previews: some View {
        InviteDeliveryModal(
            invite: FamilyInvite(
                inviterId: "user1",
                inviterName: "John Doe",
                inviteeEmail: "jane@example.com",
                inviteeName: "Jane Doe",
                relationship: "Spouse"
            ),
            isPresented: .constant(true),
            onDeliveryComplete: { _ in }
        )
    }
}