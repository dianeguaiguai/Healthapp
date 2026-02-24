import SwiftUI

// MARK: - AI Chat Button
/// Floating action button to access AI chat from any screen
/// Integrates with existing FAB system and respects subscription tiers

struct AIChatButton: View {
    @ObservedObject private var usageManager = AIUsageManager.shared
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var showChatSheet = false
    @State private var showUpgradeSheet = false

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()

                // Only show if user has AI access
                if hasAIAccess {
                    Button(action: { handleButtonTap() }) {
                        HStack(spacing: 8) {
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 16, weight: .medium))
                            Text("Ask AI")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: buttonColors,
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(25)
                        .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
                        .overlay(
                            // Usage indicator for non-Pro users
                            usageIndicatorOverlay,
                            alignment: .topTrailing
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 20)
                    .padding(.bottom, 370) // Position higher above the focus block button
                }
            }
        }
        .sheet(isPresented: $showChatSheet) {
            AIChatView()
        }
        .sheet(isPresented: $showUpgradeSheet) {
            AIUpgradeView()
        }
    }

    // MARK: - Computed Properties

    private var hasAIAccess: Bool {
        userPrefs.hasAIEnhancedSubscription || userPrefs.hasAIProSubscription || hasFreeTierAccess
    }

    private var hasFreeTierAccess: Bool {
        // Free tier gets limited access to AI explanations
        let summary = usageManager.getUsageSummary(for: userPrefs.userId)
        return summary.explanationsRemaining > 0
    }

    private var buttonColors: [Color] {
        let summary = usageManager.getUsageSummary(for: userPrefs.userId)

        if summary.subscriptionTier == .aiPro {
            return [.purple, .blue] // Pro gradient
        } else if summary.hasReachedLimit {
            return [.gray, .gray.opacity(0.8)] // Disabled state
        } else {
            return [.blue, .purple] // Standard gradient
        }
    }

    private var usageIndicatorOverlay: some View {
        let summary = usageManager.getUsageSummary(for: userPrefs.userId)

        return Group {
            if summary.subscriptionTier != .aiPro && (summary.isNearLimit || summary.hasReachedLimit) {
                ZStack {
                    Circle()
                        .fill(summary.hasReachedLimit ? .red : .orange)
                        .frame(width: 20, height: 20)

                    Text(summary.hasReachedLimit ? "!" : "\(summary.conversationsRemaining)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.white)
                }
                .offset(x: 8, y: -8)
            }
        }
    }

    // MARK: - Actions

    private func handleButtonTap() {
        let summary = usageManager.getUsageSummary(for: userPrefs.userId)

        // Provide haptic feedback
        HapticManager.shared.impact(style: .light)

        if summary.hasReachedLimit && summary.subscriptionTier == .free {
            // Free tier reached limit - show upgrade
            showUpgradeSheet = true
        } else if summary.subscriptionTier == .free {
            // Free tier still has access - but limited to explanations only
            // Show upgrade sheet with explanation
            showUpgradeSheet = true
        } else {
            // Has AI subscription - show chat
            showChatSheet = true
        }

        // Log analytics
        AppLogger.info("[AI] Chat button tapped - tier: \(summary.subscriptionTier), remaining: \(summary.conversationsRemaining)", category: .ai)
    }
}

// MARK: - AI Upgrade View
/// Simple upgrade prompt for Phase 1
/// Later this would integrate with your subscription system

struct AIUpgradeView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var userPrefs = UserPreferencesManager.shared

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Header
                VStack(spacing: 16) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)

                    VStack(spacing: 8) {
                        Text("Unlock AI Energy Coaching")
                            .font(.title2)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)

                        Text("Get personalized explanations and unlimited conversations with your AI energy coach.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 32)

                // Features
                VStack(spacing: 16) {
                    FeatureRow(
                        icon: "lightbulb.fill",
                        title: "Smart Explanations",
                        description: "Understand why you get specific energy recommendations"
                    )

                    FeatureRow(
                        icon: "message.fill",
                        title: "Unlimited Chat",
                        description: "Ask questions about your energy patterns anytime"
                    )

                    FeatureRow(
                        icon: "chart.line.uptrend.xyaxis",
                        title: "Pattern Analysis",
                        description: "Deep insights into your energy fluctuations"
                    )

                    FeatureRow(
                        icon: "gear.badge.checkmark",
                        title: "Protocol Optimization",
                        description: "Personalized suggestions to improve your schedule"
                    )
                }
                .padding(.horizontal, 20)

                Spacer()

                // Pricing tiers
                VStack(spacing: 12) {
                    PricingTier(
                        title: "AI Enhanced",
                        price: "$9.99/month",
                        features: ["20 AI explanations/day", "10 chat messages/day", "Basic pattern insights"],
                        isRecommended: false
                    ) {
                        purchaseAIEnhanced()
                    }

                    PricingTier(
                        title: "AI Pro",
                        price: "$19.99/month",
                        features: ["Unlimited AI coaching", "Advanced analytics", "Custom protocols"],
                        isRecommended: true
                    ) {
                        purchaseAIPro()
                    }
                }
                .padding(.horizontal, 20)

                Spacer()
            }
            .navigationTitle("AI Coaching")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(trailing: dismissButton)
        }
    }

    private var dismissButton: some View {
        Button("Not Now") {
            dismiss()
        }
        .foregroundColor(.secondary)
    }

    private func purchaseAIEnhanced() {
        // TODO: Integrate with your subscription system
        // For Phase 1, just enable the feature locally for testing
        #if DEBUG
        userPrefs.hasAIEnhancedSubscription = true
        dismiss()
        #endif

        AppLogger.info("[AI] User selected AI Enhanced tier", category: .ai)
    }

    private func purchaseAIPro() {
        // TODO: Integrate with your subscription system
        // For Phase 1, just enable the feature locally for testing
        #if DEBUG
        userPrefs.hasAIProSubscription = true
        dismiss()
        #endif

        AppLogger.info("[AI] User selected AI Pro tier", category: .ai)
    }
}

// MARK: - Feature Row Component

struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.blue)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
    }
}

// MARK: - Pricing Tier Component

struct PricingTier: View {
    let title: String
    let price: String
    let features: [String]
    let isRecommended: Bool
    let action: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(title)
                            .font(.headline)
                            .fontWeight(.semibold)

                        if isRecommended {
                            Text("RECOMMENDED")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue)
                                .cornerRadius(4)
                        }
                    }

                    Text(price)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            // Features
            VStack(alignment: .leading, spacing: 4) {
                ForEach(features, id: \.self) { feature in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.caption)

                        Text(feature)
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Spacer()
                    }
                }
            }

            // Action button
            Button(action: action) {
                Text("Choose \(title)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(isRecommended ? Color.blue : Color.secondary)
                    .cornerRadius(8)
            }
        }
        .padding(16)
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isRecommended ? Color.blue : Color.clear, lineWidth: 2)
        )
    }
}

// MARK: - Preview

struct AIChatButton_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            AIChatButton()
        }
    }
}