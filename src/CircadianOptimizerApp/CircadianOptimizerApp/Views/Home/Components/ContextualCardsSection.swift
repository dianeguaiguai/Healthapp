import SwiftUI

// MARK: - Contextual Cards Section
/// Displays up to 2 contextual coaching cards based on current state
/// Smart priority ordering ensures most important cards shown first
struct ContextualCardsSection: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var engine = ContextualCardEngine.shared
    @State private var cards: [ContextualCardEngine.ContextualCard] = []
    @State private var currentTime = Date()

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            ForEach(cards) { card in
                ContextualCardView(card: card) {
                    // Dismiss action
                    engine.dismissCard(card.type)
                    withAnimation {
                        cards.removeAll { $0.id == card.id }
                    }
                }
            }
        }
        .onAppear {
            updateCards()
        }
        .onReceive(timer) { _ in
            currentTime = Date()
            updateCards()
        }
    }

    private func updateCards() {
        cards = engine.getContextualCards(
            focusBlockManager: focusBlockManager,
            currentTime: currentTime,
            maxCards: 2
        )
    }
}

// MARK: - Contextual Card View
/// Reusable card component for displaying contextual coaching
struct ContextualCardView: View {
    let card: ContextualCardEngine.ContextualCard
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(alignment: .top) {
                // Icon
                Image(systemName: card.icon)
                    .font(.title2)
                    .foregroundColor(card.color)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 4) {
                    Text(card.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)

                    Text(card.message)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                // Dismiss button
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    onDismiss()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary.opacity(0.6))
                }
                .buttonStyle(.plain)
            }

            // Action button (if applicable)
            if !card.actionText.isEmpty {
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    card.action?()
                }) {
                    HStack {
                        Text(card.actionText)
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Spacer()

                        Image(systemName: "arrow.right")
                            .font(.subheadline)
                    }
                    .foregroundColor(card.color)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(card.color.opacity(0.15))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(card.color.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(card.color.opacity(0.2), lineWidth: 1.5)
                )
        )
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)
    }
}

// MARK: - Preview
struct ContextualCardsSection_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Energy Warning
                ContextualCardView(
                    card: ContextualCardEngine.ContextualCard(
                        type: .energyWarning,
                        title: "⚠️ Low Energy Schedule",
                        message: "Meeting at 3 PM is during low energy hours. Consider rescheduling to 10 AM for better performance.",
                        actionText: "Reschedule",
                        action: nil,
                        icon: "exclamationmark.triangle.fill",
                        color: .orange
                    ),
                    onDismiss: {}
                )

                // Perfect Timing
                ContextualCardView(
                    card: ContextualCardEngine.ContextualCard(
                        type: .perfectTiming,
                        title: "🎯 Perfect Timing!",
                        message: "Your energy is at 5.2/6 right now - ideal for Deep Work. Great time to tackle important work!",
                        actionText: "Create Block",
                        action: nil,
                        icon: "star.fill",
                        color: .emeraldGreen
                    ),
                    onDismiss: {}
                )

                // Recharge Reminder
                ContextualCardView(
                    card: ContextualCardEngine.ContextualCard(
                        type: .rechargeReminder,
                        title: "⏰ Time to Recharge",
                        message: "You've been working for 3.5 hours straight. A 5-10 minute break will help sustain your energy.",
                        actionText: "Take Break",
                        action: nil,
                        icon: "battery.25",
                        color: .blue
                    ),
                    onDismiss: {}
                )
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }
}
