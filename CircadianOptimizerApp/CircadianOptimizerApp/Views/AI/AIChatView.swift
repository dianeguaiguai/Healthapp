import SwiftUI

// MARK: - AI Chat View
/// Basic conversational interface for energy optimization questions
/// Phase 1 implementation with essential features

struct AIChatView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @StateObject private var aiService = EnergyAIService()
    @StateObject private var dataAdapter = EnergyDataAdapter()
    @StateObject private var usageManager = AIUsageManager.shared

    @State private var messageText = ""
    @State private var messages: [ChatMessage] = []
    @State private var isLoading = false
    @State private var showUsageLimit = false

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header with usage info
                if showUsageInfo {
                    usageInfoBanner
                }

                // Messages
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            // Welcome message
                            if messages.isEmpty {
                                welcomeMessage
                            }

                            ForEach(messages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }

                            if isLoading {
                                LoadingBubble()
                                    .id("loading")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                    .onChange(of: messages.count) { _, _ in
                        // Auto-scroll to bottom when new message is added
                        withAnimation(.easeOut(duration: 0.3)) {
                            if let lastMessage = messages.last {
                                proxy.scrollTo(lastMessage.id, anchor: .bottom)
                            } else if isLoading {
                                proxy.scrollTo("loading", anchor: .bottom)
                            }
                        }
                    }
                }

                // Input area
                chatInput
            }
            .navigationTitle("Energy AI Coach")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: usageIndicator,
                trailing: dismissButton
            )
        }
        .onAppear {
            setupDependencies()
            checkUsageStatus()
        }
        .alert("Usage Limit Reached", isPresented: $showUsageLimit) {
            Button("Upgrade") {
                // TODO: Integrate with your subscription system
                showUpgradeFlow()
            }
            Button("OK", role: .cancel) { }
        } message: {
            Text("You've reached your daily AI chat limit. Upgrade to AI Enhanced or Pro for more conversations.")
        }
    }

    // MARK: - Header Components

    private var showUsageInfo: Bool {
        let summary = usageManager.getUsageSummary(for: UserPreferencesManager.shared.userId)
        return summary.isNearLimit || summary.subscriptionTier == .free
    }

    private var usageInfoBanner: some View {
        let summary = usageManager.getUsageSummary(for: UserPreferencesManager.shared.userId)

        return HStack(spacing: 8) {
            Image(systemName: summary.hasReachedLimit ? "exclamationmark.triangle.fill" : "info.circle.fill")
                .foregroundColor(summary.hasReachedLimit ? .orange : .blue)
                .font(.caption)

            if summary.hasReachedLimit {
                Text("Daily limit reached. Upgrade for unlimited AI coaching.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                Text("\(summary.conversationsRemaining) messages remaining today")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if summary.subscriptionTier == .free {
                Button("Upgrade") {
                    showUpgradeFlow()
                }
                .font(.caption)
                .foregroundColor(.blue)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.secondary.opacity(0.1))
    }

    private var usageIndicator: some View {
        let summary = usageManager.getUsageSummary(for: UserPreferencesManager.shared.userId)

        return HStack(spacing: 4) {
            Image(systemName: "brain.head.profile")
                .foregroundColor(.blue)
                .font(.caption)

            if summary.subscriptionTier == .aiPro {
                Text("Pro")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
            } else {
                Text("\(summary.conversationsRemaining)")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(summary.conversationsRemaining <= 2 ? .orange : .blue)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(8)
    }

    private var dismissButton: some View {
        Button("Done") {
            dismiss()
        }
        .font(.subheadline)
        .fontWeight(.medium)
    }

    // MARK: - Welcome Message

    private var welcomeMessage: some View {
        VStack(spacing: 16) {
            Image(systemName: "brain.head.profile")
                .font(.system(size: 48))
                .foregroundColor(.blue)
                .padding(.top, 32)

            VStack(spacing: 8) {
                Text("Hi! I'm your AI Energy Coach")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .multilineTextAlignment(.center)

                Text("Ask me about your energy patterns, schedule optimization, or get personalized recommendations based on your data.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }

            // Quick suggestion buttons
            VStack(spacing: 8) {
                quickActionButton("Why am I tired at 3pm?")
                quickActionButton("How can I increase my focus time?")
                quickActionButton("Explain my current suggestions")
                quickActionButton("What's my optimal schedule?")
            }
            .padding(.top, 8)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 32)
    }

    private func quickActionButton(_ text: String) -> some View {
        Button(action: { sendMessage(text) }) {
            Text(text)
                .font(.subheadline)
                .foregroundColor(.blue)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(20)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Chat Input

    private var chatInput: some View {
        VStack(spacing: 8) {
            Divider()

            HStack(spacing: 12) {
                TextField("Ask about your energy patterns...", text: $messageText, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...4)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(20)
                    .onSubmit {
                        if !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            sendMessage(messageText)
                        }
                    }

                Button(action: {
                    if !messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        sendMessage(messageText)
                    }
                }) {
                    Image(systemName: isLoading ? "stop.circle.fill" : "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundColor(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .secondary : .blue)
                }
                .disabled(isLoading || messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .background(Color(.systemBackground))
    }

    // MARK: - Message Handling

    private func sendMessage(_ text: String) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        // Check usage limits
        let userId = UserPreferencesManager.shared.userId
        guard usageManager.canMakeRequest(for: userId, type: .conversation) else {
            showUsageLimit = true
            return
        }

        // Add user message
        let userMessage = ChatMessage(text: trimmedText, isUser: true, timestamp: Date())
        messages.append(userMessage)

        // Clear input
        messageText = ""

        // Start loading
        isLoading = true

        // Get AI response
        Task {
            let response = await aiService.processUserQuery(trimmedText)

            await MainActor.run {
                let aiMessage = ChatMessage(text: response, isUser: false, timestamp: Date())
                messages.append(aiMessage)
                isLoading = false

                // Check if we're now near the limit
                checkUsageStatus()
            }
        }
    }

    // MARK: - Setup & Helpers

    private func setupDependencies() {
        dataAdapter.setDependencies(
            focusBlockManager: focusBlockManager,
            energyProfileManager: energyProfileManager
        )
    }

    private func checkUsageStatus() {
        let summary = usageManager.getUsageSummary(for: UserPreferencesManager.shared.userId)
        if summary.hasReachedLimit {
            // Disable input or show upgrade prompt
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                showUsageLimit = true
            }
        }
    }

    private func showUpgradeFlow() {
        // TODO: Integrate with your subscription/purchase system
        // For now, just log the action
        AppLogger.info("[AI] User requested upgrade from chat interface", category: .ai)

        // Placeholder - you would typically present a subscription sheet here
        print("🔄 AIChatView: Upgrade flow requested - integrate with subscription system")
    }
}

// MARK: - Chat Bubble Component

struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.isUser {
                Spacer(minLength: 60)
                userBubble
            } else {
                aiBubble
                Spacer(minLength: 60)
            }
        }
    }

    private var userBubble: some View {
        Text(message.text)
            .font(.body)
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                LinearGradient(
                    colors: [.blue, .blue.opacity(0.8)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .cornerRadius(20)
    }

    private var aiBubble: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "brain.head.profile")
                .font(.caption)
                .foregroundColor(.blue)
                .padding(.top, 2)

            Text(message.text)
                .font(.body)
                .foregroundColor(.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(20)
        }
    }
}

// MARK: - Loading Bubble Component

struct LoadingBubble: View {
    @State private var animationPhase = 0

    var body: some View {
        HStack {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "brain.head.profile")
                    .font(.caption)
                    .foregroundColor(.blue)
                    .padding(.top, 2)

                HStack(spacing: 4) {
                    ForEach(0..<3) { index in
                        Circle()
                            .fill(Color.secondary.opacity(0.6))
                            .frame(width: 8, height: 8)
                            .scaleEffect(animationPhase == index ? 1.3 : 1.0)
                            .animation(
                                .easeInOut(duration: 0.6)
                                .repeatForever()
                                .delay(Double(index) * 0.2),
                                value: animationPhase
                            )
                    }
                    Text("Thinking...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.leading, 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(20)
            }
            Spacer(minLength: 60)
        }
        .onAppear {
            // Use simple animation instead of timer for better performance
            withAnimation(.easeInOut(duration: 0.6).repeatForever()) {
                animationPhase = 3
            }
        }
    }
}

// MARK: - Chat Message Model

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let timestamp: Date

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Corner Radius Extension
// Note: Using standard cornerRadius for now to avoid conflicts
// Custom corner radius implementation can be added later if needed

// MARK: - Preview

struct AIChatView_Previews: PreviewProvider {
    static var previews: some View {
        AIChatView()
            .environmentObject(FocusBlockManager())
            .environmentObject(EnergyDataManager.shared)
    }
}